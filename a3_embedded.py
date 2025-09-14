"""
CSC C43: Assignment 3
University of Toronto Scarborough
Summer 2025

This file is intended solely for the personal use of students enrolled in
CSC C43 at the University of Toronto Scarborough during the Summer 2025 term.
Any reproduction, redistribution, or use for purposes outside this course
is strictly prohibited.

Authored by: Akshay Arun Bapat
(Based on work by Jacqueline Smith and Marina Tawfik)

All contents in this directory and its subdirectories are:
Copyright (c) 2025, University of Toronto Scarborough

This file defines the Port class along with a simple test framework.
"""
from typing import Optional
from datetime import date, datetime
import psycopg2 as pg
import psycopg2.extensions as pg_ext

class Port:
    """
    A class that can work with data conforming to the Port schema used in A3.

    Attributes:
        connection: connection object to a Port schema PostgreSQL database.
    """
    connection: Optional[pg_ext.connection]

    def __init__(self) -> None:
        """
        Initialize this Port instance, with no database connection yet
        """
        self.connection = None

    def connect(self, dbname: str, username: str, password: str) -> bool:
        """
        Establish a connection to the database <dbname> using the
        username <username> and password <password>, and assign it to
        the attribute <connection>. In addition, set the search path
        to Port.

        Return True if the connection was made successfully, False otherwise.
        i.e., do NOT throw an error if making the connection fails.

        >>> a3 = Port()
        >>> # The following example will only work if you change the dbname
        >>> # and password to your own credentials.
        >>> a3.connect("bapataks", "bapataks", "")
        True
        >>> # In this example, the connection cannot be made.
        >>> a3.connect("invalid", "nonsense", "incorrect")
        False
        """
        try:
            self.connection = pg.connect(
                dbname=dbname, user=username, password=password,
                options="-c search_path=Port"
            )
            self.connection.set_client_encoding("UTF8")
            return True
        except pg.Error:
            return False

    def disconnect(self) -> bool:
        """
        Close this instance's connection to the database.

        Return True if closing the connection was successful, False otherwise.
        I.e., do NOT throw an error if closing the connection fails.

        >>> a3 = Port()
        >>> # The following example will only work if you change the dbname
        >>> # and password to your own credentials.
        >>> a3.connect("bapataks", "bapataks", "")
        True
        >>> a3.disconnect()
        True
        """
        try:
            if self.connection and not self.connection.closed:
                self.connection.close()
            return True
        except pg.Error:
            return False

    def dock_ship(self, ship_id: int,
                  dock_time: datetime
    ) -> Optional[int]:
        """
        Assign a dock for an arriving ship at the specified time
        and record the docking event.

        Perform the following tasks:
            1. Find all empty docks that are suitable.
                a. Empty is where no ship is currently docked.
                b. Suitable is where the dock capacity is equal
                   or greater than the ship tonnage.
            2. In case multiple empty and suitable docks exist,
               choose the one whose capacity is the most closest
               to that of the ship tonnage.
            3. Add an appropriate docking event entry.
            4. Return the docking event ID if successful or None otherwise.

        Docking fails if any of the following happens:
            1. Ship <ship_id> does not exist.
            2. Ship <ship_id> is already docked.
            3. No suiatble dock is empty.

        For point 2:
            Just checking docking exists and no departure is good enough.
            You are assuming that the dock_time parameter is greater than
            any instance of time that currently exists in the database.

        Args:
            ship_id (int): The ID of the ship arriving.
            dock_time (datetime): The timestamp at which the ship arrives.
        You can assume both parameters are valid instances of the required
        domain in Python and Postgres for the Port schema database.

        Returns the ID of the docking event if the docking is successful.
        None otherwise.
        """
        
        # empty dock = all dock - (dock is being docked and yet departed)
        cur = self.connection.cursor()

        cur.execute("""
        SELECT Ship.tonnage FROM Ship WHERE Ship.id = %s;
        """, (ship_id,))
        ship_tonnage = cur.fetchall()

        if ship_tonnage == []:    # ship not exists
            return None

        ship_tonnage = ship_tonnage[0][0]

        cur.execute('''
        SELECT DISTINCT Docking.ship FROM Docking
        WHERE Docking.id NOT IN (
            SELECT Departure.Docking FROM Departure
        ) AND Docking.ship = %s
        ''', (ship_id,))
        alr_docked_ship = cur.fetchall()

        if alr_docked_ship == [(ship_id,)]:   # ship is already docked
            return None

        cur.execute('''
        (
            SELECT Dock.number, Dock.capacity FROM Dock 
            WHERE Dock.capacity >= %s 
        )
        EXCEPT 
        (
            SELECT DISTINCT Docking.dock, Dock.capacity FROM Docking
            JOIN Dock ON Docking.dock = Dock.number
            WHERE Docking.id NOT IN (
                SELECT Departure.Docking FROM Departure
            )
        );
        ''', (ship_tonnage,))
        suitable_docks = cur.fetchall()

        dock_id = None
        diff_weight = 1000000000
        for dock in suitable_docks:
            if dock[1] - ship_tonnage < diff_weight:
                diff_weight = dock[1] - ship_tonnage
                dock_id = dock[0]

        if dock_id != None:
            cur.execute('''SELECT * FROM Docking;''')
            docking_events = cur.fetchall()

            cur.execute('''
            INSERT INTO Docking VALUES
            (%s, %s, %s, %s);
            ''', (len(docking_events) + 1, ship_id, dock_id, dock_time))
            self.connection.commit()
            return len(docking_events) + 1
        return None

    def longest_streak(self, employee_id: int,
                       dock: Optional[int]
    ) -> Optional[int]:
        """
        Find the longest streak of consecutive days the employee worked
        loading cargo on the given dock.

        Perform the following tasks:
            1. Return None if the employee <employee_id> does not exist.
            2. Check if a dock number is provided.
                a. If yes, and it does not exist, return None.
                b. If yes, and it does exist, find the longest streak of 
                   consecutive days the employee <employee_id> has loaded
                   a cargo on dock number <dock>.
                c. If not, find the longest streak of consecutive
                   days the employee <employee_id> has loaded a cargo
                   on any dock.
            3. Return the number of days.
        
        You might find Postgres window functions like ROW_NUMBER() useful.

        Args:
            employee_id (int): The ID of the employee for whom the
                               longest streak is requested
            dock (optional int): The dock number for which the longest streak
                                 is required. None if the longest streak is
                                 required regardless of any dock.
        You can assume both parameters are valid instances of the required
        domain in Python and Postgres for the Port schema database.

        Returns the longest streak of consecutive days.
        None if any data is invalid for the database.
        """
        
        cur = self.connection.cursor()

        cur.execute('SELECT * FROM Employee WHERE Employee.id = %s', 
        (employee_id,))
        if cur.fetchall() == []:
            return None

        cur.execute('SELECT * FROM Dock WHERE Dock.number = %s', (dock,))
        if dock != None and cur.fetchall() == []:
            return None

        cur.execute('''
        SELECT Loading.loadTime, Dock.number FROM Loading
        JOIN Docking ON Loading.docking = Docking.id
        JOIN Dock on Docking.dock = Dock.number
        WHERE Loading.staff = %s
        ORDER BY Loading.loadTime;
        ''', (employee_id,))
        loading_events = cur.fetchall()

        last_load = {}      # {dock : dateTime}
        cur_streaks = {}        # {dock : int}
        max_streaks = {}        # {dock : int}
        for event in loading_events:
            date_time, dock_number = event
            if dock_number not in cur_streaks:
                cur_streaks[dock_number] = 1
            elif (date_time - last_load[dock_number]).days <= 1:
                cur_streaks[dock_number] += 1
            else:
                if dock_number not in max_streaks:
                    max_streaks[dock_number] = cur_streaks[dock_number]
                else:
                    max_streaks[dock_number] = max(max_streaks[dock_number],
                    cur_streaks[dock_number])
                cur_streaks[dock_number] = 1
            last_load[dock_number] = date_time
        
        for key in cur_streaks:
            value = cur_streaks[key]
            if key not in max_streaks:
                max_streaks[key] = value
            else:
                max_streaks[key] = max(max_streaks[key], value)
        
        if list(max_streaks.values()) == [] or (dock != None and dock not in max_streaks):
            return 0
        if dock == None:
            return max(max_streaks.values())
        return max_streaks[dock]

