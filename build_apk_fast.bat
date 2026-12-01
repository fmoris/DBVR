@echo off
REM Iteracion rapida: deja el daemon Gradle caliente (sin gradlew --stop).
powershell.exe -NoExit -ExecutionPolicy Bypass -File "%~dp0build_apk.ps1" -Fast
