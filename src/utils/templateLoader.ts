import { readFileSync } from 'node:fs';

function readTemplate(filename: string): string {
  return readFileSync(new URL(`../templates/${filename}`, import.meta.url), 'utf8');
}

export const PS_TEMPLATES = {
  buildPs1: readTemplate('Build-ServiceUSB.ps1'),
  guiPs1: readTemplate('ServiceUSB-GUI.ps1'),
  buildExePs1: readTemplate('Build-EXE.ps1'),
};
