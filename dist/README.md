# Windows distribution build

`dist/` is the generated Windows release output. The original build contains roughly 5.9 GB across the portable app, standalone backend, bundled models, and `EduGuard.zip`. The build output itself is not committed here: GitHub rejects regular Git files over 100 MiB, and the archive alone is over 2 GiB. The accompanying `manifest.json` inventories the large local build assets and provides SHA-256 fingerprints.

To recreate the package, use the build inputs in the repository root (`build_exe.bat`, `update_dist.bat`, and the PyInstaller `.spec` files), install the documented build dependencies, and supply the expected model files under the configured model paths. Then run from Windows:

```bat
build_exe.bat --no-pause
```

This regenerates `dist/EduGuard/`. `update_dist.bat --no-pause` updates an existing package. See `docs/distribution.md` and `docs/federated_windows_setup.md`. Build outputs and model binaries remain ignored by Git.

If the exact prebuilt binaries need to be hosted with this source, use a release asset or a separately authorized large-file host; do not add the generated files to ordinary Git history.
