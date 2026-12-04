# ==========================================================
#  Флешка сервисника — сборка в один клик
#  Ventoy + загрузочные ISO + портативные утилиты + установщики
#  Запускать через Start.bat (сам попросит права администратора)
# ==========================================================

$ErrorActionPreference = 'Stop'
$ProgressPreference    = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Here    = Split-Path -Parent $MyInvocation.MyCommand.Path
$UA      = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36'
$HasCurl = [bool](Get-Command curl.exe -ErrorAction SilentlyContinue)

Get-ChildItem $Here -Recurse | Unblock-File -ErrorAction SilentlyContinue

function Say($text, $color = 'Gray') { Write-Host $text -ForegroundColor $color }
function Title($text) { Say ''; Say ('=' * 60) 'DarkCyan'; Say "  $text" 'Cyan'; Say ('=' * 60) 'DarkCyan' }

function Ask-YesNo($question, $default = $true) {
    $hint = if ($default) { '[Д/н]' } else { '[д/Н]' }
    $a = Read-Host "$question $hint"
    if ([string]::IsNullOrWhiteSpace($a)) { return $default }
    return ($a -match '^(д|y|да|yes)')
}

# ---------- загрузка ----------
function Test-IsHtml($file) {
    $fs = [IO.File]::OpenRead($file)
    try { $buf = New-Object byte[] 512; $n = $fs.Read($buf, 0, 512) } finally { $fs.Close() }
    $head = [Text.Encoding]::ASCII.GetString($buf, 0, $n).TrimStart().ToLower()
    return ($head.StartsWith('<!doctype html') -or $head.StartsWith('<html') -or $head.StartsWith('<head'))
}

function Get-WebFile($url, $outFile) {
    $tmp = "$outFile.part"
    $lastErr = ''
    # Сначала как wget (SourceForge и т.п. отдают файл сразу), потом как браузер
    foreach ($agent in @('Wget/1.21.4', $UA)) {
        if (Test-Path $tmp) { Remove-Item $tmp -Force }
        try {
            if ($HasCurl) {
                & curl.exe -L --fail --retry 3 --retry-delay 3 --connect-timeout 30 -A $agent -o $tmp $url
                if ($LASTEXITCODE -ne 0) { throw "curl код $LASTEXITCODE" }
            } else {
                Invoke-WebRequest -Uri $url -OutFile $tmp -UserAgent $agent -UseBasicParsing
            }
            if ((Get-Item $tmp).Length -lt 10KB) { throw 'файл слишком маленький' }
            if (Test-IsHtml $tmp) { throw 'вместо файла пришла веб-страница' }
            Move-Item $tmp $outFile -Force
            return
        } catch { $lastErr = $_.Exception.Message }
    }
    if (Test-Path $tmp) { Remove-Item $tmp -Force }
    throw $lastErr
}

function Get-GithubAsset($repo, $pattern) {
    $rel = Invoke-RestMethod "https://api.github.com/repos/$repo/releases/latest" -Headers @{ 'User-Agent' = 'ServiceUSB-Builder' }
    $asset = $rel.assets | Where-Object { $_.name -match $pattern } | Select-Object -First 1
    if (-not $asset) { throw "в релизе $($rel.tag_name) нет файла по маске $pattern" }
    return @{ Url = $asset.browser_download_url; File = $asset.name; Version = $rel.tag_name }
}

function Get-ScrapedLink($page, $pattern, $base) {
    $html = (Invoke-WebRequest -Uri $page -UserAgent $UA -UseBasicParsing).Content
    $found = @([regex]::Matches($html, $pattern) | ForEach-Object { $_.Value } | Select-Object -Unique)
    if ($found.Count -eq 0) { throw 'ссылка на странице не найдена (сайт изменился)' }
    # если на странице несколько версий — берём самую новую
    $link = $found | Sort-Object { [regex]::Replace($_, '\d+', { param($x) $x.Value.PadLeft(8, '0') }) } -Descending | Select-Object -First 1
    if ($link -notmatch '^https?://') { $link = $base.TrimEnd('/') + '/' + $link.TrimStart('/') }
    $file = [IO.Path]::GetFileName(($link -split '\?')[0])
    return @{ Url = $link; File = $file; Version = $file }
}

