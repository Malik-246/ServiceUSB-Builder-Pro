import { DRIVER_PACK_CATEGORIES } from '../data/defaultCatalog';
import { DriverPackSettings, ToolEntry, ToolStrategy } from '../types/serviceUsb';

export type CatalogFilterTier = 'all' | 'upgraded' | 'native' | 'assisted' | 'disabled';

export interface CatalogStats {
  totalCount: number;
  enabledCount: number;
  automatedCount: number;
  upgradedFromManualCount: number;
  assistedCount: number;
  manualCount: number;
  toolsSizeMb: number;
  driverPacksSizeMb: number;
  totalSizeMb: number;
  recommendedUsbGb: number;
  categories: string[];
}

export function getRootCategory(folder: string): string {
  const parts = folder.split('\\');
  return parts[0] || 'Прочее';
}

export function computeDriverPacksSizeMb(driverSettings?: DriverPackSettings): number {
  if (!driverSettings) return 0;
  switch (driverSettings.preset) {
    case 'none':
      return 0;
    case 'indexes_only':
      return 120;
    case 'missing_this_pc':
      return 1800;
    case 'full':
      return 42000;
    case 'network_essential':
    case 'custom': {
      const selected = new Set(driverSettings.selectedCategories);
      const packsMb = DRIVER_PACK_CATEGORIES.filter((c) => selected.has(c.id)).reduce(
        (sum, c) => sum + c.sizeMb,
        0
      );
      return packsMb > 0 ? packsMb + 120 : 120; // +120 MB for indexes
    }
  }
}

export function computeCatalogStats(
  tools: ToolEntry[],
  driverSettings?: DriverPackSettings
): CatalogStats {
  const enabled = tools.filter((t) => t.enabled);
  const upgradedFromManual = tools.filter((t) => t.originalType === 'manual' && t.type !== 'manual');
  const automated = enabled.filter((t) => t.type !== 'manual' && t.automationTier !== 'assisted');
  const assisted = enabled.filter((t) => t.automationTier === 'assisted');
  const manual = enabled.filter((t) => t.type === 'manual');
  const toolsSizeMb = enabled.reduce((acc, t) => acc + (t.sizeMb || 0), 0);
  const driverPacksSizeMb = computeDriverPacksSizeMb(driverSettings);
  const totalSizeMb = toolsSizeMb + driverPacksSizeMb;

  // Add ~2.5 GB overhead for Ventoy, builders, extracted zips & temp buffer
  const totalGbNeeded = (totalSizeMb + 2500) / 1024;
  let recommendedUsbGb = 16;
  if (totalGbNeeded > 115) recommendedUsbGb = 256;
  else if (totalGbNeeded > 58) recommendedUsbGb = 128;
  else if (totalGbNeeded > 28) recommendedUsbGb = 64;
  else if (totalGbNeeded > 14) recommendedUsbGb = 32;

  const categories = Array.from(new Set(tools.map((t) => getRootCategory(t.folder))));

  return {
    totalCount: tools.length,
    enabledCount: enabled.length,
    automatedCount: automated.length,
    upgradedFromManualCount: upgradedFromManual.length,
    assistedCount: assisted.length,
    manualCount: manual.length,
    toolsSizeMb,
    driverPacksSizeMb,
    totalSizeMb,
    recommendedUsbGb,
    categories,
  };
}

export function filterTools(
  tools: ToolEntry[],
  options: {
    search?: string;
    category?: string;
    tier?: CatalogFilterTier;
    strategy?: ToolStrategy | 'all';
  }
): ToolEntry[] {
  const query = (options.search || '').trim().toLowerCase();
  const category = options.category || 'all';
  const tier = options.tier || 'all';
  const strategy = options.strategy || 'all';

  return tools.filter((tool) => {
    if (query) {
      const hay = `${tool.name} ${tool.folder} ${tool.note || ''} ${tool.type} ${tool.wingetId || ''}`.toLowerCase();
      if (!hay.includes(query)) return false;
    }

    if (category !== 'all' && getRootCategory(tool.folder) !== category) {
      return false;
    }

    if (tier === 'disabled' && tool.enabled) return false;
    if (tier === 'upgraded' && tool.automationTier !== 'upgraded') return false;
    if (tier === 'native' && tool.automationTier !== 'native') return false;
    if (tier === 'assisted' && tool.automationTier !== 'assisted') return false;

    if (strategy !== 'all' && tool.type !== strategy) {
      return false;
    }

    return true;
  });
}

export function formatSize(mb: number): string {
  if (mb >= 1024) {
    return `${(mb / 1024).toFixed(1)} ГБ`;
  }
  return `${Math.round(mb)} МБ`;
}

export function getStrategyLabel(strategy: ToolStrategy): string {
  switch (strategy) {
    case 'fido':
      return 'Fido ISO';
    case 'winget':
      return 'Winget';
    case 'aria2':
      return 'Aria2 / Torrent';
    case 'github':
      return 'GitHub API';
    case 'scrape':
      return 'Auto Scrape';
    case 'direct':
      return 'Direct URL';
    case 'ninite':
      return 'Ninite';
    case 'office':
      return 'Office Офлайн';
    case 'manual':
      return 'Вручную';
  }
}
