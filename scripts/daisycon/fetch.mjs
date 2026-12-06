// Overstapr — haalt aanbieders (naam, logo, affiliate-link) en energietarieven op bij Daisycon
// en schrijft data/overstapr.json. Draait in GitHub Actions; geen externe packages nodig (Node 20+).
//
// Omgevingsvariabelen (GitHub Secrets):
//   DAISYCON_CLIENT_ID, DAISYCON_CLIENT_SECRET   – van je Daisycon-app
//   DAISYCON_REFRESH_TOKEN                        – eenmalig verkregen met de Daisycon CLI-login (zie README)
//   DAISYCON_MEDIA_ID          (optioneel)        – je media-ID, wordt in affiliate-links gezet
//   DAISYCON_ENERGY_RATES_PATH (optioneel)        – pad van de energy-rates-dienst zodra Daisycon toegang geeft,
//                                                   bv. /publishers/{publisher_id}/energy/rates
//   REQUEST_ENERGY_ACCESS=true (optioneel)        – vraagt eenmalig toegang aan tot de dienst "energy_rates"

import { readFile, writeFile, mkdir } from 'node:fs/promises';
import { existsSync } from 'node:fs';
import path from 'node:path';

const API = 'https://services.daisycon.com';
const TOKEN_URL = 'https://login.daisycon.com/oauth/access-token';
const root = path.resolve(path.dirname(new URL(import.meta.url).pathname), '../..');
const outFile = path.join(root, 'data/overstapr.json');

const env = (k) => (process.env[k] ?? '').trim();
const log = (...a) => console.log('[overstapr]', ...a);

async function readJSON(file, fallback) {
  try { return JSON.parse(await readFile(file, 'utf8')); } catch { return fallback; }
}

async function accessToken() {
  const body = new URLSearchParams({
    grant_type: 'refresh_token',
    client_id: env('DAISYCON_CLIENT_ID'),
    client_secret: env('DAISYCON_CLIENT_SECRET'),
    refresh_token: env('DAISYCON_REFRESH_TOKEN'),
    redirect_uri: 'https://login.daisycon.com/oauth/cli',
  });
  const res = await fetch(TOKEN_URL, { method: 'POST', body });
  if (!res.ok) throw new Error(`Token vernieuwen mislukt: HTTP ${res.status} ${await res.text()}`);
  const json = await res.json();
  // Daisycon kan een nieuw refresh-token teruggeven; de workflow slaat dat op als secret.
  if (json.refresh_token && json.refresh_token !== env('DAISYCON_REFRESH_TOKEN') && process.env.RUNNER_TEMP) {
    await writeFile(path.join(process.env.RUNNER_TEMP, 'new_refresh_token'), json.refresh_token, { mode: 0o600 });
    log('Nieuw refresh-token ontvangen.');
  }
  return json.access_token;
}

async function api(token, p, { method = 'GET', query = {}, body } = {}) {
  const url = new URL(API + p);
  for (const [k, v] of Object.entries(query)) url.searchParams.set(k, String(v));
  const res = await fetch(url, {
    method,
    headers: { Authorization: `Bearer ${token}`, Accept: 'application/json', 'Content-Type': 'application/json' },
    body: body ? JSON.stringify(body) : undefined,
  });
  if (!res.ok) throw new Error(`${method} ${p}: HTTP ${res.status} ${await res.text()}`);
  return res.status === 204 ? null : res.json();
}

