-- +goose Up
CREATE TABLE IF NOT EXISTS payment_orders (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    uuid VARCHAR(36) NOT NULL UNIQUE,
    user_id VARCHAR(64) NOT NULL,
    idempotency_key VARCHAR(128) NOT NULL UNIQUE,
    order_no VARCHAR(64) NOT NULL UNIQUE,
    amount_fen BIGINT NOT NULL CHECK (amount_fen >= 1 AND amount_fen <= 100000000),
    channel VARCHAR(32) NOT NULL,
    channel_trade_no VARCHAR(128) NOT NULL DEFAULT '',
    status VARCHAR(24) NOT NULL DEFAULT 'pending',
    description VARCHAR(256) NOT NULL,
    code_url TEXT NOT NULL DEFAULT '',
    refunded_fen BIGINT NOT NULL DEFAULT 0,
    refund_no VARCHAR(64) NOT NULL DEFAULT '',
    expires_at TIMESTAMP NOT NULL,
    paid_at TIMESTAMP NULL,
    notify_payload TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    deleted_at TIMESTAMP NULL,
    CHECK (refunded_fen >= 0 AND refunded_fen <= amount_fen)
);
CREATE INDEX IF NOT EXISTS idx_payment_orders_user_id ON payment_orders (user_id);
CREATE INDEX IF NOT EXISTS idx_payment_orders_channel ON payment_orders (channel);
CREATE INDEX IF NOT EXISTS idx_payment_orders_channel_trade_no ON payment_orders (channel_trade_no);
CREATE INDEX IF NOT EXISTS idx_payment_orders_status ON payment_orders (status);
CREATE INDEX IF NOT EXISTS idx_payment_orders_expires_at ON payment_orders (expires_at);
CREATE INDEX IF NOT EXISTS idx_payment_orders_deleted_at ON payment_orders (deleted_at);

CREATE TABLE IF NOT EXISTS payment_refunds (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    order_no VARCHAR(64) NOT NULL,
    refund_no VARCHAR(64) NOT NULL UNIQUE,
    channel_refund_no VARCHAR(128) NOT NULL DEFAULT '',
    amount_fen BIGINT NOT NULL CHECK (amount_fen >= 1 AND amount_fen <= 100000000),
    status VARCHAR(24) NOT NULL DEFAULT 'pending',
    reason VARCHAR(256) NOT NULL DEFAULT '',
    notify_payload TEXT NOT NULL DEFAULT '',
    succeeded_at TIMESTAMP NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    deleted_at TIMESTAMP NULL
);
CREATE INDEX IF NOT EXISTS idx_payment_refunds_order_no ON payment_refunds (order_no);
CREATE INDEX IF NOT EXISTS idx_payment_refunds_channel_refund_no ON payment_refunds (channel_refund_no);
CREATE INDEX IF NOT EXISTS idx_payment_refunds_status ON payment_refunds (status);
CREATE INDEX IF NOT EXISTS idx_payment_refunds_deleted_at ON payment_refunds (deleted_at);

-- +goose Down
DROP TABLE IF EXISTS payment_refunds;
DROP TABLE IF EXISTS payment_orders;
