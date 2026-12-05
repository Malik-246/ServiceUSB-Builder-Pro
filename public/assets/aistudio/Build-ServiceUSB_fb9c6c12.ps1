# =====================================================================
#  ФЛЕШКА СЕРВИСНИКА PRO v2.1 — автоматический сборщик с паузой и уведомлениями
#  Ventoy + Fido Windows ISO + Winget + Aria2 + Curl (-C -) + Пауза/Продолжение
#  Сгенерировано в ServiceUSB Studio
# =====================================================================

param(
    [ValidateSet('1','2','3','4','')]
    [string]$Mode = '',
    [int]$DiskNumber = -1,
    [string]$TargetDrive = '',
    [string]$TargetPath = '',
    [switch]$Gpt,
    [switch]$NoPrompt,
    [switch]$Resume
)

$ErrorActionPreference = 'Stop'
$ProgressPreference    = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$OutputEncoding = [System.Text.Encoding]::UTF8
try { [Console]::InputEncoding  = [System.Text.Encoding]::UTF8 } catch {}
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
try { [Console]::Title = 'ServiceUSB Builder PRO v2.1' } catch {}

$Here          = Split-Path -Parent $MyInvocation.MyCommand.Path
$UA            = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0 Safari/537.36'
$HasCurl       = [bool](Get-Command curl.exe -ErrorAction SilentlyContinue)
$HasWinget     = [bool](Get-Command winget.exe -ErrorAction SilentlyContinue)
$IsGuiChild    = ($env:SUSB_GUI -eq '1')
$Stopwatch     = [System.Diagnostics.Stopwatch]::StartNew()
$HerePauseFlag = Join-Path $Here 'pause.flag'
$HereSession   = Join-Path $Here 'last-session.json'
$HereStatus    = Join-Path $Here 'live-status.json'
$script:TargetPauseFlag = ''
$script:PauseRequested  = $false

Get-ChildItem $Here -Recurse -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue
if (Test-Path $HerePauseFlag) { Remove-Item $HerePauseFlag -Force -ErrorAction SilentlyContinue }

function Say($text, $color = 'Gray') { Write-Host $text -ForegroundColor $color }
function Title($text) {
    Say ''
    Say ('=' * 66) 'DarkCyan'
    Say "  $text" 'Cyan'
    Say ('=' * 66) 'DarkCyan'
}

function Ask-YesNo($question, $default = $true) {
    if ($NoPrompt) { return $default }
    $hint = if ($default) { '[Д/н]' } else { '[д/Н]' }
    $a = Read-Host "$question $hint"
    if ([string]::IsNullOrWhiteSpace($a)) { return $default }
    return ($a -match '^(д|y|да|yes)')
}

function Test-PauseRequested {
    if ($script:PauseRequested) { return $true }
    if (Test-Path $HerePauseFlag) {
        $script:PauseRequested = $true
        return $true
    }
    if ($script:TargetPauseFlag -and (Test-Path $script:TargetPauseFlag)) {
        $script:PauseRequested = $true
        return $true
    }
    try {
        if ([Console]::KeyAvailable) {
            $k = [Console]::ReadKey($true)
            if ($k.Key -eq [ConsoleKey]::P -or $k.KeyChar -eq 'p' -or $k.KeyChar -eq 'P' -or $k.KeyChar -eq 'з' -or $k.KeyChar -eq 'З') {
                $script:PauseRequested = $true
                return $true
            }
        }
    } catch {}
    return $false
}

function Save-SessionCheckpoint($targetRoot, $modeVal, $statusVal, $doneCount, $totalCount, $lastToolName) {
    try {
        $elapsedSec = [int]$Stopwatch.Elapsed.TotalSeconds
        $obj = @{
            status       = $statusVal
            mode         = $modeVal
            target       = $targetRoot
            doneCount    = $doneCount
            totalCount   = $totalCount
            lastTool     = $lastToolName
            elapsedSec   = $elapsedSec
            pausedAt     = (Get-Date -Format 'dd.MM.yyyy HH:mm')
        }
        $json = $obj | ConvertTo-Json -Depth 4
        $json | Set-Content $HereSession -Encoding UTF8
        if ($targetRoot) {
            $bDir = Join-Path $targetRoot '_Builder'
            if (-not (Test-Path $bDir)) { New-Item -ItemType Directory $bDir -Force | Out-Null }
            $json | Set-Content (Join-Path $bDir 'session.json') -Encoding UTF8
        }
    } catch {}
}

function Write-GuiStatus($targetRoot, $pct, $currentName, $doneCount, $totalCount, $stateLabel) {
    try {
        $obj = @{
            percent     = $pct
            current     = $currentName
            doneCount   = $doneCount
            totalCount  = $totalCount
            state       = $stateLabel
            target      = $targetRoot
            updatedAt   = (Get-Date -Format 'HH:mm:ss')
        }
        $json = $obj | ConvertTo-Json -Depth 3
        $json | Set-Content $HereStatus -Encoding UTF8
        if ($targetRoot) {
            $bDir = Join-Path $targetRoot '_Builder'
            if (Test-Path $bDir) {
                $json | Set-Content (Join-Path $bDir 'status.json') -Encoding UTF8
            }
        }
    } catch {}
}

# ---------- Конфиг ----------
$cfgPath = Join-Path $Here 'tools.json'
if (-not (Test-Path $cfgPath)) { throw "Файл tools.json не найден рядом со скриптом." }
$cfg = Get-Content $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json

$RefreshDays = if ($cfg.refresh_days) { [int]$cfg.refresh_days } else { 30 }
$ResumeCurl  = if ($null -ne $cfg.engine.resume_with_curl) { [bool]$cfg.engine.resume_with_curl } else { $true }
$UseAria2    = if ($null -ne $cfg.engine.use_aria2_for_large_files) { [bool]$cfg.engine.use_aria2_for_large_files } else { $true }
$RetryLimit  = if ($cfg.engine.auto_retry_count) { [int]$cfg.engine.auto_retry_count } else { 3 }

