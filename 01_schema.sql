-- =====================================================================
-- 01_schema.sql  |  SQLite schema for the US airfare analysis
-- Source: US DOT Consumer Airfare Report, Table 1a (2022-Q1 to 2024-Q1)
-- The flat CSV is split into 4 related tables so that joins make sense:
--
--   airports (1) ──< routes >── (1) airports
--   routes   (1) ──< fares
--   carriers (1) ──< fares  (as largest carrier and as lowest-fare carrier)
-- =====================================================================

DROP TABLE IF EXISTS fares;
DROP TABLE IF EXISTS routes;
DROP TABLE IF EXISTS airports;
DROP TABLE IF EXISTS carriers;

-- One row per airport
CREATE TABLE airports (
    airport_code    TEXT PRIMARY KEY,        -- e.g. 'ORD'
    airport_id      INTEGER NOT NULL,        -- DOT airport ID
    citymarket_id   INTEGER NOT NULL,        -- DOT city-market ID (groups ORD + MDW)
    city_name       TEXT    NOT NULL,        -- e.g. 'Chicago, IL'
    state           TEXT                     -- derived from city_name
);

-- Lookup table: airline names and business model (built for this project)
CREATE TABLE carriers (
    carrier_code    TEXT PRIMARY KEY,        -- IATA code, e.g. 'WN'
    carrier_name    TEXT NOT NULL,
    business_model  TEXT NOT NULL            -- Legacy / Low-cost / Ultra-low-cost / Regional
);

-- One row per directionless airport pair
CREATE TABLE routes (
    route_id        TEXT PRIMARY KEY,        -- 'ABQ-DAL'
    airport_1       TEXT NOT NULL REFERENCES airports(airport_code),
    airport_2       TEXT NOT NULL REFERENCES airports(airport_code)
);

-- Fact table: one row per route per quarter
CREATE TABLE fares (
    record_id       TEXT PRIMARY KEY,        -- original tbl1apk key
    route_id        TEXT NOT NULL REFERENCES routes(route_id),
    year            INTEGER NOT NULL,
    quarter         INTEGER NOT NULL CHECK (quarter BETWEEN 1 AND 4),
    nsmiles         INTEGER NOT NULL,        -- non-stop distance (miles)
    passengers      INTEGER NOT NULL,        -- average daily passengers
    fare            REAL    NOT NULL,        -- average one-way fare (USD)
    carrier_lg      TEXT REFERENCES carriers(carrier_code),  -- largest carrier (NULL on 34 rows)
    large_ms        REAL,                    -- largest carrier's market share
    fare_lg         REAL,                    -- largest carrier's average fare
    carrier_low     TEXT REFERENCES carriers(carrier_code),  -- lowest-fare carrier
    lf_ms           REAL,                    -- lowest-fare carrier's market share
    fare_low        REAL                     -- lowest-fare carrier's average fare
);

CREATE INDEX idx_fares_route   ON fares(route_id);
CREATE INDEX idx_fares_period  ON fares(year, quarter);
CREATE INDEX idx_fares_carrier ON fares(carrier_lg);
