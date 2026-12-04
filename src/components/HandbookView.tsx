import { useState } from 'react';
import { BookOpen, Download, RotateCcw, Search, Wrench } from 'lucide-react';
import {
  DIAGNOSTIC_PLAYBOOKS,
  PlaybookCategory,
  TOOL_CHEAT_SHEETS,
} from '../data/diagnosticPlaybooks';

interface HandbookViewProps {
  onDownloadHandbook: () => void;
}

type HandbookTab = 'all' | PlaybookCategory | 'cheats';

const HANDBOOK_STORAGE_KEY = 'serviceusb_handbook_checks_v1';

const CATEGORY_TABS: { id: HandbookTab; label: string }[] = [
  { id: 'all', label: 'Все сценарии' },
  { id: 'bsod', label: 'BSOD и сбои' },
  { id: 'storage', label: 'Диски и память' },
  { id: 'thermals', label: 'Перегрев и GPU' },
  { id: 'malware', label: 'Вирусы' },
  { id: 'recovery', label: 'Восстановление ОС' },
  { id: 'setup', label: 'Установка ОС и Office' },
  { id: 'cheats', label: 'Шпаргалка по софту' },
];

function loadChecks(): Record<string, boolean> {
  try {
    const raw = window.localStorage.getItem(HANDBOOK_STORAGE_KEY);
    return raw ? (JSON.parse(raw) as Record<string, boolean>) : {};
  } catch {
    return {};
  }
}

