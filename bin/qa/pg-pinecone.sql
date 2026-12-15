-- Run as a superuser in a fresh scratch database. No API key is needed.
\set ON_ERROR_STOP on
CREATE EXTENSION vector;
CREATE EXTENSION pg_pinecone;
SELECT * FROM pinecone.worker_version();
SELECT * FROM pinecone.doctor(remote => false);

CREATE TABLE pinecone_items (id bigint PRIMARY KEY, tenant text, embedding vector(3));
INSERT INTO pinecone_items VALUES
    (1, 'a', '[1,0,0]'), (2, 'b', '[0,0,0]'), (3, 'a', '[3,0,0]');
CREATE INDEX pinecone_items_idx ON pinecone_items USING pinecone (embedding vector_l2_ops, tenant)
    WITH (mode = 'local');
SET enable_seqscan = off;

-- Check both the index plan and the answer, including the text filter.
CREATE FUNCTION pg_temp.check_nearest(expected bigint) RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    plan json;
    actual bigint;
    query constant text := $q$SELECT id FROM pinecone_items WHERE tenant = 'a'
                              ORDER BY embedding <-> '[0,0,0]' LIMIT 1$q$;
BEGIN
    EXECUTE 'EXPLAIN (FORMAT JSON, COSTS OFF) ' || query INTO plan;
    IF NOT jsonb_path_exists(plan::jsonb, '$.**."Index Name" ? (@ == "pinecone_items_idx")') THEN
        RAISE EXCEPTION 'Missing native index scan in %', plan;
    END IF;
    EXECUTE query INTO actual;
    IF actual IS DISTINCT FROM expected THEN
        RAISE EXCEPTION 'Expected nearest row %, got %', expected, actual;
    END IF;
END
$$;
SELECT pg_temp.check_nearest(1);

-- Force the clustered path on a small fixture to exercise heap fetches.
DROP INDEX pinecone_items_idx;
INSERT INTO pinecone_items
SELECT i, 'a', ARRAY[i, i % 7, i % 11]::vector FROM generate_series(4, 200) i;
CREATE INDEX pinecone_items_idx ON pinecone_items USING pinecone (embedding vector_l2_ops, tenant)
    WITH (mode = 'local', small_n_threshold = 1, n_lists = 1, seed = 7);
SELECT pg_temp.check_nearest(1);
INSERT INTO pinecone_items VALUES (201, 'a', '[0.5,0,0]');
SELECT pg_temp.check_nearest(201);
DELETE FROM pinecone_items WHERE id IN (1, 201);
VACUUM (ANALYZE) pinecone_items;
SELECT pg_temp.check_nearest(3);
REINDEX INDEX pinecone_items_idx;
SELECT pg_temp.check_nearest(3);
RESET enable_seqscan;
DROP TABLE pinecone_items;

-- PG19 only allows standard strings. Exercise the same metadata filter
-- with legacy strings on older servers and with standard strings on PG19.
CREATE TABLE pinecone_labels (id bigint PRIMARY KEY, embedding vector(3), label text);
INSERT INTO pinecone_labels VALUES (1, '[1,0,0]', 'books'), (2, '[0,1,0]', 'books' || chr(92));
SELECT pinecone.track('pinecone_labels', metadata_columns => ARRAY['label']);
DO $$
DECLARE
    results text[];
BEGIN
    IF current_setting('server_version_num')::int < 190000 THEN
        SET LOCAL standard_conforming_strings = off;
    END IF;
    SELECT array_agg(id) INTO results
    FROM pinecone.topk('pinecone_labels', ARRAY[1,0,0]::real[], 2,
        jsonb_build_object('label', jsonb_build_object('$eq', 'books' || chr(92))));
    IF results IS DISTINCT FROM ARRAY['2'] THEN
        RAISE EXCEPTION 'Expected only row 2, got %', results;
    END IF;
END
$$;
DROP TABLE pinecone_labels;
DROP EXTENSION pg_pinecone;
DROP EXTENSION vector;
