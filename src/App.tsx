import { useMemo, useState } from 'react';
import {
  DEFAULT_BUILD_OPTIONS,
  DEFAULT_DRIVER_SETTINGS,
  DEFAULT_NOTIFICATION_SETTINGS,
  DEFAULT_TOOLS,
} from './data/defaultCatalog';
import {
  BuildOptions,
  DriverPackSettings,
  NotificationSettings,
  ToastNotification,
  ToolEntry,
} from './types/serviceUsb';
import { computeCatalogStats } from './utils/catalogLogic';
import { generateFullBundle } from './utils/scriptGenerator';
import {
  playCompletionChime,
  speakRussianCompletion,
  triggerBrowserNotification,
} from './utils/soundAlert';
import { buildZipArchive } from './utils/zipBuilder';
import { ActiveTab, SideNav, TopBar } from './components/TopBar';
import { FloatingDock } from './components/FloatingDock';
import { ToastCenter } from './components/ToastCenter';
import { ImprovementsPanel } from './components/ImprovementsPanel';
import { ToolCatalog } from './components/ToolCatalog';
import { NotificationSettingsPanel } from './components/NotificationSettingsPanel';
import { BuildSimulator } from './components/BuildSimulator';
import { CodeExportView } from './components/CodeExportView';
import { HandbookView } from './components/HandbookView';

