DROP TABLE IF EXISTS staging.sales_weekly;

CREATE TABLE staging.sales_weekly AS
WITH weeks AS (
    -- 1. all weeks in data
    SELECT gs::date AS date
    FROM generate_series(
        (SELECT MIN(date) FROM raw.train)::timestamp,
        (SELECT MAX(date) FROM raw.train)::timestamp,
        INTERVAL '7 days'
    ) AS gs
),
series AS (
    -- 2. first and last weeks of every store-dept series
    SELECT store, dept, MIN(date) AS first_date, MAX(date) AS last_date
    FROM raw.train
    GROUP BY store, dept
),
grid AS (
    -- 3. full grid: every serial x every week
    SELECT s.store, s.dept, w.date,
           (w.date BETWEEN s.first_date AND s.last_date) AS in_series
    FROM series s
    CROSS JOIN weeks w
)
SELECT
    g.store,
    g.dept,
    g.date,

    -- sales columns
    t.weekly_sales AS weekly_sales_raw,
    CASE WHEN g.in_series THEN COALESCE(t.weekly_sales, 0) END AS weekly_sales,
    CASE WHEN g.in_series THEN GREATEST(COALESCE(t.weekly_sales, 0), 0) END AS target,
    g.in_series,
    (g.in_series AND t.weekly_sales IS NULL) AS is_filled_zero,

    -- holiday and store information
    f.isholiday AS is_holiday,
    st.type AS store_type,
    st.size AS store_size,

    -- markdowns
    COALESCE(f.markdown1, 0) AS markdown1,
    COALESCE(f.markdown2, 0) AS markdown2,
    COALESCE(f.markdown3, 0) AS markdown3,
    COALESCE(f.markdown4, 0) AS markdown4,
    COALESCE(f.markdown5, 0) AS markdown5,
    COALESCE(f.markdown1, 0) + COALESCE(f.markdown2, 0) + COALESCE(f.markdown3, 0)
      + COALESCE(f.markdown4, 0) + COALESCE(f.markdown5, 0) AS markdown_total,
    (f.markdown1 IS NOT NULL OR f.markdown2 IS NOT NULL OR f.markdown3 IS NOT NULL
      OR f.markdown4 IS NOT NULL OR f.markdown5 IS NOT NULL) AS has_markdown_data,

    -- macroeconomic variables
    f.temperature,
    f.fuel_price,
    f.cpi,
    f.unemployment
FROM grid g
LEFT JOIN raw.train    t  ON t.store = g.store AND t.dept = g.dept AND t.date = g.date
LEFT JOIN raw.features f  ON f.store = g.store AND f.date = g.date
LEFT JOIN raw.stores   st ON st.store = g.store;

ALTER TABLE staging.sales_weekly ADD PRIMARY KEY (store, dept, date);