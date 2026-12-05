# COMS W4111 Project 2 README: Table Finder (restaurant reservations)

## 1. Team
* Aman Upganlawar (au2327)
* Grace Bokyung Chun (gbc2115)

We worked together again and expanded our Project 1, Part 3 database. The TA mentor is the same as for Project 1 (Daniel Igoshin).

## 2. Database account
Our database is in the PostgreSQL account **au2327** (database `proj1part2`) on the class server. It is the same database as Project 1, with the Project 2 additions applied on top of it. Nothing from Part 3 was removed or changed: all 7 original tables and all their data are still there.

## 3. What we added (3 of the 4 items)
We added a **text attribute with full-text search**, an **array attribute**, and a **trigger**. All three are new columns on the existing `Restaurant` table or on top of the existing review table, so they fit directly into the reservation app.

### 3.1 Text attribute: `Restaurant.Description` (full-text search)
**What and why.** Each restaurant now has a `Description`: a short paragraph (three or more sentences) about the food, atmosphere and who it suits. The Project 1 schema only had short strings (name, cuisine). A diner usually searches by what they want ("late-night pizza", "quiet brunch"), not by an exact cuisine label, so searching free text fits the product. We also added a generated `Search_Vector` column (a `tsvector` built from the description) and a GIN index on it, so searches use the index instead of scanning every description.

```sql
ALTER TABLE Restaurant
    ADD COLUMN IF NOT EXISTS Description TEXT,
    ADD COLUMN IF NOT EXISTS Search_Vector TSVECTOR
        GENERATED ALWAYS AS (to_tsvector('english', COALESCE(Description, ''))) STORED;

CREATE INDEX IF NOT EXISTS idx_restaurant_search_vector_gin
    ON Restaurant USING GIN (Search_Vector);
```

All 50 restaurants have a description.

### 3.2 Array attribute: `Restaurant.Peak_Hours TIME[]`
**What and why.** `Peak_Hours` holds the busiest times of day for a restaurant as an array of start times, for example `{12:00,13:00,19:00,20:00,21:00}`. Each element is the start of a one-hour peak window, on the hour, and falls inside the restaurant's opening hours (overnight restaurants can include times such as `00:00`). We chose an array instead of a separate table because the set is small, has no attributes of its own, and is always read together; a separate table would add a join for no benefit. Arrays also let us compare a booking time against the whole set with `= ANY(...)`.

```sql
ALTER TABLE Restaurant ADD COLUMN IF NOT EXISTS Peak_Hours TIME[];
```

All 50 restaurants have a value.

### 3.3 Trigger: keep `Review_count` and `Avg_rating` up to date
**What and why.** Two new columns on `Restaurant`, `Review_count` and `Avg_rating`, store the number of reviews and the average rating (2 decimals; NULL when a restaurant has no reviews). A trigger on `Writes_and_Receives_Review` recalculates them automatically whenever a review is inserted, updated or deleted. Our app currently calculates the average on every search; storing it on the restaurant row avoids aggregating over all reviews for every search and keeps the numbers correct no matter how a review is written (the app, a script, or direct SQL). When an update moves a review to a different restaurant, both restaurants are recalculated. On delete the trigger uses the old row.

```sql
ALTER TABLE Restaurant
    ADD COLUMN IF NOT EXISTS Review_count INTEGER NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS Avg_rating NUMERIC(3,2);

CREATE OR REPLACE FUNCTION update_restaurant_review_stats()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP IN ('INSERT', 'UPDATE') THEN
        UPDATE Restaurant R
        SET Review_count = stats.cnt,
            Avg_rating   = stats.avg_r
        FROM (
            SELECT COUNT(*)::INTEGER AS cnt,
                   ROUND(AVG(Rating), 2)::NUMERIC(3,2) AS avg_r
            FROM Writes_and_Receives_Review
            WHERE Restaurant_ID = NEW.Restaurant_ID
        ) AS stats
        WHERE R.Restaurant_ID = NEW.Restaurant_ID;
    END IF;

    IF TG_OP = 'DELETE'
       OR (TG_OP = 'UPDATE' AND OLD.Restaurant_ID IS DISTINCT FROM NEW.Restaurant_ID) THEN
        UPDATE Restaurant R
        SET Review_count = stats.cnt,
            Avg_rating   = stats.avg_r
        FROM (
            SELECT COUNT(*)::INTEGER AS cnt,
                   ROUND(AVG(Rating), 2)::NUMERIC(3,2) AS avg_r
            FROM Writes_and_Receives_Review
            WHERE Restaurant_ID = OLD.Restaurant_ID
        ) AS stats
        WHERE R.Restaurant_ID = OLD.Restaurant_ID;
    END IF;

    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_update_restaurant_review_stats
AFTER INSERT OR UPDATE OR DELETE ON Writes_and_Receives_Review
FOR EACH ROW
EXECUTE FUNCTION update_restaurant_review_stats();

-- one-time backfill so the new columns are correct for the existing reviews
UPDATE Restaurant R
SET Review_count = stats.cnt,
    Avg_rating   = stats.avg_r
FROM (
    SELECT r2.Restaurant_ID,
           COUNT(w.Rating)::INTEGER AS cnt,
           ROUND(AVG(w.Rating), 2)::NUMERIC(3,2) AS avg_r
    FROM Restaurant r2
    LEFT JOIN Writes_and_Receives_Review w ON w.Restaurant_ID = r2.Restaurant_ID
    GROUP BY r2.Restaurant_ID
) AS stats
WHERE R.Restaurant_ID = stats.Restaurant_ID;
```

