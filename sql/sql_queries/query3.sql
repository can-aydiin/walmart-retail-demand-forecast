-- Count Check

SELECT
    MIN(date) AS first_week,
    MAX(date) AS last_week,
    COUNT DISTINCT store AS store_count,
    COUNT DISTINCT dept AS department_count,
    COUNT DISTINCT store, dept AS serial_count,
    COUNT(*) FILTER (WHERE weekly_sales < 0) AS negative_sales,
    COUNT(*) FILTER (WHERE weekly_sales = 0) AS zero_sales,
    COUNT(*) FILTER (WHERE isholiday) AS holiday_rows
FROM raw.train;

-- There are 143 weeks between 2010-02-05 and 2012-10-26. The number of weeks is correct.
-- With a serial number of 3331 and 143 weeks, there should have been 476.333 rows. There are 421.570 rows. There are 54.763 rows missing.
-- There are 1285 negative sales, probably returned sales. About 3% of the total.
-- There are 29.661 days of holiday. This corresponds to 10 holiday weeks. (3 Super Bowls, 3 Labor Day, 2 Thanksgiving, 2 Christmas)
 