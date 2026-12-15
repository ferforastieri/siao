-- Força uma nova verificação do catálogo da Igreja no próximo ciclo do cron.
UPDATE content_sync_state SET last_run_at = 0 WHERE key = 'church-content';
