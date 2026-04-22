# 📚 Library Management System — Advanced SQL Project

<div align="center">

![PostgreSQL](https://img.shields.io/badge/PostgreSQL-4169E1?style=for-the-badge&logo=postgresql&logoColor=white)
![PL/pgSQL](https://img.shields.io/badge/PL%2FpgSQL-Procedures_%26_Triggers-336791?style=for-the-badge&logo=postgresql&logoColor=white)
![Entities](https://img.shields.io/badge/Schema-6_Tables-blue?style=for-the-badge)
![Tasks](https://img.shields.io/badge/Queries-20_Tasks-success?style=for-the-badge)
![Status](https://img.shields.io/badge/Status-Complete-brightgreen?style=for-the-badge)

**A production-grade relational database system modelling a real library operation — covering schema design, CRUD, advanced analytics, stored procedures, triggers, and audit logging.**

![Library Banner](library.jpg)

</div>

---

## 📌 Project Overview

| Field | Detail |
|---|---|
| **Database** | PostgreSQL (`library_db`) |
| **Tables** | 6 core + 3 CTAS + 1 audit log |
| **Records** | 35 books · 19 members · 11 employees · 5 branches · 35 issues · 13 returns |
| **Key Skills** | Schema Design · CRUD · Multi-table JOINs · CTEs · Window Functions · Stored Procedures · Triggers · Audit Logging · Soft Deletes · EXPLAIN ANALYZE |
| **Target Role** | Data Analyst / Database Developer / Business Analyst |
| **Difficulty** | Intermediate → Advanced |

This project models a fully operational library system end-to-end. It is structured across five execution files, each building on the last — from schema creation through to production-grade business logic and query performance analysis.

---

## 📁 Repository Structure

```
library-management-sql/
│
├── sql/
│   ├── 01_schema.pgsql              # Table definitions, FK constraints, indexes
│   ├── 02_data_insert.pgsql         # Seed data for all 6 tables
│   ├── 03_triggers_and_views.pgsql  # 3 triggers + 3 analytical views
│   ├── 04_stored_procedures.pgsql   # 3 stored procedures with error handling
│   └── 05_analysis.pgsql            # 20 business tasks + EXPLAIN ANALYZE
│
├── data/
│   ├── books.csv
│   ├── members.csv
│   ├── employees.csv
│   ├── branch.csv
│   ├── issued_status.csv
│   └── return_status.csv
│
├── docs/
│   └── library_erd.png              # Entity Relationship Diagram
│
├── library.jpg
└── README.md
```

---

## 🗺 Entity Relationship Diagram

![ERD](docs/library_erd.png)

---

## 🗂 Database Schema

### Core Tables

```sql
branch      (branch_id PK, manager_id, branch_address, contact_no)
employee    (emp_id PK, emp_name, position, salary, branch_id FK→branch)
member      (member_id PK, member_name, member_address, reg_date)
books       (isbn PK, book_title, category, rental_price, status, author, publisher)
issued      (issued_id PK, issued_member_id FK, issued_book_isbn FK,
             issued_emp_id FK, issued_date, is_deleted)
return_status (return_id PK, issued_id FK, return_date, book_quality)
log_audit   (audit_id PK, member_id, previous_address, new_address,
             change_date, changed_by)
```

### Relationship Map

| Relationship | Cardinality |
|---|---|
| `employee` → `branch` | Many-to-One |
| `issued` → `member` | Many-to-One |
| `issued` → `books` | Many-to-One |
| `issued` → `employee` | Many-to-One |
| `return_status` → `issued` | One-to-One |

### Design Decisions

- `is_deleted BOOLEAN DEFAULT false` on `issued` — **soft delete** pattern; records are never physically removed, only flagged
- `book_quality CHECK (IN ('Good','Damaged','Poor'))` on `return_status` — constrained enum for condition tracking
- `status CHECK (IN ('yes','no'))` on `books` — managed automatically by triggers, not application code
- `changed_by TEXT DEFAULT CURRENT_USER` on `log_audit` — captures the database user for compliance trails
- **6 performance indexes** on foreign keys and `issued_date` — supports efficient JOIN and date-range queries

---

## ⚡ Triggers (Automatic Business Logic)

Three triggers enforce data integrity without requiring application-level code.

### Trigger 1 — Automatic Audit Logging
Fires after any `UPDATE` to `member_address`. No manual `BEGIN/COMMIT` needed.

```sql
CREATE OR REPLACE FUNCTION fn_audit_member_address()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    INSERT INTO log_audit (member_id, previous_address, new_address, change_date, changed_by)
    VALUES (OLD.member_id, OLD.member_address, NEW.member_address, CURRENT_DATE, CURRENT_USER);
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_audit_member_address
AFTER UPDATE OF member_address ON member
FOR EACH ROW EXECUTE FUNCTION fn_audit_member_address();
```

### Trigger 2 — Auto-update Book Status on Issue
Sets `status = 'no'` when any row is inserted into `issued`.

### Trigger 3 — Auto-restore Book Status on Return
Sets `status = 'yes'` when any row is inserted into `return_status`.

---

## 🔧 Stored Procedures (PL/pgSQL)

Three procedures handle the core transactional operations with full error handling.

### Procedure 1 · `issue_book` — Availability-Checked Issuance

```sql
CALL issue_book('IS155', 'C108', '978-0-553-29698-2', 'E104');
-- → SUCCESS: "The Catcher in the Rye" issued to member C108
-- → NOTICE if unavailable, EXCEPTION if ISBN not found
```

### Procedure 2 · `return_book` — Guarded Return Processing

```sql
CALL return_book('RS138', 'IS135', 'Good');
-- → Inserts return record, restores book availability via trigger
-- → EXCEPTION if already returned or record not found
```

### Procedure 3 · `soft_delete_issued` — Conditional Soft Delete

```sql
CALL soft_delete_issued('IS108');
-- → Sets is_deleted = true only if book has been returned
-- → NOTICE if book is still outstanding (delete blocked)
```

---

## 📊 Analytical Views

Three pre-built views for recurring reporting queries.

| View | Description |
|---|---|
| `v_active_issues` | All unreturned issues with member, book, employee, and days held |
| `v_overdue_members` | Members past 30 days with calculated fine ($0.50/day) |
| `v_branch_performance` | Per-branch: issues, returns, outstanding, revenue |

```sql
-- Examples
SELECT * FROM v_overdue_members ORDER BY fine_usd DESC;
SELECT * FROM v_branch_performance ORDER BY total_revenue DESC;
```

---

## 📋 Business Analysis Tasks (20 Queries)

### Section 1 — CRUD Operations

| Task | Description | Key Technique |
|---|---|---|
| 1 | Insert new book record | `INSERT` |
| 2 | Retrieve books issued by employee E101 | `WHERE` filter |
| 3 | Members with more than one issuance | `GROUP BY` + `HAVING` |
| 4 | List all unreturned books | `LEFT JOIN` + NULL check |

### Section 2 — CTAS (Create Table As Select)

| Task | Output Table | Description |
|---|---|---|
| 5 | `book_issue_summary` | Issue count per book (FULL OUTER JOIN) |
| 6 | `expensive_books` | Books with rental > $7.00 |
| 7 | `active_members` | Members who borrowed in last 2 months |
| 8 | `branch_reports` | Per-branch revenue & return metrics |
| 9 | `overdue_fines` | Per-member fine totals at $0.50/day |

### Section 3 — Advanced Analytics

**Task 10 · Employee Ranking — Dual Window Functions**
```sql
SELECT
    e.emp_id, e.emp_name, e.position, br.branch_id,
    COUNT(i.issued_id)                                       AS total_processed,
    RANK() OVER (ORDER BY COUNT(i.issued_id) DESC)           AS overall_rank,
    RANK() OVER (PARTITION BY br.branch_id
                 ORDER BY COUNT(i.issued_id) DESC)           AS rank_within_branch
FROM employee e
JOIN branch br ON br.branch_id = e.branch_id
LEFT JOIN issued i ON i.issued_emp_id = e.emp_id AND i.is_deleted = false
GROUP BY e.emp_id, e.emp_name, e.position, br.branch_id;
```

**Task 11 · Above-Average Issuers — CTE Chain**
```sql
WITH member_totals AS (
    SELECT issued_member_id, COUNT(*) AS total_issued
    FROM issued WHERE is_deleted = false
    GROUP BY issued_member_id
),
fleet_average AS (
    SELECT ROUND(AVG(total_issued), 2) AS avg_issued FROM member_totals
)
SELECT mt.issued_member_id, m.member_name, mt.total_issued, fa.avg_issued
FROM member_totals mt
JOIN member m ON m.member_id = mt.issued_member_id
CROSS JOIN fleet_average fa
WHERE mt.total_issued > fa.avg_issued;
```

**Task 12 · Category Inventory Stats** — `MIN/AVG/MAX` + `FILTER (WHERE …)` aggregation

**Task 13 · Monthly Revenue Trend** — `DATE_TRUNC` time-series aggregation

**Task 14 · Overdue Fine Report** — multi-table JOIN with `GREATEST()` guard

**Task 15 · Top Employees per Branch** — `RANK() OVER (PARTITION BY …)` with CTE filter

**Task 16 · Recently Registered Members** — `INTERVAL` date arithmetic

**Task 17 · Employee × Manager Cross-reference** — self-JOIN on `employee`

**Task 18 · Damaged Book Returns** — `FILTER` + `GROUP BY` on `book_quality`

**Task 19 · Revenue by Category** — JOIN aggregation

**Task 20 · Running Issue Count per Member** — `COUNT() OVER (PARTITION BY … ORDER BY …)`

### Section 4 — Query Performance

```sql
EXPLAIN ANALYZE
SELECT i.issued_member_id, m.member_name, b.book_title, ...
FROM issued i
JOIN member m ...
JOIN books  b ...
LEFT JOIN return_status rs ...
WHERE rs.return_date IS NULL
  AND (CURRENT_DATE - i.issued_date) > 30;
```
Execution plans for complex queries are documented to demonstrate awareness of index usage and query cost.

---

## 🛠 SQL Skills Demonstrated

| Skill | Files |
|---|---|
| DDL: `CREATE TABLE`, `ALTER TABLE`, constraints, `CHECK` | `01_schema` |
| Performance: `CREATE INDEX` (6 indexes) | `01_schema` |
| DML: `INSERT`, `UPDATE`, soft `DELETE` | `02_data_insert`, `05_analysis` |
| `LEFT JOIN`, `INNER JOIN`, `FULL OUTER JOIN`, self-join | `05_analysis` |
| `GROUP BY`, `HAVING`, `ORDER BY` | `05_analysis` |
| `FILTER (WHERE …)` conditional aggregation | `05_analysis` |
| `WITH` CTEs + `CROSS JOIN` | `05_analysis` |
| `RANK() OVER (PARTITION BY … ORDER BY …)` | `05_analysis` |
| `COUNT() OVER (PARTITION BY … ORDER BY …)` running total | `05_analysis` |
| `DATE_TRUNC`, `INTERVAL`, `CURRENT_DATE`, `GREATEST()` | `05_analysis` |
| `TO_CHAR` formatting | `05_analysis` |
| `CTAS` (5 derived tables) | `05_analysis` |
| Analytical `VIEW` (3 views) | `03_triggers_and_views` |
| `TRIGGER` + `FUNCTION` — 3 triggers | `03_triggers_and_views` |
| `PL/pgSQL` stored procedures with `RAISE EXCEPTION / NOTICE` | `04_stored_procedures` |
| Soft delete pattern (`is_deleted` flag) | `01_schema`, `04_stored_procedures` |
| Audit logging with `CURRENT_USER` | `01_schema`, `03_triggers_and_views` |
| `EXPLAIN ANALYZE` query profiling | `05_analysis` |

---

## 🚀 How to Run

```bash
# 1. Clone the repository
git clone https://github.com/Farzan-lab/library-management-sql.git
cd library-management-sql

# 2. Create the database
psql -U postgres -c "CREATE DATABASE library_db;"

# 3. Run files in order
psql -U postgres -d library_db -f sql/01_schema.pgsql
psql -U postgres -d library_db -f sql/02_data_insert.pgsql
psql -U postgres -d library_db -f sql/03_triggers_and_views.pgsql
psql -U postgres -d library_db -f sql/04_stored_procedures.pgsql
psql -U postgres -d library_db -f sql/05_analysis.pgsql

# 4. Verify installation
psql -U postgres -d library_db -c "\dt"
psql -U postgres -d library_db -c "SELECT * FROM v_branch_performance;"
```

---

## 👤 Author

**Farzan Momayezi** · Master's Student in Data Science

[![LinkedIn](https://img.shields.io/badge/LinkedIn-0077B5?style=for-the-badge&logo=linkedin&logoColor=white)](https://www.linkedin.com/in/farzan-momayezi-3618aa206)
[![GitHub](https://img.shields.io/badge/GitHub-171515?style=for-the-badge&logo=github&logoColor=white)](https://github.com/Farzan-lab)
[![Email](https://img.shields.io/badge/Gmail-D14836?style=for-the-badge&logo=gmail&logoColor=white)](mailto:farzanmomayezi@gmail.com)

---

⭐ *If this project was useful, a star on the repository is always appreciated.*
