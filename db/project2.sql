-- COMS W4111 Project 2: additions to the Project 1, Part 3 schema.
-- Aman Upganlawar (au2327) and Grace Bokyung Chun (gbc2115)
--
-- ADDITIVE ONLY: no DROP, TRUNCATE or DELETE of Part 3 data, because the live
-- web app and the Part 3 grading use this same database.
-- Test locally:  scripts/p2_db.sh reset && scripts/p2_db.sh apply

-- ---------------------------------------------------------------------------
-- 1. TEXT: Restaurant.Description (paragraph of text) + tsvector column + GIN index
--    (Aman: ALTER TABLE, generated/maintained tsvector column, CREATE INDEX ... USING GIN)
-- ---------------------------------------------------------------------------


-- ---------------------------------------------------------------------------
-- 2. ARRAY: Restaurant.Peak_hours INTEGER[]  (hours 0-23 when the restaurant is busiest;
--    must lie inside its opening hours; overnight restaurants may include 0,1,...)
--    (Aman: ALTER TABLE ... ADD Peak_hours INTEGER[] + a CHECK that every value is 0..23)
-- ---------------------------------------------------------------------------


-- ---------------------------------------------------------------------------
-- 3. TRIGGER: keep Restaurant.Review_count and Restaurant.Avg_rating up to date
--    (Aman: ALTER TABLE Restaurant ADD Review_count / Avg_rating; backfill them once from
--     the existing reviews with one UPDATE; PL/pgSQL function; CREATE TRIGGER AFTER
--     INSERT OR UPDATE OR DELETE ON Writes_and_Receives_Review. Remember UPDATE can move
--     a review to another restaurant and DELETE has no NEW row.)
-- ---------------------------------------------------------------------------


-- ---------------------------------------------------------------------------
-- DATA  (Grace: Description and Peak_hours for all 50 restaurants.
--        Review_count / Avg_rating are computed, not typed: backfill + trigger)
-- ---------------------------------------------------------------------------
