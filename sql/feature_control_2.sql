SELECT
    COUNT(*) AS error_lag4
FROM features.sales_features a
JOIN staging.sales_weekly b
    ON b.store = a.store AND b.dept = a.dept AND b.date = a.date - 28
WHERE a.lag_4 IS DISTINCT FROM b.target;

