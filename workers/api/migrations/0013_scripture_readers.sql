-- Define leitores nativos para os materiais das escrituras.
ALTER TABLE church_files ADD COLUMN reader TEXT;
UPDATE church_files SET reader = 'scripture:bofm' WHERE id = 'livro-de-mormon';
UPDATE church_files SET reader = 'scripture:dc-testament' WHERE id = 'doutrina-e-convenios';
UPDATE church_files SET reader = 'scripture:library' WHERE id = 'escrituras-online';
