import { DEFAULT_DRIVER_SETTINGS, DRIVER_PACK_CATEGORIES } from '../data/defaultCatalog';
import {
  BuildOptions,
  DriverPackSettings,
  NotificationSettings,
  ToolEntry,
} from '../types/serviceUsb';
import { generateStandaloneHandbookHtml } from './handbookGenerator';
import { PS_TEMPLATES } from './templateLoader';

export interface GeneratedBundle {
  toolsJson: string;
  secretsJson: string;
  buildPs1: string;
  guiPs1: string;
  buildExePs1: string;
  startBat: string;
  startGuiBat: string;
  readmeTxt: string;
  handbookHtml: string;
}

function escapePsSingle(value: string): string {
  return (value || '').replace(/'/g, "''");
}

function escapeXmlAttr(value: string): string {
  return (value || '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

function toWindowsPs1(content: string): string {
  const crlf = content.replace(/\r?\n/g, '\r\n');
  return crlf.startsWith('\uFEFF') ? crlf : `\uFEFF${crlf}`;
}

function toWindowsCrlf(content: string): string {
  return content.replace(/\r?\n/g, '\r\n');
}

function applyTemplateTokens(template: string, tokens: Record<string, string>): string {
  let result = template;
  for (const [token, value] of Object.entries(tokens)) {
    result = result.replaceAll(token, () => value);
  }
  return result;
}

export function generateSecretsJson(notifications: NotificationSettings): string {
  const payload = {
    telegram_bot_token: (notifications.telegramBotToken || '').trim(),
    telegram_chat_id: (notifications.telegramChatId || '').trim(),
    webhook_url: (notifications.webhookUrl || '').trim(),
  };
  return JSON.stringify(payload, null, 2);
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
      ntfy_enabled: notifications.ntfyEnabled,
      ntfy_topic: notifications.ntfyTopic,
      webhook_enabled: notifications.webhookEnabled,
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
      if (t.sha256) entry.sha256 = t.sha256;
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
  const rendered = applyTemplateTokens(PS_TEMPLATES.buildPs1, {
    __REFRESH_DAYS__: String(buildOptions.refreshDays ?? 7),
    __RESUME_CURL__: String(Boolean(buildOptions.resumeWithCurl)),
    __USE_ARIA2__: String(Boolean(buildOptions.useAria2ForLargeFiles)),
    __VERIFY_CHECKSUMS__: String(Boolean(buildOptions.verifyChecksums)),
    __PARALLEL_STREAMS__: String(Math.max(1, Math.min(16, buildOptions.parallelStreams || 4))),
    __RETRY_LIMIT__: String(Math.max(1, buildOptions.autoRetryCount || 3)),
    __WIN_TOAST__: String(Boolean(notifications.windowsToast)),
    __SOUND_CHIME__: String(Boolean(notifications.soundChime)),
    __VOICE_ANNOUNCEMENT__: String(Boolean(notifications.voiceAnnouncement)),
    __TELEGRAM_ENABLED__: String(Boolean(notifications.telegramEnabled)),
    __NTFY_ENABLED__: String(Boolean(notifications.ntfyEnabled)),
    __NTFY_TOPIC__: escapePsSingle(notifications.ntfyTopic || 'serviceusb-alerts'),
    __WEBHOOK_ENABLED__: String(Boolean(notifications.webhookEnabled)),
    __PARTITION_GPT__: String(buildOptions.partitionScheme === 'GPT'),
    __TARGET_LABEL__: escapePsSingle(buildOptions.targetLabel || 'SERVICE'),
    __LOCAL_DIR__: escapePsSingle(buildOptions.localFolderPath || 'C:\\ServiceUSB'),
    __DRIVER_PRESET__: escapePsSingle(driverSettings.preset),
  });
  return toWindowsPs1(rendered);
}

export function generateGuiPs1(buildOptions: BuildOptions): string {
  const mode = buildOptions.mode;
  const selectedIdx = mode === '1' ? '0' : mode === '2' ? '1' : mode === '3' ? '2' : '3';
  const rawLocalFolder = buildOptions.localFolderPath || 'C:\\ServiceUSB';
  const defaultLocalFolder = escapePsSingle(rawLocalFolder);
  const rawDefaultTarget = mode === '4' ? rawLocalFolder : 'D:';
  const appVersion = (buildOptions.appVersion || '2.1.0').replace(/[&<>"']/g, '').trim() || '2.1.0';
  const githubRepo = escapePsSingle((buildOptions.githubUpdateRepo || '').trim());

  const rendered = applyTemplateTokens(PS_TEMPLATES.guiPs1, {
    __APP_VERSION__: appVersion,
    __SELECTED_INDEX__: selectedIdx,
    __DEFAULT_TARGET__: escapeXmlAttr(rawDefaultTarget),
    __GITHUB_REPO__: githubRepo,
    __LOCAL_DIR__: defaultLocalFolder,
  });
  return toWindowsPs1(rendered);
}

export function generateBuildExePs1(buildOptions: BuildOptions): string {
  const appVersion = escapePsSingle((buildOptions.appVersion || '2.1.0').trim() || '2.1.0');
  const rendered = applyTemplateTokens(PS_TEMPLATES.buildExePs1, {
    __APP_VERSION__: appVersion,
  });
  return toWindowsPs1(rendered);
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
   - Windows 10 и Windows 11 ISO качаются напрямую через Fido.ps1 или проверенные HTTPS-зеркала.
   - GPU-Z, FurMark, DDU качаются через встроенный winget download / winget-pkgs / MajorGeeks.
   - AIDA64, Clonezilla, OCCT, WhoCrashed качаются напрямую/скрейпингом.
   - Sergei Strelec WinPE автоматически качается через портативный aria2c (без раздачи) или MajorGeeks с автоустановкой портативного 7-Zip.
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
5. Система уведомлений о готовности и приватность секретов:
   - Системный Windows Toast, звук / голосовое оповещение, Telegram-бот, ntfy.sh или Webhook.
   - Токены Telegram и Webhook хранятся отдельно в secrets.json и не копируются на клиентские флешки.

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
    secretsJson: generateSecretsJson(notifications),
    buildPs1: generateBuildPs1(buildOptions, notifications, driverSettings),
    guiPs1: generateGuiPs1(buildOptions),
    buildExePs1: generateBuildExePs1(buildOptions),
    startBat: generateStartBat(),
    startGuiBat: generateStartGuiBat(),
    readmeTxt: generateReadmeTxt(),
    handbookHtml: generateStandaloneHandbookHtml(),
  };
}
