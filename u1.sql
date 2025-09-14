DROP VIEW IF EXISTS valid_container CASCADE;
CREATE VIEW valid_container AS
    (
        SELECT Cargo.container 
        FROM Cargo 
        JOIN Owner ON Owner.id = Cargo.owner
        WHERE '2025-03-01' <= Cargo.dateTime AND Cargo.dateTime <= '2025-06-30'
        AND Owner.name = 'Maersk Lines'
    )
    EXCEPT
    (
        SELECT Cargo.container
        FROM Cargo
        JOIN Loading ON Loading.container = Cargo.container
    )
;

UPDATE Cargo
SET weight = CAST((Cargo.weight * 0.99) AS INT)
WHERE Cargo.weight <= 100 AND Cargo.container IN (
    SELECT * FROM valid_container
);

UPDATE Cargo
SET weight = CAST((Cargo.weight * 0.98) AS INT)
WHERE Cargo.weight > 100 AND Cargo.weight <= 200 AND Cargo.container IN (
    SELECT * FROM valid_container
);

UPDATE Cargo
SET weight = CAST((Cargo.weight * 0.97) AS INT)
WHERE Cargo.weight > 200 AND Cargo.container IN (
    SELECT * FROM valid_container
);