// ---------- categorie-indeling ----------
const KEYWORDS = {
  energie: ['energie', 'energy', 'stroom', 'eneco', 'vattenfall', 'essent', 'greenchoice', 'oxxio', 'vandebron', 'engie', 'budget energie', 'frank energie', 'zonneplan', 'tibber', 'innova', 'energiedirect', 'mega', 'coolblue energie', 'anwb energie', 'gas'],
  internet: ['ziggo', 'kpn', 'odido', 'delta', 'glasvezel', 'internet', 'caiway', 'online.nl', 'freedom', 'youfone thuis', 'tv-pakket', 'alles-in-één', 'alles-in-een'],
  mobiel: ['sim only', 'sim-only', 'simonly', 'simyo', 'lebara', 'hollandsnieuwe', 'ben ', 'lyca', 'youfone', 'vodafone', 'telfort', 'mobiel', 'telecomvergelijker'],
  zorg: ['zorg', 'zilveren kruis', 'cz ', 'vgz', 'menzis', 'ditzo', 'zekur', 'anderzorg', 'dsw', 'onvz', 'a.s.r. zorg', 'fbto', 'interpolis zorg', 'unive zorg', 'univé zorg', 'independer zorg'],
};

function classify(program, overrides) {
  if (overrides[String(program.id)]) return overrides[String(program.id)];
  const name = ` ${(program.name ?? '').toLowerCase()} `;
  for (const [cat, words] of Object.entries(KEYWORDS)) {
    if (words.some((w) => name.includes(w))) return cat;
  }
  return null;
}

function affiliateUrl(raw, mediaId) {
  if (!raw) return null;
  return raw
    .replaceAll('#MEDIA_ID#', mediaId || '')
    .replaceAll('#SUBID#', 'overstapr-app')
    .replaceAll('{MEDIA_ID}', mediaId || '')
    .replaceAll('{SUBID}', 'overstapr-app');
}

async function allPrograms(token, publisherId) {
  const out = [];
  for (let page = 1; page <= 30; page++) {
    const batch = await api(token, `/publishers/${publisherId}/programs`, { query: { page, per_page: 100 } });
    const list = Array.isArray(batch) ? batch : batch?.results ?? [];
    out.push(...list);
    if (list.length < 100) break;
  }
  return out;
}

// ---------- energietarieven ----------
// De exacte velden van de energy-rates-dienst staan niet in de openbare documentatie. Deze functie leest
// de gangbare veldnamen; ruwe data gaat ook naar data/raw/ zodat de mapping na toegang te controleren is.
const num = (...vals) => {
  for (const v of vals) {
    const n = typeof v === 'string' ? Number(v.replace(',', '.')) : v;
    if (typeof n === 'number' && Number.isFinite(n)) return n;
  }
  return null;
};

function contractType(r) {
  const t = String(r.contract_type ?? r.type ?? r.duration ?? '').toLowerCase();
  const months = num(r.duration_months, r.contract_duration, r.duration);
  if (t.includes('dynam')) return 'dynamic';
  if (t.includes('variab') || months === 0) return 'variable';
  if (months && months >= 36) return 'fixed3';
  if (t.includes('3')) return 'fixed3';
  return 'fixed1';
}

function normalizeRates(raw, providersById) {
  const list = Array.isArray(raw) ? raw : raw?.results ?? raw?.data ?? raw?.offers ?? [];
  return list.map((r) => {
    const programId = r.program_id ?? r.programId ?? r.program?.id;
    const provider = providersById.get(String(programId));
    return {
      id: String(r.id ?? `${programId}-${r.name ?? ''}-${contractType(r)}`),
      providerId: programId ? String(programId) : null,
      providerName: r.supplier_name ?? r.provider_name ?? r.program_name ?? provider?.name ?? r.name ?? 'Onbekend',
      productName: r.name ?? r.product_name ?? '',
      contractType: contractType(r),
      green: Boolean(r.green ?? r.is_green ?? r.renewable),
      kwhPrice: num(r.electricity_price, r.price_electricity, r.kwh_price, r.electricity?.price),
      kwhPriceLow: num(r.electricity_price_low, r.price_electricity_low, r.electricity?.price_low),
      gasPrice: num(r.gas_price, r.price_gas, r.m3_price, r.gas?.price),
      fixedYearly: num(r.fixed_costs_yearly, r.fixed_costs, r.standing_charge_yearly) ?? 0,
      url: affiliateUrl(r.url ?? r.link ?? provider?.url, env('DAISYCON_MEDIA_ID')),
    };
  }).filter((o) => o.kwhPrice !== null || o.gasPrice !== null);
}

