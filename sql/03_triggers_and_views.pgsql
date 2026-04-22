-- ============================================================
-- Library Management System — Triggers & Views
-- Author : Farzan Momayezi
-- ============================================================
-- Run AFTER 02_data_insert.pgsql

-- ──────────────────────────────────────────────────────────────
-- TRIGGER 1: Auto-audit member address changes
-- Fires automatically whenever member_address is updated
-- ──────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION fn_audit_member_address()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    INSERT INTO log_audit (member_id, previous_address, new_address, change_date, changed_by)
    VALUES (OLD.member_id, OLD.member_address, NEW.member_address, CURRENT_DATE, CURRENT_USER);
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_audit_member_address ON member;
CREATE TRIGGER trg_audit_member_address
AFTER UPDATE OF member_address ON member
FOR EACH ROW
EXECUTE FUNCTION fn_audit_member_address();

-- Test the trigger
UPDATE member SET member_address = '123 New Street, New City, NY 10001' WHERE member_id = 'C101';
SELECT * FROM log_audit;


-- ──────────────────────────────────────────────────────────────
-- TRIGGER 2: Auto-update book status when issued
-- Sets status = 'no' automatically on INSERT to issued
-- ──────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION fn_auto_update_book_status_on_issue()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    UPDATE books SET status = 'no' WHERE isbn = NEW.issued_book_isbn;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_book_status_on_issue ON issued;
CREATE TRIGGER trg_book_status_on_issue
AFTER INSERT ON issued
FOR EACH ROW
EXECUTE FUNCTION fn_auto_update_book_status_on_issue();


-- ──────────────────────────────────────────────────────────────
-- TRIGGER 3: Auto-restore book status on return
-- Sets status = 'yes' automatically on INSERT to return_status
-- ──────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION fn_auto_restore_book_status_on_return()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
    v_isbn VARCHAR(20);
BEGIN
    SELECT issued_book_isbn INTO v_isbn
    FROM issued WHERE issued_id = NEW.issued_id;

    UPDATE books SET status = 'yes' WHERE isbn = v_isbn;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_book_status_on_return ON return_status;
CREATE TRIGGER trg_book_status_on_return
AFTER INSERT ON return_status
FOR EACH ROW
EXECUTE FUNCTION fn_auto_restore_book_status_on_return();


-- ──────────────────────────────────────────────────────────────
-- VIEWS: Pre-built analytical views
-- ──────────────────────────────────────────────────────────────

-- View 1: All currently active (unreturned) issues
CREATE OR REPLACE VIEW v_active_issues AS
SELECT
    i.issued_id,
    i.issued_date,
    m.member_id,
    m.member_name,
    b.book_title,
    b.category,
    b.rental_price,
    e.emp_name          AS issued_by,
    CURRENT_DATE - i.issued_date AS days_held
FROM issued i
JOIN member   m ON m.member_id = i.issued_member_id
JOIN books    b ON b.isbn      = i.issued_book_isbn
JOIN employee e ON e.emp_id    = i.issued_emp_id
WHERE i.is_deleted = false
  AND NOT EXISTS (
      SELECT 1 FROM return_status r WHERE r.issued_id = i.issued_id
  );

-- View 2: Overdue members (> 30 days, not yet returned)
CREATE OR REPLACE VIEW v_overdue_members AS
SELECT
    m.member_id,
    m.member_name,
    b.book_title,
    i.issued_date,
    CURRENT_DATE - i.issued_date          AS days_held,
    (CURRENT_DATE - i.issued_date - 30)   AS overdue_days,
    ROUND((CURRENT_DATE - i.issued_date - 30) * 0.50, 2) AS fine_usd
FROM issued i
JOIN member m ON m.member_id = i.issued_member_id
JOIN books  b ON b.isbn      = i.issued_book_isbn
LEFT JOIN return_status rs ON rs.issued_id = i.issued_id
WHERE rs.return_date IS NULL
  AND (CURRENT_DATE - i.issued_date) > 30
  AND i.is_deleted = false;

-- View 3: Branch performance summary
CREATE OR REPLACE VIEW v_branch_performance AS
SELECT
    br.branch_id,
    br.branch_address,
    e_mgr.emp_name                   AS manager_name,
    COUNT(DISTINCT i.issued_id)      AS total_books_issued,
    COUNT(DISTINCT rs.return_id)     AS total_books_returned,
    COUNT(DISTINCT i.issued_id)
        - COUNT(DISTINCT rs.return_id) AS currently_outstanding,
    ROUND(SUM(b.rental_price), 2)    AS total_revenue
FROM branch br
LEFT JOIN employee   e     ON e.branch_id      = br.branch_id
LEFT JOIN employee   e_mgr ON e_mgr.emp_id     = br.manager_id
LEFT JOIN issued     i     ON i.issued_emp_id  = e.emp_id AND i.is_deleted = false
LEFT JOIN return_status rs ON rs.issued_id     = i.issued_id
LEFT JOIN books      b     ON b.isbn           = i.issued_book_isbn
GROUP BY br.branch_id, br.branch_address, e_mgr.emp_name;
