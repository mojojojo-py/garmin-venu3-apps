# Builds one app folder with your signing key, developer_key.der in the repository root. Example: build_app.ps1 prayerapp PrayerTimes  ->  prayerapp\bin\PrayerTimes.prg
param([Parameter(Mandatory = $true)][string]$App, [Parameter(Mandatory = $true)][string]$Name)
$root = Split-Path $PSScriptRoot -Parent
$sdk = (Get-ChildItem "$env:APPDATA\Garmin\ConnectIQ\Sdks" -Directory | Sort-Object LastWriteTime | Select-Object -Last 1).FullName + '\bin'
New-Item -ItemType Directory -Force "$root\$App\bin" | Out-Null
& "$sdk\monkeyc.bat" -f "$root\$App\monkey.jungle" -d venu3 -o "$root\$App\bin\$Name.prg" -y "$root\developer_key.der" -w
exit $LASTEXITCODE