# ---------- Система уведомлений ----------
function Send-WinToast($title, $body) {
    try {
        [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
        [Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] | Out-Null
        $safeTitle = [Security.SecurityElement]::Escape($title)
        $safeBody  = [Security.SecurityElement]::Escape($body)
        $xmlStr = "<toast><visual><binding template='ToastGeneric'><text>$safeTitle</text><text>$safeBody</text></binding></visual></toast>"
        $doc = New-Object Windows.Data.Xml.Dom.XmlDocument
        $doc.LoadXml($xmlStr)
        $toast = New-Object Windows.UI.Notifications.ToastNotification $doc
        $appId = '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe'
        [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($appId).Show($toast)
    } catch {
        try {
            Add-Type -AssemblyName System.Windows.Forms -ErrorAction SilentlyContinue
            $n = New-Object System.Windows.Forms.NotifyIcon
            $n.Icon = [System.Drawing.SystemIcons]::Information
            $n.BalloonTipTitle = $title
            $n.BalloonTipText  = $body
            $n.Visible = $true
            $n.ShowBalloonTip(7000)
        } catch {}
    }
}

function Send-CompletionNotifications($title, $summaryText, $isError = $false) {
    $nCfg = $cfg.notifications
    $doToast = if ($null -ne $nCfg.windows_toast) { [bool]$nCfg.windows_toast } else { $true }
    $doSound = if ($null -ne $nCfg.sound_chime)   { [bool]$nCfg.sound_chime }   else { $true }
    $doVoice = if ($null -ne $nCfg.voice_announcement) { [bool]$nCfg.voice_announcement } else { $false }

    if ($doToast) { Send-WinToast $title $summaryText }
    if ($doSound) {
        try {
            [System.Media.SystemSounds]::Asterisk.Play()
            [Console]::Beep(523, 120); [Console]::Beep(659, 120); [Console]::Beep(784, 180)
        } catch {}
    }
    if ($doVoice) {
        try {
            Add-Type -AssemblyName System.Speech -ErrorAction SilentlyContinue
            $synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
            $synth.SpeakAsync($summaryText) | Out-Null
        } catch {}
    }

    $tgOn = if ($null -ne $nCfg.telegram_enabled) { [bool]$nCfg.telegram_enabled } else { $false }
    $tgT  = if ($nCfg.telegram_bot_token) { $nCfg.telegram_bot_token } else { '' }
    $tgC  = if ($nCfg.telegram_chat_id)   { $nCfg.telegram_chat_id }   else { '' }
    if ($tgOn -and $tgT -and $tgC) {
        try {
            $tgPayload = @{ chat_id = $tgC; text = "[$title]`n$summaryText" } | ConvertTo-Json
            Invoke-RestMethod -Uri "https://api.telegram.org/bot$tgT/sendMessage" -Method Post -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($tgPayload)) | Out-Null
            Say '  [Уведомление] Отправлено в Telegram' 'DarkCyan'
        } catch { Say "  [Уведомление] Ошибка Telegram: $($_.Exception.Message)" 'DarkYellow' }
    }

    $ntfyOn = if ($null -ne $nCfg.ntfy_enabled) { [bool]$nCfg.ntfy_enabled } else { $false }
    $ntfyT  = if ($nCfg.ntfy_topic) { $nCfg.ntfy_topic } else { 'serviceusb-alerts' }
    if ($ntfyOn -and $ntfyT) {
        try {
            Invoke-RestMethod -Uri "https://ntfy.sh/$ntfyT" -Method Post -Headers @{ 'Title' = $title } -Body ([Text.Encoding]::UTF8.GetBytes($summaryText)) | Out-Null
            Say '  [Уведомление] Отправлено в ntfy.sh' 'DarkCyan'
        } catch { Say "  [Уведомление] Ошибка ntfy.sh: $($_.Exception.Message)" 'DarkYellow' }
    }

    $whOn  = if ($null -ne $nCfg.webhook_enabled) { [bool]$nCfg.webhook_enabled } else { $false }
    $whUrl = if ($nCfg.webhook_url) { $nCfg.webhook_url } else { '' }
    if ($whOn -and $whUrl) {
        try {
            $whBody = @{ title = $title; text = $summaryText; content = "**$title**`n$summaryText"; isError = $isError } | ConvertTo-Json
            Invoke-RestMethod -Uri $whUrl -Method Post -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($whBody)) | Out-Null
            Say '  [Уведомление] Отправлено на Webhook' 'DarkCyan'
        } catch { Say "  [Уведомление] Ошибка Webhook: $($_.Exception.Message)" 'DarkYellow' }
    }
}

# ---------- Загрузка файлов с докачкой (-C -), паузой и aria2 ----------
function Test-IsHtml($file) {
    $fs = [IO.File]::OpenRead($file)
    try { $buf = New-Object byte[] 512; $n = $fs.Read($buf, 0, 512) } finally { $fs.Close() }
    $head = [Text.Encoding]::ASCII.GetString($buf, 0, $n).TrimStart().ToLower()
    return ($head.StartsWith('<!doctype html') -or $head.StartsWith('<html') -or $head.StartsWith('<head'))
}

function Invoke-ProcessWithPause($exePath, $argArray) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $exePath
    $escapedArgs = @()
    foreach ($a in $argArray) {
        $s = [string]$a
        if ($s -match '[\s"]') {
            $escapedArgs += ('"' + ($s -replace '"', '\"') + '"')
        } else {
            $escapedArgs += $s
        }
    }
    $psi.Arguments = ($escapedArgs -join ' ')
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $IsGuiChild
    $proc = [System.Diagnostics.Process]::Start($psi)
    while (-not $proc.HasExited) {
        if (Test-PauseRequested) {
            try { $proc.Kill() } catch {}
            Start-Sleep -Milliseconds 300
            throw '__PAUSE_REQUESTED__'
        }
        Start-Sleep -Milliseconds 250
    }
    return $proc.ExitCode
}

function Ensure-7Zip {
    $cmd7z = Get-Command '7z.exe' -ErrorAction SilentlyContinue
    if ($cmd7z) { return $cmd7z.Source }
    foreach ($p in @(
        (Join-Path $env:ProgramFiles '7-Zip\7z.exe'),
        (Join-Path ${env:ProgramFiles(x86)} '7-Zip\7z.exe'),
        (Join-Path $env:TEMP 'ServiceUSB-7zip\7z.exe')
    )) {
        if ($p -and (Test-Path $p)) { return $p }
    }
    $sevenDir = Join-Path $env:TEMP 'ServiceUSB-7zip'
    New-Item -ItemType Directory $sevenDir -Force | Out-Null
    $a = Get-GithubAsset 'ip7z/7zip' '^7z\d+-x64\.exe$'
    $inst = Join-Path $sevenDir $a.File
    if (-not (Test-Path $inst)) { Get-WebFile $a.Url $inst }
    Start-Process -FilePath $inst -ArgumentList @('/S', "/D=$sevenDir") -Wait -WindowStyle Hidden | Out-Null
    $exe = Join-Path $sevenDir '7z.exe'
    if (-not (Test-Path $exe)) { throw '7z.exe не найден после установки 7-Zip' }
    return $exe
}

function Expand-AnyArchive($archivePath, $destDir) {
    if (Test-Path $destDir) { Remove-Item $destDir -Recurse -Force }
    New-Item -ItemType Directory $destDir -Force | Out-Null
    if ($archivePath -match '\.zip$') {
        try {
            Expand-Archive -Path $archivePath -DestinationPath $destDir -Force
            return
        } catch {}
    }
    try {
        $sz = Ensure-7Zip
        $code = Invoke-ProcessWithPause $sz @('x', "-o$destDir", '-y', $archivePath)
        if ($code -eq 0) { return }
        throw "7z код $code"
    } catch {
        if ($_.Exception.Message -eq '__PAUSE_REQUESTED__') { throw '__PAUSE_REQUESTED__' }
        if (Get-Command 'tar.exe' -ErrorAction SilentlyContinue) {
            $tCode = Invoke-ProcessWithPause 'tar.exe' @('-xf', $archivePath, '-C', $destDir)
            if ($tCode -eq 0) { return }
        }
        throw "Не удалось распаковать архив $($archivePath): $($_.Exception.Message)"
    }
}

function Ensure-Aria2 {
    $ariaDir = Join-Path $env:TEMP 'ServiceUSB-aria2'
    $exe = Get-ChildItem $ariaDir -Recurse -Filter 'aria2c.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($exe) { return $exe.FullName }
    New-Item -ItemType Directory $ariaDir -Force | Out-Null
    $a = Get-GithubAsset 'aria2/aria2' 'win-64bit-build1\.zip$'
    $zip = Join-Path $ariaDir $a.File
    Get-WebFile $a.Url $zip
    Expand-Archive $zip $ariaDir -Force
    $exe = Get-ChildItem $ariaDir -Recurse -Filter 'aria2c.exe' | Select-Object -First 1
    if (-not $exe) { throw 'aria2c.exe не найден' }
    return $exe.FullName
}

function Ensure-Fido {
    $fidoPath = Join-Path $env:TEMP 'ServiceUSB-Fido.ps1'
    if (-not (Test-Path $fidoPath) -or ((Get-Date) - (Get-Item $fidoPath).LastWriteTime).TotalDays -gt 7) {
        Get-WebFile 'https://raw.githubusercontent.com/pbatard/Fido/master/Fido.ps1' $fidoPath
    }
    return $fidoPath
}

