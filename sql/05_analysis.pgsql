-- ============================================================
-- Library Management System — Business Analysis Queries
-- Author : Farzan Momayezi
-- ============================================================
-- Run AFTER 04_stored_procedures.pgsql

-- ══════════════════════════════════════════════════════════════
-- SECTION 1: CRUD OPERATIONS
-- ══════════════════════════════════════════════════════════════

-- Task 1 · Add a new book record
INSERT INTO books (isbn, book_title, category, rental_price, status, author, publisher)
VALUES ('978-1-60129-456-2', 'To Kill a Mockingbird', 'Classic', 6.00, 'yes',
        'Harper Lee', 'J.B. Lippincott & Co.');

-- Task 2 · Retrieve all books issued by a specific employee
SELECT * FROM issued WHERE issued_emp_id = 'E101' AND is_deleted = false;

-- Task 3 · Members who have issued more than one book
SELECT issued_member_id, COUNT(*) AS total_issued
FROM issued
WHERE is_deleted = false
GROUP BY issued_member_id
HAVING COUNT(*) > 1
ORDER BY total_issued DESC;

-- Task 4 · Retrieve unreturned books
SELECT i.issued_id, m.member_name, b.book_title, i.issued_date
FROM issued AS i
LEFT JOIN return_status AS rs ON rs.issued_id = i.issued_id
JOIN member m ON m.member_id = i.issued_member_id
JOIN books  b ON b.isbn      = i.issued_book_isbn
WHERE rs.return_id IS NULL AND i.is_deleted = false;


-- ══════════════════════════════════════════════════════════════
-- SECTION 2: CTAS (CREATE TABLE AS SELECT)
-- ══════════════════════════════════════════════════════════════

-- Task 5 · Book issue frequency summary table
DROP TABLE IF EXISTS book_issue_summary;
CREATE TABLE book_issue_summary AS
SELECT
    b.isbn,
    b.book_title,
    b.category,
    b.rental_price,
    COUNT(i.issued_id) AS issue_count
FROM books b
LEFT JOIN issued i ON b.isbn = i.issued_book_isbn AND i.is_deleted = false
GROUP BY b.isbn, b.book_title, b.category, b.rental_price
ORDER BY issue_count DESC;

SELECT * FROM book_issue_summary;

-- Task 6 · Expensive books table (rental_price > $7.00)
DROP TABLE IF EXISTS expensive_books;
CREATE TABLE expensive_books AS
SELECT * FROM books WHERE rental_price > 7.00;

SELECT * FROM expensive_books;

-- Task 7 · Active members (issued in the last 2 months)
DROP TABLE IF EXISTS active_members;
CREATE TABLE active_members AS
SELECT *
FROM member
WHERE member_id IN (
    SELECT DISTINCT issued_member_id
    FROM issued
    WHERE issued_date >= CURRENT_DATE - INTERVAL '2 months'
      AND is_deleted = false
);

SELECT * FROM active_members;

-- Task 8 · Branch performance report table
DROP TABLE IF EXISTS branch_reports;
CREATE TABLE branch_reports AS
SELECT
    br.branch_id,
    br.branch_address,
    e_mgr.emp_name                     AS manager_name,
    COUNT(DISTINCT i.issued_id)        AS total_books_issued,
    COUNT(DISTINCT rs.return_id)       AS total_books_returned,
    ROUND(SUM(b.rental_price), 2)      AS total_revenue
FROM branch br
JOIN employee   e     ON e.branch_id     = br.branch_id
JOIN employee   e_mgr ON e_mgr.emp_id   = br.manager_id
LEFT JOIN issued i    ON i.issued_emp_id = e.emp_id AND i.is_deleted = false
LEFT JOIN return_status rs ON rs.issued_id = i.issued_id
LEFT JOIN books b ON b.isbn = i.issued_book_isbn
GROUP BY br.branch_id, br.branch_address, e_mgr.emp_name;

SELECT * FROM branch_reports ORDER BY total_revenue DESC;

