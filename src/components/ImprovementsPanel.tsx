import {
  Activity,
  ArrowRight,
  Bell,
  BookOpen,
  Cpu,
  HardDrive,
  LayoutTemplate,
  PackageCheck,
  ShieldCheck,
  Sparkles,
} from 'lucide-react';
import { IMPROVEMENTS_AUDIT } from '../data/defaultCatalog';
import { DriverPackPreset, DriverPackSettings, ToolEntry } from '../types/serviceUsb';
import { CatalogStats, formatSize } from '../utils/catalogLogic';
import { ActiveTab } from './TopBar';
import iconVariants12 from '../assets/images/icon_variants_1_2_1796551144171.jpg';
import iconVariants34 from '../assets/images/icon_variants_3_4_1796551145022.jpg';
import iconVariants56 from '../assets/images/icon_variants_5_6_1796551144647.jpg';
import iconVariants78 from '../assets/images/icon_variants_7_8_1796551145618.jpg';
import iconVariants910 from '../assets/images/icon_variants_9_10_1796551146274.jpg';

const ICON_SHEETS = [
  { id: '1-2', label: 'Варианты 1 и 2 · Молния-шестерня / Диагностический щит', src: iconVariants12 },
  { id: '3-4', label: 'Варианты 3 и 4 · Металлическая «S» / Модульный 3D-куб', src: iconVariants34 },
  { id: '5-6', label: 'Варианты 5 и 6 · Ключ и искра / Системный радар', src: iconVariants56 },
  { id: '7-8', label: 'Варианты 7 и 8 · Хромовые крылья / Стеклянная призма', src: iconVariants78 },
  { id: '9-10', label: 'Варианты 9 и 10 · Кибер-компас / Кнопка питания >_', src: iconVariants910 },
];

interface ImprovementsPanelProps {
  tools: ToolEntry[];
  driverSettings: DriverPackSettings;
  stats: CatalogStats;
  onToggleTool: (id: string) => void;
  onChangeDriverSettings: (next: DriverPackSettings) => void;
  onNavigate: (tab: ActiveTab) => void;
}

const CATEGORY_META = {
  automation: { label: 'Автоматизация загрузок', Icon: Cpu },
  notifications: { label: 'Уведомления', Icon: Bell },
  reliability: { label: 'Надёжность и скорость', Icon: ShieldCheck },
  interface: { label: 'Визуальный интерфейс', Icon: LayoutTemplate },
} as const;

const ISO_IDS = ['win11', 'win10', 'strelec', 'hbcd'];
const OFFICE_IDS = ['office-2021', 'office-2024'];

