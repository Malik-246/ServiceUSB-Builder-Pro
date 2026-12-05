import { DEFAULT_DRIVER_SETTINGS, DRIVER_PACK_CATEGORIES } from '../data/defaultCatalog';
import {
  BuildOptions,
  DriverPackSettings,
  NotificationSettings,
  ToolEntry,
} from '../types/serviceUsb';
import { generateStandaloneHandbookHtml } from './handbookGenerator';

export interface GeneratedBundle {
  toolsJson: string;
  buildPs1: string;
  guiPs1: string;
  buildExePs1: string;
  startBat: string;
  startGuiBat: string;
  readmeTxt: string;
  handbookHtml: string;
}

function escapePsSingle(value: string): string {
  return value.replace(/'/g, "''");
}

function toWindowsPs1(content: string): string {
  const crlf = content.replace(/\r?\n/g, '\r\n');
  return crlf.startsWith('\uFEFF') ? crlf : `\uFEFF${crlf}`;
}

function toWindowsCrlf(content: string): string {
  return content.replace(/\r?\n/g, '\r\n');
}

export function generateToolsJson(
  tools: ToolEntry[],
  niniteApps: string[],
  buildOptions: BuildOptions,
  notifications: NotificationSettings,
  driverSettings: DriverPackSettings = DEFAULT_DRIVER_SETTINGS
): string {
  const maskMap = new Map(DRIVER_PACK_CATEGORIES.map((c) => [c.id, c.mask]));
  const masks = driverSettings.selectedCategories
    .map((id) => maskMap.get(id))
    .filter((m): m is string => Boolean(m));

  const payload = {
    _help:
      'type: github | direct | scrape | fido | winget | aria2 | ninite | office | manual. enabled: false = пропуск. Автоматически сгенерировано в ServiceUSB Studio.',
    ninite_apps: niniteApps.join('-') || 'chrome-firefox-7zip-vlc-foxit',
    refresh_days: buildOptions.refreshDays,
    driver_packs: {
      engine: driverSettings.engine,
      preset: driverSettings.preset,
      categories: driverSettings.selectedCategories,
      masks,
      auto_install_in_winpe: driverSettings.autoInstallInWinPE,
    },
    engine: {
      parallel_streams: buildOptions.parallelStreams,
      use_aria2_for_large_files: buildOptions.useAria2ForLargeFiles,
      resume_with_curl: buildOptions.resumeWithCurl,
      verify_checksums: buildOptions.verifyChecksums,
      auto_retry_count: buildOptions.autoRetryCount,
      target_label: buildOptions.targetLabel,
    },
    notifications: {
      windows_toast: notifications.windowsToast,
      sound_chime: notifications.soundChime,
      voice_announcement: notifications.voiceAnnouncement,
      telegram_enabled: notifications.telegramEnabled,
      telegram_bot_token: notifications.telegramBotToken,
      telegram_chat_id: notifications.telegramChatId,
      ntfy_enabled: notifications.ntfyEnabled,
      ntfy_topic: notifications.ntfyTopic,
      webhook_enabled: notifications.webhookEnabled,
      webhook_url: notifications.webhookUrl,
      notify_on_error: notifications.notifyOnError,
    },
    updates: {
      app_version: buildOptions.appVersion || '2.1.0',
      github_repo: (buildOptions.githubUpdateRepo || '').trim(),
      auto_check: buildOptions.autoCheckUpdates ?? true,
    },
    tools: tools.map((t) => {
      const entry: Record<string, unknown> = {
        name: t.name,
        enabled: t.enabled,
        type: t.type,
        folder: t.folder,
      };
      if (t.url) entry.url = t.url;
      if (t.file) entry.file = t.file;
      if (t.repo) entry.repo = t.repo;
      if (t.asset) entry.asset = t.asset;
      if (t.page) entry.page = t.page;
      if (t.regex) entry.regex = t.regex;
      if (t.base) entry.base = t.base;
      if (t.extract) entry.extract = true;
      if (t.pick) entry.pick = t.pick;
      if (t.always) entry.always = true;
      if (t.fidoWin) entry.fido_win = t.fidoWin;
      if (t.fidoLang) entry.fido_lang = t.fidoLang;
      if (t.wingetId) entry.winget_id = t.wingetId;
      if (t.torrentQuery) entry.torrent_query = t.torrentQuery;
      if (t.officeProductId) entry.office_product_id = t.officeProductId;
      if (t.officeChannel) entry.office_channel = t.officeChannel;
      if (t.sizeMb) entry.size_mb = t.sizeMb;
      if (t.note) entry.note = t.note;
      return entry;
    }),
  };

  return JSON.stringify(payload, null, 2);
}

export function generateBuildPs1(
  buildOptions: BuildOptions,
  notifications: NotificationSettings,
  driverSettings: DriverPackSettings = DEFAULT_DRIVER_SETTINGS
): string {
  const tgToken = escapePsSingle(notifications.telegramBotToken);
  const tgChat = escapePsSingle(notifications.telegramChatId);
  const ntfyTopic = escapePsSingle(notifications.ntfyTopic || 'serviceusb-alerts');
  const webhookUrl = escapePsSingle(notifications.webhookUrl);
  const label = escapePsSingle(buildOptions.targetLabel || 'SERVICE');
  const driverPreset = escapePsSingle(driverSettings.preset);
  const localDir = escapePsSingle(buildOptions.localFolderPath || 'C:\\ServiceUSB');

  return toWindowsPs1(`# =====================================================================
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

function Write-GuiStatus($targetRoot, $pct, $currentName, $doneCount, $totalCount, $stateLabel, $stage = 'prepare', $stageText = '', $downloadedMb = 0, $totalMb = 0, $speedMbps = 0, $itemPercent = -1, $lastError = '') {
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

$RefreshDays = if ($cfg.refresh_days) { [int]$cfg.refresh_days } else { ${buildOptions.refreshDays} }
$ResumeCurl  = if ($null -ne $cfg.engine.resume_with_curl) { [bool]$cfg.engine.resume_with_curl } else { $${buildOptions.resumeWithCurl} }
$UseAria2    = if ($null -ne $cfg.engine.use_aria2_for_large_files) { [bool]$cfg.engine.use_aria2_for_large_files } else { $${buildOptions.useAria2ForLargeFiles} }
$RetryLimit  = if ($cfg.engine.auto_retry_count) { [int]$cfg.engine.auto_retry_count } else { ${buildOptions.autoRetryCount} }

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
        $appId = '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\\WindowsPowerShell\\v1.0\\powershell.exe'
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
    $doToast = if ($null -ne $nCfg.windows_toast) { [bool]$nCfg.windows_toast } else { $${notifications.windowsToast} }
    $doSound = if ($null -ne $nCfg.sound_chime)   { [bool]$nCfg.sound_chime }   else { $${notifications.soundChime} }
    $doVoice = if ($null -ne $nCfg.voice_announcement) { [bool]$nCfg.voice_announcement } else { $${notifications.voiceAnnouncement} }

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

    $tgOn = if ($null -ne $nCfg.telegram_enabled) { [bool]$nCfg.telegram_enabled } else { $${notifications.telegramEnabled} }
    $tgT  = if ($nCfg.telegram_bot_token) { $nCfg.telegram_bot_token } else { '${tgToken}' }
    $tgC  = if ($nCfg.telegram_chat_id)   { $nCfg.telegram_chat_id }   else { '${tgChat}' }
    if ($tgOn -and $tgT -and $tgC) {
        try {
            $tgPayload = @{ chat_id = $tgC; text = "[$title]\`n$summaryText" } | ConvertTo-Json
            Invoke-RestMethod -Uri "https://api.telegram.org/bot$tgT/sendMessage" -Method Post -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($tgPayload)) | Out-Null
            Say '  [Уведомление] Отправлено в Telegram' 'DarkCyan'
        } catch { Say "  [Уведомление] Ошибка Telegram: $($_.Exception.Message)" 'DarkYellow' }
    }

    $ntfyOn = if ($null -ne $nCfg.ntfy_enabled) { [bool]$nCfg.ntfy_enabled } else { $${notifications.ntfyEnabled} }
    $ntfyT  = if ($nCfg.ntfy_topic) { $nCfg.ntfy_topic } else { '${ntfyTopic}' }
    if ($ntfyOn -and $ntfyT) {
        try {
            Invoke-RestMethod -Uri "https://ntfy.sh/$ntfyT" -Method Post -Headers @{ 'Title' = $title } -Body ([Text.Encoding]::UTF8.GetBytes($summaryText)) | Out-Null
            Say '  [Уведомление] Отправлено в ntfy.sh' 'DarkCyan'
        } catch { Say "  [Уведомление] Ошибка ntfy.sh: $($_.Exception.Message)" 'DarkYellow' }
    }

    $whOn  = if ($null -ne $nCfg.webhook_enabled) { [bool]$nCfg.webhook_enabled } else { $${notifications.webhookEnabled} }
    $whUrl = if ($nCfg.webhook_url) { $nCfg.webhook_url } else { '${webhookUrl}' }
    if ($whOn -and $whUrl) {
        try {
            $whBody = @{ title = $title; text = $summaryText; content = "**$title**\`n$summaryText"; isError = $isError } | ConvertTo-Json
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

function Invoke-CurlText($url, $agent, $referer = '') {
    $argsList = @('-sL', '-A', $agent, '--connect-timeout', '25')
    if ($HasSchannelCurl) { $argsList += '--ssl-no-revoke' }
    if ($referer) { $argsList += @('-e', $referer) }
    $argsList += $url
    return ((& curl.exe @argsList) -join "\`n")
}

function Invoke-ProcessWithPause($exePath, $argArray, $watchPath = '', $stageCode = 'download', $stageDesc = '') {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $exePath
    $escapedArgs = @()
    foreach ($a in $argArray) {
        $s = [string]$a
        if ($s -match '[\\s"]') {
            $escapedArgs += ('"' + ($s -replace '"', '\\"') + '"')
        } else {
            $escapedArgs += $s
        }
    }
    $psi.Arguments = ($escapedArgs -join ' ')
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $IsGuiChild
    $proc = [System.Diagnostics.Process]::Start($psi)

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
            $totCnt = [Math]::Max(1, $script:TotalToolsCount)
            $basePct = ($script:CurrentDoneCount / $totCnt) * 100.0
            $smoothPct = [int][Math]::Min(99, [Math]::Round($basePct + ($itemPct / 100.0) * (100.0 / $totCnt)))
            $desc = if ($stageDesc) { $stageDesc } else { $script:CurrentToolName }
            Write-GuiStatus $script:CurrentTargetRoot $smoothPct $script:CurrentToolName $script:CurrentDoneCount $script:TotalToolsCount 'running' $stageCode $desc $dlMb $totMb $speed $itemPct $script:LastErrorMsg
            $lastUiTime = $now

            if ($bytes -gt 0 -and ($now - $lastLogTime).TotalSeconds -ge 4.5) {
                $totPart = if ($totMb -gt 0) { " / $totMb МБ" } else { '' }
                Say ("  ... {0:N1} МБ{1} · {2:N1} МБ/с" -f $dlMb, $totPart, $speed) 'DarkGray'
                $lastLogTime = $now
            }
        }
        Start-Sleep -Milliseconds 250
    }
    return $proc.ExitCode
}

function Ensure-7Zip {
    $cmd7z = Get-Command '7z.exe' -ErrorAction SilentlyContinue
    if ($cmd7z) { return $cmd7z.Source }
    foreach ($p in @(
        (Join-Path $env:ProgramFiles '7-Zip\\7z.exe'),
        (Join-Path \${env:ProgramFiles(x86)} '7-Zip\\7z.exe'),
        (Join-Path $env:TEMP 'ServiceUSB-7zip\\7z.exe')
    )) {
        if ($p -and (Test-Path $p)) { return $p }
    }
    $sevenDir = Join-Path $env:TEMP 'ServiceUSB-7zip'
    New-Item -ItemType Directory $sevenDir -Force | Out-Null
    $a = Get-GithubAsset 'ip7z/7zip' '^7z\\d+-x64\\.exe$'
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
    $arcName = [IO.Path]::GetFileName($archivePath)
    Write-GuiStatus $script:CurrentTargetRoot ([int](($script:CurrentDoneCount / [Math]::Max(1, $script:TotalToolsCount)) * 100)) $script:CurrentToolName $script:CurrentDoneCount $script:TotalToolsCount 'running' 'extract' "Распаковка $arcName" 0 $script:CurrentToolExpectedMb 0 65 $script:LastErrorMsg
    if ($archivePath -match '\\.zip$') {
        try {
            Expand-Archive -Path $archivePath -DestinationPath $destDir -Force
            return
        } catch {}
    }
    try {
        $sz = Ensure-7Zip
        $code = Invoke-ProcessWithPause $sz @('x', "-o$destDir", '-y', $archivePath) $destDir 'extract' "Распаковка $arcName"
        if ($code -eq 0) { return }
        throw "7z код $code"
    } catch {
        if ($_.Exception.Message -eq '__CANCEL_REQUESTED__') { throw '__CANCEL_REQUESTED__' }
        if ($_.Exception.Message -eq '__PAUSE_REQUESTED__') { throw '__PAUSE_REQUESTED__' }
        if (Get-Command 'tar.exe' -ErrorAction SilentlyContinue) {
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
    $a = Get-GithubAsset 'aria2/aria2' 'win-64bit-build1\\.zip$'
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
    $fName = [IO.Path]::GetFileName($outFile)
    $lastErr = ''
    $sendReferer = (-not [string]::IsNullOrWhiteSpace($referer)) -and ($url -notmatch 'sourceforge\\.net')
    foreach ($agent in @('Wget/1.21.4', $UA)) {
        for ($attempt = 1; $attempt -le $RetryLimit; $attempt++) {
            if (Test-CancelRequested) { throw '__CANCEL_REQUESTED__' }
            if (Test-PauseRequested)  { throw '__PAUSE_REQUESTED__' }
            try {
                if ($HasCurl) {
                    $curlArgs = @('-L', '--fail', '--retry', '3', '--retry-delay', '3', '--connect-timeout', '30', '-A', $agent)
                    if ($HasSchannelCurl) { $curlArgs += '--ssl-no-revoke' }
                    if ($attempt -ge 2) { $curlArgs += '--http1.1' }
                    if ($IsGuiChild) { $curlArgs += '-sS' }
                    if ($sendReferer) { $curlArgs += @('-e', $referer) }
                    if ($ResumeCurl -and (Test-Path $tmp)) {
                        $curlArgs += @('-C', '-')
                    }
                    $curlArgs += @('-o', $tmp, $url)
                    $code = Invoke-ProcessWithPause 'curl.exe' $curlArgs $tmp 'download' "Скачивание $fName"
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
            $cArgs = @('-sL', '-A', $agent, '--connect-timeout', '25', '-c', $cookieFile, '-b', $cookieFile)
            if ($HasSchannelCurl) { $cArgs += '--ssl-no-revoke' }
            $cArgs += $page
            $html = (& curl.exe @cArgs) -join "\`n"
        } else {
            $html = (Invoke-WebRequest -Uri $page -UserAgent $agent -UseBasicParsing).Content
        }
        $found = @([regex]::Matches($html, $pattern) | ForEach-Object { $_.Value } | Select-Object -Unique)
        if ($found.Count -gt 0) { break }
    }
    if ($found.Count -eq 0) { throw 'ссылка не найдена (возможна CAPTCHA или редизайн сайта)' }
    $link = $found | Sort-Object { [regex]::Replace($_, '\\d+', { param($x) $x.Value.PadLeft(8, '0') }) } -Descending | Select-Object -First 1
    $link = $link -replace '&amp;', '&'
    if ($link -notmatch '^https?://') {
        $baseUri = if ($base) { $base } else { $page }
        $link = $baseUri.TrimEnd('/') + '/' + $link.TrimStart('/')
    }
    if ($link -match '(https?://download\\.aida64\\.com/aida64extreme\\d+)\\.exe$' -and $HasCurl) {
        $zipCandidate = $Matches[1] + '.zip'
        $hArgs = @('-sIfL', '-A', 'Wget/1.21.4')
        if ($HasSchannelCurl) { $hArgs += '--ssl-no-revoke' }
        $hArgs += $zipCandidate
        & curl.exe @hArgs *> $null
        if ($LASTEXITCODE -eq 0) { $link = $zipCandidate }
    }
    $cleanLink = ($link -replace '/download(\\?.*)?$', '')
    $file = [IO.Path]::GetFileName(($cleanLink -split '\\?')[0])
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
    $file = [IO.Path]::GetFileName(($url -split '\\?')[0])
    if (-not $file -or ($file -notmatch '\\.iso$')) { $file = "Win$winVer-x64-$lang.iso" }
    return @{ Url = $url; File = $file; Version = "Fido-$winVer-$file" }
}

function Resolve-MajorGeeksUrl($mgDetailsPage) {
    $pageHtml = if ($HasCurl) { Invoke-CurlText $mgDetailsPage $UA } else { (Invoke-WebRequest -Uri $mgDetailsPage -UserAgent $UA -UseBasicParsing).Content }
    $mir = [regex]::Match($pageHtml, 'mg/getmirror/[^"''\\s<>]+')
    if (-not $mir.Success) { throw "не найдена ссылка зеркала MajorGeeks на $mgDetailsPage" }
    $mirrorPageUrl = 'https://www.majorgeeks.com/' + $mir.Value.TrimStart('/')
    $mirHtml = if ($HasCurl) { Invoke-CurlText $mirrorPageUrl $UA $mgDetailsPage } else { (Invoke-WebRequest -Uri $mirrorPageUrl -UserAgent $UA -Headers @{ Referer = $mgDetailsPage } -UseBasicParsing).Content }
    $dlMatch = [regex]::Match($mirHtml, 'https?://files\\d+\\.majorgeeks\\.com/[^"''<>\\r\\n]+?\\.(?:exe|zip|rar|7z|iso)')
    if (-not $dlMatch.Success) { throw "не найдена прямая файловая ссылка на $mirrorPageUrl" }
    $rawUrl = $dlMatch.Value.Trim()
    $fname = [IO.Path]::GetFileName(($rawUrl -split '\\?')[0])
    return @{ Url = ($rawUrl -replace ' ', '%20'); Referer = $mirrorPageUrl; File = $fname }
}

function Resolve-WingetPkgUrl($wingetId) {
    $parts = $wingetId -split '\\.'
    $relPath = 'manifests/' + $parts[0].Substring(0, 1).ToLower() + '/' + ($parts -join '/')
    $hdrs = @{ 'User-Agent' = 'ServiceUSB-Builder-Pro' }
    $versRaw = Invoke-RestMethod "https://api.github.com/repos/microsoft/winget-pkgs/contents/$relPath" -Headers $hdrs
    $verDirs = @($versRaw | Where-Object { $_.type -eq 'dir' -and $_.name -match '^\\d' })
    if ($verDirs.Count -eq 0) { throw "в winget-pkgs нет версий для $wingetId" }
    $latestVer = $verDirs | Sort-Object { [regex]::Replace($_.name, '\\d+', { param($m) $m.Value.PadLeft(8, '0') }) } -Descending | Select-Object -First 1
    $filesRaw = Invoke-RestMethod "https://api.github.com/repos/microsoft/winget-pkgs/contents/$relPath/$($latestVer.name)" -Headers $hdrs
    $instFile = $filesRaw | Where-Object { $_.name -match '\\.installer\\.yaml$' } | Select-Object -First 1
    if (-not $instFile) { $instFile = $filesRaw | Where-Object { $_.name -match '\\.yaml$' } | Select-Object -First 1 }
    if (-not $instFile) { throw "не найден installer.yaml для $wingetId" }
    $yaml = Invoke-RestMethod $instFile.download_url -Headers $hdrs
    $urls = @([regex]::Matches($yaml, '(?m)^\\s*InstallerUrl:\\s*(\\S+)') | ForEach-Object { $_.Groups[1].Value.Trim([char]39, [char]34) } | Select-Object -Unique)
    if ($urls.Count -eq 0) { throw "в манифесте $wingetId нет InstallerUrl" }
    $picked = $urls | Where-Object { $_ -match '(64|x64|win64)' -and $_ -match '\\.zip$' } | Select-Object -First 1
    if (-not $picked) { $picked = $urls | Where-Object { $_ -match '(64|x64|win64)' } | Select-Object -First 1 }
    if (-not $picked) { $picked = $urls | Select-Object -First 1 }
    $fname = [IO.Path]::GetFileName(($picked -split '\\?')[0])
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
                $pkg = Get-ChildItem $stage -Recurse -File | Where-Object { $_.Extension -match '\\.(exe|msi|zip|7z|msix)$' } | Select-Object -First 1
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
            $dlTemp = if ($savedName -match '\\.(zip|7z|rar)$' -and ($wantExtract -or $savedName -match '\\.zip$')) {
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

    if (($wantExtract -or $savedPath -match '\\.(zip|7z)$') -and $savedPath -match '\\.(zip|7z|rar)$') {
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
        $magnet = ([regex]::Match($html, 'magnet:\\?xt=urn:btih:[a-zA-Z0-9]+[^"''\\s<]*')).Value
        if (-not $magnet) {
            $magnet = ([regex]::Match($html, 'https?://[^"''\\s>]+\\.torrent')).Value
        }
    } catch {}

    New-Item -ItemType Directory $destDir -Force | Out-Null

    if ($magnet) {
        $aria2 = Ensure-Aria2
        $aArgs = @("--dir=$destDir", '--seed-time=0', '--max-connection-per-server=4', '--split=4', '--continue=true', '--console-log-level=warn', $magnet)
        $code = Invoke-ProcessWithPause $aria2 $aArgs $destDir 'download' "Торрент aria2c: $toolName"
        if ($code -ne 0) { throw "aria2c завершился с кодом $code ($toolName)" }
    } elseif ($queryOrPage -match 'sergeistrelec' -or $toolName -match 'Strelec') {
        Say '  Magnet не найден — получаю прямую HTTPS-ссылку MajorGeeks для Sergei Strelec...' 'Yellow'
        $mg = Resolve-MajorGeeksUrl 'https://www.majorgeeks.com/files/details/sergei_strelecs_winpe_64_bit.html'
        $archOut = Join-Path $env:TEMP $mg.File
        Say "  Скачиваю $($mg.File) (докачка -C -)..." 'DarkGray'
        Get-WebFile $mg.Url $archOut $mg.Referer
        if ($mg.File -match '\\.iso$') {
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

    $archives = @(Get-ChildItem $destDir -Recurse -File | Where-Object { $_.Extension -match '\\.(rar|7z|zip)$' })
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
    [System.IO.File]::WriteAllText($path, ($text -replace "\`r?\`n", "\`r\`n"), $enc)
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
            $found = Get-ChildItem $wgStage -Recurse -File | Where-Object { $_.Extension -match '\\.(exe|msi)$' } | Select-Object -First 1
            if ($found) { Copy-Item $found.FullName $odtExe -Force; $downloaded = $true }
            Remove-Item $wgStage -Recurse -Force -ErrorAction SilentlyContinue
        } catch {}
    }
    if (-not $downloaded) {
        $info = Get-ScrapedLink 'https://www.microsoft.com/en-us/download/details.aspx?id=49117' 'https://download\\.microsoft\\.com/download/[^"''\\s<>]+/officedeploymenttool[_0-9a-zA-Z.-]*\\.exe' ''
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
    ) -join "\`r\`n"
    Write-Utf8NoBom $cmdPath $cmdBody

    Say "  Скачиваю полный офлайн-пакет $toolName ($productId / $channel) через ODT..." 'Yellow'
    $code = Invoke-ProcessWithPause $localSetup @('/download', $xmlPath) $destDir 'install' "Офлайн-кэш $toolName (ODT)"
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
    $Mode = Read-Host "\`nВыбери режим"
}
if ($Mode -eq '0' -or $Mode -notmatch '^[1-4]$') { exit }

# ---------- Ventoy ----------
function Get-Ventoy {
    $dir = Join-Path $env:TEMP 'ServiceUSB-Ventoy'
    New-Item -ItemType Directory $dir -Force | Out-Null
    Say "\`nСкачиваю свежий Ventoy..." 'Yellow'
    $a = Get-GithubAsset 'ventoy/Ventoy' 'windows\\.zip$'
    $zip = Join-Path $dir $a.File
    if (-not (Test-Path $zip)) { Get-WebFile $a.Url $zip }
    $ex = Join-Path $dir ($a.File -replace '\\.zip$', '')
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
    Say "\`nНайденные USB-диски:" 'Cyan'
    foreach ($d in $disks) {
        $letters = (Get-Partition -DiskNumber $d.Number -ErrorAction SilentlyContinue | Where-Object DriveLetter | ForEach-Object { "$($_.DriveLetter):" }) -join ' '
        Say ("  [{0}]  {1}  —  {2:N1} ГБ  {3}" -f $d.Number, $d.FriendlyName, ($d.Size / 1GB), $letters) 'White'
    }
    $n = Read-Host "\`nНомер диска (цифра в скобках)"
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
                Say ("\`nВНИМАНИЕ: диск [{0}] {1} ({2:N1} ГБ) будет ПОЛНОСТЬЮ СТЁРТ." -f $disk.Number, $disk.FriendlyName, ($disk.Size / 1GB)) 'Red'
                $c = Read-Host 'Чтобы продолжить, напиши СТЕРЕТЬ'
                if ($c -ne 'СТЕРЕТЬ') { exit }
            }
            $useGpt = if ($Gpt) { $true } else { Ask-YesNo 'Разметка GPT? (Нет = MBR, лучше для старых ПК)' $${buildOptions.partitionScheme === 'GPT'} }
            $exe = Get-Ventoy
            $vargs = @('/I', '/NOUSBCheck')
            if ($useGpt) { $vargs += '/GPT' }
            Invoke-Ventoy $exe $disk.Number $vargs
            Start-Sleep 4
            $Target = Get-VentoyLetter $disk.Number
            try { Set-Volume -DriveLetter $Target[0] -NewFileSystemLabel '${label}' } catch {}
        }
        '2' {
            if ($TargetDrive) {
                $l = $TargetDrive.Trim().TrimEnd('.', '\\', ':').ToUpper()
            } else {
                $vols = @(Get-Volume | Where-Object { $_.DriveType -eq 'Removable' -and $_.DriveLetter -and $_.Size -gt 1GB })
                foreach ($v in $vols) { Say ("  {0}:  {1}  {2:N1} ГБ, свободно {3:N1} ГБ" -f $v.DriveLetter, $v.FileSystemLabel, ($v.Size / 1GB), ($v.SizeRemaining / 1GB)) 'White' }
                $l = (Read-Host "\`nБуква флешки с Ventoy (например D)").Trim().TrimEnd('.', '\\', ':').ToUpper()
            }
            if (-not (Test-Path "\${l}:\\")) { throw "Диск \${l}: не найден" }
            $Target = "\${l}:"
        }
        '3' {
            $disk = Select-UsbDisk
            $exe = Get-Ventoy
            Invoke-Ventoy $exe $disk.Number @('/U')
            Send-CompletionNotifications 'Ventoy обновлён' "Ventoy на диске $($disk.FriendlyName) успешно обновлён без потери данных."
            if (-not $NoPrompt) { Read-Host "\`nEnter — выход" }
            exit
        }
        '4' {
            if ($TargetPath) {
                $p = $TargetPath
            } else {
                $def = if ('${localDir}') { '${localDir}' } else { Join-Path ([Environment]::GetFolderPath('Desktop')) 'ServiceUSB' }
                $p = if ($NoPrompt) { $def } else { Read-Host "Папка для загрузки [Enter = $def]" }
                if ([string]::IsNullOrWhiteSpace($p)) { $p = $def }
            }
            $p = [Environment]::ExpandEnvironmentVariables($p.Trim())
            $p = $p.TrimEnd('.', '\\')
            if ($p -match '^[A-Za-z]:$') { $p += '\\' }
            New-Item -ItemType Directory $p -Force | Out-Null
            $Target = $p
        }
    }
} catch {
    $prepErr = $_.Exception.Message
    Write-GuiStatus '' 0 'Ошибка подготовки' 0 0 'error' 'error' 'Ошибка подготовки' 0 0 0 0 $prepErr
    Send-CompletionNotifications 'Ошибка сборки флешки' $prepErr $true
    Say "\`nОШИБКА: $prepErr" 'Red'
    if (-not $NoPrompt) { Read-Host "\`nEnter — выход" }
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

$tools   = @($cfg.tools | Where-Object { $_.enabled })
$script:TotalToolsCount = $tools.Count
$ok = @(); $skipped = @(); $failed = @(); $manual = @()

Title "Сборка в $Target (позиций: $($tools.Count), докачка: $ResumeCurl)"
Say "  Подсказка: нажмите [P] для паузы, [Esc] для отмены — или кнопки в окне Studio." 'DarkGray'

$i = 0
$lastToolName = ''
foreach ($t in $tools) {
    if (Test-CancelRequested) { break }
    if (Test-PauseRequested)  { break }

    $i++
    $lastToolName = $t.name
    $script:CurrentToolName = $t.name
    $script:CurrentToolExpectedMb = if ($t.size_mb) { [double]$t.size_mb } else { 0 }
    $script:CurrentDoneCount = ($ok.Count + $skipped.Count)
    $pct = [int]((($i - 1) / [Math]::Max(1, $tools.Count)) * 100)
    Write-Progress -Activity 'Сборка ServiceUSB' -Status "[$i/$($tools.Count)] $($t.name) (P = пауза, Esc = отмена)" -PercentComplete $pct
    Write-GuiStatus $Target $pct $t.name $script:CurrentDoneCount $tools.Count 'running' 'prepare' "Поиск источника ($($t.type))" 0 $script:CurrentToolExpectedMb 0 5 $script:LastErrorMsg
    Save-SessionCheckpoint $Target $Mode 'running' $script:CurrentDoneCount $tools.Count $t.name

    $dest = Join-Path $Target $t.folder
    Say ("\`n[{0}/{1}] {2} ({3})" -f $i, $tools.Count, $t.name, $t.type) 'Cyan'

    if ($t.type -eq 'manual') { $manual += $t; Say '  вручную — добавлю в итоговый список' 'DarkYellow'; continue }

    try {
        if ($t.type -eq 'winget') {
            $refPg = if ($t.page) { [string]$t.page } else { '' }
            Write-GuiStatus $Target $pct $t.name $script:CurrentDoneCount $tools.Count 'running' 'download' "Winget: $($t.winget_id)" 0 $script:CurrentToolExpectedMb 0 15 $script:LastErrorMsg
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
            $hasData = Test-Path (Join-Path $dest 'Office\\Data')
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
                Write-GuiStatus $Target $pct $t.name $script:CurrentDoneCount $tools.Count 'running' 'prepare' 'Запрос прямой ссылки Microsoft (Fido)' 0 $script:CurrentToolExpectedMb 0 8 $script:LastErrorMsg
                $fw = if ($t.fido_win) { $t.fido_win } else { '11' }
                $fl = if ($t.fido_lang) { $t.fido_lang } else { 'Russian' }
                $info = Get-FidoWindowsUrl $fw $fl
            }
            default  { throw "неизвестный тип $($t.type)" }
        }

        $marker = $state[$t.name]
        $isArchive = $t.extract -and ($info.File -match '\\.(zip|7z|rar)$')
        $present = if ($isArchive -and $t.pick) { @(Get-ChildItem $dest -Filter $t.pick -File -ErrorAction SilentlyContinue).Count -gt 0 }
                   elseif ($isArchive) { Test-Path (Join-Path $dest $t.name) }
                   else { Test-Path (Join-Path $dest $info.File) }

        $today = Get-Date -Format 'yyyy-MM-dd'
        if ($info.Version -eq 'direct') {
            $same = ($marker -match '^direct:(\\d{4}-\\d{2}-\\d{2})$') -and (((Get-Date) - [datetime]$Matches[1]).TotalDays -lt $RefreshDays)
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
            Write-GuiStatus $Target $pct $t.name $script:CurrentDoneCount $tools.Count 'running' 'install' "Копирование файлов $($t.name)" $script:CurrentToolExpectedMb $script:CurrentToolExpectedMb 0 92 $script:LastErrorMsg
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
    if (-not $NoPrompt) { Read-Host "\`nEnter — выход" }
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
    Say "  Прогресс сохранён в: $Target\\_Builder\\session.json" 'Yellow'
    Say "  Готово файлов: $doneNow из $($tools.Count). Все .part и .aria2 файлы сохранены." 'White'
    Say "  Можете выключать компьютер. При следующем запуске Start-GUI.bat" 'White'
    Say "  или Start.bat сборка продолжится ровно с места остановки." 'Cyan'
    Send-CompletionNotifications 'Сборка на паузе' "Сохранено в $Target ($doneNow из $($tools.Count)). Можно выключать ПК и продолжить позже."
    if (-not $NoPrompt) { Read-Host "\`nEnter — выход" }
    exit 0
}

# ---------- Автоподкачка драйверпаков SDI / SDIO ----------
function Invoke-DriverPackAutomation($targetRoot) {
    $dpCfg = $cfg.driver_packs
    $preset = if ($dpCfg -and $dpCfg.preset) { $dpCfg.preset } else { '${driverPreset}' }
    if ($preset -eq 'none') {
        Say "\`n[Драйверпаки] Выбран режим без автозагрузки паков (только оболочка)." 'DarkGray'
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
                    if ($line -match '^\\s*(\\d+)\\|(.+)$') {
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
        if ($_.Exception.Message -eq '__CANCEL_REQUESTED__') {
            Write-GuiStatus $targetRoot 95 'Отмена на драйверпаках' $tools.Count $tools.Count 'cancelled' 'cancelled' 'Отменено пользователем' 0 0 0 0 ''
            if (-not $NoPrompt) { Read-Host "\`nEnter — выход" }
            exit 0
        }
        if ($_.Exception.Message -eq '__PAUSE_REQUESTED__') {
            Save-SessionCheckpoint $targetRoot $Mode 'paused' $tools.Count $tools.Count 'Драйверпаки'
            Write-GuiStatus $targetRoot 92 'Драйверпаки (пауза)' $tools.Count $tools.Count 'paused' 'paused' 'Пауза на драйверпаках' 0 0 0 0 ''
            Send-CompletionNotifications 'Сборка на паузе' "Драйверпаки поставлены на паузу в $targetRoot. Продолжите при следующем запуске."
            if (-not $NoPrompt) { Read-Host "\`nEnter — выход" }
            exit 0
        }
        Say "  [Драйверпаки] Предупреждение: $($_.Exception.Message)" 'DarkYellow'
    }
}

Invoke-DriverPackAutomation $Target

# ---------- Финал + Уведомления ----------
if ((Resolve-Path $Here).Path.TrimEnd('\\') -ne (Resolve-Path $stateDir).Path.TrimEnd('\\')) {
    Copy-Item (Join-Path $Here '*') $stateDir -Recurse -Force -Exclude 'versions.json','session.json','last-session.json','live-status.json','status.json','pause.flag','cancel.flag','build.log','gui.log','update.log'
}

$handbookSrc = Join-Path $Here 'Справочник сервисника.html'
if (Test-Path $handbookSrc) {
    Copy-Item $handbookSrc (Join-Path $Target 'Справочник сервисника.html') -Force
    $openGuideBody = @(
        '@echo off',
        'chcp 65001 >nul',
        'start "" "%~dp0Справочник сервисника.html"'
    ) -join "\`r\`n"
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

$elapsed = $Stopwatch.Elapsed.ToString('mm\\:ss')
$summaryMsg = "Готово в $Target за $elapsed. Скачано: $($ok.Count), актуально: $($skipped.Count), ошибок: $($failed.Count), вручную: $($manual.Count)."

Title 'ГОТОВО'
Say "  $summaryMsg" $(if ($finalState -eq 'error') { 'Red' } else { 'Green' })
Send-CompletionNotifications 'Флешка сервисника готова' $summaryMsg ($failed.Count -gt 0)

if ($todo.Count -and -not $NoPrompt) {
    if (Ask-YesNo '  Открыть страницы оставшихся файлов в браузере?' $false) {
        foreach ($t in $todo) { if ($t.page) { Start-Process $t.page; Start-Sleep -Milliseconds 350 } }
    }
}
if (-not $NoPrompt) { Read-Host "\`nEnter — выход" }
if ($finalState -eq 'error') { exit 1 }
`);
}

export function generateGuiPs1(buildOptions: BuildOptions): string {
  const modeIndexMap: Record<string, number> = { '1': 0, '2': 1, '3': 2, '4': 3 };
  const selectedIndex = modeIndexMap[buildOptions.mode] ?? 1;
  const defaultLocalFolder = escapePsSingle(buildOptions.localFolderPath || 'C:\\ServiceUSB');
  const defaultTarget = buildOptions.mode === '4' ? defaultLocalFolder : 'D:';
  const appVersion = escapePsSingle(buildOptions.appVersion || '2.1.0');
  const defaultGithubRepo = escapePsSingle((buildOptions.githubUpdateRepo || '').trim());

  return toWindowsPs1(`# =====================================================================
#  ServiceUSB Studio PRO — Windows GUI (WPF Bento Cockpit + Mica Aurora)
#  Запускать через Start-GUI.bat или скомпилированный ServiceUSB-Builder.exe
# =====================================================================

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$CurrentExePath = ''
try { $CurrentExePath = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName } catch {}
$IsExeMode = ($CurrentExePath -match '\\.exe$') -and (-not ($CurrentExePath -match '(powershell|pwsh)\\.exe$'))

$Here = if ($PSScriptRoot) {
    $PSScriptRoot
} elseif ($MyInvocation.MyCommand.Path) {
    Split-Path -Parent $MyInvocation.MyCommand.Path
} elseif ($IsExeMode -and $CurrentExePath) {
    Split-Path -Parent $CurrentExePath
} else {
    [System.AppDomain]::CurrentDomain.BaseDirectory.TrimEnd('\\')
}
if ([string]::IsNullOrWhiteSpace($Here)) {
    $Here = (Get-Location).Path
}

Get-ChildItem $Here -Recurse -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class WinConsoleHelper {
    [DllImport("kernel32.dll")]
    public static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    [DllImport("dwmapi.dll")]
    public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    public static extern int SetCurrentProcessExplicitAppUserModelID(string AppID);
}
"@ -ErrorAction SilentlyContinue

try { [WinConsoleHelper]::SetCurrentProcessExplicitAppUserModelID('ServiceUSB.Studio.PRO') | Out-Null } catch {}

try {
    Add-Type -AssemblyName PresentationFramework
    Add-Type -AssemblyName PresentationCore
    Add-Type -AssemblyName WindowsBase
    Add-Type -AssemblyName System.Windows.Forms

    $CfgPath            = Join-Path $Here 'tools.json'
    $ScriptPath         = Join-Path $Here 'Build-ServiceUSB.ps1'
    $SessionPath        = Join-Path $Here 'last-session.json'
    $StatusPath         = Join-Path $Here 'live-status.json'
    $BuildLogPath       = Join-Path $Here 'build.log'
    $GuiLogPath         = Join-Path $Here 'gui.log'
    $PauseFlagPath      = Join-Path $Here 'pause.flag'
    $CancelFlagPath     = Join-Path $Here 'cancel.flag'
    $VersionMarkerPath  = Join-Path $Here '.version'
    $EmbeddedMarkerPath = Join-Path $Here '.embedded_build'
    $HandbookPath       = Join-Path $Here 'Справочник сервисника.html'

    [xml]$XAML = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="ServiceUSB Studio PRO — Сборщик флешки сервисника"
        Height="780" Width="1180" MinHeight="680" MinWidth="980"
        WindowStartupLocation="CenterScreen"
        Opacity="0"
        Foreground="#F8FAFC" FontFamily="Segoe UI">
    <Window.Triggers>
        <EventTrigger RoutedEvent="Window.Loaded">
            <BeginStoryboard>
                <Storyboard>
                    <DoubleAnimation Storyboard.TargetProperty="Opacity" From="0" To="1" Duration="0:0:0.32">
                        <DoubleAnimation.EasingFunction>
                            <CubicEase EasingMode="EaseOut"/>
                        </DoubleAnimation.EasingFunction>
                    </DoubleAnimation>
                    <DoubleAnimation Storyboard.TargetName="OrbBlue" Storyboard.TargetProperty="Opacity" From="0.58" To="1" Duration="0:0:4.5" AutoReverse="True" RepeatBehavior="Forever"/>
                    <DoubleAnimation Storyboard.TargetName="OrbCyan" Storyboard.TargetProperty="Opacity" From="0.52" To="1" Duration="0:0:5.5" BeginTime="0:0:1.2" AutoReverse="True" RepeatBehavior="Forever"/>
                    <DoubleAnimation Storyboard.TargetName="OrbTeal" Storyboard.TargetProperty="Opacity" From="0.58" To="1" Duration="0:0:6.2" BeginTime="0:0:2.1" AutoReverse="True" RepeatBehavior="Forever"/>
                </Storyboard>
            </BeginStoryboard>
        </EventTrigger>
    </Window.Triggers>
    <Window.Background>
        <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
            <GradientStop Color="#060B18" Offset="0"/>
            <GradientStop Color="#0B1733" Offset="0.52"/>
            <GradientStop Color="#09233B" Offset="1"/>
        </LinearGradientBrush>
    </Window.Background>
    <Window.Resources>
        <Style x:Key="TactileBtn" TargetType="Button">
            <Setter Property="Foreground" Value="#F1F5F9"/>
            <Setter Property="Background" Value="#BA172745"/>
            <Setter Property="BorderBrush" Value="#3D5988"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="15,8"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd"
                                Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}"
                                CornerRadius="17"
                                RenderTransformOrigin="0.5,0.5"
                                Padding="{TemplateBinding Padding}">
                            <Border.RenderTransform>
                                <ScaleTransform x:Name="BdScale" ScaleX="1" ScaleY="1"/>
                            </Border.RenderTransform>
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#D8243A64"/>
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#60A5FA"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.86"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.42"/>
                            </Trigger>
                            <EventTrigger RoutedEvent="UIElement.MouseEnter">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1.02" Duration="0:0:0.12"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1.02" Duration="0:0:0.12"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.MouseLeave">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1" Duration="0:0:0.14"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1" Duration="0:0:0.14"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.PreviewMouseLeftButtonDown">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="0.97" Duration="0:0:0.07"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="0.97" Duration="0:0:0.07"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.PreviewMouseLeftButtonUp">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1.02" Duration="0:0:0.09"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1.02" Duration="0:0:0.09"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="PrimaryBtn" TargetType="Button" BasedOn="{StaticResource TactileBtn}">
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="BorderBrush" Value="#7DD3FC"/>
            <Setter Property="Background">
                <Setter.Value>
                    <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                        <GradientStop Color="#38BDF8" Offset="0"/>
                        <GradientStop Color="#2563EB" Offset="1"/>
                    </LinearGradientBrush>
                </Setter.Value>
            </Setter>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd"
                                Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="1"
                                CornerRadius="18"
                                RenderTransformOrigin="0.5,0.5"
                                Padding="{TemplateBinding Padding}">
                            <Border.RenderTransform>
                                <ScaleTransform x:Name="BdScale" ScaleX="1" ScaleY="1"/>
                            </Border.RenderTransform>
                            <Border.Effect>
                                <DropShadowEffect Color="#38BDF8" BlurRadius="16" ShadowDepth="0" Opacity="0.42"/>
                            </Border.Effect>
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#BAE6FD"/>
                                <Setter TargetName="Bd" Property="Opacity" Value="0.95"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.84"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.45"/>
                            </Trigger>
                            <EventTrigger RoutedEvent="UIElement.MouseEnter">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1.025" Duration="0:0:0.12"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1.025" Duration="0:0:0.12"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.MouseLeave">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1" Duration="0:0:0.14"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1" Duration="0:0:0.14"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.PreviewMouseLeftButtonDown">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="0.97" Duration="0:0:0.07"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="0.97" Duration="0:0:0.07"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.PreviewMouseLeftButtonUp">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1.025" Duration="0:0:0.09"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1.025" Duration="0:0:0.09"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="AmberBtn" TargetType="Button" BasedOn="{StaticResource TactileBtn}">
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="BorderBrush" Value="#FCD34D"/>
            <Setter Property="Background">
                <Setter.Value>
                    <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                        <GradientStop Color="#F59E0B" Offset="0"/>
                        <GradientStop Color="#D97706" Offset="1"/>
                    </LinearGradientBrush>
                </Setter.Value>
            </Setter>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd"
                                Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="1"
                                CornerRadius="18"
                                RenderTransformOrigin="0.5,0.5"
                                Padding="{TemplateBinding Padding}">
                            <Border.RenderTransform>
                                <ScaleTransform x:Name="BdScale" ScaleX="1" ScaleY="1"/>
                            </Border.RenderTransform>
                            <Border.Effect>
                                <DropShadowEffect Color="#F59E0B" BlurRadius="14" ShadowDepth="0" Opacity="0.35"/>
                            </Border.Effect>
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#FDE68A"/>
                                <Setter TargetName="Bd" Property="Opacity" Value="0.95"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.84"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.45"/>
                            </Trigger>
                            <EventTrigger RoutedEvent="UIElement.MouseEnter">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1.025" Duration="0:0:0.12"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1.025" Duration="0:0:0.12"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.MouseLeave">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1" Duration="0:0:0.14"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1" Duration="0:0:0.14"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.PreviewMouseLeftButtonDown">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="0.97" Duration="0:0:0.07"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="0.97" Duration="0:0:0.07"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.PreviewMouseLeftButtonUp">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1.025" Duration="0:0:0.09"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1.025" Duration="0:0:0.09"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="DangerBtn" TargetType="Button" BasedOn="{StaticResource TactileBtn}">
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="BorderBrush" Value="#FCA5A5"/>
            <Setter Property="Background">
                <Setter.Value>
                    <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                        <GradientStop Color="#EF4444" Offset="0"/>
                        <GradientStop Color="#B91C1C" Offset="1"/>
                    </LinearGradientBrush>
                </Setter.Value>
            </Setter>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd"
                                Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="1"
                                CornerRadius="18"
                                RenderTransformOrigin="0.5,0.5"
                                Padding="{TemplateBinding Padding}">
                            <Border.RenderTransform>
                                <ScaleTransform x:Name="BdScale" ScaleX="1" ScaleY="1"/>
                            </Border.RenderTransform>
                            <Border.Effect>
                                <DropShadowEffect Color="#EF4444" BlurRadius="14" ShadowDepth="0" Opacity="0.32"/>
                            </Border.Effect>
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#FECACA"/>
                                <Setter TargetName="Bd" Property="Opacity" Value="0.95"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.84"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.38"/>
                            </Trigger>
                            <EventTrigger RoutedEvent="UIElement.MouseEnter">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1.025" Duration="0:0:0.12"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1.025" Duration="0:0:0.12"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.MouseLeave">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1" Duration="0:0:0.14"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1" Duration="0:0:0.14"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.PreviewMouseLeftButtonDown">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="0.97" Duration="0:0:0.07"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="0.97" Duration="0:0:0.07"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.PreviewMouseLeftButtonUp">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleX" To="1.025" Duration="0:0:0.09"/>
                                        <DoubleAnimation Storyboard.TargetName="BdScale" Storyboard.TargetProperty="ScaleY" To="1.025" Duration="0:0:0.09"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="NavBtn" TargetType="Button">
            <Setter Property="Foreground" Value="#94A3B8"/>
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="BorderBrush" Value="Transparent"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="12,10"/>
            <Setter Property="Margin" Value="0,0,0,5"/>
            <Setter Property="HorizontalContentAlignment" Value="Left"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd"
                                Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="1"
                                CornerRadius="11"
                                Padding="{TemplateBinding Padding}">
                            <Border.RenderTransform>
                                <TranslateTransform x:Name="NavShift" X="0" Y="0"/>
                            </Border.RenderTransform>
                            <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#401E345A"/>
                                <Setter Property="Foreground" Value="#F8FAFC"/>
                            </Trigger>
                            <EventTrigger RoutedEvent="UIElement.MouseEnter">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="NavShift" Storyboard.TargetProperty="X" To="4" Duration="0:0:0.14"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                            <EventTrigger RoutedEvent="UIElement.MouseLeave">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimation Storyboard.TargetName="NavShift" Storyboard.TargetProperty="X" To="0" Duration="0:0:0.14"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="DarkCheck" TargetType="CheckBox">
            <Setter Property="Foreground" Value="#E2E8F0"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="VerticalContentAlignment" Value="Center"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="CheckBox">
                        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                            <Border x:Name="Box" Width="17" Height="17" CornerRadius="5"
                                    Background="#B8091224" BorderBrush="#476699" BorderThickness="1.2"
                                    VerticalAlignment="Center">
                                <Path x:Name="Tick" Data="M3,8.5 L6.5,12 L13.5,4.5" Stroke="#FFFFFF"
                                      StrokeThickness="2.1" StrokeStartLineCap="Round" StrokeEndLineCap="Round"
                                      Visibility="Collapsed"/>
                            </Border>
                            <ContentPresenter Margin="8,0,0,0" VerticalAlignment="Center"/>
                        </StackPanel>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsChecked" Value="True">
                                <Setter TargetName="Box" Property="Background" Value="#2563EB"/>
                                <Setter TargetName="Box" Property="BorderBrush" Value="#60A5FA"/>
                                <Setter TargetName="Tick" Property="Visibility" Value="Visible"/>
                            </Trigger>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Box" Property="BorderBrush" Value="#7DD3FC"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="ComboBoxItem">
            <Setter Property="Foreground" Value="#E2E8F0"/>
            <Setter Property="Background" Value="#0E1933"/>
            <Setter Property="Padding" Value="10,7"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBoxItem">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}" CornerRadius="6" Margin="3,1">
                            <ContentPresenter/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsHighlighted" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#1E3A6A"/>
                                <Setter Property="Foreground" Value="#FFFFFF"/>
                            </Trigger>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#254C8A"/>
                                <Setter Property="Foreground" Value="#FFFFFF"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="DarkCombo" TargetType="ComboBox">
            <Setter Property="Foreground" Value="#F1F5F9"/>
            <Setter Property="Background" Value="#C8091224"/>
            <Setter Property="BorderBrush" Value="#3D5988"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="10,7"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBox">
                        <Grid>
                            <ToggleButton x:Name="ToggleBtn" Focusable="False"
                                          IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}"
                                          ClickMode="Press">
                                <ToggleButton.Template>
                                    <ControlTemplate TargetType="ToggleButton">
                                        <Border x:Name="Bd" Background="#C8091224" BorderBrush="#3D5988" BorderThickness="1" CornerRadius="10">
                                            <Grid>
                                                <Grid.ColumnDefinitions>
                                                    <ColumnDefinition Width="*"/>
                                                    <ColumnDefinition Width="26"/>
                                                </Grid.ColumnDefinitions>
                                                <Path Grid.Column="1" Data="M0,0 L4,4 L8,0" Stroke="#94A3B8" StrokeThickness="1.6"
                                                      HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                            </Grid>
                                        </Border>
                                        <ControlTemplate.Triggers>
                                            <Trigger Property="IsMouseOver" Value="True">
                                                <Setter TargetName="Bd" Property="BorderBrush" Value="#60A5FA"/>
                                            </Trigger>
                                        </ControlTemplate.Triggers>
                                    </ControlTemplate>
                                </ToggleButton.Template>
                            </ToggleButton>
                            <ContentPresenter x:Name="ContentSite" IsHitTestVisible="False"
                                              Content="{TemplateBinding SelectionBoxItem}"
                                              ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}"
                                              Margin="11,7,28,7" VerticalAlignment="Center" HorizontalAlignment="Left"/>
                            <Popup x:Name="Popup" Placement="Bottom" IsOpen="{TemplateBinding IsDropDownOpen}"
                                   AllowsTransparency="True" Focusable="False" PopupAnimation="Fade">
                                <Border Background="#0E1933" BorderBrush="#3D5988" BorderThickness="1" CornerRadius="10"
                                        MinWidth="{TemplateBinding ActualWidth}" MaxHeight="260" Margin="0,4,0,0" Padding="2">
                                    <ScrollViewer VerticalScrollBarVisibility="Auto">
                                        <StackPanel IsItemsHost="True" KeyboardNavigation.DirectionalNavigation="Contained"/>
                                    </ScrollViewer>
                                </Border>
                            </Popup>
                        </Grid>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="GridViewColumnHeader">
            <Setter Property="Background" Value="#101D38"/>
            <Setter Property="Foreground" Value="#94A3B8"/>
            <Setter Property="BorderBrush" Value="#263B5E"/>
            <Setter Property="BorderThickness" Value="0,0,0,1"/>
            <Setter Property="Padding" Value="10,8"/>
            <Setter Property="HorizontalContentAlignment" Value="Left"/>
            <Setter Property="FontSize" Value="12"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="GridViewColumnHeader">
                        <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="Center"/>
                        </Border>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="ListViewItem">
            <Setter Property="Foreground" Value="#E2E8F0"/>
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="BorderBrush" Value="#1E3050"/>
            <Setter Property="BorderThickness" Value="0,0,0,1"/>
            <Setter Property="Padding" Value="4,6"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ListViewItem">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}" Padding="{TemplateBinding Padding}">
                            <GridViewRowPresenter VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#40223C6B"/>
                            </Trigger>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#60254D8F"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
    </Window.Resources>

    <Grid ClipToBounds="True">
        <!-- Ambient Mica Aurora Glows -->
        <Ellipse x:Name="OrbBlue" Width="640" Height="640" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="-180,-220,0,0" IsHitTestVisible="False">
            <Ellipse.Fill>
                <RadialGradientBrush>
                    <GradientStop Color="#382563EB" Offset="0"/>
                    <GradientStop Color="#002563EB" Offset="1"/>
                </RadialGradientBrush>
            </Ellipse.Fill>
        </Ellipse>
        <Ellipse x:Name="OrbCyan" Width="580" Height="580" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,-160,-160,0" IsHitTestVisible="False">
            <Ellipse.Fill>
                <RadialGradientBrush>
                    <GradientStop Color="#3006B6D4" Offset="0"/>
                    <GradientStop Color="#0006B6D4" Offset="1"/>
                </RadialGradientBrush>
            </Ellipse.Fill>
        </Ellipse>
        <Ellipse x:Name="OrbTeal" Width="700" Height="420" HorizontalAlignment="Center" VerticalAlignment="Bottom" Margin="0,0,0,-180" IsHitTestVisible="False">
            <Ellipse.Fill>
                <RadialGradientBrush>
                    <GradientStop Color="#280E7490" Offset="0"/>
                    <GradientStop Color="#000E7490" Offset="1"/>
                </RadialGradientBrush>
            </Ellipse.Fill>
        </Ellipse>

        <Grid>
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="210"/>
                <ColumnDefinition Width="*"/>
            </Grid.ColumnDefinitions>

            <!-- LEFT SIDENAV RAIL -->
            <Border Grid.Column="0" Background="#B0070E20" BorderBrush="#263B5E" BorderThickness="0,0,1,0" Padding="14,18">
                <DockPanel LastChildFill="True">
                    <StackPanel DockPanel.Dock="Top" Orientation="Horizontal" Margin="4,0,0,22">
                        <Border Width="36" Height="36" CornerRadius="10" Margin="0,0,10,0" ClipToBounds="True">
                            <Border.Background>
                                <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                                    <GradientStop Color="#0E2247" Offset="0"/>
                                    <GradientStop Color="#09152E" Offset="1"/>
                                </LinearGradientBrush>
                            </Border.Background>
                            <Image x:Name="ImgSideLogo" Stretch="Uniform" RenderOptions.BitmapScalingMode="HighQuality"/>
                        </Border>
                        <StackPanel VerticalAlignment="Center">
                            <TextBlock Text="ServiceUSB" FontSize="15" FontWeight="Bold" Foreground="#F8FAFC"/>
                            <TextBlock Text="Studio PRO" FontSize="11" Foreground="#7DD3FC"/>
                        </StackPanel>
                    </StackPanel>

                    <Border DockPanel.Dock="Bottom" Background="#90101D38" BorderBrush="#2D456E" BorderThickness="1" CornerRadius="12" Padding="12">
                        <StackPanel>
                            <TextBlock Text="Выбрано в сборку" FontSize="11" Foreground="#94A3B8"/>
                            <TextBlock x:Name="LblSideCount" Text="42 из 44" FontSize="16" FontWeight="Bold" Foreground="#F8FAFC" Margin="0,3,0,1"/>
                            <TextBlock x:Name="LblSideSize" Text="38.9 ГБ" FontSize="12.5" FontWeight="SemiBold" Foreground="#38BDF8"/>
                        </StackPanel>
                    </Border>

                    <StackPanel DockPanel.Dock="Top">
                        <Button x:Name="NavOverview" Style="{StaticResource NavBtn}" Content="Обзор · Bento"/>
                        <Button x:Name="NavCatalog" Style="{StaticResource NavBtn}" Content="Каталог программ"/>
                        <Button x:Name="NavHandbook" Style="{StaticResource NavBtn}" Content="Справочник"/>
                    </StackPanel>
                </DockPanel>
            </Border>

            <!-- MAIN CONTENT COLUMN -->
            <Grid Grid.Column="1" Margin="20,16,20,16">
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="*"/>
                    <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>

                <!-- TOP BAR -->
                <DockPanel Grid.Row="0" Margin="0,0,0,12" LastChildFill="False">
                    <StackPanel DockPanel.Dock="Left" Orientation="Horizontal" VerticalAlignment="Center">
                        <TextBlock Text="ServiceUSB Studio" FontSize="16" FontWeight="SemiBold" Foreground="#E2E8F0"/>
                        <TextBlock Text=" · " FontSize="16" Foreground="#475569"/>
                        <TextBlock x:Name="LblPageTitle" Text="Обзор" FontSize="16" FontWeight="Bold" Foreground="#38BDF8"/>
                    </StackPanel>
                    <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                        <Border Background="#90101D38" BorderBrush="#2D456E" BorderThickness="1" CornerRadius="14" Padding="12,5" Margin="0,0,8,0">
                            <TextBlock x:Name="LblHeaderMeta" Text="42 шт. · 38.9 ГБ" FontSize="12" Foreground="#CBD5E1"/>
                        </Border>
                        <Button x:Name="BtnCheckUpdate" Style="{StaticResource TactileBtn}" Content="Обновления v${appVersion}" Padding="12,6" FontSize="12" Margin="0,0,8,0"/>
                        <Button x:Name="BtnTestNotify" Style="{StaticResource TactileBtn}" Content="Тест сигнала" Padding="12,6" FontSize="12"/>
                    </StackPanel>
                </DockPanel>

                <!-- STATUS BANNERS: GITHUB UPDATE + PAUSE / RESUME -->
                <StackPanel Grid.Row="1">
                    <Border x:Name="BrdUpdate" Visibility="Collapsed" Background="#CC0C2847" BorderBrush="#38BDF8" BorderThickness="1" CornerRadius="14" Padding="14,10" Margin="0,0,0,12">
                        <Border.RenderTransform>
                            <TranslateTransform Y="0"/>
                        </Border.RenderTransform>
                        <DockPanel LastChildFill="False">
                            <StackPanel DockPanel.Dock="Left" VerticalAlignment="Center">
                                <TextBlock x:Name="LblUpdateTitle" Text="Доступна новая версия на GitHub" FontSize="13" FontWeight="Bold" Foreground="#BAE6FD"/>
                                <TextBlock x:Name="LblUpdateInfo" Text="Обновление скачается автоматически с сохранением вашего tools.json" FontSize="12" Foreground="#E0F2FE" Margin="0,2,0,0"/>
                            </StackPanel>
                            <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                                <Button x:Name="BtnDismissUpdate" Style="{StaticResource TactileBtn}" Content="Позже" Padding="12,6" Margin="0,0,8,0"/>
                                <Button x:Name="BtnApplyUpdate" Style="{StaticResource PrimaryBtn}" Content="Обновить с GitHub" Padding="14,6"/>
                            </StackPanel>
                        </DockPanel>
                    </Border>

                    <Border x:Name="BrdResume" Visibility="Collapsed" Background="#CC3B1A06" BorderBrush="#F59E0B" BorderThickness="1" CornerRadius="14" Padding="14,10" Margin="0,0,0,12">
                        <Border.RenderTransform>
                            <TranslateTransform Y="0"/>
                        </Border.RenderTransform>
                        <DockPanel LastChildFill="False">
                            <StackPanel DockPanel.Dock="Left" VerticalAlignment="Center">
                                <TextBlock Text="Найдена приостановленная сборка" FontSize="13" FontWeight="Bold" Foreground="#FDE68A"/>
                                <TextBlock x:Name="LblResumeInfo" Text="Готово к продолжению с сохранённых .part/.aria2 файлов" FontSize="12" Foreground="#FEF3C7" Margin="0,2,0,0"/>
                            </StackPanel>
                            <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                                <Button x:Name="BtnDiscardSession" Style="{StaticResource TactileBtn}" Content="Сбросить" Padding="12,6" Margin="0,0,8,0"/>
                                <Button x:Name="BtnResumeSession" Style="{StaticResource AmberBtn}" Content="Продолжить с места паузы" Padding="14,6"/>
                            </StackPanel>
                        </DockPanel>
                    </Border>
                </StackPanel>

                <!-- PAGE 1: BENTO COCKPIT -->
                <Grid x:Name="PnlOverview" Grid.Row="2" Visibility="Visible">
                    <Grid.RenderTransform>
                        <TranslateTransform Y="0"/>
                    </Grid.RenderTransform>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="1.18*"/>
                        <RowDefinition Height="1*"/>
                    </Grid.RowDefinitions>

                    <!-- ROW 1: 3 BENTO CARDS -->
                    <Grid Grid.Row="0" Margin="0,0,0,12">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="1.28*"/>
                            <ColumnDefinition Width="1*"/>
                            <ColumnDefinition Width="1.08*"/>
                        </Grid.ColumnDefinitions>

                        <!-- CARD 1: HERO READINESS + TARGET -->
                        <Border Grid.Column="0" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="16" Margin="0,0,12,0">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                </Grid.RowDefinitions>
                                <DockPanel Grid.Row="0" LastChildFill="False">
                                    <TextBlock DockPanel.Dock="Left" Text="Сборка флешки сервисника PRO" FontSize="12.5" FontWeight="SemiBold" Foreground="#94A3B8"/>
                                    <TextBlock DockPanel.Dock="Right" x:Name="LblHeroSize" Text="38.9 ГБ" FontSize="12.5" FontWeight="Bold" Foreground="#38BDF8"/>
                                </DockPanel>
                                <StackPanel Grid.Row="1" Orientation="Horizontal" Margin="0,6,0,6">
                                    <TextBlock x:Name="LblHeroPct" Text="61%" FontSize="36" FontWeight="Bold" Foreground="#F8FAFC" VerticalAlignment="Center"/>
                                    <StackPanel VerticalAlignment="Center" Margin="14,0,0,0">
                                        <TextBlock x:Name="LblHeroModules" Text="Активно 42 из 44 модулей" FontSize="12.5" FontWeight="SemiBold" Foreground="#E2E8F0"/>
                                        <TextBlock Text="Рекомендуемая флешка: от 64 ГБ" FontSize="11" Foreground="#94A3B8" Margin="0,2,0,0"/>
                                    </StackPanel>
                                </StackPanel>
                                <ProgressBar x:Name="PrgCapacity" Grid.Row="2" Height="6" Minimum="0" Maximum="100" Value="61" Background="#B8081022" Foreground="#38BDF8" BorderThickness="0" Margin="0,0,0,12"/>
                                <Grid Grid.Row="3" VerticalAlignment="Bottom">
                                    <Grid.RowDefinitions>
                                        <RowDefinition Height="Auto"/>
                                        <RowDefinition Height="Auto"/>
                                    </Grid.RowDefinitions>
                                    <ComboBox x:Name="CmbMode" Grid.Row="0" Style="{StaticResource DarkCombo}" SelectedIndex="${selectedIndex}" Margin="0,0,0,8">
                                        <ComboBoxItem Content="1 — Новая флешка (Ventoy + программы)" Tag="1"/>
                                        <ComboBoxItem Content="2 — Обновить программы на флешке с Ventoy" Tag="2"/>
                                        <ComboBoxItem Content="3 — Обновить только Ventoy" Tag="3"/>
                                        <ComboBoxItem Content="4 — Скачать в папку на ПК" Tag="4"/>
                                    </ComboBox>
                                    <Grid Grid.Row="1">
                                        <Grid.ColumnDefinitions>
                                            <ColumnDefinition Width="*"/>
                                            <ColumnDefinition Width="Auto"/>
                                            <ColumnDefinition Width="Auto"/>
                                        </Grid.ColumnDefinitions>
                                        <TextBox x:Name="TxtTarget" Grid.Column="0" Text="${defaultTarget}" Padding="10,7" Background="#C8081022" Foreground="#F8FAFC" BorderBrush="#3D5988" Margin="0,0,6,0"/>
                                        <Button x:Name="BtnRefreshDisks" Grid.Column="1" Style="{StaticResource TactileBtn}" Content="USB" Padding="11,6" FontSize="11.5" Margin="0,0,6,0"/>
                                        <Button x:Name="BtnBrowseFolder" Grid.Column="2" Style="{StaticResource TactileBtn}" Content="Папка..." Padding="11,6" FontSize="11.5"/>
                                    </Grid>
                                    <TextBlock x:Name="LblTargetTitle" Visibility="Collapsed" Text="Цель"/>
                                </Grid>
                            </Grid>
                        </Border>

                        <!-- CARD 2: WINDOWS 11 / 10 ISO & WINPE -->
                        <Border Grid.Column="1" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="16" Margin="0,0,12,0">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                </Grid.RowDefinitions>
                                <DockPanel Grid.Row="0" LastChildFill="False">
                                    <TextBlock DockPanel.Dock="Left" Text="Windows 11/10 ISO" FontSize="14.5" FontWeight="Bold" Foreground="#F8FAFC"/>
                                    <TextBlock DockPanel.Dock="Right" Text="Fido + aria2c" FontSize="11" FontWeight="SemiBold" Foreground="#38BDF8" VerticalAlignment="Center"/>
                                </DockPanel>
                                <TextBlock Grid.Row="1" Text="Прямая автозагрузка образов и WinPE" FontSize="11.5" Foreground="#94A3B8" Margin="0,2,0,10"/>
                                <StackPanel Grid.Row="2" VerticalAlignment="Center">
                                    <Border Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="10" Padding="10,8" Margin="0,0,0,7">
                                        <DockPanel>
                                            <TextBlock DockPanel.Dock="Right" Text="5.7 ГБ" FontSize="11.5" Foreground="#94A3B8" VerticalAlignment="Center"/>
                                            <CheckBox x:Name="ChkWin11" Style="{StaticResource DarkCheck}" Content="Windows 11" FontSize="12.5" FontWeight="SemiBold"/>
                                        </DockPanel>
                                    </Border>
                                    <Border Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="10" Padding="10,8" Margin="0,0,0,7">
                                        <DockPanel>
                                            <TextBlock DockPanel.Dock="Right" Text="5.0 ГБ" FontSize="11.5" Foreground="#94A3B8" VerticalAlignment="Center"/>
                                            <CheckBox x:Name="ChkWin10" Style="{StaticResource DarkCheck}" Content="Windows 10" FontSize="12.5" FontWeight="SemiBold"/>
                                        </DockPanel>
                                    </Border>
                                    <Border Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="10" Padding="10,8" Margin="0,0,0,7">
                                        <DockPanel>
                                            <TextBlock DockPanel.Dock="Right" Text="4.3 ГБ" FontSize="11.5" Foreground="#94A3B8" VerticalAlignment="Center"/>
                                            <CheckBox x:Name="ChkStrelec" Style="{StaticResource DarkCheck}" Content="Sergei Strelec WinPE" FontSize="12.5" FontWeight="SemiBold"/>
                                        </DockPanel>
                                    </Border>
                                    <Border Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="10" Padding="10,8">
                                        <DockPanel>
                                            <TextBlock DockPanel.Dock="Right" Text="3.1 ГБ" FontSize="11.5" Foreground="#94A3B8" VerticalAlignment="Center"/>
                                            <CheckBox x:Name="ChkHirens" Style="{StaticResource DarkCheck}" Content="Hiren's BootCD PE" FontSize="12.5" FontWeight="SemiBold"/>
                                        </DockPanel>
                                    </Border>
                                </StackPanel>
                            </Grid>
                        </Border>

                        <!-- CARD 3: OFFICE 2021 / 2024 OFFLINE -->
                        <Border Grid.Column="2" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="16">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                    <RowDefinition Height="Auto"/>
                                </Grid.RowDefinitions>
                                <DockPanel Grid.Row="0" LastChildFill="False">
                                    <TextBlock DockPanel.Dock="Left" Text="Office 2021 / 2024 Офлайн" FontSize="14.5" FontWeight="Bold" Foreground="#F8FAFC"/>
                                    <TextBlock DockPanel.Dock="Right" Text="ODT x64" FontSize="11" FontWeight="SemiBold" Foreground="#FBBF24" VerticalAlignment="Center"/>
                                </DockPanel>
                                <TextBlock Grid.Row="1" Text="Полный автономный кэш + Установить_Офлайн.cmd" FontSize="11.5" Foreground="#94A3B8" Margin="0,2,0,12"/>
                                <StackPanel Grid.Row="2" VerticalAlignment="Center">
                                    <Border Background="#502D1A08" BorderBrush="#92400E" BorderThickness="1" CornerRadius="12" Padding="12,11" Margin="0,0,0,10">
                                        <DockPanel>
                                            <TextBlock DockPanel.Dock="Right" Text="2.9 ГБ" FontSize="12" FontWeight="Bold" Foreground="#FDE68A" VerticalAlignment="Center"/>
                                            <StackPanel>
                                                <CheckBox x:Name="ChkOffice2021" Style="{StaticResource DarkCheck}" Content="Office 2021 LTSC (Офлайн)" FontSize="12.5" FontWeight="Bold"/>
                                                <TextBlock Text="ProPlus2021Volume · ru-ru" FontSize="11" Foreground="#94A3B8" Margin="25,3,0,0"/>
                                            </StackPanel>
                                        </DockPanel>
                                    </Border>
                                    <Border Background="#502D1A08" BorderBrush="#92400E" BorderThickness="1" CornerRadius="12" Padding="12,11">
                                        <DockPanel>
                                            <TextBlock DockPanel.Dock="Right" Text="3.1 ГБ" FontSize="12" FontWeight="Bold" Foreground="#FDE68A" VerticalAlignment="Center"/>
                                            <StackPanel>
                                                <CheckBox x:Name="ChkOffice2024" Style="{StaticResource DarkCheck}" Content="Office 2024 LTSC (Офлайн)" FontSize="12.5" FontWeight="Bold"/>
                                                <TextBlock Text="ProPlus2024Volume · ru-ru" FontSize="11" Foreground="#94A3B8" Margin="25,3,0,0"/>
                                            </StackPanel>
                                        </DockPanel>
                                    </Border>
                                </StackPanel>
                                <TextBlock Grid.Row="3" Text="Word, Excel, PowerPoint, Outlook без сети у клиента." FontSize="11" Foreground="#94A3B8" Margin="0,10,0,0"/>
                            </Grid>
                        </Border>
                    </Grid>

                    <!-- ROW 2: 3 BENTO CARDS -->
                    <Grid Grid.Row="1">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="1*"/>
                            <ColumnDefinition Width="1*"/>
                            <ColumnDefinition Width="1*"/>
                        </Grid.ColumnDefinitions>

                        <!-- CARD 4: SDI / SDIO DRIVERPACKS -->
                        <Border Grid.Column="0" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="16" Margin="0,0,12,0">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                    <RowDefinition Height="Auto"/>
                                </Grid.RowDefinitions>
                                <DockPanel Grid.Row="0" LastChildFill="False">
                                    <TextBlock DockPanel.Dock="Left" Text="Драйверпаки SDI / SDIO" FontSize="14.5" FontWeight="Bold" Foreground="#F8FAFC"/>
                                    <TextBlock x:Name="LblDriverSize" DockPanel.Dock="Right" Text="+4.5 ГБ" FontSize="12" FontWeight="Bold" Foreground="#38BDF8" VerticalAlignment="Center"/>
                                </DockPanel>
                                <TextBlock Grid.Row="1" Text="Автоподкачка без ручных кликов в окне" FontSize="11.5" Foreground="#94A3B8" Margin="0,2,0,12"/>
                                <StackPanel Grid.Row="2" VerticalAlignment="Center">
                                    <TextBlock Text="Режим автоподкачки" FontSize="11" Foreground="#94A3B8" Margin="0,0,0,6"/>
                                    <ComboBox x:Name="CmbDriverPreset" Style="{StaticResource DarkCombo}">
                                        <ComboBoxItem Content="Сеть и базовый минимум (~4.5 ГБ)" Tag="network_essential"/>
                                        <ComboBoxItem Content="Выбранные категории" Tag="custom"/>
                                        <ComboBoxItem Content="Только для текущего ПК" Tag="missing_this_pc"/>
                                        <ComboBoxItem Content="Только индексы (~120 МБ)" Tag="indexes_only"/>
                                        <ComboBoxItem Content="Полный офлайн-пак (~42 ГБ)" Tag="full"/>
                                        <ComboBoxItem Content="Без паков (только оболочка)" Tag="none"/>
                                    </ComboBox>
                                </StackPanel>
                                <DockPanel Grid.Row="3" Margin="0,10,0,0" LastChildFill="False">
                                    <TextBlock x:Name="LblDriverEngine" DockPanel.Dock="Left" Text="Движок: SDIO" FontSize="11.5" Foreground="#94A3B8" VerticalAlignment="Center"/>
                                    <Button x:Name="BtnGoCatalog" DockPanel.Dock="Right" Style="{StaticResource TactileBtn}" Content="Каталог (44)" Padding="12,5" FontSize="11.5"/>
                                </DockPanel>
                            </Grid>
                        </Border>

                        <!-- CARD 5: HANDBOOK + NOTIFICATIONS -->
                        <Border Grid.Column="1" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="16" Margin="0,0,12,0">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                    <RowDefinition Height="Auto"/>
                                </Grid.RowDefinitions>
                                <TextBlock Grid.Row="0" Text="Справочник и уведомления" FontSize="14.5" FontWeight="Bold" Foreground="#F8FAFC"/>
                                <TextBlock Grid.Row="1" Text="Офлайн-база ремонта и оповещения о готовности" FontSize="11.5" Foreground="#94A3B8" Margin="0,2,0,10"/>
                                <StackPanel Grid.Row="2" VerticalAlignment="Center">
                                    <Button x:Name="BtnHandbookCard" Style="{StaticResource TactileBtn}" HorizontalContentAlignment="Left" Padding="12,9" Margin="0,0,0,9">
                                        <StackPanel>
                                            <TextBlock Text="Справочник сервисника.html →" FontSize="12.5" FontWeight="Bold" Foreground="#7DD3FC"/>
                                            <TextBlock Text="BSOD, SMART, перегрев, вирусы, Office" FontSize="11" Foreground="#94A3B8" Margin="0,1,0,0"/>
                                        </StackPanel>
                                    </Button>
                                    <Border Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="10" Padding="10,8">
                                        <StackPanel>
                                            <CheckBox x:Name="ChkNotifyToast" Style="{StaticResource DarkCheck}" Content="Windows Toast при завершении" FontSize="12" Margin="0,0,0,6"/>
                                            <CheckBox x:Name="ChkNotifySound" Style="{StaticResource DarkCheck}" Content="Звуковой сигнал готовности" FontSize="12"/>
                                        </StackPanel>
                                    </Border>
                                </StackPanel>
                                <TextBlock x:Name="LblNotifyChannels" Grid.Row="3" Text="Каналы: Toast + Звук" FontSize="11" Foreground="#94A3B8" Margin="0,8,0,0"/>
                            </Grid>
                        </Border>

                        <!-- CARD 6: LIVE BUILD PROGRESS + STAGE PIPELINE + STREAM LOG -->
                        <Border Grid.Column="2" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="14">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                </Grid.RowDefinitions>
                                <DockPanel Grid.Row="0" LastChildFill="False">
                                    <TextBlock DockPanel.Dock="Left" Text="Поток сборки и докачка" FontSize="14.5" FontWeight="Bold" Foreground="#F8FAFC" VerticalAlignment="Center"/>
                                    <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
                                        <Button x:Name="BtnOpenLog" Style="{StaticResource TactileBtn}" Content="Открыть лог" Padding="10,4" FontSize="11" Margin="0,0,8,0"/>
                                        <TextBlock x:Name="LblProgressPct" Text="0%" FontSize="14" FontWeight="Bold" Foreground="#38BDF8" VerticalAlignment="Center"/>
                                    </StackPanel>
                                </DockPanel>
                                <StackPanel Grid.Row="1" Margin="0,7,0,0">
                                    <ProgressBar x:Name="PrgBuild" Height="7" Minimum="0" Maximum="100" Value="0" Background="#B8081022" Foreground="#38BDF8" BorderThickness="0" Margin="0,0,0,7"/>

                                    <!-- Animated Download Stage Strip -->
                                    <Grid Margin="0,0,0,7">
                                        <Grid.ColumnDefinitions>
                                            <ColumnDefinition Width="*"/>
                                            <ColumnDefinition Width="*"/>
                                            <ColumnDefinition Width="*"/>
                                            <ColumnDefinition Width="*"/>
                                        </Grid.ColumnDefinitions>
                                        <Border x:Name="StgPrepare" Grid.Column="0" Background="#700B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="7" Padding="4,3" Margin="0,0,4,0">
                                            <TextBlock x:Name="TxtStgPrepare" Text="1. Поиск" FontSize="10" FontWeight="SemiBold" Foreground="#94A3B8" HorizontalAlignment="Center"/>
                                        </Border>
                                        <Border x:Name="StgDownload" Grid.Column="1" Background="#700B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="7" Padding="4,3" Margin="0,0,4,0">
                                            <TextBlock x:Name="TxtStgDownload" Text="2. Скачка" FontSize="10" FontWeight="SemiBold" Foreground="#94A3B8" HorizontalAlignment="Center"/>
                                        </Border>
                                        <Border x:Name="StgExtract" Grid.Column="2" Background="#700B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="7" Padding="4,3" Margin="0,0,4,0">
                                            <TextBlock x:Name="TxtStgExtract" Text="3. Установка" FontSize="10" FontWeight="SemiBold" Foreground="#94A3B8" HorizontalAlignment="Center"/>
                                        </Border>
                                        <Border x:Name="StgDone" Grid.Column="3" Background="#700B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="7" Padding="4,3">
                                            <TextBlock x:Name="TxtStgDone" Text="4. Готово" FontSize="10" FontWeight="SemiBold" Foreground="#94A3B8" HorizontalAlignment="Center"/>
                                        </Border>
                                    </Grid>

                                    <!-- Current App / ISO Live Box -->
                                    <Border x:Name="BrdCurrentOp" Background="#9E0B162C" BorderBrush="#2D4A78" BorderThickness="1" CornerRadius="10" Padding="9,7" Margin="0,0,0,6">
                                        <StackPanel>
                                            <DockPanel LastChildFill="True">
                                                <Ellipse x:Name="ElpStagePulse" DockPanel.Dock="Left" Width="8" Height="8" Fill="#38BDF8" Margin="0,0,7,0" VerticalAlignment="Center" Opacity="0.45"/>
                                                <TextBlock x:Name="LblItemPct" DockPanel.Dock="Right" Text="0%" FontSize="11" FontWeight="Bold" Foreground="#7DD3FC" Margin="6,0,0,0" VerticalAlignment="Center"/>
                                                <TextBlock x:Name="LblCurrentApp" Text="Текущий модуль: ожидание" FontSize="11.5" FontWeight="SemiBold" Foreground="#F8FAFC" TextTrimming="CharacterEllipsis" VerticalAlignment="Center"/>
                                            </DockPanel>
                                            <Grid Margin="0,5,0,5" Height="6" ClipToBounds="True">
                                                <ProgressBar x:Name="PrgItem" Height="6" Minimum="0" Maximum="100" Value="0" Background="#B8060D1D" Foreground="#22D3EE" BorderThickness="0"/>
                                                <Border x:Name="RectSweep" Width="76" Height="6" HorizontalAlignment="Left" Visibility="Collapsed" IsHitTestVisible="False">
                                                    <Border.RenderTransform>
                                                        <TranslateTransform x:Name="SweepShift" X="-80"/>
                                                    </Border.RenderTransform>
                                                    <Border.Background>
                                                        <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                                                            <GradientStop Color="#00FFFFFF" Offset="0"/>
                                                            <GradientStop Color="#88E0F2FE" Offset="0.5"/>
                                                            <GradientStop Color="#00FFFFFF" Offset="1"/>
                                                        </LinearGradientBrush>
                                                    </Border.Background>
                                                </Border>
                                            </Grid>
                                            <TextBlock x:Name="LblCurrentStats" Text="Нажмите «Запустить сборку»" FontSize="10.5" Foreground="#7DD3FC" TextTrimming="CharacterEllipsis"/>
                                            <TextBlock x:Name="LblProgressTask" Text="При паузе все .part/.aria2 файлы сохраняются." FontSize="10.5" Foreground="#94A3B8" TextTrimming="CharacterEllipsis" Margin="0,2,0,0"/>
                                        </StackPanel>
                                    </Border>

                                    <!-- Error Alert Banner -->
                                    <Border x:Name="BrdBuildError" Visibility="Collapsed" Background="#90450A0A" BorderBrush="#EF4444" BorderThickness="1" CornerRadius="8" Padding="8,5" Margin="0,0,0,5">
                                        <TextBlock x:Name="LblBuildError" Text="" FontSize="10.5" Foreground="#FECACA" TextWrapping="Wrap" MaxHeight="34"/>
                                    </Border>
                                </StackPanel>
                                <TextBox x:Name="TxtBuildLog" Grid.Row="2" Margin="0,2,0,0" MinHeight="75" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" FontFamily="Consolas" FontSize="10.5" Background="#C8081022" Foreground="#CBD5E1" BorderBrush="#283F66" Padding="8"/>
                            </Grid>
                        </Border>
                    </Grid>
                </Grid>

                <!-- PAGE 2: FULL TOOL CATALOG -->
                <Border x:Name="PnlCatalog" Grid.Row="2" Visibility="Collapsed" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="16">
                    <Border.RenderTransform>
                        <TranslateTransform Y="0"/>
                    </Border.RenderTransform>
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                        </Grid.RowDefinitions>
                        <DockPanel Grid.Row="0" Margin="0,0,0,12" LastChildFill="False">
                            <StackPanel DockPanel.Dock="Left" Orientation="Horizontal" VerticalAlignment="Center">
                                <TextBlock Text="Каталог программ (tools.json)" FontSize="15" FontWeight="Bold" Foreground="#F8FAFC" VerticalAlignment="Center" Margin="0,0,14,0"/>
                                <TextBox x:Name="TxtSearch" Width="250" Padding="10,6" Background="#C8081022" Foreground="#F8FAFC" BorderBrush="#3D5988" Margin="0,0,10,0"/>
                                <CheckBox x:Name="ChkOnlyEnabled" Style="{StaticResource DarkCheck}" Content="Только включённые" FontSize="12"/>
                            </StackPanel>
                            <TextBlock DockPanel.Dock="Right" Text="Все изменения сохраняются при нажатии «Сохранить» или «Запустить сборку»" FontSize="11.5" Foreground="#94A3B8" VerticalAlignment="Center"/>
                        </DockPanel>
                        <ListView x:Name="LstTools" Grid.Row="1" Background="#B8081022" Foreground="#E2E8F0" BorderBrush="#2D456E" BorderThickness="1">
                            <ListView.View>
                                <GridView>
                                    <GridViewColumn Header="Вкл" Width="54">
                                        <GridViewColumn.CellTemplate>
                                            <DataTemplate>
                                                <CheckBox Style="{StaticResource DarkCheck}" IsChecked="{Binding enabled, Mode=TwoWay}"/>
                                            </DataTemplate>
                                        </GridViewColumn.CellTemplate>
                                    </GridViewColumn>
                                    <GridViewColumn Header="Название" Width="320" DisplayMemberBinding="{Binding name}"/>
                                    <GridViewColumn Header="Движок" Width="115" DisplayMemberBinding="{Binding type}"/>
                                    <GridViewColumn Header="Папка назначения" Width="320" DisplayMemberBinding="{Binding folder}"/>
                                </GridView>
                            </ListView.View>
                        </ListView>
                    </Grid>
                </Border>

                <!-- PAGE 3: BUILT-IN HANDBOOK PREVIEW -->
                <Border x:Name="PnlHandbook" Grid.Row="2" Visibility="Collapsed" Background="#B8101C36" BorderBrush="#385684" BorderThickness="1" CornerRadius="16" Padding="18">
                    <Border.RenderTransform>
                        <TranslateTransform Y="0"/>
                    </Border.RenderTransform>
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                        </Grid.RowDefinitions>
                        <DockPanel Grid.Row="0" Margin="0,0,0,14" LastChildFill="False">
                            <StackPanel DockPanel.Dock="Left">
                                <TextBlock Text="Справочник сервисника — диагностика и ремонт ПК" FontSize="17" FontWeight="Bold" Foreground="#F8FAFC"/>
                                <TextBlock Text="Автономное приложение «Справочник сервисника.html» автоматически копируется в корень флешки и работает без интернета." FontSize="12" Foreground="#94A3B8" Margin="0,2,0,0"/>
                            </StackPanel>
                            <Button x:Name="BtnOpenHandbookFull" DockPanel.Dock="Right" Style="{StaticResource PrimaryBtn}" Content="Открыть полный справочник" Padding="18,9"/>
                        </DockPanel>
                        <Grid Grid.Row="1">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>
                            <Grid.RowDefinitions>
                                <RowDefinition Height="*"/>
                                <RowDefinition Height="*"/>
                            </Grid.RowDefinitions>
                            <Border Grid.Row="0" Grid.Column="0" Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="12" Padding="14" Margin="0,0,10,10">
                                <StackPanel>
                                    <TextBlock Text="1. Синие экраны (BSOD) и сбои" FontSize="14" FontWeight="Bold" Foreground="#7DD3FC"/>
                                    <TextBlock Text="BlueScreenView / WhoCrashed -> дамп памяти -> проверка ОЗУ в Memtest86+ (ISO\\Memory) -> стресс-тест CPU/БП в OCCT + HWiNFO64." FontSize="12" Foreground="#CBD5E1" TextWrapping="Wrap" Margin="0,6,0,0"/>
                                </StackPanel>
                            </Border>
                            <Border Grid.Row="0" Grid.Column="1" Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="12" Padding="14" Margin="0,0,0,10">
                                <StackPanel>
                                    <TextBlock Text="2. Диски, SMART и восстановление" FontSize="14" FontWeight="Bold" Foreground="#7DD3FC"/>
                                    <TextBlock Text="CrystalDiskInfo (переназначенные сектора, температура) -> Victoria / DMDE -> клонирование проблемного диска через Rescuezilla или Clonezilla." FontSize="12" Foreground="#CBD5E1" TextWrapping="Wrap" Margin="0,6,0,0"/>
                                </StackPanel>
                            </Border>
                            <Border Grid.Row="1" Grid.Column="0" Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="12" Padding="14" Margin="0,0,10,0">
                                <StackPanel>
                                    <TextBlock Text="3. Перегрев и артефакты видеокарты" FontSize="14" FontWeight="Bold" Foreground="#7DD3FC"/>
                                    <TextBlock Text="DDU (полное удаление драйвера в безопасном режиме) -> проверка в GPU-Z + FurMark + HWiNFO (HotSpot, просадки +12V)." FontSize="12" Foreground="#CBD5E1" TextWrapping="Wrap" Margin="0,6,0,0"/>
                                </StackPanel>
                            </Border>
                            <Border Grid.Row="1" Grid.Column="1" Background="#900B162C" BorderBrush="#283F66" BorderThickness="1" CornerRadius="12" Padding="14">
                                <StackPanel>
                                    <TextBlock Text="4. Установка ОС, драйверов и Office" FontSize="14" FontWeight="Bold" Foreground="#7DD3FC"/>
                                    <TextBlock Text="Загрузка через Ventoy (Windows 11/10 ISO) -> автоподбор драйверов через SDIO/SDI без интернета -> Office 2021/2024 через Установить_Офлайн.cmd." FontSize="12" Foreground="#CBD5E1" TextWrapping="Wrap" Margin="0,6,0,0"/>
                                </StackPanel>
                            </Border>
                        </Grid>
                    </Grid>
                </Border>

                <!-- FLOATING BOTTOM DOCK -->
                <Border Grid.Row="3" HorizontalAlignment="Center" Background="#CC0B152B" BorderBrush="#3D5988" BorderThickness="1" CornerRadius="22" Padding="10,8" Margin="0,14,0,0">
                    <Border.Effect>
                        <DropShadowEffect Color="#000000" BlurRadius="24" ShadowDepth="6" Opacity="0.55"/>
                    </Border.Effect>
                    <StackPanel Orientation="Horizontal">
                        <Button x:Name="BtnRun" Style="{StaticResource PrimaryBtn}" Content="Запустить сборку" Padding="18,9" Margin="0,0,8,0"/>
                        <Button x:Name="BtnPause" Style="{StaticResource AmberBtn}" Content="Пауза" Padding="15,9" Margin="0,0,8,0" IsEnabled="False"/>
                        <Button x:Name="BtnCancel" Style="{StaticResource DangerBtn}" Content="Отмена" Padding="15,9" Margin="0,0,8,0" IsEnabled="False"/>
                        <Button x:Name="BtnOpenHandbook" Style="{StaticResource TactileBtn}" Content="Справочник" Padding="14,9" Margin="0,0,8,0"/>
                        <Button x:Name="BtnOpenFolder" Style="{StaticResource TactileBtn}" Content="Открыть папку" Padding="14,9" Margin="0,0,8,0"/>
                        <Button x:Name="BtnSave" Style="{StaticResource TactileBtn}" Content="Сохранить" Padding="14,9"/>
                    </StackPanel>
                </Border>
            </Grid>
        </Grid>
    </Grid>
</Window>
"@

    $Reader = New-Object System.Xml.XmlNodeReader $XAML
    $Window = [Windows.Markup.XamlReader]::Load($Reader)

    # Встроенная современная Fluent-иконка приложения (шапка окна, диалоги и панель задач)
    $IconPngBase64 = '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'
    try {
        $iconBytes = [Convert]::FromBase64String($IconPngBase64)
        $iconMs = New-Object System.IO.MemoryStream(,$iconBytes)
        $iconDec = [System.Windows.Media.Imaging.BitmapDecoder]::Create($iconMs, [System.Windows.Media.Imaging.BitmapCreateOptions]::PreservePixelFormat, [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
        $iconFrame = $iconDec.Frames[0]
        $Window.Icon = $iconFrame
        $imgSide = $Window.FindName('ImgSideLogo')
        if ($imgSide -ne $null) { $imgSide.Source = $iconFrame }
    } catch {}

    # Тёмная строка заголовка Windows 10/11 + скрытие консольного окна
    $Window.Add_SourceInitialized({
        try {
            $hwnd = (New-Object System.Windows.Interop.WindowInteropHelper $Window).Handle
            $dark = 1
            [WinConsoleHelper]::DwmSetWindowAttribute($hwnd, 20, [ref]$dark, 4) | Out-Null
            [WinConsoleHelper]::DwmSetWindowAttribute($hwnd, 19, [ref]$dark, 4) | Out-Null
        } catch {}
    })

    try {
        $consolePtr = [WinConsoleHelper]::GetConsoleWindow()
        if ($consolePtr -ne [IntPtr]::Zero) {
            [WinConsoleHelper]::ShowWindow($consolePtr, 0) | Out-Null
        }
    } catch {}

    $NavOverview       = $Window.FindName('NavOverview')
    $NavCatalog        = $Window.FindName('NavCatalog')
    $NavHandbook       = $Window.FindName('NavHandbook')
    $PnlOverview       = $Window.FindName('PnlOverview')
    $PnlCatalog        = $Window.FindName('PnlCatalog')
    $PnlHandbook       = $Window.FindName('PnlHandbook')
    $LblPageTitle      = $Window.FindName('LblPageTitle')
    $LblSideCount      = $Window.FindName('LblSideCount')
    $LblSideSize       = $Window.FindName('LblSideSize')
    $LblHeaderMeta     = $Window.FindName('LblHeaderMeta')

    $CmbMode           = $Window.FindName('CmbMode')
    $TxtTarget         = $Window.FindName('TxtTarget')
    $LblTargetTitle    = $Window.FindName('LblTargetTitle')
    $LblHeroPct        = $Window.FindName('LblHeroPct')
    $LblHeroModules    = $Window.FindName('LblHeroModules')
    $LblHeroSize       = $Window.FindName('LblHeroSize')
    $PrgCapacity       = $Window.FindName('PrgCapacity')

    $ChkWin11          = $Window.FindName('ChkWin11')
    $ChkWin10          = $Window.FindName('ChkWin10')
    $ChkStrelec        = $Window.FindName('ChkStrelec')
    $ChkHirens         = $Window.FindName('ChkHirens')
    $ChkOffice2021     = $Window.FindName('ChkOffice2021')
    $ChkOffice2024     = $Window.FindName('ChkOffice2024')

    $CmbDriverPreset   = $Window.FindName('CmbDriverPreset')
    $LblDriverSize     = $Window.FindName('LblDriverSize')
    $LblDriverEngine   = $Window.FindName('LblDriverEngine')
    $BtnGoCatalog      = $Window.FindName('BtnGoCatalog')
    $BtnHandbookCard   = $Window.FindName('BtnHandbookCard')
    $ChkNotifyToast    = $Window.FindName('ChkNotifyToast')
    $ChkNotifySound    = $Window.FindName('ChkNotifySound')
    $LblNotifyChannels = $Window.FindName('LblNotifyChannels')

    $TxtSearch         = $Window.FindName('TxtSearch')
    $ChkOnlyEnabled    = $Window.FindName('ChkOnlyEnabled')
    $LstTools          = $Window.FindName('LstTools')
    $BrdResume         = $Window.FindName('BrdResume')
    $LblResumeInfo     = $Window.FindName('LblResumeInfo')
    $BtnResumeSession  = $Window.FindName('BtnResumeSession')
    $BtnDiscardSession = $Window.FindName('BtnDiscardSession')
    $BtnRefreshDisks   = $Window.FindName('BtnRefreshDisks')
    $BtnBrowseFolder   = $Window.FindName('BtnBrowseFolder')
    $BtnOpenFolder     = $Window.FindName('BtnOpenFolder')
    $BtnOpenHandbook   = $Window.FindName('BtnOpenHandbook')
    $BtnOpenHandbookFull = $Window.FindName('BtnOpenHandbookFull')
    $BtnSave           = $Window.FindName('BtnSave')
    $BtnPause          = $Window.FindName('BtnPause')
    $BtnCancel         = $Window.FindName('BtnCancel')
    $BtnRun            = $Window.FindName('BtnRun')
    $BtnOpenLog        = $Window.FindName('BtnOpenLog')
    $BtnTestNotify     = $Window.FindName('BtnTestNotify')
    $BtnCheckUpdate    = $Window.FindName('BtnCheckUpdate')
    $BrdUpdate         = $Window.FindName('BrdUpdate')
    $LblUpdateTitle    = $Window.FindName('LblUpdateTitle')
    $LblUpdateInfo     = $Window.FindName('LblUpdateInfo')
    $BtnApplyUpdate    = $Window.FindName('BtnApplyUpdate')
    $BtnDismissUpdate  = $Window.FindName('BtnDismissUpdate')
    $PrgBuild          = $Window.FindName('PrgBuild')
    $PrgItem           = $Window.FindName('PrgItem')
    $RectSweep         = $Window.FindName('RectSweep')
    $SweepShift        = $Window.FindName('SweepShift')
    $ElpStagePulse     = $Window.FindName('ElpStagePulse')
    $StgPrepare        = $Window.FindName('StgPrepare')
    $StgDownload       = $Window.FindName('StgDownload')
    $StgExtract        = $Window.FindName('StgExtract')
    $StgDone           = $Window.FindName('StgDone')
    $TxtStgPrepare     = $Window.FindName('TxtStgPrepare')
    $TxtStgDownload    = $Window.FindName('TxtStgDownload')
    $TxtStgExtract     = $Window.FindName('TxtStgExtract')
    $TxtStgDone        = $Window.FindName('TxtStgDone')
    $LblCurrentApp     = $Window.FindName('LblCurrentApp')
    $LblCurrentStats   = $Window.FindName('LblCurrentStats')
    $LblItemPct        = $Window.FindName('LblItemPct')
    $BrdBuildError     = $Window.FindName('BrdBuildError')
    $LblBuildError     = $Window.FindName('LblBuildError')
    $LblProgressTask   = $Window.FindName('LblProgressTask')
    $LblProgressPct    = $Window.FindName('LblProgressPct')
    $TxtBuildLog       = $Window.FindName('TxtBuildLog')

    $cfg = Get-Content $CfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $script:IsSyncingUi = $false
    $script:BuildProcess = $null
    $script:OutTask = $null
    $script:ErrTask = $null
    $script:SavedSession = $null
    $script:AnimActive = $false
    $script:CancelRequestedAt = $null
    $script:LocalAppVersion = '${appVersion}'
    if ($cfg.updates -and $cfg.updates.app_version) {
        $script:LocalAppVersion = [string]$cfg.updates.app_version
    }
    $script:DefaultGithubRepo = '${defaultGithubRepo}'
    $script:PendingUpdateAssetUrl = ''
    $script:PendingUpdateAssetName = ''
    $script:PendingUpdateTag = ''
    $script:PendingUpdateSha = ''
    $script:LocalBuildSha = ''
    if (Test-Path $VersionMarkerPath) {
        try {
            $vFile = (Get-Content $VersionMarkerPath -Raw -Encoding UTF8).Trim()
            if ($vFile -and $vFile -ne 'dev') { $script:LocalBuildSha = $vFile }
        } catch {}
    }
    if (-not $script:LocalBuildSha -and $env:SUSB_BUILD_ID -and $env:SUSB_BUILD_ID -ne 'dev') {
        $script:LocalBuildSha = $env:SUSB_BUILD_ID.Trim()
    }
    if (-not $script:LocalBuildSha -and (Test-Path $EmbeddedMarkerPath)) {
        try {
            $emb = (Get-Content $EmbeddedMarkerPath -Raw -Encoding UTF8).Trim()
            if ($emb -and $emb -ne 'dev') { $script:LocalBuildSha = $emb }
        } catch {}
    }
    $script:ExeLauncherPath = ''
    if ($env:SUSB_EXE_PATH -and (Test-Path $env:SUSB_EXE_PATH)) {
        $script:ExeLauncherPath = $env:SUSB_EXE_PATH
    }
    $BtnCheckUpdate.Content = "Обновления v$($script:LocalAppVersion)"

    function Invoke-PanelReveal($el, $slideY = 10) {
        if (-not $el) { return }
        try {
            $ease = New-Object System.Windows.Media.Animation.CubicEase
            $ease.EasingMode = [System.Windows.Media.Animation.EasingMode]::EaseOut
            $dur = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(220))
            $opAnim = New-Object System.Windows.Media.Animation.DoubleAnimation -ArgumentList ([double]0.15), ([double]1.0), $dur
            $opAnim.EasingFunction = $ease
            $el.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $opAnim)
            if ($el.RenderTransform -is [System.Windows.Media.TranslateTransform]) {
                $yAnim = New-Object System.Windows.Media.Animation.DoubleAnimation -ArgumentList ([double]$slideY), ([double]0.0), $dur
                $yAnim.EasingFunction = $ease
                $el.RenderTransform.BeginAnimation([System.Windows.Media.TranslateTransform]::YProperty, $yAnim)
            }
        } catch {}
    }

    function Set-DownloadAnim($enabled) {
        if ($script:AnimActive -eq [bool]$enabled) { return }
        $script:AnimActive = [bool]$enabled
        try {
            if ($enabled) {
                $pulse = New-Object System.Windows.Media.Animation.DoubleAnimation
                $pulse.From = 1.0; $pulse.To = 0.25
                $pulse.Duration = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(650))
                $pulse.AutoReverse = $true
                $pulse.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
                $ElpStagePulse.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $pulse)

                $RectSweep.Visibility = [System.Windows.Visibility]::Visible
                $sweep = New-Object System.Windows.Media.Animation.DoubleAnimation
                $sweep.From = -80.0; $sweep.To = 340.0
                $sweep.Duration = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(1150))
                $sweep.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
                $SweepShift.BeginAnimation([System.Windows.Media.TranslateTransform]::XProperty, $sweep)
            } else {
                $ElpStagePulse.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null)
                $ElpStagePulse.Opacity = 0.55
                $SweepShift.BeginAnimation([System.Windows.Media.TranslateTransform]::XProperty, $null)
                $RectSweep.Visibility = [System.Windows.Visibility]::Collapsed
            }
        } catch {}
    }

    function Update-StagePills($stage, $state) {
        try {
            $bc = New-Object System.Windows.Media.BrushConverter
            $bgIdle = $bc.ConvertFromString('#700B162C'); $bdIdle = $bc.ConvertFromString('#283F66'); $fgIdle = $bc.ConvertFromString('#94A3B8')
            $bgAct  = $bc.ConvertFromString('#3838BDF8'); $bdAct  = $bc.ConvertFromString('#38BDF8'); $fgAct  = $bc.ConvertFromString('#E0F2FE')
            $bgDone = $bc.ConvertFromString('#3010B981'); $bdDone = $bc.ConvertFromString('#34D399'); $fgDone = $bc.ConvertFromString('#A7F3D0')
            $bgWarn = $bc.ConvertFromString('#34F59E0B'); $bdWarn = $bc.ConvertFromString('#FBBF24'); $fgWarn = $bc.ConvertFromString('#FDE68A')
            $bgErr  = $bc.ConvertFromString('#38EF4444'); $bdErr  = $bc.ConvertFromString('#F87171'); $fgErr  = $bc.ConvertFromString('#FECACA')

            $pills = @(
                @($StgPrepare,  $TxtStgPrepare,  0),
                @($StgDownload, $TxtStgDownload, 1),
                @($StgExtract,  $TxtStgExtract,  2),
                @($StgDone,     $TxtStgDone,     3)
            )
            $activeIdx = 0
            switch ($stage) {
                'prepare'   { $activeIdx = 0 }
                'download'  { $activeIdx = 1 }
                'extract'   { $activeIdx = 2 }
                'install'   { $activeIdx = 2 }
                'drivers'   { $activeIdx = 2 }
                'completed' { $activeIdx = 3 }
                default     { $activeIdx = 0 }
            }

            foreach ($p in $pills) {
                $b = $p[0]; $t = $p[1]; $idx = $p[2]
                if ($state -eq 'completed') {
                    $b.Background = $bgDone; $b.BorderBrush = $bdDone; $t.Foreground = $fgDone
                } elseif ($state -eq 'error' -or $state -eq 'cancelled') {
                    if ($idx -eq $activeIdx) { $b.Background = $bgErr; $b.BorderBrush = $bdErr; $t.Foreground = $fgErr }
                    else { $b.Background = $bgIdle; $b.BorderBrush = $bdIdle; $t.Foreground = $fgIdle }
                } elseif ($state -eq 'paused') {
                    if ($idx -lt $activeIdx) { $b.Background = $bgDone; $b.BorderBrush = $bdDone; $t.Foreground = $fgDone }
                    elseif ($idx -eq $activeIdx) { $b.Background = $bgWarn; $b.BorderBrush = $bdWarn; $t.Foreground = $fgWarn }
                    else { $b.Background = $bgIdle; $b.BorderBrush = $bdIdle; $t.Foreground = $fgIdle }
                } else {
                    if ($idx -lt $activeIdx) { $b.Background = $bgDone; $b.BorderBrush = $bdDone; $t.Foreground = $fgDone }
                    elseif ($idx -eq $activeIdx) { $b.Background = $bgAct; $b.BorderBrush = $bdAct; $t.Foreground = $fgAct }
                    else { $b.Background = $bgIdle; $b.BorderBrush = $bdIdle; $t.Foreground = $fgIdle }
                }
            }
            if ($state -eq 'completed') { $ElpStagePulse.Fill = $bc.ConvertFromString('#34D399') }
            elseif ($state -eq 'error' -or $state -eq 'cancelled') { $ElpStagePulse.Fill = $bc.ConvertFromString('#F87171') }
            elseif ($state -eq 'paused') { $ElpStagePulse.Fill = $bc.ConvertFromString('#FBBF24') }
            else { $ElpStagePulse.Fill = $bc.ConvertFromString('#38BDF8') }
        } catch {}
    }

    function Set-ActiveNav($tabName) {
        $PnlOverview.Visibility = if ($tabName -eq 'overview') { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
        $PnlCatalog.Visibility  = if ($tabName -eq 'catalog') { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
        $PnlHandbook.Visibility = if ($tabName -eq 'handbook') { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }

        $activePanel = if ($tabName -eq 'overview') { $PnlOverview } elseif ($tabName -eq 'catalog') { $PnlCatalog } else { $PnlHandbook }
        Invoke-PanelReveal $activePanel 10

        $titleMap = @{ 'overview' = 'Обзор'; 'catalog' = 'Каталог программ'; 'handbook' = 'Справочник сервисника' }
        $LblPageTitle.Text = $titleMap[$tabName]

        $bc = New-Object System.Windows.Media.BrushConverter
        $activeBg = $bc.ConvertFromString('#3038BDF8')
        $activeBd = $bc.ConvertFromString('#7038BDF8')
        $activeFg = $bc.ConvertFromString('#FFFFFF')
        $idleBg   = [System.Windows.Media.Brushes]::Transparent
        $idleBd   = [System.Windows.Media.Brushes]::Transparent
        $idleFg   = $bc.ConvertFromString('#94A3B8')

        foreach ($pair in @(
            @($NavOverview, 'overview'),
            @($NavCatalog,  'catalog'),
            @($NavHandbook, 'handbook')
        )) {
            $b = $pair[0]
            if ($pair[1] -eq $tabName) {
                $b.Background = $activeBg; $b.BorderBrush = $activeBd; $b.Foreground = $activeFg
            } else {
                $b.Background = $idleBg; $b.BorderBrush = $idleBd; $b.Foreground = $idleFg
            }
        }
    }

    function Find-ToolByName($pattern) {
        return ($cfg.tools | Where-Object { $_.name -like $pattern } | Select-Object -First 1)
    }

    function Get-DriverPackMb {
        $p = if ($cfg.driver_packs -and $cfg.driver_packs.preset) { $cfg.driver_packs.preset } else { 'network_essential' }
        switch ($p) {
            'network_essential' { return 4600 }
            'custom'            { return 4600 }
            'missing_this_pc'   { return 1800 }
            'indexes_only'      { return 120 }
            'full'              { return 43000 }
            default             { return 0 }
        }
    }

    function Format-SizeRu($mbVal) {
        if ($mbVal -ge 1024) {
            return ('{0:N1} ГБ' -f ($mbVal / 1024))
        }
        return ('{0} МБ' -f [int]$mbVal)
    }

    function Refresh-CatalogList {
        $q = if ($TxtSearch.Text) { $TxtSearch.Text.Trim().ToLower() } else { '' }
        $onlyOn = [bool]$ChkOnlyEnabled.IsChecked
        $items = @($cfg.tools | Where-Object {
            $okEn = if ($onlyOn) { [bool]$_.enabled } else { $true }
            $okQ = if ($q) {
                ($_.name.ToLower().Contains($q)) -or ($_.folder.ToLower().Contains($q)) -or ($_.type.ToLower().Contains($q))
            } else { $true }
            $okEn -and $okQ
        })
        $LstTools.ItemsSource = $items
    }

    function Update-CockpitStats {
        $script:IsSyncingUi = $true
        try {
            $totalCount = @($cfg.tools).Count
            $enabledTools = @($cfg.tools | Where-Object { $_.enabled })
            $enabledCount = $enabledTools.Count
            $toolsMb = 0
            foreach ($t in $enabledTools) {
                if ($t.size_mb) { $toolsMb += [double]$t.size_mb } else { $toolsMb += 30 }
            }
            $dpMb = Get-DriverPackMb
            $totalMb = $toolsMb + $dpMb
            $sizeText = Format-SizeRu $totalMb
            $fillPct = [int][Math]::Min(100, [Math]::Round(($totalMb / 65536) * 100))

            $LblHeroPct.Text = "$fillPct%"
            $LblHeroModules.Text = "Активно $enabledCount из $totalCount модулей"
            $LblHeroSize.Text = $sizeText
            $PrgCapacity.Value = $fillPct
            $LblSideCount.Text = "$enabledCount из $totalCount"
            $LblSideSize.Text = $sizeText
            $LblHeaderMeta.Text = "$enabledCount шт. · $sizeText"
            $LblDriverSize.Text = '+' + (Format-SizeRu $dpMb)
            $BtnGoCatalog.Content = "Каталог ($totalCount)"

            $dpEng = if ($cfg.driver_packs -and $cfg.driver_packs.engine) { $cfg.driver_packs.engine.ToUpper() } else { 'SDIO' }
            $LblDriverEngine.Text = "Движок: $dpEng"

            $tW11 = Find-ToolByName 'Windows 11*'
            $tW10 = Find-ToolByName 'Windows 10*'
            $tStr = Find-ToolByName '*Strelec*'
            $tHir = Find-ToolByName '*Hiren*'
            $tO21 = Find-ToolByName '*Office 2021*'
            $tO24 = Find-ToolByName '*Office 2024*'

            if ($tW11) { $ChkWin11.IsChecked = [bool]$tW11.enabled }
            if ($tW10) { $ChkWin10.IsChecked = [bool]$tW10.enabled }
            if ($tStr) { $ChkStrelec.IsChecked = [bool]$tStr.enabled }
            if ($tHir) { $ChkHirens.IsChecked = [bool]$tHir.enabled }
            if ($tO21) { $ChkOffice2021.IsChecked = [bool]$tO21.enabled }
            if ($tO24) { $ChkOffice2024.IsChecked = [bool]$tO24.enabled }

            if ($cfg.driver_packs -and $cfg.driver_packs.preset) {
                for ($idx = 0; $idx -lt $CmbDriverPreset.Items.Count; $idx++) {
                    if ($CmbDriverPreset.Items[$idx].Tag -eq $cfg.driver_packs.preset) {
                        $CmbDriverPreset.SelectedIndex = $idx
                        break
                    }
                }
            }

            if ($cfg.notifications) {
                $ChkNotifyToast.IsChecked = [bool]$cfg.notifications.windows_toast
                $ChkNotifySound.IsChecked = [bool]$cfg.notifications.sound_chime
                $chs = @()
                if ($cfg.notifications.windows_toast) { $chs += 'Toast' }
                if ($cfg.notifications.sound_chime) { $chs += 'Звук' }
                if ($cfg.notifications.telegram_enabled) { $chs += 'Telegram' }
                if ($cfg.notifications.ntfy_enabled) { $chs += 'ntfy' }
                $LblNotifyChannels.Text = 'Каналы: ' + $(if ($chs.Count -gt 0) { $chs -join ' + ' } else { 'Отключены' })
            }
        } finally {
            $script:IsSyncingUi = $false
        }
    }

    $script:OnQuickToggle = {
        param($sender, $e)
        if ($script:IsSyncingUi) { return }
        $item = Find-ToolByName ([string]$sender.Tag)
        if ($item) {
            $item.enabled = [bool]$sender.IsChecked
            Update-CockpitStats
            Refresh-CatalogList
        }
    }

    function Bind-QuickToggle($chk, $pattern) {
        $chk.Tag = $pattern
        $chk.Add_Click($script:OnQuickToggle)
    }

    function Refresh-ResumeBanner {
        $script:SavedSession = $null
        if (Test-Path $SessionPath) {
            try {
                $s = Get-Content $SessionPath -Raw -Encoding UTF8 | ConvertFrom-Json
                if ($s.status -eq 'paused' -and $s.target) {
                    $script:SavedSession = $s
                    $LblResumeInfo.Text = "Пауза $($s.pausedAt) · Путь: $($s.target) · Выполнено: $($s.doneCount) из $($s.totalCount) ($($s.lastTool))"
                    if ($BrdResume.Visibility -ne [System.Windows.Visibility]::Visible) {
                        $BrdResume.Visibility = [System.Windows.Visibility]::Visible
                        Invoke-PanelReveal $BrdResume -8
                    }
                    return
                }
            } catch {}
        }
        $BrdResume.Visibility = [System.Windows.Visibility]::Collapsed
    }

    function AutoDetect-Usb {
        $vols = @(Get-Volume | Where-Object { $_.DriveType -eq 'Removable' -and $_.DriveLetter -and $_.Size -gt 1GB } | Select-Object -First 1)
        if ($vols.Count -gt 0) {
            $TxtTarget.Text = "$($vols[0].DriveLetter):"
            $LblProgressTask.Text = "Найдена USB-флешка: $($vols[0].DriveLetter): ($($vols[0].FileSystemLabel))"
            return $true
        }
        return $false
    }

    function Add-BuildLogLine($line) {
        if ([string]::IsNullOrEmpty($line)) { return }
        $TxtBuildLog.AppendText($line + [Environment]::NewLine)
        if ($TxtBuildLog.Text.Length -gt 80000) { $TxtBuildLog.Text = $TxtBuildLog.Text.Substring(40000) }
        $TxtBuildLog.ScrollToEnd()
        try { Add-Content -Path $BuildLogPath -Value $line -Encoding UTF8 } catch {}
    }

    function Pump-BuildOutput {
        $guard = 0
        while ($script:OutTask -ne $null -and $script:OutTask.IsCompleted -and $guard -lt 300) {
            $guard++
            if ($script:OutTask.IsFaulted -or $script:OutTask.IsCanceled) { $script:OutTask = $null; break }
            $l = $script:OutTask.Result
            if ($null -eq $l) { $script:OutTask = $null; break }
            Add-BuildLogLine $l
            $script:OutTask = $script:BuildProcess.StandardOutput.ReadLineAsync()
        }
        $guard = 0
        while ($script:ErrTask -ne $null -and $script:ErrTask.IsCompleted -and $guard -lt 300) {
            $guard++
            if ($script:ErrTask.IsFaulted -or $script:ErrTask.IsCanceled) { $script:ErrTask = $null; break }
            $l = $script:ErrTask.Result
            if ($null -eq $l) { $script:ErrTask = $null; break }
            Add-BuildLogLine ('! ' + $l)
            $script:ErrTask = $script:BuildProcess.StandardError.ReadLineAsync()
        }
    }

    function Show-UsbPicker($modeVal) {
        $disks = @(Get-Disk | Where-Object { $_.BusType -eq 'USB' -and -not $_.IsSystem -and -not $_.IsBoot })
        if ($disks.Count -eq 0) {
            [System.Windows.MessageBox]::Show('USB-флешки не найдены. Вставьте флешку и повторите (или выберите режим «4 — Скачать в папку на ПК»).', 'ServiceUSB Builder PRO', 'OK', 'Warning') | Out-Null
            return $null
        }
        $dlg = New-Object System.Windows.Window
        $dlg.Title = 'Выбор USB-диска'
        if ($Window.Icon -ne $null) { $dlg.Icon = $Window.Icon }
        $dlg.Width = 540
        $dlg.SizeToContent = 'Height'
        $dlg.WindowStartupLocation = 'CenterOwner'
        $dlg.Owner = $Window
        $dlg.ResizeMode = 'NoResize'
        $dlg.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#0B1733')
        $dlg.Foreground = [System.Windows.Media.Brushes]::White
        $sp = New-Object System.Windows.Controls.StackPanel
        $sp.Margin = '16'
        $lbl = New-Object System.Windows.Controls.TextBlock
        $lbl.TextWrapping = 'Wrap'
        $lbl.Margin = '0,0,0,10'
        if ($modeVal -eq '1') {
            $lbl.Text = 'ВНИМАНИЕ: выбранный диск будет ПОЛНОСТЬЮ СТЁРТ и переразмечен под Ventoy. Все данные на нём пропадут.'
            $lbl.Foreground = [System.Windows.Media.Brushes]::OrangeRed
        } else {
            $lbl.Text = 'Выберите флешку с Ventoy: Ventoy будет обновлён без потери данных.'
        }
        $lst = New-Object System.Windows.Controls.ListBox
        $lst.Height = 150
        foreach ($d in $disks) {
            $letters = (Get-Partition -DiskNumber $d.Number -ErrorAction SilentlyContinue | Where-Object DriveLetter | ForEach-Object { "$($_.DriveLetter):" }) -join ' '
            $item = New-Object System.Windows.Controls.ListBoxItem
            $item.Content = ('[{0}]  {1}  -  {2:N1} ГБ  {3}' -f $d.Number, $d.FriendlyName, ($d.Size / 1GB), $letters)
            $item.Tag = $d.Number
            $lst.Items.Add($item) | Out-Null
        }
        $lst.SelectedIndex = 0
        $chk = New-Object System.Windows.Controls.CheckBox
        $chk.Content = 'Разметка GPT (UEFI). Без галочки - MBR, лучше для старых ПК'
        $chk.Foreground = [System.Windows.Media.Brushes]::White
        $chk.Margin = '0,10,0,0'
        if ($modeVal -ne '1') { $chk.Visibility = 'Collapsed' }
        $row = New-Object System.Windows.Controls.StackPanel
        $row.Orientation = 'Horizontal'
        $row.HorizontalAlignment = 'Right'
        $row.Margin = '0,14,0,0'
        $btnOk = New-Object System.Windows.Controls.Button
        $btnOk.Content = $(if ($modeVal -eq '1') { 'Стереть и продолжить' } else { 'Продолжить' })
        $btnOk.Padding = '14,6'
        $btnOk.Margin = '0,0,8,0'
        $btnCancel = New-Object System.Windows.Controls.Button
        $btnCancel.Content = 'Отмена'
        $btnCancel.Padding = '14,6'
        $row.Children.Add($btnOk) | Out-Null
        $row.Children.Add($btnCancel) | Out-Null
        $sp.Children.Add($lbl) | Out-Null
        $sp.Children.Add($lst) | Out-Null
        $sp.Children.Add($chk) | Out-Null
        $sp.Children.Add($row) | Out-Null
        $dlg.Content = $sp
        $res = @{ Ok = $false; Number = -1; Gpt = $false }
        $ctx = @{ Lst = $lst; Chk = $chk; Res = $res; Dlg = $dlg }
        $btnOk.Tag = $ctx
        $btnCancel.Tag = $dlg
        $btnOk.Add_Click({
            param($s, $e)
            $c = $s.Tag
            if ($c.Lst.SelectedItem) {
                $c.Res.Ok = $true
                $c.Res.Number = [int]$c.Lst.SelectedItem.Tag
                $c.Res.Gpt = [bool]$c.Chk.IsChecked
                $c.Dlg.Close()
            }
        })
        $btnCancel.Add_Click({
            param($s, $e)
            $s.Tag.Close()
        })
        $dlg.ShowDialog() | Out-Null
        if ($res.Ok) { return $res }
        return $null
    }

    function Start-BuilderProcess($modeVal, $targetVal, $isResumeRun) {
        $diskNum = -1
        $useGpt = $false
        $cleanTarget = if ($targetVal) { $targetVal.Trim() } else { '' }
        if ($modeVal -eq '4' -and $cleanTarget) {
            $cleanTarget = $cleanTarget.TrimEnd('.', '\\')
            if ($cleanTarget -match '^[A-Za-z]:$') { $cleanTarget += '\\' }
        }
        if (-not $isResumeRun) {
            if ($modeVal -eq '1' -or $modeVal -eq '3') {
                $pick = Show-UsbPicker $modeVal
                if (-not $pick) { $LblProgressTask.Text = 'Запуск отменён.'; return }
                $diskNum = $pick.Number
                $useGpt = $pick.Gpt
            } elseif ($modeVal -eq '2') {
                $drv = $cleanTarget.TrimEnd('.', '\\', ':').ToUpper()
                if (-not $drv -or -not (Test-Path ($drv + ':\\'))) {
                    $msg = "Диск '$cleanTarget' не найден. Вставьте USB-флешку с Ventoy (нажмите кнопку USB) или выберите режим «4 — Скачать в папку на ПК»."
                    $LblProgressTask.Text = $msg
                    $LblBuildError.Text = $msg
                    $BrdBuildError.Visibility = [System.Windows.Visibility]::Visible
                    Add-BuildLogLine ('! ' + $msg)
                    [System.Windows.MessageBox]::Show($msg, 'ServiceUSB Builder PRO', 'OK', 'Warning') | Out-Null
                    return
                }
            } elseif (-not $cleanTarget) {
                $LblProgressTask.Text = 'Укажите папку для сохранения.'
                return
            }
        }
        if (Test-Path $PauseFlagPath)  { Remove-Item $PauseFlagPath  -Force -ErrorAction SilentlyContinue }
        if (Test-Path $CancelFlagPath) { Remove-Item $CancelFlagPath -Force -ErrorAction SilentlyContinue }
        if (Test-Path $StatusPath)     { Remove-Item $StatusPath     -Force -ErrorAction SilentlyContinue }
        $cfg | ConvertTo-Json -Depth 6 | Set-Content $CfgPath -Encoding UTF8

        $argDrive = if ($cleanTarget) { ($cleanTarget.TrimEnd('.', '\\', ':').ToUpper() + ':') } else { '' }
        $argPath = if ($cleanTarget) {
            $tp = $cleanTarget.TrimEnd('\\')
            if ($tp -match '^[A-Za-z]:$') { $tp + '\\.' } else { $tp }
        } else { '' }

        $callArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $ScriptPath + '"'), '-Mode', $modeVal, '-NoPrompt')
        if ($diskNum -ge 0) { $callArgs += @('-DiskNumber', [string]$diskNum) }
        if ($useGpt) { $callArgs += '-Gpt' }
        if ($modeVal -eq '2' -and $argDrive) { $callArgs += @('-TargetDrive', ('"' + $argDrive + '"')) }
        if ($modeVal -eq '4' -and $argPath)  { $callArgs += @('-TargetPath', ('"' + $argPath + '"')) }
        if ($isResumeRun) { $callArgs += '-Resume' }

        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = (Join-Path $PSHOME 'powershell.exe')
        $psi.Arguments = ($callArgs -join ' ')
        $psi.WorkingDirectory = $Here
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.RedirectStandardInput = $true
        $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
        $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
        $psi.EnvironmentVariables['SUSB_GUI'] = '1'
        $TxtBuildLog.Clear()
        try { Set-Content -Path $BuildLogPath -Value ("=== Старт сборки $(Get-Date -Format 'dd.MM.yyyy HH:mm:ss') ===") -Encoding UTF8 } catch {}
        try {
            $script:BuildProcess = [System.Diagnostics.Process]::Start($psi)
            $script:BuildProcess.StandardInput.Close()
        } catch {
            $script:BuildProcess = $null
            $errStart = 'Не удалось запустить сборку: ' + $_.Exception.Message
            $LblProgressTask.Text = $errStart
            $LblBuildError.Text = $errStart
            $BrdBuildError.Visibility = [System.Windows.Visibility]::Visible
            Add-BuildLogLine ('! ' + $_.Exception.Message)
            return
        }
        $script:CancelRequestedAt = $null
        $script:OutTask = $script:BuildProcess.StandardOutput.ReadLineAsync()
        $script:ErrTask = $script:BuildProcess.StandardError.ReadLineAsync()
        $BtnRun.IsEnabled = $false
        $BtnPause.IsEnabled = $true
        $BtnCancel.IsEnabled = $true
        $BrdBuildError.Visibility = [System.Windows.Visibility]::Collapsed
        $LblBuildError.Text = ''
        $PrgBuild.Value = 2
        $PrgItem.Value = 0
        $LblProgressPct.Text = '2%'
        $LblItemPct.Text = '0%'
        $LblCurrentApp.Text = 'Инициализация сборщика...'
        $LblCurrentStats.Text = 'Подготовка списка модулей и источников'
        $LblProgressTask.Text = 'Сборка запущена. Можно поставить на паузу или отменить в любой момент.'
        Update-StagePills 'prepare' 'running'
        Set-DownloadAnim $true
    }

    function Open-HandbookFile {
        if (Test-Path $HandbookPath) {
            Start-Process $HandbookPath
        } else {
            $LblProgressTask.Text = 'Файл «Справочник сервисника.html» не найден рядом со скриптом.'
        }
    }

    Set-ActiveNav 'overview'
    Refresh-CatalogList
    Update-CockpitStats
    Refresh-ResumeBanner
    if ((($CmbMode.SelectedItem).Tag) -ne '4') {
        AutoDetect-Usb | Out-Null
    }

    $NavOverview.Add_Click({ Set-ActiveNav 'overview' })
    $NavCatalog.Add_Click({ Set-ActiveNav 'catalog'; Refresh-CatalogList })
    $NavHandbook.Add_Click({ Set-ActiveNav 'handbook' })
    $BtnGoCatalog.Add_Click({ Set-ActiveNav 'catalog'; Refresh-CatalogList })
    $BtnHandbookCard.Add_Click({ Open-HandbookFile })
    $BtnOpenHandbook.Add_Click({ Open-HandbookFile })
    $BtnOpenHandbookFull.Add_Click({ Open-HandbookFile })

    Bind-QuickToggle $ChkWin11 'Windows 11*'
    Bind-QuickToggle $ChkWin10 'Windows 10*'
    Bind-QuickToggle $ChkStrelec '*Strelec*'
    Bind-QuickToggle $ChkHirens '*Hiren*'
    Bind-QuickToggle $ChkOffice2021 '*Office 2021*'
    Bind-QuickToggle $ChkOffice2024 '*Office 2024*'

    $CmbDriverPreset.Add_SelectionChanged({
        if ($script:IsSyncingUi) { return }
        if ($CmbDriverPreset.SelectedItem -and $cfg.driver_packs) {
            $cfg.driver_packs.preset = [string]$CmbDriverPreset.SelectedItem.Tag
            Update-CockpitStats
        }
    })

    $ChkNotifyToast.Add_Click({
        if ($script:IsSyncingUi -or -not $cfg.notifications) { return }
        $cfg.notifications.windows_toast = [bool]$ChkNotifyToast.IsChecked
        Update-CockpitStats
    })
    $ChkNotifySound.Add_Click({
        if ($script:IsSyncingUi -or -not $cfg.notifications) { return }
        $cfg.notifications.sound_chime = [bool]$ChkNotifySound.IsChecked
        Update-CockpitStats
    })

    $TxtSearch.Add_TextChanged({ Refresh-CatalogList })
    $ChkOnlyEnabled.Add_Click({ Refresh-CatalogList })
    $LstTools.AddHandler([System.Windows.Controls.Primitives.ToggleButton]::CheckedEvent, [System.Windows.RoutedEventHandler]{ Update-CockpitStats })
    $LstTools.AddHandler([System.Windows.Controls.Primitives.ToggleButton]::UncheckedEvent, [System.Windows.RoutedEventHandler]{ Update-CockpitStats })

    $CmbMode.Add_SelectionChanged({
        $m = ($CmbMode.SelectedItem).Tag
        if ($m -eq '4') {
            $LblTargetTitle.Text = 'Папка для сохранения на ПК'
            if ($TxtTarget.Text -match '^[A-Z]:?$') {
                $TxtTarget.Text = '${defaultLocalFolder}'
            }
        } else {
            $LblTargetTitle.Text = 'Целевой USB-диск (буква флешки)'
            if (-not ($TxtTarget.Text -match '^[A-Z]:?$')) {
                if (-not (AutoDetect-Usb)) { $TxtTarget.Text = 'D:' }
            }
        }
    })

    $BtnRefreshDisks.Add_Click({
        if (-not (AutoDetect-Usb)) {
            $LblProgressTask.Text = 'Съёмные USB-диски не найдены. Подключите флешку или выберите режим 4.'
        }
    })

    $BtnBrowseFolder.Add_Click({
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = 'Выберите папку для сохранения файлов сборки (режим 4)'
        $dlg.ShowNewFolderButton = $true
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            $TxtTarget.Text = $dlg.SelectedPath
            $CmbMode.SelectedIndex = 3
            $LblProgressTask.Text = "Выбрана папка: $($dlg.SelectedPath)"
        }
    })

    $BtnOpenFolder.Add_Click({
        $tPath = $TxtTarget.Text.Trim()
        if ($tPath -and (Test-Path $tPath)) {
            Start-Process explorer.exe $tPath
        } else {
            Start-Process explorer.exe $Here
        }
    })

    $BtnSave.Add_Click({
        $cfg | ConvertTo-Json -Depth 6 | Set-Content $CfgPath -Encoding UTF8
        $LblProgressTask.Text = 'Конфигурация сохранена в tools.json.'
    })

    $BtnTestNotify.Add_Click({
        [System.Media.SystemSounds]::Asterisk.Play()
        $LblProgressTask.Text = 'Тестовый звуковой сигнал отправлен.'
    })

    $BtnPause.Add_Click({
        'pause' | Set-Content $PauseFlagPath -Encoding ASCII
        $BtnPause.IsEnabled = $false
        $LblCurrentStats.Text = 'Пауза запрошена — сохраняю текущий .part/.aria2 файл...'
        $LblProgressTask.Text = 'Пауза запрошена — сохраняю текущий .part файл и чекпоинт session.json...'
    })

    $BtnCancel.Add_Click({
        'cancel' | Set-Content $CancelFlagPath -Encoding ASCII
        $BtnCancel.IsEnabled = $false
        $BtnPause.IsEnabled = $false
        $script:CancelRequestedAt = [DateTime]::UtcNow
        $LblCurrentStats.Text = 'Останавливаю активную загрузку и установку...'
        $LblProgressTask.Text = 'Отмена сборки — завершаю текущий процесс...'
    })

    $BtnOpenLog.Add_Click({
        if (Test-Path $BuildLogPath) {
            Start-Process notepad.exe $BuildLogPath
        } elseif (Test-Path $GuiLogPath) {
            Start-Process notepad.exe $GuiLogPath
        } else {
            Start-Process explorer.exe $Here
        }
    })

    $BtnDiscardSession.Add_Click({
        if (Test-Path $SessionPath) { Remove-Item $SessionPath -Force -ErrorAction SilentlyContinue }
        Refresh-ResumeBanner
        $LblProgressTask.Text = 'Сохранённый чекпоинт паузы сброшен.'
    })

    $BtnResumeSession.Add_Click({
        if ($script:SavedSession) {
            $rMode = if ($script:SavedSession.mode -eq '4') { '4' } else { '2' }
            $rTarget = [string]$script:SavedSession.target
            $CmbMode.SelectedIndex = if ($rMode -eq '4') { 3 } else { 1 }
            $TxtTarget.Text = $rTarget
            Start-BuilderProcess $rMode $rTarget $true
        }
    })

    $BtnRun.Add_Click({
        $selectedMode = ($CmbMode.SelectedItem).Tag
        $targetVal = $TxtTarget.Text.Trim()
        Start-BuilderProcess $selectedMode $targetVal $false
    })

    function Get-GithubUpdateRepo {
        if ($cfg.updates -and $cfg.updates.github_repo) {
            return ([string]$cfg.updates.github_repo).Trim()
        }
        return $script:DefaultGithubRepo
    }

    function Test-IsNewerVersion($remoteTag, $localTag) {
        $r = ($remoteTag -replace '^[vV]', '').Trim()
        $l = ($localTag -replace '^[vV]', '').Trim()
        try {
            return ([version]$r -gt [version]$l)
        } catch {
            return ($r -ne $l -and -not [string]::IsNullOrWhiteSpace($r))
        }
    }

    $script:UpdateCheckTask = $null
    $script:UpdateWebClient = $null
    $script:UpdateCheckManual = $false

    function Check-GitHubUpdatesAsync($isManual) {
        $repo = Get-GithubUpdateRepo
        $script:UpdateCheckManual = [bool]$isManual
        if ($repo -notmatch '^[^/\\s]+/[^/\\s]+$') {
            if ($isManual) {
                $LblProgressTask.Text = 'Чтобы автообновление работало, укажите репозиторий (owner/repo) в настройках Экспорта или tools.json.'
            }
            return
        }

        if ($script:UpdateCheckTask -ne $null -and -not $script:UpdateCheckTask.IsCompleted) { return }

        if ($isManual) {
            $BtnCheckUpdate.IsEnabled = $false
            $LblProgressTask.Text = "Проверяю обновления в GitHub ($repo)..."
        }

        try {
            if ($script:UpdateWebClient -ne $null) { $script:UpdateWebClient.Dispose() }
            $script:UpdateWebClient = New-Object System.Net.WebClient
            $script:UpdateWebClient.Encoding = [System.Text.Encoding]::UTF8
            $script:UpdateWebClient.Headers.Add('User-Agent', 'ServiceUSB-Studio-Updater')
            $script:UpdateCheckTask = $script:UpdateWebClient.DownloadStringTaskAsync([Uri]"https://api.github.com/repos/$repo/releases/latest")
        } catch {
            $BtnCheckUpdate.IsEnabled = $true
            if ($isManual) { $LblProgressTask.Text = "Ошибка запуска проверки обновлений: $($_.Exception.Message)" }
        }
    }

    $BtnCheckUpdate.Add_Click({ Check-GitHubUpdatesAsync $true })
    $BtnDismissUpdate.Add_Click({ $BrdUpdate.Visibility = [System.Windows.Visibility]::Collapsed })
    $BtnApplyUpdate.Add_Click({
        $BtnApplyUpdate.IsEnabled = $false
        if ($script:ExeLauncherPath -and (Test-Path $script:ExeLauncherPath)) {
            $LblProgressTask.Text = 'Перезапускаю ServiceUSB-Builder-Pro.exe для автоматической установки обновления...'
            try {
                $updRoot = Join-Path $env:TEMP 'ServiceUSB-Update'
                if (-not (Test-Path $updRoot)) { New-Item -ItemType Directory $updRoot -Force | Out-Null }
                $cmdPath = Join-Path $updRoot 'relaunch-exe.cmd'
                $cmdLines = @(
                    '@echo off',
                    'timeout /t 2 /nobreak >nul',
                    ('start "" "' + $script:ExeLauncherPath + '"')
                ) -join "\`r\`n"
                [System.IO.File]::WriteAllText($cmdPath, $cmdLines, [System.Text.Encoding]::Default)
                Start-Process -FilePath 'cmd.exe' -ArgumentList @('/c', ('"' + $cmdPath + '"')) -WindowStyle Hidden
                $Window.Close()
                return
            } catch {
                $BtnApplyUpdate.IsEnabled = $true
                $LblProgressTask.Text = "Не удалось перезапустить лаунчер: $($_.Exception.Message)"
                return
            }
        }

        if (-not $script:PendingUpdateAssetUrl) { $BtnApplyUpdate.IsEnabled = $true; return }
        $LblProgressTask.Text = "Скачиваю обновление $($script:PendingUpdateTag) с GitHub..."
        try {
            $updRoot = Join-Path $env:TEMP 'ServiceUSB-Update'
            if (Test-Path $updRoot) { Remove-Item $updRoot -Recurse -Force -ErrorAction SilentlyContinue }
            New-Item -ItemType Directory $updRoot -Force | Out-Null
            $dlPath = Join-Path $updRoot $script:PendingUpdateAssetName

            $dlClient = New-Object System.Net.WebClient
            $dlClient.Headers.Add('User-Agent', 'ServiceUSB-Studio-Updater')
            $dlClient.DownloadFile($script:PendingUpdateAssetUrl, $dlPath)

            $stageDir = Join-Path $updRoot 'stage'
            New-Item -ItemType Directory $stageDir -Force | Out-Null
            if ($dlPath -match '\\.zip$') {
                Expand-Archive -Path $dlPath -DestinationPath $stageDir -Force
            } else {
                Copy-Item $dlPath (Join-Path $stageDir 'ServiceUSB-Builder.exe') -Force
            }

            if ($script:PendingUpdateSha) {
                [System.IO.File]::WriteAllText((Join-Path $stageDir '.version'), $script:PendingUpdateSha, (New-Object System.Text.UTF8Encoding($false)))
            }

            $launchTarget = if ($IsExeMode -and (Test-Path (Join-Path $stageDir 'ServiceUSB-Builder.exe'))) {
                Join-Path $Here 'ServiceUSB-Builder.exe'
            } elseif (Test-Path (Join-Path $stageDir 'ServiceUSB-Builder.exe')) {
                Join-Path $Here 'ServiceUSB-Builder.exe'
            } else {
                Join-Path $Here 'Start-GUI.bat'
            }

            $dstDir = $Here.TrimEnd('\\')
            if ($dstDir -match '^[A-Za-z]:$') { $dstDir += '\\.' }
            $srcDir = $stageDir.TrimEnd('\\')
            $cmdPath = Join-Path $updRoot 'apply-update.cmd'
            $cmdLines = @(
                '@echo off',
                'timeout /t 2 /nobreak >nul',
                ('robocopy "' + $srcDir + '" "' + $dstDir + '" /E /XF tools.json /R:3 /W:1 >nul'),
                ('start "" "' + $launchTarget + '"')
            ) -join "\`r\`n"
            [System.IO.File]::WriteAllText($cmdPath, $cmdLines, [System.Text.Encoding]::Default)

            Start-Process -FilePath 'cmd.exe' -ArgumentList @('/c', ('"' + $cmdPath + '"')) -WindowStyle Hidden
            $Window.Close()
        } catch {
            $BtnApplyUpdate.IsEnabled = $true
            $LblProgressTask.Text = "Не удалось установить обновление: $($_.Exception.Message)"
        }
    })

    $Timer = New-Object System.Windows.Threading.DispatcherTimer
    $Timer.Interval = [TimeSpan]::FromMilliseconds(600)
    $Timer.Add_Tick({
        if ($script:UpdateCheckTask -ne $null -and $script:UpdateCheckTask.IsCompleted) {
            $t = $script:UpdateCheckTask
            $script:UpdateCheckTask = $null
            $BtnCheckUpdate.IsEnabled = $true
            if ($t.IsFaulted) {
                if ($script:UpdateCheckManual) {
                    $errMsg = if ($t.Exception -and $t.Exception.InnerException) { $t.Exception.InnerException.Message } else { 'ошибка сети' }
                    $LblProgressTask.Text = "Не удалось проверить GitHub: $errMsg"
                }
            } elseif (-not $t.IsCanceled) {
                try {
                    $rel = $t.Result | ConvertFrom-Json
                    $tag = ([string]$rel.tag_name).Trim()
                    $remoteSha = ([string]$rel.name).Trim()
                    $isNewer = $false
                    $remoteLabel = $tag

                    if ($tag -eq 'latest' -and $remoteSha) {
                        $shortRemote = if ($remoteSha.Length -gt 7) { $remoteSha.Substring(0, 7) } else { $remoteSha }
                        $remoteLabel = "сборка $shortRemote"
                        $isNewer = if ($script:LocalBuildSha) { ($remoteSha -ne $script:LocalBuildSha) } else { $true }
                    } else {
                        $isNewer = Test-IsNewerVersion $tag $script:LocalAppVersion
                    }

                    if (-not $isNewer) {
                        $BrdUpdate.Visibility = [System.Windows.Visibility]::Collapsed
                        if ($script:UpdateCheckManual) {
                            $LblProgressTask.Text = "Установлена актуальная версия v$($script:LocalAppVersion) ($remoteLabel)."
                        }
                    } else {
                        $assets = @($rel.assets)
                        $picked = $assets | Where-Object { $_.name -match 'Portable.*\\.zip$' } | Select-Object -First 1
                        if (-not $picked) { $picked = $assets | Where-Object { $_.name -match '\\.zip$' } | Select-Object -First 1 }
                        if (-not $picked) { $picked = $assets | Where-Object { $_.name -match '\\.exe$' } | Select-Object -First 1 }
                        if ($picked) {
                            $script:PendingUpdateAssetUrl = [string]$picked.browser_download_url
                            $script:PendingUpdateAssetName = [string]$picked.name
                            $script:PendingUpdateTag = $remoteLabel
                            $script:PendingUpdateSha = if ($remoteSha) { $remoteSha } else { $tag }
                            $LblUpdateTitle.Text = "Доступно обновление GitHub ($remoteLabel)"
                            $LblUpdateInfo.Text = "Обновление установится автоматически с сохранением вашего tools.json."
                            if ($BrdUpdate.Visibility -ne [System.Windows.Visibility]::Visible) {
                                $BrdUpdate.Visibility = [System.Windows.Visibility]::Visible
                                Invoke-PanelReveal $BrdUpdate -8
                            }
                        } elseif ($script:UpdateCheckManual) {
                            $LblProgressTask.Text = "Найдена $remoteLabel на GitHub, но в релизе ещё нет файлов обновления."
                        }
                    }
                } catch {
                    if ($script:UpdateCheckManual) { $LblProgressTask.Text = "Ошибка разбора ответа GitHub: $($_.Exception.Message)" }
                }
            }
        }

        if (Test-Path $StatusPath) {
            try {
                $st = Get-Content $StatusPath -Raw -Encoding UTF8 | ConvertFrom-Json
                $PrgBuild.Value = [double]$st.percent
                $LblProgressPct.Text = "$($st.percent)%"
                if ($null -ne $st.itemPercent) {
                    $PrgItem.Value = [double]$st.itemPercent
                    $LblItemPct.Text = "$($st.itemPercent)%"
                }
                if ($st.current) {
                    $LblCurrentApp.Text = [string]$st.current
                }
                $stgCode = if ($st.stage) { [string]$st.stage } else { 'prepare' }
                $stState = if ($st.state) { [string]$st.state } else { 'running' }
                Update-StagePills $stgCode $stState

                $dlVal = if ($st.downloadedMb) { [double]$st.downloadedMb } else { 0 }
                $totVal = if ($st.totalMb) { [double]$st.totalMb } else { 0 }
                $spdVal = if ($st.speedMbps) { [double]$st.speedMbps } else { 0 }
                $stgTxt = if ($st.stageText) { [string]$st.stageText } else { 'Обработка' }

                $statsParts = @($stgTxt)
                if ($dlVal -gt 0 -or $totVal -gt 0) {
                    $dlStr = if ($totVal -gt 0) { "{0:N1} / {1:N1} МБ" -f $dlVal, $totVal } else { "{0:N1} МБ" -f $dlVal }
                    $statsParts += $dlStr
                }
                if ($spdVal -gt 0) {
                    $statsParts += ("{0:N1} МБ/с" -f $spdVal)
                }
                $LblCurrentStats.Text = ($statsParts -join ' · ')

                if ($st.lastError) {
                    $LblBuildError.Text = "Последняя ошибка: $($st.lastError)"
                    $BrdBuildError.Visibility = [System.Windows.Visibility]::Visible
                } elseif ($stState -eq 'completed' -or $stState -eq 'cancelled') {
                    $BrdBuildError.Visibility = [System.Windows.Visibility]::Collapsed
                }

                if ($stState -eq 'paused') {
                    Set-DownloadAnim $false
                    $LblProgressTask.Text = "На паузе ($($st.doneCount)/$($st.totalCount)) — можно выключать компьютер."
                } elseif ($stState -eq 'cancelled') {
                    Set-DownloadAnim $false
                    $LblProgressTask.Text = "Отменено пользователем ($($st.doneCount)/$($st.totalCount))."
                } elseif ($stState -eq 'error') {
                    Set-DownloadAnim $false
                    $LblProgressTask.Text = "Ошибка сборки — нажмите «Открыть лог» для подробностей."
                } elseif ($stState -eq 'completed') {
                    Set-DownloadAnim $false
                    $LblProgressTask.Text = "Сборка полностью завершена ($($st.doneCount)/$($st.totalCount))!"
                } else {
                    Set-DownloadAnim $true
                    $LblProgressTask.Text = "Модуль $($st.doneCount)/$($st.totalCount) · обновлено $($st.updatedAt)"
                }
            } catch {}
        }

        if ($script:BuildProcess -ne $null) {
            Pump-BuildOutput
            if (-not $script:BuildProcess.HasExited -and $script:CancelRequestedAt -ne $null) {
                if (([DateTime]::UtcNow - $script:CancelRequestedAt).TotalSeconds -ge 2.2) {
                    try { & taskkill.exe /PID $script:BuildProcess.Id /T /F *> $null } catch {}
                    $script:CancelRequestedAt = $null
                    Add-BuildLogLine '! Сборка принудительно остановлена пользователем.'
                    $LblCurrentApp.Text = 'Сборка отменена'
                    $LblCurrentStats.Text = 'Операция остановлена пользователем'
                    Update-StagePills 'prepare' 'cancelled'
                    Set-DownloadAnim $false
                }
            }
            if ($script:BuildProcess.HasExited) {
                for ($k = 0; $k -lt 40 -and ($script:OutTask -ne $null -or $script:ErrTask -ne $null); $k++) {
                    if ($script:OutTask -ne $null) { try { [void]$script:OutTask.Wait(100) } catch {} }
                    if ($script:ErrTask -ne $null) { try { [void]$script:ErrTask.Wait(100) } catch {} }
                    Pump-BuildOutput
                }
                $exitCode = $script:BuildProcess.ExitCode
                Set-DownloadAnim $false
                if ($script:CancelRequestedAt -ne $null) {
                    Update-StagePills 'prepare' 'cancelled'
                    $LblCurrentApp.Text = 'Сборка отменена'
                    $LblCurrentStats.Text = 'Операция остановлена пользователем'
                    $LblProgressTask.Text = 'Сборка отменена.'
                } elseif ($exitCode -ne 0 -and $exitCode -ne $null) {
                    Update-StagePills 'download' 'error'
                    $LblProgressTask.Text = "Сборка завершилась с ошибкой (код $exitCode). Нажмите «Открыть лог»."
                    if (-not $LblBuildError.Text) {
                        $LblBuildError.Text = "Процесс завершился с кодом $exitCode — подробности в build.log (кнопка «Открыть лог»)."
                        $BrdBuildError.Visibility = [System.Windows.Visibility]::Visible
                    }
                }
                $script:BuildProcess = $null
                $script:OutTask = $null
                $script:ErrTask = $null
                $script:CancelRequestedAt = $null
                $BtnRun.IsEnabled = $true
                $BtnPause.IsEnabled = $false
                $BtnCancel.IsEnabled = $false
                Refresh-ResumeBanner
            }
        }
    })
    $Timer.Start()

    $autoChk = if ($cfg.updates -and $null -ne $cfg.updates.auto_check) { [bool]$cfg.updates.auto_check } else { $true }
    if ($autoChk) {
        Check-GitHubUpdatesAsync $false
    }

    $Window.Add_Closing({
        param($s, $e)
        if ($script:BuildProcess -ne $null -and -not $script:BuildProcess.HasExited) {
            $r = [System.Windows.MessageBox]::Show('Сборка ещё идёт. Остановить её и закрыть программу?', 'ServiceUSB Builder PRO', 'YesNo', 'Question')
            if ($r -ne 'Yes') { $e.Cancel = $true; return }
            try { & taskkill.exe /PID $script:BuildProcess.Id /T /F | Out-Null } catch {}
        }
    })

    $Window.ShowDialog() | Out-Null
    $Timer.Stop()
} catch {
    $errText = $_.Exception.ToString()
    try {
        [System.Windows.MessageBox]::Show("Ошибка запуска ServiceUSB Builder PRO:\`n\`n$errText", 'ServiceUSB Builder PRO', 'OK', 'Error') | Out-Null
    } catch {
        Write-Host ""
        Write-Host "[ОШИБКА ЗАПУСКА GUI]" -ForegroundColor Red
        Write-Host $errText -ForegroundColor Yellow
        Read-Host "Нажмите Enter для выхода"
    }
    exit 1
}
`);
}

export function generateBuildExePs1(buildOptions: BuildOptions): string {
  const appVersion = escapePsSingle(buildOptions.appVersion || '2.1.0');
  return toWindowsPs1(`# =====================================================================
#  Компилятор ServiceUSB-Builder.exe (через PS2EXE)
#  Работает и локально на Windows, и автоматически в GitHub Actions
# =====================================================================
param(
    [string]$Version = '${appVersion}',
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
[System.IO.File]::WriteAllText($compiledInput, ($bootstrap + "\`r\`n" + $guiBody), $enc)

$exeOut = Join-Path $Here $OutputExe
$ver4 = if ($Version -match '^\\d+\\.\\d+\\.\\d+$') { "$Version.0" } else { '2.1.0.0' }

Invoke-ps2exe -inputFile $compiledInput -outputFile $exeOut -noConsole -STA -requireAdmin -supportOS -longPaths -title 'ServiceUSB Studio PRO' -description 'ServiceUSB Studio PRO — Сборщик флешки сервисника' -version $ver4
Remove-Item $compiledInput -Force -ErrorAction SilentlyContinue

$zipOut = Join-Path $Here 'ServiceUSB-Builder-Portable.zip'
if (Test-Path $zipOut) { Remove-Item $zipOut -Force }
$packFiles = @($exeOut, $buildSrc, $toolsSrc, $guideSrc, (Join-Path $Here 'Start-GUI.bat'), (Join-Path $Here 'Start.bat'), (Join-Path $Here 'README.txt')) | Where-Object { Test-Path $_ }
Compress-Archive -Path $packFiles -DestinationPath $zipOut -Force

Write-Host "Готово!" -ForegroundColor Green
Write-Host "  EXE: $exeOut" -ForegroundColor White
Write-Host "  ZIP: $zipOut" -ForegroundColor White
`);
}

export function generateStartBat(): string {
  return toWindowsCrlf(`@echo off
title ServiceUSB Builder PRO
cd /d "%~dp0"
set "PS_EXE=powershell.exe"
if exist "%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe" set "PS_EXE=%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe"
net session >nul 2>&1
if %errorlevel% neq 0 (
  set "SELF_BAT=%~f0"
  set "SELF_DIR=%~dp0"
  "%PS_EXE%" -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -Verb RunAs -FilePath $env:SELF_BAT -WorkingDirectory $env:SELF_DIR"
  exit /b
)
"%PS_EXE%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Build-ServiceUSB.ps1"
if %errorlevel% neq 0 (
  echo.
  echo [ERROR] Script exited with code %errorlevel%.
  pause
)
`);
}

export function generateStartGuiBat(): string {
  return toWindowsCrlf(`@echo off
title ServiceUSB Builder PRO
cd /d "%~dp0"
set "PS_EXE=powershell.exe"
if exist "%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe" set "PS_EXE=%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe"
net session >nul 2>&1
if %errorlevel% neq 0 (
  set "SELF_BAT=%~f0"
  set "SELF_DIR=%~dp0"
  "%PS_EXE%" -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -Verb RunAs -FilePath $env:SELF_BAT -WorkingDirectory $env:SELF_DIR"
  exit /b
)
"%PS_EXE%" -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0ServiceUSB-GUI.ps1"
if %errorlevel% neq 0 (
  echo.
  echo [ERROR] GUI exited with code %errorlevel%.
  pause
)
`);
}

export function generateReadmeTxt(): string {
  return toWindowsCrlf(`ФЛЕШКА СЕРВИСНИКА PRO v2.1 — автоматический сборщик

ВОЗМОЖНОСТИ ПРОДУКТА:
1. Автоматизированы ручные загрузки:
   - Windows 10 и Windows 11 ISO качаются напрямую через Fido.ps1.
   - GPU-Z, FurMark, DDU качаются через встроенный winget download.
   - AIDA64, Clonezilla, OCCT, WhoCrashed качаются напрямую/скрейпингом.
   - Sergei Strelec WinPE автоматически качается через портативный aria2c (без раздачи).
   - Microsoft Office 2021 и Office 2024 LTSC качаются как полный офлайн-пакет через ODT (вместе с Установить_Офлайн.cmd).
   - Подкачка нужных драйверпаков SDI / SDIO (LAN, WLAN, Chipset, NVMe или полный пак) полностью автоматизирована.
2. Встроенный офлайн-справочник диагноста:
   - Внутри архива и в корне готовой флешки лежит приложение «Справочник сервисника.html» (+ «Открыть справочник.cmd»).
   - Описывает частые неисправности (BSOD, диски, перегрев, вирусы, установка ОС/Office) и пошаговую работу софтом с флешки.
3. Режим паузы и продолжения на следующий день:
   - Нажмите «Пауза» в окне GUI или клавишу [P] в консоли.
   - Программа сохранит недокачанные .part / .aria2 файлы и чекпоинт (_Builder\\session.json).
   - После выключения и включения компьютера просто откройте ServiceUSB-Builder.exe / Start-GUI.bat и нажмите «Продолжить с места паузы».
4. Сборка в EXE и автообновление с GitHub:
   - GitHub Actions автоматически собирает ServiceUSB-Builder-Pro.exe (и при необходимости Build-EXE.ps1 для локальной сборки).
   - Лаунчер сам обновляет и .exe, и скрипты с GitHub с сохранением вашего tools.json.
5. Система уведомлений о готовности:
   - Системный Windows Toast, звук / голосовое оповещение, Telegram-бот, ntfy.sh или Webhook.

КАК ЗАПУСТИТЬ:
1. Запусти готовый ServiceUSB-Builder-Pro.exe (из GitHub Releases) или распакуй ZIP и запусти Start-GUI.bat.
2. Подтверди права администратора (UAC), выбери режим (2 — на флешку Ventoy, 4 — в папку на ПК) и нажми «Запустить сборку».
`);
}

export function generateFullBundle(
  tools: ToolEntry[],
  niniteApps: string[],
  buildOptions: BuildOptions,
  notifications: NotificationSettings,
  driverSettings: DriverPackSettings = DEFAULT_DRIVER_SETTINGS
): GeneratedBundle {
  return {
    toolsJson: generateToolsJson(tools, niniteApps, buildOptions, notifications, driverSettings),
    buildPs1: generateBuildPs1(buildOptions, notifications, driverSettings),
    guiPs1: generateGuiPs1(buildOptions),
    buildExePs1: generateBuildExePs1(buildOptions),
    startBat: generateStartBat(),
    startGuiBat: generateStartGuiBat(),
    readmeTxt: generateReadmeTxt(),
    handbookHtml: generateStandaloneHandbookHtml(),
  };
}