def setup(
        dbname: str, username: str, password: str, schema_path: str,
        data_path: str
) -> None:
    """
    Set up the testing environment for the database <dbname> using the
    username <username> and password <password> by importing the schema file
    at <schema_path> and the file containing the data at <data_path>.

    <schema_path> and <data_path> are the relative/absolute paths to the files
    containing the schema and the data respectively.
    """
    connection, cursor, schema_file, data_file = None, None, None, None
    try:
        connection = pg.connect(
            dbname=dbname, user=username, password=password,
            options="-c search_path=Port"
        )
        connection.set_client_encoding("UTF8")
        cursor = connection.cursor()

        with open(schema_path, "r") as schema_file:
            cursor.execute(schema_file.read())

        with open(data_path, "r") as info_file:
            for line in info_file:
                line_elems = line.split()
                table_name = line_elems[1].lower()
                file_path = line_elems[3].strip("'")
                with open(file_path, "r", encoding='utf-8') as data_file:
                    cursor.copy_from(data_file, table_name, sep=",")
        connection.commit()
    except Exception as ex:
        connection.rollback()
        raise Exception(f"Couldn't set up environment for tests: \n{ex}")
    finally:
        if cursor and not cursor.closed:
            cursor.close()
        if connection and not connection.closed:
            connection.close()


