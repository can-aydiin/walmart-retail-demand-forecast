-- Are NULL values included in the sales period?

SELECT
    COUNT(*) AS rows,
    COUNT(*) FILTER (WHERE cpi IS NULL) AS cpi_null,
    COUNT(*) FILTER (WHERE unemployment IS NULL) AS unemployment_null,
    COUNT(*) FILTER (WHERE markdown1 IS NULL AND date >= '2011-11-11') AS md1_null_after_nov2011
FROM raw.features
WHERE date <= '2012-10-26';

-- Are the NULL values in CPI, unemployment, and MarkDown on the dates we will use in model, or on the 2013 weeks we will not use?
-- There are 6435 rows during the sales period (143 weeks * 45 stores). There are no missing rows in the date ranges we will be using.
-- There is no gap in CPI and unemployment during the sales period. All of those 585 spaces are in the weeks of 2013 that won't be used in the model.
-- There is no need to touch these columns.

