import {
  Bell,
  BookOpen,
  Download,
  FileCode2,
  HardDriveDownload,
  LayoutGrid,
  Package,
  PlayCircle,
} from 'lucide-react';
import { formatSize } from '../utils/catalogLogic';

export type ActiveTab = 'overview' | 'catalog' | 'handbook' | 'notifications' | 'simulator' | 'export';

interface NavItem {
  id: ActiveTab;
  label: string;
  Icon: typeof LayoutGrid;
}

export const NAV_ITEMS: NavItem[] = [
  { id: 'overview', label: 'Обзор', Icon: LayoutGrid },
  { id: 'catalog', label: 'Каталог', Icon: Package },
  { id: 'handbook', label: 'Справочник', Icon: BookOpen },
  { id: 'notifications', label: 'Уведомления', Icon: Bell },
  { id: 'simulator', label: 'Симулятор', Icon: PlayCircle },
  { id: 'export', label: 'Экспорт', Icon: FileCode2 },
];

interface SideNavProps {
  activeTab: ActiveTab;
  onTabChange: (tab: ActiveTab) => void;
  enabledCount: number;
  totalCount: number;
  totalSizeMb: number;
}

export function SideNav({
  activeTab,
  onTabChange,
  enabledCount,
  totalCount,
  totalSizeMb,
}: SideNavProps) {
  return (
    <aside
      aria-label="Боковая навигация"
      className="mica-rail hidden w-20 shrink-0 flex-col justify-between py-5 md:flex lg:w-52"
    >
      <div className="space-y-6 px-2.5 lg:px-3.5">
        {/* App Brand Icon */}
        <button
          type="button"
          onClick={() => onTabChange('overview')}
          className="flex w-full items-center justify-center gap-3 rounded-xl px-2 py-1.5 text-left transition-colors hover:bg-white/5 lg:justify-start cursor-pointer"
        >
          <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl bg-gradient-to-b from-sky-400 to-blue-600 text-white shadow-lg shadow-blue-500/30">
            <HardDriveDownload className="h-4.5 w-4.5" />
          </span>
          <div className="hidden min-w-0 lg:block">
            <p className="truncate text-sm font-semibold tracking-tight text-white">
              ServiceUSB
            </p>
            <p className="truncate text-[11px] text-sky-200/75">Studio PRO</p>
          </div>
        </button>

        {/* Vertical Fluent NavigationView Rail */}
        <nav aria-label="Основные разделы" className="space-y-1.5">
          {NAV_ITEMS.map(({ id, label, Icon }) => {
            const isActive = activeTab === id;
            return (
              <button
                key={id}
                type="button"
                onClick={() => onTabChange(id)}
                title={label}
                className={`relative flex w-full flex-col items-center justify-center gap-1 rounded-xl px-2 py-2.5 text-[11px] font-medium transition-all lg:flex-row lg:justify-start lg:gap-3 lg:px-3 lg:py-2.5 lg:text-sm cursor-pointer ${
                  isActive
                    ? 'border border-white/15 bg-white/12 text-white shadow-sm'
                    : 'border border-transparent text-slate-300/80 hover:bg-white/7 hover:text-white'
                }`}
              >
                {isActive && (
                  <span
                    aria-hidden="true"
                    className="absolute top-2 bottom-2 left-0.5 hidden w-1 rounded-full bg-sky-400 lg:block"
                  />
                )}
                <Icon className={`h-4.5 w-4.5 shrink-0 ${isActive ? 'text-sky-300' : ''}`} />
                <span className="truncate whitespace-nowrap">{label}</span>
              </button>
            );
          })}
        </nav>
      </div>

      {/* Compact Storage Summary at Bottom of Rail */}
      <div className="hidden px-3.5 lg:block">
        <div className="mica-subcard rounded-xl p-3">
          <p className="text-[11px] font-medium text-slate-400">Выбрано в сборку</p>
          <p className="tabular-nums mt-0.5 text-sm font-semibold text-white">
            {enabledCount} из {totalCount}
          </p>
          <p className="tabular-nums font-mono text-xs text-sky-300">
            {formatSize(totalSizeMb)}
          </p>
        </div>
      </div>
    </aside>
  );
}

interface TopBarProps {
  activeTab: ActiveTab;
  onTabChange: (tab: ActiveTab) => void;
  onDownloadZip: () => void;
  enabledCount: number;
  totalSizeMb: number;
}

export function TopBar({
  activeTab,
  onTabChange,
  onDownloadZip,
  enabledCount,
  totalSizeMb,
}: TopBarProps) {
  const currentTitle = NAV_ITEMS.find((n) => n.id === activeTab)?.label || 'Обзор';

  return (
    <header className="sticky top-0 z-30 border-b border-white/10 bg-slate-950/35 backdrop-blur-xl">
      <div className="flex h-14 items-center justify-between gap-4 px-4 sm:px-6">
        <div className="flex items-center gap-3 min-w-0">
          <button
            type="button"
            onClick={() => onTabChange('overview')}
            className="flex h-8 w-8 shrink-0 items-center justify-center rounded-lg bg-gradient-to-b from-sky-400 to-blue-600 text-white shadow-md md:hidden cursor-pointer"
          >
            <HardDriveDownload className="h-4 w-4" />
          </button>
          <div className="flex items-baseline gap-2.5 truncate">
            <span className="text-sm font-semibold tracking-tight text-white sm:text-base">
              ServiceUSB Studio
            </span>
            <span className="hidden text-xs text-slate-400 sm:inline">·</span>
            <span className="hidden text-xs font-medium text-sky-200/80 sm:inline">
              {currentTitle}
            </span>
          </div>
        </div>

        <div className="flex items-center gap-3 shrink-0">
          <span className="tabular-nums hidden font-mono text-xs text-slate-300 lg:inline">
            {enabledCount} шт. · {formatSize(totalSizeMb)}
          </span>
          <button
            type="button"
            onClick={onDownloadZip}
            className="btn-glow-blue inline-flex shrink-0 items-center gap-2 whitespace-nowrap rounded-full px-4 py-2 text-xs font-semibold sm:text-sm cursor-pointer"
          >
            <Download className="h-4 w-4" />
            <span>Скачать архив (.zip)</span>
          </button>
        </div>
      </div>

      {/* Mobile horizontal tab bar */}
      <div className="flex items-center gap-1 overflow-x-auto border-t border-white/10 px-4 py-1.5 md:hidden">
        {NAV_ITEMS.map((item) => {
          const isActive = activeTab === item.id;
          return (
            <button
              key={item.id}
              type="button"
              onClick={() => onTabChange(item.id)}
              className={`whitespace-nowrap shrink-0 rounded-full px-3 py-1 text-xs font-medium transition-colors cursor-pointer ${
                isActive
                  ? 'bg-sky-500/25 text-white border border-sky-400/40'
                  : 'text-slate-300 hover:bg-white/10 hover:text-white'
              }`}
            >
              {item.label}
            </button>
          );
        })}
      </div>
    </header>
  );
}
