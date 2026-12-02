@echo off
REM Uso: build_apk.bat           → CLEAN (gradlew --stop al terminar)
REM      build_apk.bat -Fast     → FAST  (daemon caliente; o usa build_apk_fast.bat)
powershell.exe -NoExit -ExecutionPolicy Bypass -File "%~dp0build_apk.ps1" %*
