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
ALTER TABLE Restaurant
    ADD COLUMN IF NOT EXISTS Description TEXT,
    ADD COLUMN IF NOT EXISTS Search_Vector TSVECTOR
        GENERATED ALWAYS AS (to_tsvector('english', COALESCE(Description, ''))) STORED;

CREATE INDEX IF NOT EXISTS idx_restaurant_search_vector_gin
    ON Restaurant USING GIN (Search_Vector);

-- ---------------------------------------------------------------------------


-- ---------------------------------------------------------------------------
-- 2. ARRAY: Restaurant.Peak_hours TIME[]  (start times of one-hour peak windows, e.g.
--    '{12:00,13:00,19:00,20:00,21:00}'; each must be on the hour and inside the
--    restaurant's opening hours; overnight restaurants may include 00:00, 01:00, ...)
--    (Grace: ALTER TABLE ... ADD Peak_hours TIME[]; queries match a booking with
--     date_trunc('hour', Res_Time) = ANY(Peak_hours), since bookings are not always on the hour)
-- ---------------------------------------------------------------------------
ALTER TABLE Restaurant ADD COLUMN IF NOT EXISTS Peak_Hours TIME[];

-- ---------------------------------------------------------------------------


-- ---------------------------------------------------------------------------
-- 3. TRIGGER: keep Restaurant.Review_count and Restaurant.Avg_rating up to date
--    (Aman: ALTER TABLE Restaurant ADD Review_count / Avg_rating; backfill them once from
--     the existing reviews with one UPDATE; PL/pgSQL function; CREATE TRIGGER AFTER
--     INSERT OR UPDATE OR DELETE ON Writes_and_Receives_Review. Remember UPDATE can move
--     a review to another restaurant and DELETE has no NEW row.)
-- ---------------------------------------------------------------------------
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

DROP TRIGGER IF EXISTS trg_update_restaurant_review_stats ON Writes_and_Receives_Review;
CREATE TRIGGER trg_update_restaurant_review_stats
AFTER INSERT OR UPDATE OR DELETE ON Writes_and_Receives_Review
FOR EACH ROW
EXECUTE FUNCTION update_restaurant_review_stats();

-- Backfill Review_count and Avg_rating for all existing restaurants in one UPDATE
UPDATE Restaurant R
SET Review_count = stats.cnt,
    Avg_rating   = stats.avg_r
FROM (
    SELECT r2.Restaurant_ID,
           COUNT(w.Rating)::INTEGER AS cnt,
           ROUND(AVG(w.Rating), 2)::NUMERIC(3,2) AS avg_r
    FROM Restaurant r2
    LEFT JOIN Writes_and_Receives_Review w
           ON w.Restaurant_ID = r2.Restaurant_ID
    GROUP BY r2.Restaurant_ID
) AS stats
WHERE R.Restaurant_ID = stats.Restaurant_ID;


-- ---------------------------------------------------------------------------
-- DATA  (Grace: Description and Peak_hours for all 50 restaurants.
--        Review_count / Avg_rating are computed, not typed: backfill + trigger)
-- ---------------------------------------------------------------------------
-- Migration for the class database (generated from db/data.sql; safe to run again):
UPDATE Restaurant SET Peak_Hours = '{08:00:00,09:00:00,12:00:00}', Description = 'Cozy neighborhood cafe steps from the Columbia campus serving small-batch espresso drinks, flaky croissants, and toasted breakfast sandwiches. Sunlit window tables and free Wi-Fi make it a favorite daytime spot for students studying or grabbing a quick lunch. Friendly baristas and affordable combos keep mornings moving smoothly.' WHERE Restaurant_ID = 101;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,13:00:00,18:00:00,19:00:00}', Description = 'Bright Morningside Heights eatery offering cold-pressed juices, organic grain bowls, farm-fresh salads, and hearty comfort plates. Ideal for casual weekend brunch, health-conscious lunches, and relaxed neighborhood dinners. Vegetarian and gluten-friendly options are clearly marked across the menu.' WHERE Restaurant_ID = 102;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,13:00:00,18:00:00}', Description = 'Bustling indoor market counter inside Chelsea Market serving gourmet burgers, roasted rotisserie sandwiches, and seasonal sides. High-energy communal seating draws midday shoppers, office workers, and visitors exploring the High Line. Quick counter ordering makes it easy to pair with other market treats.' WHERE Restaurant_ID = 103;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,13:00:00,18:00:00,19:00:00}', Description = 'Fast-paced smokehouse and grill near Penn Station featuring slow-cooked baby back ribs, pulled pork sandwiches, mac and cheese, and house pickles. Built for speedy service before trains, concerts, or games at Madison Square Garden. Takeout boxes and hearty portions suit hungry travelers on a tight schedule.' WHERE Restaurant_ID = 104;
UPDATE Restaurant SET Peak_Hours = '{19:00:00,20:00:00,21:00:00}', Description = 'Intimate, candlelit West Village French bistro specializing in steak au poivre, duck confit, French onion soup, and an extensive Old World wine list. Exposed brick walls and closely spaced bistro tables create a romantic setting for date nights. Knowledgeable servers offer thoughtful wine pairings for every course.' WHERE Restaurant_ID = 105;
UPDATE Restaurant SET Peak_Hours = '{18:00:00,19:00:00,20:00:00}', Description = 'Refined Japanese sushi bar across from Lincoln Center offering market-fresh nigiri, delicate sashimi platters, and chef-curated omakase courses. Sleek wood counter seating and attentive pacing cater to pre-theater and post-symphony diners. Reservations are recommended during evening performance rushes.' WHERE Restaurant_ID = 106;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,19:00:00,20:00:00,21:00:00}', Description = 'Lively Soho pizzeria turning out blistered thin-crust Neapolitan and New York-style pies topped with fresh mozzarella, basil, and spicy soppressata. Open past midnight for late-night slices, casual group dinners, and downtown crowds. Whole pies and crisp salads make sharing effortless.' WHERE Restaurant_ID = 107;
UPDATE Restaurant SET Peak_Hours = '{08:00:00,12:00:00,19:00:00,22:00:00}', Description = 'Classic round-the-clock Times Square diner serving fluffy pancakes, loaded omelets, patty melts, and thick milkshakes at any hour. Retro vinyl booths and fast counter service welcome early risers, tourists, and late-night Broadway crowds. Extensive all-day menu items ensure everyone in a group finds something comforting.' WHERE Restaurant_ID = 108;
UPDATE Restaurant SET Peak_Hours = '{19:00:00,20:00:00,21:00:00}', Description = 'Warm, whitewashed East Village Greek taverna highlighting charcoal-grilled octopus, lamb souvlaki, warm pita, and whipped feta mezze. Lively evening energy and shareable platters make it great for celebratory dinners with friends. Mediterranean wines and classic Greek desserts round out the night.' WHERE Restaurant_ID = 109;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,19:00:00,20:00:00}', Description = 'Classic Financial District steakhouse known for dry-aged prime ribeye, porterhouse cuts, creamed spinach, and classic martinis. Dark wood paneling, white tablecloths, and polished service suit corporate power lunches and special-occasion dinners. Private dining options are popular for client entertaining.' WHERE Restaurant_ID = 110;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,13:00:00,19:00:00,20:00:00}', Description = 'Cozy Upper West Side noodle shop specializing in rich tonkotsu and spicy miso broths, springy handmade noodles, chashu pork, and marinated soft-boiled eggs. Compact counter and table seating offer quick, comforting meals on chilly evenings. Extra toppings like bamboo shoots, nori, and chili oil let guests customize bowls.' WHERE Restaurant_ID = 111;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,13:00:00,18:00:00,19:00:00}', Description = 'Vibrant Midtown taqueria serving street-style al pastor, carne asada, and crispy fish tacos on fresh-pressed corn tortillas with roasted salsas. Fast-casual ordering and bright seating keep lines moving smoothly during busy weekday lunches. Fresh guacamole, chips, and aguas frescas complete quick meals.' WHERE Restaurant_ID = 112;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,19:00:00,20:00:00}', Description = 'Midtown East Indian restaurant offering aromatic chicken tikka masala, lamb vindaloo, saag paneer, and blistering tandoori garlic naan. Comfortable banquettes and customizable spice levels appeal to both business lunch regulars and neighborhood families. Basmati rice, samosas, and mango lassi round out hearty plates.' WHERE Restaurant_ID = 113;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,13:00:00,18:00:00,19:00:00}', Description = 'Plant-based kitchen steps from Union Square Greenmarket crafting seasonal grain bowls, crispy cauliflower tacos, cashew-cheese flatbreads, and dairy-free desserts. Airy, plant-filled dining room geared toward sustainable, wholesome eating. Colorful smoothies and matcha drinks pair easily with daytime meals.' WHERE Restaurant_ID = 114;
UPDATE Restaurant SET Peak_Hours = '{19:00:00,20:00:00,21:00:00}', Description = 'Social Murray Hill wine and tapas bar featuring patatas bravas, garlic shrimp, jamon iberico, and pitchers of sangria. Dimly lit high-top tables encourage lingering conversations, group sharing, and lively happy-hour gatherings. Spanish sherries and churros with chocolate add a festive finish.' WHERE Restaurant_ID = 115;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,19:00:00,20:00:00}', Description = 'Polished Upper East Side French brasserie featuring brass railings, mirror-lined walls, steak frites, moules mariniere, and weekend eggs benedict brunch. A neighborhood staple for relaxed afternoon lunches and refined evening dining. Classic desserts like creme brulee and profiteroles anchor the menu.' WHERE Restaurant_ID = 116;
UPDATE Restaurant SET Peak_Hours = '{08:00:00,09:00:00,10:00:00}', Description = 'No-frills Washington Heights bagel shop kettle-boiling and baking chewy sesame, everything, and pumpernickel bagels fresh each morning. Generous scallion cream cheese schmears, lox platters, and hot drip coffee fuel early commuters. Fast counter service keeps morning lines moving briskly.' WHERE Restaurant_ID = 117;
UPDATE Restaurant SET Peak_Hours = '{19:00:00,20:00:00,21:00:00}', Description = 'Upscale Tribeca seafood destination featuring an iced raw bar with East Coast oysters, pan-seared halibut, lobster pasta, and crisp white wines. Lofted ceilings and sleek coastal decor create an elegant atmosphere for evening celebrations. Attentive service guides guests through daily catches and pairings.' WHERE Restaurant_ID = 118;
UPDATE Restaurant SET Peak_Hours = '{10:00:00,11:00:00,12:00:00,13:00:00}', Description = 'Bustling Chinatown banquet hall serving bamboo baskets of shrimp har gow, pork siu mai, crispy turnip cakes, and jasmine tea. Large round tables with lazy Susans make it an energetic weekend favorite for families and big groups. Small plates make sampling a wide variety of dim sum easy.' WHERE Restaurant_ID = 119;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,18:00:00,19:00:00,20:00:00}', Description = 'Casual Flatiron burger joint grilling custom-blend smash burgers, crispy rosemary fries, onion rings, and hand-spun vanilla shakes. Counter ordering and picnic-style indoor seating deliver a reliable, family-friendly lunch or dinner. Plant-based patties and dipping sauces round out casual plates.' WHERE Restaurant_ID = 120;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,18:00:00,19:00:00,20:00:00}', Description = 'Budget-friendly Lower East Side hole-in-the-wall famous for crispy-bottomed pan-fried pork and chive dumplings, steamed buns, and sesame noodles. Quick counter service and house-made chili oil attract students and late-evening diners. Generous portions at low prices make it a repeat neighborhood stop.' WHERE Restaurant_ID = 121;
UPDATE Restaurant SET Peak_Hours = '{08:00:00,09:00:00,10:00:00}', Description = 'Financial District specialty coffee house pouring single-origin pour-overs, velvety flat whites, matcha lattes, and morning cardamom buns. Minimalist marble counters and brisk barista service cater to Wall Street commuters. Grab-and-go pastries and oat-milk options keep mornings efficient.' WHERE Restaurant_ID = 122;
UPDATE Restaurant SET Peak_Hours = '{19:00:00,20:00:00,21:00:00}', Description = 'Warm Upper East Side trattoria focused on extruded bronze-die rigatoni, house-rolled pappardelle bolognese, and tiramisu. Soft lighting and friendly table service offer an inviting spot for weeknight neighborhood dinners. A curated list of Italian reds complements rich pasta courses.' WHERE Restaurant_ID = 123;
UPDATE Restaurant SET Peak_Hours = '{08:00:00,12:00:00,13:00:00}', Description = 'Classic Midtown Garment District delicatessen stacking hot pastrami on rye, chopped salads, matzo ball soup, and breakfast egg sandwiches. Fast-moving deli counters keep busy office workers fed throughout the workday. Catering platters and custom sandwiches are popular for team meetings.' WHERE Restaurant_ID = 124;
UPDATE Restaurant SET Peak_Hours = '{13:00:00,18:00:00,19:00:00,20:00:00}', Description = 'Hearty Harlem kitchen serving Southern soul food classics including crispy buttermilk fried chicken, slow-simmered collard greens, candied yams, and skillet cornbread. Warm hospitality and generous portions bring locals and visitors together. Sweet tea and peach cobbler finish comforting meals.' WHERE Restaurant_ID = 125;
UPDATE Restaurant SET Peak_Hours = '{18:00:00,19:00:00,20:00:00,21:00:00}', Description = 'Relaxed Tribeca gastropub and taphouse pairing 24 rotating local craft beers with soft pretzels, buffalo wings, and elevated pub burgers. Spacious wooden booths and TVs make it a go-to hangout after work. Flight tastings let beer fans sample seasonal brews.' WHERE Restaurant_ID = 126;
UPDATE Restaurant SET Peak_Hours = '{19:00:00,20:00:00,21:00:00}', Description = 'Greenwich Village neighborhood grill offering wood-fired steaks, cedar-plank salmon, charred broccolini, and classic cocktails. Cozy leather banquettes and warm lighting create a comfortable setting for unhurried dinners. Seasonal sides and attentive pacing make it great for relaxed nights out.' WHERE Restaurant_ID = 127;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,13:00:00,19:00:00,20:00:00}', Description = 'Casual Soho dumpling house dishing up delicate crab and pork soup dumplings, scallion pancakes, and hand-pulled noodle soups. Bright, fast-paced dining room popular for quick shopping breaks and group lunches. Steamed and pan-fried options let tables mix and match easily.' WHERE Restaurant_ID = 128;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,18:00:00,19:00:00,20:00:00}', Description = 'Modern Noho noodle bar serving chewy house-made udon and buckwheat soba in fragrant dashi broths alongside crisp vegetable tempura. Sleek communal tables suit solo diners and casual evening meetups. Hot and cold noodle options work year-round.' WHERE Restaurant_ID = 129;
UPDATE Restaurant SET Peak_Hours = '{13:00:00,19:00:00,20:00:00}', Description = 'Lower East Side smokehouse smoking Central Texas-style prime brisket, spicy hot links, and pulled pork over post oak wood. Tray-style service, tangy sauces, and cold beers anchor a laid-back downtown hangout. Potato salad, baked beans, and pickles round out smoked meat trays.' WHERE Restaurant_ID = 130;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,19:00:00,20:00:00}', Description = 'Spacious Cantonese seafood restaurant in Chinatown known for live tank lobster, steamed ginger-scallion whole sea bass, and salt-and-pepper squid. Ideal for multi-course family banquets and festive group dinners. Large dining tables accommodate extended celebrations with ease.' WHERE Restaurant_ID = 131;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,13:00:00,18:00:00}', Description = 'Convenient Lower Manhattan burger spot steps from Battery Park and the Staten Island Ferry terminal serving juicy cheeseburgers, crispy fries, and lemonade. Casual seating welcomes sightseers and downtown workers. Quick turnaround makes it easy before harbor tours or ferries.' WHERE Restaurant_ID = 132;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,13:00:00,18:00:00,19:00:00}', Description = 'Financial District Vietnamese eatery simmering aromatic 12-hour beef pho, lemongrass chicken vermicelli bowls, and fresh shrimp summer rolls. Quick service and bright flavors make it a weekday lunch staple. Fresh herbs, lime wedges, and iced Vietnamese coffee accompany bowls.' WHERE Restaurant_ID = 133;
UPDATE Restaurant SET Peak_Hours = '{08:00:00,09:00:00,12:00:00}', Description = 'Early-morning Lower Manhattan bakery turning out flaky butter croissants, fruit danishes, sourdough baguettes, and espresso. Grab-and-go counter service caters to ferry commuters and park visitors. Light quiches and sandwiches offer quick midday options.' WHERE Restaurant_ID = 134;
UPDATE Restaurant SET Peak_Hours = '{08:00:00,09:00:00,10:00:00}', Description = 'Cozy East Village neighborhood bakery known for crusty country loaves, cinnamon brioche rolls, seasonal fruit tarts, and drip coffee. A few sunlit bistro chairs make it a peaceful morning stop. Freshly baked treats sell out steadily on weekends.' WHERE Restaurant_ID = 135;
UPDATE Restaurant SET Peak_Hours = '{19:00:00,20:00:00,21:00:00}', Description = 'Refined Gramercy dining room showcasing seasonal New American cuisine, wood-grilled meats, market vegetables, and artisanal cheeses. Warm floral arrangements and gracious hospitality create an elevated evening experience. Thoughtful tasting and a la carte options highlight local ingredients.' WHERE Restaurant_ID = 136;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,19:00:00,20:00:00,21:00:00}', Description = 'Lively Flatiron wood-fired pizzeria serving charred artisanal pies, chopped Italian salads, meatballs, and local wines. Casual table service works well for post-work dinners and family outings. Crispy crust and seasonal toppings anchor a broad pizza menu.' WHERE Restaurant_ID = 137;
UPDATE Restaurant SET Peak_Hours = '{19:00:00,20:00:00,21:00:00,22:00:00}', Description = 'Stylish Chelsea bistro and cocktail lounge pairing French-inspired dinner plates like roast chicken and trout amandine with craft drinks. Late-night bar seating draws gallery-goers and evening crowds. Bartenders shake classic and seasonal cocktails alongside bistro plates.' WHERE Restaurant_ID = 138;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,18:00:00,19:00:00,20:00:00}', Description = 'Energetic Hell''s Kitchen taco spot serving birria tacos, chicken tinga quesadillas, guacamole, and frozen margaritas. Fast service and vibrant decor make it a popular pre-theater stop near Ninth Avenue. Flavorful salsas and shareable starters suit groups before showtime.' WHERE Restaurant_ID = 139;
UPDATE Restaurant SET Peak_Hours = '{18:00:00,19:00:00,20:00:00,21:00:00}', Description = 'High-energy Times Square American grill offering sizzling fajitas, baby back ribs, loaded burgers, and shareable appetizers. Spacious multi-level dining room accommodates large tourist groups and late-evening diners. Kid-friendly choices and lively pacing fit busy theater nights.' WHERE Restaurant_ID = 140;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,19:00:00,20:00:00}', Description = 'Serene Midtown East sushi restaurant featuring flown-in Japanese seasonal fish, hand rolls, bento lunch boxes, and sake pairings. Quiet wooden booths and counter seats suit business lunches and intimate dinners. Careful knife work and calm ambiance stand out amid Midtown.' WHERE Restaurant_ID = 141;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,13:00:00,19:00:00,20:00:00}', Description = 'Midtown West Indian kitchen serving fragrant butter chicken, goat curry, vegetable biryani, and freshly baked onion kulcha. Warm spices and generous lunch combos attract Theater District workers and visitors. Vegetarian curries and raita balance richer dishes.' WHERE Restaurant_ID = 142;
UPDATE Restaurant SET Peak_Hours = '{19:00:00,20:00:00,21:00:00}', Description = 'Welcoming Upper West Side trattoria serving handmade tagliatelle, eggplant parmigiana, bruschetta, and Italian regional wines. Warm brick walls and family-friendly service make it a neighborhood dinner favorite. Generous portions and classic desserts feel comforting any night of the week.' WHERE Restaurant_ID = 143;
UPDATE Restaurant SET Peak_Hours = '{08:00:00,09:00:00,12:00:00,18:00:00}', Description = 'Classic neighborhood diner near Columbia University serving all-day Belgian waffles, tuna melts, club sandwiches, and bottomless coffee. Comfortable booths welcome students, families, and weekend brunch regulars. Reliable service and wide-ranging comfort food make it an easy fallback.' WHERE Restaurant_ID = 144;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,13:00:00,19:00:00,20:00:00}', Description = 'Casual Morningside Heights pizza parlor turning out crispy cheese and pepperoni slices, grandma pies, garlic knots, and calzones. Quick counter pickup and casual tables keep it busy with students. Late evening hours cover study breaks and group hangouts.' WHERE Restaurant_ID = 145;
UPDATE Restaurant SET Peak_Hours = '{13:00:00,18:00:00,19:00:00,20:00:00}', Description = 'Lively Harlem smokehouse serving hickory-smoked St. Louis ribs, chopped brisket, smoked wings, and bourbon cocktails. Upbeat music and communal tables create a festive neighborhood gathering spot. Classic sides like collards, cornbread, and mac and cheese round out platters.' WHERE Restaurant_ID = 146;
UPDATE Restaurant SET Peak_Hours = '{12:00:00,18:00:00,19:00:00,20:00:00}', Description = 'Neighborhood taqueria in Washington Heights serving authentic carnitas, chorizo, and nopales tacos alongside horchata and tortas. Casual counter-style dining loved by locals for bold flavors and fair prices. Fresh cilantro, onions, and house salsas elevate every order.' WHERE Restaurant_ID = 147;
UPDATE Restaurant SET Peak_Hours = '{08:00:00,09:00:00,12:00:00}', Description = 'Relaxed Inwood neighborhood cafe near Fort Tryon Park offering organic drip coffee, iced lattes, muffins, and pressed paninis. Cozy corner seating draws morning dog walkers and remote workers. Friendly staff and calm mornings set an easygoing pace.' WHERE Restaurant_ID = 148;
UPDATE Restaurant SET Peak_Hours = '{18:00:00,19:00:00,20:00:00}', Description = 'Roosevelt Island Mediterranean restaurant serving grilled chicken souvlaki, spanakopita, Greek village salads, and tzatziki platters. Calm island setting ideal for casual weeknight and family dinners. Lemon potatoes, rice pilaf, and baklava complete hearty plates.' WHERE Restaurant_ID = 149;
UPDATE Restaurant SET Peak_Hours = '{19:00:00,20:00:00,21:00:00}', Description = 'Classic Upper East Side Yorkville steakhouse featuring USDA Prime strip steaks, filet mignon, hash browns, and classic cocktails. Traditional white-tablecloth hospitality offers a refined neighborhood dinner. Generous sides and a deep wine list suit celebrations.' WHERE Restaurant_ID = 150;
