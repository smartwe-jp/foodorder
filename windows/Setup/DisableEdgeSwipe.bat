@echo off
setlocal
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\EdgeUI" /v AllowEdgeSwipe /t REG_DWORD /d 0 /f
if errorlevel 1 (
    echo Failed to set the policy. Run this file as administrator.
    pause
    exit /b 1
)
echo Edge swipe policy set for this device. Restart Windows to apply it.
pause
exit /b 0
