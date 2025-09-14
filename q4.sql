-- Unhappy owners

-- You must not change the next 2 lines or the table definition.
SET SEARCH_PATH TO Port;
DROP TABLE IF EXISTS q4 CASCADE;

CREATE TABLE q4 (
    name VARCHAR(200) NOT NULL,
    nationality VARCHAR(100) NOT NULL
);

-- Do this for each of the views that define your intermediate steps.
-- (But give them better names!) The IF EXISTS avoids generating an error
-- the first time this file is imported.
-- If you do not define any views, you can delete the lines about views.
DROP VIEW IF EXISTS candidate CASCADE;
DROP VIEW IF EXISTS part1 CASCADE;
DROP VIEW IF EXISTS part2 CASCADE;
DROP VIEW IF EXISTS morethan CASCADE;
DROP VIEW IF EXISTS non_arrival CASCADE;
DROP VIEW IF EXISTS pure_oid CASCADE;


-- Find owners who have had at least 10 ships visit the dock that have also loaded some cargo, 
-- have loaded same or more weight of cargo for every category across all of their ships 
-- that docked at the port in 2024 than the ones that docked at the port in 2023
-- and have no ship visit the port in 2025.
-- (ships that docked in 2024 but that have not departed in 2025 are not counted).

-- Define views for your intermediate steps here:
-- CREATE VIEW intermediate_step AS ... ;

CREATE VIEW candidate AS (
    SELECT Ship.owner AS owner, count(DISTINCT Ship.id) as num
    FROM Ship, Docking, Loading, Owner
    WHERE Ship.owner = Owner.id 
    AND Docking.ship = Ship.id AND Loading.docking = Docking.id
    GROUP BY Ship.owner
    HAVING count(DISTINCT Ship.id) >= 10
);

-- Find all ships that docked in 2023 and compute tonnage per category

CREATE VIEW part1 AS (
    SELECT Ship.owner, Cargo.category, SUM(Cargo.weight) AS category_tonnage
    FROM Ship, Docking, Loading, Cargo, Departure
    WHERE Docking.ship = Ship.id 
    AND EXTRACT(YEAR FROM Docking.dockTime) = 2023
    AND Loading.docking = Docking.id 
    AND Cargo.container = Loading.container
    AND Departure.docking = Docking.id
    GROUP BY Ship.owner, Cargo.category
);

-- Find all ships that docked in 2024 and compute tonnage per category

CREATE VIEW part2 AS (
    SELECT Ship.owner, Cargo.category, SUM(Cargo.weight) AS category_tonnage
    FROM Ship, Docking, Loading, Cargo, Departure
    WHERE Docking.ship = Ship.id 
    AND EXTRACT(YEAR FROM Docking.dockTime) = 2024
    AND Loading.docking = Docking.id 
    AND Cargo.container = Loading.container
    AND Departure.docking = Docking.id
    GROUP BY Ship.owner, Cargo.category
);

CREATE VIEW morethan AS (
    SELECT DISTINCT part1.owner AS owner_id
    FROM part1
    WHERE NOT EXISTS (
        SELECT part1.owner
        FROM part1 p1, part2 p2
        WHERE p1.owner = part1.owner
        AND p1.owner = p2.owner
        AND p1.category = p2.category
        AND p2.category_tonnage < p1.category_tonnage
    )
);

-- Find all owners who has no ship arrived in 2025

CREATE VIEW non_arrival AS (
    SELECT id
    FROM Owner
    WHERE NOT EXISTS (
        SELECT Ship.owner
        FROM Ship, Docking
        WHERE Ship.owner = Owner.id
        AND Ship.id = Docking.ship 
        AND EXTRACT(YEAR FROM Docking.dockTime) = 2025
    )
);

CREATE VIEW pure_oid AS (
    (SELECT owner AS id FROM candidate)
    INTERSECT
    (SELECT id FROM non_arrival)
    INTERSECT
    (SELECT owner_id AS id FROM morethan)
);

-- Your query that answers the question goes below the "insert into" line:
INSERT INTO q4
SELECT Owner.name, Owner.country
FROM pure_oid, Owner
WHERE Owner.id = pure_oid.id;
