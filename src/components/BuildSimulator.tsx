import { useEffect, useRef, useState } from 'react';
import {
  Bell,
  CheckCircle2,
  FolderOpen,
  Pause,
  Play,
  RotateCcw,
  ScrollText,
  Usb,
  XCircle,
  Zap,
} from 'lucide-react';
import {
  BuildMode,
  BuildOptions,
  DriverPackSettings,
  NotificationSettings,
  PausedSessionCheckpoint,
  SimFileProgress,
  SimLogEntry,
  ToolEntry,
} from '../types/serviceUsb';
import { computeDriverPacksSizeMb, formatSize, getStrategyLabel } from '../utils/catalogLogic';

const CHECKPOINT_STORAGE_KEY = 'serviceusb_sim_checkpoint_v1';

interface BuildSimulatorProps {
  tools: ToolEntry[];
  buildOptions: BuildOptions;
  notifications: NotificationSettings;
  driverSettings: DriverPackSettings;
  onUpdateBuildOptions: (next: BuildOptions) => void;
  onBuildFinished: (summary: string, channelsUsed: string[]) => void;
}

const MODES: { id: BuildMode; title: string; desc: string }[] = [
  { id: '1', title: '1 — Новая флешка + Ventoy', desc: 'Разметка, установка Ventoy, запись всех файлов' },
  { id: '2', title: '2 — Обновить на флешке', desc: 'Докачка новых версий без удаления данных' },
  { id: '3', title: '3 — Обновить только Ventoy', desc: 'Безопасное обновление загрузчика (VTOYCLI /U)' },
  { id: '4', title: '4 — Скачать в папку на ПК', desc: 'Локальный архив без подключения USB' },
];

