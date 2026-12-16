import { Hono, type Context } from 'hono';
import type { AppEnv } from '../env';
import { authMiddleware } from '../auth';
import { badRequest, envelope, forbidden, queryInt, unavailable } from '../http';
import { queryAll } from '../db';
import {
  isScriptureVolume,
  loadScriptureCatalog,
  loadScriptureChapter,
} from '../scriptures';
import { loadStudyPage } from '../study-reader';
import {
  fetchOfficial,
  isOfficialChurchHost,
  readTextLimited,
} from '../official-fetch';

const MUSIC_API = 'https://www.churchofjesuschrist.org/media/music/api';
const MUSIC_WEB = 'https://www.churchofjesuschrist.org/media/music/songs';

const CHURCH_COLLECTIONS = [
  {
    id: 'hymns',
    label: 'Hinário',
    description: 'Os hinos do hinário da Igreja.',
  },
  {
    id: 'hymns-for-home-and-church',
    label: 'Casa e Igreja',
    description: 'Hinos para casa e igreja.',
  },
  {
    id: 'childrens-songbook',
    label: 'Crianças',
    description: 'Músicas para crianças.',
  },
] as const;

type CollectionId = (typeof CHURCH_COLLECTIONS)[number]['id'];

const COLLECTION_IDS = new Set<string>(CHURCH_COLLECTIONS.map((item) => item.id));

const AUDIO_LABELS: Record<string, string> = {
  AUDIO_ACCOMPANIMENT: 'Acompanhamento',
  AUDIO_ACCOMPANIMENT_GUITAR: 'Violão',
  AUDIO_VOCAL: 'Voz',
  AUDIO_VOCAL_CONGREGATION: 'Coral',
  AUDIO_VOCAL_CHILDREN: 'Voz infantil',
  AUDIO_INSTRUMENTAL: 'Instrumental',
};

const AUDIO_ORDER = [
  'AUDIO_ACCOMPANIMENT',
  'AUDIO_VOCAL',
  'AUDIO_VOCAL_CONGREGATION',
  'AUDIO_VOCAL_CHILDREN',
  'AUDIO_INSTRUMENTAL',
  'AUDIO_ACCOMPANIMENT_GUITAR',
];

interface UpstreamAsset {
  assetType?: unknown;
  distributionUrl?: unknown;
  duration?: unknown;
  lang?: unknown;
  title?: unknown;
  thumbnail?: {
    distributionUrl?: unknown;
    renditions?: Array<{ distributionUrl?: unknown; width?: unknown }>;
  };
}

interface UpstreamSong {
  title?: unknown;
  slug?: unknown;
  bookSectionTitle?: unknown;
  songNumber?: unknown;
  authors?: Array<{ personName?: unknown }>;
  composers?: Array<{ personName?: unknown }>;
  assets?: UpstreamAsset[];
  tags?: unknown[];
  sheetMusicAvailable?: unknown;
}

interface UpstreamVerse {
  verseNumber?: unknown;
  verseType?: unknown;
  verseBody?: unknown;
}

interface UpstreamSongDetail {
  title?: unknown;
  slug?: unknown;
  url?: unknown;
  description?: unknown;
  fullCreditsText?: unknown;
  verses?: UpstreamVerse[];
  assets?: UpstreamAsset[];
}

interface HymnAudio {
  type: string;
  label: string;
  url: string;
  durationMs: number;
}

interface HymnSummary {
  number: string;
  slug: string;
  title: string;
  section: string;
  authors: string[];
  composers: string[];
  thumbnailUrl: string | null;
  tags: string[];
  audio: HymnAudio[];
  hasSheetMusic: boolean;
}

interface HymnCollectionPayload {
  collection: CollectionId;
  collections: typeof CHURCH_COLLECTIONS;
  items: HymnSummary[];
}

function asString(value: unknown): string {
  return typeof value === 'string' ? value.trim() : '';
}

function asNumber(value: unknown): number {
  return typeof value === 'number' && Number.isFinite(value) ? value : 0;
}

function asArray<T>(value: unknown): T[] {
  return Array.isArray(value) ? (value as T[]) : [];
}

function decodeEntities(input: string): string {
  return input
    .replace(/&nbsp;/g, ' ')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;|&apos;/g, "'")
    .replace(/&#(\d+);/g, (_, code: string) =>
      String.fromCodePoint(Number(code) || 32),
    )
    .replace(/&#x([0-9a-f]+);/gi, (_, code: string) =>
      String.fromCodePoint(parseInt(code, 16) || 32),
    );
}

