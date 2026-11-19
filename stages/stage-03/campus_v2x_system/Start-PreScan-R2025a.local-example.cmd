@echo off
setlocal
rem Example launcher: edit the three installation variables for your machine.
rem Use an ASCII-only checkout/experiment path for the verified R2025a workflow.
if not defined PRESCAN_ROOT set "PRESCAN_ROOT=D:\PreScan8.50\PreScan_8.5.0"
if not defined MATLABHOME set "MATLABHOME=C:\Program Files\MATLAB\R2025a"
if not defined MW_MINGW64_LOC (
    echo Set MW_MINGW64_LOC to your MinGW 8.1 installation before running this script.
    exit /b 1
)
set "ROOT=%PRESCAN_ROOT%"
set "PRESCAN=%ROOT%"
set "PRESCANDATA=%ROOT%"
set "PRESCANBUILD=%ROOT%"
set "PRESCANCOREBUILD=%ROOT%"
set "EXPREPOS=%~dp0experiments"
set "PATH=%ROOT%\bin;%MW_MINGW64_LOC%\bin;%MATLABHOME%\bin;%PATH%"
echo Starting PreScan 8.5 and MATLAB R2025a with the verified compatibility environment.
echo If PreScan Process Manager is already running, close it first so it can inherit MW_MINGW64_LOC.
start "" "%ROOT%\bin\PreScanStart.exe" -gui_sim_sl
endlocal
