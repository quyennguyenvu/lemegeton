// Run: node scripts/test-download.js
import assert from 'node:assert/strict';
import { pickAsset } from '../assets/download.js';

const asset = (name) => ({ name, browser_download_url: `https://example.test/${name}` });
const goetia = ['Goetia-0.27.1-arm64.dmg', 'Goetia-0.27.1-x64.dmg', 'Goetia.Setup.0.27.1.exe', 'SHA256SUMS.txt'].map(asset);
const agares = ['Agares-0.6.0.dmg', 'SHA256SUMS.txt'].map(asset);

assert.equal(pickAsset(goetia, 'mac-arm64')?.name, 'Goetia-0.27.1-arm64.dmg');
assert.equal(pickAsset(goetia, 'mac-x64')?.name, 'Goetia-0.27.1-x64.dmg');
assert.equal(pickAsset(goetia, 'win')?.name, 'Goetia.Setup.0.27.1.exe');
assert.equal(pickAsset(agares, 'mac')?.name, 'Agares-0.6.0.dmg');
// no match or unknown kind leaves the link on the release page
assert.equal(pickAsset(agares, 'win'), undefined);
assert.equal(pickAsset(agares, 'linux'), undefined);
assert.equal(pickAsset(undefined, 'mac'), undefined);
console.log('download.js ok');
