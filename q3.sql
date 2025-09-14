-- Make Recommendations

-- You must not change the next 2 lines or the table definition.
SET SEARCH_PATH TO Port;
DROP TABLE IF EXISTS q3 CASCADE;

CREATE TABLE q3 (
    oid INT NOT NULL,
    name VARCHAR(200) NOT NULL,
	category VARCHAR(10) NOT NULL
);

-- Do this for each of the views that define your intermediate steps.
-- (But give them better names!) The IF EXISTS avoids generating an error
-- the first time this file is imported.

-- If you do not define any views, you can delete the lines about views.
DROP VIEW IF EXISTS log_creator CASCADE;
DROP VIEW IF EXISTS cnt_similar_cat CASCADE;
DROP VIEW IF EXISTS cnt_cat CASCADE;
DROP VIEW IF EXISTS recommend_owner CASCADE;
DROP VIEW IF EXISTS fill_in_cat CASCADE;
DROP VIEW IF EXISTS ANS CASCADE;

-- We define the shipment log of an owner as the list of all categories of cargo shipped 
-- (cargo loaded and ship departed) on their ship from this port.

-- Owner B is considered to be a similar shipper to another owner A 
-- if > 60% of A’s shipment log matches that of B’s shipment log. 
-- Note that this relation is not necessarily symmetric.

-- Recommendations to an owner A are all the categories of cargo 
-- in a similar shipper’s shipment log, but not in A's shipment log.
--

-- Define views for your intermediate steps here:
-- CREATE VIEW intermediate_step AS ... ;

CREATE VIEW log_creator AS (
    SELECT DISTINCT Ship.owner AS owner, Cargo.category AS category
    FROM Cargo, Loading, Docking, Departure, Ship
    WHERE Cargo.container = Loading.container
    AND Docking.id = Departure.docking 
    AND Loading.docking = Docking.id
    AND Docking.ship = Ship.id
);

CREATE VIEW pairwise_similar_category AS (
    SELECT DISTINCT L1.owner AS o1, L2.owner AS o2, L1.category AS cat
    FROM log_creator AS L1, log_creator AS L2
    WHERE (L1.owner != L2.owner AND L1.category = L2.category)
    ORDER BY o1, o2
);

CREATE VIEW cnt_cat AS (
    SELECT owner, COUNT(DISTINCT category) as total_categories
    FROM log_creator
    GROUP BY owner
);

CREATE VIEW cnt_similar_cat AS (
    SELECT l1.owner as o1, l2.owner as o2, COUNT(*) as shared_categories
    FROM log_creator l1
    INNER JOIN log_creator l2 ON l1.category = l2.category AND l1.owner != l2.owner
    GROUP BY l1.owner, l2.owner
);

CREATE VIEW recommend_owner AS (
    SELECT cnt_similar_cat.o1 as owner, cnt_similar_cat.o2 as rec_owner
    FROM cnt_similar_cat
    INNER JOIN cnt_cat ON cnt_similar_cat.o1 = cnt_cat.owner
    WHERE cnt_similar_cat.shared_categories * 10 > cnt_cat.total_categories * 6
);

CREATE VIEW fill_in_cat AS (
    SELECT DISTINCT ro.owner AS owner_id, lc.category AS cat
    FROM recommend_owner AS ro, log_creator AS lc
    WHERE lc.owner = ro.rec_owner
    AND NOT EXISTS (
        SELECT lc2.category FROM log_creator lc2
        WHERE lc2.owner = ro.owner
        AND lc2.category = lc.category
    )
);

-- Your query that answers the question goes below the "insert into" line:
INSERT INTO q3
SELECT Owner.id, Owner.name, fill_in_cat.cat as category
FROM fill_in_cat, Owner
WHERE fill_in_cat.owner_id = Owner.id;
