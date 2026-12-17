SELECT
    COUNT(*) AS total,
    COUNT(*) FILTER (WHERE in_series) AS intra_period,
    COUNT(*) FILTER (WHERE is_filled_zero) AS filled_zero,
    COUNT(*) FILTER (WHERE weekly_sales IS NULL) AS inter_period_null,
    COUNT(*) FILTER (WHERE weekly_sales_raw < 0) AS negative,
    COUNT(*) FILTER (WHERE is_holiday IS NULL) AS missing_holiday_info,
    COUNT(*) FILTER (WHERE store_type IS NULL) AS missing_store_info,
    COUNT(*) FILTER (WHERE target < 0) AS negative_target
FROM staging.sales_weekly;  