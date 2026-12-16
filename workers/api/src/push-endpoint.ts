const allowedWebPushHosts = [
  'fcm.googleapis.com',
  'push.services.mozilla.com',
  'push.apple.com',
  'notify.windows.com',
];

export function isAllowedWebPushEndpoint(value: string | null | undefined): boolean {
  if (!value || value.length > 1000) return false;
  let url: URL;
  try {
    url = new URL(value);
  } catch {
    return false;
  }
  if (url.protocol !== 'https:' || url.username || url.password) return false;
  if (url.port && url.port !== '443') return false;
  const host = url.hostname.toLowerCase();
  if (!host || host === 'localhost' || host.endsWith('.local')) return false;
  return allowedWebPushHosts.some(
    (allowed) => host === allowed || host.endsWith(`.${allowed}`),
  );
}
