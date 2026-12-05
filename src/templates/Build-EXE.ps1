# =====================================================================
#  Компилятор ServiceUSB-Builder.exe (через PS2EXE)
#  Работает и локально на Windows, и автоматически в GitHub Actions
# =====================================================================
param(
    [string]$Version = '__APP_VERSION__',
    [string]$OutputExe = 'ServiceUSB-Builder.exe'
)

$ErrorActionPreference = 'Stop'
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $Here) { $Here = (Get-Location).Path }

Write-Host "=== Сборка ServiceUSB-Builder.exe (v$Version) ===" -ForegroundColor Cyan

if (-not (Get-Module -ListAvailable -Name ps2exe)) {
    Write-Host "Устанавливаю модуль ps2exe из PowerShell Gallery..." -ForegroundColor Yellow
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}
    Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force -Scope CurrentUser -ErrorAction SilentlyContinue | Out-Null
    Install-Module -Name ps2exe -Scope CurrentUser -Force -AllowClobber
}
Import-Module ps2exe

function Encode-FileGzBase64($filePath) {
    $bytes = [System.IO.File]::ReadAllBytes($filePath)
    $ms = New-Object System.IO.MemoryStream
    $gz = New-Object System.IO.Compression.GZipStream($ms, [System.IO.Compression.CompressionMode]::Compress)
    $gz.Write($bytes, 0, $bytes.Length)
    $gz.Close()
    return [Convert]::ToBase64String($ms.ToArray())
}

$guiSrc = Join-Path $Here 'ServiceUSB-GUI.ps1'
$buildSrc = Join-Path $Here 'Build-ServiceUSB.ps1'
$toolsSrc = Join-Path $Here 'tools.json'
$guideSrc = Join-Path $Here 'Справочник сервисника.html'

if (-not (Test-Path $guiSrc)) { throw "Не найден ServiceUSB-GUI.ps1" }

$bBuild = if (Test-Path $buildSrc) { Encode-FileGzBase64 $buildSrc } else { '' }
$bTools = if (Test-Path $toolsSrc) { Encode-FileGzBase64 $toolsSrc } else { '' }
$bGuide = if (Test-Path $guideSrc) { Encode-FileGzBase64 $guideSrc } else { '' }

$bootstrapTemplate = @'
# Автораспаковка недостающих файлов при первом запуске автономного EXE
$__exeDir = [System.IO.Path]::GetDirectoryName([System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName)
function __UnpackGzFile($b64, $destName) {
    if ([string]::IsNullOrWhiteSpace($b64)) { return }
    $target = Join-Path $__exeDir $destName
    if (Test-Path $target) { return }
    $raw = [Convert]::FromBase64String($b64)
    $inMs = New-Object System.IO.MemoryStream(,$raw)
    $gz = New-Object System.IO.Compression.GZipStream($inMs, [System.IO.Compression.CompressionMode]::Decompress)
    $outFs = [System.IO.File]::Create($target)
    $gz.CopyTo($outFs)
    $outFs.Close(); $gz.Close(); $inMs.Close()
}
__UnpackGzFile '__B64_BUILD__' 'Build-ServiceUSB.ps1'
__UnpackGzFile '__B64_TOOLS__' 'tools.json'
__UnpackGzFile '__B64_GUIDE__' 'Справочник сервисника.html'

'@
$bootstrap = $bootstrapTemplate.Replace('__B64_BUILD__', $bBuild).Replace('__B64_TOOLS__', $bTools).Replace('__B64_GUIDE__', $bGuide)

$guiBody = Get-Content $guiSrc -Raw -Encoding UTF8
$compiledInput = Join-Path $Here '_ServiceUSB-Compiled.ps1'
$enc = New-Object System.Text.UTF8Encoding($true)
[System.IO.File]::WriteAllText($compiledInput, ($bootstrap + "`r`n" + $guiBody), $enc)

$exeOut = Join-Path $Here $OutputExe
$ver4 = if ($Version -match '^\d+\.\d+\.\d+$') { "$Version.0" } else { '2.1.0.0' }

Invoke-ps2exe -inputFile $compiledInput -outputFile $exeOut -noConsole -STA -requireAdmin -supportOS -longPaths -title 'ServiceUSB Studio PRO' -description 'ServiceUSB Studio PRO — Сборщик флешки сервисника' -version $ver4
Remove-Item $compiledInput -Force -ErrorAction SilentlyContinue

$zipOut = Join-Path $Here 'ServiceUSB-Builder-Portable.zip'
if (Test-Path $zipOut) { Remove-Item $zipOut -Force }
$packFiles = @($exeOut, $buildSrc, $toolsSrc, $guideSrc, (Join-Path $Here 'Start-GUI.bat'), (Join-Path $Here 'Start.bat'), (Join-Path $Here 'README.txt')) | Where-Object { Test-Path $_ }
Compress-Archive -Path $packFiles -DestinationPath $zipOut -Force

Write-Host "Готово!" -ForegroundColor Green
Write-Host "  EXE: $exeOut" -ForegroundColor White
Write-Host "  ZIP: $zipOut" -ForegroundColor White
