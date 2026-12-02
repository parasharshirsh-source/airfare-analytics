# Data dictionary

**Dataset:** US Department of Transportation, *Consumer Airfare Report: Table 1a – All U.S. Airport Pair Markets*
**Source:** https://catalog.data.gov/dataset/consumer-airfare-report-table-1a-all-u-s-airport-pair-markets
**Licence:** US Government open data (public domain)
**File:** `airline_fares_recent.csv`, 17,502 rows × 23 columns, 2022-Q1 to 2024-Q1
**Grain:** one row per directionless airport pair per quarter. Table 1a covers only markets where the origin or destination city has more than one commercial airport (e.g. Chicago ORD/MDW).

| Column | Type | Description | Used as |
|---|---|---|---|
| `tbl` | text | Source table name (always "Table1a") | Dropped (constant) |
| `Year` | integer | Year (2022-2024) | Categorical control |
| `quarter` | integer | Quarter (1-4) | Categorical predictor |
| `citymarketid_1`, `citymarketid_2` | integer | DOT city-market IDs | SQL key (airports table) |
| `city1`, `city2` | text | City names, e.g. "Chicago, IL" | EDA, SQL |
| `airportid_1`, `airportid_2` | integer | DOT airport IDs | SQL key |
| `airport_1`, `airport_2` | text | IATA airport codes | SQL key (routes table) |
| `nsmiles` | integer | Non-stop distance in miles | Numeric predictor (`dist100` = miles/100) |
| `passengers` | integer | Average daily passengers in the quarter | Numeric predictor (`pax100` = passengers/100) |
| `fare` | float | Average one-way fare, USD (all classes, incl. taxes and fees) | **Outcome (Y)** |
| `carrier_lg` | text | Carrier with the largest market share | Categorical predictor (`carrier_grp`) |
| `large_ms` | float | Largest carrier's market share (0-1) | Numeric predictor |
| `fare_lg` | float | Largest carrier's average fare | EDA only (leakage) |
| `carrier_low` | text | Carrier with the lowest average fare | EDA / SQL |
| `lf_ms` | float | Lowest-fare carrier's market share (0-1) | Numeric predictor |
| `fare_low` | float | Lowest-fare carrier's average fare | EDA only (leakage) |
| `Geocoded_City1`, `Geocoded_City2` | – | Empty in this extract (100% missing) | Dropped |
| `tbl1apk` | text | Unique record key | Primary key (`record_id`) |

## Derived variables (notebook 1)
| Variable | Definition |
|---|---|
| `carrier_grp` | `carrier_lg` grouped as WN, AA, UA, DL, B6, Other (G4, AS, NK, F9, MX, XP, SY, 3M). Base group = WN |
| `dist100`, `pax100` | Distance per 100 miles; daily passengers per 100 |
| `fare_per_mile` | fare / nsmiles |
| `dist_band` | Short (<500), Medium (500-1000), Long (1000-1500), Very long (>1500) |
| `concentration` | Competitive (<50%), Concentrated (50-80%), Dominated (>80%) based on `large_ms` |
| `fare_outlier` | True if fare is outside the IQR fences |

## Cleaning rules
- Dropped 34 rows with no carrier data and 335 rows with `passengers = 0` → **17,159 rows** used for modelling.
- Fare outliers (IQR rule) are kept and flagged: they are genuine premium routes.

## Database (`airline_fares.db`)
Built by `notebooks/02_sql_analysis.ipynb` from `sql/01_schema.sql`: tables `airports` (150), `carriers` (14), `routes` (2,268) and `fares` (17,502).
