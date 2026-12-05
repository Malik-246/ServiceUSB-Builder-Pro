import { useState } from 'react';
import { Check, Copy, Download, FileCode2, FolderArchive, GitBranch, MonitorCheck } from 'lucide-react';
import { BuildOptions } from '../types/serviceUsb';
import { GeneratedBundle } from '../utils/scriptGenerator';

interface CodeExportViewProps {
  bundle: GeneratedBundle;
  buildOptions: BuildOptions;
  onUpdateBuildOptions: (next: BuildOptions) => void;
  onDownloadZip: () => void;
}

type BundleFileKey = keyof GeneratedBundle;

const FILE_TABS: { key: BundleFileKey; filename: string; desc: string }[] = [
  {
    key: 'buildPs1',
    filename: 'Build-ServiceUSB.ps1',
    desc: 'Основной движок: Fido ISO, Winget, Aria2, Office ODT, SDI/SDIO, curl -C -, пауза и уведомления',
  },
  {
    key: 'guiPs1',
    filename: 'ServiceUSB-GUI.ps1',
    desc: 'Графическая WPF-оболочка для Windows в стиле Mica & Bento: прогресс, пауза, справочник и автообновление с GitHub',
  },
  {
    key: 'buildExePs1',
    filename: 'Build-EXE.ps1',
    desc: 'Компилятор автономного ServiceUSB-Builder.exe (через PS2EXE) и сборка Portable ZIP с вшитым справочником',
  },
  {
    key: 'toolsJson',
    filename: 'tools.json',
    desc: 'Актуальная конфигурация всех программ, Office 2021/2024, драйверпаков SDI/SDIO, уведомлений и GitHub-обновлений',
  },
  {
    key: 'secretsJson',
    filename: 'secrets.json',
    desc: 'Отдельный файл секретов (Telegram Bot Token, Chat ID, Webhook URL) — не копируется на клиентские флешки',
  },
  {
    key: 'startGuiBat',
    filename: 'Start-GUI.bat',
    desc: 'Запуск графического интерфейса с корректным запросом прав администратора (UAC)',
  },
  {
    key: 'startBat',
    filename: 'Start.bat',
    desc: 'Запуск консольной версии (UTF-8) с запросом прав администратора и паузой при ошибках',
  },
  {
    key: 'handbookHtml',
    filename: 'Справочник сервисника.html',
    desc: 'Автономное офлайн-приложение с диагностикой неисправностей и шпаргалкой по софту флешки',
  },
  {
    key: 'readmeTxt',
    filename: 'README.txt',
    desc: 'Краткая инструкция по запуску, сборке в EXE, Office 2021/2024 и режиму паузы',
  },
];

