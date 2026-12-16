-- Índices aditivos para consultas frequentes (segurança e desempenho).
CREATE INDEX IF NOT EXISTS idx_push_tenant_user
  ON push_subscriptions(tenant_id, user_id);

CREATE INDEX IF NOT EXISTS idx_location_presences_user
  ON location_presences(tenant_id, user_id);

CREATE INDEX IF NOT EXISTS idx_notifications_tenant_type
  ON notifications(tenant_id, type, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_chat_messages_reply
  ON chat_messages(tenant_id, reply_to_message_id);

CREATE INDEX IF NOT EXISTS idx_stripe_events_created
  ON stripe_events(created_at);

CREATE INDEX IF NOT EXISTS idx_fotos_tenant_type
  ON fotos(tenant_id, tipo);
