@echo off
rem Uso: INICIAR_CAPTURA.bat "C:\Users\...\BIaaS\mapeamentos\AG2612300001" [-Processo nome_do_programa]
title BIaaS - captura de telas (deixe aberta; feche para encerrar)
:loop
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0agente_captura.ps1" -Pasta "%~1" %2 %3
if errorlevel 3 goto loop
echo.
echo A captura foi encerrada.
pause
