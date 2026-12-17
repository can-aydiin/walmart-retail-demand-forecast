-- Data Quality

DO $$
DECLARE
    n BIGINT;
BEGIN

    -- row count
    SELECT COUNT(*) INTO n FROM raw.train;
    IF n <> 421570 THEN RAISE EXCEPTION 'The number of rows in raw.train is unexpected: %', n; END IF;

    SELECT COUNT(*) INTO n FROM raw.stores;
    IF n <> 45 THEN RAISE EXCEPTION 'The number of rows in raw.stores is unexpected: %', n; END IF;

    SELECT COUNT(*) INTO n FROM raw.features;
    IF n <> 8190 THEN RAISE EXCEPTION 'The number of rows in raw.features is unexpected: %', n; END IF;

    -- duplicate
    SELECT COUNT(*) INTO n FROM (
        SELECT 1 FROM raw.train GROUP BY store, dept, date HAVING COUNT(*) > 1
    ) s;
    IF n > 0 THEN RAISE EXCEPTION 'raw.train: % duplicate (store, dept, date)', n; END IF;

    SELECT COUNT(*) INTO n FROM (
        SELECT 1 FROM raw.features GROUP BY store, date HAVING COUNT(*) > 1
    ) s;
    IF n > 0 THEN RAISE EXCEPTION 'raw.features: % duplicate (store, date)', n; END IF;

    SELECT COUNT(*) INTO n FROM (
        SELECT 1 FROM raw.stores GROUP BY store HAVING COUNT(*) > 1
    ) s;
    IF n > 0 THEN RAISE EXCEPTION 'raw.stores: % duplicate store', n; END IF;

    -- null
    SELECT COUNT(*) INTO n FROM raw.train
    WHERE store IS NULL OR dept IS NULL OR store IS NULL weekly_sales IS NULL;
    IF n > 0 THEN RAISE EXCEPTION 'raw.train: % of rows do not have a store in the stores table'

    -- merge
    SELECT COUNT(*) INTO n FROM raw.train t
    WHERE NOT EXISTS (SELECT 1 FROM raw.stores s WHERE s.store = t.store)
    IF n > 0 THEN RAISE EXCEPTION 'raw.train: % of rows (store, date) do not have a corresponding value in the features table', n; END IF;

    RAISE NOTICE 'All raw data checks have passed.'

END $$