export function ImprovementsPanel({
  tools,
  driverSettings,
  stats,
  onToggleTool,
  onChangeDriverSettings,
  onNavigate,
}: ImprovementsPanelProps) {
  const isoTools = tools.filter((t) => ISO_IDS.includes(t.id));
  const officeTools = tools.filter((t) => OFFICE_IDS.includes(t.id));

  const recommendedMb = stats.recommendedUsbGb * 1024;
  const fillPercent = Math.min(100, Math.round((stats.totalSizeMb / Math.max(1, recommendedMb)) * 100));

  return (
    <div className="space-y-5">
      {/* BENTO COCKPIT GRID (2 asymmetric rows matching approved hybrid mockup) */}
      <section aria-label="Обзор сборки Bento-кокпит" className="grid grid-cols-1 gap-4 lg:grid-cols-12">
        {/* Bento Tile 1: Status Hero Card */}
        <div className="mica-card animate-card-in anim-delay-1 flex flex-col justify-between rounded-2xl p-5 lg:col-span-5">
          <div>
            <div className="flex items-center justify-between gap-2">
              <span className="text-xs font-medium text-sky-200/80">
                Сборка флешки сервисника PRO
              </span>
              <button
                type="button"
                onClick={() => onNavigate('simulator')}
                className="text-xs font-medium text-sky-300 hover:text-white cursor-pointer"
              >
                Симулятор →
              </button>
            </div>

            <div className="mt-3 flex items-baseline gap-4">
              <span className="tabular-nums text-4xl font-bold tracking-tight text-white">
                {fillPercent}%
              </span>
              <div className="text-xs text-slate-300">
                <p className="font-medium text-white">
                  Активно {stats.enabledCount} из {stats.totalCount} модулей
                </p>
                <p className="mt-0.5 text-slate-400">
                  Рекомендуемый носитель: от {stats.recommendedUsbGb} ГБ
                </p>
              </div>
            </div>

            {/* Glowing Fill Progress Bar */}
            <div className="mt-4 h-2.5 w-full overflow-hidden rounded-full bg-slate-950/60 p-0.5 ring-1 ring-white/10">
              <div
                className="h-full rounded-full bg-gradient-to-r from-sky-400 via-blue-500 to-cyan-300 shadow-[0_0_12px_rgba(56,189,248,0.65)] transition-all duration-300"
                style={{ width: `${fillPercent}%` }}
              />
            </div>

            <div className="mt-2 flex items-center justify-between text-xs text-slate-300">
              <span>Софт: {formatSize(stats.toolsSizeMb)} · Драйверы: {formatSize(stats.driverPacksSizeMb)}</span>
              <span className="tabular-nums font-mono font-semibold text-white">
                {formatSize(stats.totalSizeMb)}
              </span>
            </div>
          </div>

          <div className="mt-5 flex flex-wrap items-center gap-2 border-t border-white/10 pt-4">
            <button
              type="button"
              onClick={() => onNavigate('simulator')}
              className="btn-glow-blue inline-flex items-center gap-1.5 rounded-full px-4 py-1.5 text-xs font-semibold cursor-pointer"
            >
              <span>Запустить симуляцию</span>
              <ArrowRight className="h-3.5 w-3.5" />
            </button>
            <button
              type="button"
              onClick={() => onNavigate('catalog')}
              className="btn-mica inline-flex items-center gap-1.5 rounded-full px-3.5 py-1.5 text-xs font-medium cursor-pointer"
            >
              <span>Весь каталог ({stats.totalCount})</span>
            </button>
          </div>
        </div>

        {/* Bento Tile 2: Windows 11/10 ISO & WinPE Quick Toggles */}
        <div className="mica-card animate-card-in anim-delay-2 flex flex-col justify-between rounded-2xl p-5 lg:col-span-3">
          <div>
            <div className="flex items-center justify-between gap-2">
              <h2 className="text-sm font-semibold text-white">Windows 11/10 ISO</h2>
              <button
                type="button"
                onClick={() => onNavigate('catalog')}
                className="text-xs text-slate-400 hover:text-white cursor-pointer"
              >
                Все ISO
              </button>
            </div>
            <p className="mt-0.5 text-xs text-slate-400">
              Автозагрузка Fido и aria2c
            </p>

            <div className="mt-3 space-y-2">
              {isoTools.map((tool) => (
                <label
                  key={tool.id}
                  className={`flex cursor-pointer items-center justify-between gap-2 rounded-xl border px-3 py-2 text-xs transition-colors ${
                    tool.enabled
                      ? 'border-sky-400/35 bg-sky-500/15 text-white'
                      : 'border-white/10 bg-slate-950/35 text-slate-400 hover:border-white/20'
                  }`}
                >
                  <div className="flex items-center gap-2 truncate">
                    <input
                      type="checkbox"
                      checked={tool.enabled}
                      onChange={() => onToggleTool(tool.id)}
                      className="h-3.5 w-3.5 rounded border-white/30 bg-slate-900 text-sky-400 cursor-pointer"
                    />
                    <span className="truncate font-medium">{tool.name}</span>
                  </div>
                  <span className="tabular-nums shrink-0 font-mono text-[11px] text-sky-200/80">
                    {formatSize(tool.sizeMb)}
                  </span>
                </label>
              ))}
            </div>
          </div>
        </div>

        {/* Bento Tile 3: Office 2021 / 2024 Offline Card */}
        <div className="mica-card animate-card-in anim-delay-3 flex flex-col justify-between rounded-2xl p-5 lg:col-span-4">
          <div>
            <div className="flex items-center justify-between gap-2">
              <div className="flex items-center gap-2">
                <PackageCheck className="h-4 w-4 text-orange-300" />
                <h2 className="text-sm font-semibold text-white">Office 2021 / 2024 Офлайн</h2>
              </div>
              <span className="font-mono text-[11px] text-orange-200/90">ODT x64</span>
            </div>
            <p className="mt-0.5 text-xs text-slate-400">
              Полный автономный кэш + Установить_Офлайн.cmd
            </p>

            <div className="mt-3 space-y-2.5">
              {officeTools.map((tool) => (
                <label
                  key={tool.id}
                  className={`flex cursor-pointer items-start justify-between gap-2.5 rounded-xl border p-3 text-xs transition-colors ${
                    tool.enabled
                      ? 'border-orange-300/35 bg-orange-500/12 text-white'
                      : 'border-white/10 bg-slate-950/35 text-slate-400 hover:border-white/20'
                  }`}
                >
                  <div className="flex items-start gap-2.5 min-w-0">
                    <input
                      type="checkbox"
                      checked={tool.enabled}
                      onChange={() => onToggleTool(tool.id)}
                      className="mt-0.5 h-4 w-4 rounded border-white/30 bg-slate-900 text-orange-400 cursor-pointer"
                    />
                    <div className="min-w-0">
                      <p className="truncate font-semibold text-white">{tool.name}</p>
                      <p className="mt-0.5 font-mono text-[11px] text-slate-300/85">
                        {tool.officeProductId} · ru-ru
                      </p>
                    </div>
                  </div>
                  <span className="tabular-nums shrink-0 font-mono text-[11px] text-orange-200">
                    {formatSize(tool.sizeMb)}
                  </span>
                </label>
              ))}
            </div>
          </div>

          <p className="mt-3 text-[11px] text-slate-400">
            Word, Excel, PowerPoint, Outlook без скачивания на месте.
          </p>
        </div>

        {/* Bento Tile 4: Drivers SDI / SDIO Card */}
        <div className="mica-card animate-card-in anim-delay-4 flex flex-col justify-between rounded-2xl p-5 lg:col-span-4">
          <div>
            <div className="flex items-center justify-between gap-2">
              <div className="flex items-center gap-2">
                <HardDrive className="h-4 w-4 text-sky-300" />
                <h2 className="text-sm font-semibold text-white">Драйверпаки SDI / SDIO</h2>
              </div>
              <span className="tabular-nums font-mono text-xs font-semibold text-sky-300">
                +{formatSize(stats.driverPacksSizeMb)}
              </span>
            </div>
            <p className="mt-0.5 text-xs text-slate-400">
              Автоподкачка без ручных кликов в окне
            </p>

            <div className="mt-3 space-y-2.5">
              <div>
                <label className="block text-[11px] font-medium text-slate-300">
                  Режим автоподкачки
                </label>
                <select
                  aria-label="Быстрый выбор пресета драйверов"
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
                  className="mt-1 w-full rounded-xl border border-white/15 bg-slate-950/60 px-3 py-2 text-xs text-slate-100 focus:border-sky-400 focus:outline-none"
                >
                  <option className="bg-slate-900" value="network_essential">
                    Сеть и базовый минимум (~4.5 ГБ)
                  </option>
                  <option className="bg-slate-900" value="custom">
                    Выбранные категории ({driverSettings.selectedCategories.length})
                  </option>
                  <option className="bg-slate-900" value="missing_this_pc">
                    Только для текущего ПК
                  </option>
                  <option className="bg-slate-900" value="indexes_only">
                    Только индексы (~120 МБ)
                  </option>
                  <option className="bg-slate-900" value="full">
                    Полный офлайн-пак (~42 ГБ)
                  </option>
                  <option className="bg-slate-900" value="none">
                    Без паков (только оболочка)
                  </option>
                </select>
              </div>
            </div>
          </div>

          <div className="mt-4 flex items-center justify-between border-t border-white/10 pt-3">
            <span className="text-[11px] text-slate-400">
              Движок: {driverSettings.engine === 'both' ? 'SDIO + SDI' : driverSettings.engine.toUpperCase()}
            </span>
            <button
              type="button"
              onClick={() => onNavigate('catalog')}
              className="btn-mica rounded-full px-3 py-1 text-xs font-medium cursor-pointer"
            >
              Настроить паки
            </button>
          </div>
        </div>

        {/* Bento Tile 5: Built-in Handbook & Notifications Quick Card */}
        <div className="mica-card animate-card-in anim-delay-5 flex flex-col justify-between rounded-2xl p-5 lg:col-span-4">
          <div>
            <div className="flex items-center gap-2">
              <BookOpen className="h-4 w-4 text-emerald-300" />
              <h2 className="text-sm font-semibold text-white">
                Справочник на флешке и уведомления
              </h2>
            </div>
            <p className="mt-0.5 text-xs text-slate-400">
              Готовые инструменты для выездной диагностики
            </p>

            <div className="mt-3 space-y-2">
              <button
                type="button"
                onClick={() => onNavigate('handbook')}
                className="mica-subcard flex w-full items-center justify-between rounded-xl px-3.5 py-2.5 text-left transition-colors hover:border-sky-400/40 cursor-pointer"
              >
                <div>
                  <p className="text-xs font-semibold text-white">Справочник сервисника.html</p>
                  <p className="text-[11px] text-slate-400">BSOD, SMART, GPU, вирусы, Office</p>
                </div>
                <ArrowRight className="h-4 w-4 text-sky-300" />
              </button>

              <button
                type="button"
                onClick={() => onNavigate('notifications')}
                className="mica-subcard flex w-full items-center justify-between rounded-xl px-3.5 py-2.5 text-left transition-colors hover:border-sky-400/40 cursor-pointer"
              >
                <div>
                  <p className="text-xs font-semibold text-white">Уведомления о готовности</p>
                  <p className="text-[11px] text-slate-400">Windows Toast, звук, Telegram, ntfy</p>
                </div>
                <ArrowRight className="h-4 w-4 text-sky-300" />
              </button>
            </div>
          </div>

          <div className="mt-4 flex items-center justify-between border-t border-white/10 pt-3 text-[11px] text-slate-400">
            <span>Режим «Пауза» с чекпоинтом</span>
            <button
              type="button"
              onClick={() => onNavigate('export')}
              className="font-medium text-sky-300 hover:text-white cursor-pointer"
            >
              8 файлов в ZIP →
            </button>
          </div>
        </div>

        {/* Bento Tile 6: Live Throughput Sparkline Card */}
        <div className="mica-card animate-card-in anim-delay-6 flex flex-col justify-between rounded-2xl p-5 lg:col-span-4">
          <div>
            <div className="flex items-center justify-between gap-2">
              <div className="flex items-center gap-2">
                <Activity className="h-4 w-4 text-cyan-300" />
                <h2 className="text-sm font-semibold text-white">Профиль потока (aria2c / curl)</h2>
              </div>
              <span className="tabular-nums font-mono text-xs text-cyan-300">до 68 МБ/с</span>
            </div>
            <p className="mt-0.5 text-xs text-slate-400">
              Докачка -C -, многопоток и автопроверка SHA-256
            </p>
          </div>

          <div className="mt-3">
            <svg
              viewBox="0 0 320 92"
              className="h-24 w-full overflow-visible"
              role="img"
              aria-label="График скорости многопоточной загрузки"
            >
              <defs>
                <linearGradient id="micaSparkFill" x1="0" y1="0" x2="0" y2="1">
                  <stop offset="0%" stopColor="#38bdf8" stopOpacity="0.45" />
                  <stop offset="100%" stopColor="#38bdf8" stopOpacity="0.02" />
                </linearGradient>
              </defs>
              <line x1="0" y1="22" x2="320" y2="22" stroke="rgba(148,163,184,0.14)" strokeDasharray="3 3" />
              <line x1="0" y1="54" x2="320" y2="54" stroke="rgba(148,163,184,0.14)" strokeDasharray="3 3" />
              <line x1="0" y1="84" x2="320" y2="84" stroke="rgba(148,163,184,0.18)" />
              <path
                d="M0,76 L26,64 L52,68 L78,46 L104,52 L130,30 L156,38 L182,16 L208,34 L234,20 L260,26 L286,12 L320,24 L320,84 L0,84 Z"
                fill="url(#micaSparkFill)"
              />
              <path
                d="M0,76 L26,64 L52,68 L78,46 L104,52 L130,30 L156,38 L182,16 L208,34 L234,20 L260,26 L286,12 L320,24"
                fill="none"
                stroke="#60a5fa"
                strokeWidth="2.2"
                strokeLinecap="round"
                strokeLinejoin="round"
              />
              <circle cx="286" cy="12" r="3.5" fill="#38bdf8" />
            </svg>
          </div>

          <div className="mt-1 flex items-center justify-between text-[11px] text-slate-400">
            <span>14 автоматизированных позиций</span>
            <span className="font-mono text-emerald-300">curl -C - · aria2c</span>
          </div>
        </div>
      </section>

      {/* Visual Showcase: 10 Modern App Icon Concepts */}
      <section className="mica-card rounded-2xl p-5" aria-label="Варианты значка приложения">
        <div className="flex flex-wrap items-center justify-between gap-2 border-b border-white/10 pb-3">
          <div className="flex items-center gap-2">
            <Sparkles className="h-4 w-4 text-sky-300" />
            <h2 className="text-base font-semibold text-white">
              Варианты нового значка приложения (1–10)
            </h2>
          </div>
          <span className="text-xs text-sky-200/80">
            Напишите понравившийся номер (1–10) — поставлю его в ярлык .exe и шапку окна
          </span>
        </div>

        <div className="mt-4 grid gap-3 sm:grid-cols-2 xl:grid-cols-3">
          {ICON_SHEETS.map((sheet) => (
            <div key={sheet.id} className="mica-subcard overflow-hidden rounded-xl">
              <img
                src={sheet.src}
                alt={sheet.label}
                referrerPolicy="no-referrer"
                className="aspect-video w-full object-cover"
              />
              <p className="px-3 py-2 text-xs font-medium text-slate-200">{sheet.label}</p>
            </div>
          ))}
        </div>
      </section>

      {/* Matrix of Improvements: Было -> Стало */}
      <section className="mica-card rounded-2xl">
        <div className="border-b border-white/10 px-5 py-4">
          <h2 className="text-base font-semibold text-white">
            Что именно улучшено: было → стало
          </h2>
          <p className="mt-0.5 text-xs text-slate-400">
            Все улучшения уже вшиты в генерируемый комплект файлов (PowerShell CLI, WPF GUI, Office ODT и Справочник сервисника).
          </p>
        </div>

        <div className="divide-y divide-white/10">
          {IMPROVEMENTS_AUDIT.map((item) => {
            const meta = CATEGORY_META[item.category];
            const Icon = meta.Icon;
            return (
              <div
                key={item.id}
                className="grid gap-4 px-5 py-4 md:grid-cols-12 md:items-start"
              >
                <div className="md:col-span-4">
                  <div className="flex items-center gap-2 text-xs font-medium text-sky-300">
                    <Icon className="h-3.5 w-3.5" />
                    <span>{meta.label}</span>
                  </div>
                  <h3 className="mt-1 text-sm font-semibold text-white">{item.title}</h3>
                  <p className="mt-1 text-xs font-medium text-emerald-300">{item.impact}</p>
                </div>

                <div className="grid gap-3 sm:grid-cols-2 md:col-span-8">
                  <div className="mica-subcard rounded-xl p-3">
                    <span className="text-xs font-semibold text-slate-400">
                      Было в базовом скрипте
                    </span>
                    <p className="mt-1 text-xs leading-relaxed text-slate-300">{item.before}</p>
                  </div>
                  <div className="rounded-xl border border-sky-400/25 bg-sky-500/10 p-3">
                    <span className="text-xs font-semibold text-sky-300">
                      Стало в v2.1 PRO
                    </span>
                    <p className="mt-1 text-xs leading-relaxed text-slate-100">{item.after}</p>
                  </div>
                </div>
              </div>
            );
          })}
        </div>
      </section>
    </div>
  );
}
