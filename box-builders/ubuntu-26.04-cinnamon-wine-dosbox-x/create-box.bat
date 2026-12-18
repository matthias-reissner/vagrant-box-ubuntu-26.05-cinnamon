@echo off
setlocal
cd /d "%~dp0"

where.exe packer >nul 2>nul
if errorlevel 1 (
    echo ERROR: Packer is not installed or is not on PATH.
    goto :failed
)

where.exe vagrant >nul 2>nul
if errorlevel 1 (
    echo ERROR: Vagrant is not installed or is not on PATH.
    goto :failed
)

if exist "%SystemRoot%\System32\OpenSSH\ssh-keygen.exe" set "PATH=%PATH%;%SystemRoot%\System32\OpenSSH"
where.exe ssh-keygen >nul 2>nul
if errorlevel 1 (
    echo ERROR: Windows OpenSSH Client ssh-keygen is not installed or is not on PATH.
    goto :failed
)

set "VBOX_DIR=%ProgramFiles%\Oracle\VirtualBox"
if not exist "%VBOX_DIR%\VBoxManage.exe" (
    echo ERROR: VirtualBox was not found at "%VBOX_DIR%".
    goto :failed
)
set "PATH=%PATH%;%VBOX_DIR%"

if not exist "output" mkdir "output"

echo Building the Ubuntu 26.04.1 Cinnamon, Wine, and DOSBox-X VirtualBox box...
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0build-box.ps1"
if errorlevel 1 (
    echo ERROR: Packer failed to build the box.
    goto :failed
)

echo Registering the box as ubuntu-26.04-cinnamon-wine-dosbox-x...
vagrant box add --force --name ubuntu-26.04-cinnamon-wine-dosbox-x "output\ubuntu-26.04-cinnamon-wine-dosbox-x.box"
if errorlevel 1 (
    echo ERROR: The box was built but could not be registered with Vagrant.
    goto :failed
)

echo.
echo Box built and registered as ubuntu-26.04-cinnamon-wine-dosbox-x.
echo Start it with: vagrant up --provider virtualbox
pause
exit /b 0

:failed
echo.
echo Fix the issue above and run create-box.bat again.
pause
exit /b 1
