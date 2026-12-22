# Copies a built .prg into GARMIN\Apps on a Garmin watch connected over USB (MTP).
# Usage: powershell -ExecutionPolicy Bypass -File scripts\install_to_watch.ps1 <path-to.prg>
param([Parameter(Mandatory = $true)][string]$Prg)

$ErrorActionPreference = 'Stop'
$Prg = (Resolve-Path $Prg).Path
$name = Split-Path $Prg -Leaf
$shell = New-Object -ComObject Shell.Application
$device = $shell.NameSpace(17).Items() | Where-Object { $_.Name -match 'Venu|Garmin' } | Select-Object -First 1
if (-not $device) { Write-Error 'The watch is not connected.' }
$storage = $device.GetFolder.Items() | Select-Object -First 1
$garmin = $storage.GetFolder.Items() | Where-Object Name -eq 'GARMIN'
$apps = $garmin.GetFolder.Items() | Where-Object Name -eq 'Apps'
if (-not $apps) { Write-Error 'Folder GARMIN\Apps was not found.' }

$base = [IO.Path]::GetFileNameWithoutExtension($name)
$want = (Get-Item $Prg).Length
$src = $shell.NameSpace((Split-Path $Prg -Parent)).Items() | Where-Object { $_.Path -eq $Prg } | Select-Object -First 1

function Get-OnWatch { $apps.GetFolder.Items() | Where-Object { $_.Name -eq $name -or $_.Name -eq $base } | Select-Object -First 1 }

# MTP copies do not always replace an existing file, so copy and then check the size; retry once after deleting.
for ($attempt = 1; $attempt -le 2; $attempt++) {
    $apps.GetFolder.CopyHere($src, 0x14)
    $size = $null
    for ($i = 0; $i -lt 40; $i++) {
        Start-Sleep -Milliseconds 500
        $f = Get-OnWatch
        if ($f) { $size = $f.ExtendedProperty('System.Size') }
        if ($size -eq $want) { break }
    }
    if ($size -eq $want) { Write-Host "Installed: GARMIN\Apps\$name ($size bytes)"; exit 0 }
    $f = Get-OnWatch
    if ($f) {
        $f.InvokeVerb('delete')
        for ($i = 0; $i -lt 20 -and (Get-OnWatch); $i++) { Start-Sleep -Milliseconds 500 }
    }
}
Write-Error "The file size on the watch ($size) differs from the local file ($want)."
