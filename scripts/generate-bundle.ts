// Генерирует файлы флешки сервисника (ServiceUSB-GUI.ps1, Build-ServiceUSB.ps1, tools.json, ...)
// из кода приложения (src/utils/scriptGenerator.ts) — точно так же, как кнопка «Скачать ZIP» в студии.
// Запуск: npx tsx scripts/generate-bundle.ts <папка-вывода> [repo] [version]

import { mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import {
  DEFAULT_BUILD_OPTIONS,
  DEFAULT_DRIVER_SETTINGS,
  DEFAULT_NOTIFICATION_SETTINGS,
  DEFAULT_TOOLS,
} from '../src/data/defaultCatalog';
import { generateFullBundle } from '../src/utils/scriptGenerator';

const NINITE_APPS = ['chrome', 'firefox', '7zip', 'vlc', 'foxit'];

const out = process.argv[2] ?? 'bundle-out';
const repo = process.argv[3] ?? DEFAULT_BUILD_OPTIONS.githubUpdateRepo ?? '';
const version = process.argv[4] ?? DEFAULT_BUILD_OPTIONS.appVersion ?? '2.1.0';

mkdirSync(out, { recursive: true });

const b = generateFullBundle(
  DEFAULT_TOOLS,
  NINITE_APPS,
  {
    ...DEFAULT_BUILD_OPTIONS,
    githubUpdateRepo: repo,
    appVersion: version,
  },
  DEFAULT_NOTIFICATION_SETTINGS,
  DEFAULT_DRIVER_SETTINGS
);

const files: Record<string, string> = {
  'ServiceUSB-GUI.ps1': b.guiPs1,
  'Build-ServiceUSB.ps1': b.buildPs1,
  'tools.json': b.toolsJson,
  'Справочник сервисника.html': b.handbookHtml,
  'README.txt': b.readmeTxt,
  'Start-GUI.bat': b.startGuiBat,
  'Start.bat': b.startBat,
};

for (const [name, content] of Object.entries(files)) {
  writeFileSync(join(out, name), content, 'utf8');
}

console.log(`Сгенерировано ${Object.keys(files).length} файлов в ${out}`);
