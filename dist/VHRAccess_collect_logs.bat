@echo off
rem Collects the VHRAccess logs into a ZIP file with date and time on the desktop
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
 "$d = Get-Date -Format 'yyyy-MM-dd_HH-mm';" ^
 "$t = Join-Path $env:TEMP ('VHRAccess_logs_' + $d); New-Item -ItemType Directory -Force -Path $t | Out-Null;" ^
 "foreach ($f in @('VHRAccess\*.log','VHRAccess\VHRAccess.ini','VHRAccess\VHRAccessVoices.txt')) { Copy-Item $f $t -ErrorAction SilentlyContinue };" ^
 "if (Test-Path 'VHRAccess\Protokolle') { Copy-Item 'VHRAccess\Protokolle' (Join-Path $t 'Protokolle') -Recurse -ErrorAction SilentlyContinue };" ^
 "$l = Join-Path $env:LOCALAPPDATA 'VHRAccess'; if (Test-Path $l) { Copy-Item $l (Join-Path $t 'LocalAppData') -Recurse -ErrorAction SilentlyContinue };" ^
 "Get-ChildItem . -Filter 'data.win*' | ForEach-Object { $_.Name + ' ' + $_.Length + ' ' + $_.LastWriteTime } | Out-File (Join-Path $t 'game_folder.txt');" ^
 "$z = Join-Path ([Environment]::GetFolderPath('Desktop')) ('VHRAccess_logs_' + $d + '.zip');" ^
 "Compress-Archive -Path (Join-Path $t '*') -DestinationPath $z -Force; Remove-Item $t -Recurse -Force;" ^
 "Write-Host ('Done: ' + $z)"
pause