export function HandbookView({ onDownloadHandbook }: HandbookViewProps) {
  const [search, setSearch] = useState('');
  const [activeCat, setActiveCat] = useState<HandbookTab>('all');
  const [checks, setChecks] = useState<Record<string, boolean>>(() => loadChecks());

  const toggleCheck = (key: string) => {
    setChecks((prev) => {
      const next = { ...prev, [key]: !prev[key] };
      try {
        window.localStorage.setItem(HANDBOOK_STORAGE_KEY, JSON.stringify(next));
      } catch {
        // Ignore storage errors
      }
      return next;
    });
  };

  const resetChecks = () => {
    setChecks({});
    try {
      window.localStorage.removeItem(HANDBOOK_STORAGE_KEY);
    } catch {
      // Ignore storage errors
    }
  };

  const q = search.trim().toLowerCase();

  const filteredPlaybooks = DIAGNOSTIC_PLAYBOOKS.filter((pb) => {
    if (activeCat !== 'all' && activeCat !== 'cheats' && pb.category !== activeCat) return false;
    if (!q) return true;
    const haystack = [
      pb.title,
      pb.summary,
      pb.tip,
      ...pb.symptoms,
      ...pb.steps.map((s) => `${s.title} ${s.toolName} ${s.folder} ${s.instruction}`),
    ]
      .join(' ')
      .toLowerCase();
    return haystack.includes(q);
  });

  const filteredCheats = TOOL_CHEAT_SHEETS.filter((row) => {
    if (!q) return true;
    return `${row.tool} ${row.folder} ${row.purpose} ${row.howToUse}`.toLowerCase().includes(q);
  });

  return (
    <div className="space-y-5">
      {/* Header */}
      <section className="mica-card rounded-2xl p-5">
        <div className="flex flex-col justify-between gap-4 lg:flex-row lg:items-center">
          <div className="max-w-2xl">
            <div className="flex items-center gap-2 text-sky-300">
              <BookOpen className="h-4 w-4" />
              <span className="text-xs font-semibold">
                Встроенное приложение на флешку · Справочник сервисника.html
              </span>
            </div>
            <h1 className="mt-1 text-lg font-semibold text-white sm:text-xl">
              Справочник диагностики, ремонта ПК и работы с софтом флешки
            </h1>
            <p className="mt-1 text-xs leading-relaxed text-slate-300">
              Этот интерактивный гид автоматически попадает в ZIP-архив и копируется в корень вашей флешки («Справочник сервисника.html» + «Открыть справочник.cmd»). Работает полностью без интернета на любом ПК клиента.
            </p>
          </div>

          <div className="flex flex-wrap items-center gap-2">
            <button
              type="button"
              onClick={resetChecks}
              className="btn-mica inline-flex items-center gap-1.5 whitespace-nowrap rounded-full px-3.5 py-2 text-xs font-medium cursor-pointer"
            >
              <RotateCcw className="h-3.5 w-3.5" />
              <span>Сбросить шаги</span>
            </button>
            <button
              type="button"
              onClick={onDownloadHandbook}
              className="btn-glow-blue inline-flex items-center gap-1.5 whitespace-nowrap rounded-full px-4 py-2 text-xs font-semibold cursor-pointer"
            >
              <Download className="h-3.5 w-3.5" />
              <span>Скачать Справочник.html</span>
            </button>
          </div>
        </div>

        {/* Search & Category Tabs */}
        <div className="mt-4 flex flex-col gap-3 border-t border-white/10 pt-4">
          <div className="relative w-full max-w-2xl">
            <Search className="pointer-events-none absolute top-2.5 left-3 h-4 w-4 text-slate-400" />
            <input
              type="search"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Поиск по симптому, коду ошибки или программе (BSOD, SSD, DDU, Office, Wi-Fi...)"
              className="w-full rounded-xl border border-white/15 bg-slate-950/60 py-2 pr-3 pl-9 text-sm text-white placeholder:text-slate-400 focus:border-sky-400 focus:outline-none"
            />
          </div>

          <div className="flex flex-wrap gap-1.5">
            {CATEGORY_TABS.map((tab) => {
              const active = activeCat === tab.id;
              return (
                <button
                  key={tab.id}
                  type="button"
                  onClick={() => setActiveCat(tab.id)}
                  className={`whitespace-nowrap rounded-full px-3.5 py-1.5 text-xs font-medium transition-all cursor-pointer ${
                    active ? 'btn-glow-blue' : 'btn-mica'
                  }`}
                >
                  {tab.label}
                </button>
              );
            })}
          </div>
        </div>
      </section>

      {/* Cheat Sheets View */}
      {activeCat === 'cheats' ? (
        <section className="mica-card overflow-hidden rounded-2xl">
          <div className="flex items-center gap-2 border-b border-white/10 px-5 py-3.5">
            <Wrench className="h-4 w-4 text-sky-300" />
            <h2 className="text-sm font-semibold text-white">
              Быстрая шпаргалка по ключевым программам на флешке
            </h2>
          </div>

          {filteredCheats.length === 0 ? (
            <div className="p-8 text-center text-xs text-slate-400">
              По запросу «{search}» утилиты не найдены.
            </div>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full border-collapse text-left text-sm">
                <thead>
                  <tr className="border-b border-white/10 bg-slate-950/45 text-xs font-medium text-slate-300">
                    <th className="px-5 py-3">Программа</th>
                    <th className="px-4 py-3">Папка на флешке</th>
                    <th className="px-4 py-3">Для чего нужна</th>
                    <th className="px-5 py-3">Как правильно работать</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-white/8 text-xs">
                  {filteredCheats.map((row) => (
                    <tr key={row.tool} className="hover:bg-white/5">
                      <td className="px-5 py-3 font-semibold text-white">{row.tool}</td>
                      <td className="px-4 py-3 font-mono text-sky-300">{row.folder}</td>
                      <td className="px-4 py-3 text-slate-200">{row.purpose}</td>
                      <td className="px-5 py-3 leading-relaxed text-slate-300">{row.howToUse}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </section>
      ) : (
        /* Diagnostic Playbooks List */
        <div className="grid gap-4">
          {filteredPlaybooks.length === 0 ? (
            <div className="mica-card rounded-2xl p-10 text-center text-xs text-slate-400">
              Сценарии по запросу «{search}» не найдены. Попробуйте очистить строку поиска.
            </div>
          ) : (
            filteredPlaybooks.map((pb) => (
              <section key={pb.id} className="mica-card rounded-2xl p-5">
                <div className="flex flex-wrap items-baseline justify-between gap-2">
                  <span className="text-xs font-semibold text-sky-300">{pb.categoryLabel}</span>
                  <span className="text-xs text-slate-400">
                    Симптомы: {pb.symptoms.join(' · ')}
                  </span>
                </div>

                <h2 className="mt-1 text-base font-semibold text-white">{pb.title}</h2>
                <p className="mt-0.5 text-xs text-slate-300">{pb.summary}</p>

                <div className="mt-4 space-y-2.5">
                  {pb.steps.map((step, idx) => {
                    const key = `${pb.id}:${idx}`;
                    const checked = Boolean(checks[key]);
                    return (
                      <label
                        key={key}
                        className={`flex cursor-pointer items-start gap-3 rounded-xl border p-3.5 transition-colors ${
                          checked
                            ? 'border-emerald-400/35 bg-emerald-500/12 opacity-80'
                            : 'border-white/10 bg-slate-950/40 hover:border-sky-400/40 hover:bg-slate-950/55'
                        }`}
                      >
                        <input
                          type="checkbox"
                          checked={checked}
                          onChange={() => toggleCheck(key)}
                          className="mt-0.5 h-4 w-4 rounded border-white/30 bg-slate-900 text-emerald-400 cursor-pointer"
                        />
                        <div className="min-w-0 flex-1">
                          <div className="flex flex-wrap items-center justify-between gap-2">
                            <span
                              className={`text-sm font-semibold ${
                                checked ? 'text-slate-400 line-through' : 'text-white'
                              }`}
                            >
                              {step.title}
                            </span>
                            <span className="font-mono text-[11px] font-medium text-sky-300">
                              {step.toolName} · {step.folder}
                            </span>
                          </div>
                          <p className="mt-1 text-xs leading-relaxed text-slate-300">
                            {step.instruction}
                          </p>
                        </div>
                      </label>
                    );
                  })}
                </div>

                <div className="mt-3.5 rounded-xl border border-amber-400/30 bg-amber-500/10 px-3.5 py-2.5 text-xs text-amber-100">
                  <span className="font-semibold text-amber-300">Совет мастера: </span>
                  {pb.tip}
                </div>
              </section>
            ))
          )}
        </div>
      )}
    </div>
  );
}