function htmlToLines(html: string): string {
  if (!html.trim()) return '';
  const withBreaks = html
    .replace(/<br\s*\/?>/gi, '\n')
    .replace(/<\/p>/gi, '\n')
    .replace(/<[^>]+>/g, '');
  return decodeEntities(withBreaks)
    .split('\n')
    .map((line) => line.replace(/\s+/g, ' ').trim())
    .filter(Boolean)
    .join('\n');
}

function personNames(people: unknown): string[] {
  return asArray<{ personName?: unknown }>(people)
    .map((person) => asString(person?.personName))
    .filter(Boolean);
}

function thumbnailFromAssets(assets: UpstreamAsset[]): string | null {
  for (const asset of assets) {
    const thumb = asset.thumbnail;
    if (!thumb) continue;
    const renditions = asArray<{ distributionUrl?: unknown; width?: unknown }>(
      thumb.renditions,
    );
    const preferred =
      renditions.find((item) => asNumber(item.width) === 320) ??
      renditions.find((item) => asNumber(item.width) >= 200) ??
      renditions[0];
    const url =
      asString(preferred?.distributionUrl) || asString(thumb.distributionUrl);
    if (url) return url;
  }
  return null;
}

function audioFromAssets(
  assets: UpstreamAsset[],
  options: { matchTitle?: string; fallbackTitle?: string } = {},
): HymnAudio[] {
  const matchTitle = options.matchTitle?.trim().toLowerCase();
  const fallbackTitle = options.fallbackTitle?.trim().toLowerCase();
  const seen = new Set<string>();
  const result: Array<HymnAudio & { order: number }> = [];

  for (const asset of assets) {
    const type = asString(asset.assetType);
    if (!type.startsWith('AUDIO')) continue;
    const lang = asString(asset.lang);
    if (lang && lang !== 'por') continue;
    if (matchTitle) {
      const title = asString(asset.title).toLowerCase();
      if (title && title !== matchTitle) continue;
    }
    const url = asString(asset.distributionUrl);
    if (!url || !/^https:\/\/assets\.churchofjesuschrist\.org\//i.test(url)) {
      continue;
    }
    if (/-en\.(m4a|mp3)(\?.*)?$/i.test(url)) continue;
    if (seen.has(url)) continue;
    seen.add(url);
    const order = AUDIO_ORDER.indexOf(type);
    result.push({
      type,
      label: AUDIO_LABELS[type] ?? 'Áudio',
      url,
      durationMs: asNumber(asset.duration),
      order: order >= 0 ? order : AUDIO_ORDER.length,
    });
  }

  result.sort((left, right) => left.order - right.order);
  return result.map(({ order: _order, ...audio }) => audio);
}

function toHymnSummary(raw: unknown): HymnSummary | null {
  if (!raw || typeof raw !== 'object') return null;
  const song = raw as UpstreamSong;
  const slug = asString(song.slug);
  const title = asString(song.title);
  if (!slug || !title) return null;
  const assets = asArray<UpstreamAsset>(song.assets);
  const audio = audioFromAssets(assets);
  return {
    number: asString(song.songNumber),
    slug,
    title,
    section: asString(song.bookSectionTitle),
    authors: personNames(song.authors),
    composers: personNames(song.composers),
    thumbnailUrl: sanitizeThumbnailUrl(thumbnailFromAssets(assets)),
    tags: asArray<unknown>(song.tags)
      .map((tag) => asString(tag))
      .filter(Boolean),
    audio,
    hasSheetMusic:
      song.sheetMusicAvailable === true ||
      assets.some((asset) => asString(asset.assetType) === 'PDF'),
  };
}

function sanitizeOfficialUrl(
  value: unknown,
  options: { requirePdf?: boolean } = {},
): string | null {
  if (typeof value !== 'string') return null;
  const raw = value.trim();
  if (!raw) return null;
  let target: URL;
  try {
    target = new URL(raw);
  } catch {
    return null;
  }
  if (
    target.protocol !== 'https:' ||
    target.username ||
    target.password ||
    !isOfficialChurchHost(target.hostname)
  ) {
    return null;
  }
  if (options.requirePdf && !target.pathname.toLowerCase().endsWith('.pdf')) {
    return null;
  }
  target.hash = '';
  return target.toString();
}

function sanitizeThumbnailUrl(value: unknown): string | null {
  if (typeof value !== 'string') return null;
  const raw = value.trim();
  if (!raw) return null;
  let target: URL;
  try {
    target = new URL(raw);
  } catch {
    return null;
  }
  if (
    target.protocol !== 'https:' ||
    target.username ||
    target.password ||
    !isOfficialChurchHost(target.hostname)
  ) {
    return null;
  }
  target.hash = '';
  return target.toString();
}

