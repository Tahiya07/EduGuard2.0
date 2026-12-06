@echo off
setlocal EnableExtensions
cd /d "%~dp0" || goto :fail

rem Rebuilds launcher, frontend and backend code inside an existing dist\EduGuard package.
rem It preserves .env, local access codes, sessions, uploaded documents and model files.
rem Usage: update_dist.bat [--secure-coordinator] [--no-pause]

set "NO_PAUSE=0"
set "SECURE_COORDINATOR=0"
:parse_args
if /i "%~1"=="--no-pause" set "NO_PAUSE=1"
if /i "%~1"=="--secure-coordinator" set "SECURE_COORDINATOR=1"
if "%~1"=="" goto :args_done
shift
goto :parse_args
:args_done
if "%SECURE_COORDINATOR%"=="1" (
    set "DEMO_MODE_VALUE=false"
) else (
    for /f "usebackq delims=" %%D in (`powershell -NoProfile -Command "$p='dist/EduGuard/.env'; $v=Get-Content -LiteralPath $p | Where-Object { $_ -match '^\s*EDUGUARD_DEMO_MODE\s*=' } | Select-Object -Last 1; if ($v -match '=\s*(.*)$') { $matches[1].Trim().ToLower() } else { 'true' }"`) do set "DEMO_MODE_VALUE=%%D"
)
if /i "%DEMO_MODE_VALUE%"=="false" (set "NEXT_PUBLIC_EDUGUARD_DEMO_MODE=0") else (set "NEXT_PUBLIC_EDUGUARD_DEMO_MODE=1")
set "PY=.venv-build\Scripts\python.exe"
if not exist "%PY%" set "PY=.venv\Scripts\python.exe"
set "STAGE=build\update_dist"

echo ========================================
echo     Updating EduGuard frontend/backend
echo ========================================

if not exist "%PY%" (
    echo ERROR: no Python environment found ^(.venv-build or .venv^).
    goto :fail
)
"%PY%" -c "import PyInstaller" 2>nul
if errorlevel 1 (
    echo ERROR: PyInstaller is missing from %PY%.
    echo Install it with: %PY% -m pip install pyinstaller
    goto :fail
)
"%PY%" -c "import pandas,sklearn.metrics,scipy"
if errorlevel 1 (
    echo ERROR: The build environment needs pandas, scikit-learn, and SciPy for federated training and evaluation.
    echo Install the versions from requirements.txt into the selected environment, then retry.
    goto :fail
)
if not exist "frontend\node_modules\next\dist\bin\next" (
    echo ERROR: Frontend dependencies are missing. Run: cd frontend ^&^& npm ci
    goto :fail
)
if not exist "dist\EduGuard\EduGuard.exe" (
    echo ERROR: dist\EduGuard\EduGuard.exe not found. Run build_exe.bat first.
    goto :fail
)
if not exist "dist\EduGuard\.env" (
    echo ERROR: dist\EduGuard\.env not found. Run build_exe.bat first.
    goto :fail
)
if not exist "dist\EduGuard\_internal" (
    echo ERROR: dist\EduGuard\_internal not found. Run build_exe.bat first.
    goto :fail
)
powershell -NoProfile -ExecutionPolicy Bypass -File "scripts\ensure_caddy.ps1" -OutputDirectory "build\caddy"
if errorlevel 1 (
    echo ERROR: Could not download and verify the pinned Caddy Windows runtime. Existing package is unchanged.
    goto :fail
)

rem Updating a running app can leave the frontend and backend on different versions.
tasklist /FI "IMAGENAME eq EduGuard.exe" /NH | find /I "EduGuard.exe" >nul
if not errorlevel 1 (
    echo ERROR: Close EduGuard before updating, then run this script again.
    goto :fail
)
tasklist /FI "IMAGENAME eq EduGuardBackend.exe" /NH | find /I "EduGuardBackend.exe" >nul
if not errorlevel 1 (
    echo ERROR: Close EduGuardBackend before updating, then run this script again.
    goto :fail
)

echo [1/5] Building the standalone frontend...
set "NEXT_PUBLIC_API_URL=http://127.0.0.1:8000"
set "NEXT_PUBLIC_EDUGUARD_DEMO_MODE=%NEXT_PUBLIC_EDUGUARD_DEMO_MODE%"
set "NEXT_TELEMETRY_DISABLED=1"
pushd frontend
call npm run build
if errorlevel 1 (
    popd
    echo ERROR: npm run build failed.
    goto :fail
)
popd
if not exist "frontend\.next\standalone\server.js" (
    echo ERROR: Next.js standalone server was not produced.
    goto :fail
)

echo [2/5] Building the backend into staging...
if not exist "%STAGE%\dist" mkdir "%STAGE%\dist"
if not exist "%STAGE%\work" mkdir "%STAGE%\work"
"%PY%" -m PyInstaller --noconfirm "EduGuardBackend.spec" --distpath "%STAGE%\dist" --workpath "%STAGE%\work"
if errorlevel 1 (
    echo ERROR: PyInstaller backend build failed. Existing package is unchanged.
    goto :fail
)
if not exist "%STAGE%\dist\EduGuardBackend\EduGuardBackend.exe" (
    echo ERROR: Staged EduGuardBackend.exe was not produced.
    goto :fail
)
if not exist "%STAGE%\dist\EduGuardBackend\_internal" (
    echo ERROR: Staged backend libraries are missing.
    goto :fail
)
"%STAGE%\dist\EduGuardBackend\EduGuardBackend.exe" --verify-fl-runtime
if errorlevel 1 (
    echo ERROR: Staged backend is missing pandas, sklearn.metrics, or federated runtime imports. Existing package is unchanged.
    goto :fail
)

