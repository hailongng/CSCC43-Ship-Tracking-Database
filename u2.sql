-- u2.sql: Remove all data related to ships that have not docked since December 31, 2020
-- Delete records for ships whose most recent docking occurred on or before that date

DELETE FROM Loading
WHERE docking IN (
    SELECT d.id
    FROM Docking d
    WHERE d.ship IN (
        SELECT s.id
        FROM Ship s
        LEFT JOIN Docking d2 ON s.id = d2.ship
        GROUP BY s.id
        HAVING MAX(d2.dockTime) IS NULL OR MAX(d2.dockTime) <= '2020-12-31 23:59:59'
    )
);

DELETE FROM Departure
WHERE docking IN (
    SELECT d.id
    FROM Docking d
    WHERE d.ship IN (
        SELECT s.id
        FROM Ship s
        LEFT JOIN Docking d2 ON s.id = d2.ship
        GROUP BY s.id
        HAVING MAX(d2.dockTime) IS NULL OR MAX(d2.dockTime) <= '2020-12-31 23:59:59'
    )
);

DELETE FROM Docking
WHERE ship IN (
    SELECT s.id
    FROM Ship s
    LEFT JOIN Docking d ON s.id = d.ship
    GROUP BY s.id
    HAVING MAX(d.dockTime) IS NULL OR MAX(d.dockTime) <= '2020-12-31 23:59:59'
);

DELETE FROM Ship
WHERE id IN (
    SELECT s.id
    FROM Ship s
    LEFT JOIN Docking d ON s.id = d.ship
    GROUP BY s.id
    HAVING MAX(d.dockTime) IS NULL OR MAX(d.dockTime) <= '2020-12-31 23:59:59'
);