# Air Ticket Reservation System (CSCI-SHU 213, Project Part 3)

A web application for the air ticket reservation system, built with **Python / Flask** and **MySQL**
on top of the posted Part 2 relational schema. It supports three types of users: customers,
booking agents and airline staff. Each one has their own home page and use cases.

* `USE_CASES.md` lists every use case and the SQL queries it runs.
* `GUIDE.md` is the grader/demo guide: what's in the submission, all login accounts and passwords, a step-by-step walkthrough of the demo tests, and the additional features.
* The file list is below.

## Setup

1. Install MySQL (or MariaDB) and Python 3.9 or newer.
2. Create the database, then the tables and sample data:
   ```bash
   mysql -u root -p -e "CREATE DATABASE IF NOT EXISTS air_ticket"
   ```
   ```bash
   mysql -u root -p air_ticket < sql/schema.sql
   ```
   ```bash
   mysql -u root -p air_ticket < sql/sample_data.sql
   ```
   **`schema.sql` drops and recreates all tables.**
   Sample dates are relative to the moment you load them, so there are always past and upcoming flights.
   Reload `schema.sql` and then `sample_data.sql` before a demo to get fresh dates.
3. Install the Python packages:
   ```bash
   pip install -r requirements.txt
   ```
4. Tell the app how to reach the database. The defaults are `localhost:3306`, user `root`,
   an empty password and database `air_ticket`. Override them with environment variables if needed:
   ```bash
   export DB_USER=root DB_PASSWORD=yourpassword
   ```
5. Run the app and open http://127.0.0.1:5001 (not 5000: on Macs, AirPlay Receiver uses port 5000 and shows "Access denied / 403"):
   ```bash
   python app.py
   ```

### Hosting it online

`DEPLOY.md` explains how to put the app on PythonAnywhere (free) so it can be used from a link.

### Sample accounts (password for every account: `password`)

| Type | Login | Notes |
|---|---|---|
| Airline staff | `ce_admin` | China Eastern, Admin + Operator |
| Airline staff | `ce_operator` | China Eastern, Operator only |
| Airline staff | `ce_staff` | China Eastern, no permissions |
| Airline staff | `ca_admin` / `dl_admin` | Air China / Delta, Admin + Operator |
| Booking agent | `agent1@example.com` | works for China Eastern and Air China |
| Booking agent | `agent2@example.com` | works for Delta |
| Booking agent | `agent3@example.com` | works for no airline (cannot buy until an Admin adds them) |
| Booking agent | `agent4@example.com` … `agent8@example.com` | more China Eastern agents (agent4 also Air China, agent8 also Delta), so the top-5 agent lists are full |
| Customer | `alice@example.com`, `bob@…`, `carol@…`, `david@…`, `emma@…`, `frank@…` | |

China Eastern flight 205 uses a 3-seat airplane that is already full, so you can test the "sold out" check.

## Changes to the posted schema

The handout allows small additions to support the features:

* `ticket.purchase_date` (DATETIME): needed for "track my spending", commission, reports, top agents and revenue.
* `ticket.ticket_id` is `AUTO_INCREMENT` so the app can create tickets.
* `booking_agent.booking_agent_id` is `UNIQUE`. It is assigned automatically at registration (next free number).
* CHECK constraints: permission is `Admin` or `Operator`, `seats > 0`, `price >= 0`.

Booking agents earn a fixed **10%** commission on the flight price (`COMMISSION_RATE` in `config.py`).

## Triggers and stored procedures

Both are created by `sql/schema.sql`, so the normal setup installs them.

| Name | Type | What it does |
|---|---|---|
| `ticket_before_insert` | Trigger (before INSERT on `ticket`) | MySQL itself refuses a ticket when the flight is **full**, has **already departed**, has a status other than **Upcoming/Delayed**, or when the selling **agent doesn't work for that airline**. It raises an error with a message, which the app shows to the user. This protects the data even if someone skips the web app. |
| `flight_before_insert`, `flight_before_update` | Triggers on `flight` | Refuse a flight whose arrival is not after its departure, or that departs from and arrives at the same airport. |
| `agent_commission(agent, start, end, rate)` | Stored procedure | Returns an agent's tickets sold, total commission and average commission per ticket for a date range. Used by the agent's **View my commission** page. |
| `airline_revenue_split(airline, months)` | Stored procedure | Returns an airline's direct and indirect (through agents) revenue for the last N months. Used by the staff **Revenue** page. |

The app also checks the same purchase rules first, so it can show a clear message. The trigger is a second
line of defense inside the database. `sql/sample_data.sql` switches the ticket checks off only while it
loads historical tickets for flights that have already flown (`SET @skip_ticket_checks = 1`), then switches them back on.

To see a trigger work directly in MySQL (flight 205 is full):
```sql
INSERT INTO ticket (airline_name, flight_num, customer_email) VALUES ('China Eastern', 205, 'david@example.com');
-- ERROR 1644 (45000): Sorry, that flight is sold out.
```
To call a procedure directly:
```sql
CALL agent_commission('agent1@example.com', NOW() - INTERVAL 30 DAY, NOW(), 0.10);
CALL airline_revenue_split('China Eastern', 12);
```

