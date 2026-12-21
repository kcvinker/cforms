@echo off
setlocal
cd /d "%~dp0"
echo Building cforms.exe ...
c3c compile -o cforms builder\cforms_builder.c3 -l kernel32.lib -O2
if errorlevel 1 (
    echo Build failed.
    pause
    exit /b 1
)
echo Built cforms.exe
set /p ADD=Add this folder to User PATH? [Y/N]
if /i not "%ADD%"=="Y" goto done
powershell -NoProfile -Command "$dir='%~dp0'.TrimEnd('\'); $p=[Environment]::GetEnvironmentVariable('Path','User'); $parts=@(); if($p){$parts=$p -split ';'}; if($parts -contains $dir){Write-Host 'Already in User PATH'} else {[Environment]::SetEnvironmentVariable('Path', (($parts + $dir) -join ';'), 'User'); Write-Host 'Added to User PATH. Close and reopen terminal.'}"
:done
pause
