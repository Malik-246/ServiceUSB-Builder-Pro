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
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor 3072 } catch {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
}
$OutputEncoding = [System.Text.Encoding]::UTF8
try { [Console]::InputEncoding  = [System.Text.Encoding]::UTF8 } catch {}
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
try { [Console]::Title = 'ServiceUSB Builder PRO v2.1' } catch {}

$Here           = Split-Path -Parent $MyInvocation.MyCommand.Path
$UA             = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0 Safari/537.36'
$HasCurl        = [bool](Get-Command curl.exe -ErrorAction SilentlyContinue)
$HasSchannelCurl = $false
if ($HasCurl) {
    try {
        $cv = (& curl.exe --version 2>&1) -join ' '
        if ($cv -match 'Schannel|WinSSL') { $HasSchannelCurl = $true }
    } catch {}
}
$HasWinget      = [bool](Get-Command winget.exe -ErrorAction SilentlyContinue)
$IsGuiChild     = ($env:SUSB_GUI -eq '1')
$Stopwatch      = [System.Diagnostics.Stopwatch]::StartNew()
$HerePauseFlag  = Join-Path $Here 'pause.flag'
$HereCancelFlag = Join-Path $Here 'cancel.flag'
$HereSession    = Join-Path $Here 'last-session.json'
$HereStatus     = Join-Path $Here 'live-status.json'
$script:TargetPauseFlag   = ''
$script:TargetCancelFlag  = ''
$script:PauseRequested    = $false
$script:CancelRequested   = $false
$script:CurrentTargetRoot = ''
$script:CurrentToolName   = ''
$script:CurrentToolExpectedMb = 0
$script:CurrentDoneCount  = 0
$script:TotalToolsCount   = 0
$script:LastErrorMsg      = ''

Get-ChildItem $Here -Recurse -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue
if (Test-Path $HerePauseFlag)  { Remove-Item $HerePauseFlag  -Force -ErrorAction SilentlyContinue }
if (Test-Path $HereCancelFlag) { Remove-Item $HereCancelFlag -Force -ErrorAction SilentlyContinue }

function Say($text, $color = 'Gray') {
    Write-Host $text -ForegroundColor $color
    try { [Console]::Out.Flush() } catch {}
}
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

function Poll-ControlFlags {
    if ((Test-Path $HereCancelFlag) -or ($script:TargetCancelFlag -and (Test-Path $script:TargetCancelFlag))) {
        $script:CancelRequested = $true
    }
    if ((Test-Path $HerePauseFlag) -or ($script:TargetPauseFlag -and (Test-Path $script:TargetPauseFlag))) {
        $script:PauseRequested = $true
    }
    try {
        if ([Console]::KeyAvailable) {
            $k = [Console]::ReadKey($true)
            if ($k.Key -eq [ConsoleKey]::Escape) {
                $script:CancelRequested = $true
            } elseif ($k.Key -eq [ConsoleKey]::P -or $k.KeyChar -eq 'p' -or $k.KeyChar -eq 'P' -or $k.KeyChar -eq 'з' -or $k.KeyChar -eq 'З') {
                $script:PauseRequested = $true
            }
        }
    } catch {}
}

function Test-CancelRequested {
    Poll-ControlFlags
    return $script:CancelRequested
}

