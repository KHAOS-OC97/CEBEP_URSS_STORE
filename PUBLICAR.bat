@echo off
cd /d "%~dp0"
if not exist "%USERPROFILE%\cebep-chave-privada.dat" (echo Chave de assinatura nao encontrada neste PC. Nada foi feito. & pause & exit /b 1)
powershell -NoProfile -ExecutionPolicy Bypass -File ".\assinar.ps1"
if errorlevel 1 (echo Falhou. Tire um print desta janela. & pause & exit /b 1)
copy /y "CEBEP-URSS-Store.exe" "release\" >nul
explorer release
start "" "https://github.com/KHAOS-OC97/CEBEP_URSS_STORE/releases/new"
echo Arraste os 4 arquivos da pasta "release" para a pagina que abriu.
pause
