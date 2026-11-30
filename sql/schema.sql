-- Air Ticket Reservation System - table definitions
-- Based on the posted Part 2 relational schema.
-- Additions (allowed by the Part 3 handout for additional features):
--   * ticket.purchase_date   - needed for spending / commission / report use cases
--   * ticket.ticket_id is AUTO_INCREMENT so the application can create tickets
--   * booking_agent.booking_agent_id is UNIQUE
--   * CHECK constraints on a few columns (permission values, seats, price)


DROP TABLE IF EXISTS ticket;
DROP TABLE IF EXISTS booking_agent_works_for;
DROP TABLE IF EXISTS flight;
DROP TABLE IF EXISTS airplane;
DROP TABLE IF EXISTS staff_permission;
DROP TABLE IF EXISTS airline_staff;
DROP TABLE IF EXISTS customer;
DROP TABLE IF EXISTS booking_agent;
DROP TABLE IF EXISTS airport;
DROP TABLE IF EXISTS airline;

CREATE TABLE airline (
    name VARCHAR(50) NOT NULL,
    PRIMARY KEY (name)
);

CREATE TABLE airport (
    name VARCHAR(50) NOT NULL,
    city VARCHAR(50) NOT NULL,
    PRIMARY KEY (name)
);

CREATE TABLE airline_staff (
    username      VARCHAR(50)  NOT NULL,
    password      VARCHAR(50)  NOT NULL,   -- md5 hex digest
    first_name    VARCHAR(50)  NOT NULL,
    last_name     VARCHAR(50)  NOT NULL,
    date_of_birth DATE         NOT NULL,
    airline_name  VARCHAR(50)  NOT NULL,
    PRIMARY KEY (username),
    FOREIGN KEY (airline_name) REFERENCES airline(name)
);

CREATE TABLE staff_permission (
    username   VARCHAR(50) NOT NULL,
    permission VARCHAR(20) NOT NULL,
    PRIMARY KEY (username, permission),
    FOREIGN KEY (username) REFERENCES airline_staff(username) ON DELETE CASCADE,
    CHECK (permission IN ('Admin', 'Operator'))
);

CREATE TABLE airplane (
    id           INT         NOT NULL,
    airline_name VARCHAR(50) NOT NULL,
    seats        INT         NOT NULL,
    PRIMARY KEY (id, airline_name),
    FOREIGN KEY (airline_name) REFERENCES airline(name),
    CHECK (seats > 0)
);

CREATE TABLE flight (
    flight_num        INT            NOT NULL,
    airline_name      VARCHAR(50)    NOT NULL,
    departure_time    DATETIME       NOT NULL,
    arrival_time      DATETIME       NOT NULL,
    price             DECIMAL(10, 2) NOT NULL,
    status            VARCHAR(20)    NOT NULL DEFAULT 'Upcoming',
    airplane_id       INT            NOT NULL,
    departure_airport VARCHAR(50)    NOT NULL,
    arrival_airport   VARCHAR(50)    NOT NULL,
    PRIMARY KEY (flight_num, airline_name),
    FOREIGN KEY (airline_name) REFERENCES airline(name),
    FOREIGN KEY (airplane_id, airline_name) REFERENCES airplane(id, airline_name),
    FOREIGN KEY (departure_airport) REFERENCES airport(name),
    FOREIGN KEY (arrival_airport) REFERENCES airport(name),
    CHECK (price >= 0)
);

CREATE TABLE booking_agent (
    email            VARCHAR(100) NOT NULL,
    password         VARCHAR(50)  NOT NULL,   -- md5 hex digest
    booking_agent_id INT          NOT NULL,
    PRIMARY KEY (email),
    UNIQUE (booking_agent_id)
);

CREATE TABLE booking_agent_works_for (
    agent_email  VARCHAR(100) NOT NULL,
    airline_name VARCHAR(50)  NOT NULL,
    PRIMARY KEY (agent_email, airline_name),
    FOREIGN KEY (agent_email) REFERENCES booking_agent(email),
    FOREIGN KEY (airline_name) REFERENCES airline(name)
);

CREATE TABLE customer (
    email               VARCHAR(100) NOT NULL,
    name                VARCHAR(100) NOT NULL,
    password            VARCHAR(50)  NOT NULL,   -- md5 hex digest
    building_number     VARCHAR(30)  NOT NULL,
    street              VARCHAR(50)  NOT NULL,
    city                VARCHAR(50)  NOT NULL,
    state               VARCHAR(50)  NOT NULL,
    phone_number        VARCHAR(20)  NOT NULL,
    passport_number     VARCHAR(30)  NOT NULL,
    passport_expiration DATE         NOT NULL,
    passport_country    VARCHAR(50)  NOT NULL,
    date_of_birth       DATE         NOT NULL,
    PRIMARY KEY (email)
);

CREATE TABLE ticket (
    ticket_id           INT          NOT NULL AUTO_INCREMENT,
    airline_name        VARCHAR(50)  NOT NULL,
    flight_num          INT          NOT NULL,
    customer_email      VARCHAR(100) NOT NULL,
    booking_agent_email VARCHAR(100) NULL,      -- NULL = bought directly by the customer
    purchase_date       DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (ticket_id),
    FOREIGN KEY (flight_num, airline_name) REFERENCES flight(flight_num, airline_name),
    FOREIGN KEY (customer_email) REFERENCES customer(email),
    FOREIGN KEY (booking_agent_email) REFERENCES booking_agent(email)
);


