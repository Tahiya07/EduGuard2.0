@echo off
setlocal EnableExtensions
cd /d "%~dp0"

rem Builds the portable EduGuard package in dist\EduGuard\:
rem   EduGuard.exe            launcher (starts frontend + backend, opens the browser)
rem   node.exe                Node runtime for the Next.js frontend
rem   backend\                EduGuardBackend.exe + its _internal\ libraries (folder build)
rem   frontend\               Next.js standalone server + static + public assets
rem   models\                 v3.9 GGUF generator, FedProx Bloom classifier, BGE encoder
rem   tesseract\              (optional) Tesseract OCR, copied if installed on this PC
rem   .env                    defaults (the launcher sets the same values explicitly)
rem Usage: build_exe.bat [--secure-coordinator] [--no-pause]

set "NO_PAUSE=0"
set "SECURE_COORDINATOR=0"
:parse_args
if /i "%~1"=="--no-pause" set "NO_PAUSE=1"
if /i "%~1"=="--secure-coordinator" set "SECURE_COORDINATOR=1"
if "%~1"=="" goto :args_done
shift
goto :parse_args
:args_done
if "%SECURE_COORDINATOR%"=="1" (set "DEMO_MODE_VALUE=false") else (set "DEMO_MODE_VALUE=true")

echo ========================================
echo       Building EduGuard - Portable
echo ========================================
echo.

rem ---- Step 0: required build inputs ---------------------------------------------------------
rem PyInstaller recreates dist\EduGuard and cannot remove files held open by a running portable app.
powershell -NoProfile -ExecutionPolicy Bypass -Command "$r=[IO.Path]::GetFullPath('.\dist\EduGuard')+'\'; $p=Get-CimInstance Win32_Process | Where-Object { $_.ExecutablePath -and $_.ExecutablePath.StartsWith($r,[StringComparison]::OrdinalIgnoreCase) }; if ($p) { Write-Host 'Close the running EduGuard app before rebuilding:'; $p | Select-Object ProcessId,Name,ExecutablePath | Format-Table -AutoSize; exit 1 }"
if errorlevel 1 (
    echo ERROR: EduGuard is running from dist\EduGuard. Close it and run this build again.
    goto :fail
)
rem Build and package only with the CPU-only .venv-build environment.
set "PY=.venv-build\Scripts\python.exe"
if not exist "%PY%" (
    echo ERROR: .venv-build not found. Create it and install the build dependencies there.
    goto :fail
)
"%PY%" -c "import PyInstaller" 2>nul
if errorlevel 1 (
    echo ERROR: PyInstaller is not installed in %PY%. Run: %PY% -m pip install pyinstaller
    goto :fail
)
"%PY%" -c "import pandas,sklearn.metrics,scipy"
if errorlevel 1 (
    echo ERROR: The build environment needs pandas, scikit-learn, and SciPy for federated training and evaluation.
    echo Install the versions from requirements.txt into .venv-build, then retry.
    goto :fail
)
rem Import the native llama.cpp runtime before packaging. A failed optional import in models.py
rem otherwise lets PyInstaller produce an app where Bloom works but every GGUF feature fails.
"%PY%" -c "import llama_cpp; from llama_cpp import Llama; from pathlib import Path; p=Path(llama_cpp.__file__).parent/'lib'; required=['llama.dll','ggml.dll','ggml-base.dll','ggml-cpu.dll']; missing=[n for n in required if not (p/n).is_file()]; assert not missing, 'Missing llama.cpp DLLs: '+', '.join(missing); print('llama-cpp-python', llama_cpp.__version__, 'native runtime ready')"
if errorlevel 1 (
    echo ERROR: llama-cpp-python or its native llama.cpp DLLs cannot load in %PY%.
    echo Install a compatible CPU wheel and rebuild; refusing to create a Bloom-only package.
    goto :fail
)
"%PY%" -c "import torch, sys; sys.exit(0 if torch.version.cuda is None else 3)" 2>nul
if errorlevel 3 echo WARNING: %PY% has CUDA PyTorch; the package will be ~3.6 GB larger.
if not exist "frontend\node_modules\next\dist\bin\next" (
    echo ERROR: Frontend dependencies are missing. Run: cd frontend ^&^& npm ci
    goto :fail
)
if not exist "node.exe" (
    for /f "delims=" %%N in ('where node 2^>nul') do if not exist "node.exe" copy /Y "%%N" "node.exe" >nul
)