async function fetchMusicApi(params: Record<string, string>): Promise<unknown> {
  const url = new URL(MUSIC_API);
  for (const [key, value] of Object.entries(params)) {
    url.searchParams.set(key, value);
  }
  const response = await fetchOfficial(url.toString(), {
    headers: {
      accept: 'application/json',
      'user-agent':
        'Mozilla/5.0 (compatible; Siao/1.0; +https://siao.fer.tec.br)',
    },
    timeoutMs: 8000,
  });
  if (!response.ok) {
    await response.body?.cancel().catch(() => undefined);
    throw new Error(`Upstream respondeu ${response.status}`);
  }
  const text = await readTextLimited(response, 5_000_000);
  return JSON.parse(text);
}

async function getCachedJson<T>(
  c: Context<AppEnv>,
  key: string,
  ttlSeconds: number,
  load: () => Promise<T>,
): Promise<T> {
  const cache = (caches as unknown as { default: Cache }).default;
  const cacheKey = new Request(
    `${new URL(c.req.url).origin}/api/church/_cache/${key}`,
    { method: 'GET' },
  );
  const cached = await cache.match(cacheKey);
  if (cached) {
    try {
      return (await cached.json()) as T;
    } catch {
      // Cache corrompido: refaz a busca no upstream.
    }
  }
  const value = await load();
  const response = new Response(JSON.stringify(value), {
    status: 200,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': `public, max-age=${ttlSeconds}`,
    },
  });
  c.executionCtx.waitUntil(
    cache.put(cacheKey, response.clone()).catch(() => undefined),
  );
  return value;
}

async function loadCollection(collection: CollectionId): Promise<HymnCollectionPayload> {
  const identifier = JSON.stringify({
    lang: 'por',
    limit: 500,
    offset: 0,
    orderByKey: ['bookSongPosition'],
    bookQueryList: [collection],
  });
  const raw = await fetchMusicApi({
    type: 'songsFilteredList',
    lang: 'por',
    identifier,
    batchSize: '20',
  });
  const rows = asArray<unknown>((raw as { data?: unknown })?.data);
  const items = rows
    .map(toHymnSummary)
    .filter((item): item is HymnSummary => item !== null)
    .sort(
      (left, right) =>
        (Number.parseInt(left.number, 10) || 0) -
        (Number.parseInt(right.number, 10) || 0),
    );
  return {
    collection,
    collections: CHURCH_COLLECTIONS,
    items,
  };
}

async function loadDetail(slug: string): Promise<UpstreamSongDetail> {
  const raw = await fetchMusicApi({
    type: 'song',
    lang: 'por',
    identifier: slug,
  });
  const data = (raw as { data?: unknown })?.data;
  if (!data || typeof data !== 'object' || Object.keys(data).length === 0) {
    throw new Error('Hino não encontrado no catálogo oficial.');
  }
  return data as UpstreamSongDetail;
}

function parseCollection(value: string | undefined): CollectionId {
  const collection = (value ?? 'hymns').trim();
  if (!COLLECTION_IDS.has(collection)) {
    throw badRequest('Coleção de hinos inválida.');
  }
  return collection as CollectionId;
}

function normalizeSearch(value: string): string {
  return value
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .trim();
}

