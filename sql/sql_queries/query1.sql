-- IS NULL

SELECT
    COUNT(*) FILTER (WHERE markdown1 IS NULL) AS md1_null,
    COUNT(*) FILTER (WHERE markdown2 IS NULL) AS md2_null,
    COUNT(*) FILTER (WHERE markdown3 IS NULL) AS md3_null,
    COUNT(*) FILTER (WHERE markdown4 IS NULL) AS md4_null,
    COUNT(*) FILTER (WHERE markdown5 IS NULL) AS md5_null,
    COUNT(*) FILTER (WHERE cpi IS NULL) AS cpi_null,
    COUNT(*) FILTER (WHERE unemployment IS NULL) AS unemployment_null
FROM raw.features;

-- 8190 rows = 45 stores * 182 weeks. This table is 39 weeks longer than the sales table; it also includes test data (up to mid-2013)
-- 585 NULL rows in CPI and unemployment: 45 stores * 13 weeks. These NULL rows may be rows in the test data.
-- 4-5 thousand NULL rows in MarkDown: MarkDown data was completely absent before November 2011, and is incomplete in some stores afterward.


