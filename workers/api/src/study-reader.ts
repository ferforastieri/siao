const OFFICIAL_ORIGIN = 'https://www.churchofjesuschrist.org';
const UPSTREAM_HEADERS = {
  accept: 'text/html,application/xhtml+xml',
  'user-agent': 'Mozilla/5.0 (compatible; Siao/1.0; +https://siao.fer.tec.br)',
};

export interface StudyBlock {
  type: 'heading' | 'paragraph' | 'list_item' | 'quote';
  level?: number;
  ordered?: boolean;
  value?: number;
  text: string;
}

export interface StudyLink {
  title: string;
  description: string | null;
  url: string;
}

export interface StudyPage {
  url: string;
  title: string;
  subtitle: string | null;
  summary: string | null;
  blocks: StudyBlock[];
  links: StudyLink[];
  sourceUrl: string;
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
    .replace(/&hellip;/gi, '…')
    .replace(/&mdash;/gi, '—')
    .replace(/&ndash;/gi, '–')
    .replace(/&rsquo;|&lsquo;/gi, '’')
    .replace(/&ldquo;|&rdquo;/gi, '“')
    .replace(/\u00a0/g, ' ');
}

function cleanText(value: string): string {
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
  const text = cleanText(match[1]);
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

function extractDivByClass(html: string, className: string): string | null {
  const pattern = new RegExp(
    `<div[^>]*class="[^"]*\\b${className}\\b[^"]*"[^>]*>`,
    'i',
  );
  const match = pattern.exec(html);
  if (!match) return null;
  const start = match.index + match[0].length;
  const tagPattern = /<(\/?)div\b[^>]*>/gi;
  tagPattern.lastIndex = start;
  let depth = 1;
  let tagMatch: RegExpExecArray | null;
  while ((tagMatch = tagPattern.exec(html))) {
    if (tagMatch[1] === '/') {
      depth--;
      if (depth === 0) return html.slice(start, tagMatch.index);
    } else {
      depth++;
    }
  }
  return html.slice(start);
}

function parseBlocks(bodyHtml: string): StudyBlock[] {
  const cleaned = bodyHtml
    .replace(/<script\b[^>]*>[\s\S]*?<\/script>/gi, '')
    .replace(/<style\b[^>]*>[\s\S]*?<\/style>/gi, '')
    .replace(/<sup\b[^>]*>[\s\S]*?<\/sup>/gi, '');
  const tokenPattern = /<[^>]+>|[^<]+/g;
  interface Frame {
    tag: string;
    block: StudyBlock;
    parts: string[];
  }
  const frames: Frame[] = [];
  const blocks: StudyBlock[] = [];
  const listStack: Array<{ ordered: boolean; counter: number }> = [];

  const flush = (tag?: string) => {
    while (frames.length) {
      const frame = frames[frames.length - 1];
      if (tag && frame.tag !== tag) break;
      frames.pop();
      const text = cleanText(frame.parts.join(''));
      const block = { ...frame.block, text };
      if (text && text !== 'Criar uma Nota') {
        blocks.push(block);
      }
      if (!tag) continue;
      break;
    }
  };

  const startFrame = (tag: string, block: StudyBlock) => {
    frames.push({ tag, block, parts: [] });
  };

  let token: RegExpExecArray | null;
  while ((token = tokenPattern.exec(cleaned))) {
    const value = token[0];
    if (value.startsWith('<')) {
      if (value.startsWith('<!--')) continue;
      const closing = /^<\s*\//.test(value);
      const nameMatch = /^<\s*\/?\s*([a-zA-Z0-9]+)/.exec(value);
      if (!nameMatch) continue;
      const tag = nameMatch[1].toLowerCase();
      if (tag === 'br') {
        if (frames.length) frames[frames.length - 1].parts.push(' ');
        continue;
      }
      if (closing) {
        if (tag === 'ul' || tag === 'ol') {
          listStack.pop();
          continue;
        }
        if (
          tag === 'h1' ||
          tag === 'h2' ||
          tag === 'h3' ||
          tag === 'h4' ||
          tag === 'h5' ||
          tag === 'h6' ||
          tag === 'p' ||
          tag === 'li' ||
          tag === 'blockquote'
        ) {
          flush(tag);
        }
        continue;
      }
      if (tag === 'ul' || tag === 'ol') {
        listStack.push({ ordered: tag === 'ol', counter: 0 });
        continue;
      }
      const top = frames.length ? frames[frames.length - 1] : null;
      if (tag === 'h1' || tag === 'h2' || tag === 'h3' || tag === 'h4' || tag === 'h5' || tag === 'h6') {
        startFrame(tag, {
          type: 'heading',
          level: Number.parseInt(tag.slice(1), 10),
          text: '',
        });
      } else if (tag === 'p') {
        if (!top || (top.block.type !== 'list_item' && top.block.type !== 'quote')) {
          startFrame(tag, { type: 'paragraph', text: '' });
        }
      } else if (tag === 'li') {
        const list = listStack[listStack.length - 1];
        const ordered = list?.ordered ?? false;
        let value: number | undefined;
        if (list) {
          list.counter += 1;
          if (ordered) value = list.counter;
        }
        startFrame(tag, {
          type: 'list_item',
          ordered,
          ...(value != null ? { value } : {}),
          text: '',
        });
      } else if (tag === 'blockquote') {
        startFrame(tag, { type: 'quote', text: '' });
      }
    } else if (frames.length) {
      frames[frames.length - 1].parts.push(value);
    }
  }
  flush();
  return blocks;
}

function sectionBasePath(pathname: string): string {
  const segments = pathname.split('/').filter(Boolean);
  if (segments[0] === 'study' && segments[1] === 'manual' && segments[2]) {
    return `/study/manual/${segments[2]}`;
  }
  if (segments[0] === 'study' && segments[1] === 'magazines' && segments[2]) {
    return `/study/magazines/${segments[2]}`;
  }
  if (segments[0] === 'study' && segments[1] === 'general-conference') {
    return '/study/general-conference';
  }
  return pathname;
}

function parseLinks(html: string, pageUrl: URL): StudyLink[] {
  const basePath = sectionBasePath(pageUrl.pathname);
  const currentPath = pageUrl.pathname.replace(/\/+$/, '');
  const links: StudyLink[] = [];
  const seen = new Set<string>();
  const anchorPattern = /<a\b[^>]*href="([^"]+)"[^>]*>([\s\S]*?)<\/a>/gi;
  let match: RegExpExecArray | null;
  while ((match = anchorPattern.exec(html))) {
    let resolved: URL;
    try {
      resolved = new URL(decodeHtml(match[1]).trim(), pageUrl);
    } catch {
      continue;
    }
    if (resolved.protocol !== 'https:') continue;
    if (
      resolved.hostname !== 'www.churchofjesuschrist.org' &&
      resolved.hostname !== 'churchofjesuschrist.org'
    ) {
      continue;
    }
    const path = resolved.pathname.replace(/\/+$/, '');
    if (!path.startsWith(`${basePath}/`) || path === currentPath) continue;
    if (path.startsWith('/study/api/')) continue;
    const normalizedUrl = `${OFFICIAL_ORIGIN}${path}?lang=por`;
    if (seen.has(normalizedUrl)) continue;
    const inner = match[2];
    const title =
      firstText(
        inner,
        /<div[^>]*class="[^"]*(?:tiles-body__title|heading[^"]*|title)[^"]*"[^>]*>([\s\S]*?)<\/div>/i,
      ) ?? cleanText(inner);
    if (!title) continue;
    const description = firstText(
      inner,
      /<div[^>]*class="[^"]*tiles-body__children[^"]*"[^>]*>([\s\S]*?)<\/div>/i,
    );
    seen.add(normalizedUrl);
    links.push({
      title: title.length > 160 ? title.slice(0, 157).trimEnd() + '…' : title,
      description: description || null,
      url: normalizedUrl,
    });
  }
  return links;
}

