import { useState } from 'react';
import { HardDrive, Plus, RotateCcw, Search, Trash2, X } from 'lucide-react';
import { DRIVER_PACK_CATEGORIES, NINITE_CATALOG } from '../data/defaultCatalog';
import {
  DriverEngineChoice,
  DriverPackPreset,
  DriverPackSettings,
  ToolEntry,
  ToolStrategy,
} from '../types/serviceUsb';
import {
  CatalogFilterTier,
  CatalogStats,
  computeDriverPacksSizeMb,
  filterTools,
  formatSize,
  getStrategyLabel,
} from '../utils/catalogLogic';

interface ToolCatalogProps {
  tools: ToolEntry[];
  niniteApps: string[];
  driverSettings: DriverPackSettings;
  stats: CatalogStats;
  onToggleTool: (id: string) => void;
  onAddTool: (tool: ToolEntry) => void;
  onRemoveTool: (id: string) => void;
  onToggleNiniteApp: (appId: string) => void;
  onChangeDriverSettings: (next: DriverPackSettings) => void;
  onResetDefaults: () => void;
}

const STRATEGY_STYLE: Record<ToolStrategy, string> = {
  fido: 'bg-sky-500/15 text-sky-200 border-sky-400/35',
  winget: 'bg-indigo-500/15 text-indigo-200 border-indigo-400/35',
  aria2: 'bg-violet-500/15 text-violet-200 border-violet-400/35',
  github: 'bg-white/10 text-slate-200 border-white/20',
  scrape: 'bg-emerald-500/15 text-emerald-200 border-emerald-400/35',
  direct: 'bg-cyan-500/15 text-cyan-200 border-cyan-400/35',
  ninite: 'bg-amber-500/15 text-amber-200 border-amber-400/35',
  office: 'bg-orange-500/15 text-orange-200 border-orange-400/35',
  manual: 'bg-rose-500/15 text-rose-200 border-rose-400/35',
};

