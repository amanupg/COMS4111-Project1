# Project 2 checklist (due Mon Dec 7, 5 p.m. ET, Gradescope, one README file, once per team)

Plan (decided): TEXT = Restaurant.Description + tsvector + GIN index;
ARRAY = Restaurant.Peak_hours TIME[] (start of each one-hour peak window, on the hour); TRIGGER = reviews insert/update/delete keep
Restaurant.Review_count and Restaurant.Avg_rating current.
README must justify the trigger honestly: the app already computes AVG live, so the cached
columns are a denormalization for speed (no per-search aggregate over all reviews), kept
correct automatically no matter how a review is written.

## Who does what
- Grace: data (50 Descriptions, 50 Peak_hours arrays of on-the-hour times inside each restaurant's opening hours) + SQL schema edits for description and peak hour. 
- Aman: the SQL for the trigger in `db/project2.sql`.
- Both: the 2 queries, README sections, final submit + Add Group Member.
- Claude: local copy (`scripts/p2_db.sh`), reviews/tests what you write, class-DB apply script, README check.

## Local workflow
    scripts/p2_db.sh reset      # fresh copy of Part 3 data in db "proj2"
    scripts/p2_db.sh apply      # run db/project2.sql (stops at first error)
    scripts/p2_db.sh psql       # try queries by hand

## Requirement checks (all must hold on the class DB before submitting)
1. Every new column has a value for EVERY row (0 NULLs):
   `SELECT COUNT(*) FROM Restaurant WHERE Description IS NULL OR Peak_hours IS NULL OR Review_count IS NULL;` -> 0
   (Avg_rating may be NULL only for restaurants with no reviews: say so in the README, or use 0.)
2. Cached values equal the real ones:
   `SELECT COUNT(*) FROM Restaurant R WHERE Review_count <> (SELECT COUNT(*) FROM Writes_and_Receives_Review W WHERE W.Restaurant_ID=R.Restaurant_ID);` -> 0
   (same check for Avg_rating, rounded the same way). The new columns are not a "new table", so the
   10-row rule applies to attributes: every row filled.
3. Text column holds paragraph-style text (not names/ids); at least one query uses `@@` / `to_tsquery` or similar.
4. At least one query accesses array elements (`[i]`, `unnest`, `@>`, `ANY`).
5. Every new attribute appears (Description, Peak_hours, Review_count, Avg_rating) in at least one of the 2 queries.
6. Trigger README example is reproducible exactly: name the restaurant id, its Review_count/Avg_rating BEFORE,
   the exact INSERT (use ids that do not collide), and the Restaurant row AFTER. Say how to undo (DELETE fires the trigger too).
7. Nothing from Part 3 removed; the live site still works (`/db-check`, `/restaurants`).

## README must contain (assignment items 1-6)
names + UNIs (Aman au2327, Grace gbc2115; same team, same mentor Daniel Igoshin); DB account au2327;
rationale for each of the 3 items; the CREATE/ALTER/FUNCTION/TRIGGER SQL; trigger explanation + reproducible
example; 2 queries with a sentence each. Submit as a single uncompressed .txt/.md/.pdf.