export async function loadStudyPage(rawUrl: string): Promise<StudyPage> {
  const url = new URL(rawUrl);
  url.searchParams.set('lang', 'por');
  url.hash = '';
  const sourceUrl = url.toString();
  const html = await fetchOfficialHtml(sourceUrl);
  const headerHtml =
    extractDivByClass(html, 'body-block') ?? html;
  const title =
    firstText(html, /<h1[^>]*>([\s\S]*?)<\/h1>/i) ??
    firstText(html, /<meta[^>]+property="og:title"[^>]+content="([^"]*)"/i) ??
    firstText(html, /<title[^>]*>([\s\S]*?)<\/title>/i) ??
    'Conteúdo';
  const subtitle = firstText(
    html,
    /<p[^>]*class="[^"]*\bsubtitle\b[^"]*"[^>]*>([\s\S]*?)<\/p>/i,
  );
  const summary = firstText(
    html,
    /<p[^>]*class="[^"]*\bstudy-summary\b[^"]*"[^>]*>([\s\S]*?)<\/p>/i,
  );
  const bodyBlock = extractDivByClass(html, 'body-block');
  const blocks = bodyBlock ? parseBlocks(bodyBlock) : [];
  const links = bodyBlock ? [] : parseLinks(html, url);
  return {
    url: sourceUrl,
    title,
    subtitle,
    summary,
    blocks,
    links,
    sourceUrl,
  };
}