function decodeHtmlAttribute(value: string): string {
  return value
    .replace(/&#x([0-9a-f]+);/gi, (_, hex: string) =>
      String.fromCodePoint(Number.parseInt(hex, 16) || 32),
    )
    .replace(/&#(\d+);/g, (_, code: string) =>
      String.fromCodePoint(Number(code) || 32),
    )
    .replace(/&amp;/g, '&')
    .replace(/&quot;/g, '"')
    .replace(/&#39;|&apos;/g, "'")
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>');
}

function escapeHtmlAttribute(value: string): string {
  return value
    .replace(/&/g, '&amp;')
    .replace(/"/g, '&quot;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;');
}

function parseAllowedPdfUrl(raw: string | undefined): URL {
  const value = (raw ?? '').trim();
  let target: URL;
  try {
    target = new URL(value);
  } catch {
    throw badRequest('Endereço de arquivo inválido.');
  }
  if (target.protocol !== 'https:' || target.username || target.password) {
    throw badRequest('Endereço de arquivo inválido.');
  }
  const host = target.hostname.toLowerCase();
  if (
    host !== 'assets.churchofjesuschrist.org' &&
    host !== 'www.churchofjesuschrist.org'
  ) {
    throw badRequest('Endereço de arquivo inválido.');
  }
  if (!target.pathname.toLowerCase().endsWith('.pdf')) {
    throw badRequest('Endereço de arquivo inválido.');
  }
  target.hash = '';
  return target;
}

function parseAllowedImageUrl(raw: string | undefined): URL {
  const value = (raw ?? '').trim();
  let target: URL;
  try {
    target = new URL(value);
  } catch {
    throw badRequest('Endereço de imagem inválido.');
  }
  if (target.protocol !== 'https:' || target.username || target.password) {
    throw badRequest('Endereço de imagem inválido.');
  }
  if (
    target.hostname.toLowerCase() !== 'www.churchofjesuschrist.org' ||
    !target.pathname.startsWith('/imgs/')
  ) {
    throw badRequest('Endereço de imagem inválido.');
  }
  target.hash = '';
  return target;
}

function parseAllowedReadUrl(raw: string | undefined): URL {
  const value = (raw ?? '').trim();
  let target: URL;
  try {
    target = new URL(value);
  } catch {
    throw badRequest('Endereço de conteúdo inválido.');
  }
  if (target.protocol !== 'https:' || target.username || target.password) {
    throw badRequest('Endereço de conteúdo inválido.');
  }
  const host = target.hostname.toLowerCase();
  if (host !== 'www.churchofjesuschrist.org' && host !== 'churchofjesuschrist.org') {
    throw badRequest('Endereço de conteúdo inválido.');
  }
  const path = target.pathname.toLowerCase();
  const allowedPrefixes = [
    '/study',
    '/learn',
    '/music',
    '/liahona',
    '/general-conference',
    '/scriptures',
  ];
  if (
    !allowedPrefixes.some((prefix) => path === prefix || path.startsWith(`${prefix}/`)) &&
    path !== '/study'
  ) {
    throw badRequest('Endereço de conteúdo inválido.');
  }
  if (path.startsWith('/study/api/')) {
    throw badRequest('Endereço de conteúdo inválido.');
  }
  target.hash = '';
  return target;
}

function sanitizeReaderHtml(rawHtml: string): string {
  return rawHtml
    .replace(/<script\b[^>]*>[\s\S]*?<\/script>/gi, '')
    .replace(/<script\b[^>]*\/>/gi, '')
    .replace(/<noscript\b[^>]*>[\s\S]*?<\/noscript>/gi, '')
    .replace(/<(iframe|object|embed|form|base)\b[^>]*>[\s\S]*?<\/\1>/gi, '')
    .replace(/<(iframe|object|embed|form|base)\b[^>]*\/?>/gi, '')
    .replace(/<meta\b[^>]*>/gi, '')
    .replace(/<platform-header\b[^>]*>[\s\S]*?<\/platform-header>/gi, '')
    .replace(/<platform-header\b[^>]*\/>/gi, '')
    .replace(/<platform-footer\b[^>]*>[\s\S]*?<\/platform-footer>/gi, '')
    .replace(/<platform-footer\b[^>]*\/>/gi, '')
    .replace(/<[^>]+>/g, (tag) => {
      let safe = tag
        .replace(/\s+on[a-z-]+\s*=\s*(?:"[^"]*"|'[^']*'|[^\s>]+)/gi, '')
        .replace(
          /\s+(srcdoc|formaction)\s*=\s*(?:"[^"]*"|'[^']*'|[^\s>]+)/gi,
          '',
        );
      safe = safe.replace(
        /\s+(href|src|xlink:href|poster|action)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))/gi,
        (match, attr: string, doubleQuoted?: string, singleQuoted?: string, bare?: string) => {
          const value = decodeHtmlAttribute(
            doubleQuoted ?? singleQuoted ?? bare ?? '',
          ).trim();
          const lowered = value.toLowerCase().replace(/[\u0000-\u0020]+/g, '');
          const dangerous = /^(javascript|vbscript|data):/i.test(lowered);
          if (!dangerous) return match;
          return attr.toLowerCase() === 'href' ? ' href="#"' : '';
        },
      );
      return safe;
    });
}

function rewriteChurchPageHtml(
  rawHtml: string,
  pageUrl: URL,
  origin: string,
): string {
  const withoutScripts = sanitizeReaderHtml(rawHtml)
    .replace(/<platform-header\b[^>]*>[\s\S]*?<\/platform-header>/gi, '')
    .replace(/<platform-header\b[^>]*\/>/gi, '')
    .replace(/<platform-footer\b[^>]*>[\s\S]*?<\/platform-footer>/gi, '')
    .replace(/<platform-footer\b[^>]*\/>/gi, '');
  const withProxyLinks = withoutScripts.replace(/<a\b[^>]*>/gi, (tag) => {
    let updated = tag.replace(
      /\bhref\s*=\s*(["'])(.*?)\1/i,
      (_match: string, _quote: string, href: string) => {
        const decoded = decodeHtmlAttribute(href).trim();
        if (!decoded || decoded.startsWith('#')) {
          return `href="${escapeHtmlAttribute(decoded || '#')}"`;
        }
        if (/^(javascript|vbscript|data):/i.test(decoded)) {
          return 'href="#"';
        }
        let resolved: URL;
        try {
          resolved = new URL(decoded, pageUrl);
        } catch {
          return 'href="#"';
        }
        if (resolved.protocol !== 'https:') {
          return 'href="#"';
        }
        const host = resolved.hostname.toLowerCase();
        if (host === 'www.churchofjesuschrist.org' || host === 'churchofjesuschrist.org') {
          const proxied = `${origin}/api/church/read?url=${encodeURIComponent(resolved.toString())}`;
          return `href="${escapeHtmlAttribute(proxied)}"`;
        }
        if (host === 'assets.churchofjesuschrist.org' && resolved.pathname.toLowerCase().endsWith('.pdf')) {
          const proxied = `${origin}/api/church/pdf?url=${encodeURIComponent(resolved.toString())}`;
          return `href="${escapeHtmlAttribute(proxied)}"`;
        }
        return `href="${escapeHtmlAttribute(resolved.toString())}"`;
      },
    );
    updated = updated.replace(/\s+target\s*=\s*(["'])_blank\1/gi, '');
    return updated;
  });
  const baseTag = `<base href="${pageUrl.origin}/">`;
  const viewportTag =
    '<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=5">';
  const readerStyle =
    '<style id="siao-reader-style">' +
    'platform-header,platform-footer,[data-testid="top-bar"]{display:none!important;}' +
    'body{padding-top:0!important;margin-top:0!important;}' +
    'main{padding-top:0!important;margin-top:0!important;}' +
    '</style>';
  const extras = `${baseTag}${viewportTag}${readerStyle}`;
  if (/<head\b[^>]*>/i.test(withProxyLinks)) {
    return withProxyLinks.replace(/<head\b[^>]*>/i, (match) => `${match}${extras}`);
  }
  return `${extras}${withProxyLinks}`;
}

async function getCachedText(
  c: Context<AppEnv>,
  key: string,
  ttlSeconds: number,
  load: () => Promise<string>,
): Promise<string> {
  const cache = (caches as unknown as { default: Cache }).default;
  const cacheKey = new Request(
    `${new URL(c.req.url).origin}/api/church/_cache/${key}`,
    { method: 'GET' },
  );
  const cached = await cache.match(cacheKey);
  if (cached) {
    try {
      return await cached.text();
    } catch {
      // Cache corrompido: refaz a busca no upstream.
    }
  }
  const value = await load();
  const response = new Response(value, {
    status: 200,
    headers: {
      'content-type': 'text/html; charset=utf-8',
      'cache-control': `public, max-age=${ttlSeconds}`,
    },
  });
  c.executionCtx.waitUntil(
    cache.put(cacheKey, response.clone()).catch(() => undefined),
  );
  return value;
}

const churchRoutes = new Hono<AppEnv>();
churchRoutes.use('*', authMiddleware);
churchRoutes.use('*', async (c, next) => {
  if (c.get('principal').tenant.hideChurchContent) {
    throw forbidden('Conteúdos da Igreja ocultos para esta família.');
  }
  await next();
});

churchRoutes.get('/hymns', async (c) => {
  const collection = parseCollection(c.req.query('collection'));
  const page = queryInt(c.req.query('page'), 1, 100000);
  const limit = queryInt(c.req.query('limit'), 24, 60);
  const section = (c.req.query('section') ?? '').trim().slice(0, 120);
  const query = normalizeSearch((c.req.query('q') ?? '').slice(0, 100));
  try {
    const payload = await getCachedJson(
      c,
      `hymns-list-v1-${collection}`,
      6 * 60 * 60,
      () => loadCollection(collection),
    );
    const sections: string[] = [];
    const seenSections = new Set<string>();
    for (const item of payload.items) {
      if (item.section && !seenSections.has(item.section)) {
        seenSections.add(item.section);
        sections.push(item.section);
      }
    }
    const filtered = payload.items.filter((item) => {
      if (section && section !== 'Todos' && item.section !== section) {
        return false;
      }
      if (!query) return true;
      const haystack = normalizeSearch(
        `${item.number} ${item.title} ${item.authors.join(' ')}`,
      );
      return haystack.includes(query);
    });
    const total = filtered.length;
    const pages = Math.max(1, Math.ceil(total / limit));
    const safePage = Math.min(page, pages);
    const start = (safePage - 1) * limit;
    const items = filtered.slice(start, start + limit);
    return envelope(
      c,
      {
        collection,
        collections: payload.collections,
        sections,
        items,
        page: safePage,
        limit,
        total,
        pages,
      },
      'Hinos carregados.',
    );
  } catch {
    throw unavailable(
      'Não foi possível carregar os hinos agora. Tente novamente em instantes.',
    );
  }
});

churchRoutes.get('/hymns/:slug', async (c) => {
  const slug = c.req.param('slug').trim();
  if (slug.length > 80 || !/^[a-z0-9-]+$/i.test(slug)) {
    throw badRequest('Hino inválido.');
  }
  const collection = parseCollection(c.req.query('collection'));
  const [listResult, detailResult] = await Promise.allSettled([
    getCachedJson(
      c,
      `hymns-list-v1-${collection}`,
      6 * 60 * 60,
      () => loadCollection(collection),
    ),
    getCachedJson(
      c,
      `hymns-detail-v1-${slug}`,
      24 * 60 * 60,
      () => loadDetail(slug),
    ),
  ]);

  const summary =
    listResult.status === 'fulfilled'
      ? listResult.value.items.find((item) => item.slug === slug) ?? null
      : null;

  if (detailResult.status === 'rejected') {
    if (!summary) {
      throw unavailable(
        'Não foi possível carregar este hino agora. Tente novamente em instantes.',
      );
    }
    return envelope(c, {
      number: summary.number,
      slug: summary.slug,
      title: summary.title,
      description: summary.section,
      credits: '',
      verses: [],
      audio: summary.audio,
      pdfUrl: null,
      sourceUrl: `${MUSIC_WEB}/${encodeURIComponent(summary.slug)}?lang=por`,
      thumbnailUrl: summary.thumbnailUrl,
      partial: true,
    });
  }

  const detail = detailResult.value;
  const title = asString(detail.title) || summary?.title || 'Hino';
  const assets = asArray<UpstreamAsset>(detail.assets);
  const pdfAsset =
    assets.find(
      (asset) =>
        asString(asset.assetType) === 'PDF' &&
        sanitizeOfficialUrl(asset.distributionUrl, { requirePdf: true }),
    ) ??
    assets.find(
      (asset) =>
        asString(asset.assetType) === 'MOBILE_PDF' &&
        sanitizeOfficialUrl(asset.distributionUrl, { requirePdf: true }),
    );
  const detailAudio = audioFromAssets(assets, {
    matchTitle: title,
    fallbackTitle: summary?.title,
  });
  const verses = asArray<UpstreamVerse>(detail.verses)
    .map((verse, index) => ({
      number: asNumber(verse.verseNumber) || index + 1,
      type: asString(verse.verseType) || 'Verse',
      text: htmlToLines(asString(verse.verseBody)),
    }))
    .filter((verse) => verse.text.length > 0);

  const sourceUrl =
    sanitizeOfficialUrl(detail.url) ??
    `${MUSIC_WEB}/${encodeURIComponent(slug)}?lang=por`;
  return envelope(c, {
    number: summary?.number ?? '',
    slug,
    title,
    description: asString(detail.description) || summary?.section || '',
    credits: htmlToLines(asString(detail.fullCreditsText)),
    verses,
    audio:
      summary && summary.audio.length > 0
        ? summary.audio
        : detailAudio,
    pdfUrl: sanitizeOfficialUrl(pdfAsset?.distributionUrl, { requirePdf: true }),
    sourceUrl,
    thumbnailUrl:
      summary?.thumbnailUrl ??
      sanitizeThumbnailUrl(thumbnailFromAssets(assets)),
  });
});

churchRoutes.get('/files', async (c) => {
  const page = queryInt(c.req.query('page'), 1, 100000);
  const limit = queryInt(c.req.query('limit'), 6, 24);
  const category = (c.req.query('category') ?? '').trim().slice(0, 60);
  const query = normalizeSearch((c.req.query('q') ?? '').slice(0, 100));
  const [albums, rows] = await Promise.all([
    queryAll<{ id: string; label: string }>(
      c.env.DB,
      `SELECT id, label FROM church_albums
       WHERE active = 1
       ORDER BY sort_order ASC, label ASC`,
    ),
    queryAll<{
      id: string;
      title: string;
      description: string;
      album_id: string;
      type: 'pdf' | 'link';
      url: string;
      size_label: string | null;
      reader: string | null;
    }>(
      c.env.DB,
      `SELECT id, title, description, album_id, type, url, size_label, reader
       FROM church_files
       WHERE active = 1
       ORDER BY sort_order ASC, title ASC`,
    ),
  ]);
  const categories = albums.map((album) => ({
    id: album.id,
    label: album.label,
  }));
  const churchFiles = rows.map((row) => ({
    id: row.id,
    title: row.title,
    description: row.description,
    category: row.album_id,
    type: row.type,
    url: row.url,
    ...(row.size_label ? { sizeLabel: row.size_label } : {}),
    ...(row.reader ? { reader: row.reader } : {}),
  }));
  const categoryLabels = new Map(
    categories.map((item) => [item.id, item.label]),
  );
  const filtered = churchFiles.filter((file) => {
    if (category && category !== 'todos' && file.category !== category) {
      return false;
    }
    if (!query) return true;
    const haystack = normalizeSearch(
      `${file.title} ${file.description} ${categoryLabels.get(file.category) ?? ''}`,
    );
    return haystack.includes(query);
  });
  const total = filtered.length;
  const pages = Math.max(1, Math.ceil(total / limit));
  const safePage = Math.min(page, pages);
  const start = (safePage - 1) * limit;
  const items = filtered.slice(start, start + limit);
  return envelope(c, {
    categories,
    items,
    page: safePage,
    limit,
    total,
    pages,
    sourceName: 'Igreja de Jesus Cristo dos Santos dos Últimos Dias',
    sourceUrl: 'https://www.churchofjesuschrist.org',
  });
});

churchRoutes.get('/scriptures/catalog', async (c) => {
  try {
    const volumes = await getCachedJson(
      c,
      'scriptures-catalog-v1-por',
      24 * 60 * 60,
      loadScriptureCatalog,
    );
    return envelope(c, { volumes });
  } catch {
    throw unavailable('Não foi possível carregar as escrituras agora.');
  }
});

churchRoutes.get('/scriptures/chapter', async (c) => {
  const volume = (c.req.query('volume') ?? '').trim();
  const book = (c.req.query('book') ?? '').trim();
  const chapter = Number(c.req.query('chapter'));
  if (!isScriptureVolume(volume)) {
    throw badRequest('Volume inválido.');
  }
  if (!/^[a-z0-9-]{1,40}$/.test(book)) {
    throw badRequest('Livro inválido.');
  }
  if (!Number.isInteger(chapter) || chapter < 1 || chapter > 200) {
    throw badRequest('Capítulo inválido.');
  }
  try {
    const data = await getCachedJson(
      c,
      `scriptures-chapter-v1-por-${volume}-${book}-${chapter}`,
      12 * 60 * 60,
      () => loadScriptureChapter(volume, book, chapter),
    );
    return envelope(c, data);
  } catch {
    throw unavailable('Não foi possível carregar o capítulo agora.');
  }
});

churchRoutes.get('/study', async (c) => {
  const target = parseAllowedReadUrl(c.req.query('url'));
  const key = `study-page-v1-${encodeURIComponent(target.toString())}`;
  try {
    const page = await getCachedJson(
      c,
      key,
      12 * 60 * 60,
      () => loadStudyPage(target.toString()),
    );
    return envelope(c, page);
  } catch {
    throw unavailable('Não foi possível carregar este conteúdo agora.');
  }
});

churchRoutes.get('/pdf', async (c) => {
  const target = parseAllowedPdfUrl(c.req.query('url'));
  const range = c.req.header('range');
  const headers: Record<string, string> = {
    accept: 'application/pdf',
    'user-agent': 'Mozilla/5.0 (compatible; Siao/1.0; +https://siao.fer.tec.br)',
  };
  if (range && /^bytes=\d*-\d*$/.test(range)) headers.range = range;
  let upstream: Response;
  try {
    upstream = await fetchOfficial(target.toString(), {
      headers,
      timeoutMs: 12_000,
    });
  } catch {
    throw unavailable('Não foi possível abrir o arquivo agora.');
  }
  if (!upstream.ok && upstream.status !== 206) {
    await upstream.body?.cancel().catch(() => undefined);
    throw unavailable('Não foi possível abrir o arquivo agora.');
  }
  const responseHeaders = new Headers();
  for (const name of [
    'content-length',
    'content-range',
    'accept-ranges',
    'etag',
    'last-modified',
  ]) {
    const value = upstream.headers.get(name);
    if (value) responseHeaders.set(name, value);
  }
  responseHeaders.set('content-type', 'application/pdf');
  if (!responseHeaders.has('accept-ranges')) {
    responseHeaders.set('accept-ranges', 'bytes');
  }
  responseHeaders.set('cache-control', 'private, max-age=3600');
  responseHeaders.set('x-content-type-options', 'nosniff');
  return new Response(upstream.body, {
    status: upstream.status,
    headers: responseHeaders,
  });
});

churchRoutes.get('/image', async (c) => {
  const target = parseAllowedImageUrl(c.req.query('url'));
  const cache = (caches as unknown as { default: Cache }).default;
  const cacheKey = new Request(
    `${new URL(c.req.url).origin}/api/church/_cache/church-image-v1-${encodeURIComponent(target.toString())}`,
    { method: 'GET' },
  );
  const cached = await cache.match(cacheKey);
  if (cached) return cached;
  let upstream: Response;
  try {
    upstream = await fetchOfficial(target.toString(), {
      headers: {
        accept: 'image/avif,image/webp,image/*,*/*;q=0.8',
        'user-agent': 'Mozilla/5.0 (compatible; Siao/1.0; +https://siao.fer.tec.br)',
      },
      timeoutMs: 10_000,
    });
  } catch {
    throw unavailable('Não foi possível carregar a imagem agora.');
  }
  const upstreamType = (upstream.headers.get('content-type') ?? '').toLowerCase();
  const contentLength = Number(upstream.headers.get('content-length') ?? '');
  if (
    !upstream.ok ||
    !upstreamType.startsWith('image/') ||
    (Number.isFinite(contentLength) && contentLength > 10_000_000)
  ) {
    await upstream.body?.cancel().catch(() => undefined);
    throw unavailable('Não foi possível carregar a imagem agora.');
  }
  const headers = new Headers();
  headers.set('content-type', upstreamType || 'image/jpeg');
  headers.set('cache-control', 'public, max-age=86400');
  headers.set('x-content-type-options', 'nosniff');
  if (upstream.headers.has('content-length')) {
    headers.set('content-length', upstream.headers.get('content-length')!);
  }
  const response = new Response(upstream.body, { status: 200, headers });
  c.executionCtx.waitUntil(
    cache.put(cacheKey, response.clone()).catch(() => undefined),
  );
  return response;
});

churchRoutes.get('/read', async (c) => {
  const target = parseAllowedReadUrl(c.req.query('url'));
  const origin = new URL(c.req.url).origin;
  const cacheKey = `church-read-v3-${encodeURIComponent(origin)}-${encodeURIComponent(target.toString())}`;
  try {
    const html = await getCachedText(c, cacheKey, 30 * 60, async () => {
      const upstream = await fetchOfficial(target.toString(), {
        headers: {
          accept: 'text/html,application/xhtml+xml',
          'user-agent':
            'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0 Safari/537.36',
        },
        timeoutMs: 12_000,
      });
      if (!upstream.ok) {
        await upstream.body?.cancel().catch(() => undefined);
        throw new Error(`Upstream respondeu ${upstream.status}`);
      }
      const rawHtml = await readTextLimited(upstream, 2_000_000);
      return rewriteChurchPageHtml(rawHtml, target, origin);
    });
    return new Response(html, {
      status: 200,
      headers: {
        'content-type': 'text/html; charset=utf-8',
        'cache-control': 'private, max-age=300',
        'content-security-policy':
          "default-src 'none'; img-src https://*.churchofjesuschrist.org https://churchofjesuschrist.org data:; style-src 'unsafe-inline' https://*.churchofjesuschrist.org https://churchofjesuschrist.org; font-src https://*.churchofjesuschrist.org https://churchofjesuschrist.org; script-src 'none'; frame-src 'none'; object-src 'none'; base-uri 'self' https://*.churchofjesuschrist.org https://churchofjesuschrist.org; form-action 'none'; connect-src 'none'",
        'x-content-type-options': 'nosniff',
        'referrer-policy': 'no-referrer',
      },
    });
  } catch {
    throw unavailable(
      'Não foi possível carregar este conteúdo agora. Tente novamente em instantes.',
    );
  }
});

export { churchRoutes };
