-- Dock type

-- You must not change the next 3 lines or the table or type definition.
SET SEARCH_PATH TO Port;
DROP TABLE IF EXISTS q2 CASCADE;
DROP TYPE IF EXISTS DockType CASCADE;

CREATE TYPE DockType AS ENUM (
	'Chaotic', 
	'Dormant', 
	'Strategic',
	'Inefficient',
	'NA'
);

CREATE TABLE q2 (
    number INT NOT NULL,
    incharge VARCHAR(200) NOT NULL,
	category DockType NOT NULL,
	docked_ships INT NOT NULL,
	loaded_cargo INT NOT NULL
);

DROP VIEW IF EXISTS NumDockMonths CASCADE;
CREATE VIEW NumDockMonths AS 
	SELECT 
	COUNT(
		DISTINCT 
		EXTRACT(MONTH FROM Docking.dockTime) + 
		EXTRACT(YEAR FROM Docking.dockTime) * 100
	) as num_dock_months
	FROM Docking
;

DROP VIEW IF EXISTS NumLoadMonths CASCADE;
CREATE VIEW NumLoadMonths AS 
	SELECT 
	COUNT(
		DISTINCT 
		EXTRACT(MONTH FROM Loading.loadTime) + 
		EXTRACT(YEAR FROM Loading.loadTime) * 100
	) as num_load_months
	FROM Loading
;

DROP VIEW IF EXISTS DockingAvg CASCADE;
CREATE VIEW DockingAvg AS 
	SELECT Docking.dock, 
	CAST(COUNT(*) AS FLOAT) / num_dock_months AS avg_docking_per_month
	FROM Docking, NumDockMonths
	GROUP BY Docking.dock, num_dock_months
	ORDER BY Docking.dock
;

DROP VIEW IF EXISTS LoadingAvg CASCADE;
CREATE VIEW LoadingAvg AS 
	SELECT 
	Docking.dock, 
	CAST(SUM(Cargo.weight) AS FLOAT) / num_load_months as avg_loading_per_month,
	SUM(Cargo.weight) as total_loading
	FROM Loading
	CROSS JOIN NumLoadMonths
	JOIN Docking ON Docking.id = Loading.docking
	JOIN Cargo ON Loading.container = Cargo.container
	GROUP BY Docking.dock, num_load_months
	ORDER BY Docking.dock
;

-- Your query that answers the question goes below the "insert into" line:
INSERT INTO q2
SELECT 
Dock.number AS number, 
Employee.name AS incharge, 
CASE 
	WHEN 
	DockingAvg.avg_docking_per_month > (
		SELECT AVG(avg_docking_per_month) FROM DockingAvg
	) * CAST(75 AS FLOAT)/100
	AND
	LoadingAvg.avg_loading_per_month > (
		SELECT AVG(avg_loading_per_month) FROM LoadingAvg
	) * CAST(75 AS FLOAT)/100 
	THEN 'Chaotic'::DockType

	WHEN
	DockingAvg.avg_docking_per_month < (
		SELECT AVG(avg_docking_per_month) FROM DockingAvg
	) * CAST(25 AS FLOAT)/100
	AND
	LoadingAvg.avg_loading_per_month < (
		SELECT AVG(avg_loading_per_month) FROM LoadingAvg
	) * CAST(25 AS FLOAT)/100 
	THEN 'Dormant'::DockType

	WHEN
	DockingAvg.avg_docking_per_month < (
		SELECT AVG(avg_docking_per_month) FROM DockingAvg
	) * CAST(25 AS FLOAT)/100
	AND
	LoadingAvg.avg_loading_per_month > (
		SELECT AVG(avg_loading_per_month) FROM LoadingAvg
	) * CAST(75 AS FLOAT)/100 
	THEN 'Strategic'::DockType

	WHEN
	DockingAvg.avg_docking_per_month > (
		SELECT AVG(avg_docking_per_month) FROM DockingAvg
	) * CAST(75 AS FLOAT)/100
	AND
	LoadingAvg.avg_loading_per_month < (
		SELECT AVG(avg_loading_per_month) FROM LoadingAvg
	) * CAST(25 AS FLOAT)/100 
	THEN 'Inefficient'::DockType

	ELSE 'NA'::DockType
END AS category,
COUNT(DISTINCT Docking.ship) AS docked_ships,
COALESCE(total_loading, 0) AS loaded_cargo
FROM Dock
LEFT JOIN Docking ON Docking.dock = Dock.number
JOIN Employee ON Dock.incharge = Employee.id
LEFT JOIN DockingAvg ON Docking.dock = DockingAvg.dock
LEFT JOIN LoadingAvg ON Docking.dock = LoadingAvg.dock
GROUP BY 
Dock.number, Employee.name, total_loading,
DockingAvg.avg_docking_per_month,
LoadingAvg.avg_loading_per_month
;