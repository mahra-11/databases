# Air Ticket Reservation System — Grader & Demo Guide

This guide explains what is in the submission, how to run the app, which accounts to log in with, and
how to check each item on the demo test list. Details are in `README.md` (setup and file list) and
`USE_CASES.md` (every use case and its SQL).

---

## 1. What's in the submission

| Hand-in requirement | Where to find it |
|---|---|
| Source code | The whole folder. Python/Flask code is in `app.py`, `config.py`, `db.py`, `auth_utils.py`, `queries.py` and `routes/`. Pages are in `templates/`, styling and charts in `static/`, and the database in `sql/`. |
| List of files and what's in each | `README.md`, section **Files** |
| Use cases and the queries each one runs | `USE_CASES.md`, grouped by Public, Customer, Booking agent and Airline staff, plus the triggers |
| Setup instructions | `README.md`, section **Setup** |
| Database tables | `sql/schema.sql` (tables, triggers and stored procedures) |
| Sample data | `sql/sample_data.sql` (all the accounts below, flights and tickets) |

---

## 2. How to run it

Requires MySQL and Python 3.9+. From the project folder:

```bash
mysql -u root -p -e "CREATE DATABASE IF NOT EXISTS air_ticket"
mysql -u root -p air_ticket < sql/schema.sql
mysql -u root -p air_ticket < sql/sample_data.sql
pip install -r requirements.txt
python app.py
```

Open **http://127.0.0.1:5001**. (The app uses port 5001 because on Macs, AirPlay Receiver takes port 5000 and the browser shows "Access to 127.0.0.1 was denied – HTTP ERROR 403".) If MySQL's root user has a password, start the app with
`DB_PASSWORD=yourpassword python app.py`.

All sample dates are relative to when `sample_data.sql` is loaded, so there are always past flights for the
reports and upcoming flights to buy. Loading `schema.sql` and then `sample_data.sql` again resets everything.

---

## 3. How to log in

1. Click **Log in** at the top right.
2. Choose the account type in **"I am a"**: Customer, Booking agent or Airline staff.
3. Enter the email (customers and agents) or username (staff), and the password.

**Every sample account's password is `password`.**

Log out with **Log out** at the top right.

---

## 4. Accounts

### Demo accounts (2 customers, 1 agent, and 3 airline staff: admin, operator, normal staff)

