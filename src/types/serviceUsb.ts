export type ToolStrategy =
  | 'github'
  | 'scrape'
  | 'direct'
  | 'ninite'
  | 'fido'
  | 'winget'
  | 'aria2'
  | 'office'
  | 'manual';

export type AutomationTier = 'native' | 'upgraded' | 'assisted';

export interface ToolEntry {
  id: string;
  name: string;
  enabled: boolean;
  type: ToolStrategy;
  originalType: ToolStrategy;
  automationTier: AutomationTier;
  folder: string;
  sizeMb: number;
  page?: string;
  url?: string;
  file?: string;
  repo?: string;
  asset?: string;
  regex?: string;
  base?: string;
  extract?: boolean;
  pick?: string;
  always?: boolean;
  sha256?: string;
  note?: string;
  // Enhanced automation fields
  fidoWin?: '11' | '10';
  fidoLang?: string;
  wingetId?: string;
  torrentQuery?: string;
  officeProductId?: string;
  officeChannel?: string;
  upgradeSummary?: string;
}

export type BuildMode = '1' | '2' | '3' | '4';

export type DriverEngineChoice = 'sdio' | 'sdi' | 'both';

export type DriverPackPreset =
  | 'none'
  | 'indexes_only'
  | 'network_essential'
  | 'missing_this_pc'
  | 'custom'
  | 'full';

export interface DriverPackCategoryOption {
  id: string;
  label: string;
  mask: string;
  sizeMb: number;
  description: string;
}

export interface DriverPackSettings {
  engine: DriverEngineChoice;
  preset: DriverPackPreset;
  selectedCategories: string[];
  autoInstallInWinPE: boolean;
}

export interface BuildOptions {
  mode: BuildMode;
  partitionScheme: 'MBR' | 'GPT';
  targetLabel: string;
  localFolderPath: string;
  parallelStreams: number;
  useAria2ForLargeFiles: boolean;
  resumeWithCurl: boolean;
  verifyChecksums: boolean;
  autoRetryCount: number;
  autoRunSdio: boolean;
  refreshDays: number;
  appVersion?: string;
  githubUpdateRepo?: string;
  autoCheckUpdates?: boolean;
}

export interface NotificationSettings {
  windowsToast: boolean;
  soundChime: boolean;
  voiceAnnouncement: boolean;
  browserPush: boolean;
  telegramEnabled: boolean;
  telegramBotToken: string;
  telegramChatId: string;
  ntfyEnabled: boolean;
  ntfyTopic: string;
  webhookEnabled: boolean;
  webhookUrl: string;
  notifyOnError: boolean;
  notifyOnEachLargeIso: boolean;
}

export interface ToastNotification {
  id: string;
  title: string;
  message: string;
  variant: 'success' | 'warning' | 'error' | 'info';
  channelSummary?: string;
  timestamp: string;
}

export interface SimFileProgress {
  toolId: string;
  name: string;
  strategy: ToolStrategy;
  folder: string;
  totalMb: number;
  downloadedMb: number;
  speedMbps: number;
  status: 'queued' | 'downloading' | 'retrying_resume' | 'extracting' | 'done' | 'skipped' | 'assisted' | 'error';
  resumedFromMb?: number;
  detail: string;
}

export interface SimLogEntry {
  id: string;
  time: string;
  level: 'info' | 'success' | 'warn' | 'error';
  text: string;
}

export interface ImprovementItem {
  id: string;
  category: 'automation' | 'notifications' | 'interface' | 'reliability';
  title: string;
  before: string;
  after: string;
  impact: string;
}

export interface PausedSessionCheckpoint {
  savedAt: string;
  mode: BuildMode;
  targetPath: string;
  overallPct: number;
  items: SimFileProgress[];
  logs: SimLogEntry[];
  resumeTriggered: boolean;
  elapsedSeconds: number;
}
