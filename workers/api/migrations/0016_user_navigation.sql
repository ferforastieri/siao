-- Preferências por usuário para os itens visíveis no rodapé e nos ícones do topo.
ALTER TABLE users ADD COLUMN footer_items TEXT;
ALTER TABLE users ADD COLUMN show_notifications INTEGER NOT NULL DEFAULT 1;
ALTER TABLE users ADD COLUMN show_chat_icon INTEGER NOT NULL DEFAULT 1;
