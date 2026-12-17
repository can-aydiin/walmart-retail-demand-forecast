SELECT
    COUNT(*) AS total,
    COUNT(*) FILTER (WHERE lag_4 IS NOT NULL) AS lag4_filled,
    COUNT(*) FILTER (WHERE lag_52 IS NOT NULL) AS lag52_filled,
    COUNT(*) FILTER (WHERE is_super_bowl OR is_labor_day OR is_thanksgiving OR is_christmas) AS holiday_rows
FROM features.sales_features;

