-- Catálogo oficial da Igreja no D1: álbuns pré-definidos e materiais.
-- A migração semeia o estado inicial; o job periódico mantém os conteúdos atualizados.
CREATE TABLE IF NOT EXISTS church_albums (
  id TEXT PRIMARY KEY,
  label TEXT NOT NULL,
  sort_order INTEGER NOT NULL DEFAULT 0,
  active INTEGER NOT NULL DEFAULT 1,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS church_files (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  album_id TEXT NOT NULL,
  type TEXT NOT NULL,
  url TEXT NOT NULL,
  size_label TEXT,
  sort_order INTEGER NOT NULL DEFAULT 0,
  active INTEGER NOT NULL DEFAULT 1,
  last_checked_at INTEGER,
  last_status INTEGER,
  last_error TEXT,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_church_files_album ON church_files(album_id, active, sort_order);

CREATE TABLE IF NOT EXISTS content_sync_state (
  key TEXT PRIMARY KEY,
  last_run_at INTEGER NOT NULL,
  last_status TEXT NOT NULL DEFAULT 'ok',
  last_error TEXT,
  updated_at INTEGER NOT NULL
);

INSERT INTO church_albums (id, label, sort_order, active, created_at, updated_at) VALUES
  ('escrituras', 'Escrituras', 10, 1, strftime('%s','now') * 1000, strftime('%s','now') * 1000),
  ('estudo', 'Estudo', 20, 1, strftime('%s','now') * 1000, strftime('%s','now') * 1000),
  ('familia', 'Família e juventude', 30, 1, strftime('%s','now') * 1000, strftime('%s','now') * 1000),
  ('revistas', 'Revistas e conferências', 40, 1, strftime('%s','now') * 1000, strftime('%s','now') * 1000);

INSERT INTO church_files (id, title, description, album_id, type, url, size_label, sort_order, active, created_at, updated_at) VALUES
  ('livro-de-mormon', 'O Livro de Mórmon', 'Outro Testamento de Jesus Cristo, em PDF.', 'escrituras', 'pdf', 'https://www.churchofjesuschrist.org/bc/content/shared/content/portuguese/pdf/language-materials/59012_por.pdf', '6,8 MB', 10, 1, strftime('%s','now') * 1000, strftime('%s','now') * 1000),
  ('doutrina-e-convenios', 'Doutrina e Convênios', 'Revelações e traduções para os últimos dias, em PDF.', 'escrituras', 'pdf', 'https://www.churchofjesuschrist.org/bc/content/shared/content/portuguese/pdf/language-materials/33569_por.pdf', '1,8 MB', 20, 1, strftime('%s','now') * 1000, strftime('%s','now') * 1000),
  ('escrituras-online', 'Escrituras online', 'Leia a Bíblia, o Livro de Mórmon, Doutrina e Convênios e a Pérola de Grande Valor no site da Igreja.', 'escrituras', 'link', 'https://www.churchofjesuschrist.org/study/scriptures?lang=por', NULL, 30, 1, strftime('%s','now') * 1000, strftime('%s','now') * 1000),
  ('vem-e-segue-me-2026', 'Vem, e Segue-Me — Velho Testamento 2026', 'Manual de estudo para uso em casa e na igreja.', 'estudo', 'link', 'https://www.churchofjesuschrist.org/study/manual/come-follow-me-for-home-and-church-old-testament-2026?lang=por', NULL, 40, 1, strftime('%s','now') * 1000, strftime('%s','now') * 1000),
  ('vem-e-segue-me-2027', 'Vem, e Segue-Me — Novo Testamento 2027', 'Manual de estudo do próximo ano no site da Igreja.', 'estudo', 'link', 'https://www.churchofjesuschrist.org/study/manual/come-follow-me-for-home-and-church-new-testament-2027?lang=por', NULL, 50, 1, strftime('%s','now') * 1000, strftime('%s','now') * 1000),
  ('pregar-meu-evangelho', 'Pregar Meu Evangelho', 'Guia para a obra missionária, em PDF.', 'estudo', 'pdf', 'https://assets.churchofjesuschrist.org/ocriwjtbsk28ogmem4avpwy1ttd4hfydlgerew7q.pdf', '6,5 MB', 60, 1, strftime('%s','now') * 1000, strftime('%s','now') * 1000),
  ('manual-geral', 'Manual Geral', 'Manual Geral: Servir em A Igreja de Jesus Cristo dos Santos dos Últimos Dias.', 'estudo', 'link', 'https://www.churchofjesuschrist.org/study/manual/general-handbook?lang=por', NULL, 70, 1, strftime('%s','now') * 1000, strftime('%s','now') * 1000),
  ('familia-proclamacao', 'A Família: Proclamação ao Mundo', 'Declaração da Primeira Presidência e do Quórum dos Doze Apóstolos sobre a família.', 'familia', 'pdf', 'https://www.churchofjesuschrist.org/bc/content/shared/content/portuguese/pdf/language-materials/35602_por.pdf', '92 KB', 80, 1, strftime('%s','now') * 1000, strftime('%s','now') * 1000),
  ('guia-da-familia', 'Guia da Família', 'Guia para fortalecer o ensino do evangelho no lar.', 'familia', 'pdf', 'https://www.churchofjesuschrist.org/bc/content/shared/content/portuguese/pdf/language-materials/31180_por.pdf', '360 KB', 90, 1, strftime('%s','now') * 1000, strftime('%s','now') * 1000),
  ('forca-dos-jovens', 'Força dos Jovens', 'Um guia para fazer escolhas.', 'familia', 'pdf', 'https://assets.churchofjesuschrist.org/32/77/327765854bdb11edbec8eeeeac1ea52541edb614/for_the_strength_of_youth_pamphlet_2021_revision.pdf', '8,2 MB', 100, 1, strftime('%s','now') * 1000, strftime('%s','now') * 1000),
  ('testemunho-joseph-smith', 'O Testemunho do Profeta Joseph Smith', 'O testemunho de Joseph Smith e os primeiros princípios do evangelho.', 'familia', 'pdf', 'https://www.churchofjesuschrist.org/bc/content/shared/content/portuguese/pdf/language-materials/32667_por.pdf', '546 KB', 110, 1, strftime('%s','now') * 1000, strftime('%s','now') * 1000),
  ('restauracao-do-evangelho', 'A Restauração do Evangelho de Jesus Cristo', 'Mensagem sobre a Restauração do evangelho, em PDF.', 'familia', 'pdf', 'https://www.churchofjesuschrist.org/bc/content/shared/content/portuguese/pdf/language-materials/01100_por.pdf', '1,8 MB', 120, 1, strftime('%s','now') * 1000, strftime('%s','now') * 1000),
  ('liahona-atual', 'A Liahona — edição atual', 'Revista oficial da Igreja em português.', 'revistas', 'link', 'https://www.churchofjesuschrist.org/study/magazines/liahona?lang=por', NULL, 130, 1, strftime('%s','now') * 1000, strftime('%s','now') * 1000),
  ('conferencia-geral', 'Conferência Geral', 'Discursos das conferências gerais no site da Igreja.', 'revistas', 'link', 'https://www.churchofjesuschrist.org/study/general-conference?lang=por', NULL, 140, 1, strftime('%s','now') * 1000, strftime('%s','now') * 1000),
  ('liahona-novembro-2025', 'A Liahona — Novembro de 2025', 'Edição com os discursos da Conferência Geral de Outubro de 2025, em PDF.', 'revistas', 'pdf', 'https://assets.churchofjesuschrist.org/f8/as/f8asjst6j5onebrx4umqezanzv8qhbdamkbvjzmv/2025_11_november_liahona_magazine.pdf', '1,9 MB', 150, 1, strftime('%s','now') * 1000, strftime('%s','now') * 1000);

