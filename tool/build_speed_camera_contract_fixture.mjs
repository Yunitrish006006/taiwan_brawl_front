import assert from 'node:assert/strict';
import { writeFile } from 'node:fs/promises';
import { handleSpeedCameraRequest } from '../../taiwan_brawl_back/src/api/speed_camera_api.js';
import { syncOfficialSpeedCameraData } from '../../taiwan_brawl_back/src/speed_camera/sync.js';
import taichungReferences from '../../taiwan_brawl_back/src/speed_camera/taichung_references.js';
import { hashPoints } from '../../taiwan_brawl_back/src/speed_camera/snapshots.js';
import { OSM_CATALOG_KEY } from '../../taiwan_brawl_back/src/speed_camera/osm_catalog.js';
import { syncMobileCatalog } from '../../taiwan_brawl_back/src/speed_camera/mobile_catalog.js';

const entries = new Map();
const env = { SPEED_CAMERA_DATA: {
  get: async key => entries.get(key),
  put: async (key, value) => entries.set(key, value),
}};
const csv = [
  'CityName,RegionName,Address,DeptNm,BranchNm,Longitude,Latitude,direct,limit',
  ...Array.from({ length: 510 }, (_, i) => [
    '臺北市', '大安區', '測試路' + i, '警察局', '分局', 121.5, 25.025, '往東', 60,
  ].join(',')),
].join('\n');
await syncOfficialSpeedCameraData(env, async () => new Response(csv));
const mobileHtml = `移動式測速 經度 緯度<table>${Array.from({ length: 6 }, (_, i) =>
  `<tr>${[i + 1, `移動測試路${i}`, 50, '雙向', 120.5 + i / 1000, 24.1].map(v => `<td>${v}</td>`).join('')}</tr>`).join('')}</table>`;
const hsinchuHtml = `移動式測速 經度 緯度<table>${Array.from({ length: 6 }, (_, i) =>
  `<tr>${[`新竹測試路${i}（往東）`, 50, 121 + i / 1000, 24.8, '移動式'].map(v => `<td>${v}</td>`).join('')}</tr>`).join('')}</table>`;
const quote = x => `"${String(x).replaceAll('"', '""')}"`;
const taichung = '行政區,取締地點,取締行向,速限Speed\n' + taichungReferences.slice(0,6).map(p => [p.district,p.address,p.direction,p.speed].map(quote).join(',')).join('\n');
await syncMobileCatalog(env, async url => new Response(url.includes('newdatacenter') ? taichung : url.includes('hccp.gov.tw') ? hsinchuHtml : mobileHtml));
const osmPoints = [{id:'osm:42', latitude:25.025, longitude:121.5, address:'社群測試路', directionRaw:'', speedLimitKmh:null}];
const osmCurrent = {schemaVersion:1, source:'OSM-SPEED-CAMERA', sourceUrl:'https://www.openstreetmap.org/copyright', generatedAt:'2026-12-04T00:00:00Z', dataAsOf:'2026-12-03T00:00:00Z', recordCount:1, points:osmPoints, contentSha256:await hashPoints(osmPoints)};
entries.set(OSM_CATALOG_KEY, JSON.stringify({current:osmCurrent}));

async function request(path) {
  const url = new URL('https://example.test/api/speed-cameras/' + path);
  const response = await handleSpeedCameraRequest(new Request(url), env, url);
  assert.equal(response.status, 200);
  return response.json();
}

const manifest = await request('manifest');
const snapshot = await request('snapshot?version=' + manifest.version);
const mobileManifest = await request('manifest?dataset=mobile');
const mobileSnapshot = await request('snapshot?dataset=mobile&version=' + mobileManifest.version);
const osmManifest = await request('manifest?dataset=osm');
const osmSnapshot = await request('snapshot?dataset=osm&version=' + osmManifest.version);
await writeFile(process.argv[2], JSON.stringify({ manifest, snapshot, mobileManifest, mobileSnapshot, osmManifest, osmSnapshot }));
