CREATE TABLE IF NOT EXISTS playlists (
  id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL,
  name TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_playlists_tenant ON playlists(tenant_id, created_at);

ALTER TABLE musicas ADD COLUMN playlist_id TEXT;
CREATE INDEX IF NOT EXISTS idx_musicas_playlist ON musicas(tenant_id, playlist_id, created_at);

INSERT INTO playlists (id, tenant_id, name, created_at, updated_at)
SELECT 'default-' || tenant_id, tenant_id, 'Nossa Playlist', MIN(created_at), MAX(updated_at)
FROM musicas
GROUP BY tenant_id;

UPDATE musicas SET playlist_id = 'default-' || tenant_id WHERE playlist_id IS NULL;