function Get-WebFile($url, $outFile, $referer = '') {
    $tmp = "$outFile.part"
    $lastErr = ''
    $sendReferer = (-not [string]::IsNullOrWhiteSpace($referer)) -and ($url -notmatch 'sourceforge\.net')
    foreach ($agent in @('Wget/1.21.4', $UA)) {
        for ($attempt = 1; $attempt -le $RetryLimit; $attempt++) {
            if (Test-PauseRequested) { throw '__PAUSE_REQUESTED__' }
            try {
                if ($HasCurl) {
                    $curlArgs = @('-L', '--fail', '--retry', '3', '--retry-delay', '3', '--connect-timeout', '30', '-A', $agent)
                    if ($IsGuiChild) { $curlArgs += '-sS' }
                    if ($sendReferer) { $curlArgs += @('-e', $referer) }
                    if ($ResumeCurl -and (Test-Path $tmp)) {
                        $curlArgs += @('-C', '-')
                    }
                    $curlArgs += @('-o', $tmp, $url)
                    $code = Invoke-ProcessWithPause 'curl.exe' $curlArgs
                    if ($code -ne 0) {
                        if (($code -eq 33 -or $code -eq 22) -and (Test-Path $tmp)) {
                            Remove-Item $tmp -Force
                        }
                        throw "curl код $code"
                    }
                } else {
                    if (Test-Path $tmp) { Remove-Item $tmp -Force }
                    $hdrs = @{}
                    if ($sendReferer) { $hdrs['Referer'] = $referer }
                    Invoke-WebRequest -Uri $url -OutFile $tmp -UserAgent $agent -Headers $hdrs -UseBasicParsing
                }
                if ((Get-Item $tmp).Length -lt 10KB) { throw 'файл слишком маленький (< 10 КБ)' }
                if (Test-IsHtml $tmp) { throw 'вместо бинарного файла получена HTML-страница' }
                Move-Item $tmp $outFile -Force
                return
            } catch {
                if ($_.Exception.Message -eq '__PAUSE_REQUESTED__') { throw '__PAUSE_REQUESTED__' }
                $lastErr = $_.Exception.Message
                if ($attempt -lt $RetryLimit) { Start-Sleep -Seconds 2 }
            }
        }
        if (-not $script:PauseRequested -and (Test-Path $tmp)) { Remove-Item $tmp -Force }
    }
    throw $lastErr
}

function Get-GithubAsset($repo, $pattern) {
    $rel = Invoke-RestMethod "https://api.github.com/repos/$repo/releases/latest" -Headers @{ 'User-Agent' = 'ServiceUSB-Builder-Pro' }
    $asset = $rel.assets | Where-Object { $_.name -match $pattern } | Select-Object -First 1
    if (-not $asset) { throw "в релизе $($rel.tag_name) нет файла по маске $pattern" }
    return @{ Url = $asset.browser_download_url; File = $asset.name; Version = $rel.tag_name }
}

function Get-ScrapedLink($page, $pattern, $base) {
    $cookieFile = Join-Path $env:TEMP 'ServiceUSB-cookies.txt'
    $found = @()
    foreach ($agent in @($UA, 'Wget/1.21.4')) {
        if ($HasCurl) {
            $html = (& curl.exe -sL -A $agent -c $cookieFile -b $cookieFile $page) -join "`n"
        } else {
            $html = (Invoke-WebRequest -Uri $page -UserAgent $agent -UseBasicParsing).Content
        }
        $found = @([regex]::Matches($html, $pattern) | ForEach-Object { $_.Value } | Select-Object -Unique)
        if ($found.Count -gt 0) { break }
    }
    if ($found.Count -eq 0) { throw 'ссылка не найдена (возможна CAPTCHA или редизайн сайта)' }
    $link = $found | Sort-Object { [regex]::Replace($_, '\d+', { param($x) $x.Value.PadLeft(8, '0') }) } -Descending | Select-Object -First 1
    $link = $link -replace '&amp;', '&'
    if ($link -notmatch '^https?://') {
        $baseUri = if ($base) { $base } else { $page }
        $link = $baseUri.TrimEnd('/') + '/' + $link.TrimStart('/')
    }
    if ($link -match '(https?://download\.aida64\.com/aida64extreme\d+)\.exe$' -and $HasCurl) {
        $zipCandidate = $Matches[1] + '.zip'
        & curl.exe -sIfL -A 'Wget/1.21.4' $zipCandidate *> $null
        if ($LASTEXITCODE -eq 0) { $link = $zipCandidate }
    }
    $cleanLink = ($link -replace '/download(\?.*)?$', '')
    $file = [IO.Path]::GetFileName(($cleanLink -split '\?')[0])
    if (-not $file) { $file = 'download.bin' }
    return @{ Url = $link; File = $file; Version = $file }
}

