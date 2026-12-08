import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  DEFAULT_BUILD_OPTIONS,
  DEFAULT_DRIVER_SETTINGS,
  DEFAULT_NOTIFICATION_SETTINGS,
  DEFAULT_TOOLS,
} from '../data/defaultCatalog';
import { generateFullBundle } from './scriptGenerator';

describe('scriptGenerator', () => {
  it('generates valid tools.json with upgraded strategies, driver_packs, and notifications config', () => {
    const bundle = generateFullBundle(
      DEFAULT_TOOLS,
      ['chrome', '7zip', 'vlc'],
      DEFAULT_BUILD_OPTIONS,
      {
        ...DEFAULT_NOTIFICATION_SETTINGS,
        telegramEnabled: true,
        telegramBotToken: '123:ABC',
        telegramChatId: '99999',
      },
      DEFAULT_DRIVER_SETTINGS
    );

    const parsed = JSON.parse(bundle.toolsJson);
    const secrets = JSON.parse(bundle.secretsJson);
    assert.equal(parsed.ninite_apps, 'chrome-7zip-vlc');
    assert.equal(parsed.tools.length, DEFAULT_TOOLS.length);
    assert.equal(parsed.notifications.telegram_enabled, true);
    assert.equal(parsed.notifications.telegram_bot_token, undefined);
    assert.equal(parsed.notifications.telegram_chat_id, undefined);
    assert.equal(secrets.telegram_bot_token, '123:ABC');
    assert.equal(secrets.telegram_chat_id, '99999');
    assert.ok(!bundle.buildPs1.includes('123:ABC'));
    assert.equal(parsed.driver_packs.preset, 'network_essential');
    assert.ok(parsed.driver_packs.masks.includes('DP_LAN'));

    const win11 = parsed.tools.find((t: { name: string }) => t.name === 'Windows 11');
    assert.equal(win11.type, 'fido');
    const gpuz = parsed.tools.find((t: { name: string }) => t.name === 'GPU-Z');
    assert.equal(gpuz.type, 'winget');
    const sdi = parsed.tools.find((t: { name: string }) => t.name.includes('SDI Classic'));
    assert.ok(sdi);
    const office2021 = parsed.tools.find((t: { name: string }) => t.name.includes('Office 2021'));
    const office2024 = parsed.tools.find((t: { name: string }) => t.name.includes('Office 2024'));
    assert.equal(office2021.type, 'office');
    assert.equal(office2021.office_product_id, 'ProPlus2021Volume');
    assert.equal(office2024.type, 'office');
    assert.equal(office2024.office_product_id, 'ProPlus2024Volume');
  });

  it('includes curl -C - resume, Fido, Winget, Aria2, Office ODT, SDI/SDIO, Handbook HTML, and clean Пауза label', () => {
    const bundle = generateFullBundle(
      DEFAULT_TOOLS,
      ['chrome'],
      DEFAULT_BUILD_OPTIONS,
      DEFAULT_NOTIFICATION_SETTINGS,
      DEFAULT_DRIVER_SETTINGS
    );

    assert.match(bundle.buildPs1, /'-C', '-'/);
    assert.match(bundle.buildPs1, /Get-FidoWindowsUrl/);
    assert.match(bundle.buildPs1, /Invoke-WingetTool/);
    assert.match(bundle.buildPs1, /Invoke-Aria2Download/);
    assert.match(bundle.buildPs1, /Invoke-OfficeOfflineDownload/);
    assert.match(bundle.buildPs1, /Ensure-OfficeOdt/);
    assert.match(bundle.buildPs1, /Установить_Офлайн\.cmd/);
    assert.match(bundle.buildPs1, /Справочник сервисника\.html/);
    assert.match(bundle.buildPs1, /Открыть справочник\.cmd/);
    assert.match(bundle.buildPs1, /Invoke-DriverPackAutomation/);
    assert.match(bundle.buildPs1, /--select-file=/);
    assert.match(bundle.buildPs1, /Send-CompletionNotifications/);
    assert.match(bundle.buildPs1, /ToastNotificationManager/);
    assert.match(bundle.buildPs1, /api\.telegram\.org/);
    // Ensure UTF-8 BOM on PowerShell scripts and no PS7-only ternary operator
    assert.ok(bundle.buildPs1.startsWith('\uFEFF'));
    assert.ok(bundle.guiPs1.startsWith('\uFEFF'));
    assert.ok(!bundle.buildPs1.includes('$t.fido_win ?'));
    assert.match(bundle.buildPs1, /Save-SessionCheckpoint/);
    assert.match(bundle.buildPs1, /Test-PauseRequested/);
    assert.match(bundle.buildPs1, /Invoke-ProcessWithPause/);
    assert.match(bundle.buildPs1, /last-session\.json/);
    assert.match(bundle.guiPs1, /PresentationFramework/);
    assert.match(bundle.guiPs1, /DwmSetWindowAttribute/);
    assert.match(bundle.guiPs1, /PnlOverview/);
    assert.match(bundle.guiPs1, /DarkCombo/);
    assert.match(bundle.guiPs1, /BtnBrowseFolder/);
    assert.match(bundle.guiPs1, /BtnPause/);
    assert.match(bundle.guiPs1, /Content="Пауза"/);
    assert.ok(!bundle.guiPs1.includes('Пауза (выкл. ПК)'));
    assert.ok(!bundle.readmeTxt.includes('Пауза (выкл. ПК)'));
    assert.match(bundle.guiPs1, /BtnOpenHandbook/);
    assert.match(bundle.guiPs1, /BtnResumeSession/);
    assert.match(bundle.guiPs1, /BtnOpenFolder/);
    assert.match(bundle.guiPs1, /WinConsoleHelper/);
    assert.match(bundle.guiPs1, /SetCurrentProcessExplicitAppUserModelID/);
    assert.match(bundle.guiPs1, /\$Window\.Icon = \$iconFrame/);
    assert.match(bundle.guiPs1, /\$IconPngBase64/);
    assert.match(bundle.guiPs1, /Storyboard/);
    assert.match(bundle.guiPs1, /DoubleAnimation/);
    assert.match(bundle.guiPs1, /Invoke-PanelReveal/);
    assert.match(bundle.guiPs1, /BtnCheckUpdate/);
    assert.match(bundle.guiPs1, /BrdUpdate/);
    assert.match(bundle.guiPs1, /SUSB_BUILD_ID/);
    assert.match(bundle.guiPs1, /PendingUpdateSha/);
    assert.match(bundle.guiPs1, /\$tag -eq 'latest'/);
    assert.match(bundle.guiPs1, /DownloadStringTaskAsync/);
    assert.match(bundle.guiPs1, /TxtBuildLog/);
    assert.match(bundle.guiPs1, /Show-UsbPicker/);
    assert.match(bundle.guiPs1, /Pump-BuildOutput/);
    assert.match(bundle.guiPs1, /IsFaulted/);
    assert.match(bundle.guiPs1, /SUSB_GUI/);
    assert.match(bundle.buildPs1, /try \{ \[Console\]::OutputEncoding = \[System\.Text\.Encoding\]::UTF8 \} catch \{\}/);
    assert.match(bundle.buildPs1, /\$psi\.CreateNoWindow = \$IsGuiChild/);
    assert.match(bundle.buildPs1, /Ensure-7Zip/);
    assert.match(bundle.buildPs1, /Expand-AnyArchive/);
    assert.match(bundle.buildPs1, /Resolve-MajorGeeksUrl/);
    assert.match(bundle.buildPs1, /Resolve-WingetPkgUrl/);
    assert.ok(!bundle.buildPs1.includes('$pidVal:$chVal'));
    assert.match(bundle.buildPs1, /sourceforge\\\.net/);
    assert.match(bundle.buildPs1, /\/download/);
    assert.match(bundle.buildPs1, /\[int\]\$DiskNumber = -1/);
    assert.match(bundle.toolsJson, /sourceforge\.net\/projects\/crystaldiskinfo\/files\/latest\/download/);
    assert.match(bundle.toolsJson, /sourceforge\.net\/projects\/hwinfo\/rss/);
    assert.match(bundle.toolsJson, /free\.drweb\.ru\/download\+cureit\/gr\/\?lng=ru/);
    assert.match(bundle.toolsJson, /Malik-246\/ServiceUSB-Builder-Pro/);
    assert.match(bundle.buildExePs1, /Invoke-ps2exe/);
    assert.match(bundle.toolsJson, /"size_mb"/);
    assert.match(bundle.toolsJson, /"updates"/);
    assert.match(bundle.startBat, /SELF_BAT/);
    assert.match(bundle.startBat, /WorkingDirectory/);
    assert.match(bundle.startBat, /pause/);
    assert.match(bundle.startGuiBat, /ServiceUSB-GUI\.ps1/);
    assert.match(bundle.startGuiBat, /SELF_BAT/);
    assert.match(bundle.readmeTxt, /Start-GUI\.bat/);
    assert.match(bundle.readmeTxt, /session\.json/);
    assert.match(bundle.handbookHtml, /Справочник сервисника/);
    assert.match(bundle.handbookHtml, /CrystalDiskInfo/);
    assert.match(bundle.handbookHtml, /Office 2021/);

    // New telemetry, Schannel TLS/HTTP1.1, cancel.flag, live UI stage strip & modern Fluent icon checks
    assert.match(bundle.buildPs1, /--ssl-no-revoke/);
    assert.match(bundle.buildPs1, /--http1\.1/);
    assert.match(bundle.buildPs1, /cancel\.flag/);
    assert.match(bundle.buildPs1, /Test-CancelRequested/);
    assert.match(bundle.buildPs1, /Get-WatchBytes/);
    assert.match(bundle.buildPs1, /downloadedMb/);
    assert.match(bundle.buildPs1, /speedMbps/);
    assert.match(bundle.buildPs1, /itemPercent/);
    assert.match(bundle.buildPs1, /lastError/);
    assert.match(bundle.guiPs1, /BtnCancel/);
    assert.match(bundle.guiPs1, /BtnOpenLog/);
    assert.match(bundle.guiPs1, /BrdCurrentOp/);
    assert.match(bundle.guiPs1, /PrgItem/);
    assert.match(bundle.guiPs1, /RectSweep/);
    assert.match(bundle.guiPs1, /BrdBuildError/);
    assert.match(bundle.guiPs1, /StgPrepare/);
    assert.match(bundle.guiPs1, /StgDownload/);
    assert.match(bundle.guiPs1, /StgExtract/);
    assert.match(bundle.guiPs1, /StgDone/);
    assert.match(bundle.guiPs1, /iVBORw0KGgoAAAANSUhEUg/);
    assert.match(bundle.buildPs1, /Test-DownloadedFileIntegrity/);
    assert.match(bundle.buildPs1, /\$VerifyChecksums/);
    assert.match(bundle.buildPs1, /\$ParallelStreams/);
    assert.match(bundle.buildPs1, /secrets\.json/);
    assert.ok(!bundle.buildPs1.includes(`.Trim("'\\"')`));
    assert.match(bundle.buildPs1, /\.Trim\(\[char\]39, \[char\]34\)/);
    assert.match(bundle.buildPs1, /Find-Existing7Zip/);
    assert.match(bundle.buildPs1, /7z\\d\+-x64\\\.msi/);
    assert.match(bundle.buildPs1, /\$password = 'strelec'/);
    assert.match(bundle.buildPs1, /"-p\$password"/);
    assert.match(bundle.buildPs1, /archive\.org\/download\/Win11_24H2_Russian_x64/);
    assert.match(bundle.buildPs1, /PlatformArch x64/);
    assert.match(bundle.guiPs1, /ElpStageHalo/);
    assert.match(bundle.guiPs1, /ElpHaloScale/);
    assert.match(bundle.guiPs1, /Width="176" Height="176"/);
    assert.match(bundle.guiPs1, /ElpStageHalo" Width="8" Height="8"/);
    assert.match(bundle.buildPs1, /\$workingDir = ''/);
    assert.match(bundle.buildPs1, /download-odt\.xml/);
    assert.match(bundle.buildPs1, /SourcePath="\$safeSource"/);
    assert.match(bundle.buildPs1, /SDIO_Update\.torrent/);
    assert.match(bundle.buildPs1, /SDI_Update\.torrent/);
    assert.match(bundle.buildPs1, /Expand-DriverMaskList/);
    assert.match(bundle.buildPs1, /DP_Net/);
    assert.match(bundle.buildPs1, /DP_System/);
    assert.match(bundle.buildPs1, /--index-out=/);
    assert.match(bundle.buildPs1, /\$blocks = @\(\$hdr -split/);
    assert.match(bundle.buildPs1, /\[\^"''<>\\r\\n\]\+\?/);
    assert.match(bundle.toolsJson, /FinalWire\.AIDA64\.Extreme/);
    assert.match(bundle.toolsJson, /driveroff/);
    assert.ok(!bundle.buildPs1.includes('dl.bobpony.com'));
    assert.match(bundle.buildPs1, /Invoke-FastIsoDownload/);
    assert.match(bundle.buildPs1, /Ensure-EsdDecrypter/);
    assert.match(bundle.buildPs1, /Resolve-MicrosoftMctEsd/);
    assert.match(bundle.buildPs1, /Invoke-MicrosoftEsdToIso/);
    assert.match(bundle.buildPs1, /LinkID=2156292/);
    assert.match(bundle.buildPs1, /LinkId=841361/);
    assert.match(bundle.buildPs1, /esd-decrypter-wimlib/);
    assert.match(bundle.buildPs1, /DecryptConfig\.ini/);
    assert.match(bundle.buildPs1, /Win11_24H2_Russian_x64_archive\.torrent/);
    assert.match(bundle.buildPs1, /download\.geo\.drweb\.com\/pub\/drweb\/livedisk\/drweb-livedisk-900-cd\.iso/);
    assert.match(bundle.buildPs1, /System\.Net\.HttpWebRequest/);
    assert.match(bundle.buildPs1, /Write-OfficeLauncherFiles/);
    assert.match(bundle.buildPs1, /AllowCdnFallback="FALSE"/);
    assert.match(bundle.buildPs1, /<Updates Enabled="FALSE" \/>/);
    assert.match(bundle.buildPs1, /Write-Utf8NoBom \$xmlPath \$xmlContent/);
    assert.match(bundle.buildPs1, /Write-Utf8NoBom \$dlXmlPath \$dlXmlContent/);
    assert.match(bundle.buildPs1, /susb-office-install\.xml/);
    assert.match(bundle.buildPs1, /decrypt-auto\.cmd/);
    assert.match(bundle.buildPs1, /decrypt-run\.log/);
    assert.match(bundle.buildPs1, /run-esd\.cmd/);
    assert.match(bundle.buildPs1, /Unblock-File -Path \$esdPath/);
    assert.match(bundle.buildPs1, /\$base -notmatch '\^\[A-Za-z\]/);
    assert.match(bundle.buildPs1, /if defined qmsg \(exit \/b 0\)/);
    assert.match(bundle.buildPs1, /\$hasCompletedIso/);
    assert.match(bundle.guiPs1, /MinHeight="142"/);
    assert.match(bundle.guiPs1, /x:Name="ExpBuildLog"/);
    assert.match(bundle.guiPs1, /Add_SizeChanged/);
    assert.match(bundle.buildPs1, /Test-ToolPresentOnDisk/);
    assert.match(bundle.buildPs1, /Get-ToolStoredDaysOld/);
    assert.match(bundle.buildPs1, /--auto-save-interval=5/);
    assert.match(bundle.buildPs1, /--allow-overwrite=false/);
    assert.match(bundle.buildPs1, /уже скачано до паузы/);
    assert.match(bundle.guiPs1, /Продолжение паузы/);
    assert.match(bundle.guiPs1, /_Builder\\session\.json/);
    assert.match(bundle.buildPs1, /Invoke-Aria2Http/);
    assert.match(bundle.buildPs1, /--min-split-size=1M/);
    assert.match(bundle.buildPs1, /--disk-cache=64M/);
    assert.match(bundle.buildPs1, /--file-allocation=none/);
    assert.match(bundle.guiPs1, /x:Name="CmbStreams"/);
    assert.equal(JSON.parse(bundle.toolsJson).engine.parallel_streams, 8);
  });
});