rem Package the pinned, checksum-verified Caddy reverse proxy used for LAN HTTPS.
powershell -NoProfile -ExecutionPolicy Bypass -File "scripts\ensure_caddy.ps1" -OutputDirectory "build\caddy"
if errorlevel 1 (
    echo ERROR: Could not download and verify the pinned Caddy Windows runtime.
    goto :fail
)
if not exist "node.exe" (
    echo ERROR: node.exe not found in the project root or on PATH. Install Node.js or copy node.exe here.
    goto :fail
)

rem ---- Step 1: Next.js standalone build ------------------------------------------------------
echo [1/8] Building Next.js frontend...
rem NEXT_PUBLIC_* values are baked in at build time; the launcher serves the API on 127.0.0.1:8000.
set "NEXT_PUBLIC_API_URL=http://127.0.0.1:8000"
if "%SECURE_COORDINATOR%"=="1" (set "NEXT_PUBLIC_EDUGUARD_DEMO_MODE=0") else (set "NEXT_PUBLIC_EDUGUARD_DEMO_MODE=1")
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
    echo ERROR: Next.js standalone server.js was not generated.
    goto :fail
)
if not exist "frontend\.next\standalone\.next\static" (
    echo ERROR: Standalone Next.js static assets are missing.
    goto :fail
)

rem ---- Step 2: backend (folder build) ---------------------------------------------------------
echo.
echo [2/8] Building backend (PyInstaller, this takes several minutes)...
"%PY%" -m PyInstaller --clean --noconfirm "EduGuardBackend.spec"
if errorlevel 1 (
    echo ERROR: Backend PyInstaller build failed.
    goto :fail
)
if not exist "dist\EduGuardBackend\EduGuardBackend.exe" (
    echo ERROR: dist\EduGuardBackend\EduGuardBackend.exe was not generated.
    goto :fail
)

rem ---- Step 3: launcher (recreates dist\EduGuard, so everything else is copied afterwards) -----
echo.
echo [3/8] Building EduGuard.exe launcher...
"%PY%" -m PyInstaller --clean --noconfirm "EduGuard.spec"
if errorlevel 1 (
    echo ERROR: Launcher PyInstaller build failed.
    goto :fail
)
if not exist "dist\EduGuard\EduGuard.exe" (
    echo ERROR: dist\EduGuard\EduGuard.exe was not generated.
    goto :fail
)
copy /Y "node.exe" "dist\EduGuard\node.exe" >nul || goto :fail

rem ---- Step 4: frontend ----------------------------------------------------------------------
echo.
echo [4/8] Copying standalone frontend...
robocopy "frontend\.next\standalone" "dist\EduGuard\frontend\.next\standalone" /MIR /NFL /NDL /NJH /NJS /NC /NS /NP
if errorlevel 8 (
    echo ERROR: Failed to copy standalone frontend.
    goto :fail
)
rem public\ is already inside the standalone build (npm run build copies it to .next\standalone\public),
rem which is the only copy server.js serves; a second copy next to it was 15 MB of duplicates.
if exist "dist\EduGuard\frontend\public" rmdir /s /q "dist\EduGuard\frontend\public"
if not exist "dist\EduGuard\frontend\.next\standalone\public" (
    echo ERROR: standalone build has no public\ folder. Run "npm run build" in frontend.
    goto :fail
)