echo [3/5] Building the launcher into staging...
if not exist "%STAGE%\launcher-dist" mkdir "%STAGE%\launcher-dist"
if not exist "%STAGE%\launcher-work" mkdir "%STAGE%\launcher-work"
"%PY%" -m PyInstaller --noconfirm "EduGuard.spec" --distpath "%STAGE%\launcher-dist" --workpath "%STAGE%\launcher-work"
if errorlevel 1 (
    echo ERROR: PyInstaller launcher build failed. Existing package is unchanged.
    goto :fail
)
if not exist "%STAGE%\launcher-dist\EduGuard\EduGuard.exe" (
    echo ERROR: Staged EduGuard.exe was not produced.
    goto :fail
)
if not exist "%STAGE%\launcher-dist\EduGuard\_internal" (
    echo ERROR: Staged launcher libraries are missing.
    goto :fail
)

echo [4/5] Updating package launcher, frontend and backend...
copy /Y "%STAGE%\launcher-dist\EduGuard\EduGuard.exe" "dist\EduGuard\EduGuard.exe" >nul
if errorlevel 1 goto :fail
robocopy "%STAGE%\launcher-dist\EduGuard\_internal" "dist\EduGuard\_internal" /MIR /NFL /NDL /NJH /NJS /NC /NS /NP
if errorlevel 8 goto :fail
robocopy "frontend\.next\standalone" "dist\EduGuard\frontend\.next\standalone" /MIR /NFL /NDL /NJH /NJS /NC /NS /NP
if errorlevel 8 (
    echo ERROR: Could not update the standalone frontend.
    goto :fail
)
if not exist "dist\EduGuard\proxy" mkdir "dist\EduGuard\proxy"
copy /Y "build\caddy\caddy.exe" "dist\EduGuard\proxy\caddy.exe" >nul || goto :fail
copy /Y "build\caddy\CADDY-LICENSE.txt" "dist\EduGuard\proxy\CADDY-LICENSE.txt" >nul || goto :fail
if not exist "dist\EduGuard\deploy\federated" mkdir "dist\EduGuard\deploy\federated"
robocopy "deploy\federated" "dist\EduGuard\deploy\federated" /E /NFL /NDL /NJH /NJS /NC /NS /NP
if errorlevel 8 goto :fail
if not exist "dist\EduGuard\scripts" mkdir "dist\EduGuard\scripts"
for %%F in (configure_federation_key.ps1 start_federated_proxy.ps1 verify_federation_tls.ps1 export_caddy_root.ps1 trust_caddy_root.ps1 add_federated_firewall_rule.ps1 remove_federated_firewall_rule.ps1) do copy /Y "scripts\%%F" "dist\EduGuard\scripts\%%F" >nul || goto :fail
robocopy "%STAGE%\dist\EduGuardBackend" "dist\EduGuard\backend" /MIR /NFL /NDL /NJH /NJS /NC /NS /NP
if errorlevel 8 (
    echo ERROR: Could not update the backend. Close EduGuard and retry.
    goto :fail
)
rem The app serves public assets from the standalone tree; this old copy is redundant.
if exist "dist\EduGuard\frontend\public" rmdir /s /q "dist\EduGuard\frontend\public"
rem Remove the legacy backend executable after the replacement folder is in place.
if exist "dist\EduGuard\EduGuardBackend.exe" del /f /q "dist\EduGuard\EduGuardBackend.exe"
if not exist "data\figshare_bloom_v1_val.csv" (
    echo ERROR: Required Bloom validation split is missing from source data.
    goto :fail
)
if not exist "dist\EduGuard\data" mkdir "dist\EduGuard\data"
copy /B /Y "data\figshare_bloom_v1_val.csv" "dist\EduGuard\data\figshare_bloom_v1_val.csv" >nul || goto :fail
"%PY%" -c "import hashlib,pathlib,sys; a=pathlib.Path('data/figshare_bloom_v1_val.csv').read_bytes(); b=pathlib.Path('dist/EduGuard/data/figshare_bloom_v1_val.csv').read_bytes(); sys.exit(0 if hashlib.sha256(a).digest()==hashlib.sha256(b).digest() else 1)"
if errorlevel 1 (
    echo ERROR: Packaged validation split hash does not match the source validation split.
    goto :fail
)
if "%SECURE_COORDINATOR%"=="1" powershell -NoProfile -ExecutionPolicy Bypass -File "scripts\set_demo_mode.ps1" -Path "dist\EduGuard\.env" -Mode false
if errorlevel 1 goto :fail

echo [5/5] Checking package files and preserved local settings...
for %%F in (
    "EduGuard.exe"
    "node.exe"
    "backend\EduGuardBackend.exe"
    "backend\_internal"
    "proxy\caddy.exe"
    "proxy\CADDY-LICENSE.txt"
    "deploy\federated\Caddyfile.example"
    "scripts\configure_federation_key.ps1"
    "scripts\start_federated_proxy.ps1"
    "scripts\verify_federation_tls.ps1"
    "frontend\.next\standalone\server.js"
    "frontend\.next\standalone\.next\static"
    "frontend\.next\standalone\public"
    "data\figshare_bloom_v1_val.csv"
    ".env"
) do (
    if not exist "dist\EduGuard\%%~F" (
        echo ERROR: missing from package: dist\EduGuard\%%~F
        goto :fail
    )
)

echo.
echo UPDATE COMPLETED. Frontend, backend, and HTTPS proxy files are current.
echo Local settings, access codes, user data, and models were preserved.
echo Start: dist\EduGuard\EduGuard.exe
if "%NO_PAUSE%"=="0" pause
exit /b 0

:fail
echo.
echo UPDATE FAILED.
if "%NO_PAUSE%"=="0" pause
exit /b 1
