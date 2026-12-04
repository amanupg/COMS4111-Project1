-- COMS W4111 Project 2: additions to the Project 1, Part 3 schema.
-- Aman Upganlawar (au2327) and Grace Bokyung Chun (gbc2115)
--
-- ADDITIVE ONLY: no DROP, TRUNCATE or DELETE of Part 3 data, because the live
-- web app and the Part 3 grading use this same database.
-- Test locally:  scripts/p2_db.sh reset && scripts/p2_db.sh apply

-- ---------------------------------------------------------------------------
-- 1. TEXT: Restaurant.Description (paragraph of text) + tsvector column + GIN index
--    (Grace: ALTER TABLE, generated/maintained tsvector column, CREATE INDEX ... USING GIN)
-- ---------------------------------------------------------------------------


-- ---------------------------------------------------------------------------
-- 2. ARRAY: Restaurant.Peak_hours TIME[]  (start times of one-hour peak windows, e.g.
--    '{12:00,13:00,19:00,20:00,21:00}'; each must be on the hour and inside the
--    restaurant's opening hours; overnight restaurants may include 00:00, 01:00, ...)
--    (Grace: ALTER TABLE ... ADD Peak_hours TIME[]; queries match a booking with
--     date_trunc('hour', Res_Time) = ANY(Peak_hours), since bookings are not always on the hour)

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