export default function App() {
  const [activeTab, setActiveTab] = useState<ActiveTab>('overview');
  const [tools, setTools] = useState<ToolEntry[]>(DEFAULT_TOOLS);
  const [niniteApps, setNiniteApps] = useState<string[]>([
    'chrome',
    'firefox',
    '7zip',
    'vlc',
    'foxit',
  ]);
  const [buildOptions, setBuildOptions] = useState<BuildOptions>(DEFAULT_BUILD_OPTIONS);
  const [driverSettings, setDriverSettings] = useState<DriverPackSettings>(DEFAULT_DRIVER_SETTINGS);
  const [notifications, setNotifications] = useState<NotificationSettings>(
    DEFAULT_NOTIFICATION_SETTINGS
  );
  const [toasts, setToasts] = useState<ToastNotification[]>([]);

  const stats = useMemo(
    () => computeCatalogStats(tools, driverSettings),
    [tools, driverSettings]
  );

  const bundle = useMemo(
    () => generateFullBundle(tools, niniteApps, buildOptions, notifications, driverSettings),
    [tools, niniteApps, buildOptions, notifications, driverSettings]
  );

  const pushToast = (
    title: string,
    message: string,
    variant: ToastNotification['variant'] = 'success',
    channelSummary?: string
  ) => {
    const id = `${Date.now()}-${Math.random().toString(36).slice(2, 6)}`;
    const timestamp = new Date().toTimeString().slice(0, 5);
    setToasts((prev) => [...prev.slice(-1), { id, title, message, variant, channelSummary, timestamp }]);
    window.setTimeout(() => {
      setToasts((prev) => prev.filter((t) => t.id !== id));
    }, 5500);
  };

  const fireConfiguredAlerts = async (title: string, message: string, channels: string[]) => {
    if (notifications.soundChime) {
      playCompletionChime();
    }
    if (notifications.voiceAnnouncement) {
      speakRussianCompletion(`${title}. ${message}`);
    }
    if (notifications.browserPush) {
      await triggerBrowserNotification(title, message);
    }
    pushToast(title, message, 'success', channels.join(' · '));
  };

  const handleTestNotification = () => {
    const channels: string[] = [];
    if (notifications.windowsToast) channels.push('Windows Toast');
    if (notifications.soundChime) channels.push('Звук');
    if (notifications.voiceAnnouncement) channels.push('Голос');
    if (notifications.browserPush) channels.push('Browser Push');
    if (notifications.telegramEnabled) channels.push('Telegram');
    if (notifications.ntfyEnabled) channels.push('ntfy.sh');
    if (notifications.webhookEnabled) channels.push('Webhook');

    void fireConfiguredAlerts(
      'Тест уведомления ServiceUSB',
      `Файлы для флешки сервисника готовы (${stats.enabledCount} шт.).`,
      channels.length > 0 ? channels : ['Локальный баннер']
    );
  };

  const handleDownloadHandbook = () => {
    const blob = new Blob([bundle.handbookHtml], { type: 'text/html;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = 'Справочник сервисника.html';
    a.click();
    URL.revokeObjectURL(url);

    pushToast(
      'Справочник скачан',
      'Файл «Справочник сервисника.html» готов к автономной работе без интернета.',
      'info'
    );
  };

  const handleDownloadZip = () => {
    const zipFiles = [
      { name: 'Start-GUI.bat', content: bundle.startGuiBat },
      { name: 'Start.bat', content: bundle.startBat },
      { name: 'ServiceUSB-GUI.ps1', content: bundle.guiPs1 },
      { name: 'Build-ServiceUSB.ps1', content: bundle.buildPs1 },
      { name: 'Build-EXE.ps1', content: bundle.buildExePs1 },
      { name: 'tools.json', content: bundle.toolsJson },
      { name: 'Справочник сервисника.html', content: bundle.handbookHtml },
      { name: 'README.txt', content: bundle.readmeTxt },
    ];
    const hasSecrets = Boolean(
      notifications.telegramBotToken.trim() ||
        notifications.telegramChatId.trim() ||
        notifications.webhookUrl.trim()
    );
    if (hasSecrets) {
      zipFiles.push({ name: 'secrets.json', content: bundle.secretsJson });
    }
    const zipBytes = buildZipArchive(zipFiles);

    const blob = new Blob([zipBytes as unknown as BlobPart], { type: 'application/zip' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = 'ServiceUSB-Builder-Pro.zip';
    a.click();
    URL.revokeObjectURL(url);

    pushToast(
      'Архив сформирован',
      `ServiceUSB-Builder-Pro.zip скачан (${zipFiles.length} файлов, включая Справочник сервисника.html и Build-EXE.ps1).`,
      'info'
    );
  };

  const handleToggleTool = (id: string) => {
    setTools((prev) => prev.map((t) => (t.id === id ? { ...t, enabled: !t.enabled } : t)));
  };

  const handleAddTool = (entry: ToolEntry) => {
    setTools((prev) => [entry, ...prev]);
    pushToast('Утилита добавлена', `${entry.name} добавлена в каталог и tools.json.`, 'info');
  };

  const handleRemoveTool = (id: string) => {
    setTools((prev) => prev.filter((t) => t.id !== id));
  };

  const handleToggleNiniteApp = (appId: string) => {
    setNiniteApps((prev) =>
      prev.includes(appId) ? prev.filter((id) => id !== appId) : [...prev, appId]
    );
  };

  const handleDriverSettingsChange = (next: DriverPackSettings) => {
    setDriverSettings(next);
    setTools((prev) =>
      prev.map((t) => {
        if (t.id === 'sdio') {
          return { ...t, enabled: next.engine === 'sdio' || next.engine === 'both' };
        }
        if (t.id === 'sdi-classic') {
          return { ...t, enabled: next.engine === 'sdi' || next.engine === 'both' };
        }
        return t;
      })
    );
  };

  const handleResetDefaults = () => {
    setTools(DEFAULT_TOOLS);
    setDriverSettings(DEFAULT_DRIVER_SETTINGS);
    setNiniteApps(['chrome', 'firefox', '7zip', 'vlc', 'foxit']);
    pushToast('Каталог сброшен', 'Восстановлен стандартный набор программ и настроек SDI/SDIO.', 'info');
  };

  return (
    <div className="mica-canvas flex min-h-screen text-slate-100">
      <SideNav
        activeTab={activeTab}
        onTabChange={setActiveTab}
        enabledCount={stats.enabledCount}
        totalCount={stats.totalCount}
        totalSizeMb={stats.totalSizeMb}
      />

      <div className="flex min-w-0 flex-1 flex-col">
        <TopBar
          activeTab={activeTab}
          onTabChange={setActiveTab}
          onDownloadZip={handleDownloadZip}
          enabledCount={stats.enabledCount}
          totalSizeMb={stats.totalSizeMb}
        />

        <main className="mx-auto w-full max-w-7xl flex-1 px-4 pt-5 pb-6 sm:px-6">
          <div key={activeTab} className="animate-tab-in">
            {activeTab === 'overview' && (
              <ImprovementsPanel
                tools={tools}
                driverSettings={driverSettings}
                stats={stats}
                onToggleTool={handleToggleTool}
                onChangeDriverSettings={handleDriverSettingsChange}
                onNavigate={setActiveTab}
              />
            )}

            {activeTab === 'catalog' && (
              <ToolCatalog
                tools={tools}
                niniteApps={niniteApps}
                driverSettings={driverSettings}
                stats={stats}
                onToggleTool={handleToggleTool}
                onAddTool={handleAddTool}
                onRemoveTool={handleRemoveTool}
                onToggleNiniteApp={handleToggleNiniteApp}
                onChangeDriverSettings={handleDriverSettingsChange}
                onResetDefaults={handleResetDefaults}
              />
            )}

            {activeTab === 'handbook' && (
              <HandbookView onDownloadHandbook={handleDownloadHandbook} />
            )}

            {activeTab === 'notifications' && (
              <NotificationSettingsPanel
                settings={notifications}
                onChange={setNotifications}
                onTestNotification={handleTestNotification}
              />
            )}

            {activeTab === 'simulator' && (
              <BuildSimulator
                tools={tools}
                buildOptions={buildOptions}
                notifications={notifications}
                driverSettings={driverSettings}
                onUpdateBuildOptions={setBuildOptions}
                onBuildFinished={(summary, channels) => {
                  void fireConfiguredAlerts('Флешка сервисника готова', summary, channels);
                }}
              />
            )}

            {activeTab === 'export' && (
              <CodeExportView
                bundle={bundle}
                buildOptions={buildOptions}
                onUpdateBuildOptions={setBuildOptions}
                onDownloadZip={handleDownloadZip}
              />
            )}
          </div>
        </main>

        <FloatingDock
          activeTab={activeTab}
          onNavigate={setActiveTab}
          onDownloadZip={handleDownloadZip}
        />

        <footer className="border-t border-white/10 bg-slate-950/35 backdrop-blur-md">
          <div className="mx-auto flex max-w-7xl flex-col justify-between gap-2 px-4 py-3 text-xs text-slate-400 sm:flex-row sm:items-center sm:px-6">
            <span>
              ServiceUSB Studio · Windows 10/11 PowerShell 5.1 &amp; WPF · Office 2021/2024 Офлайн · Справочник на флешке
            </span>
            <div className="flex items-center gap-4">
              <button
                type="button"
                onClick={() => setActiveTab('handbook')}
                className="hover:text-white cursor-pointer"
              >
                Справочник сервисника
              </button>
              <button
                type="button"
                onClick={() => setActiveTab('simulator')}
                className="hover:text-white cursor-pointer"
              >
                Симулятор и пауза
              </button>
              <button
                type="button"
                onClick={() => setActiveTab('export')}
                className="hover:text-white cursor-pointer"
              >
                Скрипты запуска
              </button>
              <button
                type="button"
                onClick={handleDownloadZip}
                className="font-medium text-sky-300 hover:text-white cursor-pointer"
              >
                Скачать ZIP
              </button>
            </div>
          </div>
        </footer>
      </div>

      <ToastCenter
        toasts={toasts}
        onDismiss={(id) => setToasts((prev) => prev.filter((t) => t.id !== id))}
      />
    </div>
  );
}