// ---------- main ----------
async function main() {
  const previous = await readJSON(outFile, null);
  const overrides = await readJSON(path.join(root, 'scripts/daisycon/categories.json'), {});
  const comparators = await readJSON(path.join(root, 'scripts/daisycon/comparators.json'), {});

  if (!env('DAISYCON_CLIENT_ID') || !env('DAISYCON_REFRESH_TOKEN')) {
    log('Geen Daisycon-sleutels gevonden; alleen vergelijker-instellingen bijwerken.');
    const data = { ...(previous ?? emptyData()), comparators, generatedAt: new Date().toISOString() };
    await write(data);
    return;
  }

  const token = await accessToken();
  const publishers = await api(token, '/publishers');
  const publisherId = (Array.isArray(publishers) ? publishers[0] : publishers?.results?.[0])?.id;
  if (!publisherId) throw new Error('Geen publisher-ID gevonden bij dit account.');
  log('Publisher', publisherId);

  if (env('REQUEST_ENERGY_ACCESS') === 'true') {
    const mediaId = Number(env('DAISYCON_MEDIA_ID'));
    if (!mediaId) throw new Error('DAISYCON_MEDIA_ID is nodig om toegang aan te vragen.');
    const res = await api(token, `/publishers/${publisherId}/access/requests`, {
      method: 'POST', body: { media_id: mediaId, service: 'energy_rates' },
    });
    log('Toegang aangevraagd:', JSON.stringify(res));
  }

  const programs = await allPrograms(token, publisherId);
  const providers = [];
  for (const p of programs) {
    if (p.status && p.status !== 'active') continue;
    if (Array.isArray(p.locale_ids) && p.locale_ids.length && !p.locale_ids.some((l) => String(l).toLowerCase().includes('nl'))) continue;
    const category = classify(p, overrides);
    if (!category) continue;
    providers.push({
      id: String(p.id),
      name: p.name,
      category,
      logo: p.logo || null,
      url: affiliateUrl(p.url, env('DAISYCON_MEDIA_ID')),
      displayUrl: p.display_url || null,
    });
  }
  providers.sort((a, b) => a.category.localeCompare(b.category) || a.name.localeCompare(b.name, 'nl'));
  log(`${providers.length} aanbieders in de 4 categorieën (van ${programs.length} programma's).`);

  let energy = { status: 'pending', updatedAt: null, offers: [] };
  const ratesPath = env('DAISYCON_ENERGY_RATES_PATH').replace('{publisher_id}', String(publisherId));
  if (ratesPath) {
    try {
      const raw = await api(token, ratesPath);
      await mkdir(path.join(root, 'data/raw'), { recursive: true });
      await writeFile(path.join(root, 'data/raw/energy-rates.json'), JSON.stringify(raw, null, 2));
      const offers = normalizeRates(raw, new Map(providers.map((p) => [p.id, p])));
      energy = { status: offers.length ? 'live' : 'pending', updatedAt: new Date().toISOString(), offers };
      log(`${offers.length} energietarieven verwerkt.`);
    } catch (e) {
      log('Energietarieven ophalen mislukt:', e.message);
      if (previous?.energy?.status === 'live') energy = previous.energy; // laatste goede data houden
    }
  }

  await write({ version: 1, generatedAt: new Date().toISOString(), source: 'Daisycon', providers, energy, comparators });
}

function emptyData() {
  return { version: 1, generatedAt: null, source: 'Daisycon', providers: [], energy: { status: 'pending', updatedAt: null, offers: [] }, comparators: {} };
}

async function write(data) {
  await mkdir(path.dirname(outFile), { recursive: true });
  await writeFile(outFile, JSON.stringify(data, null, 2) + '\n');
  log('Geschreven:', path.relative(root, outFile));
}

main().catch((e) => { console.error(e); process.exit(1); });

export { classify, normalizeRates, affiliateUrl, existsSync };