export function ToolCatalog({
  tools,
  niniteApps,
  driverSettings,
  stats,
  onToggleTool,
  onAddTool,
  onRemoveTool,
  onToggleNiniteApp,
  onChangeDriverSettings,
  onResetDefaults,
}: ToolCatalogProps) {
  const [search, setSearch] = useState('');
  const [category, setCategory] = useState('all');
  const [tier, setTier] = useState<CatalogFilterTier>('all');
  const [showAddModal, setShowAddModal] = useState(false);

  const [newName, setNewName] = useState('');
  const [newFolder, setNewFolder] = useState('Portable\\Утилиты');
  const [newStrategy, setNewStrategy] = useState<ToolStrategy>('direct');
  const [newUrlOrRepo, setNewUrlOrRepo] = useState('');
  const [newSizeMb, setNewSizeMb] = useState('25');

  const filtered = filterTools(tools, { search, category, tier });

  const handleCreateTool = (e: React.FormEvent) => {
    e.preventDefault();
    if (!newName.trim() || !newUrlOrRepo.trim()) return;

    const cleanName = newName.trim();
    const id = `custom-${Date.now()}`;
    const entry: ToolEntry = {
      id,
      name: cleanName,
      enabled: true,
      type: newStrategy,
      originalType: newStrategy,
      automationTier: 'native',
      folder: newFolder.trim() || 'Portable\\Утилиты',
      sizeMb: Math.max(1, Number(newSizeMb) || 10),
      url: newStrategy === 'direct' ? newUrlOrRepo.trim() : undefined,
      file:
        newStrategy === 'direct'
          ? newUrlOrRepo.trim().split('/').pop()?.split('?')[0] || `${cleanName}.exe`
          : undefined,
      repo: newStrategy === 'github' ? newUrlOrRepo.trim() : undefined,
      asset: newStrategy === 'github' ? '\\.(exe|zip)$' : undefined,
      wingetId: newStrategy === 'winget' ? newUrlOrRepo.trim() : undefined,
      page: newStrategy === 'direct' ? newUrlOrRepo.trim() : undefined,
      note: 'Добавлено пользователем в ServiceUSB Studio',
    };

    onAddTool(entry);
    setNewName('');
    setNewUrlOrRepo('');
    setShowAddModal(false);
  };

  return (
    <div className="space-y-5">
      {/* Toolbar & Filters */}
      <section className="mica-card rounded-2xl p-4 sm:p-5">
        <div className="flex flex-col justify-between gap-3 sm:flex-row sm:items-center">
          <div>
            <h1 className="text-lg font-semibold text-white">
              Каталог программ и стратегий загрузки
            </h1>
            <p className="mt-0.5 tabular-nums text-xs text-slate-300">
              Включено {stats.enabledCount} из {stats.totalCount} · Общий объём{' '}
              {formatSize(stats.totalSizeMb)} · Автоматизировано из ручных: {stats.upgradedFromManualCount}
            </p>
          </div>
          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={onResetDefaults}
              className="btn-mica inline-flex items-center gap-1.5 rounded-full px-3.5 py-1.5 text-xs font-medium cursor-pointer"
            >
              <RotateCcw className="h-3.5 w-3.5" />
              <span>Сбросить</span>
            </button>
            <button
              type="button"
              onClick={() => setShowAddModal(true)}
              className="btn-glow-blue inline-flex items-center gap-1.5 rounded-full px-4 py-1.5 text-xs font-semibold cursor-pointer"
            >
              <Plus className="h-3.5 w-3.5" />
              <span>Добавить утилиту</span>
            </button>
          </div>
        </div>

        {/* Search + Tier filter + Category tabs */}
        <div className="mt-4 flex flex-col gap-3 lg:flex-row lg:items-center lg:justify-between">
          <div className="relative w-full lg:max-w-xs">
            <Search className="pointer-events-none absolute top-2.5 left-3 h-4 w-4 text-slate-400" />
            <input
              type="search"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Поиск по названию, папке или движку..."
              className="w-full rounded-xl border border-white/15 bg-slate-950/60 py-1.5 pr-3 pl-9 text-sm text-white placeholder:text-slate-400 focus:border-sky-400 focus:outline-none"
            />
          </div>

          <div className="flex flex-wrap items-center gap-2">
            <select
              aria-label="Фильтр по уровню автоматизации"
              value={tier}
              onChange={(e) => setTier(e.target.value as CatalogFilterTier)}
              className="rounded-xl border border-white/15 bg-slate-950/60 px-3 py-1.5 text-xs font-medium text-slate-100 focus:border-sky-400 focus:outline-none"
            >
              <option className="bg-slate-900" value="all">Все статусы ({tools.length})</option>
              <option className="bg-slate-900" value="upgraded">
                Улучшены / добавлены ({tools.filter((t) => t.automationTier === 'upgraded').length})
              </option>
              <option className="bg-slate-900" value="assisted">Автопроба с резервом CAPTCHA (2)</option>
              <option className="bg-slate-900" value="native">Штатно автоматические</option>
              <option className="bg-slate-900" value="disabled">Отключённые</option>
            </select>

            <div className="flex flex-wrap items-center gap-1 rounded-xl border border-white/15 bg-slate-950/50 p-1">
              <button
                type="button"
                onClick={() => setCategory('all')}
                className={`rounded-lg px-2.5 py-1 text-xs font-medium transition-colors cursor-pointer ${
                  category === 'all'
                    ? 'bg-sky-500/25 text-white border border-sky-400/40'
                    : 'text-slate-300 hover:text-white'
                }`}
              >
                Все папки
              </button>
              {stats.categories.map((cat) => (
                <button
                  key={cat}
                  type="button"
                  onClick={() => setCategory(cat)}
                  className={`rounded-lg px-2.5 py-1 text-xs font-medium transition-colors cursor-pointer ${
                    category === cat
                      ? 'bg-sky-500/25 text-white border border-sky-400/40'
                      : 'text-slate-300 hover:text-white'
                  }`}
                >
                  {cat}
                </button>
              ))}
            </div>
          </div>
        </div>
      </section>

      {/* High-density Glass Table */}
      <section className="mica-card overflow-hidden rounded-2xl">
        {filtered.length === 0 ? (
          <div className="p-10 text-center">
            <p className="text-sm font-medium text-white">Ничего не найдено по текущему фильтру</p>
            <p className="mt-1 text-xs text-slate-400">
              Сбросьте строку поиска или переключите фильтр категории.
            </p>
            <button
              type="button"
              onClick={() => {
                setSearch('');
                setCategory('all');
                setTier('all');
              }}
              className="btn-mica mt-3 rounded-full px-4 py-1.5 text-xs font-medium cursor-pointer"
            >
              Показать все программы
            </button>
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full border-collapse text-left text-sm">
              <thead>
                <tr className="border-b border-white/10 bg-slate-950/45 text-xs font-medium text-slate-300">
                  <th className="w-10 px-4 py-3">Вкл</th>
                  <th className="px-3 py-3">Программа и улучшение</th>
                  <th className="px-3 py-3">Папка на флешке</th>
                  <th className="px-3 py-3">Способ загрузки</th>
                  <th className="px-3 py-3 text-right">Размер</th>
                  <th className="w-10 px-3 py-3"></th>
                </tr>
              </thead>
              <tbody className="divide-y divide-white/8">
                {filtered.map((tool) => (
                  <tr
                    key={tool.id}
                    className={`transition-colors hover:bg-white/5 ${
                      tool.enabled ? '' : 'opacity-50'
                    }`}
                  >
                    <td className="px-4 py-2.5 align-top">
                      <input
                        type="checkbox"
                        checked={tool.enabled}
                        onChange={() => onToggleTool(tool.id)}
                        aria-label={`Включить ${tool.name}`}
                        className="mt-1 h-4 w-4 rounded border-white/30 bg-slate-900 text-sky-400 cursor-pointer"
                      />
                    </td>
                    <td className="px-3 py-2.5 align-top">
                      <div className="flex items-center gap-2">
                        <span className="font-medium text-white">{tool.name}</span>
                        {tool.originalType === 'manual' && (
                          <span className="font-mono text-[11px] font-medium text-emerald-300">
                            было manual
                          </span>
                        )}
                      </div>
                      {(tool.upgradeSummary || tool.note) && (
                        <p className="mt-0.5 text-xs text-slate-400">
                          {tool.upgradeSummary || tool.note}
                        </p>
                      )}
                    </td>
                    <td className="px-3 py-2.5 align-top font-mono text-xs text-sky-200/85">
                      {tool.folder}
                    </td>
                    <td className="px-3 py-2.5 align-top">
                      <span
                        className={`inline-block rounded-lg border px-2 py-0.5 font-mono text-[11px] font-medium ${STRATEGY_STYLE[tool.type]}`}
                      >
                        {getStrategyLabel(tool.type)}
                      </span>
                    </td>
                    <td className="tabular-nums px-3 py-2.5 text-right align-top font-mono text-xs text-slate-200">
                      {formatSize(tool.sizeMb)}
                    </td>
                    <td className="px-3 py-2.5 align-top">
                      {tool.id.startsWith('custom-') && (
                        <button
                          type="button"
                          onClick={() => onRemoveTool(tool.id)}
                          aria-label={`Удалить ${tool.name}`}
                          className="rounded-lg p-1 text-slate-400 hover:bg-rose-500/20 hover:text-rose-300 cursor-pointer"
                        >
                          <Trash2 className="h-3.5 w-3.5" />
                        </button>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>

      {/* SDI / SDIO Driver Pack Automation */}
      <section className="mica-card rounded-2xl p-4 sm:p-5">
        <div className="flex flex-col justify-between gap-2 border-b border-white/10 pb-3 sm:flex-row sm:items-center">
          <div className="flex items-start gap-2.5">
            <HardDrive className="mt-0.5 h-4 w-4 shrink-0 text-sky-300" />
            <div>
              <h2 className="text-sm font-semibold text-white">
                Автоподкачка драйверпаков SDI / SDIO (без ручных кликов)
              </h2>
              <p className="mt-0.5 text-xs text-slate-400">
                Скрипт сам скачает нужную оболочку (SDIO Origin и/или классический SDI с sdi-tool.org) и подтянет выбранные паки драйверов через CLI-флаги и выборочный торрент aria2c.
              </p>
            </div>
          </div>
          <span className="tabular-nums shrink-0 font-mono text-xs font-semibold text-sky-300">
            +{formatSize(computeDriverPacksSizeMb(driverSettings))}
          </span>
        </div>

        <div className="mt-4 grid gap-4 md:grid-cols-2">
          <div>
            <label className="block text-xs font-medium text-slate-200">
              Оболочка драйверов (SDI / SDIO)
            </label>
            <select
              aria-label="Оболочка драйверов"
              value={driverSettings.engine}
              onChange={(e) =>
                onChangeDriverSettings({
                  ...driverSettings,
                  engine: e.target.value as DriverEngineChoice,
                })
              }
              className="mt-1.5 w-full rounded-xl border border-white/15 bg-slate-950/60 px-3 py-2 text-xs font-medium text-slate-100 focus:border-sky-400 focus:outline-none"
            >
              <option className="bg-slate-900" value="sdio">SDIO (Snappy Driver Installer Origin — рекомендуется)</option>
              <option className="bg-slate-900" value="sdi">SDI Classic (Snappy Driver Installer с sdi-tool.org)</option>
              <option className="bg-slate-900" value="both">Обе версии (SDIO + SDI Classic)</option>
            </select>
          </div>

          <div>
            <label className="block text-xs font-medium text-slate-200">
              Режим автоподкачки драйверпаков
            </label>
            <select
              aria-label="Режим подкачки драйверпаков"
              value={driverSettings.preset}
              onChange={(e) => {
                const nextPreset = e.target.value as DriverPackPreset;
                onChangeDriverSettings({
                  ...driverSettings,
                  preset: nextPreset,
                  selectedCategories:
                    nextPreset === 'network_essential'
                      ? ['LAN', 'WLAN-WiFi', 'Chipset', 'MassStorage', 'USB']
                      : driverSettings.selectedCategories,
                });
              }}
              className="mt-1.5 w-full rounded-xl border border-white/15 bg-slate-950/60 px-3 py-2 text-xs font-medium text-slate-100 focus:border-sky-400 focus:outline-none"
            >
              <option className="bg-slate-900" value="network_essential">
                Сетевой и базовый минимум (~4.6 ГБ: LAN, Wi-Fi, Chipset, NVMe, USB)
              </option>
              <option className="bg-slate-900" value="custom">Выбрать нужные категории вручную</option>
              <option className="bg-slate-900" value="missing_this_pc">Недостающие драйверы только для этого ПК (-autoupdate)</option>
              <option className="bg-slate-900" value="indexes_only">Только свежие индексы (~120 МБ)</option>
              <option className="bg-slate-900" value="full">Полный офлайн-пак всех драйверов (~42 ГБ)</option>
              <option className="bg-slate-900" value="none">Не скачивать паки (только пустая оболочка)</option>
            </select>
          </div>
        </div>

        {(driverSettings.preset === 'network_essential' || driverSettings.preset === 'custom') && (
          <div className="mt-4">
            <p className="text-xs font-medium text-slate-200">
              Какие категории драйверпаков подкачивать автоматически (маски aria2c --select-file):
            </p>
            <div className="mt-2 grid grid-cols-1 gap-2 sm:grid-cols-2 lg:grid-cols-3">
              {DRIVER_PACK_CATEGORIES.map((cat) => {
                const active = driverSettings.selectedCategories.includes(cat.id);
                return (
                  <label
                    key={cat.id}
                    className={`flex cursor-pointer items-start justify-between gap-2 rounded-xl border px-3 py-2.5 text-xs transition-colors ${
                      active
                        ? 'border-sky-400/35 bg-sky-500/15 text-white'
                        : 'border-white/10 bg-slate-950/40 text-slate-300 hover:border-white/25'
                    }`}
                  >
                    <div className="flex items-start gap-2">
                      <input
                        type="checkbox"
                        checked={active}
                        onChange={() => {
                          const nextCats = active
                            ? driverSettings.selectedCategories.filter((id) => id !== cat.id)
                            : [...driverSettings.selectedCategories, cat.id];
                          onChangeDriverSettings({
                            ...driverSettings,
                            preset: 'custom',
                            selectedCategories: nextCats,
                          });
                        }}
                        className="mt-0.5 h-3.5 w-3.5 rounded border-white/30 bg-slate-900 text-sky-400"
                      />
                      <div>
                        <span className="font-medium text-white">{cat.label}</span>
                        <p className="text-[11px] text-slate-400">{cat.description}</p>
                      </div>
                    </div>
                    <span className="tabular-nums shrink-0 font-mono text-[11px] text-sky-200/80">
                      {formatSize(cat.sizeMb)}
                    </span>
                  </label>
                );
              })}
            </div>
          </div>
        )}
      </section>

      {/* Ninite bundle selector */}
      <section className="mica-card rounded-2xl p-4 sm:p-5">
        <div className="flex flex-col justify-between gap-2 sm:flex-row sm:items-center">
          <div>
            <h2 className="text-sm font-semibold text-white">
              Набор установщика Ninite (ninite_apps)
            </h2>
            <p className="mt-0.5 text-xs text-slate-400">
              Отметьте базовые приложения — скрипт сформирует единый тихий установщик Ninite.exe.
            </p>
          </div>
          <code className="rounded-xl border border-white/15 bg-slate-950/60 px-3 py-1 text-xs text-sky-200">
            {niniteApps.join('-') || 'не выбрано'}
          </code>
        </div>
        <div className="mt-3 grid grid-cols-2 gap-2 sm:grid-cols-3 md:grid-cols-4 lg:grid-cols-6">
          {NINITE_CATALOG.map((app) => {
            const active = niniteApps.includes(app.id);
            return (
              <label
                key={app.id}
                className={`flex cursor-pointer items-center gap-2 rounded-xl border px-2.5 py-2 text-xs transition-colors ${
                  active
                    ? 'border-sky-400/35 bg-sky-500/15 font-medium text-white'
                    : 'border-white/10 bg-slate-950/40 text-slate-300 hover:border-white/25'
                }`}
              >
                <input
                  type="checkbox"
                  checked={active}
                  onChange={() => onToggleNiniteApp(app.id)}
                  className="h-3.5 w-3.5 rounded border-white/30 bg-slate-900 text-sky-400"
                />
                <span className="truncate">{app.label}</span>
              </label>
            );
          })}
        </div>
      </section>

      {/* Add custom tool modal */}
      {showAddModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/70 p-4 backdrop-blur-sm">
          <div className="mica-dock w-full max-w-md rounded-2xl p-5">
            <div className="flex items-center justify-between">
              <h3 className="text-base font-semibold text-white">Добавить программу в сборку</h3>
              <button
                type="button"
                onClick={() => setShowAddModal(false)}
                className="rounded-lg p-1 text-slate-400 hover:bg-white/10 hover:text-white cursor-pointer"
              >
                <X className="h-4 w-4" />
              </button>
            </div>

            <form onSubmit={handleCreateTool} className="mt-4 space-y-3.5">
              <div>
                <label className="block text-xs font-medium text-slate-200">Название</label>
                <input
                  type="text"
                  required
                  value={newName}
                  onChange={(e) => setNewName(e.target.value)}
                  placeholder="Например: Rufus Portable"
                  className="mt-1 w-full rounded-xl border border-white/15 bg-slate-950/60 px-3 py-1.5 text-sm text-white focus:border-sky-400 focus:outline-none"
                />
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-xs font-medium text-slate-200">Движок</label>
                  <select
                    value={newStrategy}
                    onChange={(e) => setNewStrategy(e.target.value as ToolStrategy)}
                    className="mt-1 w-full rounded-xl border border-white/15 bg-slate-950/60 px-2.5 py-1.5 text-sm text-white focus:border-sky-400 focus:outline-none"
                  >
                    <option className="bg-slate-900" value="direct">Direct URL</option>
                    <option className="bg-slate-900" value="github">GitHub API (owner/repo)</option>
                    <option className="bg-slate-900" value="winget">Winget ID</option>
                  </select>
                </div>
                <div>
                  <label className="block text-xs font-medium text-slate-200">Размер (МБ)</label>
                  <input
                    type="number"
                    min={1}
                    value={newSizeMb}
                    onChange={(e) => setNewSizeMb(e.target.value)}
                    className="mt-1 w-full rounded-xl border border-white/15 bg-slate-950/60 px-3 py-1.5 text-sm text-white focus:border-sky-400 focus:outline-none"
                  />
                </div>
              </div>

              <div>
                <label className="block text-xs font-medium text-slate-200">
                  {newStrategy === 'github'
                    ? 'Репозиторий (owner/repo)'
                    : newStrategy === 'winget'
                      ? 'Идентификатор Winget'
                      : 'Прямая ссылка на файл'}
                </label>
                <input
                  type="text"
                  required
                  value={newUrlOrRepo}
                  onChange={(e) => setNewUrlOrRepo(e.target.value)}
                  placeholder={
                    newStrategy === 'github'
                      ? 'pbatard/rufus'
                      : newStrategy === 'winget'
                        ? 'Rufus.Rufus'
                        : 'https://example.com/tool.zip'
                  }
                  className="mt-1 w-full rounded-xl border border-white/15 bg-slate-950/60 px-3 py-1.5 font-mono text-xs text-white focus:border-sky-400 focus:outline-none"
                />
              </div>

              <div>
                <label className="block text-xs font-medium text-slate-200">Папка на флешке</label>
                <input
                  type="text"
                  value={newFolder}
                  onChange={(e) => setNewFolder(e.target.value)}
                  className="mt-1 w-full rounded-xl border border-white/15 bg-slate-950/60 px-3 py-1.5 font-mono text-xs text-white focus:border-sky-400 focus:outline-none"
                />
              </div>

              <div className="flex justify-end gap-2 pt-2">
                <button
                  type="button"
                  onClick={() => setShowAddModal(false)}
                  className="btn-mica rounded-full px-4 py-1.5 text-xs font-medium cursor-pointer"
                >
                  Отмена
                </button>
                <button
                  type="submit"
                  className="btn-glow-blue rounded-full px-4 py-1.5 text-xs font-semibold cursor-pointer"
                >
                  Сохранить в каталог
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
