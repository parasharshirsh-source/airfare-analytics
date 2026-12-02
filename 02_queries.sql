-- =====================================================================
-- 02_queries.sql  |  Business queries on the airfare database (SQLite)
-- Key business question: how do distance, demand, concentration, the
-- dominant carrier and the season explain route fares, and does the
-- dominant carrier's premium change with distance?
-- Each query starts with a "-- Q<nn>:" marker; notebook 02 runs them in order.
-- =====================================================================

-- Q01: [Retrieve & sort] Ten most expensive route-quarters in the latest quarter (2024-Q1), routes with 50+ daily passengers
SELECT f.route_id, f.nsmiles, f.passengers, ROUND(f.fare, 2) AS fare, f.carrier_lg
FROM fares AS f
WHERE f.year = 2024 AND f.quarter = 1 AND f.passengers >= 50
ORDER BY f.fare DESC
LIMIT 10;

-- Q02: [Filter: AND, OR, IN, BETWEEN, LIKE] Chicago routes of 1,000-2,000 miles led by United or American in 2023 with real traffic
SELECT f.route_id, a1.city_name AS origin, a2.city_name AS destination, f.quarter,
       f.nsmiles, f.passengers, ROUND(f.fare, 2) AS fare, f.carrier_lg
FROM fares f
JOIN routes r    ON r.route_id = f.route_id
JOIN airports a1 ON a1.airport_code = r.airport_1
JOIN airports a2 ON a2.airport_code = r.airport_2
WHERE (a1.city_name LIKE 'Chicago%' OR a2.city_name LIKE 'Chicago%')
  AND f.nsmiles BETWEEN 1000 AND 2000
  AND f.carrier_lg IN ('UA', 'AA')
  AND f.year = 2023
  AND f.passengers >= 100
ORDER BY f.fare DESC
LIMIT 15;

-- Q03: [Missing values: IS NULL, COALESCE] Profile of incomplete records before they are excluded from analysis
SELECT CASE WHEN carrier_lg IS NULL THEN 'Missing carrier data'
            WHEN passengers = 0    THEN 'Zero passengers'
            ELSE 'Complete' END                         AS record_status,
       COUNT(*)                                         AS records,
       COUNT(DISTINCT COALESCE(carrier_lg, 'Unknown')) AS carriers_incl_unknown,
       SUM(CASE WHEN large_ms IS NULL THEN 1 ELSE 0 END) AS null_market_share,
       ROUND(AVG(COALESCE(large_ms, 0)), 3)             AS avg_share_null_as_0,
       ROUND(AVG(fare), 2)                              AS avg_fare
FROM fares
GROUP BY record_status
ORDER BY records DESC;

-- Q04: [Functions: CASE WHEN, ROUND, arithmetic] Fare per mile by distance band (clean rows only)
SELECT CASE
         WHEN nsmiles < 500  THEN '1 Short (<500)'
         WHEN nsmiles < 1000 THEN '2 Medium (500-1000)'
         WHEN nsmiles < 1500 THEN '3 Long (1000-1500)'
         ELSE                     '4 Very long (>1500)'
       END                                    AS distance_band,
       COUNT(*)                               AS records,
       ROUND(AVG(fare), 2)                    AS avg_fare,
       ROUND(AVG(fare * 1.0 / nsmiles), 3)    AS avg_fare_per_mile
FROM fares
WHERE carrier_lg IS NOT NULL AND passengers > 0
GROUP BY distance_band
ORDER BY distance_band;

-- Q05: [Aggregations: COUNT, SUM, AVG, MIN, MAX] Market size and fare level by year
SELECT year,
       COUNT(*)                         AS route_quarters,
       COUNT(DISTINCT route_id)         AS distinct_routes,
       SUM(passengers)                  AS total_daily_passengers,
       ROUND(AVG(fare), 2)              AS avg_fare,
       ROUND(MIN(fare), 2)              AS min_fare,
       ROUND(MAX(fare), 2)              AS max_fare,
       ROUND(SUM(fare * passengers) / SUM(passengers), 2) AS passenger_weighted_fare