rem ---- Step 5: models ------------------------------------------------------------------------
echo.
echo [5/8] Copying runtime models...
call "%~dp0scripts\copy_runtime_models.bat" "dist\EduGuard\models"
if errorlevel 1 (
    echo ERROR: Runtime model packaging failed.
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

rem ---- Step 6: backend folder ----------------------------------------------------------------
echo.
echo [6/8] Installing backend folder...
if exist "dist\EduGuard\EduGuardBackend.exe" del /q "dist\EduGuard\EduGuardBackend.exe"
robocopy "dist\EduGuardBackend" "dist\EduGuard\backend" /MIR /NFL /NDL /NJH /NJS /NC /NS /NP
if errorlevel 8 (
    echo ERROR: Could not copy the backend folder into dist\EduGuard\backend.
    goto :fail
)

rem ---- Step 7: optional Tesseract OCR (JPG/PNG uploads) ----------------------------------------
echo.
echo [7/8] Tesseract OCR...
set "TESS_SRC="
if exist "%ProgramFiles%\Tesseract-OCR\tesseract.exe" set "TESS_SRC=%ProgramFiles%\Tesseract-OCR"
if not defined TESS_SRC if exist "%ProgramFiles(x86)%\Tesseract-OCR\tesseract.exe" set "TESS_SRC=%ProgramFiles(x86)%\Tesseract-OCR"
if defined TESS_SRC (
    rem Runtime only: tesseract.exe, its DLLs and English/OSD data. Training tools, docs and Java
    rem viewers in the install are not needed.
    if exist "dist\EduGuard\tesseract" rmdir /s /q "dist\EduGuard\tesseract"
    robocopy "%TESS_SRC%" "dist\EduGuard\tesseract" tesseract.exe *.dll /NFL /NDL /NJH /NJS /NC /NS /NP
    if errorlevel 8 goto :tess_fail
    rem English only. osd.traineddata (10 MB) is for page-orientation detection (--psm 0/1), which EduGuard never uses.
    robocopy "%TESS_SRC%\tessdata" "dist\EduGuard\tesseract\tessdata" eng.traineddata /NFL /NDL /NJH /NJS /NC /NS /NP
    if errorlevel 8 goto :tess_fail
    for %%D in (configs tessconfigs) do if exist "%TESS_SRC%\tessdata\%%D" robocopy "%TESS_SRC%\tessdata\%%D" "dist\EduGuard\tesseract\tessdata\%%D" /E /NFL /NDL /NJH /NJS /NC /NS /NP
    if not exist "dist\EduGuard\tesseract\tesseract.exe" goto :tess_fail
    echo   bundled runtime from %TESS_SRC%
) else (
    echo   WARNING: Tesseract not installed on this PC; JPG/PNG uploads will need it on the target PC.
    echo            Install with: winget install --id UB-Mannheim.TesseractOCR --exact, then rebuild.
)

rem ---- Step 8: .env and verification ---------------------------------------------------------
echo.
echo [8/8] Writing .env, clearing local state, and verifying the package...
rem Never ship uploaded material: sessions created while testing the package hold users' notes.
if exist "dist\EduGuard\data\web_sessions" rmdir /s /q "dist\EduGuard\data\web_sessions"
rem Each downloaded copy must create its own local access codes and recovery key on first run.
if exist "dist\EduGuard\data\access_control.json" del /f /q "dist\EduGuard\data\access_control.json"
if not exist "dist\EduGuard\data" mkdir "dist\EduGuard\data"
if not exist "data\figshare_bloom_v1_val.csv" (
    echo ERROR: Required Bloom validation split is missing from source data.
    goto :fail
)
copy /B /Y "data\figshare_bloom_v1_val.csv" "dist\EduGuard\data\figshare_bloom_v1_val.csv" >nul || goto :fail
"%PY%" -c "import hashlib,pathlib,sys; a=pathlib.Path('data/figshare_bloom_v1_val.csv').read_bytes(); b=pathlib.Path('dist/EduGuard/data/figshare_bloom_v1_val.csv').read_bytes(); sys.exit(0 if hashlib.sha256(a).digest()==hashlib.sha256(b).digest() else 1)"
if errorlevel 1 (
    echo ERROR: Packaged validation split hash does not match the source validation split.
    goto :fail
)
(
    echo # Defaults for the packaged app. EduGuard.exe sets the same values when it starts the backend.
    echo EDUGUARD_DEMO_MODE=%DEMO_MODE_VALUE%
    echo OFFLINE_MODE=true
    echo HF_HUB_OFFLINE=1
    echo TRANSFORMERS_OFFLINE=1
    echo HF_DATASETS_OFFLINE=1
    echo BLOOM_MODEL_SIZE=0.5b
    echo BLOOM_MODEL_DIR=models/qwen_bloom_federated0.5B_fedprox_iid_r20_best_r20_merged
    echo BLOOM_USE_QUANTIZED=false
    echo GENERATOR_MODEL_PATH=models/gguf/qwen15b_multitask_eduguard_v3_9_q4_k_m.gguf
    echo GENERATOR_REWRITE_LORA_SCALE=0
    echo RETRIEVAL_ENCODER=bge-small
    echo GENERATOR_THREADS=8
    echo GENERATOR_CONTEXT_TOKENS=4096
    echo GENERATOR_ANSWER_TOKENS=160
    echo GENERATOR_SUMMARY_TOKENS=384
    echo GENERATOR_MODERATION_TOKENS=96
    echo GENERATOR_REWRITE_TOKENS=96
) > "dist\EduGuard\.env"

for %%F in (
    "EduGuard.exe"
    "node.exe"
    "backend\EduGuardBackend.exe"
    "backend\_internal"
    "backend\_internal\llama_cpp\lib\llama.dll"
    "backend\_internal\llama_cpp\lib\ggml.dll"
    "backend\_internal\llama_cpp\lib\ggml-base.dll"
    "backend\_internal\llama_cpp\lib\ggml-cpu.dll"
    "backend\_internal\experiments\multitask_bloom_rewrite\prompts.py"
    "frontend\.next\standalone\server.js"
    "frontend\.next\standalone\.next\static"
    "frontend\.next\standalone\public"
    "models\gguf\qwen15b_multitask_eduguard_v3_9_q4_k_m.gguf"
    "models\qwen_bloom_federated0.5B_fedprox_iid_r20_best_r20_merged\model.safetensors"
    "models\bge-small\model.safetensors"
    ".env"
    "data\figshare_bloom_v1_val.csv"
    "proxy\caddy.exe"
    "proxy\CADDY-LICENSE.txt"
    "deploy\federated\Caddyfile.example"
    "scripts\configure_federation_key.ps1"
    "scripts\start_federated_proxy.ps1"
    "scripts\verify_federation_tls.ps1"
) do (
    if not exist "dist\EduGuard\%%~F" (
        echo ERROR: missing from package: dist\EduGuard\%%~F
        goto :fail
    )
)

echo Verifying packaged federation dependencies...
"dist\EduGuard\backend\EduGuardBackend.exe" --verify-fl-runtime
if errorlevel 1 (
    echo ERROR: Packaged pandas, sklearn.metrics, or federated modules failed their import check.
    goto :fail
)

echo.
echo ========================================
echo BUILD COMPLETED - FILE CHECKS PASSED
echo ========================================
echo Package:  %CD%\dist\EduGuard\
echo Start:    dist\EduGuard\EduGuard.exe
echo Ship the whole dist\EduGuard folder (zip it); EduGuard.exe does not work on its own.
echo.
if "%NO_PAUSE%"=="0" pause
exit /b 0

:tess_fail
echo ERROR: Could not copy Tesseract.
goto :fail

:fail
echo.
echo BUILD FAILED.
if "%NO_PAUSE%"=="0" pause
exit /b 1
