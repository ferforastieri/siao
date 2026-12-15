const SCRIPTURE_BASE = 'https://www.churchofjesuschrist.org/study/scriptures';
const UPSTREAM_HEADERS = {
  accept: 'text/html,application/xhtml+xml',
  'user-agent': 'Mozilla/5.0 (compatible; Siao/1.0; +https://siao.fer.tec.br)',
};

export const SCRIPTURE_VOLUMES = [
  { id: 'ot', label: 'Velho Testamento' },
  { id: 'nt', label: 'Novo Testamento' },
  { id: 'bofm', label: 'Livro de Mórmon' },
  { id: 'dc-testament', label: 'Doutrina e Convênios' },
  { id: 'pgp', label: 'Pérola de Grande Valor' },
] as const;

export type ScriptureVolumeId = (typeof SCRIPTURE_VOLUMES)[number]['id'];

const VOLUME_IDS = new Set<string>(SCRIPTURE_VOLUMES.map((volume) => volume.id));

export interface ScriptureBook {
  slug: string;
  name: string;
  chapters: number;
}

export interface ScriptureVolume {
  id: string;
  label: string;
  books: ScriptureBook[];
}

export interface ScriptureVerse {
  number: number;
  text: string;
}

export interface ScriptureChapter {
  volume: string;
  volumeLabel: string;
  book: string;
  bookTitle: string;
  bookSubtitle: string | null;
  chapter: number;
  chapterLabel: string;
  studySummary: string | null;
  verses: ScriptureVerse[];
  sourceUrl: string;
}

export function isScriptureVolume(value: string): value is ScriptureVolumeId {
  return VOLUME_IDS.has(value);
}

function decodeHtml(value: string): string {
  return value
    .replace(/&#x([0-9a-f]+);/gi, (_match, hex: string) =>
      String.fromCodePoint(Number.parseInt(hex, 16)),
    )
    .replace(/&#(\d+);/g, (_match, code: string) =>
      String.fromCodePoint(Number.parseInt(code, 10)),
    )
    .replace(/&nbsp;/gi, ' ')
    .replace(/&amp;/gi, '&')
    .replace(/&quot;/gi, '"')
    .replace(/&#39;|&apos;/gi, "'")
    .replace(/&lt;/gi, '<')
    .replace(/&gt;/gi, '>')
    .replace(/\u00a0/g, ' ');
}

function toPlainText(value: string): string {
  return decodeHtml(
    value
      .replace(/<br\s*\/?>/gi, ' ')
      .replace(/<[^>]*>/g, ''),
  )
    .replace(/\s+/g, ' ')
    .trim();
}

function firstText(html: string, pattern: RegExp): string | null {
  const match = pattern.exec(html);
  if (!match?.[1]) return null;
  const text = toPlainText(match[1]);
  return text || null;
}

async function fetchOfficialHtml(url: string): Promise<string> {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 12000);
  try {
    const response = await fetch(url, {
      headers: UPSTREAM_HEADERS,
      signal: controller.signal,
    });
    if (!response.ok) {
      throw new Error(`Upstream respondeu ${response.status}`);
    }
    return await response.text();
  } finally {
    clearTimeout(timeout);
  }
}