FROM fares
WHERE passengers > 0
GROUP BY year
ORDER BY year;

-- Q06: [GROUP BY + HAVING] Carriers that lead at least 400 route-quarters, with their average fare and share
SELECT carrier_lg,
       COUNT(*)                     AS routes_led,
       ROUND(AVG(fare), 2)          AS avg_fare,
       ROUND(AVG(nsmiles), 0)       AS avg_miles,
       ROUND(AVG(large_ms) * 100, 1) AS avg_share_pct
FROM fares
WHERE carrier_lg IS NOT NULL AND passengers > 0
GROUP BY carrier_lg
HAVING COUNT(*) >= 400
ORDER BY avg_fare DESC;

-- Q07: [INNER JOIN] Average fare by the business model of the largest carrier
SELECT c.business_model,
       COUNT(*)                     AS route_quarters,
       ROUND(AVG(f.fare), 2)        AS avg_fare,
       ROUND(AVG(f.nsmiles), 0)     AS avg_miles,
       ROUND(AVG(f.fare * 1.0 / f.nsmiles), 3) AS fare_per_mile
FROM fares f
INNER JOIN carriers c ON c.carrier_code = f.carrier_lg
WHERE f.passengers > 0
GROUP BY c.business_model
ORDER BY avg_fare DESC;

-- Q08: [LEFT JOIN] Every carrier in the lookup, including any that never lead or undercut a route
SELECT c.carrier_code, c.carrier_name, c.business_model,
       COALESCE(lg.routes_led, 0)        AS routes_as_largest,
       COALESCE(lo.routes_cheapest, 0)   AS routes_as_lowest_fare,
       ROUND(lo.avg_fare_low, 2)         AS avg_fare_when_lowest
FROM carriers c
LEFT JOIN (SELECT carrier_lg, COUNT(*) AS routes_led
           FROM fares GROUP BY carrier_lg) lg  ON lg.carrier_lg  = c.carrier_code
LEFT JOIN (SELECT carrier_low, COUNT(*) AS routes_cheapest, AVG(fare_low) AS avg_fare_low
           FROM fares GROUP BY carrier_low) lo ON lo.carrier_low = c.carrier_code
ORDER BY routes_as_largest DESC;

-- Q09: [Business link 1] Legacy premium over Southwest by distance band (answers the key question)
WITH banded AS (
  SELECT CASE WHEN nsmiles < 500  THEN '1 <500'
              WHEN nsmiles < 1000 THEN '2 500-1000'
              WHEN nsmiles < 1500 THEN '3 1000-1500'
              ELSE '4 >1500' END AS distance_band,
         carrier_lg, fare
  FROM fares
  WHERE passengers > 0 AND carrier_lg IN ('WN', 'AA', 'UA', 'DL')
)
SELECT distance_band,
       ROUND(AVG(CASE WHEN carrier_lg = 'WN' THEN fare END), 2) AS wn_fare,
       ROUND(AVG(CASE WHEN carrier_lg = 'AA' THEN fare END) - AVG(CASE WHEN carrier_lg = 'WN' THEN fare END), 2) AS aa_premium,
       ROUND(AVG(CASE WHEN carrier_lg = 'UA' THEN fare END) - AVG(CASE WHEN carrier_lg = 'WN' THEN fare END), 2) AS ua_premium,
       ROUND(AVG(CASE WHEN carrier_lg = 'DL' THEN fare END) - AVG(CASE WHEN carrier_lg = 'WN' THEN fare END), 2) AS dl_premium,
       COUNT(*) AS records
FROM banded
GROUP BY distance_band
ORDER BY distance_band;