-- Task 9 · Overdue fines table ($0.50 per day after 30-day window)
DROP TABLE IF EXISTS overdue_fines;
CREATE TABLE overdue_fines AS
SELECT
    m.member_id,
    m.member_name,
    COUNT(*)                                                    AS overdue_books,
    SUM(CURRENT_DATE - i.issued_date - 30)                     AS total_overdue_days,
    ROUND(SUM((CURRENT_DATE - i.issued_date - 30) * 0.50), 2)  AS total_fine_usd
FROM issued i
JOIN member m ON m.member_id = i.issued_member_id
LEFT JOIN return_status rs ON rs.issued_id = i.issued_id
WHERE rs.return_date IS NULL
  AND (CURRENT_DATE - i.issued_date) > 30
  AND i.is_deleted = false
GROUP BY m.member_id, m.member_name;

SELECT * FROM overdue_fines ORDER BY total_fine_usd DESC;


-- ══════════════════════════════════════════════════════════════
-- SECTION 3: ADVANCED ANALYTICS
-- ══════════════════════════════════════════════════════════════

-- Task 10 · Employee ranking by books processed  [WINDOW FUNCTION]
SELECT
    e.emp_id,
    e.emp_name,
    e.position,
    br.branch_id,
    COUNT(i.issued_id)                              AS total_processed,
    RANK()   OVER (ORDER BY COUNT(i.issued_id) DESC) AS overall_rank,
    RANK()   OVER (PARTITION BY br.branch_id
                   ORDER BY COUNT(i.issued_id) DESC) AS rank_within_branch
FROM employee e
JOIN branch br ON br.branch_id = e.branch_id
LEFT JOIN issued i ON i.issued_emp_id = e.emp_id AND i.is_deleted = false
GROUP BY e.emp_id, e.emp_name, e.position, br.branch_id;

-- Task 11 · Members issuing above-average books  [CTE CHAIN]
WITH member_totals AS (
    SELECT issued_member_id, COUNT(*) AS total_issued
    FROM issued
    WHERE is_deleted = false
    GROUP BY issued_member_id
),
fleet_average AS (
    SELECT ROUND(AVG(total_issued), 2) AS avg_issued FROM member_totals
)
SELECT
    mt.issued_member_id,
    m.member_name,
    mt.total_issued,
    fa.avg_issued
FROM member_totals mt
JOIN member m ON m.member_id = mt.issued_member_id
CROSS JOIN fleet_average fa
WHERE mt.total_issued > fa.avg_issued
ORDER BY mt.total_issued DESC;

-- Task 12 · Category inventory & pricing statistics
SELECT
    category,
    COUNT(*)                               AS total_books,
    TO_CHAR(MIN(rental_price), 'FM$9.99') AS min_price,
    TO_CHAR(AVG(rental_price), 'FM$9.99') AS avg_price,
    TO_CHAR(MAX(rental_price), 'FM$9.99') AS max_price,
    COUNT(*) FILTER (WHERE status = 'yes')  AS available,
    COUNT(*) FILTER (WHERE status = 'no')   AS checked_out
FROM books
GROUP BY category
ORDER BY total_books DESC;

-- Task 13 · Monthly rental revenue trend
SELECT
    TO_CHAR(DATE_TRUNC('month', i.issued_date), 'YYYY-MM') AS month,
    COUNT(i.issued_id)                                       AS books_issued,
    ROUND(SUM(b.rental_price), 2)                            AS monthly_revenue
FROM issued i
JOIN books b ON b.isbn = i.issued_book_isbn
WHERE i.is_deleted = false
GROUP BY DATE_TRUNC('month', i.issued_date)
ORDER BY DATE_TRUNC('month', i.issued_date);

-- Task 14 · Overdue members detail report  [MULTI-JOIN]
SELECT
    i.issued_member_id,
    m.member_name,
    b.book_title,
    i.issued_date,
    CURRENT_DATE - i.issued_date                          AS days_held,
    GREATEST(CURRENT_DATE - i.issued_date - 30, 0)       AS overdue_days,
    ROUND(GREATEST(CURRENT_DATE - i.issued_date - 30, 0) * 0.50, 2) AS fine_usd