def test_basics() -> None:
    """
    Test basic aspects of the A3 methods.
    """
    # TODO: Change the values of the following variables to connect to your
    #  own database:
    dbname = "postgres"
    user = "postgres"
    password = "p0s1gr3s"

    # The following uses the relative paths to the schema and the data file
    # we have provided. For your own tests, you will want to make your own data
    # files to use for testing.
    schema_file = "./a3_port_schema.ddl"
    data_file = "./populate_data.sql"

    a3 = Port()
    try:
        connected = a3.connect(dbname, user, password)

        # The following is an assert statement. It checks that the value for
        # connected is True. The message after the comma will be printed if
        # that is not the case (that is, if connected is False).
        # Use the same notation throughout your testing.
        assert connected, f"[Connect] Expected True | Got {connected}."

        # The following function call will set up the testing environment by
        # loading a fresh copy of the schema and the sample data we have
        # provided into your database. You can create more sample data files
        # and call the same function to load them into your database.
        setup(dbname, user, password, schema_file, data_file)

        # [TODO] Note: these results are for the provided generated data -
        #   Remember to change if you end up modifying the data.

        # ----------------------- Testing dock_ship ----------------------- #

        # Note: These results assume that the instance has already been
        # populated with the provided data e.g., using the setup function.
        # You will also need to manually check the contents of your instance to
        # make sure it was updated correctly. These tests are also only
        # validating the response and not the chnages ion the database itself.

        # Valid docking
        expected = 202
        docking = a3.dock_ship(1, datetime(2025, 7, 12, 10, 0))
        assert docking == expected, \
            f"[dock_ship] Expected {expected} - Got {docking}."

        # Invalid ship
        expected = None
        docking = a3.dock_ship(101, datetime(2025, 8, 15, 10, 0))
        assert docking == expected, \
            f"[dock_ship] Expected {expected} - Got {docking}."

        # Ship is already docked
        expected = None
        docking = a3.dock_ship(24, datetime(2025, 8, 2, 10, 0))
        assert docking == expected, \
            f"[dock_ship] Expected {expected} - Got {docking}"

        # ------------------ Testing longest_streak ------------------- #

        # Note: These results assume that the instance has already been
        # populated with the provided data e.g., using the setup function.
        # You will also need to manually check the contents of your instance to
        # make sure it was updated correctly. These tests are also only
        # validating the response and not the chnages ion the database itself.

        # Invalid employee.
        expected = None
        streak = a3.longest_streak(66, None)
        assert streak is expected, \
            f"[longest_streak] Expected {expected} - Got {streak}"

        # Invalid dock.
        expected = None
        streak = a3.longest_streak(32, 111)
        assert streak is expected, \
            f"[longest_streak] Expected {expected} - Got {streak}"

        # Valid employee, valid dock.
        expected = 0
        streak = a3.longest_streak(22, 104)
        assert streak == expected, \
            f"[longest_streak] Expected {expected} - Got {streak}"

        # Valid employee, across all docks.
        expected = 1
        streak = a3.longest_streak(22, None)
        assert streak == expected, \
            f"[longest_streak] Expected {expected} - Got {streak}"

    finally:
        a3.disconnect()

if __name__ == "__main__":
    # Un comment-out the next two lines if you would like to run the doctest
    # examples (see ">>>" in the methods connect and disconnect)
    # import doctest
    # doctest.testmod()

    # TODO:
    # Put your testing code here, or call testing functions such as
    # this one which has been provided as a sample for you to write more tests:
    test_basics()
