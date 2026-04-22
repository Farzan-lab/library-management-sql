-- ============================================================
-- Library Management System — Stored Procedures
-- Author : Farzan Momayezi
-- ============================================================
-- Run AFTER 03_triggers_and_views.pgsql

-- ──────────────────────────────────────────────────────────────
-- PROCEDURE 1: Issue a book
-- Validates availability before issuing and updates status atomically
-- Usage: CALL issue_book('IS155', 'C108', '978-0-553-29698-2', 'E104');
-- ──────────────────────────────────────────────────────────────
CREATE OR REPLACE PROCEDURE issue_book(
    p_issued_id        VARCHAR(20),
    p_issued_member_id VARCHAR(20),
    p_issued_book_isbn VARCHAR(20),
    p_issued_emp_id    VARCHAR(20)
)
LANGUAGE plpgsql AS $$
DECLARE
    v_status     VARCHAR(10);
    v_book_title VARCHAR(100);
BEGIN
    SELECT status, book_title
    INTO v_status, v_book_title
    FROM books
    WHERE isbn = p_issued_book_isbn;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Book with ISBN % does not exist.', p_issued_book_isbn;
    END IF;

    IF v_status = 'yes' THEN
        INSERT INTO issued (issued_id, issued_member_id, issued_date,
                            issued_book_isbn, issued_emp_id, issued_book_name)
        SELECT p_issued_id, p_issued_member_id, CURRENT_DATE,
               p_issued_book_isbn, p_issued_emp_id, book_title
        FROM books WHERE isbn = p_issued_book_isbn;

        -- Note: book status is updated automatically by trg_book_status_on_issue
        RAISE NOTICE 'SUCCESS — "%" issued to member % (issued_id: %)',
                      v_book_title, p_issued_member_id, p_issued_id;
    ELSE
        RAISE NOTICE 'UNAVAILABLE — "%" is currently checked out (isbn: %)',
                      v_book_title, p_issued_book_isbn;
    END IF;
END;
$$;

-- ──────────────────────────────────────────────────────────────
-- PROCEDURE 2: Process a book return
-- Inserts return record and restores book availability
-- Usage: CALL return_book('RS150', 'IS135', 'Good');
-- ──────────────────────────────────────────────────────────────
CREATE OR REPLACE PROCEDURE return_book(
    p_return_id    VARCHAR(20),
    p_issued_id    VARCHAR(20),
    p_book_quality VARCHAR(20) DEFAULT 'Good'
)
LANGUAGE plpgsql AS $$
DECLARE
    v_isbn       VARCHAR(20);
    v_book_title VARCHAR(100);
BEGIN
    SELECT issued_book_isbn, issued_book_name
    INTO v_isbn, v_book_title
    FROM issued
    WHERE issued_id = p_issued_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Issued record % not found.', p_issued_id;
    END IF;

    IF EXISTS (SELECT 1 FROM return_status WHERE issued_id = p_issued_id) THEN
        RAISE EXCEPTION 'Book for issued_id % has already been returned.', p_issued_id;
    END IF;

    INSERT INTO return_status (return_id, issued_id, return_date,
                               return_book_name, return_book_isbn, book_quality)
    VALUES (p_return_id, p_issued_id, CURRENT_DATE,
            v_book_title, v_isbn, p_book_quality);

    -- Note: book status restored automatically by trg_book_status_on_return
    RAISE NOTICE 'SUCCESS — "%" returned (quality: %). Book now available.',
                  v_book_title, p_book_quality;
END;
$$;

-- ──────────────────────────────────────────────────────────────
-- PROCEDURE 3: Soft-delete an issued record
-- Only marks as deleted if book has been returned
-- Usage: CALL soft_delete_issued('IS108');
-- ──────────────────────────────────────────────────────────────
CREATE OR REPLACE PROCEDURE soft_delete_issued(p_issued_id VARCHAR(20))
LANGUAGE plpgsql AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM return_status WHERE issued_id = p_issued_id) THEN
        UPDATE issued SET is_deleted = true WHERE issued_id = p_issued_id;
        RAISE NOTICE 'Record % soft-deleted successfully.', p_issued_id;
    ELSE
        RAISE NOTICE 'Cannot delete % — book has not been returned yet.', p_issued_id;
    END IF;
END;
$$;

-- ──────────────────────────────────────────────────────────────
-- TEST CALLS
-- ──────────────────────────────────────────────────────────────
-- Test issue_book
CALL issue_book('IS155', 'C108', '978-0-553-29698-2', 'E104');  -- available → success
CALL issue_book('IS156', 'C108', '978-0-375-41398-8', 'E104');  -- unavailable → notice

-- Test return_book
CALL return_book('RS138', 'IS135', 'Good');
CALL return_book('RS148', 'IS140', 'Damaged');

-- Test soft_delete_issued
CALL soft_delete_issued('IS108');   -- has return → success
CALL soft_delete_issued('IS106');   -- no return → blocked