function Get-FidoWindowsUrl($winVer, $lang) {
    $fido = Ensure-Fido
    $rawLines = @(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$fido" -Win $winVer -Rel Latest -Lang $lang -Arch x64 -GetUrl 2>&1)
    $url = ($rawLines | ForEach-Object { "$_" } | Where-Object { $_ -match '^https?://' } | Select-Object -Last 1)
    if ($url) { $url = $url.Trim() } else { $url = '' }
    if (-not ($url -match '^https?://')) {
        $hint = ($rawLines | ForEach-Object { "$_" } | Select-Object -Last 2) -join ' '
        throw "Fido не смог получить ссылку на Windows $winVer ($hint)"
    }
    $file = [IO.Path]::GetFileName(($url -split '\?')[0])
    if (-not $file -or ($file -notmatch '\.iso$')) { $file = "Win$winVer-x64-$lang.iso" }
    return @{ Url = $url; File = $file; Version = "Fido-$winVer-$file" }
}

function Resolve-MajorGeeksUrl($mgDetailsPage) {
    $pageHtml = if ($HasCurl) { (& curl.exe -sL -A $UA $mgDetailsPage) -join "`n" } else { (Invoke-WebRequest -Uri $mgDetailsPage -UserAgent $UA -UseBasicParsing).Content }
    $mir = [regex]::Match($pageHtml, 'mg/getmirror/[^"''\s<>]+')
    if (-not $mir.Success) { throw "не найдена ссылка зеркала MajorGeeks на $mgDetailsPage" }
    $mirrorPageUrl = 'https://www.majorgeeks.com/' + $mir.Value.TrimStart('/')
    $mirHtml = if ($HasCurl) { (& curl.exe -sL -A $UA -e $mgDetailsPage $mirrorPageUrl) -join "`n" } else { (Invoke-WebRequest -Uri $mirrorPageUrl -UserAgent $UA -Headers @{ Referer = $mgDetailsPage } -UseBasicParsing).Content }
    $dlMatch = [regex]::Match($mirHtml, 'https?://files\d+\.majorgeeks\.com/[^"''<>\r\n]+?\.(?:exe|zip|rar|7z|iso)')
    if (-not $dlMatch.Success) { throw "не найдена прямая файловая ссылка на $mirrorPageUrl" }
    $rawUrl = $dlMatch.Value.Trim()
    $fname = [IO.Path]::GetFileName(($rawUrl -split '\?')[0])
    return @{ Url = ($rawUrl -replace ' ', '%20'); Referer = $mirrorPageUrl; File = $fname }
}

function Resolve-WingetPkgUrl($wingetId) {
    $parts = $wingetId -split '\.'
    $relPath = 'manifests/' + $parts[0].Substring(0, 1).ToLower() + '/' + ($parts -join '/')
    $hdrs = @{ 'User-Agent' = 'ServiceUSB-Builder-Pro' }
    $versRaw = Invoke-RestMethod "https://api.github.com/repos/microsoft/winget-pkgs/contents/$relPath" -Headers $hdrs
    $verDirs = @($versRaw | Where-Object { $_.type -eq 'dir' -and $_.name -match '^\d' })
    if ($verDirs.Count -eq 0) { throw "в winget-pkgs нет версий для $wingetId" }
    $latestVer = $verDirs | Sort-Object { [regex]::Replace($_.name, '\d+', { param($m) $m.Value.PadLeft(8, '0') }) } -Descending | Select-Object -First 1
    $filesRaw = Invoke-RestMethod "https://api.github.com/repos/microsoft/winget-pkgs/contents/$relPath/$($latestVer.name)" -Headers $hdrs
    $instFile = $filesRaw | Where-Object { $_.name -match '\.installer\.yaml$' } | Select-Object -First 1
    if (-not $instFile) { $instFile = $filesRaw | Where-Object { $_.name -match '\.yaml$' } | Select-Object -First 1 }
    if (-not $instFile) { throw "не найден installer.yaml для $wingetId" }
    $yaml = Invoke-RestMethod $instFile.download_url -Headers $hdrs
    $urls = @([regex]::Matches($yaml, '(?m)^\s*InstallerUrl:\s*(\S+)') | ForEach-Object { $_.Groups[1].Value.Trim("'\"') } | Select-Object -Unique)
    if ($urls.Count -eq 0) { throw "в манифесте $wingetId нет InstallerUrl" }
    $picked = $urls | Where-Object { $_ -match '(64|x64|win64)' -and $_ -match '\.zip$' } | Select-Object -First 1
    if (-not $picked) { $picked = $urls | Where-Object { $_ -match '(64|x64|win64)' } | Select-Object -First 1 }
    if (-not $picked) { $picked = $urls | Select-Object -First 1 }
    $fname = [IO.Path]::GetFileName(($picked -split '\?')[0])
    $fname = [Uri]::UnescapeDataString($fname)
    if (-not $fname) { $fname = "$wingetId.exe" }
    return @{ Url = $picked; File = $fname; Version = $latestVer.name }
}

$script:MajorGeeksMirrorMap = @{
    'TechPowerUp.GPU-Z'                  = 'https://www.majorgeeks.com/files/details/gpu_z.html'
    'Wagnardsoft.DisplayDriverUninstaller' = 'https://www.majorgeeks.com/files/details/display_driver_uninstaller.html'
}

function Invoke-WingetTool($wingetId, $destDir, $refererPage = '', $wantExtract = $false) {
    New-Item -ItemType Directory $destDir -Force | Out-Null
    $savedPath = $null
    $savedName = ''
    if ($HasWinget) {
        try {
            $stage = Join-Path $env:TEMP ("ServiceUSB-wg-" + ($wingetId -replace '[^a-zA-Z0-9]', '_'))
            if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
            New-Item -ItemType Directory $stage -Force | Out-Null
            & winget.exe download --id $wingetId -d $stage --accept-package-agreements --accept-source-agreements --silent *> $null
            if ($LASTEXITCODE -eq 0) {
                $pkg = Get-ChildItem $stage -Recurse -File | Where-Object { $_.Extension -match '\.(exe|msi|zip|7z|msix)$' } | Select-Object -First 1
                if ($pkg) {
                    $savedName = $pkg.Name
                    $savedPath = Join-Path $destDir $pkg.Name
                    Copy-Item $pkg.FullName $savedPath -Force
                }
            }
            Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
        } catch {}
    }

    if (-not $savedPath) {
        $downloadedDirect = $false
        try {
            Say "  winget недоступен — беру URL из winget-pkgs ($wingetId)..." 'DarkCyan'
            $pkgInfo = Resolve-WingetPkgUrl $wingetId
            $savedName = $pkgInfo.File
            $dlTemp = if ($savedName -match '\.(zip|7z|rar)$' -and ($wantExtract -or $savedName -match '\.zip$')) {
                Join-Path $env:TEMP $savedName
            } else {
                Join-Path $destDir $savedName
            }
            Get-WebFile $pkgInfo.Url $dlTemp $refererPage
            $savedPath = $dlTemp
            $downloadedDirect = $true
        } catch {
            if ($script:MajorGeeksMirrorMap.ContainsKey($wingetId)) {
                Say "  winget-pkgs не отдал файл ($($_.Exception.Message)) — качаю с зеркала MajorGeeks..." 'Yellow'
                $mg = Resolve-MajorGeeksUrl $script:MajorGeeksMirrorMap[$wingetId]
                $savedName = $mg.File
                $dlTemp = Join-Path $destDir $savedName
                Get-WebFile $mg.Url $dlTemp $mg.Referer
                $savedPath = $dlTemp
                $downloadedDirect = $true
            }
            if (-not $downloadedDirect) { throw }
        }
    }

    if (($wantExtract -or $savedPath -match '\.(zip|7z)$') -and $savedPath -match '\.(zip|7z|rar)$') {
        $subName = [IO.Path]::GetFileNameWithoutExtension($savedName)
        $exDir = Join-Path $destDir $subName
        Expand-AnyArchive $savedPath $exDir
        if ($savedPath.StartsWith($env:TEMP)) { Remove-Item $savedPath -Force -ErrorAction SilentlyContinue }
        return "$subName (распаковано)"
    }
    return $savedName
}

function Invoke-Aria2Download($queryOrPage, $destDir, $toolName, $pickPattern = '*.iso') {
    $magnet = ''
    try {
        $html = if ($HasCurl) { (& curl.exe -sL -A $UA $queryOrPage) -join "`n" } else { (Invoke-WebRequest -Uri $queryOrPage -UserAgent $UA -UseBasicParsing).Content }
        $magnet = ([regex]::Match($html, 'magnet:\?xt=urn:btih:[a-zA-Z0-9]+[^"''\s<]*')).Value
        if (-not $magnet) {
            $magnet = ([regex]::Match($html, 'https?://[^"''\s>]+\.torrent')).Value
        }
    } catch {}

    New-Item -ItemType Directory $destDir -Force | Out-Null

    if ($magnet) {
        $aria2 = Ensure-Aria2
        $aArgs = @("--dir=$destDir", '--seed-time=0', '--max-connection-per-server=4', '--split=4', '--continue=true', '--console-log-level=warn', $magnet)
        $code = Invoke-ProcessWithPause $aria2 $aArgs
        if ($code -ne 0) { throw "aria2c завершился с кодом $code ($toolName)" }
    } elseif ($queryOrPage -match 'sergeistrelec' -or $toolName -match 'Strelec') {
        Say '  Magnet не найден — получаю прямую HTTPS-ссылку MajorGeeks для Sergei Strelec...' 'Yellow'
        $mg = Resolve-MajorGeeksUrl 'https://www.majorgeeks.com/files/details/sergei_strelecs_winpe_64_bit.html'
        $archOut = Join-Path $env:TEMP $mg.File
        Say "  Скачиваю $($mg.File) (докачка -C -)..." 'DarkGray'
        Get-WebFile $mg.Url $archOut $mg.Referer
        if ($mg.File -match '\.iso$') {
            Move-Item $archOut (Join-Path $destDir $mg.File) -Force
            return
        }
        $exDir = Join-Path $env:TEMP 'ServiceUSB-Strelec-extract'
        Say '  Распаковываю ISO из архива Sergei Strelec через 7-Zip...' 'Cyan'
        Expand-AnyArchive $archOut $exDir
        $isos = @(Get-ChildItem $exDir -Recurse -File -Filter $pickPattern)
        if ($isos.Count -eq 0) { $isos = @(Get-ChildItem $exDir -Recurse -File -Filter '*.iso') }
        if ($isos.Count -eq 0) { throw 'ISO файл не найден внутри архива Strelec' }
        foreach ($iso in $isos) { Copy-Item $iso.FullName $destDir -Force }
        Remove-Item $exDir -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item $archOut -Force -ErrorAction SilentlyContinue
        return
    } else {
        throw "magnet/torrent не найден на $queryOrPage"
    }

    $archives = @(Get-ChildItem $destDir -Recurse -File | Where-Object { $_.Extension -match '\.(rar|7z|zip)$' })
    if ($archives.Count -gt 0 -and @(Get-ChildItem $destDir -Recurse -File -Filter '*.iso').Count -eq 0) {
        $exDir = Join-Path $env:TEMP 'ServiceUSB-aria2-extract'
        foreach ($arc in $archives) {
            Expand-AnyArchive $arc.FullName $exDir
            Get-ChildItem $exDir -Recurse -File -Filter '*.iso' | ForEach-Object { Copy-Item $_.FullName $destDir -Force }
            Remove-Item $exDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

function Write-Utf8NoBom($path, $text) {
    $enc = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($path, ($text -replace "`r?`n", "`r`n"), $enc)
}

function Ensure-OfficeOdt {
    $odtDir = Join-Path $env:TEMP 'ServiceUSB-ODT'
    $setup = Get-ChildItem $odtDir -Recurse -Filter 'setup.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($setup) { return $setup.FullName }
    New-Item -ItemType Directory $odtDir -Force | Out-Null

    $odtExe = Join-Path $odtDir 'odt-installer.exe'
    $downloaded = $false
    if ($HasWinget) {
        try {
            $wgStage = Join-Path $env:TEMP 'ServiceUSB-wg-odt'
            if (Test-Path $wgStage) { Remove-Item $wgStage -Recurse -Force }
            New-Item -ItemType Directory $wgStage -Force | Out-Null
            & winget.exe download --id Microsoft.OfficeDeploymentTool -d $wgStage --accept-package-agreements --accept-source-agreements --silent | Out-Null
            $found = Get-ChildItem $wgStage -Recurse -File | Where-Object { $_.Extension -match '\.(exe|msi)$' } | Select-Object -First 1
            if ($found) { Copy-Item $found.FullName $odtExe -Force; $downloaded = $true }
            Remove-Item $wgStage -Recurse -Force -ErrorAction SilentlyContinue
        } catch {}
    }
    if (-not $downloaded) {
        $info = Get-ScrapedLink 'https://www.microsoft.com/en-us/download/details.aspx?id=49117' 'https://download\.microsoft\.com/download/[^"''\s<>]+/officedeploymenttool[_0-9a-zA-Z.-]*\.exe' ''
        Get-WebFile $info.Url $odtExe
    }

    Start-Process -FilePath $odtExe -ArgumentList @('/extract:"' + $odtDir + '"', '/quiet') -Wait | Out-Null
    $setup = Get-ChildItem $odtDir -Recurse -Filter 'setup.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $setup) { throw 'setup.exe (Office Deployment Tool) не найден после распаковки' }
    return $setup.FullName
}

function Invoke-OfficeOfflineDownload($productId, $channel, $destDir, $toolName) {
    $setupExe = Ensure-OfficeOdt
    New-Item -ItemType Directory $destDir -Force | Out-Null
    $localSetup = Join-Path $destDir 'setup.exe'
    Copy-Item $setupExe $localSetup -Force

    $xmlPath = Join-Path $destDir 'configuration.xml'
    $xmlContent = @"
<Configuration>
  <Add OfficeClientEdition="64" Channel="$channel">
    <Product ID="$productId">
      <Language ID="ru-ru" />
    </Product>
  </Add>
  <Display Level="Full" AcceptEULA="TRUE" />
  <Property Name="AUTOACTIVATE" Value="0" />
</Configuration>
"@
    $xmlContent | Set-Content $xmlPath -Encoding UTF8

    $cmdPath = Join-Path $destDir 'Установить_Офлайн.cmd'
    $cmdBody = @(
        '@echo off',
        'chcp 65001 >nul',
        ('title ' + $toolName + ' — Офлайн установка'),
        'cd /d "%~dp0"',
        ('echo Запуск полной офлайн-установки ' + $toolName + '...'),
        '"%~dp0setup.exe" /configure "%~dp0configuration.xml"',
        'pause'
    ) -join "`r`n"
    Write-Utf8NoBom $cmdPath $cmdBody

    Say "  Скачиваю полный офлайн-пакет $toolName ($productId / $channel) через ODT..." 'Yellow'
    $code = Invoke-ProcessWithPause $localSetup @('/download', $xmlPath)
    if ($code -ne 0) { throw "Office ODT setup.exe /download завершился с кодом $code" }
}

# ---------- Проверка сохранённой паузы (чекпоинта) ----------
if (-not $Mode -and (Test-Path $HereSession)) {
    try {
        $prevSess = Get-Content $HereSession -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($prevSess.status -eq 'paused' -and $prevSess.target) {
            Clear-Host
            Title 'ОБНАРУЖЕНА ПРИОСТАНОВЛЕННАЯ СБОРКА'
            Say ("  Дата паузы:   {0}" -f $prevSess.pausedAt) 'Yellow'
            Say ("  Путь сборки:  {0} (режим {1})" -f $prevSess.target, $prevSess.mode) 'White'
            Say ("  Прогресс:     {0} из {1} (последний: {2})" -f $prevSess.doneCount, $prevSess.totalCount, $prevSess.lastTool) 'Cyan'
            Say ''
            if (Ask-YesNo '  Продолжить сборку с места паузы (недокачанные файлы подхватятся)?' $true) {
                $Resume = $true
                if ($prevSess.mode -eq '4') {
                    $Mode = '4'
                    $TargetPath = $prevSess.target
                } elseif ($prevSess.mode -eq '1' -or $prevSess.mode -eq '2') {
                    $Mode = '2'
                    $TargetDrive = $prevSess.target
                }
            }
        }
    } catch {}
}

# ---------- Выбор режима ----------
if (-not $Mode) {
    Clear-Host
    Title 'ФЛЕШКА СЕРВИСНИКА PRO — сборщик v2.1'
    Say ''
    Say '  1 — Новая флешка: установить Ventoy (ВСЁ СОТРЁТСЯ) + скачать программы' 'White'
    Say '  2 — Флешка уже с Ventoy: скачать / обновить программы (данные целы)' 'White'
    Say '  3 — Обновить только сам Ventoy без потери данных' 'White'
    Say '  4 — Скачать всё в папку на ПК (без флешки)' 'White'
    Say '  0 — Выход' 'White'
    Say ''
    Say '  Совет: во время загрузки нажмите клавишу [P], чтобы поставить сборку на паузу' 'DarkGray'
    Say '         и продолжить на следующий день после перезагрузки ПК.' 'DarkGray'
    $Mode = Read-Host "`nВыбери режим"
}
if ($Mode -eq '0' -or $Mode -notmatch '^[1-4]$') { exit }

# ---------- Ventoy ----------
function Get-Ventoy {
    $dir = Join-Path $env:TEMP 'ServiceUSB-Ventoy'
    New-Item -ItemType Directory $dir -Force | Out-Null
    Say "`nСкачиваю свежий Ventoy..." 'Yellow'
    $a = Get-GithubAsset 'ventoy/Ventoy' 'windows\.zip$'
    $zip = Join-Path $dir $a.File
    if (-not (Test-Path $zip)) { Get-WebFile $a.Url $zip }
    $ex = Join-Path $dir ($a.File -replace '\.zip$', '')
    if (-not (Test-Path $ex)) { Expand-Archive $zip $ex -Force }
    $exe = Get-ChildItem $ex -Recurse -Filter 'Ventoy2Disk.exe' | Where-Object { $_.DirectoryName -notmatch 'altexe' } | Select-Object -First 1
    if (-not $exe) { throw 'Ventoy2Disk.exe не найден в архиве' }
    Say "Ventoy $($a.Version) готов" 'Green'
    return $exe.FullName
}

function Select-UsbDisk {
    $disks = @(Get-Disk | Where-Object { $_.BusType -eq 'USB' -and -not $_.IsSystem -and -not $_.IsBoot })
    if ($disks.Count -eq 0) { throw 'USB-флешки не найдены. Вставь флешку и запусти снова.' }
    if ($DiskNumber -ge 0) {
        $pre = $disks | Where-Object { $_.Number -eq $DiskNumber }
        if (-not $pre) { throw "Диск $DiskNumber не найден среди USB-дисков (или это системный диск)." }
        return $pre
    }
    Say "`nНайденные USB-диски:" 'Cyan'
    foreach ($d in $disks) {
        $letters = (Get-Partition -DiskNumber $d.Number -ErrorAction SilentlyContinue | Where-Object DriveLetter | ForEach-Object { "$($_.DriveLetter):" }) -join ' '
        Say ("  [{0}]  {1}  —  {2:N1} ГБ  {3}" -f $d.Number, $d.FriendlyName, ($d.Size / 1GB), $letters) 'White'
    }
    $n = Read-Host "`nНомер диска (цифра в скобках)"
    $disk = $disks | Where-Object { "$($_.Number)" -eq $n }
    if (-not $disk) { throw 'Такого USB-диска нет в списке.' }
    return $disk
}

function Invoke-Ventoy($exe, $diskNumber, $args2) {
    $vdir = Split-Path $exe
    Remove-Item (Join-Path $vdir 'cli_done.txt'), (Join-Path $vdir 'cli_log.txt') -ErrorAction SilentlyContinue
    Start-Process -FilePath $exe -ArgumentList (@('VTOYCLI') + $args2 + @("/PhyDrive:$diskNumber")) -WorkingDirectory $vdir -Wait | Out-Null
    $done = Join-Path $vdir 'cli_done.txt'
    $ok = (Test-Path $done) -and ((Get-Content $done -Raw).Trim() -eq '0')
    if (-not $ok) { throw 'Ventoy завершился с ошибкой. Закрой Проводник/программы на флешке.' }
}

function Get-VentoyLetter($diskNumber) {
    for ($i = 0; $i -lt 20; $i++) {
        Update-HostStorageCache -ErrorAction SilentlyContinue
        $part = Get-Partition -DiskNumber $diskNumber -ErrorAction SilentlyContinue | Sort-Object Size -Descending | Select-Object -First 1
        if ($part -and $part.DriveLetter) { return "$($part.DriveLetter):" }
        if ($part -and $i -eq 5) { $part | Add-PartitionAccessPath -AssignDriveLetter -ErrorAction SilentlyContinue }
        Start-Sleep 2
    }
    throw 'Не удалось получить букву раздела флешки.'
}

$Target = $null
try {
    switch ($Mode) {
        '1' {
            $disk = Select-UsbDisk
            if (-not $NoPrompt) {
                Say ("`nВНИМАНИЕ: диск [{0}] {1} ({2:N1} ГБ) будет ПОЛНОСТЬЮ СТЁРТ." -f $disk.Number, $disk.FriendlyName, ($disk.Size / 1GB)) 'Red'
                $c = Read-Host 'Чтобы продолжить, напиши СТЕРЕТЬ'
                if ($c -ne 'СТЕРЕТЬ') { exit }
            }
            $useGpt = if ($Gpt) { $true } else { Ask-YesNo 'Разметка GPT? (Нет = MBR, лучше для старых ПК)' $false }
            $exe = Get-Ventoy
            $vargs = @('/I', '/NOUSBCheck')
            if ($useGpt) { $vargs += '/GPT' }
            Invoke-Ventoy $exe $disk.Number $vargs
            Start-Sleep 4
            $Target = Get-VentoyLetter $disk.Number
            try { Set-Volume -DriveLetter $Target[0] -NewFileSystemLabel 'SERVICE' } catch {}
        }
        '2' {
            if ($TargetDrive) {
                $l = $TargetDrive.Trim().TrimEnd(':').ToUpper()
            } else {
                $vols = @(Get-Volume | Where-Object { $_.DriveType -eq 'Removable' -and $_.DriveLetter -and $_.Size -gt 1GB })
                foreach ($v in $vols) { Say ("  {0}:  {1}  {2:N1} ГБ, свободно {3:N1} ГБ" -f $v.DriveLetter, $v.FileSystemLabel, ($v.Size / 1GB), ($v.SizeRemaining / 1GB)) 'White' }
                $l = (Read-Host "`nБуква флешки с Ventoy (например D)").Trim().TrimEnd(':').ToUpper()
            }
            if (-not (Test-Path "${l}:\")) { throw "Диск ${l}: не найден" }
            $Target = "${l}:"
        }
        '3' {
            $disk = Select-UsbDisk
            $exe = Get-Ventoy
            Invoke-Ventoy $exe $disk.Number @('/U')
            Send-CompletionNotifications 'Ventoy обновлён' "Ventoy на диске $($disk.FriendlyName) успешно обновлён без потери данных."
            if (-not $NoPrompt) { Read-Host "`nEnter — выход" }
            exit
        }
        '4' {
            if ($TargetPath) {
                $p = $TargetPath
            } else {
                $def = if ('C:\ServiceUSB') { 'C:\ServiceUSB' } else { Join-Path ([Environment]::GetFolderPath('Desktop')) 'ServiceUSB' }
                $p = if ($NoPrompt) { $def } else { Read-Host "Папка для загрузки [Enter = $def]" }
                if ([string]::IsNullOrWhiteSpace($p)) { $p = $def }
            }
            $p = [Environment]::ExpandEnvironmentVariables($p.Trim())
            New-Item -ItemType Directory $p -Force | Out-Null
            $Target = $p.TrimEnd('\')
        }
    }
} catch {
    Send-CompletionNotifications 'Ошибка сборки флешки' $_.Exception.Message $true
    Say "`nОШИБКА: $($_.Exception.Message)" 'Red'
    if (-not $NoPrompt) { Read-Host "`nEnter — выход" }
    exit 1
}

# ---------- Загрузка программ с поддержкой паузы ----------
$stateDir  = Join-Path $Target '_Builder'
New-Item -ItemType Directory $stateDir -Force | Out-Null
$script:TargetPauseFlag = Join-Path $stateDir 'pause.flag'
if (Test-Path $script:TargetPauseFlag) { Remove-Item $script:TargetPauseFlag -Force -ErrorAction SilentlyContinue }

$stateFile = Join-Path $stateDir 'versions.json'
$state     = @{}
if (Test-Path $stateFile) {
    (Get-Content $stateFile -Raw -Encoding UTF8 | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $state[$_.Name] = $_.Value }
}
$work  = Join-Path $env:TEMP 'ServiceUSB-work'
New-Item -ItemType Directory $work -Force | Out-Null

$tools   = @($cfg.tools | Where-Object { $_.enabled })
$ok = @(); $skipped = @(); $failed = @(); $manual = @()

Title "Сборка в $Target (позиций: $($tools.Count), докачка: $ResumeCurl)"
Say "  Подсказка: нажмите [P] в этом окне или «Пауза» в GUI, чтобы безопасно" 'DarkGray'
Say "  остановить загрузку, сохранить .part/.aria2 и продолжить завтра." 'DarkGray'

$i = 0
$lastToolName = ''
foreach ($t in $tools) {
    if (Test-PauseRequested) { break }

    $i++
    $lastToolName = $t.name
    $pct = [int]((($i - 1) / [Math]::Max(1, $tools.Count)) * 100)
    Write-Progress -Activity 'Сборка ServiceUSB' -Status "[$i/$($tools.Count)] $($t.name) (нажми P для паузы)" -PercentComplete $pct
    Write-GuiStatus $Target $pct $t.name ($ok.Count + $skipped.Count) $tools.Count 'running'
    Save-SessionCheckpoint $Target $Mode 'running' ($ok.Count + $skipped.Count) $tools.Count $t.name

    $dest = Join-Path $Target $t.folder
    Say ("`n[{0}/{1}] {2} ({3})" -f $i, $tools.Count, $t.name, $t.type) 'Cyan'

    if ($t.type -eq 'manual') { $manual += $t; Say '  вручную — добавлю в итоговый список' 'DarkYellow'; continue }

    try {
        if ($t.type -eq 'winget') {
            $refPg = if ($t.page) { [string]$t.page } else { '' }
            $wgFile = Invoke-WingetTool $t.winget_id $dest $refPg ([bool]$t.extract)
            if ($t.note) { $t.note | Set-Content (Join-Path $dest "$($t.name) - прочти.txt") -Encoding UTF8 }
            $state[$t.name] = "winget:$wgFile"
            $state | ConvertTo-Json | Set-Content $stateFile -Encoding UTF8
            Say "  готово ($wgFile)" 'Green'
            $ok += $t.name
            continue
        }

        if ($t.type -eq 'aria2') {
            if ($UseAria2) {
                $pickPat = if ($t.pick) { [string]$t.pick } else { '*.iso' }
                Invoke-Aria2Download $t.page $dest $t.name $pickPat
                $state[$t.name] = "aria2:$(Get-Date -Format 'yyyy-MM-dd')"
                $state | ConvertTo-Json | Set-Content $stateFile -Encoding UTF8
                Say '  готово' 'Green'
                $ok += $t.name
            } else {
                $manual += $t
                Say '  aria2 отключён в настройках — перенесено в список ручных' 'DarkYellow'
            }
            continue
        }

        if ($t.type -eq 'office') {
            $pidVal = if ($t.office_product_id) { $t.office_product_id } else { 'ProPlus2024Volume' }
            $chVal  = if ($t.office_channel)    { $t.office_channel }    else { 'PerpetualVL2024' }
            $officeMarker = "office:$($pidVal):$chVal"
            $hasData = Test-Path (Join-Path $dest 'Office\Data')
            if ($hasData -and ($state[$t.name] -eq $officeMarker) -and -not $t.always) {
                Say "  офлайн-пакет уже скачан ($officeMarker)" 'DarkGreen'
                $skipped += $t.name
                continue
            }
            Invoke-OfficeOfflineDownload $pidVal $chVal $dest $t.name
            if ($t.note) { $t.note | Set-Content (Join-Path $dest "$($t.name) - прочти.txt") -Encoding UTF8 }
            $state[$t.name] = $officeMarker
            $state | ConvertTo-Json | Set-Content $stateFile -Encoding UTF8
            Say '  полный офлайн-пакет Office готов' 'Green'
            $ok += $t.name
            continue
        }

        switch ($t.type) {
            'github' { $info = Get-GithubAsset $t.repo $t.asset }
            'scrape' { $info = Get-ScrapedLink $t.page $t.regex $t.base }
            'direct' { $info = @{ Url = $t.url; File = $t.file; Version = 'direct' } }
            'ninite' { $info = @{ Url = "https://ninite.com/$($cfg.ninite_apps)/ninite.exe"; File = "Ninite ($($cfg.ninite_apps)).exe"; Version = $cfg.ninite_apps } }
            'fido'   {
                $fw = if ($t.fido_win) { $t.fido_win } else { '11' }
                $fl = if ($t.fido_lang) { $t.fido_lang } else { 'Russian' }
                $info = Get-FidoWindowsUrl $fw $fl
            }
            default  { throw "неизвестный тип $($t.type)" }
        }

        $marker = $state[$t.name]
        $isArchive = $t.extract -and ($info.File -match '\.(zip|7z|rar)$')
        $present = if ($isArchive -and $t.pick) { @(Get-ChildItem $dest -Filter $t.pick -File -ErrorAction SilentlyContinue).Count -gt 0 }
                   elseif ($isArchive) { Test-Path (Join-Path $dest $t.name) }
                   else { Test-Path (Join-Path $dest $info.File) }

        $today = Get-Date -Format 'yyyy-MM-dd'
        if ($info.Version -eq 'direct') {
            $same = ($marker -match '^direct:(\d{4}-\d{2}-\d{2})$') -and (((Get-Date) - [datetime]$Matches[1]).TotalDays -lt $RefreshDays)
            $info.Version = "direct:$today"
        } else { $same = ($marker -eq $info.Version) }

        if ($present -and $same -and -not $t.always) {
            Say "  уже актуально ($marker)" 'DarkGreen'
            $skipped += $t.name
            continue
        }

        New-Item -ItemType Directory $dest -Force | Out-Null
        $dl = if ($isArchive) { Join-Path $work $info.File } else { Join-Path $dest $info.File }
        $refPage = if ($t.page) { [string]$t.page } else { '' }
        Say "  $($info.Url)" 'DarkGray'
        Get-WebFile $info.Url $dl $refPage

        if ($isArchive) {
            $ex = Join-Path $work ([IO.Path]::GetFileNameWithoutExtension($info.File))
            Expand-AnyArchive $dl $ex
            if ($t.pick) {
                Get-ChildItem $ex -Recurse -File -Filter $t.pick | ForEach-Object { Copy-Item $_.FullName $dest -Force }
            } else {
                $sub = Join-Path $dest $t.name
                if (Test-Path $sub) { Remove-Item $sub -Recurse -Force }
                New-Item -ItemType Directory $sub -Force | Out-Null
                Copy-Item (Join-Path $ex '*') $sub -Recurse -Force
            }
            Remove-Item $ex -Recurse -Force -ErrorAction SilentlyContinue
            Remove-Item $dl -Force -ErrorAction SilentlyContinue
        }

        if ($t.note) { $t.note | Set-Content (Join-Path $dest "$($t.name) - прочти.txt") -Encoding UTF8 }
        $state[$t.name] = $info.Version
        $state | ConvertTo-Json | Set-Content $stateFile -Encoding UTF8
        Say '  готово' 'Green'
        $ok += $t.name
    } catch {
        if ($_.Exception.Message -eq '__PAUSE_REQUESTED__') {
            $script:PauseRequested = $true
            Say "  [ПАУЗА] Недокачанный файл сохранён (.part/.aria2) для продолжения позже." 'Yellow'
            break
        }
        if ($t.winget_id -and $t.type -ne 'winget') {
            try {
                Say "  основной источник не ответил ($($_.Exception.Message)) — пробую резерв winget ($($t.winget_id))..." 'Yellow'
                $refPg = if ($t.page) { [string]$t.page } else { '' }
                $fbFile = Invoke-WingetTool $t.winget_id $dest $refPg ([bool]$t.extract)
                $state[$t.name] = "winget:$fbFile"
                $state | ConvertTo-Json | Set-Content $stateFile -Encoding UTF8
                Say "  готово через резервный winget ($fbFile)" 'Green'
                $ok += $t.name
                continue
            } catch {}
        }
        Say "  не скачалось: $($_.Exception.Message)" 'Red'
        $failed += $t
    }
}
Write-Progress -Activity 'Сборка ServiceUSB' -Completed

# Обработка режима паузы
if ($script:PauseRequested) {
    if (Test-Path $HerePauseFlag) { Remove-Item $HerePauseFlag -Force -ErrorAction SilentlyContinue }
    if ($script:TargetPauseFlag -and (Test-Path $script:TargetPauseFlag)) { Remove-Item $script:TargetPauseFlag -Force -ErrorAction SilentlyContinue }
    $doneNow = $ok.Count + $skipped.Count
    $pctNow = [int](($doneNow / [Math]::Max(1, $tools.Count)) * 100)
    Save-SessionCheckpoint $Target $Mode 'paused' $doneNow $tools.Count $lastToolName
    Write-GuiStatus $Target $pctNow $lastToolName $doneNow $tools.Count 'paused'
    Title 'СБОРКА ПОСТАВЛЕНА НА ПАУЗУ'
    Say "  Прогресс сохранён в: $Target\_Builder\session.json" 'Yellow'
    Say "  Готово файлов: $doneNow из $($tools.Count). Все .part и .aria2 файлы сохранены." 'White'
    Say "  Можете выключать компьютер. При следующем запуске Start-GUI.bat" 'White'
    Say "  или Start.bat сборка продолжится ровно с места остановки." 'Cyan'
    Send-CompletionNotifications 'Сборка на паузе' "Сохранено в $Target ($doneNow из $($tools.Count)). Можно выключать ПК и продолжить позже."
    if (-not $NoPrompt) { Read-Host "`nEnter — выход" }
    exit 0
}

# ---------- Автоподкачка драйверпаков SDI / SDIO ----------
function Invoke-DriverPackAutomation($targetRoot) {
    $dpCfg = $cfg.driver_packs
    $preset = if ($dpCfg -and $dpCfg.preset) { $dpCfg.preset } else { 'network_essential' }
    if ($preset -eq 'none') {
        Say "`n[Драйверпаки] Выбран режим без автозагрузки паков (только оболочка)." 'DarkGray'
        return
    }

    $driversDir = Join-Path $targetRoot 'Drivers'
    if (-not (Test-Path $driversDir)) { return }

    $sdioExe = Get-ChildItem $driversDir -Recurse -Filter 'SDIO_x64*.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    $sdiExe  = Get-ChildItem $driversDir -Recurse -Filter 'SDI_x64*.exe'  -ErrorAction SilentlyContinue | Select-Object -First 1
    $targetExe = if ($sdioExe) { $sdioExe } else { $sdiExe }
    if (-not $targetExe) { return }

    $appDir = $targetExe.DirectoryName
    $isSdio = ($targetExe.Name -match '^SDIO')
    Title "Автоподкачка драйверпаков ($($targetExe.Name), пресет: $preset)"
    Write-GuiStatus $targetRoot 92 "Драйверпаки $($targetExe.Name)" $tools.Count $tools.Count 'running'

    try {
        if ($preset -eq 'indexes_only') {
            if ($isSdio) {
                $scriptPath = Join-Path $appDir 'sdio_auto_indexes.txt'
                @('init', 'checkupdates', 'get indexes') | Set-Content $scriptPath -Encoding ASCII
                Start-Process $targetExe.FullName -ArgumentList @('-nogui', '-nolicense', "-script:$scriptPath") -WorkingDirectory $appDir -Wait
            } else {
                Start-Process $targetExe.FullName -ArgumentList @('-nogui', '-license', '-checkupdates', '-autoclose') -WorkingDirectory $appDir -Wait
            }
            Say '  Индексы драйверов обновлены автоматически.' 'Green'
            return
        }

        if ($preset -eq 'missing_this_pc') {
            $argsList = if ($isSdio) { @('-nogui', '-nolicense', '-autoupdate', '-activetorrent:2', '-autoclose') } else { @('-nogui', '-license', '-autoupdate', '-autoclose') }
            Start-Process $targetExe.FullName -ArgumentList $argsList -WorkingDirectory $appDir -Wait
            Say '  Недостающие драйверпаки для текущего ПК загружены.' 'Green'
            return
        }

        if ($preset -eq 'network_essential' -or $preset -eq 'custom') {
            $masks = @()
            if ($dpCfg -and $dpCfg.masks) { $masks = @($dpCfg.masks) }
            if ($masks.Count -eq 0) { $masks = @('DP_LAN', 'DP_WLAN-WiFi', 'DP_Chipset', 'DP_MassStorage', 'DP_xUSB') }

            $aria2 = Ensure-Aria2
            $torrentFile = Get-ChildItem $appDir -Recurse -Filter '*.torrent' -ErrorAction SilentlyContinue | Select-Object -First 1
            if (-not $torrentFile -and $isSdio) {
                $idxScript = Join-Path $appDir 'sdio_auto_indexes.txt'
                @('init', 'checkupdates', 'get indexes') | Set-Content $idxScript -Encoding ASCII
                Start-Process $targetExe.FullName -ArgumentList @('-nogui', '-nolicense', "-script:$idxScript") -WorkingDirectory $appDir -Wait
                $torrentFile = Get-ChildItem $appDir -Recurse -Filter '*.torrent' -ErrorAction SilentlyContinue | Select-Object -First 1
            }

            if ($torrentFile) {
                $listing = & $aria2 --show-files $torrentFile.FullName
                $maskRegex = ($masks | ForEach-Object { [regex]::Escape($_) }) -join '|'
                $selectedIndices = @()
                foreach ($line in $listing) {
                    if ($line -match '^\s*(\d+)\|(.+)$') {
                        $idx = $Matches[1]
                        $fname = $Matches[2]
                        if ($fname -match "($maskRegex|indexes/)") {
                            $selectedIndices += $idx
                        }
                    }
                }
                if ($selectedIndices.Count -gt 0) {
                    $selArg = $selectedIndices -join ','
                    Say "  Выборочная загрузка паков ($($masks -join ', ')) через aria2c..." 'Cyan'
                    $dArgs = @("--dir=$appDir", "--select-file=$selArg", '--seed-time=0', '--continue=true', '--max-connection-per-server=4', '--console-log-level=warn', $torrentFile.FullName)
                    Invoke-ProcessWithPause $aria2 $dArgs | Out-Null
                    Say '  Выбранные драйверпаки загружены.' 'Green'
                    return
                }
            }

            Say '  Торрент-индекс ещё не создан — запускаю фоновое обновление через встроенный движок...' 'Yellow'
            $fbArgs = if ($isSdio) { @('-nogui', '-nolicense', '-autoupdate', '-activetorrent:2', '-autoclose') } else { @('-nogui', '-license', '-autoupdate', '-autoclose') }
            Start-Process $targetExe.FullName -ArgumentList $fbArgs -WorkingDirectory $appDir -Wait
            return
        }

        if ($preset -eq 'full') {
            Say '  Загружается полный офлайн-пак драйверов (~42 ГБ)...' 'Yellow'
            if ($isSdio) {
                $fullScript = Join-Path $appDir 'sdio_auto_full.txt'
                @('init', 'checkupdates', 'get indexes', 'get driverpacks all') | Set-Content $fullScript -Encoding ASCII
                Start-Process $targetExe.FullName -ArgumentList @('-nogui', '-nolicense', "-script:$fullScript") -WorkingDirectory $appDir -Wait
            } else {
                Start-Process $targetExe.FullName -ArgumentList @('-nogui', '-license', '-autoupdate', '-autoclose') -WorkingDirectory $appDir -Wait
            }
            Say '  Полный пак драйверов загружен.' 'Green'
        }
    } catch {
        if ($_.Exception.Message -eq '__PAUSE_REQUESTED__') {
            Save-SessionCheckpoint $targetRoot $Mode 'paused' $tools.Count $tools.Count 'Драйверпаки'
            Write-GuiStatus $targetRoot 92 'Драйверпаки (пауза)' $tools.Count $tools.Count 'paused'
            Send-CompletionNotifications 'Сборка на паузе' "Драйверпаки поставлены на паузу в $targetRoot. Продолжите при следующем запуске."
            if (-not $NoPrompt) { Read-Host "`nEnter — выход" }
            exit 0
        }
        Say "  [Драйверпаки] Предупреждение: $($_.Exception.Message)" 'DarkYellow'
    }
}

Invoke-DriverPackAutomation $Target

# ---------- Финал + Уведомления ----------
if ((Resolve-Path $Here).Path.TrimEnd('\') -ne (Resolve-Path $stateDir).Path.TrimEnd('\')) {
    Copy-Item (Join-Path $Here '*') $stateDir -Recurse -Force -Exclude 'versions.json','session.json','last-session.json','live-status.json','status.json','pause.flag'
}

$handbookSrc = Join-Path $Here 'Справочник сервисника.html'
if (Test-Path $handbookSrc) {
    Copy-Item $handbookSrc (Join-Path $Target 'Справочник сервисника.html') -Force
    $openGuideBody = @(
        '@echo off',
        'chcp 65001 >nul',
        'start "" "%~dp0Справочник сервисника.html"'
    ) -join "`r`n"
    Write-Utf8NoBom (Join-Path $Target 'Открыть справочник.cmd') $openGuideBody
    Say '  Справочник сервисника.html скопирован в корень сборки' 'Cyan'
}

$todo = @($manual) + @($failed)
$todoFile = Join-Path $Target 'СКАЧАТЬ ВРУЧНУЮ.txt'
if ($todo.Count -gt 0) {
    $lines = @('Элементы, требующие внимания (CAPTCHA или сбой сети):', '')
    foreach ($t in $todo) {
        $lines += "• $($t.name) -> $($t.folder)"
        if ($t.page) { $lines += "  $($t.page)" }
        if ($t.note) { $lines += "  $($t.note)" }
        $lines += ''
    }
    $lines | Set-Content $todoFile -Encoding UTF8
} elseif (Test-Path $todoFile) { Remove-Item $todoFile -Force }

Save-SessionCheckpoint $Target $Mode 'completed' ($ok.Count + $skipped.Count) $tools.Count 'Готово'
Write-GuiStatus $Target 100 'Сборка завершена' ($ok.Count + $skipped.Count) $tools.Count 'completed'

$elapsed = $Stopwatch.Elapsed.ToString('mm\:ss')
$summaryMsg = "Готово в $Target за $elapsed. Скачано: $($ok.Count), актуально: $($skipped.Count), ошибок: $($failed.Count), вручную: $($manual.Count)."

Title 'ГОТОВО'
Say "  $summaryMsg" 'Green'
Send-CompletionNotifications 'Флешка сервисника готова' $summaryMsg ($failed.Count -gt 0)

if ($todo.Count -and -not $NoPrompt) {
    if (Ask-YesNo '  Открыть страницы оставшихся файлов в браузере?' $false) {
        foreach ($t in $todo) { if ($t.page) { Start-Process $t.page; Start-Sleep -Milliseconds 350 } }
    }
}
if (-not $NoPrompt) { Read-Host "`nEnter — выход" }