-- Q10: [Business link 2] Does market concentration raise fares within each distance band?
SELECT CASE WHEN nsmiles < 1000 THEN '1 Under 1,000 mi' ELSE '2 1,000 mi and over' END AS haul,
       CASE WHEN large_ms < 0.5 THEN '1 Competitive (<50%)'
            WHEN large_ms < 0.8 THEN '2 Concentrated (50-80%)'
            ELSE '3 Dominated (>=80%)' END                    AS concentration,
       COUNT(*)                                               AS records,
       ROUND(AVG(fare), 2)                                    AS avg_fare,
       ROUND(AVG(nsmiles), 0)                                 AS avg_miles,
       ROUND(100.0 * SUM(CASE WHEN carrier_lg = 'WN' THEN 1 ELSE 0 END) / COUNT(*), 1) AS pct_led_by_wn
FROM fares
WHERE carrier_lg IS NOT NULL AND passengers > 0
GROUP BY haul, concentration
ORDER BY haul, concentration;

-- Q11: [Subquery / CTE] Seasonal index: each quarter's average fare against the overall average
WITH overall AS (SELECT AVG(fare) AS avg_all FROM fares WHERE passengers > 0)
SELECT quarter,
       COUNT(*)                                        AS records,
       ROUND(AVG(fare), 2)                             AS avg_fare,
       ROUND(AVG(fare) - (SELECT avg_all FROM overall), 2) AS diff_vs_overall,
       ROUND(100.0 * AVG(fare) / (SELECT avg_all FROM overall), 1) AS seasonal_index
FROM fares
WHERE passengers > 0
GROUP BY quarter
ORDER BY quarter;

-- Q12: [Multi-table INNER JOIN + text functions SUBSTR, INSTR, TRIM] Top 10 origin cities by daily fare revenue (fare x passengers), 2023
SELECT a.city_name,
       TRIM(SUBSTR(a.city_name, INSTR(a.city_name, ',') + 1, 3)) AS state,
       COUNT(DISTINCT f.route_id)                 AS routes,
       SUM(f.passengers)                          AS daily_passengers,
       ROUND(SUM(f.fare * f.passengers) / 4, 0)   AS avg_daily_revenue_usd,
       ROUND(SUM(f.fare * f.passengers) / SUM(f.passengers), 2) AS weighted_avg_fare
FROM fares f
INNER JOIN routes r   ON r.route_id = f.route_id
INNER JOIN airports a ON a.airport_code = r.airport_1
WHERE f.year = 2023 AND f.passengers > 0
GROUP BY a.city_name
ORDER BY avg_daily_revenue_usd DESC
LIMIT 10;

-- Q13: [Window function] Most expensive busy route for each major carrier (RANK over partition)
WITH ranked AS (
  SELECT f.carrier_lg, f.route_id, a1.city_name AS origin, a2.city_name AS destination,
         ROUND(AVG(f.fare), 2) AS avg_fare, ROUND(AVG(f.passengers), 0) AS avg_pax,
         RANK() OVER (PARTITION BY f.carrier_lg ORDER BY AVG(f.fare) DESC) AS rnk
  FROM fares f
  JOIN routes r    ON r.route_id = f.route_id
  JOIN airports a1 ON a1.airport_code = r.airport_1
  JOIN airports a2 ON a2.airport_code = r.airport_2
  WHERE f.carrier_lg IN ('WN', 'AA', 'UA', 'DL', 'B6')
  GROUP BY f.carrier_lg, f.route_id
  HAVING AVG(f.passengers) >= 200
)
SELECT carrier_lg, route_id, origin, destination, avg_fare, avg_pax
FROM ranked
WHERE rnk = 1
ORDER BY avg_fare DESC;

-- Q14: [Python link] Quarterly fare trend by business model, exported to CSV and charted in Python
SELECT f.year || '-Q' || f.quarter      AS period,
       c.business_model,
       ROUND(AVG(f.fare), 2)             AS avg_fare,
       COUNT(*)                          AS records
FROM fares f
JOIN carriers c ON c.carrier_code = f.carrier_lg
WHERE f.passengers > 0
GROUP BY period, c.business_model
ORDER BY period, c.business_model;