function parseVolumeBooks(volumeId: string, html: string): ScriptureBook[] {
  const starts: number[] = [];
  const unitPattern = /<li[^>]*class="[^"]*zb-WPG_item[^"]*"[^>]*>/g;
  let match: RegExpExecArray | null;
  while ((match = unitPattern.exec(html))) {
    const head = html.slice(match.index, match.index + 2000);
    if (
      head.includes('eden-accordion-summary__title') ||
      head.includes('zb-WPG_summary')
    ) {
      starts.push(match.index);
    }
  }
  const orderedStarts = [...new Set(starts)].sort((left, right) => left - right);
  const books: ScriptureBook[] = [];
  const seen = new Set<string>();
  for (let index = 0; index < orderedStarts.length; index++) {
    const block = html.slice(
      orderedStarts[index],
      index + 1 < orderedStarts.length
        ? orderedStarts[index + 1]
        : html.length,
    );
    const titleMatch = /<p class="title">([\s\S]*?)<\/p>/.exec(
      block.slice(0, 2500),
    );
    if (!titleMatch) continue;
    const name = toPlainText(titleMatch[1]);
    const chapterPattern = new RegExp(
      `href="/study/scriptures/${volumeId}/([a-z0-9-]+)/(\\d+)(?:\\?[^"]*)?"`,
      'g',
    );
    let slug: string | null = null;
    let maxChapter = 0;
    let chapterMatch: RegExpExecArray | null;
    while ((chapterMatch = chapterPattern.exec(block))) {
      if (!slug) slug = chapterMatch[1];
      if (chapterMatch[1] === slug) {
        maxChapter = Math.max(maxChapter, Number(chapterMatch[2]));
      }
    }
    if (!slug || maxChapter <= 0 || seen.has(slug)) continue;
    seen.add(slug);
    books.push({ slug, name: name || slug, chapters: maxChapter });
  }
  return books;
}

export async function loadScriptureCatalog(): Promise<ScriptureVolume[]> {
  return Promise.all(
    SCRIPTURE_VOLUMES.map(async (volume) => {
      const html = await fetchOfficialHtml(
        `${SCRIPTURE_BASE}/${volume.id}?lang=por`,
      );
      return {
        id: volume.id,
        label: volume.label,
        books: parseVolumeBooks(volume.id, html),
      };
    }),
  );
}

export async function loadScriptureChapter(
  volume: ScriptureVolumeId,
  book: string,
  chapter: number,
): Promise<ScriptureChapter> {
  const sourceUrl = `${SCRIPTURE_BASE}/${volume}/${book}/${chapter}?lang=por`;
  const html = await fetchOfficialHtml(sourceUrl);
  const volumeLabel =
    SCRIPTURE_VOLUMES.find((item) => item.id === volume)?.label ?? volume;
  const bookTitle =
    firstText(html, /<h1[^>]*>([\s\S]*?)<\/h1>/i) ?? book;
  const bookSubtitle = firstText(
    html,
    /<p[^>]*class="[^"]*\bsubtitle\b[^"]*"[^>]*>([\s\S]*?)<\/p>/i,
  );
  const chapterLabel =
    firstText(
      html,
      /<p[^>]*class="[^"]*\btitle-number\b[^"]*"[^>]*>([\s\S]*?)<\/p>/i,
    ) ?? `Capítulo ${chapter}`;
  const studySummary = firstText(
    html,
    /<p[^>]*class="[^"]*\bstudy-summary\b[^"]*"[^>]*>([\s\S]*?)<\/p>/i,
  );

  const verses: ScriptureVerse[] = [];
  const versePattern = /<p[^>]*class="[^"]*\bverse\b[^"]*"[^>]*>([\s\S]*?)<\/p>/gi;
  let verseMatch: RegExpExecArray | null;
  let index = 0;
  while ((verseMatch = versePattern.exec(html))) {
    let inner = verseMatch[1];
    let number = index + 1;
    const numberMatch =
      /<span[^>]*class="[^"]*\bverse-number\b[^"]*"[^>]*>([\s\S]*?)<\/span>/i.exec(
        inner,
      );
    if (numberMatch) {
      const parsed = Number.parseInt(toPlainText(numberMatch[1]), 10);
      if (Number.isFinite(parsed) && parsed > 0) number = parsed;
      inner = inner.replace(numberMatch[0], ' ');
    }
    inner = inner
      .replace(
        /<sup[^>]*class="[^"]*\bmarker\b[^"]*"[^>]*>[\s\S]*?<\/sup>/gi,
        '',
      )
      .replace(/<sup[^>]*>[\s\S]*?<\/sup>/gi, '');
    const text = toPlainText(inner);
    if (text) verses.push({ number, text });
    index++;
  }
  if (!verses.length) {
    throw new Error('Capítulo sem versículos.');
  }
  return {
    volume,
    volumeLabel,
    book,
    bookTitle,
    bookSubtitle,
    chapter,
    chapterLabel,
    studySummary,
    verses,
    sourceUrl,
  };
}