function loadSavedCheckpoint(): PausedSessionCheckpoint | null {
  try {
    const raw = window.localStorage.getItem(CHECKPOINT_STORAGE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as PausedSessionCheckpoint;
    if (!parsed || !Array.isArray(parsed.items) || parsed.items.length === 0) return null;
    return parsed;
  } catch {
    return null;
  }
}

function saveCheckpointToStorage(cp: PausedSessionCheckpoint) {
  try {
    window.localStorage.setItem(CHECKPOINT_STORAGE_KEY, JSON.stringify(cp));
  } catch {
    // Ignore storage quota errors
  }
}

function clearCheckpointFromStorage() {
  try {
    window.localStorage.removeItem(CHECKPOINT_STORAGE_KEY);
  } catch {
    // Ignore storage errors
  }
}

function formatClock(totalSeconds: number): string {
  const mins = Math.floor(totalSeconds / 60);
  const secs = totalSeconds % 60;
  return `${String(mins).padStart(2, '0')}:${String(secs).padStart(2, '0')}`;
}

export function BuildSimulator({
  tools,
  buildOptions,
  notifications,
  driverSettings,
  onUpdateBuildOptions,
  onBuildFinished,
}: BuildSimulatorProps) {
  const [running, setRunning] = useState(false);
  const [paused, setPaused] = useState(false);
  const [completed, setCompleted] = useState(false);
  const [cancelled, setCancelled] = useState(false);
  const [simulatedDrive, setSimulatedDrive] = useState('D: (SERVICE — 64 ГБ USB 3.2)');
  const [items, setItems] = useState<SimFileProgress[]>([]);
  const [logs, setLogs] = useState<SimLogEntry[]>([]);
  const [overallPct, setOverallPct] = useState(0);
  const [resumeTriggered, setResumeTriggered] = useState(false);
  const [elapsedSeconds, setElapsedSeconds] = useState(0);
  const [savedCheckpoint, setSavedCheckpoint] = useState<PausedSessionCheckpoint | null>(() =>
    loadSavedCheckpoint()
  );

  const timerRef = useRef<number | null>(null);
  const elapsedTimerRef = useRef<number | null>(null);
  const glitchHappenedRef = useRef(false);
  const folderInputRef = useRef<HTMLInputElement | null>(null);
  const itemsRef = useRef<SimFileProgress[]>([]);
  const logsRef = useRef<SimLogEntry[]>([]);
  const overallPctRef = useRef(0);
  const elapsedRef = useRef(0);

  useEffect(() => {
    itemsRef.current = items;
  }, [items]);

  useEffect(() => {
    logsRef.current = logs;
  }, [logs]);

  useEffect(() => {
    overallPctRef.current = overallPct;
  }, [overallPct]);

  useEffect(() => {
    elapsedRef.current = elapsedSeconds;
  }, [elapsedSeconds]);

  const activeTools = tools.filter((t) => t.enabled);

  const handleBrowseFolder = async () => {
    const winWithPicker = window as unknown as {
      showDirectoryPicker?: () => Promise<{ name: string }>;
    };
    if (typeof winWithPicker.showDirectoryPicker === 'function') {
      try {
        const handle = await winWithPicker.showDirectoryPicker();
        if (handle?.name) {
          onUpdateBuildOptions({
            ...buildOptions,
            localFolderPath: `C:\\${handle.name}`,
          });
          return;
        }
      } catch {
        // User cancelled or iframe blocked showDirectoryPicker; fall through to webkitdirectory input
      }
    }
    folderInputRef.current?.click();
  };

  useEffect(() => {
    return () => {
      if (timerRef.current) window.clearInterval(timerRef.current);
      if (elapsedTimerRef.current) window.clearInterval(elapsedTimerRef.current);
    };
  }, []);

  const stopTimers = () => {
    if (timerRef.current) {
      window.clearInterval(timerRef.current);
      timerRef.current = null;
    }
    if (elapsedTimerRef.current) {
      window.clearInterval(elapsedTimerRef.current);
      elapsedTimerRef.current = null;
    }
  };

  const appendLog = (level: SimLogEntry['level'], text: string) => {
    const now = new Date();
    const time = now.toTimeString().slice(0, 8);
    setLogs((prev) => [...prev.slice(-80), { id: `${Date.now()}-${Math.random()}`, time, level, text }]);
  };

  const resetSimulation = () => {
    stopTimers();
    clearCheckpointFromStorage();
    setSavedCheckpoint(null);
    setRunning(false);
    setPaused(false);
    setCompleted(false);
    setCancelled(false);
    setItems([]);
    setLogs([]);
    setOverallPct(0);
    setElapsedSeconds(0);
    setResumeTriggered(false);
    glitchHappenedRef.current = false;
  };

  const cancelSimulation = () => {
    stopTimers();
    clearCheckpointFromStorage();
    setSavedCheckpoint(null);
    setRunning(false);
    setPaused(false);
    setCompleted(false);
    setCancelled(true);
    setItems((prev) =>
      prev.map((item) =>
        item.status === 'downloading' || item.status === 'retrying_resume' || item.status === 'extracting'
          ? { ...item, status: 'skipped', speedMbps: 0, detail: 'Отменено пользователем' }
          : item
      )
    );
    appendLog('warn', 'Сборка отменена пользователем (cancel.flag · активные загрузки остановлены).');
  };

  const startLoop = (isResuming: boolean) => {
    stopTimers();

    elapsedTimerRef.current = window.setInterval(() => {
      setElapsedSeconds((s) => s + 1);
    }, 1000);

    if (isResuming) {
      appendLog('info', 'Возобновление сборки с чекпоинта (_Builder\\session.json)...');
    }

    timerRef.current = window.setInterval(() => {
      setItems((prev) => {
        const next = prev.map((item) => ({ ...item }));
        const streams = Math.max(1, buildOptions.parallelStreams);

        let activeCount = next.filter(
          (i) => i.status === 'downloading' || i.status === 'retrying_resume' || i.status === 'extracting'
        ).length;

        for (const item of next) {
          if (activeCount >= streams) break;
          if (item.status === 'queued') {
            item.status = 'downloading';
            item.speedMbps =
              item.strategy === 'aria2'
                ? 68
                : item.strategy === 'office'
                  ? 58
                  : item.strategy === 'fido'
                    ? 54
                    : 38;
            if (item.downloadedMb > 0) {
              item.detail = `Докачка -C - с ${Math.round(item.downloadedMb)} МБ`;
            } else {
              item.detail =
                item.strategy === 'fido'
                  ? 'Fido.ps1 -> запрос URL Microsoft...'
                  : item.strategy === 'aria2'
                    ? 'aria2c (-x 4 -s 4 --seed-time=0)'
                    : item.strategy === 'office'
                      ? 'ODT setup.exe /download configuration.xml'
                      : item.strategy === 'winget'
                        ? 'winget download --accept-package-agreements'
                        : 'curl.exe -L --fail';
            }
            activeCount += 1;
          }
        }

        for (const item of next) {
          if (item.status === 'retrying_resume') {
            item.status = 'downloading';
            item.detail = `curl.exe -C - докачка с ${Math.round(item.resumedFromMb || 0)} МБ`;
            continue;
          }

          if (item.status === 'extracting') {
            item.status = 'done';
            item.speedMbps = 0;
            item.detail = 'Распаковано и проверено';
            appendLog('success', `Готово: ${item.name} -> ${item.folder}`);
            continue;
          }

          if (item.status === 'downloading') {
            if (
              !glitchHappenedRef.current &&
              buildOptions.resumeWithCurl &&
              item.totalMb >= 500 &&
              item.downloadedMb >= item.totalMb * 0.35
            ) {
              glitchHappenedRef.current = true;
              setResumeTriggered(true);
              item.status = 'retrying_resume';
              item.resumedFromMb = item.downloadedMb;
              item.speedMbps = 0;
              item.detail = `Обрыв сети на ${Math.round(item.downloadedMb)} МБ -> авторестарт -C -`;
              appendLog(
                'warn',
                `Сбой соединения на ${item.name} (${Math.round(item.downloadedMb)} МБ). Докачка curl.exe -C - без потери прогресса...`
              );
              continue;
            }

            const chunk = Math.max(item.totalMb * 0.14, 24);
            item.downloadedMb = Math.min(item.totalMb, item.downloadedMb + chunk);
            if (item.downloadedMb >= item.totalMb) {
              if (item.totalMb < 100) {
                item.status = 'extracting';
                item.detail = 'Проверка SHA-256 / распаковка';
              } else {
                item.status = 'done';
                item.speedMbps = 0;
                item.detail = buildOptions.verifyChecksums ? 'Готово · Проверено' : 'Готово';
                appendLog('success', `Готово: ${item.name} (${formatSize(item.totalMb)})`);
              }
            }
          }
        }

        const totalMbAll = next.reduce((acc, i) => acc + i.totalMb, 0) || 1;
        const doneMbAll = next.reduce((acc, i) => acc + i.downloadedMb, 0);
        const pct = Math.min(100, Math.round((doneMbAll / totalMbAll) * 100));
        setOverallPct(pct);

        const allDone = next.every((i) => i.status === 'done' || i.status === 'skipped');
        if (allDone) {
          stopTimers();
          clearCheckpointFromStorage();
          setSavedCheckpoint(null);
          setRunning(false);
          setPaused(false);
          setCompleted(true);
          setOverallPct(100);
          const channels = getActiveNotificationChannels(notifications);
          const msg = `Сборка завершена (${next.length} позиций, ${formatSize(totalMbAll)}). Каналы: ${channels.join(', ') || 'локально'}.`;
          appendLog('success', `ГОТОВО! Отправка уведомлений: ${channels.join(' · ') || 'только лог'}`);
          onBuildFinished(msg, channels);
        }

        return next;
      });
    }, 340);
  };

  const startSimulation = () => {
    stopTimers();
    clearCheckpointFromStorage();
    setSavedCheckpoint(null);
    glitchHappenedRef.current = false;

    const baseQueue = activeTools.slice(0, 10);
    const officeTools = activeTools.filter((t) => t.type === 'office');
    const seenIds = new Set(baseQueue.map((t) => t.id));
    const combinedQueue = [...baseQueue];
    for (const ot of officeTools) {
      if (!seenIds.has(ot.id)) {
        combinedQueue.push(ot);
        seenIds.add(ot.id);
      }
    }

    const queueTools = buildOptions.mode === '3' ? [] : combinedQueue;

    const initialItems: SimFileProgress[] = queueTools.map((t) => ({
      toolId: t.id,
      name: t.name,
      strategy: t.type,
      folder: t.folder,
      totalMb: t.sizeMb,
      downloadedMb: 0,
      speedMbps: 0,
      status: 'queued',
      detail: 'В очереди',
    }));

    if (buildOptions.mode !== '3' && driverSettings.preset !== 'none') {
      const packSizeMb = computeDriverPacksSizeMb(driverSettings);
      const engineName = driverSettings.engine === 'sdi' ? 'SDI Classic' : 'SDIO';
      initialItems.push({
        toolId: 'driver-packs-auto',
        name: `Драйверпаки ${engineName} (${
          driverSettings.preset === 'full'
            ? 'Полный пак'
            : driverSettings.preset === 'indexes_only'
              ? 'Индексы'
              : driverSettings.preset === 'missing_this_pc'
                ? 'Для этого ПК'
                : driverSettings.selectedCategories.join(', ') || 'Индексы'
        })`,
        strategy: 'aria2',
        folder: driverSettings.engine === 'sdi' ? 'Drivers\\SDI' : 'Drivers\\SDIO',
        totalMb: packSizeMb,
        downloadedMb: 0,
        speedMbps: 0,
        status: 'queued',
        detail: 'aria2c --select-file / CLI -nogui',
      });
    }

    setItems(initialItems);
    setLogs([]);
    setCompleted(false);
    setCancelled(false);
    setPaused(false);
    setResumeTriggered(false);
    setOverallPct(0);
    setElapsedSeconds(0);
    setRunning(true);

    const targetDisplay =
      buildOptions.mode === '4'
        ? buildOptions.localFolderPath.trim() || 'C:\\ServiceUSB'
        : simulatedDrive;
    appendLog('info', `Старт режима ${buildOptions.mode} · Целевой путь: ${targetDisplay}`);
    if (buildOptions.mode === '1') {
      appendLog(
        'warn',
        `Ventoy2Disk VTOYCLI /I /NOUSBCheck ${buildOptions.partitionScheme === 'GPT' ? '/GPT' : ''} -> метка ${buildOptions.targetLabel}`
      );
    } else if (buildOptions.mode === '3') {
      appendLog('info', 'Ventoy2Disk VTOYCLI /U — обновление загрузчика...');
    }

    if (buildOptions.mode === '3') {
      window.setTimeout(() => {
        setOverallPct(100);
        setRunning(false);
        setCompleted(true);
        appendLog('success', 'Ventoy успешно обновлён без потери файлов.');
        const activeChannels = getActiveNotificationChannels(notifications);
        onBuildFinished('Ventoy на флешке обновлён без потери данных.', activeChannels);
      }, 900);
      return;
    }

    startLoop(false);
  };

  const pauseSimulation = () => {
    if (!running) return;
    stopTimers();

    const pausedItems: SimFileProgress[] = itemsRef.current.map((item) => {
      if (item.status === 'downloading' || item.status === 'retrying_resume') {
        return {
          ...item,
          status: 'queued',
          speedMbps: 0,
          resumedFromMb: item.downloadedMb,
          detail: `Пауза · сохранено ${formatSize(item.downloadedMb)} (.part / .aria2)`,
        };
      }
      if (item.status === 'extracting') {
        return {
          ...item,
          status: 'done',
          speedMbps: 0,
          detail: 'Распаковано и проверено',
        };
      }
      return item;
    });

    const targetDisplay =
      buildOptions.mode === '4'
        ? buildOptions.localFolderPath.trim() || 'C:\\ServiceUSB'
        : simulatedDrive;

    const pauseTime = new Date();
    const pauseLogEntry: SimLogEntry = {
      id: `${Date.now()}-pause`,
      time: pauseTime.toTimeString().slice(0, 8),
      level: 'warn',
      text: `Пауза: чекпоинт сохранён в _Builder\\session.json (${overallPctRef.current}%). Можно выключать ПК и продолжить завтра.`,
    };
    const nextLogs = [...logsRef.current.slice(-79), pauseLogEntry];

    const checkpoint: PausedSessionCheckpoint = {
      savedAt: pauseTime.toLocaleString('ru-RU', {
        day: '2-digit',
        month: '2-digit',
        hour: '2-digit',
        minute: '2-digit',
      }),
      mode: buildOptions.mode,
      targetPath: targetDisplay,
      overallPct: overallPctRef.current,
      items: pausedItems,
      logs: nextLogs,
      resumeTriggered,
      elapsedSeconds: elapsedRef.current,
    };

    saveCheckpointToStorage(checkpoint);
    setSavedCheckpoint(checkpoint);
    setItems(pausedItems);
    setLogs(nextLogs);
    setRunning(false);
    setPaused(true);
  };

  const resumeFromCheckpoint = () => {
    const cp = savedCheckpoint || loadSavedCheckpoint();
    if (!cp) return;

    if (cp.mode === '4' && cp.targetPath) {
      onUpdateBuildOptions({ ...buildOptions, mode: '4', localFolderPath: cp.targetPath });
    } else if (cp.mode !== buildOptions.mode) {
      onUpdateBuildOptions({ ...buildOptions, mode: cp.mode });
    }

    setItems(cp.items);
    setLogs(cp.logs);
    setOverallPct(cp.overallPct);
    setResumeTriggered(cp.resumeTriggered);
    setElapsedSeconds(cp.elapsedSeconds);
    glitchHappenedRef.current = cp.resumeTriggered;
    setPaused(false);
    setCompleted(false);
    setCancelled(false);
    setRunning(true);
    startLoop(true);
  };

  const totalQueueMb = items.reduce((acc, i) => acc + i.totalMb, 0);
  const downloadedQueueMb = items.reduce((acc, i) => acc + i.downloadedMb, 0);
  const doneItemsCount = items.filter((i) => i.status === 'done').length;
  const activeItem =
    items.find(
      (i) => i.status === 'downloading' || i.status === 'retrying_resume' || i.status === 'extracting'
    ) ||
    items.find((i) => i.status === 'queued') ||
    null;

  const activeStageIndex = completed
    ? 3
    : activeItem?.status === 'extracting'
      ? 2
      : running || paused || cancelled
        ? activeItem
          ? 1
          : 0
        : -1;

  const stageSteps = [
    { id: 'prepare', label: '1. Подготовка' },
    { id: 'download', label: '2. Скачивание' },
    { id: 'extract', label: '3. Установка' },
    { id: 'done', label: '4. Готово' },
  ];

  const activeItemPct = activeItem
    ? Math.min(100, Math.round((activeItem.downloadedMb / (activeItem.totalMb || 1)) * 100))
    : completed
      ? 100
      : 0;

  return (
    <div className="space-y-5">
      {/* Control Header */}
      <section className="mica-card rounded-2xl p-5">
        <div className="flex flex-col justify-between gap-4 lg:flex-row lg:items-center">
          <div>
            <h1 className="text-lg font-semibold text-white">
              Симулятор сборки и тестирования уведомлений
            </h1>
            <p className="mt-0.5 text-xs text-slate-300">
              Наглядно демонстрирует многопоточную очередь, докачку с места обрыва (curl -C -), паузу и срабатывание уведомлений.
            </p>
          </div>

          <div className="flex flex-wrap items-center gap-2">
            {running ? (
              <>
                <button
                  type="button"
                  onClick={pauseSimulation}
                  className="btn-glow-amber inline-flex items-center gap-2 whitespace-nowrap rounded-full px-4 py-2 text-sm font-semibold cursor-pointer"
                >
                  <Pause className="h-4 w-4" />
                  <span>Пауза</span>
                </button>
                <button
                  type="button"
                  onClick={cancelSimulation}
                  className="inline-flex items-center gap-2 whitespace-nowrap rounded-full border border-rose-400/50 bg-rose-500/20 px-4 py-2 text-sm font-semibold text-rose-100 transition hover:bg-rose-500/35 cursor-pointer"
                >
                  <XCircle className="h-4 w-4 text-rose-300" />
                  <span>Отмена</span>
                </button>
              </>
            ) : paused || (savedCheckpoint && items.length === 0) ? (
              <>
                <button
                  type="button"
                  onClick={resumeFromCheckpoint}
                  className="btn-glow-amber inline-flex items-center gap-2 whitespace-nowrap rounded-full px-4 py-2 text-sm font-semibold cursor-pointer"
                >
                  <Play className="h-4 w-4" />
                  <span>Продолжить с места паузы</span>
                </button>
                <button
                  type="button"
                  onClick={startSimulation}
                  className="btn-glow-blue inline-flex items-center gap-2 whitespace-nowrap rounded-full px-4 py-2 text-sm font-semibold cursor-pointer"
                >
                  <Play className="h-4 w-4" />
                  <span>Начать заново</span>
                </button>
                <button
                  type="button"
                  onClick={cancelSimulation}
                  className="inline-flex items-center gap-1.5 whitespace-nowrap rounded-full border border-rose-400/45 bg-rose-500/15 px-3.5 py-2 text-sm font-medium text-rose-200 transition hover:bg-rose-500/30 cursor-pointer"
                >
                  <XCircle className="h-4 w-4 text-rose-300" />
                  <span>Отмена</span>
                </button>
              </>
            ) : (
              <>
                <button
                  type="button"
                  onClick={startSimulation}
                  className="btn-glow-blue inline-flex items-center gap-2 whitespace-nowrap rounded-full px-5 py-2 text-sm font-semibold cursor-pointer"
                >
                  <Play className="h-4 w-4" />
                  <span>Запустить сборку</span>
                </button>
                {(completed || cancelled || logs.length > 0) && (
                  <button
                    type="button"
                    onClick={resetSimulation}
                    className="btn-mica inline-flex items-center gap-1.5 whitespace-nowrap rounded-full px-3.5 py-2 text-sm font-medium cursor-pointer"
                  >
                    <RotateCcw className="h-4 w-4" />
                    <span>Сброс</span>
                  </button>
                )}
              </>
            )}
          </div>
        </div>

        {/* Mode & Engine Options */}
        <div className="mt-5 grid gap-4 lg:grid-cols-12">
          <div className="grid gap-2.5 sm:grid-cols-2 lg:col-span-7">
            {MODES.map((m) => {
              const selected = buildOptions.mode === m.id;
              return (
                <button
                  key={m.id}
                  type="button"
                  disabled={running}
                  onClick={() => onUpdateBuildOptions({ ...buildOptions, mode: m.id })}
                  className={`rounded-xl border p-3.5 text-left transition-all cursor-pointer ${
                    selected
                      ? 'border-sky-400/50 bg-sky-500/15 shadow-[inset_0_1px_0_rgba(255,255,255,0.18)]'
                      : 'border-white/10 bg-slate-950/35 hover:border-white/25 hover:bg-slate-950/50'
                  } disabled:opacity-60`}
                >
                  <p className="text-xs font-semibold text-white">{m.title}</p>
                  <p className="mt-0.5 text-[11px] text-slate-300">{m.desc}</p>
                </button>
              );
            })}
          </div>

          <div className="mica-subcard space-y-3 rounded-xl p-4 lg:col-span-5">
            {buildOptions.mode === '4' ? (
              <div>
                <label className="flex items-center gap-1.5 text-xs font-medium text-slate-200">
                  <FolderOpen className="h-3.5 w-3.5 text-sky-300" />
                  <span>Папка для сохранения на ПК</span>
                </label>
                <div className="mt-1.5 flex gap-1.5">
                  <input
                    type="text"
                    aria-label="Путь к папке на ПК"
                    disabled={running}
                    value={buildOptions.localFolderPath}
                    onChange={(e) =>
                      onUpdateBuildOptions({ ...buildOptions, localFolderPath: e.target.value })
                    }
                    placeholder="C:\ServiceUSB"
                    className="min-w-0 flex-1 rounded-xl border border-white/15 bg-slate-950/60 px-2.5 py-1.5 font-mono text-xs text-white focus:border-sky-400 focus:outline-none"
                  />
                  <button
                    type="button"
                    disabled={running}
                    onClick={() => void handleBrowseFolder()}
                    className="btn-mica shrink-0 rounded-xl px-3 py-1.5 text-xs font-medium disabled:opacity-50 cursor-pointer"
                  >
                    Выбрать...
                  </button>
                  <input
                    ref={folderInputRef}
                    type="file"
                    aria-hidden="true"
                    className="hidden"
                    webkitdirectory=""
                    onChange={(e) => {
                      const files = e.target.files;
                      if (files && files.length > 0) {
                        const rel = (files[0] as File & { webkitRelativePath?: string }).webkitRelativePath || '';
                        const rootName = rel.split('/')[0];
                        if (rootName) {
                          onUpdateBuildOptions({
                            ...buildOptions,
                            localFolderPath: `C:\\${rootName}`,
                          });
                        }
                      }
                    }}
                  />
                </div>
                <div className="mt-2 flex flex-wrap gap-1.5">
                  {['C:\\ServiceUSB', 'D:\\ServiceUSB', '%USERPROFILE%\\Desktop\\ServiceUSB'].map(
                    (presetPath) => (
                      <button
                        key={presetPath}
                        type="button"
                        disabled={running}
                        onClick={() =>
                          onUpdateBuildOptions({ ...buildOptions, localFolderPath: presetPath })
                        }
                        className={`rounded-lg border px-2 py-0.5 font-mono text-[11px] transition-colors cursor-pointer ${
                          buildOptions.localFolderPath === presetPath
                            ? 'border-sky-400/50 bg-sky-500/20 text-sky-200'
                            : 'border-white/10 bg-slate-950/50 text-slate-300 hover:border-white/25'
                        }`}
                      >
                        {presetPath}
                      </button>
                    )
                  )}
                </div>
              </div>
            ) : (
              <div>
                <label className="flex items-center gap-1.5 text-xs font-medium text-slate-200">
                  <Usb className="h-3.5 w-3.5 text-sky-300" />
                  <span>Целевой накопитель (симуляция)</span>
                </label>
                <select
                  value={simulatedDrive}
                  disabled={running}
                  onChange={(e) => setSimulatedDrive(e.target.value)}
                  className="mt-1.5 w-full rounded-xl border border-white/15 bg-slate-950/60 px-2.5 py-1.5 text-xs text-white focus:border-sky-400 focus:outline-none"
                >
                  <option className="bg-slate-900" value="D: (SERVICE — 64 ГБ USB 3.2)">D: (SERVICE — 64 ГБ USB 3.2)</option>
                  <option className="bg-slate-900" value="E: (Kingston DataTraveler — 128 ГБ)">E: (Kingston DataTraveler — 128 ГБ)</option>
                  <option className="bg-slate-900" value="F: (SanDisk Extreme PRO — 256 ГБ)">F: (SanDisk Extreme PRO — 256 ГБ)</option>
                </select>
              </div>
            )}

            <div className="grid grid-cols-2 gap-3">
              <div>
                <label className="block text-[11px] font-medium text-slate-300">
                  Параллельных потоков ({buildOptions.parallelStreams})
                </label>
                <input
                  type="range"
                  min={1}
                  max={6}
                  disabled={running}
                  value={buildOptions.parallelStreams}
                  onChange={(e) =>
                    onUpdateBuildOptions({ ...buildOptions, parallelStreams: Number(e.target.value) })
                  }
                  className="mt-1.5 w-full accent-sky-400"
                />
              </div>
              <div>
                <label className="block text-[11px] font-medium text-slate-300">Разметка Ventoy</label>
                <select
                  value={buildOptions.partitionScheme}
                  disabled={running}
                  onChange={(e) =>
                    onUpdateBuildOptions({
                      ...buildOptions,
                      partitionScheme: e.target.value as 'MBR' | 'GPT',
                    })
                  }
                  className="mt-1 w-full rounded-xl border border-white/15 bg-slate-950/60 px-2 py-1 text-xs text-white"
                >
                  <option className="bg-slate-900" value="MBR">MBR (старые + новые ПК)</option>
                  <option className="bg-slate-900" value="GPT">GPT (только UEFI)</option>
                </select>
              </div>
            </div>

            <div className="flex flex-wrap gap-4 pt-1 text-xs">
              <label className="flex cursor-pointer items-center gap-1.5 text-slate-200">
                <input
                  type="checkbox"
                  disabled={running}
                  checked={buildOptions.resumeWithCurl}
                  onChange={(e) =>
                    onUpdateBuildOptions({ ...buildOptions, resumeWithCurl: e.target.checked })
                  }
                  className="rounded border-white/30 bg-slate-900 text-sky-400"
                />
                <span>Докачка curl -C -</span>
              </label>
              <label className="flex cursor-pointer items-center gap-1.5 text-slate-200">
                <input
                  type="checkbox"
                  disabled={running}
                  checked={buildOptions.useAria2ForLargeFiles}
                  onChange={(e) =>
                    onUpdateBuildOptions({
                      ...buildOptions,
                      useAria2ForLargeFiles: e.target.checked,
                    })
                  }
                  className="rounded border-white/30 bg-slate-900 text-sky-400"
                />
                <span>Многопоток aria2c</span>
              </label>
            </div>
          </div>
        </div>
      </section>

      {/* Paused / Saved Checkpoint Banner */}
      {!running && (paused || savedCheckpoint) && !completed && savedCheckpoint && (
        <section
          role="region"
          aria-label="Приостановленная сборка"
          className="flex flex-col justify-between gap-3 rounded-2xl border border-amber-400/35 bg-amber-500/12 p-4 backdrop-blur-xl sm:flex-row sm:items-center"
        >
          <div className="flex items-start gap-3">
            <Pause className="mt-0.5 h-5 w-5 shrink-0 text-amber-300" />
            <div>
              <h2 className="text-sm font-semibold text-amber-100">
                Сборка на паузе — чекпоинт сохранён (_Builder\session.json)
              </h2>
              <p className="mt-0.5 tabular-nums text-xs text-amber-200/85">
                Сохранено {savedCheckpoint.savedAt} · Путь: {savedCheckpoint.targetPath} · Прогресс: {savedCheckpoint.overallPct}%. Можно закрыть вкладку или выключить ПК — недокачанные .part / .aria2 файлы продолжат загрузку при нажатии «Продолжить с места паузы».
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={resumeFromCheckpoint}
            className="btn-glow-amber inline-flex shrink-0 items-center gap-1.5 whitespace-nowrap rounded-full px-4 py-2 text-xs font-semibold cursor-pointer"
          >
            <Play className="h-3.5 w-3.5" />
            <span>Продолжить с места паузы</span>
          </button>
        </section>
      )}

      {/* Cancelled Banner */}
      {cancelled && !running && (
        <section
          role="region"
          aria-label="Сборка отменена"
          className="flex flex-col justify-between gap-3 rounded-2xl border border-rose-400/35 bg-rose-500/12 p-4 backdrop-blur-xl sm:flex-row sm:items-center"
        >
          <div className="flex items-start gap-3">
            <XCircle className="mt-0.5 h-5 w-5 shrink-0 text-rose-300" />
            <div>
              <h2 className="text-sm font-semibold text-rose-100">
                Сборка отменена пользователем
              </h2>
              <p className="mt-0.5 text-xs text-rose-200/85">
                Все активные процессы загрузки остановлены через cancel.flag. Вы можете изменить параметры и запустить сборку заново.
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={startSimulation}
            className="btn-glow-blue inline-flex shrink-0 items-center gap-1.5 whitespace-nowrap rounded-full px-4 py-2 text-xs font-semibold cursor-pointer"
          >
            <Play className="h-3.5 w-3.5" />
            <span>Запустить снова</span>
          </button>
        </section>
      )}

      {/* Completion Notification Banner */}
      {completed && (
        <section
          role="region"
          aria-label="Уведомление о завершении сборки"
          className="flex flex-col justify-between gap-3 rounded-2xl border border-emerald-400/35 bg-emerald-500/12 p-4 backdrop-blur-xl sm:flex-row sm:items-center"
        >
          <div className="flex items-start gap-3">
            <CheckCircle2 className="mt-0.5 h-5 w-5 shrink-0 text-emerald-300" />
            <div>
              <h2 className="text-sm font-semibold text-emerald-100">
                Сборка завершена — система уведомлений сработала
              </h2>
              <p className="mt-0.5 text-xs text-emerald-200/85">
                Все файлы загружены и проверены{resumeTriggered ? ' (включая успешную докачку через curl -C - после обрыва сети)' : ''}. Оповещение отправлено через: {getActiveNotificationChannels(notifications).join(', ') || 'внутренний лог'}.
              </p>
            </div>
          </div>
          <div className="flex shrink-0 items-center gap-1.5 font-mono text-xs font-medium text-emerald-300">
            <Bell className="h-4 w-4" />
            <span>100% Готово</span>
          </div>
        </section>
      )}

      {/* Progress & Live Console */}
      <div className="grid gap-5 lg:grid-cols-12">
        <section className="mica-card rounded-2xl p-4 lg:col-span-7">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <h2 className="text-sm font-semibold text-white">Очередь загрузки</h2>
            <div className="tabular-nums flex items-center gap-3 font-mono text-xs text-slate-300">
              {items.length > 0 && (
                <>
                  <span>
                    {doneItemsCount}/{items.length} поз.
                  </span>
                  <span>·</span>
                  <span>
                    {formatSize(downloadedQueueMb)} / {formatSize(totalQueueMb)}
                  </span>
                  <span>·</span>
                  <span>{formatClock(elapsedSeconds)}</span>
                </>
              )}
              <span className="font-semibold text-sky-300">{overallPct}%</span>
            </div>
          </div>
          <div className="relative mt-2 h-2.5 w-full overflow-hidden rounded-full bg-slate-950/60 p-0.5 ring-1 ring-white/10">
            <div
              className={`h-full rounded-full transition-all duration-200 ${
                cancelled
                  ? 'bg-gradient-to-r from-rose-500 to-rose-400'
                  : paused
                    ? 'bg-gradient-to-r from-amber-400 to-orange-500'
                    : completed
                      ? 'bg-gradient-to-r from-emerald-400 to-teal-400 shadow-[0_0_10px_rgba(52,211,153,0.5)]'
                      : 'bg-gradient-to-r from-sky-400 to-blue-500 shadow-[0_0_10px_rgba(56,189,248,0.6)]'
              }`}
              style={{ width: `${overallPct}%` }}
            />
          </div>

          {/* 4-Step Animated Stage Strip */}
          <div className="mt-3 grid grid-cols-2 gap-2 sm:grid-cols-4">
            {stageSteps.map((st, idx) => {
              const isDone = completed || (activeStageIndex > idx && !cancelled);
              const isActive = running && activeStageIndex === idx;
              return (
                <div
                  key={st.id}
                  className={`flex items-center justify-center gap-1.5 rounded-xl border px-2.5 py-1.5 text-[11px] font-medium transition-all ${
                    isDone
                      ? 'border-emerald-400/40 bg-emerald-500/15 text-emerald-200'
                      : isActive
                        ? 'animate-stage-pulse border-sky-400/60 bg-sky-500/20 text-white'
                        : 'border-white/10 bg-slate-950/40 text-slate-400'
                  }`}
                >
                  <span
                    className={`h-2 w-2 shrink-0 rounded-full transition-colors ${
                      isDone
                        ? 'bg-emerald-400 shadow-[0_0_6px_rgba(52,211,153,0.8)]'
                        : isActive
                          ? 'bg-sky-300 shadow-[0_0_8px_rgba(125,211,252,0.9)]'
                          : 'bg-slate-600'
                    }`}
                  />
                  <span className="truncate">{st.label}</span>
                </div>
              );
            })}
          </div>

          {/* Dedicated Live Current App / ISO Download & Install Telemetry */}
          {(activeItem || running || completed || paused || cancelled) && (
            <div className="mt-3 rounded-xl border border-sky-400/25 bg-slate-950/55 p-3">
              <div className="flex items-center justify-between gap-2">
                <div className="flex min-w-0 items-center gap-2.5">
                  <span className="relative flex h-3 w-3 shrink-0 items-center justify-center">
                    {running && (
                      <span className="animate-dot-halo absolute inset-0 m-auto h-2 w-2 origin-center rounded-full bg-sky-400" />
                    )}
                    <span
                      className={`relative h-2 w-2 rounded-full ${
                        cancelled
                          ? 'bg-rose-400'
                          : paused
                            ? 'bg-amber-400'
                            : completed
                              ? 'bg-emerald-400'
                              : 'bg-sky-400'
                      }`}
                    />
                  </span>
                  <span className="truncate text-xs font-semibold text-white">
                    {completed
                      ? 'Все этапы завершены'
                      : cancelled
                        ? 'Остановлено пользователем'
                        : activeItem
                          ? activeItem.name
                          : 'Подготовка среды и проверка диска...'}
                  </span>
                  {activeItem && !completed && (
                    <span className="hidden shrink-0 rounded-md border border-sky-400/30 bg-sky-500/15 px-1.5 py-0.5 font-mono text-[10px] text-sky-200 sm:inline">
                      {getStrategyLabel(activeItem.strategy)}
                    </span>
                  )}
                </div>
                <span className="tabular-nums shrink-0 font-mono text-xs font-semibold text-sky-300">
                  {activeItemPct}%
                </span>
              </div>

              <div className="relative mt-2 h-2 w-full overflow-hidden rounded-full bg-slate-900">
                <div
                  className={`h-full rounded-full transition-all duration-200 ${
                    cancelled
                      ? 'bg-rose-400'
                      : paused
                        ? 'bg-amber-400'
                        : completed
                          ? 'bg-emerald-400'
                          : 'bg-gradient-to-r from-cyan-400 via-sky-400 to-blue-500'
                  }`}
                  style={{ width: `${activeItemPct}%` }}
                />
                {running && (
                  <div
                    aria-hidden="true"
                    className="animate-progress-sweep pointer-events-none absolute inset-y-0 left-0 w-1/3 bg-gradient-to-r from-transparent via-white/40 to-transparent"
                  />
                )}
              </div>

              <div className="mt-1.5 flex flex-wrap items-center justify-between gap-2 text-[11px] text-slate-300">
                <span className="truncate">
                  {completed
                    ? 'Готово к работе с USB-накопителем'
                    : cancelled
                      ? 'Временные процессы остановлены'
                      : activeItem
                        ? activeItem.detail
                        : 'Инициализация'}
                </span>
                {activeItem && (
                  <span className="tabular-nums shrink-0 font-mono text-sky-200">
                    {formatSize(activeItem.downloadedMb)} / {formatSize(activeItem.totalMb)}
                    {activeItem.speedMbps > 0 ? ` · ${activeItem.speedMbps} МБ/с` : ''}
                  </span>
                )}
              </div>
            </div>
          )}

          {items.length === 0 ? (
            <div className="py-12 text-center text-xs text-slate-400">
              Нажмите «Запустить сборку», чтобы увидеть в работе многопоточную загрузку, докачку -C -, паузу с чекпоинтом и финальные уведомления.
            </div>
          ) : (
            <div className="mt-4 max-h-80 space-y-2.5 overflow-y-auto pr-1">
              {items.map((item) => {
                const pct = Math.min(100, Math.round((item.downloadedMb / item.totalMb) * 100));
                return (
                  <div key={item.toolId} className="mica-subcard rounded-xl p-2.5">
                    <div className="flex items-center justify-between gap-2 text-xs">
                      <div className="flex items-center gap-2 truncate">
                        <span className="font-medium text-white">{item.name}</span>
                        <span className="font-mono text-[11px] text-sky-200/70">
                          {getStrategyLabel(item.strategy)}
                        </span>
                      </div>
                      <span className="tabular-nums shrink-0 font-mono text-[11px] text-slate-300">
                        {formatSize(item.downloadedMb)} / {formatSize(item.totalMb)}
                      </span>
                    </div>
                    <div className="mt-1.5 h-1.5 w-full overflow-hidden rounded-full bg-slate-950/60">
                      <div
                        className={`h-full rounded-full transition-all duration-200 ${
                          item.status === 'done'
                            ? 'bg-emerald-400'
                            : item.status === 'retrying_resume' || paused
                              ? 'bg-amber-400'
                              : 'bg-sky-400'
                        }`}
                        style={{ width: `${pct}%` }}
                      />
                    </div>
                    <div className="mt-1 flex items-center justify-between text-[11px] text-slate-400">
                      <span className="truncate">{item.detail}</span>
                      {item.speedMbps > 0 && (
                        <span className="tabular-nums font-mono text-sky-300">{item.speedMbps} МБ/с</span>
                      )}
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </section>

        {/* Dark Glass PowerShell Terminal Log */}
        <section className="mica-card flex flex-col rounded-2xl p-4 text-slate-100 lg:col-span-5">
          <div className="flex items-center justify-between border-b border-white/10 pb-2.5">
            <span className="inline-flex items-center gap-1.5 font-mono text-xs font-medium text-sky-200">
              <ScrollText className="h-3.5 w-3.5 text-sky-300" />
              <span>build.log · Build-ServiceUSB.ps1</span>
            </span>
            {cancelled ? (
              <span className="inline-flex items-center gap-1 font-mono text-[11px] text-rose-300">
                <XCircle className="h-3 w-3" />
                Отменено
              </span>
            ) : paused ? (
              <span className="inline-flex items-center gap-1 font-mono text-[11px] text-amber-300">
                <Pause className="h-3 w-3" />
                На паузе (session.json)
              </span>
            ) : resumeTriggered ? (
              <span className="inline-flex items-center gap-1 font-mono text-[11px] text-amber-300">
                <Zap className="h-3 w-3" />
                curl -C - сработал
              </span>
            ) : null}
          </div>
          <div className="mt-3 h-80 flex-1 space-y-1.5 overflow-y-auto font-mono text-xs">
            {logs.length === 0 ? (
              <p className="text-slate-500">Ожидание запуска...</p>
            ) : (
              logs.map((entry) => (
                <div key={entry.id} className="leading-relaxed">
                  <span className="text-slate-500">[{entry.time}] </span>
                  <span
                    className={
                      entry.level === 'success'
                        ? 'text-emerald-400'
                        : entry.level === 'warn'
                          ? 'text-amber-300'
                          : entry.level === 'error'
                            ? 'text-rose-400'
                            : 'text-slate-200'
                    }
                  >
                    {entry.text}
                  </span>
                </div>
              ))
            )}
          </div>
        </section>
      </div>
    </div>
  );
}

function getActiveNotificationChannels(n: NotificationSettings): string[] {
  const list: string[] = [];
  if (n.windowsToast) list.push('Windows Toast');
  if (n.soundChime) list.push('Звук');
  if (n.voiceAnnouncement) list.push('Голос');
  if (n.browserPush) list.push('Browser Push');
  if (n.telegramEnabled) list.push('Telegram');
  if (n.ntfyEnabled) list.push('ntfy.sh');
  if (n.webhookEnabled) list.push('Webhook');
  return list;
}
