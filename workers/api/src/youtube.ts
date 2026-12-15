const videoIdPattern = /^[a-zA-Z0-9_-]{11}$/;

export function parseYoutubeVideoId(input: string | null | undefined): string | null {
  const value = (input ?? '').trim();
  if (!value) return null;
  if (videoIdPattern.test(value)) return value;
  let url: URL;
  try {
    url = new URL(/^https?:\/\//i.test(value) ? value : `https://${value}`);
  } catch {
    return null;
  }
  const host = url.hostname.toLowerCase().replace(/^(www|m)\./, '');
  let candidate: string | null = null;
  if (host === 'youtu.be') {
    candidate = url.pathname.split('/').filter(Boolean)[0] ?? null;
  } else if (
    host === 'youtube.com' ||
    host === 'music.youtube.com' ||
    host === 'youtube-nocookie.com'
  ) {
    if (url.pathname === '/watch') {
      candidate = url.searchParams.get('v');
    } else {
      const parts = url.pathname.split('/').filter(Boolean);
      if (['shorts', 'embed', 'live', 'v'].includes(parts[0] ?? '')) {
        candidate = parts[1] ?? null;
      }
    }
  }
  return candidate && videoIdPattern.test(candidate) ? candidate : null;
}

export function youtubeWatchUrl(videoId: string): string {
  return `https://www.youtube.com/watch?v=${videoId}`;
}

export function youtubeThumbnailUrl(videoId: string): string {
  return `https://i.ytimg.com/vi/${videoId}/hqdefault.jpg`;
}

export interface YoutubeMetadata {
  title: string;
  artist: string;
  thumbnailUrl: string;
}

export async function fetchYoutubeMetadata(videoId: string): Promise<YoutubeMetadata> {
  const fallback: YoutubeMetadata = {
    title: 'Música do YouTube',
    artist: 'YouTube',
    thumbnailUrl: youtubeThumbnailUrl(videoId),
  };
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 4000);
  try {
    const response = await fetch(
      `https://www.youtube.com/oembed?url=${encodeURIComponent(youtubeWatchUrl(videoId))}&format=json`,
      {
        headers: { accept: 'application/json' },
        signal: controller.signal,
      },
    );
    if (!response.ok) return fallback;
    const data = (await response.json()) as {
      title?: unknown;
      author_name?: unknown;
      thumbnail_url?: unknown;
    };
    return {
      title: typeof data.title === 'string' && data.title.trim() ? data.title.trim() : fallback.title,
      artist:
        typeof data.author_name === 'string' && data.author_name.trim()
          ? data.author_name.trim()
          : fallback.artist,
      thumbnailUrl:
        typeof data.thumbnail_url === 'string' && data.thumbnail_url.trim()
          ? data.thumbnail_url
          : fallback.thumbnailUrl,
    };
  } catch {
    return fallback;
  } finally {
    clearTimeout(timeout);
  }
}
