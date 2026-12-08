-- =============================================================
-- Bronze Layer DDL: banking_raw dataset
-- Mỗi bảng mirror 1-1 với source PostgreSQL
-- + metadata columns để tracing & dedup
-- =============================================================

-- ─── BRANCHES ────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS `{project}.{raw_dataset}.branches` (
    -- Business columns (mirror source)
    branch_id       INT64,
    branch_code     STRING,
    branch_name     STRING,
    city            STRING,
    region          STRING,
    opened_date     DATE,
    is_active       BOOL,
    created_at      TIMESTAMP,
    updated_at      TIMESTAMP,
    -- Metadata columns
    _source_system  STRING,
    _source_table   STRING,
    _ingestion_time TIMESTAMP,
    _batch_id       STRING,
    _record_hash    STRING
);

-- ─── CUSTOMERS ───────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS `{project}.{raw_dataset}.customers` (
    -- Business columns
    customer_id      INT64,
    customer_code    STRING,
    full_name        STRING,
    date_of_birth    DATE,
    gender           STRING,
    phone_number     STRING,
    email            STRING,
    city             STRING,
    customer_segment STRING,
    kyc_status       STRING,
    created_at       TIMESTAMP,
    updated_at       TIMESTAMP,
    -- Metadata columns
    _source_system   STRING,
    _source_table    STRING,
    _ingestion_time  TIMESTAMP,
    _batch_id        STRING,
    _record_hash     STRING
);

-- ─── PRODUCTS ────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS `{project}.{raw_dataset}.products` (
    -- Business columns
    product_id    INT64,
    product_code  STRING,
    product_name  STRING,
    product_type  STRING,
    currency_code STRING,
    is_active     BOOL,
    created_at    TIMESTAMP,
    updated_at    TIMESTAMP,
    -- Metadata columns
    _source_system  STRING,
    _source_table   STRING,
    _ingestion_time TIMESTAMP,
    _batch_id       STRING,
    _record_hash    STRING
);

-- ─── ACCOUNTS ────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS `{project}.{raw_dataset}.accounts` (
    -- Business columns
    account_id      INT64,
    account_number  STRING,
    customer_id     INT64,
    branch_id       INT64,
    product_id      INT64,
    currency_code   STRING,
    account_status  STRING,
    opened_at       TIMESTAMP,
    closed_at       TIMESTAMP,
    current_balance NUMERIC,
    created_at      TIMESTAMP,
    updated_at      TIMESTAMP,
    -- Metadata columns
    _source_system  STRING,
    _source_table   STRING,
    _ingestion_time TIMESTAMP,
    _batch_id       STRING,
    _record_hash    STRING
);

-- ─── CHANNELS ────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS `{project}.{raw_dataset}.channels` (
    -- Business columns
    channel_id    INT64,
    channel_code  STRING,
    channel_name  STRING,
    is_active     BOOL,
    created_at    TIMESTAMP,
    updated_at    TIMESTAMP,
    -- Metadata columns
    _source_system  STRING,
    _source_table   STRING,
    _ingestion_time TIMESTAMP,
    _batch_id       STRING,
    _record_hash    STRING
);

-- ─── TRANSACTION TYPES ───────────────────────────────────────
CREATE TABLE IF NOT EXISTS `{project}.{raw_dataset}.transaction_types` (
    -- Business columns
    transaction_type_id   INT64,
    transaction_type_code STRING,
    transaction_type_name STRING,
    is_active             BOOL,
    created_at            TIMESTAMP,
    updated_at            TIMESTAMP,
    -- Metadata columns
    _source_system  STRING,
    _source_table   STRING,
    _ingestion_time TIMESTAMP,
    _batch_id       STRING,
    _record_hash    STRING
);

-- ─── CURRENCIES ──────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS `{project}.{raw_dataset}.currencies` (
    -- Business columns
    currency_code   STRING,
    currency_name   STRING,
    decimal_places  INT64,
    is_active       BOOL,
    created_at      TIMESTAMP,
    updated_at      TIMESTAMP,
    -- Metadata columns
    _source_system  STRING,
    _source_table   STRING,
    _ingestion_time TIMESTAMP,
    _batch_id       STRING,
    _record_hash    STRING
);

-- ─── MERCHANTS ───────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS `{project}.{raw_dataset}.merchants` (
    -- Business columns
    merchant_id       INT64,
    merchant_code     STRING,
    merchant_name     STRING,
    merchant_category STRING,
    city              STRING,
    is_active         BOOL,
    created_at        TIMESTAMP,
    updated_at        TIMESTAMP,
    -- Metadata columns
    _source_system  STRING,
    _source_table   STRING,
    _ingestion_time TIMESTAMP,
    _batch_id       STRING,
    _record_hash    STRING
);

-- ─── CARDS ───────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS `{project}.{raw_dataset}.cards` (
    -- Business columns
    card_id            INT64,
    masked_card_number STRING,
    account_id         INT64,
    card_type          STRING,
    card_status        STRING,
    issued_at          TIMESTAMP,
    expired_at         TIMESTAMP,
    created_at         TIMESTAMP,
    updated_at         TIMESTAMP,
    -- Metadata columns
    _source_system  STRING,
    _source_table   STRING,
    _ingestion_time TIMESTAMP,
    _batch_id       STRING,
    _record_hash    STRING
);

-- ─── TRANSACTIONS ────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS `{project}.{raw_dataset}.transactions` (
    -- Business columns
    transaction_id        INT64,
    transaction_reference STRING,
    source_account_id     INT64,
    destination_account_id INT64,
    card_id               INT64,
    merchant_id           INT64,
    branch_id             INT64,
    channel_id            INT64,
    transaction_type_id   INT64,
    currency_code         STRING,
    amount                NUMERIC,
    fee_amount            NUMERIC,
    status                STRING,
    failure_reason        STRING,
    transaction_time      TIMESTAMP,
    created_at            TIMESTAMP,
    updated_at            TIMESTAMP,
    -- Metadata columns
    _source_system  STRING,
    _source_table   STRING,
    _ingestion_time TIMESTAMP,
    _batch_id       STRING,
    _record_hash    STRING
);

-- ─── TRANSACTION STATUS HISTORY ──────────────────────────────
CREATE TABLE IF NOT EXISTS `{project}.{raw_dataset}.transaction_status_history` (
    -- Business columns
    event_id       INT64,
    transaction_id INT64,
    old_status     STRING,
    new_status     STRING,
    event_time     TIMESTAMP,
    source_system  STRING,
    created_at     TIMESTAMP,
    updated_at     TIMESTAMP,
    -- Metadata columns
    _source_system  STRING,
    _source_table   STRING,
    _ingestion_time TIMESTAMP,
    _batch_id       STRING,
    _record_hash    STRING
);