# ---------- выбор режима ----------
Clear-Host
Title 'ФЛЕШКА СЕРВИСНИКА — сборщик'
Say ''
Say '  1 — Новая флешка: установить Ventoy (ВСЁ НА ФЛЕШКЕ СОТРЁТСЯ) и скачать программы' 'White'
Say '  2 — Флешка уже с Ventoy: скачать / обновить программы (данные не трогаются)' 'White'
Say '  3 — Обновить только сам Ventoy на флешке (данные не трогаются)' 'White'
Say '  4 — Скачать всё в папку на компьютере (без флешки)' 'White'
Say '  0 — Выход' 'White'
$mode = Read-Host "`nВыбери режим"
if ($mode -eq '0' -or $mode -notmatch '^[1-4]$') { exit }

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
    $exe = Get-ChildItem $ex -Recurse -Filter 'Ventoy2Disk.exe' |
           Where-Object { $_.DirectoryName -notmatch 'altexe' } | Select-Object -First 1
    if (-not $exe) { throw 'Ventoy2Disk.exe не найден в архиве' }
    Say "Ventoy $($a.Version) готов" 'Green'
    return $exe.FullName
}

function Select-UsbDisk {
    $disks = @(Get-Disk | Where-Object { $_.BusType -eq 'USB' -and -not $_.IsSystem -and -not $_.IsBoot })
    if ($disks.Count -eq 0) { throw 'USB-флешки не найдены. Вставь флешку и запусти снова.' }
    Say "`nНайденные USB-диски:" 'Cyan'
    foreach ($d in $disks) {
        $letters = (Get-Partition -DiskNumber $d.Number -ErrorAction SilentlyContinue |
                    Where-Object DriveLetter | ForEach-Object { "$($_.DriveLetter):" }) -join ' '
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
    $p = Start-Process -FilePath $exe -ArgumentList (@('VTOYCLI') + $args2 + @("/PhyDrive:$diskNumber")) -WorkingDirectory $vdir -Wait -PassThru
    $done = Join-Path $vdir 'cli_done.txt'
    $ok = (Test-Path $done) -and ((Get-Content $done -Raw).Trim() -eq '0')
    if (-not $ok) {
        $log = Join-Path $vdir 'cli_log.txt'
        if (Test-Path $log) { Say (Get-Content $log -Tail 15 | Out-String) 'DarkGray' }
        throw 'Ventoy завершился с ошибкой (лог выше). Закрой Проводник/программы, открытые на флешке, и попробуй снова.'
    }
}

function Get-VentoyLetter($diskNumber) {
    for ($i = 0; $i -lt 20; $i++) {
        Update-HostStorageCache -ErrorAction SilentlyContinue
        $part = Get-Partition -DiskNumber $diskNumber -ErrorAction SilentlyContinue |
                Sort-Object Size -Descending | Select-Object -First 1
        if ($part -and $part.DriveLetter) { return "$($part.DriveLetter):" }
        if ($part -and $i -eq 5) { $part | Add-PartitionAccessPath -AssignDriveLetter -ErrorAction SilentlyContinue }
        Start-Sleep 2
    }
    throw 'Не удалось получить букву раздела флешки. Открой её в Проводнике и запусти режим 2.'
}

$Target = $null
try {
    switch ($mode) {
        '1' {
            $disk = Select-UsbDisk
            Say ("`nВНИМАНИЕ: диск [{0}] {1} ({2:N1} ГБ) будет ПОЛНОСТЬЮ СТЁРТ." -f $disk.Number, $disk.FriendlyName, ($disk.Size / 1GB)) 'Red'
            $c = Read-Host 'Чтобы продолжить, напиши СТЕРЕТЬ'
            if ($c -ne 'СТЕРЕТЬ') { Say 'Отменено.' 'Yellow'; exit }
            $gpt = Ask-YesNo 'Разметка GPT? (Нет = MBR, лучше для старых ПК)' $false
            $exe = Get-Ventoy
            $vargs = @('/I', '/NOUSBCheck')
            if ($gpt) { $vargs += '/GPT' }
            Say "`nУстанавливаю Ventoy (Secure Boot включён)..." 'Yellow'
            Invoke-Ventoy $exe $disk.Number $vargs
            Start-Sleep 5
            $Target = Get-VentoyLetter $disk.Number
            try { Set-Volume -DriveLetter $Target[0] -NewFileSystemLabel 'SERVICE' } catch {}
            Say "Ventoy установлен, флешка: $Target" 'Green'
        }
        '2' {
            $vols = @(Get-Volume | Where-Object { $_.DriveType -eq 'Removable' -and $_.DriveLetter -and $_.Size -gt 1GB })
            foreach ($v in $vols) { Say ("  {0}:  {1}  {2:N1} ГБ, свободно {3:N1} ГБ" -f $v.DriveLetter, $v.FileSystemLabel, ($v.Size / 1GB), ($v.SizeRemaining / 1GB)) 'White' }
            $l = (Read-Host "`nБуква флешки с Ventoy (например D)").Trim().TrimEnd(':').ToUpper()
            if (-not (Test-Path "${l}:\")) { throw "Диск ${l}: не найден" }
            $Target = "${l}:"
        }
        '3' {
            $disk = Select-UsbDisk
            $exe = Get-Ventoy
            Say "`nОбновляю Ventoy..." 'Yellow'
            Invoke-Ventoy $exe $disk.Number @('/U')
            Say 'Ventoy обновлён, файлы на флешке целы.' 'Green'
            Read-Host "`nEnter — выход"; exit
        }
        '4' {
            $def = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ServiceUSB'
            $p = Read-Host "Папка для загрузки [Enter = $def]"
            if ([string]::IsNullOrWhiteSpace($p)) { $p = $def }
            New-Item -ItemType Directory $p -Force | Out-Null
            $Target = $p.TrimEnd('\')
        }
    }
} catch {
    Say "`nОШИБКА: $($_.Exception.Message)" 'Red'
    Read-Host "`nEnter — выход"; exit 1
}

# ---------- скачивание программ ----------
$cfg      = Get-Content (Join-Path $Here 'tools.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$stateDir = Join-Path $Target '_Builder'
New-Item -ItemType Directory $stateDir -Force | Out-Null
$stateFile = Join-Path $stateDir 'versions.json'
$state = @{}
if (Test-Path $stateFile) {
    (Get-Content $stateFile -Raw -Encoding UTF8 | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $state[$_.Name] = $_.Value }
}
$work = Join-Path $env:TEMP 'ServiceUSB-work'
New-Item -ItemType Directory $work -Force | Out-Null

$RefreshDays = if ($cfg.refresh_days) { [int]$cfg.refresh_days } else { 30 }
$tools  = @($cfg.tools | Where-Object { $_.enabled })
$ok = @(); $skipped = @(); $failed = @(); $manual = @()

Title "Скачиваю программы в $Target ($($tools.Count) шт.)"

$i = 0
foreach ($t in $tools) {
    $i++
    $dest = Join-Path $Target $t.folder
    Say ("`n[{0}/{1}] {2}" -f $i, $tools.Count, $t.name) 'Cyan'

    if ($t.type -eq 'manual') { $manual += $t; Say '  вручную — добавлю в список' 'DarkYellow'; continue }

    try {
        switch ($t.type) {
            'github' { $info = Get-GithubAsset $t.repo $t.asset }
            'scrape' { $info = Get-ScrapedLink $t.page $t.regex $t.base }
            'direct' { $info = @{ Url = $t.url; File = $t.file; Version = 'direct' } }
            'ninite' { $info = @{ Url = "https://ninite.com/$($cfg.ninite_apps)/ninite.exe"; File = "Ninite ($($cfg.ninite_apps)).exe"; Version = $cfg.ninite_apps } }
            default  { throw "неизвестный тип $($t.type)" }
        }

        $marker = $state[$t.name]
        $isZip  = $t.extract -and ($info.File -match '\.zip$')
        if ($isZip -and $t.pick)  { $present = @(Get-ChildItem $dest -Filter $t.pick -File -ErrorAction SilentlyContinue).Count -gt 0 }
        elseif ($isZip)           { $present = Test-Path (Join-Path $dest $t.name) }
        else                      { $present = Test-Path (Join-Path $dest $info.File) }
        $today = Get-Date -Format 'yyyy-MM-dd'
        if ($info.Version -eq 'direct') {
            $same = $false
            if ($marker -match '^direct:(\d{4}-\d{2}-\d{2})$') {
                $same = ((Get-Date) - [datetime]$Matches[1]).TotalDays -lt $RefreshDays
            }
            $info.Version = "direct:$today"
        } else { $same = ($marker -eq $info.Version) }
        if ($present -and $same -and -not $t.always) {
            Say "  уже актуально ($marker)" 'DarkGreen'; $skipped += $t.name; continue
        }

        New-Item -ItemType Directory $dest -Force | Out-Null
        $dl = if ($isZip) { Join-Path $work $info.File } else { Join-Path $dest $info.File }
        Say "  $($info.Url)" 'DarkGray'
        Get-WebFile $info.Url $dl

        if ($isZip) {
            $ex = Join-Path $work ([IO.Path]::GetFileNameWithoutExtension($info.File))
            if (Test-Path $ex) { Remove-Item $ex -Recurse -Force }
            Expand-Archive $dl $ex -Force
            if ($t.pick) {
                Get-ChildItem $ex -Recurse -File -Filter $t.pick | ForEach-Object { Copy-Item $_.FullName $dest -Force }
            } else {
                $sub = Join-Path $dest $t.name
                if (Test-Path $sub) { Remove-Item $sub -Recurse -Force }
                New-Item -ItemType Directory $sub -Force | Out-Null
                Copy-Item (Join-Path $ex '*') $sub -Recurse -Force
            }
            Remove-Item $ex -Recurse -Force; Remove-Item $dl -Force
        }

        if ($t.note) { $t.note | Set-Content (Join-Path $dest "$($t.name) - прочти.txt") -Encoding UTF8 }
        $state[$t.name] = $info.Version
        $state | ConvertTo-Json | Set-Content $stateFile -Encoding UTF8
        Say '  готово' 'Green'; $ok += $t.name
    } catch {
        Say "  не скачалось: $($_.Exception.Message)" 'Red'
        $failed += $t
    }
}

# ---------- пак драйверов SDIO ----------
$sdio = Get-ChildItem (Join-Path $Target 'Drivers') -Recurse -Filter 'SDIO_x64*.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
if ($sdio) {
    Say ''
    if (Ask-YesNo 'Открыть SDIO, чтобы скачать офлайн-пак драйверов (~40 ГБ)?' $false) {
        Say 'В окне SDIO: нажми "Доступны обновления" -> "Выделить всё" -> "ОК" и дождись загрузки, потом закрой SDIO.' 'Yellow'
        Start-Process $sdio.FullName -WorkingDirectory $sdio.DirectoryName -Wait
    }
}

# ---------- служебные файлы на флешке ----------
if ((Resolve-Path $Here).Path.TrimEnd('\') -ne (Resolve-Path $stateDir).Path.TrimEnd('\')) {
    Copy-Item (Join-Path $Here '*') $stateDir -Recurse -Force -Exclude 'versions.json'
}

$todo = @($manual) + @($failed)
$todoFile = Join-Path $Target 'СКАЧАТЬ ВРУЧНУЮ.txt'
if ($todo.Count -gt 0) {
    $lines = @('Эти программы нужно скачать вручную (официальные страницы):', '')
    foreach ($t in $todo) {
        $lines += "• $($t.name)  ->  папка $($t.folder)"
        $lines += "  $($t.page)"
        if ($t.note) { $lines += "  $($t.note)" }
        $lines += ''
    }
    $lines | Set-Content $todoFile -Encoding UTF8
} elseif (Test-Path $todoFile) { Remove-Item $todoFile -Force }

# ---------- итог ----------
Title 'ГОТОВО'
Say "  Скачано/обновлено: $($ok.Count)" 'Green'
Say "  Уже было актуально: $($skipped.Count)" 'DarkGreen'
if ($failed.Count) { Say "  Не скачалось: $($failed.Count) — $((($failed | ForEach-Object name) -join ', '))" 'Red' }
if ($manual.Count) { Say "  Вручную: $($manual.Count) — $((($manual | ForEach-Object name) -join ', '))" 'Yellow' }
if ($todo.Count) {
    Say "`n  Список со ссылками: $todoFile" 'White'
    if (Ask-YesNo '  Открыть эти страницы в браузере?' $true) {
        foreach ($t in $todo) { Start-Process $t.page; Start-Sleep -Milliseconds 400 }
    }
}
Say "`n  Повторный запуск (режим 2) докачает только то, что обновилось." 'Gray'
Say '  Сборщик скопирован на флешку в папку _Builder.' 'Gray'
Read-Host "`nEnter — выход"