function Test-PauseRequested {
    Poll-ControlFlags
    return $script:PauseRequested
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

function Write-GuiStatus($targetRoot, $pct, $currentName, $doneCount, $totalCount, $stateLabel, $stage = 'prepare', $stageText = '', $downloadedMb = 0, $totalMb = 0, $speedMbps = 0, $itemPercent = -1, $lastError = '', $writeDrive = '') {
    try {
        $calcItemPct = $itemPercent
        if ($calcItemPct -lt 0) {
            if ($stateLabel -eq 'completed') { $calcItemPct = 100 }
            elseif ($totalMb -gt 0 -and $downloadedMb -ge 0) { $calcItemPct = [int][Math]::Min(99, [Math]::Round(($downloadedMb / $totalMb) * 100)) }
            else { $calcItemPct = 0 }
        }
        if (-not $stageText) {
            switch ($stage) {
                'prepare'   { $stageText = 'Подготовка' }
                'download'  { $stageText = 'Скачивание' }
                'extract'   { $stageText = 'Распаковка' }
                'install'   { $stageText = 'Установка / кэш' }
                'drivers'   { $stageText = 'Драйверпаки' }
                'paused'    { $stageText = 'Пауза' }
                'cancelled' { $stageText = 'Отменено' }
                'error'     { $stageText = 'Ошибка' }
                'completed' { $stageText = 'Готово' }
                default     { $stageText = 'Обработка' }
            }
        }
        $obj = @{
            percent      = [int][Math]::Max(0, [Math]::Min(100, $pct))
            itemPercent  = [int][Math]::Max(0, [Math]::Min(100, $calcItemPct))
            current      = [string]$currentName
            stage        = [string]$stage
            stageText    = [string]$stageText
            downloadedMb = [Math]::Round([double]$downloadedMb, 1)
            totalMb      = [Math]::Round([double]$totalMb, 1)
            speedMbps    = [Math]::Round([double]$speedMbps, 1)
            doneCount    = [int]$doneCount
            totalCount   = [int]$totalCount
            state        = [string]$stateLabel
            lastError    = [string]$lastError
            target       = [string]$targetRoot
            writeDrive   = [string]$writeDrive
            updatedAt    = (Get-Date -Format 'HH:mm:ss')
        }
        $json = $obj | ConvertTo-Json -Depth 3
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        $tmpStatus = $HereStatus + '.tmp'
        [System.IO.File]::WriteAllText($tmpStatus, $json, $utf8NoBom)
        Move-Item $tmpStatus $HereStatus -Force
        if ($targetRoot) {
            $bDir = Join-Path $targetRoot '_Builder'
            if (Test-Path $bDir) {
                $targetSt = Join-Path $bDir 'status.json'
                [System.IO.File]::WriteAllText($targetSt, $json, $utf8NoBom)
            }
        }
    } catch {}
}

# ---------- Конфиг ----------
$cfgPath = Join-Path $Here 'tools.json'
if (-not (Test-Path $cfgPath)) {
    Write-GuiStatus '' 0 'Ошибка конфигурации' 0 0 'error' 'error' 'Ошибка' 0 0 0 0 'Файл tools.json не найден рядом со скриптом.'
    throw "Файл tools.json не найден рядом со скриптом."
}
$cfg = Get-Content $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json

$RefreshDays     = if ($cfg.refresh_days) { [int]$cfg.refresh_days } else { [int]'__REFRESH_DAYS__' }
$ResumeCurl      = if ($null -ne $cfg.engine.resume_with_curl) { [bool]$cfg.engine.resume_with_curl } else { ('__RESUME_CURL__' -eq 'true') }
$UseAria2        = if ($null -ne $cfg.engine.use_aria2_for_large_files) { [bool]$cfg.engine.use_aria2_for_large_files } else { ('__USE_ARIA2__' -eq 'true') }
$VerifyChecksums = if ($null -ne $cfg.engine.verify_checksums) { [bool]$cfg.engine.verify_checksums } else { ('__VERIFY_CHECKSUMS__' -eq 'true') }
$ParallelStreams = if ($cfg.engine.parallel_streams) { [Math]::Max(1, [Math]::Min(16, [int]$cfg.engine.parallel_streams)) } else { [Math]::Max(1, [Math]::Min(16, [int]'__PARALLEL_STREAMS__')) }
$RetryLimit      = if ($cfg.engine.auto_retry_count) { [int]$cfg.engine.auto_retry_count } else { [int]'__RETRY_LIMIT__' }

$script:SecretsCfg = $null
$secretsPath = Join-Path $Here 'secrets.json'
if (Test-Path $secretsPath) {
    try { $script:SecretsCfg = Get-Content $secretsPath -Raw -Encoding UTF8 | ConvertFrom-Json } catch {}
}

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

function Get-SecretValue($envName, $secretProp, $cfgVal) {
    $envVal = [Environment]::GetEnvironmentVariable($envName)
    if (-not [string]::IsNullOrWhiteSpace($envVal)) { return $envVal.Trim() }
    if ($script:SecretsCfg -and $script:SecretsCfg.PSObject.Properties[$secretProp]) {
        $sVal = [string]$script:SecretsCfg.$secretProp
        if (-not [string]::IsNullOrWhiteSpace($sVal)) { return $sVal.Trim() }
    }
    if (-not [string]::IsNullOrWhiteSpace([string]$cfgVal)) { return ([string]$cfgVal).Trim() }
    return ''
}

function Send-CompletionNotifications($title, $summaryText, $isError = $false) {
    $nCfg = $cfg.notifications
    $doToast = if ($null -ne $nCfg.windows_toast) { [bool]$nCfg.windows_toast } else { ('__WIN_TOAST__' -eq 'true') }
    $doSound = if ($null -ne $nCfg.sound_chime)   { [bool]$nCfg.sound_chime }   else { ('__SOUND_CHIME__' -eq 'true') }
    $doVoice = if ($null -ne $nCfg.voice_announcement) { [bool]$nCfg.voice_announcement } else { ('__VOICE_ANNOUNCEMENT__' -eq 'true') }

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

    $tgOn = if ($null -ne $nCfg.telegram_enabled) { [bool]$nCfg.telegram_enabled } else { ('__TELEGRAM_ENABLED__' -eq 'true') }
    $tgT  = Get-SecretValue 'SUSB_TG_BOT_TOKEN' 'telegram_bot_token' $nCfg.telegram_bot_token
    $tgC  = Get-SecretValue 'SUSB_TG_CHAT_ID'   'telegram_chat_id'   $nCfg.telegram_chat_id
    if ($tgOn -and $tgT -and $tgC) {
        try {
            $tgPayload = @{ chat_id = $tgC; text = "[$title]`n$summaryText" } | ConvertTo-Json
            Invoke-RestMethod -Uri "https://api.telegram.org/bot$tgT/sendMessage" -Method Post -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($tgPayload)) | Out-Null
            Say '  [Уведомление] Отправлено в Telegram' 'DarkCyan'
        } catch { Say "  [Уведомление] Ошибка Telegram: $($_.Exception.Message)" 'DarkYellow' }
    }

    $ntfyOn = if ($null -ne $nCfg.ntfy_enabled) { [bool]$nCfg.ntfy_enabled } else { ('__NTFY_ENABLED__' -eq 'true') }
    $ntfyT  = if ($nCfg.ntfy_topic) { $nCfg.ntfy_topic } else { '__NTFY_TOPIC__' }
    if ($ntfyOn -and $ntfyT) {
        try {
            Invoke-RestMethod -Uri "https://ntfy.sh/$ntfyT" -Method Post -Headers @{ 'Title' = $title } -Body ([Text.Encoding]::UTF8.GetBytes($summaryText)) | Out-Null
            Say '  [Уведомление] Отправлено в ntfy.sh' 'DarkCyan'
        } catch { Say "  [Уведомление] Ошибка ntfy.sh: $($_.Exception.Message)" 'DarkYellow' }
    }

    $whOn  = if ($null -ne $nCfg.webhook_enabled) { [bool]$nCfg.webhook_enabled } else { ('__WEBHOOK_ENABLED__' -eq 'true') }
    $whUrl = Get-SecretValue 'SUSB_WEBHOOK_URL' 'webhook_url' $nCfg.webhook_url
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

function Get-WatchBytes($watchPath) {
    if ([string]::IsNullOrWhiteSpace($watchPath) -or -not (Test-Path $watchPath)) { return [int64]0 }
    try {
        if (Test-Path $watchPath -PathType Leaf) {
            return [int64](Get-Item $watchPath -ErrorAction SilentlyContinue).Length
        }
        if (Test-Path $watchPath -PathType Container) {
            $sum = [int64]0
            foreach ($f in (Get-ChildItem $watchPath -Recurse -File -ErrorAction SilentlyContinue)) {
                $sum += $f.Length
            }
            return $sum
        }
    } catch {}
    return [int64]0
}

# Заметки пишем только если в них есть что-то критичное (пароль к архиву и т.п.) — остальное шум
function Write-ToolNote($t, $dest) {
    try {
        if ($t.note -and ([string]$t.note -match '(?i)парол|password|ключ|key')) {
            $t.note | Set-Content (Join-Path $dest "$($t.name) - ПАРОЛЬ.txt") -Encoding UTF8
        }
    } catch {}
}

function Invoke-CurlText($url, $agent, $referer = '') {
    $argsList = @('-sL', '-A', $agent, '--connect-timeout', '25')
    if ($HasSchannelCurl) { $argsList += '--ssl-no-revoke' }
    if ($referer) { $argsList += @('-e', $referer) }
    $argsList += $url
    return ((& curl.exe @argsList) -join "`n")
}

function Invoke-ProcessWithPause($exePath, $argArray, $watchPath = '', $stageCode = 'download', $stageDesc = '', $pctFile = '', $workingDir = '') {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $exePath
    if ($workingDir -and (Test-Path $workingDir)) {
        $psi.WorkingDirectory = $workingDir
    }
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

    $wDrive = ''
    try { if ($watchPath) { $wDrive = [IO.Path]::GetPathRoot([string]$watchPath) } } catch {}
    $lastSampleBytes = Get-WatchBytes $watchPath
    $lastSampleTime  = [DateTime]::UtcNow
    $lastLogTime     = [DateTime]::UtcNow
    $lastUiTime      = [DateTime]::UtcNow.AddSeconds(-1)

    while (-not $proc.HasExited) {
        if (Test-CancelRequested) {
            try { & taskkill.exe /PID $proc.Id /T /F *> $null } catch {}
            try { if (-not $proc.HasExited) { $proc.Kill() } } catch {}
            Start-Sleep -Milliseconds 300
            throw '__CANCEL_REQUESTED__'
        }
        if (Test-PauseRequested) {
            try { & taskkill.exe /PID $proc.Id /T /F *> $null } catch {}
            try { if (-not $proc.HasExited) { $proc.Kill() } } catch {}
            Start-Sleep -Milliseconds 300
            throw '__PAUSE_REQUESTED__'
        }

        $now = [DateTime]::UtcNow
        if (($now - $lastUiTime).TotalMilliseconds -ge 550) {
            $bytes = Get-WatchBytes $watchPath
            $dtSec = [Math]::Max(0.2, ($now - $lastSampleTime).TotalSeconds)
            $delta = [Math]::Max([int64]0, $bytes - $lastSampleBytes)
            $speed = [Math]::Round(($delta / 1MB) / $dtSec, 1)
            if ($dtSec -ge 1.2) {
                $lastSampleBytes = $bytes
                $lastSampleTime  = $now
            }
            $dlMb = [Math]::Round($bytes / 1MB, 1)
            $totMb = [double]$script:CurrentToolExpectedMb
            $itemPct = if ($totMb -gt 0 -and $bytes -gt 0) { [int][Math]::Min(99, [Math]::Round(($dlMb / $totMb) * 100)) } else { 0 }
            $pp = -1
            if ($pctFile -and (Test-Path $pctFile)) {
                try {
                    $pfs = [IO.File]::Open($pctFile, 'Open', 'Read', 'ReadWrite')
                    try {
                        $take = [int][Math]::Min(400, $pfs.Length)
                        if ($take -gt 0) {
                            [void]$pfs.Seek(-$take, 'End')
                            $pbuf = New-Object byte[] $take
                            [void]$pfs.Read($pbuf, 0, $take)
                            $pm = [regex]::Matches([Text.Encoding]::ASCII.GetString($pbuf), '(\d{1,3})%')
                            if ($pm.Count -gt 0) { $pp = [int]$pm[$pm.Count - 1].Groups[1].Value }
                        }
                    } finally { $pfs.Close() }
                } catch {}
            }
            if ($stageCode -eq 'extract') {
                $itemPct = if ($pp -ge 0) { [int][Math]::Min(99, $pp) } else { 0 }
                $speed = 0; $dlMb = 0; $totMb = 0
            }
            $totCnt = [Math]::Max(1, $script:TotalToolsCount)
            if ($stageCode -eq 'drivers') {
                $smoothPct = [int][Math]::Min(99, [Math]::Round(92.0 + ($itemPct / 100.0) * 7.0))
            } else {
                $basePct = ($script:CurrentDoneCount / $totCnt) * 100.0
                $smoothPct = [int][Math]::Min(99, [Math]::Round($basePct + ($itemPct / 100.0) * (100.0 / $totCnt)))
            }
            $desc = if ($stageDesc) { $stageDesc } else { $script:CurrentToolName }
            Write-GuiStatus $script:CurrentTargetRoot $smoothPct $script:CurrentToolName $script:CurrentDoneCount $script:TotalToolsCount 'running' $stageCode $desc $dlMb $totMb $speed $itemPct $script:LastErrorMsg $wDrive
            $lastUiTime = $now

            if ($stageCode -eq 'extract') {
                if (($now - $lastLogTime).TotalSeconds -ge 10) {
                    $ppTxt = if ($pp -ge 0) { "$pp%" } else { 'идёт...' }
                    Say "  ... распаковка $ppTxt" 'DarkGray'
                    $lastLogTime = $now
                }
            } elseif ($bytes -gt 0 -and ($now - $lastLogTime).TotalSeconds -ge $(if ($speed -ge 0.1) { 5 } else { 30 })) {
                $totPart = if ($totMb -gt 0) { " / $totMb МБ" } else { '' }
                Say ("  ... {0:N1} МБ{1} · {2:N1} МБ/с" -f $dlMb, $totPart, $speed) 'DarkGray'
                $lastLogTime = $now
            }
        }
        Start-Sleep -Milliseconds 250
    }
    return $proc.ExitCode
}

function Find-Existing7Zip {
    $cmd7z = Get-Command '7z.exe' -ErrorAction SilentlyContinue
    if ($cmd7z -and $cmd7z.Source -and (Test-Path $cmd7z.Source)) { return $cmd7z.Source }
    $sevenDir = Join-Path $env:TEMP 'ServiceUSB-7zip'
    foreach ($p in @(
        (Join-Path $env:ProgramFiles '7-Zip\7z.exe'),
        (Join-Path ${env:ProgramFiles(x86)} '7-Zip\7z.exe'),
        (Join-Path $env:LOCALAPPDATA 'Programs\7-Zip\7z.exe'),
        (Join-Path $Here 'tools\7z\7z.exe'),
        (Join-Path $sevenDir '7z.exe'),
        (Join-Path $sevenDir 'Files\7-Zip\7z.exe'),
        (Join-Path $sevenDir 'PFiles\7-Zip\7z.exe')
    )) {
        if ($p -and (Test-Path $p)) { return $p }
    }
    if (Test-Path $sevenDir) {
        $foundWithDll = Get-ChildItem $sevenDir -Recurse -Filter '7z.exe' -ErrorAction SilentlyContinue | Where-Object { Test-Path (Join-Path $_.DirectoryName '7z.dll') } | Select-Object -First 1
        if ($foundWithDll) { return $foundWithDll.FullName }
        $foundAny = Get-ChildItem $sevenDir -Recurse -Filter '7z.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($foundAny) { return $foundAny.FullName }
    }
    return $null
}

function Ensure-7Zip {
    $existing = Find-Existing7Zip
    if ($existing) { return $existing }

    $sevenDir = Join-Path $env:TEMP 'ServiceUSB-7zip'
    New-Item -ItemType Directory $sevenDir -Force | Out-Null

    # 1. Портативная распаковка MSI (гарантирует 7z.exe + 7z.dll без установки в систему)
    try {
        Say '  Скачиваю портативный 7-Zip (MSI)...' 'DarkCyan'
        $msiUrl = 'https://www.7-zip.org/a/7z2301-x64.msi'
        $msiFile = '7z2301-x64.msi'
        $msiSha = ''
        try {
            $a = Get-GithubAsset 'ip7z/7zip' '^7z\d+-x64\.msi$'
            $msiUrl = $a.Url; $msiFile = $a.File; $msiSha = $a.Sha256
        } catch {}
        $msiPath = Join-Path $sevenDir $msiFile
        if (-not (Test-Path $msiPath)) {
            Get-WebFile $msiUrl $msiPath
            [void](Test-DownloadedFileIntegrity $msiPath $msiSha)
        }
        $msiOut = Join-Path $sevenDir 'msi'
        if (Test-Path $msiOut) { Remove-Item $msiOut -Recurse -Force -ErrorAction SilentlyContinue }
        New-Item -ItemType Directory $msiOut -Force | Out-Null
        $q = [char]34
        Start-Process -FilePath 'msiexec.exe' -ArgumentList @('/a', ($q + $msiPath + $q), '/qn', ('TARGETDIR=' + $q + $msiOut + $q)) -Wait -WindowStyle Hidden | Out-Null
        $found = Find-Existing7Zip
        if ($found) { return $found }
    } catch {
        if ($_.Exception.Message -eq '__CANCEL_REQUESTED__') { throw '__CANCEL_REQUESTED__' }
        if ($_.Exception.Message -eq '__PAUSE_REQUESTED__') { throw '__PAUSE_REQUESTED__' }
    }

    # 2. Резерв через winget
    if ($HasWinget) {
        try {
            & winget.exe install --id 7zip.7zip -e --silent --accept-package-agreements --accept-source-agreements *> $null
            $found = Find-Existing7Zip
            if ($found) { return $found }
        } catch {}
    }

    # 3. Резерв через EXE-установщик 7-Zip с GitHub
    try {
        $aExe = Get-GithubAsset 'ip7z/7zip' '^7z\d+-x64\.exe$'
        $inst = Join-Path $sevenDir $aExe.File
        if (-not (Test-Path $inst)) {
            Get-WebFile $aExe.Url $inst
            [void](Test-DownloadedFileIntegrity $inst $aExe.Sha256)
        }
        $q = [char]34
        Start-Process -FilePath 'cmd.exe' -ArgumentList @('/c', ($q + $q + $inst + $q + ' /S /D=' + $q + $sevenDir + $q + $q)) -Wait -WindowStyle Hidden | Out-Null
        $found = Find-Existing7Zip
        if ($found) { return $found }
    } catch {
        if ($_.Exception.Message -eq '__CANCEL_REQUESTED__') { throw '__CANCEL_REQUESTED__' }
        if ($_.Exception.Message -eq '__PAUSE_REQUESTED__') { throw '__PAUSE_REQUESTED__' }
    }

    # 4. Минимальный консольный 7zr.exe (для .7z)
    $szr = Join-Path $sevenDir '7zr.exe'
    try {
        if (-not (Test-Path $szr)) { Get-WebFile 'https://www.7-zip.org/a/7zr.exe' $szr }
        if (Test-Path $szr) { return $szr }
    } catch {}

    throw '7z.exe не найден после попытки портативной установки 7-Zip'
}

function Expand-AnyArchive($archivePath, $destDir, $password = '') {
    if (Test-Path $destDir) { Remove-Item $destDir -Recurse -Force }
    New-Item -ItemType Directory $destDir -Force | Out-Null
    $arcName = [IO.Path]::GetFileName($archivePath)
    if ([string]::IsNullOrWhiteSpace($password) -and ($arcName -match 'strelec')) {
        $password = 'strelec'
    }
    Write-GuiStatus $script:CurrentTargetRoot ([int](($script:CurrentDoneCount / [Math]::Max(1, $script:TotalToolsCount)) * 100)) $script:CurrentToolName $script:CurrentDoneCount $script:TotalToolsCount 'running' 'extract' "Распаковка $arcName" 0 $script:CurrentToolExpectedMb 0 65 $script:LastErrorMsg
    if ($archivePath -match '\.zip$' -and -not $password) {
        try {
            Expand-Archive -Path $archivePath -DestinationPath $destDir -Force
            return
        } catch {}
    }
    try {
        $sz = Ensure-7Zip
        $pctFile = Join-Path $env:TEMP 'ServiceUSB-extract.pct'
        $cmdFile = Join-Path $env:TEMP 'ServiceUSB-extract.cmd'
        $q = [char]34
        $pwList = if ($password) { @("-p$password", '-p-') } else { @('-p-') }
        $lastCode = 1
        foreach ($pwArg in $pwList) {
            Remove-Item $pctFile -Force -ErrorAction SilentlyContinue
            $cmdLine = ($q + $sz + $q + ' x ' + $q + '-o' + $destDir + $q + ' ' + $pwArg + ' -y -bsp1 -bso0 ' + $q + $archivePath + $q + ' > ' + $q + $pctFile + $q + ' 2>&1')
            $cmdLines = @('@echo off', 'chcp 65001 >nul', $cmdLine)
            [IO.File]::WriteAllText($cmdFile, ($cmdLines -join [Environment]::NewLine), (New-Object System.Text.UTF8Encoding($false)))
            $lastCode = Invoke-ProcessWithPause 'cmd.exe' @('/c', $cmdFile) $destDir 'extract' "Распаковка $arcName" $pctFile
            if ($lastCode -eq 0) { return }
        }
        throw "7z код $lastCode"
    } catch {
        if ($_.Exception.Message -eq '__CANCEL_REQUESTED__') { throw '__CANCEL_REQUESTED__' }
        if ($_.Exception.Message -eq '__PAUSE_REQUESTED__') { throw '__PAUSE_REQUESTED__' }
        if (-not $password -and (Get-Command 'tar.exe' -ErrorAction SilentlyContinue)) {
            $tCode = Invoke-ProcessWithPause 'tar.exe' @('-xf', $archivePath, '-C', $destDir) $destDir 'extract' "Распаковка $arcName"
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

function Invoke-Aria2Http($url, $targetFile, $referer = '', $stageLabel = '') {
    try {
        $aria2 = Ensure-Aria2
        $outDir = Split-Path $targetFile -Parent
        $outName = Split-Path $targetFile -Leaf
        New-Item -ItemType Directory $outDir -Force | Out-Null
        $hasAriaCtrl = Test-Path "$targetFile.aria2"
        if ((Test-Path $targetFile) -and -not $hasAriaCtrl) {
            $curLen = (Get-Item $targetFile).Length
            if ($curLen -lt 1MB -or (Test-IsHtml $targetFile)) {
                Remove-Item $targetFile -Force -ErrorAction SilentlyContinue
            } else {
                return $false
            }
        }
        $allowOverwriteArg = if ($hasAriaCtrl) { '--allow-overwrite=false' } else { '--allow-overwrite=true' }
        $ariaConn = [Math]::Max(1, [Math]::Min(16, $ParallelStreams))
        $lbl = if ($stageLabel) { $stageLabel } else { "Скачивание $outName (aria2c x$ariaConn)" }
        $aArgs = @(
            "--dir=$outDir",
            "--out=$outName",
            '--continue=true',
            $allowOverwriteArg,
            '--auto-save-interval=5',
            '--auto-file-renaming=false',
            "--max-connection-per-server=$ariaConn",
            "--split=$ariaConn",
            '--min-split-size=1M',
            '--piece-length=1M',
            '--disk-cache=64M',
            '--file-allocation=none',
            '--stream-piece-selector=geom',
            '--max-overall-download-limit=0',
            '--max-tries=3',
            '--retry-wait=2',
            '--connect-timeout=20',
            '--console-log-level=warn',
            '-U', 'Wget/1.21.4'
        )
        if (-not [string]::IsNullOrWhiteSpace($referer) -and $url -notmatch 'sourceforge\.net') {
            $aArgs += "--referer=$referer"
        }
        $aArgs += $url
        $code = Invoke-ProcessWithPause $aria2 $aArgs $targetFile 'download' $lbl
        if ($code -eq 0 -and (Test-Path $targetFile) -and (Get-Item $targetFile).Length -ge 10KB -and -not (Test-IsHtml $targetFile)) {
            return $true
        }
        if (-not (Test-Path "$targetFile.aria2") -and (Test-Path $targetFile)) {
            $curAfter = (Get-Item $targetFile).Length
            if ($curAfter -lt 1MB -or (Test-IsHtml $targetFile)) {
                Remove-Item $targetFile -Force -ErrorAction SilentlyContinue
            }
        }
    } catch {
        if ($_.Exception.Message -eq '__CANCEL_REQUESTED__') { throw '__CANCEL_REQUESTED__' }
        if ($_.Exception.Message -eq '__PAUSE_REQUESTED__')  { throw '__PAUSE_REQUESTED__' }
    }
    return $false
}

# Защитник Windows иногда блокирует безвредные утилиты (NirSoft и т.п. — «HackTool»).
# Тогда временно исключаем папку загрузки из проверки, качаем заново, а при выходе исключение снимаем.
$script:DefenderExclusions = New-Object System.Collections.ArrayList
function Add-DefenderExclusionTemp($path) {
    try {
        if (-not $path) { return $false }
        if ($script:DefenderExclusions -contains $path) { return $true }
        Add-MpPreference -ExclusionPath $path -ErrorAction Stop
        [void]$script:DefenderExclusions.Add($path)
        if ($script:DefenderExclusions.Count -eq 1) {
            Register-EngineEvent -SourceIdentifier PowerShell.Exiting -MessageData $script:DefenderExclusions -Action {
                foreach ($p in @($Event.MessageData)) { try { Remove-MpPreference -ExclusionPath $p -ErrorAction SilentlyContinue } catch {} }
            } | Out-Null
        }
        return $true
    } catch { return $false }
}

function Get-WebFile($url, $outFile, $referer = '') {
    try { Get-WebFileCore $url $outFile $referer; return }
    catch {
        $m = [string]$_.Exception.Message
        if ($m -notmatch 'virus or potentially unwanted|вирус|нежелательн') { throw }
        $dir = Split-Path $outFile -Parent
        Say "  Защитник Windows заблокировал файл (скорее всего, ложное срабатывание). Временно исключаю папку из проверки: $dir" 'Yellow'
        if (Add-DefenderExclusionTemp $dir) {
            Say '  Исключение будет снято при завершении сборки. Повторяю загрузку...' 'DarkYellow'
            Start-Sleep -Seconds 2
            Get-WebFileCore $url $outFile $referer
            return
        }
        Say "  Не удалось добавить исключение (нужны права администратора или включена защита от изменений). Добавьте вручную: Windows Security -> Защита от вирусов -> Исключения -> папка $dir" 'Red'
        throw
    }
}

function Get-WebFileCore($url, $outFile, $referer = '') {
    $tmp = "$outFile.part"
    $fName = [IO.Path]::GetFileName($outFile)
    $lastErr = ''
    $sendReferer = (-not [string]::IsNullOrWhiteSpace($referer)) -and ($url -notmatch 'sourceforge\.net')
    $realSizeBytes = [int64]0
    if ($HasCurl -and ((Test-Path $tmp) -or $script:CurrentToolExpectedMb -le 0)) {
        try {
            $hArgs = @('-sIL', '--max-time', '10', '-A', 'Wget/1.21.4')
            if ($HasSchannelCurl) { $hArgs += '--ssl-no-revoke' }
            if ($sendReferer) { $hArgs += @('-e', $referer) }
            $hArgs += $url
            $hdr = (& curl.exe @hArgs 2>$null) -join [Environment]::NewLine
            $lens = [regex]::Matches($hdr, '(?im)^content-length:\s*(\d+)')
            if ($lens.Count -gt 0) {
                $realSizeBytes = [int64]$lens[$lens.Count - 1].Groups[1].Value
                $realMb = [Math]::Round([double]$realSizeBytes / 1MB, 1)
                if ($realMb -ge 5) { $script:CurrentToolExpectedMb = $realMb }
            }
        } catch {}
    }
    if ($UseAria2 -and ($outFile -notmatch 'ServiceUSB-aria2') -and ($script:CurrentToolExpectedMb -ge 8 -or $realSizeBytes -ge 8MB)) {
        if (Invoke-Aria2Http $url $tmp $referer "Скачивание $fName (aria2c x$ParallelStreams)") {
            Move-Item $tmp $outFile -Force
            return
        }
    }
    foreach ($agent in @('Wget/1.21.4', $UA)) {
        for ($attempt = 1; $attempt -le $RetryLimit; $attempt++) {
            if (Test-CancelRequested) { throw '__CANCEL_REQUESTED__' }
            if (Test-PauseRequested)  { throw '__PAUSE_REQUESTED__' }
            try {
                $useRef = $sendReferer -and ($attempt -eq 1)
                if ($HasCurl) {
                    $curlArgs = @('-L', '--fail', '--retry', '3', '--retry-delay', '3', '--connect-timeout', '30', '-A', $agent)
                    if ($HasSchannelCurl) { $curlArgs += '--ssl-no-revoke' }
                    if ($attempt -ge 2) { $curlArgs += '--http1.1' }
                    if ($IsGuiChild) { $curlArgs += '-sS' }
                    if ($useRef) { $curlArgs += @('-e', $referer) }
                    if ($ResumeCurl -and (Test-Path $tmp)) {
                        $curlArgs += @('-C', '-')
                    }
                    $curlArgs += @('-o', $tmp, $url)
                    $code = Invoke-ProcessWithPause 'curl.exe' $curlArgs $tmp 'download' "Скачивание $fName"
                    if ($code -ne 0) {
                        if ($code -eq 33 -and (Test-Path $tmp) -and $realSizeBytes -gt 0 -and ((Get-Item $tmp).Length -eq $realSizeBytes) -and -not (Test-IsHtml $tmp)) {
                            Move-Item $tmp $outFile -Force
                            return
                        }
                        if (($code -eq 33 -or $code -eq 22) -and (Test-Path $tmp)) {
                            Remove-Item $tmp -Force
                        }
                        throw "curl код $code"
                    }
                } else {
                    if (Test-Path $tmp) { Remove-Item $tmp -Force }
                    $hdrs = @{}
                    if ($useRef) { $hdrs['Referer'] = $referer }
                    Write-GuiStatus $script:CurrentTargetRoot ([int](($script:CurrentDoneCount / [Math]::Max(1, $script:TotalToolsCount)) * 100)) $script:CurrentToolName $script:CurrentDoneCount $script:TotalToolsCount 'running' 'download' "Скачивание $fName" 0 $script:CurrentToolExpectedMb 0 15 $script:LastErrorMsg
                    Invoke-WebRequest -Uri $url -OutFile $tmp -UserAgent $agent -Headers $hdrs -UseBasicParsing
                }
                if ((Get-Item $tmp).Length -lt 10KB) { throw 'файл слишком маленький (< 10 КБ)' }
                if (Test-IsHtml $tmp) { throw 'вместо бинарного файла получена HTML-страница' }
                Move-Item $tmp $outFile -Force
                return
            } catch {
                if ($_.Exception.Message -eq '__CANCEL_REQUESTED__') { throw '__CANCEL_REQUESTED__' }
                if ($_.Exception.Message -eq '__PAUSE_REQUESTED__')  { throw '__PAUSE_REQUESTED__' }
                $lastErr = $_.Exception.Message
                if ($attempt -lt $RetryLimit) { Start-Sleep -Seconds 2 }
            }
        }
        if (-not $script:PauseRequested -and -not $script:CancelRequested -and (Test-Path $tmp)) { Remove-Item $tmp -Force }
    }
    if ($HasCurl) {
        try {
            if (Test-CancelRequested) { throw '__CANCEL_REQUESTED__' }
            if (Test-PauseRequested)  { throw '__PAUSE_REQUESTED__' }
            if (Test-Path $tmp) { Remove-Item $tmp -Force }
            Write-GuiStatus $script:CurrentTargetRoot ([int](($script:CurrentDoneCount / [Math]::Max(1, $script:TotalToolsCount)) * 100)) $script:CurrentToolName $script:CurrentDoneCount $script:TotalToolsCount 'running' 'download' "Скачивание $fName" 0 $script:CurrentToolExpectedMb 0 25 $script:LastErrorMsg
            Invoke-WebRequest -Uri $url -OutFile $tmp -UserAgent $UA -UseBasicParsing -TimeoutSec 900
            if ((Get-Item $tmp).Length -ge 10KB -and -not (Test-IsHtml $tmp)) {
                Move-Item $tmp $outFile -Force
                return
            }
            if (Test-Path $tmp) { Remove-Item $tmp -Force }
        } catch {
            if ($_.Exception.Message -eq '__CANCEL_REQUESTED__') { throw '__CANCEL_REQUESTED__' }
            if ($_.Exception.Message -eq '__PAUSE_REQUESTED__')  { throw '__PAUSE_REQUESTED__' }
            if ($_.Exception.Message) {
                $lastErr = if ($lastErr) { "$lastErr; IWR: $($_.Exception.Message)" } else { $_.Exception.Message }
            }
        }
    }
    throw $lastErr
}

function Invoke-FastIsoDownload($url, $outFile, $referer = '') {
    $outDir = Split-Path $outFile -Parent
    $outName = Split-Path $outFile -Leaf
    New-Item -ItemType Directory $outDir -Force | Out-Null
    if ($HasCurl -and $script:CurrentToolExpectedMb -lt 50) {
        try {
            $hArgs = @('-sIL', '--max-time', '12', '-A', 'Wget/1.21.4')
            if ($HasSchannelCurl) { $hArgs += '--ssl-no-revoke' }
            $hArgs += $url
            $hdr = (& curl.exe @hArgs 2>$null) -join [Environment]::NewLine
            $lens = [regex]::Matches($hdr, '(?im)^content-length:\s*(\d+)')
            if ($lens.Count -gt 0) {
                $realMb = [Math]::Round([double]$lens[$lens.Count - 1].Groups[1].Value / 1MB, 1)
                if ($realMb -ge 50) { $script:CurrentToolExpectedMb = $realMb }
            }
        } catch {}
    }
    if ($UseAria2) {
        if ((Invoke-Aria2Http $url $outFile $referer "Скачивание $outName (aria2c x$ParallelStreams)") -and (Test-Path $outFile) -and (Get-Item $outFile).Length -ge 50MB) {
            return
        }
    }
    if ((Test-Path $outFile) -and -not (Test-Path "$outFile.part") -and -not (Test-Path "$outFile.aria2") -and (Get-Item $outFile).Length -ge 5MB -and -not (Test-IsHtml $outFile)) {
        Move-Item $outFile "$outFile.part" -Force -ErrorAction SilentlyContinue
    }
    Get-WebFile $url $outFile $referer
}

function Test-DownloadedFileIntegrity($filePath, $expectedSha256 = '') {
    $actualHash = ''
    if ($VerifyChecksums -or -not [string]::IsNullOrWhiteSpace($expectedSha256)) {
        try {
            $actualHash = (Get-FileHash -Path $filePath -Algorithm SHA256).Hash.ToLowerInvariant()
        } catch {}
    }
    if (-not [string]::IsNullOrWhiteSpace($expectedSha256)) {
        $want = $expectedSha256.Trim().ToLowerInvariant()
        if ($actualHash -and $actualHash -ne $want) {
            throw "SHA-256 не совпал (ожидался $want, получен $actualHash)"
        }
        if ($actualHash) { Say "  [SHA-256 OK] $($actualHash.Substring(0, 12))..." 'DarkGray' }
    } elseif ($VerifyChecksums) {
        if ($filePath -match '\.(exe|msi)$') {
            try {
                $sig = Get-AuthenticodeSignature -FilePath $filePath -ErrorAction SilentlyContinue
                if ($sig -and $sig.Status -eq 'HashMismatch') {
                    throw 'повреждена цифровая подпись файла (HashMismatch)'
                }
            } catch {
                if ($_.Exception.Message -match 'HashMismatch') { throw }
            }
        }
        if ($actualHash) { Say "  [SHA-256] $($actualHash.Substring(0, 12))..." 'DarkGray' }
    }
    return $actualHash
}

function Get-GithubAsset($repo, $pattern) {
    $rel = Invoke-RestMethod "https://api.github.com/repos/$repo/releases/latest" -Headers @{ 'User-Agent' = 'ServiceUSB-Builder-Pro' }
    $asset = $rel.assets | Where-Object { $_.name -match $pattern } | Select-Object -First 1
    if (-not $asset) { throw "в релизе $($rel.tag_name) нет файла по маске $pattern" }
    $expectedSha = ''
    if ($VerifyChecksums) {
        try {
            $sumAsset = $rel.assets | Where-Object { $_.name -ieq "$($asset.name).sha256" -or $_.name -match '(?i)^(sha256sums|checksums)(\.txt)?$' } | Select-Object -First 1
            if ($sumAsset) {
                $sumTxt = (Invoke-WebRequest -Uri $sumAsset.browser_download_url -UserAgent 'ServiceUSB-Builder-Pro' -UseBasicParsing).Content
                foreach ($line in ($sumTxt -split "`r?`n")) {
                    if ($line -match '^\s*([a-fA-F0-9]{64})\s+\*?(.+?)\s*$') {
                        if ($Matches[2] -eq $asset.name -or $sumAsset.name -ieq "$($asset.name).sha256") {
                            $expectedSha = $Matches[1].ToLowerInvariant()
                            break
                        }
                    } elseif ($line -match '^\s*([a-fA-F0-9]{64})\s*$' -and $sumAsset.name -ieq "$($asset.name).sha256") {
                        $expectedSha = $Matches[1].ToLowerInvariant()
                        break
                    }
                }
            }
        } catch {}
    }
    return @{ Url = $asset.browser_download_url; File = $asset.name; Version = $rel.tag_name; Sha256 = $expectedSha }
}

function Get-ScrapedLink($page, $pattern, $base) {
    $cookieFile = Join-Path $env:TEMP 'ServiceUSB-cookies.txt'
    $found = @()
    foreach ($agent in @($UA, 'Wget/1.21.4')) {
        $html = ''
        if ($HasCurl) {
            foreach ($useHttp11 in @($false, $true)) {
                $cArgs = @('-sL', '-A', $agent, '--connect-timeout', '25', '-c', $cookieFile, '-b', $cookieFile)
                if ($HasSchannelCurl) { $cArgs += '--ssl-no-revoke' }
                if ($useHttp11) { $cArgs += '--http1.1' }
                $cArgs += $page
                $html = (& curl.exe @cArgs 2>$null) -join "`n"
                $found = @([regex]::Matches($html, $pattern) | ForEach-Object { $_.Value } | Select-Object -Unique)
                if ($found.Count -gt 0) { break }
            }
        }
        if ($found.Count -eq 0) {
            try {
                $html = (Invoke-WebRequest -Uri $page -UserAgent $agent -TimeoutSec 25 -UseBasicParsing).Content
                $found = @([regex]::Matches($html, $pattern) | ForEach-Object { $_.Value } | Select-Object -Unique)
            } catch {}
        }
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
        $hArgs = @('-sIfL', '-A', 'Wget/1.21.4')
        if ($HasSchannelCurl) { $hArgs += '--ssl-no-revoke' }
        $hArgs += $zipCandidate
        & curl.exe @hArgs *> $null
        if ($LASTEXITCODE -eq 0) { $link = $zipCandidate }
    }
    $cleanLink = ($link -replace '/download(\?.*)?$', '')
    $file = [IO.Path]::GetFileName(($cleanLink -split '\?')[0])
    if (-not $file) { $file = 'download.bin' }
    return @{ Url = $link; File = $file; Version = $file }
}

function Test-UrlHeadOk($testUrl) {
    if ([string]::IsNullOrWhiteSpace($testUrl)) { return $false }
    try {
        if ($HasCurl) {
            $hArgs = @('-sIL', '--max-time', '25', '-A', 'Wget/1.21.4')
            if ($HasSchannelCurl) { $hArgs += '--ssl-no-revoke' }
            $hArgs += $testUrl
            $hdr = (& curl.exe @hArgs 2>$null) -join "`n"
            $blocks = @($hdr -split '(?:\r?\n){2,}' | Where-Object { $_ -match 'HTTP/\S+\s+\d{3}' })
            if ($blocks.Count -gt 0) {
                $lastBlock = $blocks[$blocks.Count - 1]
                if ($lastBlock -match 'HTTP/\S+\s+(?:200|206)' -and $lastBlock -notmatch '(?im)^content-type:\s*text/html') {
                    return $true
                }
            }
            $rArgs = @('-sL', '--max-time', '25', '-A', 'Wget/1.21.4', '--range', '0-0', '-D', '-', '-o', 'NUL')
            if ($HasSchannelCurl) { $rArgs += '--ssl-no-revoke' }
            $rArgs += $testUrl
            $hdr2 = (& curl.exe @rArgs 2>$null) -join "`n"
            $blocks2 = @($hdr2 -split '(?:\r?\n){2,}' | Where-Object { $_ -match 'HTTP/\S+\s+\d{3}' })
            if ($blocks2.Count -gt 0) {
                $lastBlock2 = $blocks2[$blocks2.Count - 1]
                if ($lastBlock2 -match 'HTTP/\S+\s+(?:200|206)' -and $lastBlock2 -notmatch '(?im)^content-type:\s*text/html') {
                    return $true
                }
            }
        }
        try {
            $req = [System.Net.HttpWebRequest]::Create($testUrl)
            $req.Method = 'GET'
            $req.UserAgent = 'Wget/1.21.4'
            $req.Timeout = 25000
            $req.AllowAutoRedirect = $true
            $req.AddRange(0, 1)
            $resp = [System.Net.HttpWebResponse]$req.GetResponse()
            try {
                $code = [int]$resp.StatusCode
                $ctype = [string]$resp.ContentType
                return (($code -eq 200 -or $code -eq 206) -and ($ctype -notmatch 'text/html'))
            } finally {
                $resp.Close()
            }
        } catch {
            $resp = Invoke-WebRequest -Uri $testUrl -Method Head -TimeoutSec 25 -UserAgent 'Wget/1.21.4' -UseBasicParsing
            $ctype = [string]$resp.Headers['Content-Type']
            return ($resp.StatusCode -ge 200 -and $resp.StatusCode -lt 400 -and ($ctype -notmatch 'text/html'))
        }
    } catch {
        return $false
    }
}

function Get-SafeEsdWorkDir($subName) {
    $base = $env:TEMP
    if ([string]::IsNullOrWhiteSpace($base) -or ($base -notmatch '^[A-Za-z]:\\[A-Za-z0-9_.\-\\]+$')) {
        $base = Join-Path $env:SystemDrive 'ServiceUSB-Temp'
    }
    $dir = Join-Path $base $subName
    New-Item -ItemType Directory $dir -Force | Out-Null
    return $dir
}

function Ensure-EsdDecrypter {
    $toolDir = Get-SafeEsdWorkDir 'ServiceUSB-esdtool'
    $decryptCmd = Join-Path $toolDir 'decrypt.cmd'
    $cdimageExe = Join-Path $toolDir 'bin\cdimage.exe'
    $wimlibExe  = Join-Path $toolDir 'bin\wimlib-imagex.exe'
    $esddecExe  = Join-Path $toolDir 'bin\esddecrypt.exe'
    if (-not ((Test-Path $decryptCmd) -and (Test-Path $cdimageExe) -and (Test-Path $wimlibExe) -and (Test-Path $esddecExe))) {
        Say '  Загружаю утилиту конвертации Microsoft ESD -> ISO (esd-decrypter-wimlib)...' 'DarkCyan'
        $zipPath = Join-Path (Get-SafeEsdWorkDir 'ServiceUSB-esdzip') 'BatUtil-master.zip'
        $stageDir = Join-Path (Get-SafeEsdWorkDir 'ServiceUSB-esdzip') 'extracted'
        Get-WebFile 'https://github.com/abbodi1406/BatUtil/archive/refs/heads/master.zip' $zipPath
        if (Test-Path $stageDir) { Remove-Item $stageDir -Recurse -Force -ErrorAction SilentlyContinue }
        Expand-Archive -Path $zipPath -DestinationPath $stageDir -Force
        $srcCmd = Get-ChildItem $stageDir -Recurse -Filter 'decrypt.cmd' -File | Select-Object -First 1
        if (-not $srcCmd) { throw 'decrypt.cmd не найден в архиве BatUtil' }
        Copy-Item (Join-Path $srcCmd.DirectoryName '*') $toolDir -Recurse -Force
        Remove-Item $stageDir -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item $zipPath -Force -ErrorAction SilentlyContinue
    }
    Get-ChildItem $toolDir -Recurse -File -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue

    $iniPath = Join-Path $toolDir 'DecryptConfig.ini'
    $iniText = @(
        '[decrypt-ESD]',
        'AutoStart    =2',
        'ISOnameESD   =0',
        'SkipISO      =0',
        'MultiChoice  =0',
        'CheckWinre   =1'
    ) -join "`r`n"
    Write-Utf8NoBom $iniPath $iniText

    # Патчим decrypt.cmd в полностью неинтерактивный decrypt-auto.cmd (без pause/choice/set /p/UAC/cls)
    $rawCmd = [IO.File]::ReadAllText($decryptCmd, [Text.Encoding]::ASCII)
    $rawCmd = $rawCmd -replace "`r`n", "`n"
    $rawCmd = $rawCmd -replace '(?m)^set _uac=-elevated\s*$', 'goto :skipQE'
    $rawCmd = $rawCmd -replace '(?m)^(\s*)@?cls\s*$', '$1rem cls'
    $rawCmd = $rawCmd -replace '(?m)^(\s*)set "_Pause=pause >nul"\s*$', '$1set "_Pause=rem."'
    $rawCmd = $rawCmd -replace '(?im)pause\s*>\s*nul', 'rem pause'
    $rawCmd = $rawCmd -replace '(?im)^(\s*)choice\s+/c\s+.*$', '$1rem choice skipped & exit /b 1'
    $rawCmd = $rawCmd -replace '(?im)^(\s*)set\s+/p\s+.*$', '$1rem setp skipped & exit /b 1'
    $rawCmd = $rawCmd -replace 'esddecrypt\.exe\s+"!SrcEsd!"\s+%_Nul2%', 'esddecrypt.exe "!SrcEsd!"'
    $rawCmd = $rawCmd -replace '%SystemRoot%\\temp', '%~dp0bin\temp'
    $rawCmd = $rawCmd -replace '(?m)^(\s*)if %AutoStart% neq 0 exit /b\s*$', '$1if defined qmsg (exit /b 0) else (if %AutoStart% neq 0 exit /b 1)'
    $rawCmd = $rawCmd -replace "`n", "`r`n"
    $autoCmd = Join-Path $toolDir 'decrypt-auto.cmd'
    [IO.File]::WriteAllText($autoCmd, $rawCmd, [Text.Encoding]::ASCII)
    return $toolDir
}

function Resolve-MicrosoftMctEsd($winVer, $lang) {
    $cabUrls = if ($winVer -eq '11') {
        @(
            'https://go.microsoft.com/fwlink/?LinkID=2156292',
            'https://download.microsoft.com/download/8e0c23e7-ddc2-45c4-b7e1-85a808b408ee/Products-Win11-24H2-6B.cab'
        )
    } else {
        @(
            'https://go.microsoft.com/fwlink/?LinkId=841361',
            'https://download.microsoft.com/download/7/9/c/79cbc22a-0eea-4a0d-89c0-054a1b3aa8e0/products.cab'
        )
    }
    $cabDir = Get-SafeEsdWorkDir "ServiceUSB-mct-$winVer"
    $cabPath = Join-Path $cabDir 'products.cab'
    $xmlPath = Join-Path $cabDir 'products.xml'
    if (Test-Path $xmlPath) { Remove-Item $xmlPath -Force -ErrorAction SilentlyContinue }
    $cabGot = $false
    foreach ($cu in $cabUrls) {
        try {
            Get-WebFile $cu $cabPath
            $cabGot = $true
            break
        } catch {}
    }
    if (-not $cabGot -or -not (Test-Path $cabPath)) {
        throw "не удалось скачать каталог Microsoft products.cab для Windows $winVer"
    }
    try {
        & expand.exe -R $cabPath -F:* $cabDir *> $null
    } catch {}
    if (-not (Test-Path $xmlPath)) {
        Expand-AnyArchive $cabPath $cabDir
    }
    $xmlFile = Get-ChildItem $cabDir -Recurse -Filter 'products.xml' -File | Select-Object -First 1
    if (-not $xmlFile) { throw 'products.xml не найден внутри каталога Microsoft CAB' }

    [xml]$doc = Get-Content $xmlFile.FullName -Raw -Encoding UTF8
    $allFiles = @($doc.SelectNodes('//File'))
    if ($allFiles.Count -eq 0) { throw 'в каталоге Microsoft products.xml нет записей File' }

    $wantLang = if ($lang -match 'Russian|ru') { 'ru-ru' } else { 'en-us' }
    $picked = $null
    foreach ($tryLang in @($wantLang, 'en-us')) {
        $langMatches = @($allFiles | Where-Object {
            ([string]$_.Architecture -ieq 'x64') -and
            ([string]$_.LanguageCode -ieq $tryLang) -and
            ([string]$_.FilePath -match '\.esd$')
        })
        if ($langMatches.Count -gt 0) {
            $picked = $langMatches | Where-Object { [string]$_.Edition -ieq 'Professional' -or [string]$_.FilePath -match 'CLIENTCONSUMER' } | Select-Object -First 1
            if (-not $picked) { $picked = $langMatches | Select-Object -First 1 }
            $wantLang = $tryLang
            break
        }
    }
    if (-not $picked) { throw "в каталоге Microsoft не найден x64 ESD для Windows $winVer ($lang)" }
    return @{
        Url      = [string]$picked.FilePath
        FileName = [string]$picked.FileName
        Sha1     = [string]$picked.Sha1
        Size     = [string]$picked.Size
        LangCode = $wantLang
    }
}

function Invoke-MicrosoftEsdToIso($winVer, $lang, $destDir, $toolName) {
    $esdInfo = Resolve-MicrosoftMctEsd $winVer $lang
    if ($esdInfo.Size -match '^\d+$') {
        $script:CurrentToolExpectedMb = [Math]::Round([double]$esdInfo.Size / 1MB, 1)
    }
    $esdWork = Get-SafeEsdWorkDir "ServiceUSB-esd-dl-$winVer"
    $esdName = if ($esdInfo.FileName) { $esdInfo.FileName } else { "Win${winVer}_x64_$($esdInfo.LangCode).esd" }
    $esdPath = Join-Path $esdWork $esdName
    $esdAlreadyReady = $false
    if ((Test-Path $esdPath) -and -not (Test-Path "$esdPath.aria2") -and -not (Test-Path "$esdPath.part") -and (Get-Item $esdPath).Length -ge 2GB) {
        if ($esdInfo.Sha1) {
            try {
                $sha1Cached = (Get-FileHash -Path $esdPath -Algorithm SHA1).Hash.ToLowerInvariant()
                if ($sha1Cached -eq $esdInfo.Sha1.Trim().ToLowerInvariant()) {
                    $esdAlreadyReady = $true
                    Say "  Найден готовый кэш Microsoft ESD ($esdName) — пропускаю повторную загрузку." 'DarkGreen'
                }
            } catch {}
        }
    }
    if (-not $esdAlreadyReady) {
        Say "  Качаю официальный Microsoft ESD ($($esdInfo.LangCode)) с dl.delivery.mp.microsoft.com..." 'Cyan'
        Invoke-FastIsoDownload $esdInfo.Url $esdPath
        Unblock-File -Path $esdPath -ErrorAction SilentlyContinue

        if ($esdInfo.Sha1) {
            try {
                Say '  Проверяю контрольную сумму SHA-1 ESD...' 'DarkGray'
                $sha1Actual = (Get-FileHash -Path $esdPath -Algorithm SHA1).Hash.ToLowerInvariant()
                $sha1Want = $esdInfo.Sha1.Trim().ToLowerInvariant()
                if ($sha1Actual -and $sha1Want -and $sha1Actual -ne $sha1Want) {
                    Remove-Item $esdPath -Force -ErrorAction SilentlyContinue
                    throw "SHA-1 ESD не совпал (ожидался $sha1Want, получен $sha1Actual)"
                }
                Say "  [SHA-1 ESD OK] $($sha1Actual.Substring(0, 12))..." 'DarkGray'
            } catch {
                if ($_.Exception.Message -match 'SHA-1') { throw }
            }
        }
    } else {
        Unblock-File -Path $esdPath -ErrorAction SilentlyContinue
    }

    $toolDir = Ensure-EsdDecrypter
    Get-ChildItem $toolDir -Filter '*.iso' -File -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    $isoTmpDir  = Join-Path $toolDir 'ISOFOLDER'
    $binTmpDir  = Join-Path $toolDir 'bin\temp'
    $decryptLog = Join-Path $toolDir 'decrypt-run.log'
    $runCmdPath = Join-Path $toolDir 'run-esd.cmd'
    if (Test-Path $isoTmpDir)  { Remove-Item $isoTmpDir  -Recurse -Force -ErrorAction SilentlyContinue }
    if (Test-Path $binTmpDir)  { Remove-Item $binTmpDir  -Recurse -Force -ErrorAction SilentlyContinue }
    if (Test-Path $decryptLog) { Remove-Item $decryptLog -Force -ErrorAction SilentlyContinue }
    New-Item -ItemType Directory $binTmpDir -Force | Out-Null

    $q = [char]34
    $runLines = @(
        '@echo off',
        ('call ' + $q + '%~dp0decrypt-auto.cmd' + $q + ' ' + $q + $esdPath + $q + ' -qedit < nul > ' + $q + $decryptLog + $q + ' 2>&1'),
        'exit /b %errorlevel%'
    )
    [IO.File]::WriteAllText($runCmdPath, ($runLines -join "`r`n"), [Text.Encoding]::ASCII)

    Say "  Собираю официальный загрузочный ISO из ESD (Windows $winVer, $($esdInfo.LangCode))..." 'Yellow'
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = 'cmd.exe'
    $psi.Arguments = '/c "' + $runCmdPath + '"'
    $psi.WorkingDirectory = $toolDir
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $IsGuiChild
    $proc = [System.Diagnostics.Process]::Start($psi)

    $swEsd = [System.Diagnostics.Stopwatch]::StartNew()
    $lastPhaseKey  = 'init'
    $lastPhaseRank = 0
    $stickyDesc    = 'Подготовка ESD -> ISO'
    $stickyBase    = 5
    $stickySpan    = 5
    $lastLogEmit   = [DateTime]::UtcNow.AddSeconds(-10)
    $lastUiEmit    = [DateTime]::UtcNow.AddSeconds(-2)

    while (-not $proc.HasExited) {
        if (Test-CancelRequested) {
            try { & taskkill.exe /PID $proc.Id /T /F *> $null } catch {}
            try { if (-not $proc.HasExited) { $proc.Kill() } } catch {}
            Start-Sleep -Milliseconds 300
            throw '__CANCEL_REQUESTED__'
        }
        if (Test-PauseRequested) {
            try { & taskkill.exe /PID $proc.Id /T /F *> $null } catch {}
            try { if (-not $proc.HasExited) { $proc.Kill() } } catch {}
            Start-Sleep -Milliseconds 300
            throw '__PAUSE_REQUESTED__'
        }

        $now = [DateTime]::UtcNow
        if (($now - $lastUiEmit).TotalMilliseconds -ge 650) {
            $logTail = ''
            if (Test-Path $decryptLog) {
                try {
                    $lfs = [IO.File]::Open($decryptLog, 'Open', 'Read', 'ReadWrite')
                    try {
                        $take = [int][Math]::Min(32768, $lfs.Length)
                        if ($take -gt 0) {
                            [void]$lfs.Seek(-$take, 'End')
                            $lbuf = New-Object byte[] $take
                            [void]$lfs.Read($lbuf, 0, $take)
                            $logTail = [Text.Encoding]::UTF8.GetString($lbuf)
                        }
                    } finally { $lfs.Close() }
                } catch {}
            }

            $candRank = 0
            $candKey  = 'init'
            $candDesc = 'Подготовка ESD -> ISO'
            $candBase = 5
            $candSpan = 5
            if ($logTail -match 'Creating ISO') {
                $candRank = 6; $candKey = 'iso'; $candDesc = 'Сборка загрузочного ISO (cdimage)'; $candBase = 85; $candSpan = 14
            } elseif ($logTail -match 'Creating install\.(?:esd|wim)') {
                $candRank = 5; $candKey = 'install'; $candDesc = 'Экспорт редакций в install.esd'; $candBase = 60; $candSpan = 25
            } elseif ($logTail -match 'Creating boot\.wim') {
                $candRank = 4; $candKey = 'boot'; $candDesc = 'Сборка boot.wim'; $candBase = 45; $candSpan = 15
            } elseif ($logTail -match 'Creating Setup Media Layout') {
                $candRank = 3; $candKey = 'layout'; $candDesc = 'Подготовка файлов установки'; $candBase = 38; $candSpan = 7
            } elseif ($logTail -match 'Checking ESD Info') {
                $candRank = 2; $candKey = 'info'; $candDesc = 'Анализ редакций ESD'; $candBase = 30; $candSpan = 8
            } elseif ($logTail -match 'Running Decryption program') {
                $candRank = 1; $candKey = 'decrypt'; $candDesc = 'Дешифровка ESD-образа'; $candBase = 10; $candSpan = 20
            }

            if ($candRank -gt $lastPhaseRank) {
                $lastPhaseRank = $candRank
                $lastPhaseKey  = $candKey
                $stickyDesc    = $candDesc
                $stickyBase    = $candBase
                $stickySpan    = $candSpan
                Say "  -> ${stickyDesc}..." 'DarkCyan'
                $lastLogEmit = $now.AddSeconds(-10)
            }

            $phaseDesc = $stickyDesc
            $basePct   = $stickyBase
            $spanPct   = $stickySpan

            $subPct = -1
            if ($logTail) {
                $lastHdrIdx = -1
                foreach ($hdr in @('Creating ISO', 'Creating install.', 'Creating boot.wim', 'Creating Setup Media Layout', 'Checking ESD Info', 'Running Decryption program')) {
                    $idxH = $logTail.LastIndexOf($hdr)
                    if ($idxH -gt $lastHdrIdx) { $lastHdrIdx = $idxH }
                }
                $subChunk = if ($lastHdrIdx -ge 0) { $logTail.Substring($lastHdrIdx) } else { $logTail }
                $pm = [regex]::Matches($subChunk, '(\d{1,3})%')
                if ($pm.Count -gt 0) {
                    $pv = [int]$pm[$pm.Count - 1].Groups[1].Value
                    if ($pv -ge 0 -and $pv -le 100) { $subPct = $pv }
                }
            }

            $outBytes = (Get-WatchBytes $isoTmpDir)
            foreach ($isoF in (Get-ChildItem $toolDir -Filter '*.iso' -File -ErrorAction SilentlyContinue)) {
                $outBytes += $isoF.Length
            }
            $outMb = [Math]::Round($outBytes / 1MB, 1)

            $itemPct = if ($subPct -ge 0) {
                [int][Math]::Min(99, [Math]::Round($basePct + ($subPct / 100.0) * $spanPct))
            } else {
                [int]$basePct
            }
            $totCnt = [Math]::Max(1, $script:TotalToolsCount)
            $smoothPct = [int][Math]::Min(99, [Math]::Round(($script:CurrentDoneCount / $totCnt) * 100.0 + ($itemPct / 100.0) * (100.0 / $totCnt)))
            Write-GuiStatus $script:CurrentTargetRoot $smoothPct $toolName $script:CurrentDoneCount $script:TotalToolsCount 'running' 'extract' "$phaseDesc ($toolName)" $outMb $script:CurrentToolExpectedMb 0 $itemPct $script:LastErrorMsg $toolDir
            $lastUiEmit = $now

            if (($now - $lastLogEmit).TotalSeconds -ge 6) {
                $el = $swEsd.Elapsed
                $elStr = '{0:00}:{1:00}' -f [int]$el.TotalMinutes, $el.Seconds
                $pctPart = if ($subPct -ge 0) { " · $subPct%" } else { '' }
                $mbPart  = if ($outMb -ge 1) { " · $outMb МБ" } else { '' }
                Say "  ... $phaseDesc · $elStr$pctPart$mbPart" 'DarkGray'
                $lastLogEmit = $now
            }
        }
        Start-Sleep -Milliseconds 250
    }

    $code = $proc.ExitCode
    $builtIso = Get-ChildItem $toolDir -Filter '*.iso' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    $logAll = ''
    if (Test-Path $decryptLog) {
        try { $logAll = [IO.File]::ReadAllText($decryptLog) } catch {}
    }
    $hasCompletedIso = ($builtIso -and $builtIso.Length -ge 1500MB -and (-not ($logAll -match 'Errors were reported')) -and (($code -eq 0) -or ($logAll -match 'Finished\.|100% complete')))
    if (-not $hasCompletedIso) {
        $tailReason = ''
        if ($logAll) {
            try {
                $rawLines = ($logAll -split "`r`n|`r|`n") | ForEach-Object { $_.Trim() } | Where-Object { $_ -and ($_ -notmatch '^=+$') }
                if ($rawLines.Count -gt 0) {
                    $tailReason = ($rawLines | Select-Object -Last 6) -join ' | '
                    if ($tailReason.Length -gt 240) { $tailReason = $tailReason.Substring(0, 240) + '...' }
                }
            } catch {}
        }
        if ($tailReason) {
            throw "конвертация ESD -> ISO завершилась с кодом $code ($tailReason)"
        }
        throw "конвертация ESD -> ISO завершилась с кодом $code"
    }

    New-Item -ItemType Directory $destDir -Force | Out-Null
    $targetIsoName = "Win${winVer}_x64_$($esdInfo.LangCode).iso"
    $targetIsoPath = Join-Path $destDir $targetIsoName
    Move-Item $builtIso.FullName $targetIsoPath -Force
    Remove-Item $esdPath -Force -ErrorAction SilentlyContinue
    if (Test-Path $isoTmpDir) { Remove-Item $isoTmpDir -Recurse -Force -ErrorAction SilentlyContinue }
    if (Test-Path $binTmpDir) { Remove-Item $binTmpDir -Recurse -Force -ErrorAction SilentlyContinue }
    return @{ File = $targetIsoName; Version = "mct-esd:${winVer}:$($esdInfo.LangCode):$($esdInfo.Sha1)" }
}

function Get-FidoWindowsUrl($winVer, $lang) {
    $fidoErr = ''
    if (-not $script:FidoBlockedMsg) {
        try {
            $fido = Ensure-Fido
            $fidoEsc = $fido.Replace("'", "''")
            foreach ($relArg in @('Latest', '')) {
                $relPart = if ($relArg) { " -Rel '$relArg'" } else { '' }
                $psCmd = "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor 3072; & '$fidoEsc' -Win 'Windows $winVer'$relPart -Lang '$lang' -Arch x64 -PlatformArch x64 -GetUrl"
                $rawLines = @(& powershell.exe -NoProfile -ExecutionPolicy Bypass -Command $psCmd 2>&1)
                $url = ($rawLines | ForEach-Object { "$_" } | Where-Object { $_ -match '^https?://' } | Select-Object -Last 1)
                if ($url) { $url = $url.Trim() } else { $url = '' }
                if ($url -match '^https?://' -and (Test-UrlHeadOk $url)) {
                    $file = [IO.Path]::GetFileName(($url -split '\?')[0])
                    if (-not $file -or ($file -notmatch '\.iso$')) { $file = "Win$winVer-x64-$lang.iso" }
                    return @{ Url = $url; File = $file; Version = "Fido-$winVer-$file" }
                }
                $hint = ($rawLines | ForEach-Object { "$_" } | Select-Object -Last 2) -join ' '
                if ($hint -match 'Sentinel|rejected|blocked|forbidden|403|715-123130') {
                    $script:FidoBlockedMsg = 'Microsoft Sentinel отклонил прямой запрос'
                    break
                }
                $fidoErr = $hint
            }
        } catch {
            $fidoErr = $_.Exception.Message
        }
    }

    Say "  Fido не вернул прямую ссылку Microsoft ($($script:FidoBlockedMsg)$fidoErr) — ищу резервный источник ISO..." 'Yellow'

    $candidates = @()
    if ($winVer -eq '11') {
        if ($lang -match 'Russian|ru') {
            $candidates += 'https://archive.org/download/Win11_24H2_Russian_x64/Win11_24H2_Russian_x64.iso'
        }
        $candidates += 'https://archive.org/download/Win11_24H2_English_x64/Win11_24H2_English_x64.iso'
    } else {
        if ($lang -match 'Russian|ru') {
            $candidates += 'https://archive.org/download/ru-ru_windows_10_consumer_editions_version_22h2_updated_june_2023_x64_dvd_4ed7dac5/ru-ru_windows_10_consumer_editions_version_22h2_updated_june_2023_x64_dvd_4ed7dac5.iso'
        }
        $candidates += 'https://archive.org/download/win-10-22-h-2-english-x-64/Win10_22H2_English_x64.iso'
    }

    # Динамический поиск актуального ISO в каталоге archive.org
    try {
        $langTerm = if ($lang -match 'Russian|ru') { 'Russian' } else { 'English' }
        $searchUri = "https://archive.org/advancedsearch.php?q=title:(Windows+$winVer)+AND+($langTerm)+AND+(x64)+AND+mediatype:software&fl[]=identifier&sort[]=downloads+desc&rows=5&output=json"
        $sr = Invoke-RestMethod -Uri $searchUri -UserAgent 'ServiceUSB-Builder-Pro' -TimeoutSec 15
        foreach ($doc in @($sr.response.docs)) {
            if (-not $doc.identifier) { continue }
            $meta = Invoke-RestMethod -Uri "https://archive.org/metadata/$($doc.identifier)/files" -UserAgent 'ServiceUSB-Builder-Pro' -TimeoutSec 15
            $isoEntry = @($meta.result) | Where-Object { $_.name -match '\.iso$' -and [int64]$_.size -gt 2500000000 } | Select-Object -First 1
            if ($isoEntry) {
                $candidates += ("https://archive.org/download/$($doc.identifier)/" + [Uri]::EscapeDataString($isoEntry.name))
            }
        }
    } catch {}

    foreach ($cand in ($candidates | Select-Object -Unique)) {
        if (Test-UrlHeadOk $cand) {
            $isoFile = [IO.Path]::GetFileName(($cand -split '\?')[0])
            if (-not $isoFile -or ($isoFile -notmatch '\.iso$')) { $isoFile = "Win$winVer-x64-$lang.iso" }
            Say "  Найдено рабочее зеркало ISO: $isoFile" 'Cyan'
            return @{ Url = $cand; File = $isoFile; Version = "Mirror-$winVer-$isoFile" }
        }
    }

    return $null
}

function Resolve-MajorGeeksUrl($mgDetailsPage) {
    $pageHtml = if ($HasCurl) { Invoke-CurlText $mgDetailsPage $UA } else { (Invoke-WebRequest -Uri $mgDetailsPage -UserAgent $UA -UseBasicParsing).Content }
    $mir = [regex]::Match($pageHtml, 'mg/getmirror/[^"''\s<>]+')
    if (-not $mir.Success) { throw "не найдена ссылка зеркала MajorGeeks на $mgDetailsPage" }
    $mirrorPageUrl = 'https://www.majorgeeks.com/' + $mir.Value.TrimStart('/')
    $mirHtml = if ($HasCurl) { Invoke-CurlText $mirrorPageUrl $UA $mgDetailsPage } else { (Invoke-WebRequest -Uri $mirrorPageUrl -UserAgent $UA -Headers @{ Referer = $mgDetailsPage } -UseBasicParsing).Content }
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
    $urls = @([regex]::Matches($yaml, '(?m)^\s*InstallerUrl:\s*(\S+)') | ForEach-Object { $_.Groups[1].Value.Trim([char]39, [char]34) } | Select-Object -Unique)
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
        $html = if ($HasCurl) { Invoke-CurlText $queryOrPage $UA } else { (Invoke-WebRequest -Uri $queryOrPage -UserAgent $UA -UseBasicParsing).Content }
        $magnet = ([regex]::Match($html, 'magnet:\?xt=urn:btih:[a-zA-Z0-9]+[^"''\s<]*')).Value
        if (-not $magnet) {
            $magnet = ([regex]::Match($html, 'https?://[^"''\s>]+\.torrent')).Value
        }
    } catch {}

    New-Item -ItemType Directory $destDir -Force | Out-Null

    if ($magnet) {
        $aria2 = Ensure-Aria2
        $aArgs = @("--dir=$destDir", '--seed-time=0', '--enable-dht=true', '--bt-enable-lpd=true', '--enable-peer-exchange=true', '--bt-max-peers=120', "--max-concurrent-downloads=8", "--max-connection-per-server=$ParallelStreams", "--split=$ParallelStreams", '--min-split-size=1M', '--disk-cache=64M', '--file-allocation=none', '--max-overall-download-limit=0', '--continue=true', '--allow-overwrite=false', '--auto-save-interval=5', '--console-log-level=warn', $magnet)
        $code = Invoke-ProcessWithPause $aria2 $aArgs $destDir 'download' "Торрент aria2c: $toolName"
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

function Write-OfficeLauncherFiles($productId, $channel, $destDir, $toolName) {
    New-Item -ItemType Directory $destDir -Force | Out-Null
    $localSetup = Join-Path $destDir 'setup.exe'
    if (-not (Test-Path $localSetup)) {
        $setupExe = Ensure-OfficeOdt
        Copy-Item $setupExe $localSetup -Force
    }

    $xmlPath = Join-Path $destDir 'configuration.xml'
    $xmlContent = @"
<Configuration>
  <Add OfficeClientEdition="64" Channel="$channel" AllowCdnFallback="FALSE">
    <Product ID="$productId">
      <Language ID="ru-ru" />
    </Product>
  </Add>
  <Updates Enabled="FALSE" />
  <Display Level="Full" AcceptEULA="TRUE" />
  <Property Name="AUTOACTIVATE" Value="0" />
</Configuration>
"@
    Write-Utf8NoBom $xmlPath $xmlContent

    $cmdPath = Join-Path $destDir 'Установить_Офлайн.cmd'
    $psPatch = '$q = [char]34; $raw = [IO.File]::ReadAllText($env:CFG_SRC, [Text.Encoding]::UTF8).TrimStart([char]0xFEFF); $esc = [Security.SecurityElement]::Escape($env:SRC_DIR); $xml = [regex]::Replace($raw, ''<Add\b([^>]*)>'', { param($m) $a = [regex]::Replace($m.Groups[1].Value, (''\s+(?:SourcePath|AllowCdnFallback)='' + $q + ''[^'' + $q + '']*'' + $q), ''''); ''<Add SourcePath='' + $q + $esc + $q + '' AllowCdnFallback='' + $q + ''FALSE'' + $q + $a + ''>'' }); [IO.File]::WriteAllText($env:CFG_RUN, $xml, (New-Object Text.UTF8Encoding($false)))'
    $cmdBody = @(
        '@echo off',
        'setlocal',
        'chcp 65001 >nul',
        'cd /d "%~dp0"',
        'set "PS_EXE=powershell.exe"',
        'if exist "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" set "PS_EXE=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"',
        'net session >nul 2>&1',
        'if %errorlevel% neq 0 (',
        '  set "SELF_BAT=%~f0"',
        '  set "SELF_DIR=%~dp0"',
        '  "%PS_EXE%" -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -Verb RunAs -FilePath $env:SELF_BAT -WorkingDirectory $env:SELF_DIR"',
        '  exit /b',
        ')',
        ('title ' + $toolName + ' — Офлайн установка'),
        'if not exist "%~dp0Office\Data" (',
        '  echo [ERROR] Папка Office\Data не найдена рядом с установщиком.',
        '  pause',
        '  exit /b 1',
        ')',
        'if not exist "%~dp0setup.exe" (',
        '  echo [ERROR] Файл setup.exe не найден рядом с установщиком.',
        '  pause',
        '  exit /b 1',
        ')',
        'set "SRC_DIR=%~dp0"',
        'if not "%SRC_DIR:~-2%"==":\" if "%SRC_DIR:~-1%"=="\" set "SRC_DIR=%SRC_DIR:~0,-1%"',
        'set "CFG_SRC=%~dp0configuration.xml"',
        'set "CFG_RUN=%TEMP%\susb-office-install.xml"',
        'if exist "%CFG_RUN%" del /f /q "%CFG_RUN%" >nul 2>&1',
        ('"%PS_EXE%" -NoProfile -ExecutionPolicy Bypass -Command "' + $psPatch + '"'),
        'if not exist "%CFG_RUN%" set "CFG_RUN=%~dp0configuration.xml"',
        ('echo Запуск полной офлайн-установки ' + $toolName + '...'),
        'echo Источник: %SRC_DIR%',
        '"%~dp0setup.exe" /configure "%CFG_RUN%"',
        'set "RC=%errorlevel%"',
        'if %RC% neq 0 (',
        '  echo.',
        '  echo [ERROR] Установка Office завершилась с кодом %RC%.',
        '  echo Проверьте логи ODT в %TEMP% и убедитесь, что другая версия Office не блокирует установку.',
        ') else (',
        '  echo.',
        '  echo [OK] Установка Office завершена.',
        ')',
        'pause'
    ) -join "`r`n"
    Write-Utf8NoBom $cmdPath $cmdBody
}

function Invoke-OfficeOfflineDownload($productId, $channel, $destDir, $toolName) {
    $setupExe = Ensure-OfficeOdt
    New-Item -ItemType Directory $destDir -Force | Out-Null
    $localSetup = Join-Path $destDir 'setup.exe'
    Copy-Item $setupExe $localSetup -Force

    Write-OfficeLauncherFiles $productId $channel $destDir $toolName

    $safeSource = $destDir.TrimEnd('\')
    $dlXmlPath = Join-Path $destDir 'download-odt.xml'
    $dlXmlContent = @"
<Configuration>
  <Add SourcePath="$safeSource" OfficeClientEdition="64" Channel="$channel">
    <Product ID="$productId">
      <Language ID="ru-ru" />
    </Product>
  </Add>
  <Display Level="None" AcceptEULA="TRUE" />
  <Property Name="AUTOACTIVATE" Value="0" />
</Configuration>
"@
    Write-Utf8NoBom $dlXmlPath $dlXmlContent

    Say "  Скачиваю полный офлайн-пакет $toolName ($productId / $channel) через ODT..." 'Yellow'
    try {
        $code = Invoke-ProcessWithPause $localSetup @('/download', $dlXmlPath) $destDir 'install' "Офлайн-кэш $toolName (ODT)" '' $destDir
        if ($code -ne 0) { throw "Office ODT setup.exe /download завершился с кодом $code" }
        if (-not (Test-Path (Join-Path $destDir 'Office\Data'))) {
            throw "Папка Office\Data не создана в $destDir после загрузки ODT"
        }
    } finally {
        Remove-Item $dlXmlPath -Force -ErrorAction SilentlyContinue
    }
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
            $useGpt = if ($Gpt) { $true } else { Ask-YesNo 'Разметка GPT? (Нет = MBR, лучше для старых ПК)' ('__PARTITION_GPT__' -eq 'true') }
            $exe = Get-Ventoy
            $vargs = @('/I', '/NOUSBCheck')
            if ($useGpt) { $vargs += '/GPT' }
            Invoke-Ventoy $exe $disk.Number $vargs
            Start-Sleep 4
            $Target = Get-VentoyLetter $disk.Number
            try { Set-Volume -DriveLetter $Target[0] -NewFileSystemLabel '__TARGET_LABEL__' } catch {}
        }
        '2' {
            if ($TargetDrive) {
                $l = $TargetDrive.Trim().TrimEnd('.', '\', ':').ToUpper()
            } else {
                $vols = @(Get-Volume | Where-Object { $_.DriveType -eq 'Removable' -and $_.DriveLetter -and $_.Size -gt 1GB })
                foreach ($v in $vols) { Say ("  {0}:  {1}  {2:N1} ГБ, свободно {3:N1} ГБ" -f $v.DriveLetter, $v.FileSystemLabel, ($v.Size / 1GB), ($v.SizeRemaining / 1GB)) 'White' }
                $l = (Read-Host "`nБуква флешки с Ventoy (например D)").Trim().TrimEnd('.', '\', ':').ToUpper()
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
                $def = if ('__LOCAL_DIR__') { '__LOCAL_DIR__' } else { Join-Path ([Environment]::GetFolderPath('Desktop')) 'ServiceUSB' }
                $p = if ($NoPrompt) { $def } else { Read-Host "Папка для загрузки [Enter = $def]" }
                if ([string]::IsNullOrWhiteSpace($p)) { $p = $def }
            }
            $p = [Environment]::ExpandEnvironmentVariables($p.Trim())
            $p = $p.TrimEnd('.', '\')
            if ($p -match '^[A-Za-z]:$') { $p += '\' }
            New-Item -ItemType Directory $p -Force | Out-Null
            $Target = $p
        }
    }
} catch {
    $prepErr = $_.Exception.Message
    Write-GuiStatus '' 0 'Ошибка подготовки' 0 0 'error' 'error' 'Ошибка подготовки' 0 0 0 0 $prepErr
    Send-CompletionNotifications 'Ошибка сборки флешки' $prepErr $true
    Say "`nОШИБКА: $prepErr" 'Red'
    if (-not $NoPrompt) { Read-Host "`nEnter — выход" }
    exit 1
}

# ---------- Загрузка программ с поддержкой паузы и отмены ----------
$stateDir  = Join-Path $Target '_Builder'
New-Item -ItemType Directory $stateDir -Force | Out-Null
$script:CurrentTargetRoot = $Target
$script:TargetPauseFlag   = Join-Path $stateDir 'pause.flag'
$script:TargetCancelFlag  = Join-Path $stateDir 'cancel.flag'
if (Test-Path $script:TargetPauseFlag)  { Remove-Item $script:TargetPauseFlag  -Force -ErrorAction SilentlyContinue }
if (Test-Path $script:TargetCancelFlag) { Remove-Item $script:TargetCancelFlag -Force -ErrorAction SilentlyContinue }

$stateFile = Join-Path $stateDir 'versions.json'
$state     = @{}
if (Test-Path $stateFile) {
    (Get-Content $stateFile -Raw -Encoding UTF8 | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $state[$_.Name] = $_.Value }
}
$work  = Join-Path $env:TEMP 'ServiceUSB-work'
New-Item -ItemType Directory $work -Force | Out-Null

function Test-ToolPresentOnDisk($t, $dest, $state) {
    if (-not (Test-Path $dest)) { return $false }
    $artifactKey = "__file__:$($t.name)"
    $recordedArtifact = if ($state.ContainsKey($artifactKey)) { [string]$state[$artifactKey] } else { '' }
    $ttype = [string]$t.type
    if ($recordedArtifact) {
        $artPath = Join-Path $dest $recordedArtifact
        if (Test-Path $artPath) {
            $itemObj = Get-Item $artPath -ErrorAction SilentlyContinue
            if ($itemObj) {
                if ($itemObj.PSIsContainer) {
                    if (@(Get-ChildItem $artPath -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Length -ge 1KB }).Count -gt 0) { return $true }
                } else {
                    $minSize = if ($ttype -eq 'fido') { 1500MB } else { 10KB }
                    if ($itemObj.Length -ge $minSize -and ($itemObj.Extension -notin @('.part', '.aria2', '.tmp'))) { return $true }
                }
            }
        }
    }
    if ($ttype -eq 'fido') {
        $fw = if ($t.fido_win) { [string]$t.fido_win } else { '11' }
        $marker = [string]$state[$t.name]
        if ($marker -match '^Fido-\d+-(.+\.iso)$') {
            $fPath = Join-Path $dest $Matches[1]
            if ((Test-Path $fPath) -and (Get-Item $fPath).Length -ge 1500MB) { return $true }
        }
        return (@(Get-ChildItem $dest -Filter '*.iso' -File -ErrorAction SilentlyContinue | Where-Object { $_.Length -ge 1500MB -and $_.Name -match "(?i)win(?:dows)?[_\-\s]*$fw" }).Count -gt 0)
    }
    if ($ttype -eq 'office') {
        return (Test-Path (Join-Path $dest 'Office\Data'))
    }
    if ($ttype -eq 'winget') {
        $marker = [string]$state[$t.name]
        if ($marker -like 'winget:*') {
            $wgEntry = ($marker -replace '^winget:', '').Trim()
            if ($wgEntry -match '^(.+) \(распаковано\)$') {
                $sub = Join-Path $dest $Matches[1]
                return ((Test-Path $sub) -and @(Get-ChildItem $sub -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Length -ge 1KB }).Count -gt 0)
            } elseif ($wgEntry) {
                $fp = Join-Path $dest $wgEntry
                return ((Test-Path $fp) -and (Get-Item $fp).Length -ge 10KB)
            }
        }
        return $false
    }
    if ($ttype -eq 'aria2') {
        $pickPat = if ($t.pick) { [string]$t.pick } else { '*.iso' }
        return (@(Get-ChildItem $dest -Filter $pickPat -File -ErrorAction SilentlyContinue | Where-Object { $_.Length -ge 50MB -and $_.Name -notmatch '^HBCD_PE' }).Count -gt 0)
    }
    if ($t.extract) {
        if ($t.pick) {
            return (@(Get-ChildItem $dest -Filter $t.pick -File -ErrorAction SilentlyContinue | Where-Object { $_.Length -ge 10KB }).Count -gt 0)
        }
        $subDir = Join-Path $dest $t.name
        return ((Test-Path $subDir) -and @(Get-ChildItem $subDir -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Length -ge 1KB }).Count -gt 0)
    }
    if ($t.file) {
        $fp = Join-Path $dest ([string]$t.file)
        return ((Test-Path $fp) -and (Get-Item $fp).Length -ge 10KB)
    }
    if ($ttype -eq 'ninite') {
        return (@(Get-ChildItem $dest -Filter 'Ninite*.exe' -File -ErrorAction SilentlyContinue | Where-Object { $_.Length -ge 10KB }).Count -gt 0)
    }
    $hintPat = if ($t.asset) { [string]$t.asset } elseif ($t.regex) { ([string]$t.regex -split '/')[-1] } else { '' }
    if ($hintPat) {
        $matchedFiles = @(Get-ChildItem $dest -File -ErrorAction SilentlyContinue | Where-Object {
            $_.Extension -notin @('.part', '.aria2', '.txt', '.cmd', '.xml', '.log') -and $_.Length -ge 10KB -and ($_.Name -match $hintPat -or $_.Name -match [regex]::Escape($t.name.Split(' ')[0]))
        })
        if ($matchedFiles.Count -gt 0) { return $true }
    }
    return $false
}

function Get-ToolStoredDaysOld($t, $dest, $state) {
    $dateKey = "__date__:$($t.name)"
    $dStr = if ($state.ContainsKey($dateKey)) { [string]$state[$dateKey] } else { '' }
    if ($dStr -match '^(\d{4}-\d{2}-\d{2})$') {
        try { return ((Get-Date) - [datetime]$Matches[1]).TotalDays } catch {}
    }
    $marker = [string]$state[$t.name]
    if ($marker -match ':(\d{4}-\d{2}-\d{2})') {
        try { return ((Get-Date) - [datetime]$Matches[1]).TotalDays } catch {}
    }
    $artKey = "__file__:$($t.name)"
    if ($state.ContainsKey($artKey) -and $state[$artKey]) {
        $ap = Join-Path $dest ([string]$state[$artKey])
        if (Test-Path $ap) {
            try { return ((Get-Date) - (Get-Item $ap).LastWriteTime).TotalDays } catch {}
        }
    }
    if ($t.type -eq 'fido' -and (Test-Path $dest)) {
        $fw = if ($t.fido_win) { [string]$t.fido_win } else { '11' }
        $isoItem = Get-ChildItem $dest -Filter '*.iso' -File -ErrorAction SilentlyContinue | Where-Object { $_.Length -ge 1500MB -and $_.Name -match "(?i)win(?:dows)?[_\-\s]*$fw" } | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($isoItem) {
            try { return ((Get-Date) - $isoItem.LastWriteTime).TotalDays } catch {}
        }
    }
    if (Test-Path $stateFile) {
        try { return ((Get-Date) - (Get-Item $stateFile).LastWriteTime).TotalDays } catch {}
    }
    return 999
}

$tools   = @($cfg.tools | Where-Object { $_.enabled })
$script:TotalToolsCount = $tools.Count
$ok = @(); $skipped = @(); $failed = @(); $manual = @()

if (-not $Resume -and ($Mode -eq '2' -or $Mode -eq '4')) {
    $targetSessPath = Join-Path $stateDir 'session.json'
    foreach ($candSess in @($targetSessPath, $HereSession)) {
        if (Test-Path $candSess) {
            try {
                $cs = Get-Content $candSess -Raw -Encoding UTF8 | ConvertFrom-Json
                if (($cs.status -eq 'paused' -or $cs.status -eq 'running') -and $cs.target -and ($cs.target.Trim().TrimEnd('\') -ieq $Target.Trim().TrimEnd('\'))) {
                    $Resume = $true
                    break
                }
            } catch {}
        }
    }
}

Title "Сборка в $Target (позиций: $($tools.Count), докачка: $ResumeCurl)"
Say "  Подсказка: нажмите [P] для паузы, [Esc] для отмены — или кнопки в окне Studio." 'DarkGray'
Save-SessionCheckpoint $Target $Mode 'running' 0 $tools.Count 'Старт'

$i = 0
$lastToolName = ''
$todayStamp = Get-Date -Format 'yyyy-MM-dd'
foreach ($t in $tools) {
    if (Test-CancelRequested) { break }
    if (Test-PauseRequested)  { break }

    $i++
    $lastToolName = $t.name
    $script:CurrentToolName = $t.name
    $script:CurrentToolExpectedMb = if ($t.size_mb) { [double]$t.size_mb } else { 0 }
    $script:CurrentDoneCount = ($ok.Count + $skipped.Count)
    $pct = [int]((($i - 1) / [Math]::Max(1, $tools.Count)) * 100)

    $dest = Join-Path $Target $t.folder
    Say ("`n[{0}/{1}] {2} ({3})" -f $i, $tools.Count, $t.name, $t.type) 'Cyan'

    if ($t.type -eq 'manual') { $manual += $t; Say '  вручную — добавлю в итоговый список' 'DarkYellow'; continue }

    $existingMarker = if ($state.ContainsKey($t.name)) { [string]$state[$t.name] } else { '' }
    if ($Resume -and $existingMarker) {
        $allowSkipAlways = $true
        if ($t.always) {
            $ageDaysAlways = Get-ToolStoredDaysOld $t $dest $state
            $allowSkipAlways = ($ageDaysAlways -lt 2)
        }
        if ($allowSkipAlways -and (Test-ToolPresentOnDisk $t $dest $state)) {
            Say "  уже скачано до паузы ($existingMarker) — пропускаю" 'DarkGreen'
            $skipped += $t.name
            Write-GuiStatus $Target $pct $t.name ($ok.Count + $skipped.Count) $tools.Count 'running' 'install' "Уже скачано ($($t.name))" 0 0 0 100 $script:LastErrorMsg
            continue
        }
    }

    Write-Progress -Activity 'Сборка ServiceUSB' -Status "[$i/$($tools.Count)] $($t.name) (P = пауза, Esc = отмена)" -PercentComplete $pct
    Write-GuiStatus $Target $pct $t.name $script:CurrentDoneCount $tools.Count 'running' 'prepare' "Поиск источника ($($t.type))" 0 $script:CurrentToolExpectedMb 0 5 $script:LastErrorMsg
    Save-SessionCheckpoint $Target $Mode 'running' $script:CurrentDoneCount $tools.Count $t.name

    try {
        if ($t.type -eq 'winget') {
            if (-not $t.always -and ($existingMarker -like 'winget:*') -and (Test-ToolPresentOnDisk $t $dest $state)) {
                $wgAge = Get-ToolStoredDaysOld $t $dest $state
                if ($wgAge -lt $RefreshDays) {
                    Say "  уже актуально ($existingMarker)" 'DarkGreen'
                    $skipped += $t.name
                    continue
                }
            }
            $refPg = if ($t.page) { [string]$t.page } else { '' }
            Write-GuiStatus $Target $pct $t.name $script:CurrentDoneCount $tools.Count 'running' 'download' "Winget: $($t.winget_id)" 0 $script:CurrentToolExpectedMb 0 15 $script:LastErrorMsg
            $wgFile = Invoke-WingetTool $t.winget_id $dest $refPg ([bool]$t.extract)
            Write-ToolNote $t $dest
            $state[$t.name] = "winget:$wgFile"
            $state["__file__:$($t.name)"] = if ($wgFile -match '^(.+) \(распаковано\)$') { $Matches[1] } else { $wgFile }
            $state["__date__:$($t.name)"] = $todayStamp
            $state | ConvertTo-Json | Set-Content $stateFile -Encoding UTF8
            Say "  готово ($wgFile)" 'Green'
            $ok += $t.name
            continue
        }

        if ($t.type -eq 'aria2') {
            if (-not $t.always -and ($existingMarker -match '^aria2:') -and (Test-ToolPresentOnDisk $t $dest $state)) {
                $arAge = Get-ToolStoredDaysOld $t $dest $state
                if ($arAge -lt $RefreshDays) {
                    Say "  уже актуально ($existingMarker)" 'DarkGreen'
                    $skipped += $t.name
                    continue
                }
            }
            if ($UseAria2) {
                $pickPat = if ($t.pick) { [string]$t.pick } else { '*.iso' }
                Invoke-Aria2Download $t.page $dest $t.name $pickPat
                $savedAria = Get-ChildItem $dest -Filter $pickPat -File -ErrorAction SilentlyContinue | Where-Object { $_.Length -ge 50MB -and $_.Name -notmatch '^HBCD_PE' } | Sort-Object LastWriteTime -Descending | Select-Object -First 1
                $state[$t.name] = "aria2:$todayStamp"
                if ($savedAria) { $state["__file__:$($t.name)"] = $savedAria.Name }
                $state["__date__:$($t.name)"] = $todayStamp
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
                Write-OfficeLauncherFiles $pidVal $chVal $dest $t.name
                $state["__file__:$($t.name)"] = 'Office'
                $state["__date__:$($t.name)"] = $todayStamp
                Say "  офлайн-пакет уже скачан ($officeMarker), скрипты запуска обновлены" 'DarkGreen'
                $skipped += $t.name
                continue
            }
            Invoke-OfficeOfflineDownload $pidVal $chVal $dest $t.name
            Write-ToolNote $t $dest
            $state[$t.name] = $officeMarker
            $state["__file__:$($t.name)"] = 'Office'
            $state["__date__:$($t.name)"] = $todayStamp
            $state | ConvertTo-Json | Set-Content $stateFile -Encoding UTF8
            Say '  полный офлайн-пакет Office готов' 'Green'
            $ok += $t.name
            continue
        }

        $info = $null
        if ($t.type -eq 'fido') {
            $fw = if ($t.fido_win) { $t.fido_win } else { '11' }
            $fl = if ($t.fido_lang) { $t.fido_lang } else { 'Russian' }
            if (-not $t.always -and ($existingMarker -match "^(?:mct-esd:${fw}:|Fido-${fw}-|torrent:${fw})") -and (Test-ToolPresentOnDisk $t $dest $state)) {
                $fAge = Get-ToolStoredDaysOld $t $dest $state
                if ($fAge -lt $RefreshDays) {
                    Say "  уже актуально ($existingMarker)" 'DarkGreen'
                    $skipped += $t.name
                    continue
                }
            }
            Write-GuiStatus $Target $pct $t.name $script:CurrentDoneCount $tools.Count 'running' 'prepare' 'Запрос прямой ссылки Microsoft (Fido)' 0 $script:CurrentToolExpectedMb 0 8 $script:LastErrorMsg
            $info = Get-FidoWindowsUrl $fw $fl
            if (-not $info) {
                $langCode = if ($fl -match 'Russian|ru') { 'ru-ru' } else { 'en-us' }
                $existingMctIso = Join-Path $dest "Win${fw}_x64_${langCode}.iso"
                $markerNow = $state[$t.name]
                if ((Test-Path $existingMctIso) -and ($markerNow -match "^mct-esd:${fw}:") -and -not $t.always) {
                    Say "  уже актуально ($markerNow)" 'DarkGreen'
                    $skipped += $t.name
                    continue
                }
                try {
                    Say "  Зеркала не ответили — получаю официальный Microsoft ESD через products.cab (без Sentinel)..." 'Cyan'
                    $mctRes = Invoke-MicrosoftEsdToIso $fw $fl $dest $t.name
                    if ($t.note) { $t.note | Set-Content (Join-Path $dest "$($t.name) - прочти.txt") -Encoding UTF8 }
                    $state[$t.name] = $mctRes.Version
                    $state["__file__:$($t.name)"] = $mctRes.File
                    $state["__date__:$($t.name)"] = $todayStamp
                    $state | ConvertTo-Json | Set-Content $stateFile -Encoding UTF8
                    Write-GuiStatus $Target ([int](($i / [Math]::Max(1, $tools.Count)) * 100)) $t.name ($ok.Count + $skipped.Count + 1) $tools.Count 'running' 'install' "Установлено на диск ($($mctRes.File))" $script:CurrentToolExpectedMb $script:CurrentToolExpectedMb 0 100 $script:LastErrorMsg
                    Say "  готово ($($mctRes.File))" 'Green'
                    $ok += $t.name
                    continue
                } catch {
                    if ($_.Exception.Message -eq '__CANCEL_REQUESTED__') { throw '__CANCEL_REQUESTED__' }
                    if ($_.Exception.Message -eq '__PAUSE_REQUESTED__')  { throw '__PAUSE_REQUESTED__' }
                    $mctErr = $_.Exception.Message
                    if ($UseAria2) {
                        $torUrl = if ($fw -eq '11') {
                            if ($langCode -eq 'ru-ru') {
                                'https://archive.org/download/Win11_24H2_Russian_x64/Win11_24H2_Russian_x64_archive.torrent'
                            } else {
                                'https://archive.org/download/Win11_24H2_English_x64/Win11_24H2_English_x64_archive.torrent'
                            }
                        } else {
                            if ($langCode -eq 'ru-ru') {
                                'https://archive.org/download/ru-ru_windows_10_consumer_editions_version_22h2_updated_june_2023_x64_dvd_4ed7dac5/ru-ru_windows_10_consumer_editions_version_22h2_updated_june_2023_x64_dvd_4ed7dac5_archive.torrent'
                            } else {
                                'https://archive.org/download/win-10-22-h-2-english-x-64/win-10-22-h-2-english-x-64_archive.torrent'
                            }
                        }
                        Say "  Официальный ESD-конвертер завершился ошибкой ($mctErr) — пробую торрент archive.org через aria2c..." 'Yellow'
                        $aria2 = Ensure-Aria2
                        New-Item -ItemType Directory $dest -Force | Out-Null
                        $aArgs = @("--dir=$dest", '--seed-time=0', '--enable-dht=true', '--bt-enable-lpd=true', '--enable-peer-exchange=true', '--bt-max-peers=120', "--max-concurrent-downloads=8", "--max-connection-per-server=$ParallelStreams", "--split=$ParallelStreams", '--min-split-size=1M', '--disk-cache=64M', '--file-allocation=none', '--max-overall-download-limit=0', '--continue=true', '--allow-overwrite=false', '--auto-save-interval=5', '--console-log-level=warn', $torUrl)
                        $tCode = Invoke-ProcessWithPause $aria2 $aArgs $dest 'download' "Торрент Windows $fw (aria2c)"
                        $torIso = Get-ChildItem $dest -Filter '*.iso' -File -ErrorAction SilentlyContinue | Where-Object { $_.Length -ge 1500MB -and $_.Name -match "(?i)win(?:dows)?[_\-\s]*$fw" } | Sort-Object LastWriteTime -Descending | Select-Object -First 1
                        if ($tCode -eq 0 -and $torIso) {
                            $state[$t.name] = "torrent:$fw"
                            $state["__file__:$($t.name)"] = $torIso.Name
                            $state["__date__:$($t.name)"] = $todayStamp
                            $state | ConvertTo-Json | Set-Content $stateFile -Encoding UTF8
                            Say "  готово (торрент ISO)" 'Green'
                            $ok += $t.name
                            continue
                        }
                    }
                    throw "Не удалось получить ISO Windows $fw (Fido/зеркала недоступны; Microsoft ESD: $mctErr)"
                }
            }
        } else {
            switch ($t.type) {
                'github' { $info = Get-GithubAsset $t.repo $t.asset }
                'scrape' { $info = Get-ScrapedLink $t.page $t.regex $t.base }
                'direct' { $info = @{ Url = $t.url; File = $t.file; Version = 'direct' } }
                'ninite' { $info = @{ Url = "https://ninite.com/$($cfg.ninite_apps)/ninite.exe"; File = "Ninite ($($cfg.ninite_apps)).exe"; Version = $cfg.ninite_apps } }
                default  { throw "неизвестный тип $($t.type)" }
            }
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
        try {
            if ($t.type -eq 'fido') {
                Invoke-FastIsoDownload $info.Url $dl $refPage
            } else {
                Get-WebFile $info.Url $dl $refPage
            }
        } catch {
            if ($_.Exception.Message -eq '__CANCEL_REQUESTED__') { throw '__CANCEL_REQUESTED__' }
            if ($_.Exception.Message -eq '__PAUSE_REQUESTED__')  { throw '__PAUSE_REQUESTED__' }
            if ($t.name -match 'Dr\.Web LiveDisk' -or $info.Url -match 'cdn-download\.drweb\.com') {
                $geoUrl = 'https://download.geo.drweb.com/pub/drweb/livedisk/drweb-livedisk-900-cd.iso'
                Say "  Основной CDN Dr.Web не ответил ($($_.Exception.Message)) — качаю с GeoDNS зеркала..." 'Yellow'
                Get-WebFile $geoUrl $dl
            } else {
                throw
            }
        }
        $expectedSha = if ($t.sha256) { [string]$t.sha256 } elseif ($info.Sha256) { [string]$info.Sha256 } else { '' }
        [void](Test-DownloadedFileIntegrity $dl $expectedSha)

        $savedArtRel = $info.File
        if ($isArchive) {
            $ex = Join-Path $work ([IO.Path]::GetFileNameWithoutExtension($info.File))
            Expand-AnyArchive $dl $ex
            Write-GuiStatus $Target $pct $t.name $script:CurrentDoneCount $tools.Count 'running' 'install' "Копирование файлов $($t.name)" $script:CurrentToolExpectedMb $script:CurrentToolExpectedMb 0 92 $script:LastErrorMsg
            if ($t.pick) {
                $pickedList = @(Get-ChildItem $ex -Recurse -File -Filter $t.pick)
                foreach ($pf in $pickedList) { Copy-Item $pf.FullName $dest -Force }
                if ($pickedList.Count -gt 0) { $savedArtRel = $pickedList[0].Name }
            } else {
                $sub = Join-Path $dest $t.name
                if (Test-Path $sub) { Remove-Item $sub -Recurse -Force }
                New-Item -ItemType Directory $sub -Force | Out-Null
                Copy-Item (Join-Path $ex '*') $sub -Recurse -Force
                $savedArtRel = $t.name
            }
            Remove-Item $ex -Recurse -Force -ErrorAction SilentlyContinue
            Remove-Item $dl -Force -ErrorAction SilentlyContinue
        }

        Write-ToolNote $t $dest
        $state[$t.name] = $info.Version
        $state["__file__:$($t.name)"] = $savedArtRel
        $state["__date__:$($t.name)"] = $todayStamp
        $state | ConvertTo-Json | Set-Content $stateFile -Encoding UTF8
        Write-GuiStatus $Target ([int](($i / [Math]::Max(1, $tools.Count)) * 100)) $t.name ($ok.Count + $skipped.Count + 1) $tools.Count 'running' 'install' "Установлено на диск" $script:CurrentToolExpectedMb $script:CurrentToolExpectedMb 0 100 $script:LastErrorMsg
        Say '  готово' 'Green'
        $ok += $t.name
    } catch {
        if ($_.Exception.Message -eq '__CANCEL_REQUESTED__') {
            $script:CancelRequested = $true
            Say "  [ОТМЕНА] Установка и скачивание остановлены пользователем." 'Yellow'
            break
        }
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
                $state["__file__:$($t.name)"] = if ($fbFile -match '^(.+) \(распаковано\)$') { $Matches[1] } else { $fbFile }
                $state["__date__:$($t.name)"] = $todayStamp
                $state | ConvertTo-Json | Set-Content $stateFile -Encoding UTF8
                Say "  готово через резервный winget ($fbFile)" 'Green'
                $ok += $t.name
                continue
            } catch {
                if ($_.Exception.Message -eq '__CANCEL_REQUESTED__') { $script:CancelRequested = $true; break }
                if ($_.Exception.Message -eq '__PAUSE_REQUESTED__')  { $script:PauseRequested  = $true; break }
            }
        }
        $errDetail = "$($t.name): $($_.Exception.Message)"
        $script:LastErrorMsg = $errDetail
        Say "  ОШИБКА — не скачалось ($errDetail)" 'Red'
        Write-GuiStatus $Target $pct $t.name ($ok.Count + $skipped.Count) $tools.Count 'running' 'error' "Ошибка: $($t.name)" 0 $script:CurrentToolExpectedMb 0 0 $errDetail
        $failed += $t
    }
}
Write-Progress -Activity 'Сборка ServiceUSB' -Completed

# Обработка отмены пользователем
if ($script:CancelRequested) {
    if (Test-Path $HereCancelFlag) { Remove-Item $HereCancelFlag -Force -ErrorAction SilentlyContinue }
    if ($script:TargetCancelFlag -and (Test-Path $script:TargetCancelFlag)) { Remove-Item $script:TargetCancelFlag -Force -ErrorAction SilentlyContinue }
    if (Test-Path $HereSession) { Remove-Item $HereSession -Force -ErrorAction SilentlyContinue }
    $sessTargetFile = Join-Path $stateDir 'session.json'
    if (Test-Path $sessTargetFile) { Remove-Item $sessTargetFile -Force -ErrorAction SilentlyContinue }
    $doneNow = $ok.Count + $skipped.Count
    $pctNow = [int](($doneNow / [Math]::Max(1, $tools.Count)) * 100)
    Write-GuiStatus $Target $pctNow $lastToolName $doneNow $tools.Count 'cancelled' 'cancelled' 'Сборка отменена пользователем' 0 0 0 0 ''
    Title 'СБОРКА ОТМЕНЕНА ПОЛЬЗОВАТЕЛЕМ'
    Say "  Успело скачаться: $doneNow из $($tools.Count)." 'Yellow'
    if (-not $NoPrompt) { Read-Host "`nEnter — выход" }
    exit 0
}

# Обработка режима паузы
if ($script:PauseRequested) {
    if (Test-Path $HerePauseFlag) { Remove-Item $HerePauseFlag -Force -ErrorAction SilentlyContinue }
    if ($script:TargetPauseFlag -and (Test-Path $script:TargetPauseFlag)) { Remove-Item $script:TargetPauseFlag -Force -ErrorAction SilentlyContinue }
    $doneNow = $ok.Count + $skipped.Count
    $pctNow = [int](($doneNow / [Math]::Max(1, $tools.Count)) * 100)
    Save-SessionCheckpoint $Target $Mode 'paused' $doneNow $tools.Count $lastToolName
    Write-GuiStatus $Target $pctNow $lastToolName $doneNow $tools.Count 'paused' 'paused' 'На паузе — можно продолжить позже' 0 0 0 0 ''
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
function Expand-DriverMaskList($rawMasks) {
    $expanded = @()
    foreach ($m in @($rawMasks)) {
        if ([string]::IsNullOrWhiteSpace($m)) { continue }
        $expanded += $m
        switch ($m) {
            'DP_LAN'         { $expanded += 'DP_Net' }
            'DP_WLAN-WiFi'   { $expanded += 'DP_Net' }
            'DP_Chipset'     { $expanded += 'DP_System' }
            'DP_MassStorage' { $expanded += @('DP_HDC', 'DP_SCSIAdapter') }
            'DP_xUSB'        { $expanded += @('DP_USB', 'DP_zUSB3') }
            'DP_Bluetooth'   { $expanded += 'DP_wBluetooth' }
            'DP_Sound'       { $expanded += @('DP_Sounds', 'DP_Media', 'DP_APO') }
            'DP_Video'       { $expanded += @('DP_Videos', 'DP_Display') }
        }
    }
    return @($expanded | Select-Object -Unique)
}

# aria2c кладёт файлы торрента в <dir>/<имя торрента>/..., а SDIO ждёт drivers/ и indexes/ прямо в своей папке.
# Находим любые «чужие» папки drivers/indexes с паками и переносим их на место (в пределах одного диска — мгновенно).
function Repair-SdioLayout($appDir) {
    try {
        foreach ($sub in @('drivers', 'indexes')) {
            $right = Join-Path $appDir $sub
            $wrong = @(Get-ChildItem $appDir -Recurse -Directory -Filter $sub -ErrorAction SilentlyContinue |
                Where-Object { $_.FullName -ne $right -and (Get-ChildItem $_.FullName -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^DP_.*\.7z$|\.bin$' } | Select-Object -First 1) })
            foreach ($w in $wrong) {
                New-Item -ItemType Directory $right -Force | Out-Null
                Say "  Переношу $($w.FullName) -> $right" 'DarkCyan'
                foreach ($item in @(Get-ChildItem $w.FullName -Force -ErrorAction SilentlyContinue)) {
                    $dst = Join-Path $right $item.Name
                    if (Test-Path $dst) {
                        if ($item.PSIsContainer) { Copy-Item (Join-Path $item.FullName '*') $dst -Recurse -Force -ErrorAction SilentlyContinue; Remove-Item $item.FullName -Recurse -Force -ErrorAction SilentlyContinue }
                        elseif ($item.Length -gt (Get-Item $dst).Length) { Move-Item $item.FullName $dst -Force -ErrorAction SilentlyContinue }
                        else { Remove-Item $item.FullName -Force -ErrorAction SilentlyContinue }
                    } else {
                        Move-Item $item.FullName $dst -Force -ErrorAction SilentlyContinue
                    }
                }
            }
        }
    } catch { Say "  Не удалось привести папки SDIO в порядок: $($_.Exception.Message)" 'Yellow' }
}

function Invoke-DriverPackAutomation($targetRoot) {
    $dpCfg = $cfg.driver_packs
    $preset = if ($dpCfg -and $dpCfg.preset) { $dpCfg.preset } else { '__DRIVER_PRESET__' }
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
    $script:CurrentToolName = "Драйверпаки ($($targetExe.Name))"
    $script:CurrentDoneCount = $tools.Count
    $script:TotalToolsCount  = $tools.Count
    $script:CurrentToolExpectedMb = switch ($preset) {
        'indexes_only'      { 120 }
        'network_essential' { 4500 }
        'missing_this_pc'   { 1500 }
        'full'              { 42000 }
        default             { 3500 }
    }
    Title "Автоподкачка драйверпаков ($($targetExe.Name), пресет: $preset)"
    Write-GuiStatus $targetRoot 92 $script:CurrentToolName $tools.Count $tools.Count 'running' 'drivers' "Подготовка драйверпаков ($preset)" 0 $script:CurrentToolExpectedMb 0 5 $script:LastErrorMsg

    try {
        if ($preset -eq 'missing_this_pc') {
            if ($isSdio) {
                $missScript = Join-Path $appDir 'sdio_auto_missing.txt'
                @('init', 'activetorrent 1', 'checkupdates', 'get indexes', 'get driverpacks missing') | Set-Content $missScript -Encoding ASCII
                [void](Invoke-ProcessWithPause $targetExe.FullName @('-nogui', '-nolicense', "-script:$missScript") $appDir 'drivers' 'Скачивание драйверов для этого ПК' '' $appDir)
            } else {
                [void](Invoke-ProcessWithPause $targetExe.FullName @('-nogui', '-license', '-autoupdate', '-autoclose') $appDir 'drivers' 'Скачивание драйверов для этого ПК' '' $appDir)
            }
            Say '  Недостающие драйверпаки для текущего ПК загружены.' 'Green'
            return
        }

        $aria2 = Ensure-Aria2
        $torrentDir = Join-Path $appDir 'torrent'
        New-Item -ItemType Directory $torrentDir -Force | Out-Null

        $torrentFile = Get-ChildItem $appDir -Recurse -Filter '*.torrent' -ErrorAction SilentlyContinue | Sort-Object Length -Descending | Select-Object -First 1
        if ($torrentFile -and (((Get-Date) - $torrentFile.LastWriteTime).TotalDays -gt 7 -or $torrentFile.Length -lt 20KB)) {
            $torrentFile = $null
        }
        if (-not $torrentFile) {
            $torrentSources = if ($isSdio) {
                @(
                    @{ Url = 'https://www.snappy-driver-installer.org/downloads/SDIO_Update.torrent'; Name = 'SDIO_Update.torrent' },
                    @{ Url = 'https://www.snappy-driver-installer.org/downloads/Drivers.torrent'; Name = 'Drivers.torrent' },
                    @{ Url = 'https://sdi-tool.org/SDI_Update.torrent'; Name = 'SDI_Update.torrent' }
                )
            } else {
                @(
                    @{ Url = 'https://sdi-tool.org/SDI_Update.torrent'; Name = 'SDI_Update.torrent' },
                    @{ Url = 'https://www.snappy-driver-installer.org/downloads/SDIO_Update.torrent'; Name = 'SDIO_Update.torrent' }
                )
            }
            foreach ($ts in $torrentSources) {
                try {
                    $tOut = Join-Path $torrentDir $ts.Name
                    Say "  Скачиваю торрент-индекс $($ts.Name)..." 'DarkCyan'
                    Get-WebFile $ts.Url $tOut
                    if ((Test-Path $tOut) -and (Get-Item $tOut).Length -gt 20KB) {
                        $torrentFile = Get-Item $tOut
                        break
                    }
                } catch {}
            }
        }

        if ($torrentFile) {
            $rawMasks = @()
            if ($dpCfg -and $dpCfg.masks) { $rawMasks = @($dpCfg.masks) }
            if ($rawMasks.Count -eq 0) { $rawMasks = @('DP_LAN', 'DP_WLAN-WiFi', 'DP_Chipset', 'DP_MassStorage', 'DP_xUSB') }
            $masks = Expand-DriverMaskList $rawMasks
            $maskRegex = ($masks | ForEach-Object { [regex]::Escape($_) }) -join '|'

            $listing = & $aria2 --show-files $torrentFile.FullName
            $selectedIndices = @()
            $indexOutArgs = @()
            $selBytes = [int64]0
            $lastTake = $false
            foreach ($line in $listing) {
                if ($lastTake -and $line -match '^\s*\|\s*[\d.,]+\s*\S*B\s*\(([\d,]+)\)') {
                    $selBytes += [int64](($Matches[1]) -replace ',', '')
                    $lastTake = $false
                    continue
                }
                if ($line -match '^\s*(\d+)\|(.+)$') {
                    $idx = $Matches[1]
                    $lastTake = $false
                    $rawPath = ($Matches[2].Trim() -replace '\\', '/')
                    if ($rawPath -match '(^|/)\.pad(/|$)') { continue }

                    $take = $false
                    if ($preset -eq 'indexes_only') {
                        $take = ($rawPath -match '(?i)(?:indexes|index)/.*\.bin$')
                    } elseif ($preset -eq 'full') {
                        $take = ($rawPath -match '(?i)\.(7z|bin)$')
                    } else {
                        $take = ($rawPath -match '(?i)(?:indexes|index)/.*\.bin$') -or ($rawPath -match "($maskRegex)")
                    }

                    $lastTake = $take
                    if ($take) {
                        $selectedIndices += $idx
                        $cleanRel = $rawPath -replace '^(?:SDIO_Update|SDI)/', ''
                        $indexOutArgs += "--index-out=$idx=$cleanRel"
                    }
                }
            }

            if ($selectedIndices.Count -gt 0) {
                $selArg = $selectedIndices -join ','
                $stageTitle = switch ($preset) {
                    'indexes_only' { 'Индексы драйверпаков (aria2c)' }
                    'full'         { 'Полный пак драйверов (~42 ГБ, aria2c)' }
                    default        { "Драйверпаки ($($rawMasks -join ', '))" }
                }
                if ($selBytes -gt 0) { $script:CurrentToolExpectedMb = [Math]::Max(10, [int]($selBytes / 1MB)) }
                Say "  Загрузка через aria2c: выбрано файлов — $($selectedIndices.Count), объём ≈ $([Math]::Round($selBytes / 1GB, 1)) ГБ..." 'Cyan'
                $dArgs = @("--dir=$appDir", "--select-file=$selArg", '--seed-time=0', '--enable-dht=true', '--bt-enable-lpd=true', '--enable-peer-exchange=true', '--bt-max-peers=120', "--max-concurrent-downloads=8", '--continue=true', '--auto-save-interval=5', '--disk-cache=64M', '--file-allocation=none', '--max-overall-download-limit=0', "--max-connection-per-server=$ParallelStreams", '--console-log-level=warn')
                if ($indexOutArgs.Count -le 180) {
                    $dArgs += $indexOutArgs
                }
                $dArgs += $torrentFile.FullName
                $aCode = Invoke-ProcessWithPause $aria2 $dArgs $appDir 'drivers' $stageTitle '' $appDir

                # Если полный пак качался без --index-out и создал подпапку SDIO_Update/SDI — раскладываем в корень $appDir
                foreach ($subRoot in @('SDIO_Update', 'SDI')) {
                    $subPath = Join-Path $appDir $subRoot
                    if (Test-Path $subPath) {
                        Get-ChildItem $subPath -Force -ErrorAction SilentlyContinue | ForEach-Object {
                            $destSub = Join-Path $appDir $_.Name
                            if ($_.PSIsContainer) {
                                New-Item -ItemType Directory $destSub -Force | Out-Null
                                Copy-Item (Join-Path $_.FullName '*') $destSub -Recurse -Force -ErrorAction SilentlyContinue
                            }
                        }
                        Remove-Item $subPath -Recurse -Force -ErrorAction SilentlyContinue
                    }
                }

                Repair-SdioLayout $appDir

                if ($aCode -eq 0) {
                    Say '  Драйверпаки и индексы успешно загружены.' 'Green'
                    return
                }
                Say "  aria2c вернул код $aCode — пробую резервный движок оболочки..." 'Yellow'
            }
        }

        Say '  Торрент-загрузка не сработала — запускаю встроенный движок SDIO/SDI...' 'Yellow'
        if ($isSdio) {
            $fbScript = Join-Path $appDir 'sdio_auto_fallback.txt'
            $fbLines = if ($preset -eq 'full') {
                @('init', 'activetorrent 1', 'checkupdates', 'get indexes', 'get driverpacks all')
            } elseif ($preset -eq 'indexes_only') {
                @('init', 'activetorrent 1', 'checkupdates', 'get indexes')
            } else {
                @('init', 'activetorrent 1', 'checkupdates', 'get indexes', 'get driverpacks network')
            }
            $fbLines | Set-Content $fbScript -Encoding ASCII
            [void](Invoke-ProcessWithPause $targetExe.FullName @('-nogui', '-nolicense', "-script:$fbScript") $appDir 'drivers' "Драйверпаки ($($targetExe.Name))" '' $appDir)
        } else {
            [void](Invoke-ProcessWithPause $targetExe.FullName @('-nogui', '-license', '-autoupdate', '-autoclose') $appDir 'drivers' "Драйверпаки ($($targetExe.Name))" '' $appDir)
        }
    } catch {
        if ($_.Exception.Message -eq '__CANCEL_REQUESTED__') {
            Write-GuiStatus $targetRoot 95 'Отмена на драйверпаках' $tools.Count $tools.Count 'cancelled' 'cancelled' 'Отменено пользователем' 0 0 0 0 ''
            if (-not $NoPrompt) { Read-Host "`nEnter — выход" }
            exit 0
        }
        if ($_.Exception.Message -eq '__PAUSE_REQUESTED__') {
            Save-SessionCheckpoint $targetRoot $Mode 'paused' $tools.Count $tools.Count 'Драйверпаки'
            Write-GuiStatus $targetRoot 92 'Драйверпаки (пауза)' $tools.Count $tools.Count 'paused' 'paused' 'Пауза на драйверпаках' 0 0 0 0 ''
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
    Copy-Item (Join-Path $Here '*') $stateDir -Recurse -Force -Exclude 'versions.json','session.json','last-session.json','live-status.json','status.json','pause.flag','cancel.flag','build.log','gui.log','update.log','secrets.json'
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

$finalState = if (($ok.Count -eq 0 -and $skipped.Count -eq 0) -and $failed.Count -gt 0) { 'error' } else { 'completed' }
$finalStage = if ($finalState -eq 'error') { 'error' } else { 'completed' }
$finalStageText = if ($finalState -eq 'error') { 'Ни один файл не скачался' } else { 'Сборка полностью завершена' }
Save-SessionCheckpoint $Target $Mode $finalState ($ok.Count + $skipped.Count) $tools.Count 'Готово'
Write-GuiStatus $Target 100 'Сборка завершена' ($ok.Count + $skipped.Count) $tools.Count $finalState $finalStage $finalStageText 0 0 0 100 $script:LastErrorMsg

$elapsed = $Stopwatch.Elapsed.ToString('mm\:ss')
$summaryMsg = "Готово в $Target за $elapsed. Скачано: $($ok.Count), актуально: $($skipped.Count), ошибок: $($failed.Count), вручную: $($manual.Count)."

Title 'ГОТОВО'
Say "  $summaryMsg" $(if ($finalState -eq 'error') { 'Red' } else { 'Green' })
Send-CompletionNotifications 'Флешка сервисника готова' $summaryMsg ($failed.Count -gt 0)

if ($todo.Count -and -not $NoPrompt) {
    if (Ask-YesNo '  Открыть страницы оставшихся файлов в браузере?' $false) {
        foreach ($t in $todo) { if ($t.page) { Start-Process $t.page; Start-Sleep -Milliseconds 350 } }
    }
}
if (-not $NoPrompt) { Read-Host "`nEnter — выход" }
if ($finalState -eq 'error') { exit 1 }
