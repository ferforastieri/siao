import { Hono, type Context } from 'hono';
import type { AppEnv } from '../env';
import { authMiddleware } from '../auth';
import { badRequest, envelope, unavailable } from '../http';
import {
  churchFileCategories,
  churchFiles,
} from '../church-files';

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
    thumbnailUrl: thumbnailFromAssets(assets),
    tags: asArray<unknown>(song.tags)
      .map((tag) => asString(tag))
      .filter(Boolean),
    audio,
    hasSheetMusic:
      song.sheetMusicAvailable === true ||
      assets.some((asset) => asString(asset.assetType) === 'PDF'),
  };
}

async function fetchMusicApi(params: Record<string, string>): Promise<unknown> {
  const url = new URL(MUSIC_API);
  for (const [key, value] of Object.entries(params)) {
    url.searchParams.set(key, value);
  }
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 8000);
  try {
    const response = await fetch(url.toString(), {
      headers: {
        accept: 'application/json',
        'user-agent':
          'Mozilla/5.0 (compatible; Siao/1.0; +https://siao.fer.tec.br)',
      },
      signal: controller.signal,
    });
    if (!response.ok) {
      throw new Error(`Upstream respondeu ${response.status}`);
    }
    return await response.json();
  } finally {
    clearTimeout(timeout);
  }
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

const churchRoutes = new Hono<AppEnv>();
churchRoutes.use('*', authMiddleware);

churchRoutes.get('/hymns', async (c) => {
  const collection = parseCollection(c.req.query('collection'));
  try {
    const payload = await getCachedJson(
      c,
      `hymns-list-v1-${collection}`,
      6 * 60 * 60,
      () => loadCollection(collection),
    );
    return envelope(c, payload, 'Hinos carregados.');
  } catch {
    throw unavailable(
      'Não foi possível carregar os hinos agora. Tente novamente em instantes.',
    );
  }
});

churchRoutes.get('/hymns/:slug', async (c) => {
  const slug = c.req.param('slug').trim();
  if (!/^[a-z0-9-]+$/i.test(slug)) {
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
      (asset) => asString(asset.assetType) === 'PDF' && asString(asset.distributionUrl),
    ) ??
    assets.find(
      (asset) =>
        asString(asset.assetType) === 'MOBILE_PDF' && asString(asset.distributionUrl),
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
    pdfUrl: asString(pdfAsset?.distributionUrl) || null,
    sourceUrl:
      asString(detail.url) ||
      `${MUSIC_WEB}/${encodeURIComponent(slug)}?lang=por`,
    thumbnailUrl: summary?.thumbnailUrl ?? thumbnailFromAssets(assets),
  });
});

churchRoutes.get('/files', (c) => {
  return envelope(c, {
    categories: churchFileCategories,
    items: churchFiles,
    sourceName: 'Igreja de Jesus Cristo dos Santos dos Últimos Dias',
    sourceUrl: 'https://www.churchofjesuschrist.org',
  });
});

export { churchRoutes };
