import { BookOpen, Download, Pause, Play } from 'lucide-react';
import { ActiveTab } from './TopBar';

interface FloatingDockProps {
  activeTab: ActiveTab;
  onNavigate: (tab: ActiveTab) => void;
  onDownloadZip: () => void;
}

export function FloatingDock({
  activeTab,
  onNavigate,
  onDownloadZip,
}: FloatingDockProps) {
  return (
    <div className="pointer-events-none sticky bottom-4 z-20 flex justify-center px-4">
      <div
        role="toolbar"
        aria-label="Быстрая панель действий"
        className="mica-dock pointer-events-auto flex flex-wrap items-center justify-center gap-2 rounded-full px-3 py-2"
      >
        <button
          type="button"
          onClick={() => onNavigate('simulator')}
          className="btn-glow-blue inline-flex items-center gap-2 whitespace-nowrap rounded-full px-4 py-2 text-xs font-semibold sm:text-sm cursor-pointer"
        >
          <Play className="h-3.5 w-3.5 fill-current" />
          <span>{activeTab === 'simulator' ? 'Симуляция сборки' : 'Запустить сборку'}</span>
        </button>

        <button
          type="button"
          onClick={() => onNavigate('simulator')}
          className="btn-mica inline-flex items-center gap-1.5 whitespace-nowrap rounded-full px-3.5 py-2 text-xs font-medium sm:text-sm cursor-pointer"
        >
          <Pause className="h-3.5 w-3.5 text-amber-300" />
          <span>Пауза</span>
        </button>

        <button
          type="button"
          onClick={() => onNavigate('handbook')}
          className={`inline-flex items-center gap-1.5 whitespace-nowrap rounded-full px-3.5 py-2 text-xs font-medium sm:text-sm cursor-pointer ${
            activeTab === 'handbook'
              ? 'border border-sky-400/50 bg-sky-500/20 text-white'
              : 'btn-mica'
          }`}
        >
          <BookOpen className="h-3.5 w-3.5 text-sky-300" />
          <span>Справочник</span>
        </button>

        <button
          type="button"
          onClick={onDownloadZip}
          className="btn-mica hidden items-center gap-1.5 whitespace-nowrap rounded-full px-3.5 py-2 text-xs font-medium sm:inline-flex sm:text-sm cursor-pointer"
        >
          <Download className="h-3.5 w-3.5 text-emerald-300" />
          <span>ZIP</span>
        </button>
      </div>
    </div>
  );
}