## Files

| File | What's in it |
|---|---|
| `app.py` | Creates the Flask app, registers the route modules, template filters and error pages. Run it to start the server. |
| `config.py` | Database connection settings (from environment variables), secret key, commission rate, flight statuses, permission names. |
| `db.py` | Opens one MySQL connection per request and provides `query_all`, `query_one`, `execute` and `call_proc` (calls a stored procedure). Turns errors raised by our triggers into messages for the user. All SQL uses `%s` parameters. |
| `auth_utils.py` | MD5 password hashing, the `login_required(user_type)` and `permission_required(permission)` decorators, and helpers that look up a staff member's airline or an agent's airlines. |
| `queries.py` | Shared code: the common flight `SELECT`, upcoming-flight search, the ticket purchase transaction (capacity check), form parsing/validation and month-by-month chart data. |
| `routes/public.py` | Public pages: home page, flight search and flight status. A `/home` route sends logged-in users to their own home page. |
| `routes/auth.py` | Registration for all three user types, login and logout. |
| `routes/customer.py` | Customer use cases: home, view my flights, search and purchase, track my spending. |
| `routes/agent.py` | Booking agent use cases: home, view my flights, search and purchase for a customer, commission, top customers. |
| `routes/staff.py` | Airline staff use cases 1–12 (flights, create flight, change status, airplanes, airports, top agents, frequent customers, reports, revenue, destinations, permissions, add agents). |
| `templates/base.html` | Shared page layout: navigation bar (changes by user type) and error/success messages. |
| `templates/_macros.html` | Reusable pieces: flight table (with optional Buy buttons), search form, date range form, bar and pie charts. |
| `templates/index.html`, `search.html`, `status.html` | Public home page, flight search results, flight status. |
| `templates/login.html`, `register.html`, `goodbye.html`, `error.html` | Login, registration (one form per user type), logout page, error page. |
| `templates/customer/*.html` | Customer pages: `home`, `flights`, `search`, `spending`. |
| `templates/agent/*.html` | Agent pages: `home`, `flights`, `search`, `commission`, `top_customers`. |
| `templates/staff/*.html` | Staff pages: `home`, `flights`, `flight_customers`, `create_flight`, `change_status`, `add_airplane`, `add_airport`, `booking_agents`, `frequent_customers`, `reports`, `revenue`, `destinations`, `permissions`, `add_agent`. |
| `static/style.css` | Page styling. |
| `static/chart.umd.js` | Chart.js 4.4.1 (MIT license), bundled so the charts also work without internet access. |
| `sql/schema.sql` | `CREATE TABLE` statements, plus the triggers and stored procedures (see below). |
| `sql/sample_data.sql` | Sample airlines, airports, airplanes, users, flights and tickets. |
| `requirements.txt` | Python packages: Flask, PyMySQL, and cryptography (needed for MySQL 8+ logins). |
| `GUIDE.md` | Grader and demo guide: where each hand-in item is, how to log in, every sample account and password, step-by-step demo tests, and the bonus features. |
| `DEPLOY.md` | Step-by-step guide for hosting the app on PythonAnywhere. |
| `deploy/pythonanywhere_wsgi.py` | Template for the PythonAnywhere startup (WSGI) file that sets the database settings. |

## Security

* **Passwords** are stored as MD5 hashes, never as plain text.
  * The hash is computed in Python with `hashlib.md5` (`md5()` in `auth_utils.py`), not with MySQL's `MD5()` function.
    Newer MySQL versions don't have `MD5()`. The handout allows either: "MySQL's md5 function or a library provided with your host language".
  * **Registration** stores `md5(password)` in the `password` column.
  * **Login** computes `md5(typed password)` and looks for a row where both the username/email and the password hash match
    (`routes/auth.py`). If no row matches, login fails.
  * In `sql/sample_data.sql`, every account's password is `password`, stored as its MD5 hash
    `5f4dcc3b5aa765d61d8327deb882cf99`. This is exactly what `hashlib.md5(b"password").hexdigest()` returns.
* **SQL injection:** every query passes user input as `%s` parameters to PyMySQL, which escapes them.
  User input is never pasted into SQL text. The only formatted SQL pieces are fixed values chosen in
  the code (table names for login, `INTERVAL 1 MONTH` / `1 YEAR`).
* **Sessions:** login stores `username` and `user_type` in the session. Every protected page checks the
  session and that the account still exists in the database, and logout clears the session.
* **Server-side checks:** the server checks every rule again, even if the page already hides the option.
  It never trusts form values:
  * Staff permissions (`Admin` / `Operator`) are read from `staff_permission` on every request.
  * A staff member's airline is always read from the database. Staff can only view or change their own airline's flights, airplanes, staff and agents.
  * Agents can only buy tickets for airlines listed in `booking_agent_works_for`, and only for registered customers.
  * Purchases are rejected for flights that are full, already departed or missing, and for any flight whose status is not `Upcoming` or `Delayed`. The flight row is locked during the purchase (`SELECT … FOR UPDATE`), so two people cannot buy the last seat at the same time.


