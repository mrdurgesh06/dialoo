-- Candidate indexes measured on isolated V54 synthetic benchmark.
CREATE INDEX idx_notif_user_id_audience ON notifications (user_id, id DESC, audience);
CREATE INDEX idx_notif_unread_cover ON notifications (user_id, audience, read_at, id);