export function CodeExportView({
  bundle,
  buildOptions,
  onUpdateBuildOptions,
  onDownloadZip,
}: CodeExportViewProps) {
  const [selectedKey, setSelectedKey] = useState<BundleFileKey>('buildPs1');
  const [copied, setCopied] = useState(false);

  const activeFile = FILE_TABS.find((t) => t.key === selectedKey) || FILE_TABS[0];
  const content = bundle[activeFile.key];

  const handleCopy = async () => {
    try {
      await navigator.clipboard.writeText(content);
      setCopied(true);
      window.setTimeout(() => setCopied(false), 1800);
    } catch {
      // Clipboard fallback ignored
    }
  };

  const handleDownloadSingle = () => {
    const blob = new Blob([content], { type: 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = activeFile.filename;
    a.click();
    URL.revokeObjectURL(url);
  };

  return (
    <div className="space-y-5">
      <section className="mica-card rounded-2xl p-5">
        <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-center">
          <div>
            <h1 className="text-lg font-semibold text-white">
              Готовые скрипты, сборка в EXE и экспорт
            </h1>
            <p className="mt-0.5 text-xs text-slate-300">
              Скачайте ZIP-архив из 8 файлов (включая Справочник сервисника.html и Build-EXE.ps1) или соберите готовый .exe через GitHub Actions.
            </p>
          </div>
          <button
            type="button"
            onClick={onDownloadZip}
            className="btn-glow-blue inline-flex items-center gap-2 whitespace-nowrap rounded-full px-5 py-2 text-sm font-semibold cursor-pointer"
          >
            <FolderArchive className="h-4 w-4" />
            <span>Скачать всё в ZIP</span>
          </button>
        </div>

        {/* GitHub Releases Auto-Update & EXE Settings */}
        <div className="mica-subcard mt-4 rounded-xl p-4">
          <div className="flex flex-col justify-between gap-3 lg:flex-row lg:items-center">
            <div className="flex items-start gap-2.5">
              <GitBranch className="mt-0.5 h-4 w-4 shrink-0 text-sky-300" />
              <div>
                <p className="text-xs font-semibold text-white">
                  Автообновление EXE/GUI из GitHub Releases
                </p>
                <p className="mt-0.5 text-[11px] text-slate-300">
                  После синхронизации с GitHub вкладка <strong className="text-sky-200">Actions</strong> автоматически соберёт <code className="text-sky-200">ServiceUSB-Builder-Pro.exe</code> и прикрепит к релизу <code className="text-sky-200">latest</code>.
                </p>
              </div>
            </div>

            <div className="flex flex-wrap items-center gap-2.5">
              <label className="flex flex-col gap-1 text-[11px] text-slate-300">
                <span>GitHub (owner/repo)</span>
                <input
                  type="text"
                  value={buildOptions.githubUpdateRepo || ''}
                  onChange={(e) =>
                    onUpdateBuildOptions({
                      ...buildOptions,
                      githubUpdateRepo: e.target.value,
                    })
                  }
                  placeholder="Malik-246/ServiceUSB-Builder-Pro"
                  className="w-56 rounded-lg border border-white/15 bg-slate-950/70 px-3 py-1.5 text-xs text-slate-100 placeholder:text-slate-500 focus:border-sky-400 focus:outline-none"
                />
              </label>

              <label className="flex flex-col gap-1 text-[11px] text-slate-300">
                <span>Версия</span>
                <input
                  type="text"
                  value={buildOptions.appVersion || '2.1.0'}
                  onChange={(e) =>
                    onUpdateBuildOptions({
                      ...buildOptions,
                      appVersion: e.target.value,
                    })
                  }
                  className="w-20 rounded-lg border border-white/15 bg-slate-950/70 px-2.5 py-1.5 font-mono text-xs text-slate-100 focus:border-sky-400 focus:outline-none"
                />
              </label>

              <label className="mt-4 inline-flex items-center gap-2 text-xs text-slate-200 cursor-pointer">
                <input
                  type="checkbox"
                  checked={buildOptions.autoCheckUpdates ?? true}
                  onChange={(e) =>
                    onUpdateBuildOptions({
                      ...buildOptions,
                      autoCheckUpdates: e.target.checked,
                    })
                  }
                  className="h-4 w-4 accent-sky-500"
                />
                <span>Автопроверка обновлений</span>
              </label>
            </div>
          </div>
        </div>

        {/* Windows Launch & Pause Guide */}
        <div className="mt-4 grid gap-3 border-t border-white/10 pt-4 md:grid-cols-3">
          <div className="mica-subcard flex items-start gap-2.5 rounded-xl p-3 text-xs">
            <MonitorCheck className="mt-0.5 h-4 w-4 shrink-0 text-sky-300" />
            <div>
              <p className="font-semibold text-white">1. Распаковка или EXE</p>
              <p className="mt-0.5 text-slate-300">
                Запустите готовый <code className="text-[11px] text-sky-200">ServiceUSB-Builder-Pro.exe</code> (из GitHub Releases <code className="text-[11px] text-sky-200">latest</code>) либо <code className="text-[11px] text-sky-200">Start-GUI.bat</code>.
              </p>
            </div>
          </div>
          <div className="mica-subcard flex items-start gap-2.5 rounded-xl p-3 text-xs">
            <MonitorCheck className="mt-0.5 h-4 w-4 shrink-0 text-sky-300" />
            <div>
              <p className="font-semibold text-white">2. Пауза и продолжение завтра</p>
              <p className="mt-0.5 text-slate-300">
                Нажмите «Пауза» в окне программы или клавишу <code className="text-[11px] text-sky-200">P</code> в консоли. Недокачанные <code className="text-[11px] text-sky-200">.part</code> и <code className="text-[11px] text-sky-200">.aria2</code> файлы сохранятся для продолжения.
              </p>
            </div>
          </div>
          <div className="mica-subcard flex items-start gap-2.5 rounded-xl p-3 text-xs">
            <MonitorCheck className="mt-0.5 h-4 w-4 shrink-0 text-sky-300" />
            <div>
              <p className="font-semibold text-white">3. Совместимость Windows 10/11</p>
              <p className="mt-0.5 text-slate-300">
                Скрипты содержат UTF-8 BOM, работают в штатном Windows PowerShell 5.1 и автоматически снимают блокировку <code className="text-[11px] text-sky-200">Unblock-File</code>.
              </p>
            </div>
          </div>
        </div>

        {/* File Tabs */}
        <div className="mt-4 flex flex-wrap gap-1.5 border-t border-white/10 pt-4">
          {FILE_TABS.map((tab) => {
            const isSelected = tab.key === selectedKey;
            return (
              <button
                key={tab.key}
                type="button"
                onClick={() => setSelectedKey(tab.key)}
                className={`inline-flex items-center gap-1.5 whitespace-nowrap rounded-full px-3.5 py-1.5 font-mono text-xs transition-all cursor-pointer ${
                  isSelected ? 'btn-glow-blue' : 'btn-mica'
                }`}
              >
                <FileCode2 className="h-3.5 w-3.5" />
                <span>{tab.filename}</span>
              </button>
            );
          })}
        </div>
      </section>

      {/* Code Viewer */}
      <section className="mica-card overflow-hidden rounded-2xl text-slate-100">
        <div className="flex flex-col justify-between gap-2 border-b border-white/10 px-5 py-3 sm:flex-row sm:items-center">
          <div>
            <p className="font-mono text-xs font-semibold text-white">{activeFile.filename}</p>
            <p className="text-xs text-slate-400">{activeFile.desc}</p>
          </div>
          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={handleCopy}
              className="btn-mica inline-flex items-center gap-1.5 whitespace-nowrap rounded-full px-3 py-1.5 text-xs font-medium cursor-pointer"
            >
              {copied ? <Check className="h-3.5 w-3.5 text-emerald-300" /> : <Copy className="h-3.5 w-3.5" />}
              <span>{copied ? 'Скопировано' : 'Копировать'}</span>
            </button>
            <button
              type="button"
              onClick={handleDownloadSingle}
              className="btn-mica inline-flex items-center gap-1.5 whitespace-nowrap rounded-full px-3 py-1.5 text-xs font-medium cursor-pointer"
            >
              <Download className="h-3.5 w-3.5" />
              <span>Скачать файл</span>
            </button>
          </div>
        </div>

        <pre className="max-h-[540px] overflow-auto bg-slate-950/65 p-5 font-mono text-xs leading-relaxed text-slate-200">
          <code>{content}</code>
        </pre>
      </section>
    </div>
  );
}