-- =====================================================================
-- Triggers and stored procedures
-- =====================================================================
-- DELIMITER lets the mysql client read the semicolons inside each
-- BEGIN ... END block as part of the body.

DROP TRIGGER IF EXISTS ticket_before_insert;
DROP TRIGGER IF EXISTS flight_before_insert;
DROP TRIGGER IF EXISTS flight_before_update;
DROP PROCEDURE IF EXISTS agent_commission;
DROP PROCEDURE IF EXISTS airline_revenue_split;

DELIMITER //

-- Trigger 1: the database itself refuses a ticket that cannot be bought,
-- even if a request skips the web application. It rejects tickets for
-- flights that are full, have already departed, or whose status is not
-- 'Upcoming' or 'Delayed', and tickets sold by an agent who does not work
-- for the flight's airline.
-- sample_data.sql sets @skip_ticket_checks = 1 while it loads historical
-- tickets (for flights that have already flown); the app never sets it.
CREATE TRIGGER ticket_before_insert
BEFORE INSERT ON ticket
FOR EACH ROW
BEGIN
    DECLARE v_status    VARCHAR(20);
    DECLARE v_departure DATETIME;
    DECLARE v_seats     INT;
    DECLARE v_sold      INT;

    IF @skip_ticket_checks IS NULL THEN
        SELECT f.status, f.departure_time, ap.seats
          INTO v_status, v_departure, v_seats
          FROM flight f
          JOIN airplane ap ON ap.id = f.airplane_id AND ap.airline_name = f.airline_name
         WHERE f.airline_name = NEW.airline_name AND f.flight_num = NEW.flight_num;

        IF v_status IS NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'That flight does not exist.';
        END IF;
        IF v_departure <= NOW() THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'That flight has already departed.';
        END IF;
        IF v_status NOT IN ('Upcoming', 'Delayed') THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tickets can only be bought for Upcoming or Delayed flights.';
        END IF;

        SELECT COUNT(*) INTO v_sold
          FROM ticket
         WHERE airline_name = NEW.airline_name AND flight_num = NEW.flight_num;
        IF v_sold >= v_seats THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Sorry, that flight is sold out.';
        END IF;

        IF NEW.booking_agent_email IS NOT NULL AND NOT EXISTS (
               SELECT 1 FROM booking_agent_works_for
                WHERE agent_email = NEW.booking_agent_email AND airline_name = NEW.airline_name) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'This booking agent does not work for that airline.';
        END IF;
    END IF;
END//

-- Trigger 2 (on insert and on update): a flight must arrive after it
-- departs and cannot depart from and arrive at the same airport.
CREATE TRIGGER flight_before_insert
BEFORE INSERT ON flight
FOR EACH ROW
BEGIN
    IF NEW.arrival_time <= NEW.departure_time THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Arrival time must be after departure time.';
    END IF;
    IF NEW.departure_airport = NEW.arrival_airport THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Departure and arrival airports must be different.';
    END IF;
END//

CREATE TRIGGER flight_before_update
BEFORE UPDATE ON flight
FOR EACH ROW
BEGIN
    IF NEW.arrival_time <= NEW.departure_time THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Arrival time must be after departure time.';
    END IF;
    IF NEW.departure_airport = NEW.arrival_airport THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Departure and arrival airports must be different.';
    END IF;
END//

-- Procedure 1: a booking agent's tickets sold and commission earned between
-- two dates (start inclusive, end exclusive). Used by "View my commission".
-- Example: CALL agent_commission('agent1@example.com', '2026-01-01', '2027-01-01', 0.10);
CREATE PROCEDURE agent_commission(
    IN p_agent      VARCHAR(100),
    IN p_start      DATETIME,
    IN p_end        DATETIME,
    IN p_rate       DECIMAL(5, 4)
)
BEGIN
    SELECT COUNT(*)                                          AS tickets,
           COALESCE(SUM(f.price), 0) * p_rate                AS commission,
           COALESCE(SUM(f.price) * p_rate / COUNT(*), 0)     AS average
      FROM ticket t
      JOIN flight f ON f.airline_name = t.airline_name AND f.flight_num = t.flight_num
     WHERE t.booking_agent_email = p_agent
       AND t.purchase_date >= p_start
       AND t.purchase_date <  p_end;
END//

-- Procedure 2: an airline's revenue from direct sales (no agent) and
-- indirect sales (through an agent) over the last p_months months.
-- Used by "Comparison of Revenue earned".
-- Example: CALL airline_revenue_split('China Eastern', 12);
CREATE PROCEDURE airline_revenue_split(
    IN p_airline VARCHAR(50),
    IN p_months  INT
)
BEGIN
    SELECT COALESCE(SUM(CASE WHEN t.booking_agent_email IS NULL     THEN f.price END), 0) AS direct,
           COALESCE(SUM(CASE WHEN t.booking_agent_email IS NOT NULL THEN f.price END), 0) AS indirect
      FROM ticket t
      JOIN flight f ON f.airline_name = t.airline_name AND f.flight_num = t.flight_num
     WHERE t.airline_name = p_airline
       AND t.purchase_date >= NOW() - INTERVAL p_months MONTH;
END//

DELIMITER ;
