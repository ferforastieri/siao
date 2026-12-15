-- Opção da família para ocultar conteúdos da Igreja (para famílias não SUD).
ALTER TABLE tenants ADD COLUMN hide_church_content INTEGER NOT NULL DEFAULT 0;
