DROP TABLE IF EXISTS features.sales_features;

CREATE TABLE features.sales_features AS
SELECT
    store,
    dept,
    date,

    -- target and observation columns
    target,
    weekly_sales,
    in_series,
    is_filled_zero,

    -- delays (at least 4 weeks ago)
    LAG(target, 4) OVER w AS lag_4,
    LAG(target, 5) OVER w AS lag_5,
    LAG(target, 8) OVER w AS lag_8,
    LAG(target, 13) OVER w AS lag_13,
    LAG(target, 52) OVER w AS lag_52,

    -- floating averages (window ends 4 weeks ago)
    AVG(target) OVER (w ROWS BETWEEN 7 PRECEDING AND 4 PRECEDING) AS roll_mean_4,
    AVG(target) OVER (w ROWS BETWEEN 11 PRECEDING AND 4 PRECEDING) AS roll_mean_8,
    AVG(target) OVER (w ROWS BETWEEN 16 PRECEDING AND 4 PRECEDING) AS roll_mean_13,

    -- calendar
    EXTRACT(WEEK FROM date)::int AS week_of_year,
    EXTRACT(MONTH FROM date)::int AS month,
    EXTRACT(YEAR FROM date)::int AS year,

    -- holidays (weeks in data)
    is_holiday,
    (date IN ('2010-02-12', '2011-02-11', '2012-02-10')) AS is_super_bowl,
    (date IN ('2010-09-10', '2011-09-09', '2012-09-07')) AS is_labor_day,
    (date IN ('2010-11-26', '2011-11-25')) AS is_thanksgiving,
    (date IN ('2010-12-31', '2011-12-30')) AS is_christmas,

    -- store
    store_type,
    store_size,

    -- markdown
    markdown_total,
    has_markdown_data,

    -- macroeconomic variables (4 weeks delayed)
    LAG(temperature, 4) OVER w AS temperature_lag_4,
    LAG(fuel_price, 4) OVER w AS fuel_price_lag_4,
    LAG(cpi, 4) OVER w AS cpi_lag_4,
    LAG(unemployment, 4) OVER w AS unemployment_lag_4

FROM staging.sales_weekly
WINDOW w AS (PARTITION BY store, dept ORDER BY date);

ALTER TABLE features.sales_features ADD PRIMARY KEY (store, dept, date);