| Requested | Login | Type to choose | Password | Notes |
|---|---|---|---|---|
| Customer 1 | `alice@example.com` | Customer | `password` | Has past and upcoming flights and spending history |
| Customer 2 | `bob@example.com` | Customer | `password` | Has past and upcoming flights and spending history |
| Agent | `agent1@example.com` | Booking agent | `password` | Works for China Eastern and Air China |
| Admin | `ce_admin` | Airline staff | `password` | China Eastern, **Admin + Operator** permissions |
| Operator | `ce_operator` | Airline staff | `password` | China Eastern, **Operator** only (can change flight status, can't create things) |
| Normal staff | `ce_staff` | Airline staff | `password` | China Eastern, **no permissions** |

### All other sample accounts (password `password` for all)

| Type | Login | Notes |
|---|---|---|
| Airline staff | `ca_admin` | Air China, Admin + Operator |
| Airline staff | `dl_admin` | Delta, Admin + Operator |
| Booking agent | `agent2@example.com` | Works for Delta |
| Booking agent | `agent3@example.com` | Works for **no airline**, so can't buy tickets until an Admin adds them |
| Booking agent | `agent4@example.com` | China Eastern and Air China |
| Booking agent | `agent5@example.com`, `agent6@example.com`, `agent7@example.com` | China Eastern |
| Booking agent | `agent8@example.com` | China Eastern and Delta |
| Customer | `carol@example.com`, `david@example.com`, `emma@example.com`, `frank@example.com` | |

### What each permission allows

| | No permission (`ce_staff`) | Operator (`ce_operator`) | Admin (`ce_admin`) |
|---|---|---|---|
| View flights, passengers, reports, top agents, frequent customers, revenue, destinations | ✓ | ✓ | ✓ |
| Change flight status | — | ✓ | ✓ (also has Operator) |
| Create flights, add airplanes, add airports, grant permissions, add booking agents | — | — | ✓ |

Staff only ever see and change **their own airline's** data.

### Useful sample data

- **Airlines:** China Eastern, Air China, Delta
- **Airports:** PVG and SHA (Shanghai), PEK (Beijing), CAN (Guangzhou), JFK (New York), LAX (Los Angeles)
- **China Eastern airplanes:** #1 (180 seats), #2 (250 seats), #3 (**3 seats**)
- **China Eastern flight 205** (PVG → LAX, in 2 days) uses airplane #3 and is **already full (3/3)**
- **Good search example:** From `Shanghai` To `Beijing` finds China Eastern flight 201 (in 3 days)

---

## 5. Demo test list — step by step

### 1. Register an account and log in
1. Click **Register** at the top right.
2. Choose **Customer**, **Booking agent** or **Airline staff** at the top of the page.
3. Fill in the form and click **Register**. You see *"Registration successful. Please log in."*
4. Log in with the new account, choosing the matching type.

Notes:

- A duplicate email or username is rejected.
- New **staff** start with no permissions. An Admin grants them on **Grant permissions**.
- New **agents** can't sell tickets until an Admin adds them on **Add booking agents**.

### 2. The session is released after logging out
1. Log in as `alice@example.com` and open **My spending** (address `/customer/spending`).
2. Click **Log out**. A "Goodbye" page appears.
3. Paste `http://127.0.0.1:5001/customer/spending` into the address bar again. You're sent to the login page with
   *"Please log in with a customer account to use that page."*

Logout runs `session.clear()`, and every page checks the session on the server. See `README.md` → **Security**.

### 3. Staff cannot create a new airport
1. Log in as `ce_staff` (Airline staff). The home page shows no **Administration** links.
2. Type `http://127.0.0.1:5001/staff/airports` in the address bar.
3. You're sent back to the home page with *You need the "Admin" permission to do that.*

The permission is read from the database on every request, so typing the address directly doesn't get around it.
`ce_operator` is refused the same way.

### 4. Admin creates a new airport
1. Log in as `ce_admin` → **Add an airport**.
2. Enter `CTU` and `Chengdu` → **Add airport**.
3. You see *"Airport CTU (Chengdu) added."*, and CTU appears in the list below.

### 5. Build / add a new airplane
1. As `ce_admin` → **Add an airplane**.
2. Enter ID `10` and **1** seat (a tiny plane makes step 8 easy to show) → **Add airplane**.
3. The confirmation page lists **all China Eastern airplanes**, with the new one highlighted.

A duplicate ID for the same airline is rejected.

### 6. Create a new flight
1. As `ce_admin` → **Create a new flight**.
2. For example: flight number `888`, from `CTU`, to `PEK`, departure any future date, arrival later the same day,
   price `900`, airplane `#10 (1 seats)`, status `Upcoming`.
3. Click **Create flight**. You see *"Flight 888 created."* If the departure is within 30 days, it also appears in the list below.

These are rejected:

- arrival not after departure
- the same airport for departure and arrival
- an airplane from another airline
- a flight number that's already used

### 7. Customer / agent purchases tickets
**Customer:**

1. Log in as `alice@example.com` → **Search for flights & purchase tickets**.
2. From `Shanghai`, To `Beijing` → **Search** → **Buy** on flight 201 → confirm.
3. You see *"Ticket #… purchased…"*, and it appears in **My flights**.

**Agent:**

1. Log in as `agent1@example.com` → **Search for flights & purchase tickets for customers**.
2. Search, type `bob@example.com` next to a flight, and click **Buy**.
3. It appears in the agent's **My flights**, and **Commission** goes up.

Agents only see flights of airlines they work for.

### 8. Ticket purchase limits — when tickets cannot be bought

| Scenario | How to show it | Result |
|---|---|---|
| **Flight is full** | Search From `Shanghai` To `Los Angeles`. Flight **205** shows 3/3 seats and **"Sold out"** instead of Buy. Or use the 1-seat flight 888 from step 6: Alice buys the only seat, then Bob tries. | Second purchase: *"Purchase failed: Sorry, that flight is sold out."* |
| **Flight status is In Progress, Arrived or Cancelled** | As `ce_admin` → **Change flight status** → set flight 204 to `Cancelled`. Search From `Shanghai` To `Guangzhou` as a customer. | Flight 204 shows **"Not available"** instead of Buy. Only Upcoming and Delayed flights can be bought. |
| **Flight already departed** | Past flights never appear in search. | Even a direct request is refused: *"That flight has already departed."* |
| **Agent doesn't work for the airline** | Log in as `agent3@example.com` (works for no airline) → Search. | *"You do not work for any airline yet…"*, and no flights can be bought. `agent1` never sees Delta flights. |
| **Agent buys for an unregistered customer** | As `agent1`, type `nobody@example.com` next to a flight → Buy. | *"Purchase failed: No customer is registered with the email nobody@example.com."* |
| **Not logged in** | Log out, then search from the home page. | Results show, but there's no Buy button; buying needs a login. |

The same purchase rules are also enforced **inside MySQL** by the trigger `ticket_before_insert`, as a second
line of defense. To show it, open a MySQL prompt (`mysql -u root -p air_ticket`) and run:
```sql
INSERT INTO ticket (airline_name, flight_num, customer_email) VALUES ('China Eastern', 205, 'david@example.com');
-- ERROR 1644 (45000): Sorry, that flight is sold out.
```

---

## 6. Additional features (bonus points)

### User interface and data visualization
- One consistent design across all pages: navigation bar per user type, cards, tables, coloured status tags,
  and green/red success and error messages.
- Charts, made with Chart.js and bundled in `static/` so they work offline:

| Chart | Where |
|---|---|
| Bar chart of month-by-month spending | Customer → **Track my spending** |
| Bar charts of top 5 customers by tickets and by commission | Agent → **View top customers** |
| Bar chart of tickets sold per month | Staff → **Ticket sales reports** |
| Pie charts of direct vs. indirect revenue, last month and last year | Staff → **Revenue: direct vs. indirect** |

### Security
| Concern | How it's handled | Where |
|---|---|---|
| Stored passwords | MD5 hashes, never plain text (computed with Python's `hashlib`) | `auth_utils.py`, `routes/auth.py` |
| SQL injection | Every query passes user input as `%s` parameters, never pasted into SQL | `db.py`, all of `routes/` |
| Sessions | Signed session cookie, cleared on logout. Every page checks the session and that the account still exists | `auth_utils.py` (`login_required`) |
| Bypassing the UI with hand-made requests | Permissions, the staff member's airline and the agent's airlines are re-checked in the database on every request | `auth_utils.py`, `routes/staff.py`, `routes/agent.py` |
| Two people buying the last seat at once | The flight row is locked during the purchase (`SELECT … FOR UPDATE`) | `queries.py` (`purchase_ticket`) |
| Bad data written directly to the database | Triggers in MySQL itself (below) | `sql/schema.sql` |

### Triggers and stored procedures (all in `sql/schema.sql`)
| Name | What it does |
|---|---|
| Trigger `ticket_before_insert` | Refuses tickets for full, departed or non-bookable flights, and for agents who don't work for the airline |
| Triggers `flight_before_insert` / `flight_before_update` | Refuse flights that arrive before they depart, or that depart from and arrive at the same airport |
| Procedure `agent_commission` | Calculates an agent's tickets, commission and average. Used by Agent → **View my commission** |
| Procedure `airline_revenue_split` | Calculates direct vs. indirect revenue. Used by Staff → **Revenue** |

### Other additions beyond the required use cases
- **Full list of all booking agents** for the airline, with their sales and commission, below the top-5 lists (Staff → **Top booking agents**).
- **Passenger list for each flight:** the **Customers** link on every row of Staff → **View my airline's flights**.
- **Only Upcoming and Delayed flights can be bought**, enforced in the app and in the database.
- **Seat count** ("sold / seats") shown on every flight list.
- **My flights filters:** upcoming, past or all, plus date range, source, destination, and customer (for agents).
- **Flight status lookup** by departure or arrival date, with an optional airline.
- **Booking agent IDs** assigned automatically at registration.
- **Form validation** with clear error messages: email format, matching passwords, valid dates, duplicates.
- **Sample data that never goes stale**, because all dates are relative to when it's loaded.
- **Deployment guide** for hosting the app online (`DEPLOY.md`).
