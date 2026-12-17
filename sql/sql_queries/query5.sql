-- intra-period and inter-period gaps

WITH s AS
(
    SELECT store, dept, MIN(date) AS first, MAX(date) AS last, COUNT(*) AS n
    FROM raw.train
    GROUP BY store, dept
)
SELECT
    COUNT(*) FILTER (WHERE n = 143) AS complete_series,
    COUNT(*) FILTER (WHERE n < 52) AS series_which_shorter_a_year,
    SUM((last - first) / 7 + 1 - n) AS intra_period_gaps,
    SUM(143 - ((last - first) / 7 + 1)) AS inter_period_gaps
FROM s;


-- Normally, there should be 143 weeks of sales data for each series.
-- Count of series with 143-weeks sales data: 2660.
-- Count of series with sales data shorter than one year: 340.
-- Count of series with data between 52 weeks (one year) and 143 weeks: 331.
-- In other words, while some of series have complete data, others missing data points.
-- Intra-period: These are the gaps between the dates when a series made its first and last sale. There are 27.667 intra-period gaps.
-- Inter-period: These are the gaps that occur outside the dates when a series made its first and last sales. They are natural gaps.
-- A serial cannot sell before it opens or sell after it closes. There are 27.096 inter-period gaps.

-- 27667 + 27096 = 54763. There are exactly as many gaps as the number of missing data points. Must take into account the gaps within the period (intra-period).

-- Intra-period gaps will be considered as zero sales. In other words, it is assumed that weeks with no sales are not recorded at all, instead of being recorded as zero.
-- This is a assumption, not definitive information.

-- Inter-period gaps will be treated as NULL. The department wasn't exist during those weeks; if we write it as zero, the model will think it's "a department that couldn't make any sales"
-- These rows will not be included in the training or evaluation.

-- Markdown: NULL values will be treated as 0 and asked "Is there a markdown?" the flag will be added. This flag will help to distinguish it from before November 2011.
-- CPI and Unemployment: There is no need to adjustment.
-- There are 340 series in less than a year. There series will be retained, but a backup rule will be established for the baseline.
-- If it's not the same week as last year, use the average of the last 4 weeks.