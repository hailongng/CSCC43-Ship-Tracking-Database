-- Dock efficiency

-- You must not change the next 2 lines or the table definition.
SET SEARCH_PATH TO Port;
DROP TABLE IF EXISTS q1 CASCADE;

CREATE TABLE q1 (
    sid INT NOT NULL,
    name VARCHAR(200) NOT NULL,
	owner VARCHAR(200) NOT NULL,
	most_efficient INT NOT NULL,
	least_efficient INT NOT NULL
); 

-- Want to find: 
-- Average delay across all docking happens in a dock
DROP VIEW IF EXISTS DockEfficiency CASCADE;
CREATE VIEW DockEfficiency AS 
	SELECT 
	Docking.dock,
	AVG(Subquery.firstLoadTime - Docking.dockTime + Departure.depTime 
	- Subquery.lastLoadTime) AS dock_efficiency
	FROM (
		SELECT
		Docking.id,
		MIN(Loading.loadTime) AS firstLoadTime, 
		MAX(Loading.loadTime) AS lastLoadTime
		FROM Docking
		JOIN Loading ON Docking.id = Loading.docking
		GROUP BY Docking.id
	) AS Subquery
	JOIN Docking ON Docking.id = Subquery.id
	JOIN Departure ON Docking.id = Departure.docking
	GROUP BY Docking.dock
;

DROP VIEW IF EXISTS LeastEfficientDock CASCADE;
CREATE VIEW LeastEfficientDock AS
	-- Want to: list all the least efficient dock
	SELECT DockEfficiency.dock
	FROM DockEfficiency
	WHERE DockEfficiency.dock_efficiency = (
		-- Want to: get the MAX efficiency of all docks
		SELECT MAX(DockEfficiency.dock_efficiency)
		FROM DockEfficiency
	)
;

DROP VIEW IF EXISTS MostEfficientDock CASCADE;
CREATE VIEW MostEfficientDock AS
	-- Want to: list all the most efficient dock
	SELECT DockEfficiency.dock
	FROM DockEfficiency
	WHERE DockEfficiency.dock_efficiency = (
		-- Want to: get the MIN efficiency of all docks
		SELECT MIN(DockEfficiency.dock_efficiency)
		FROM DockEfficiency
	)
;

-- Your query that answers the question goes below the "insert into" line:
INSERT INTO q1 
SELECT Ship.id, Ship.name, Owner.name, CntMostEfficientDock.most_efficient,
CntLeastEfficientDock.least_efficient
FROM 
(	
	-- Want to: count # of times a ship docked at the most efficient dock
	SELECT Ship.id, COUNT(MostEfficientDock.dock) as most_efficient
	FROM Ship
	LEFT JOIN Docking ON Docking.ship = Ship.id
	LEFT JOIN MostEfficientDock ON Docking.dock = MostEfficientDock.dock
	GROUP BY Ship.id
) AS CntMostEfficientDock
JOIN 
(
	-- Want to: count # of times a ship docked at the least efficient dock
	SELECT Ship.id, COUNT(LeastEfficientDock.dock) as least_efficient
	FROM Ship
	LEFT JOIN Docking ON Docking.ship = Ship.id
	LEFT JOIN LeastEfficientDock ON Docking.dock = LeastEfficientDock.dock
	GROUP BY Ship.id
) AS CntLeastEfficientDock
-- Want to consider the same target ship when counting
ON CntMostEfficientDock.id = CntLeastEfficientDock.id
JOIN Ship ON Ship.id = CntMostEfficientDock.id
JOIN Owner ON Ship.owner = Owner.id
;