All 50 restaurants have values (restaurants with no reviews have count 0 and a NULL average).

## 4. Trigger example
Restaurant 103 (Chelsea Market Eats) currently has one review (a 5) from user 3. User 2 (Marcus Chen) has not reviewed it.

Step 1, state before:
```sql
SELECT Restaurant_ID, Name, Review_count, Avg_rating FROM Restaurant WHERE Restaurant_ID = 103;
```
Result: `103 | Chelsea Market Eats | 1 | 5.00`

Step 2, the event (an INSERT into `Writes_and_Receives_Review`):
```sql
INSERT INTO Writes_and_Receives_Review (Review_ID, User_ID, Restaurant_ID, Review_Date, Rating, Rating_text)
VALUES (9001, 2, 103, '2026-12-05', 3, 'Good food but very crowded at lunch.');
```

Step 3, state after (same query as step 1):
Result: `103 | Chelsea Market Eats | 2 | 4.00`

**What the trigger did.** The insert fired `trg_update_restaurant_review_stats`, which ran `update_restaurant_review_stats()`. The function recounted the reviews of restaurant 103 (now 2: ratings 5 and 3) and updated exactly one row, the `Restaurant` row with ID 103: `Review_count` 1 to 2 and `Avg_rating` 5.00 to 4.00 (the average of 5 and 3). No other table or row changed besides the inserted review itself.

Step 4, undo (a DELETE also fires the trigger, which sets the row back):
```sql
DELETE FROM Writes_and_Receives_Review WHERE Review_ID = 9001 AND User_ID = 2 AND Restaurant_ID = 103;
```
Result: restaurant 103 is back to `1 | 5.00`.

## 5. Queries
**Query 1: full-text search on the description, shown with the stored review stats.**
Finds restaurants whose description mentions pizza or pasta, ranked by how well the description matches, then by average rating, then by name. It uses the text search vector (`Description`/`Search_Vector`) and the trigger-maintained `Review_count` and `Avg_rating`.
```sql
SELECT R.Restaurant_ID, R.Name, R.Cuisine, R.Review_count, R.Avg_rating,
       ROUND(ts_rank(R.Search_Vector, q)::numeric, 3) AS relevance
FROM Restaurant R, to_tsquery('english', 'pizza | pasta') AS q
WHERE R.Search_Vector @@ q
ORDER BY relevance DESC, R.Avg_rating DESC NULLS LAST, R.Name
LIMIT 10;
```

**Query 2: bookings made during a restaurant's peak hours.**
For every restaurant (with at least one active peak-hour booking), counts the active (non-cancelled) reservations whose start time falls inside one of the restaurant's peak windows, by comparing the hour of the booking with the elements of the `Peak_Hours` array. It also shows the first peak start (`Peak_Hours[1]`) and the stored review stats, so we can see whether the most in-demand restaurants are also well rated.
```sql
SELECT R.Restaurant_ID, R.Name, R.Peak_Hours[1] AS first_peak_start,
       COUNT(*) AS peak_bookings, R.Review_count, R.Avg_rating
FROM Reservation V
JOIN Restaurant R ON R.Restaurant_ID = V.Restaurant_ID
WHERE V.Status <> 'cancelled'
  AND date_trunc('hour', V.Res_Time) = ANY (R.Peak_Hours)
GROUP BY R.Restaurant_ID, R.Name, R.Peak_Hours, R.Review_count, R.Avg_rating
ORDER BY peak_bookings DESC, R.Name
LIMIT 10;
```