FROM issued AS i
JOIN member m ON m.member_id = i.issued_member_id
JOIN books  b ON b.isbn      = i.issued_book_isbn
LEFT JOIN return_status rs ON rs.issued_id = i.issued_id
WHERE rs.return_date IS NULL
  AND (CURRENT_DATE - i.issued_date) > 30
  AND i.is_deleted = false
ORDER BY overdue_days DESC;

-- Task 15 · Top 3 employees by books processed per branch  [WINDOW FUNCTION]
WITH ranked AS (
    SELECT
        e.emp_name,
        br.branch_id,
        br.branch_address,
        COUNT(i.issued_id)                                     AS books_processed,
        RANK() OVER (PARTITION BY br.branch_id
                     ORDER BY COUNT(i.issued_id) DESC)         AS branch_rank
    FROM employee e
    JOIN branch br ON br.branch_id = e.branch_id
    LEFT JOIN issued i ON i.issued_emp_id = e.emp_id AND i.is_deleted = false
    GROUP BY e.emp_name, br.branch_id, br.branch_address
)
SELECT * FROM ranked WHERE branch_rank <= 3;

-- Task 16 · Members who registered in the last 180 days
SELECT member_id, member_name, reg_date,
       CURRENT_DATE - reg_date AS days_since_joining
FROM member
WHERE reg_date >= CURRENT_DATE - INTERVAL '180 days'
ORDER BY reg_date DESC;

-- Task 17 · Employee + branch manager cross-reference  [SELF-JOIN]
SELECT
    e1.emp_id,
    e1.emp_name,
    e1.position,
    TO_CHAR(e1.salary, 'FM$999,999') AS salary,
    br.branch_address,
    e2.emp_name AS branch_manager
FROM employee e1
JOIN branch   br ON br.branch_id = e1.branch_id
JOIN employee e2 ON e2.emp_id    = br.manager_id
ORDER BY br.branch_id, e1.emp_name;

-- Task 18 · Damaged book returns analysis  [FILTER + GROUP]
SELECT
    m.member_name,
    b.book_title,
    COUNT(*) AS damaged_returns
FROM return_status rs
JOIN issued   i ON i.issued_id   = rs.issued_id
JOIN member   m ON m.member_id   = i.issued_member_id
JOIN books    b ON b.isbn        = i.issued_book_isbn
WHERE rs.book_quality = 'Damaged'
GROUP BY m.member_name, b.book_title
ORDER BY damaged_returns DESC;

-- Task 19 · Total rental income by category  [JOIN + AGGREGATE]
SELECT
    b.category,
    COUNT(i.issued_id)              AS times_issued,
    ROUND(SUM(b.rental_price), 2)   AS total_revenue
FROM issued i
JOIN books b ON b.isbn = i.issued_book_isbn
WHERE i.is_deleted = false
GROUP BY b.category
ORDER BY total_revenue DESC;

-- Task 20 · Books issued per member with running total  [WINDOW FUNCTION]
SELECT
    m.member_name,
    b.book_title,
    i.issued_date,
    COUNT(i.issued_id) OVER (PARTITION BY i.issued_member_id
                             ORDER BY i.issued_date) AS running_book_count
FROM issued i
JOIN member m ON m.member_id = i.issued_member_id
JOIN books  b ON b.isbn      = i.issued_book_isbn
WHERE i.is_deleted = false
ORDER BY i.issued_member_id, i.issued_date;


-- ══════════════════════════════════════════════════════════════
-- SECTION 4: QUERY PERFORMANCE ANALYSIS
-- ══════════════════════════════════════════════════════════════

-- View execution plan for the overdue members query
EXPLAIN ANALYZE
SELECT
    i.issued_member_id,
    m.member_name,
    b.book_title,
    CURRENT_DATE - i.issued_date AS days_held
FROM issued i
JOIN member m ON m.member_id = i.issued_member_id
JOIN books  b ON b.isbn      = i.issued_book_isbn
LEFT JOIN return_status rs ON rs.issued_id = i.issued_id
WHERE rs.return_date IS NULL
  AND (CURRENT_DATE - i.issued_date) > 30
  AND i.is_deleted = false;
