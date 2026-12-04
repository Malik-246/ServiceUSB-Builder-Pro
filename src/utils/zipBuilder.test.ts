import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { buildZipArchive, crc32 } from './zipBuilder';

describe('zipBuilder', () => {
  it('computes standard CRC32 for known ASCII input', () => {
    const bytes = new TextEncoder().encode('123456789');
    assert.equal(crc32(bytes), 0xcbf43926);
  });

  it('builds a valid STORE ZIP archive with PK local, central, and EOCD headers', () => {
    const zip = buildZipArchive([
      { name: 'Start.bat', content: '@echo off\r\necho hello\r\n' },
      { name: 'README.txt', content: 'Флешка сервисника' },
    ]);

    const dv = new DataView(zip.buffer, zip.byteOffset, zip.byteLength);
    // First local header signature PK\x03\x04
    assert.equal(dv.getUint32(0, true), 0x04034b50);
    // EOCD signature at end - 22 bytes: PK\x05\x06
    const eocdOffset = zip.length - 22;
    assert.equal(dv.getUint32(eocdOffset, true), 0x06054b50);
    // Entry count in EOCD
    assert.equal(dv.getUint16(eocdOffset + 8, true), 2);
    assert.equal(dv.getUint16(eocdOffset + 10, true), 2);
  });
});
