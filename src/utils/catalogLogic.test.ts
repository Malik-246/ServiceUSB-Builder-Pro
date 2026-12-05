import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { DEFAULT_DRIVER_SETTINGS, DEFAULT_TOOLS } from '../data/defaultCatalog';
import { computeCatalogStats, computeDriverPacksSizeMb, filterTools, formatSize } from './catalogLogic';

describe('catalogLogic', () => {
  it('counts all 44 tools (including SDIO, SDI Classic, Office 2021/2024) and identifies upgraded manual tools', () => {
    const stats = computeCatalogStats(DEFAULT_TOOLS, DEFAULT_DRIVER_SETTINGS);
    assert.equal(stats.totalCount, 44);
    assert.equal(stats.upgradedFromManualCount, 12);
    assert.equal(stats.manualCount, 0);
    assert.ok(stats.automatedCount >= 37);
    assert.ok(stats.driverPacksSizeMb > 4000);
    assert.ok(stats.recommendedUsbGb >= 64);
  });

  it('computes driver pack sizes per preset', () => {
    assert.equal(computeDriverPacksSizeMb({ ...DEFAULT_DRIVER_SETTINGS, preset: 'none' }), 0);
    assert.equal(computeDriverPacksSizeMb({ ...DEFAULT_DRIVER_SETTINGS, preset: 'indexes_only' }), 120);
    assert.equal(computeDriverPacksSizeMb({ ...DEFAULT_DRIVER_SETTINGS, preset: 'full' }), 42000);
  });

  it('filters by tier upgraded and search text', () => {
    const upgraded = filterTools(DEFAULT_TOOLS, { tier: 'upgraded' });
    assert.equal(upgraded.length, 14);
    const officeTools = filterTools(DEFAULT_TOOLS, { strategy: 'office' });
    assert.equal(officeTools.length, 2);
    const fidoTools = filterTools(DEFAULT_TOOLS, { strategy: 'fido' });
    assert.equal(fidoTools.length, 2);
    const searchWin = filterTools(DEFAULT_TOOLS, { search: 'Strelec' });
    assert.equal(searchWin.length, 1);
    assert.equal(searchWin[0].type, 'aria2');
  });

  it('formats sizes cleanly in MB and GB', () => {
    assert.equal(formatSize(512), '512 МБ');
    assert.equal(formatSize(5800), '5.7 ГБ');
  });
});
