-- Star schema (PostgreSQL-flavoured) — reference implementation

CREATE TABLE dim_stores (
    store_id   TEXT PRIMARY KEY,
    store      TEXT,          -- 'Branch 1' ...
    store_name TEXT
);

CREATE TABLE dim_profiles (
    user_id    TEXT PRIMARY KEY,
    staff_name TEXT,          -- 'Staff 1' ...
    rank       INT
);

CREATE TABLE dim_suppliers (
    supplier_id   TEXT PRIMARY KEY,
    supplier_name TEXT,
    is_active     BOOLEAN
);

CREATE TABLE dim_date (
    date         DATE PRIMARY KEY,
    year         INT,
    month        TEXT,
    month_number INT,
    day_of_week  TEXT,
    day_number   INT,
    is_weekend   TEXT
);

CREATE TABLE fact_daily_sales (
    id           SERIAL PRIMARY KEY,
    store_id     TEXT REFERENCES dim_stores(store_id),
    sale_date    DATE REFERENCES dim_date(date),
    channel      TEXT,
    channel_type TEXT,        -- 'Delivery' / 'In-store'
    brand        TEXT,
    amount       NUMERIC(12,2)
);

CREATE TABLE fact_shifts (
    id         SERIAL PRIMARY KEY,
    user_id    TEXT REFERENCES dim_profiles(user_id),
    store_id   TEXT REFERENCES dim_stores(store_id),
    shift_date DATE REFERENCES dim_date(date),
    start_time TIME,
    end_time   TIME
);

CREATE TABLE fact_attendance (
    id              SERIAL PRIMARY KEY,
    user_id         TEXT REFERENCES dim_profiles(user_id),
    store_id        TEXT REFERENCES dim_stores(store_id),
    attendance_date DATE REFERENCES dim_date(date),
    clock_in        TIMESTAMP,
    clock_out       TIMESTAMP,
    total_hours     NUMERIC(6,2)
);

CREATE TABLE fact_receipts (
    id             SERIAL PRIMARY KEY,
    store_id       TEXT REFERENCES dim_stores(store_id),
    user_id        TEXT REFERENCES dim_profiles(user_id),
    supplier_id    TEXT REFERENCES dim_suppliers(supplier_id),
    receipt_date   DATE REFERENCES dim_date(date),
    total_amount   NUMERIC(12,2),
    tax_amount     NUMERIC(12,2),
    payment_method TEXT
);

CREATE TABLE fact_inventory (
    id            SERIAL PRIMARY KEY,
    store_id      TEXT REFERENCES dim_stores(store_id),
    supplier_id   TEXT REFERENCES dim_suppliers(supplier_id),
    item_name     TEXT,
    category      TEXT,
    unit          TEXT,
    quantity      NUMERIC(10,2),
    buy_price     NUMERIC(12,2)
);

-- Populate dim_date (equivalent of DAX CALENDARAUTO)
INSERT INTO dim_date (date, year, month, month_number, day_of_week, day_number, is_weekend)
SELECT d::date,
       EXTRACT(YEAR  FROM d)::int,
       TRIM(TO_CHAR(d,'Month')),
       EXTRACT(MONTH FROM d)::int,
       TRIM(TO_CHAR(d,'Day')),
       EXTRACT(ISODOW FROM d)::int,
       CASE WHEN EXTRACT(ISODOW FROM d) >= 6 THEN 'Weekend' ELSE 'Weekday' END
FROM generate_series('2026-01-01'::date, '2026-12-31'::date, '1 day') AS g(d);