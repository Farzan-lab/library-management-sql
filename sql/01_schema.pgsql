-- ============================================================
-- Library Management System — Schema Definition
-- Author : Farzan Momayezi
-- Database: library_db
-- ============================================================

CREATE DATABASE library_db;
\c library_db

-- ──────────────────────────────────────────────────────────────
-- 1. BRANCH
-- ──────────────────────────────────────────────────────────────
DROP TABLE IF EXISTS branch CASCADE;
CREATE TABLE branch (
    branch_id      VARCHAR(20)  PRIMARY KEY,
    manager_id     VARCHAR(20),
    branch_address VARCHAR(100),
    contact_no     VARCHAR(15)
);

-- ──────────────────────────────────────────────────────────────
-- 2. EMPLOYEE
-- ──────────────────────────────────────────────────────────────
DROP TABLE IF EXISTS employee CASCADE;
CREATE TABLE employee (
    emp_id    VARCHAR(20)    PRIMARY KEY,
    emp_name  VARCHAR(100)   NOT NULL,
    position  VARCHAR(50),
    salary    DECIMAL(10, 2) CHECK (salary >= 0),
    branch_id VARCHAR(20),
    FOREIGN KEY (branch_id) REFERENCES branch(branch_id)
);

-- ──────────────────────────────────────────────────────────────
-- 3. MEMBER
-- ──────────────────────────────────────────────────────────────
DROP TABLE IF EXISTS member CASCADE;
CREATE TABLE member (
    member_id      VARCHAR(20)  PRIMARY KEY,
    member_name    VARCHAR(100) NOT NULL,
    member_address VARCHAR(200),
    reg_date       DATE         DEFAULT CURRENT_DATE
);

-- ──────────────────────────────────────────────────────────────
-- 4. BOOKS
-- ──────────────────────────────────────────────────────────────
DROP TABLE IF EXISTS books CASCADE;
CREATE TABLE books (
    isbn         VARCHAR(20)    PRIMARY KEY,
    book_title   VARCHAR(100)   NOT NULL,
    category     VARCHAR(50),
    rental_price DECIMAL(10, 2) CHECK (rental_price >= 0),
    status       VARCHAR(10)    DEFAULT 'yes' CHECK (status IN ('yes', 'no')),
    author       VARCHAR(100),
    publisher    VARCHAR(100)
);

-- ──────────────────────────────────────────────────────────────
-- 5. ISSUED STATUS
-- ──────────────────────────────────────────────────────────────
DROP TABLE IF EXISTS issued CASCADE;
CREATE TABLE issued (
    issued_id        VARCHAR(20)  PRIMARY KEY,
    issued_member_id VARCHAR(20),
    issued_book_name VARCHAR(100),
    issued_date      DATE         DEFAULT CURRENT_DATE,
    issued_book_isbn VARCHAR(20),
    issued_emp_id    VARCHAR(20),
    is_deleted       BOOLEAN      DEFAULT false,          -- soft-delete flag
    FOREIGN KEY (issued_member_id) REFERENCES member(member_id),
    FOREIGN KEY (issued_book_isbn) REFERENCES books(isbn),
    FOREIGN KEY (issued_emp_id)    REFERENCES employee(emp_id)
);

-- ──────────────────────────────────────────────────────────────
-- 6. RETURN STATUS
-- ──────────────────────────────────────────────────────────────
DROP TABLE IF EXISTS return_status CASCADE;
CREATE TABLE return_status (
    return_id        VARCHAR(20) PRIMARY KEY,
    issued_id        VARCHAR(20),
    return_book_name VARCHAR(100),
    return_date      DATE        DEFAULT CURRENT_DATE,
    return_book_isbn VARCHAR(20),
    book_quality     VARCHAR(20) DEFAULT 'Good' CHECK (book_quality IN ('Good', 'Damaged', 'Poor')),
    FOREIGN KEY (issued_id) REFERENCES issued(issued_id)
);

-- ──────────────────────────────────────────────────────────────
-- 7. AUDIT LOG  (auto-populated by trigger in 04_triggers.pgsql)
-- ──────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS log_audit (
    audit_id         INTEGER      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    member_id        VARCHAR(20),
    previous_address TEXT,
    new_address      TEXT,
    change_date      DATE         DEFAULT CURRENT_DATE,
    changed_by       TEXT         DEFAULT CURRENT_USER
);

-- ──────────────────────────────────────────────────────────────
-- 8. PERFORMANCE INDEXES
-- ──────────────────────────────────────────────────────────────
CREATE INDEX idx_issued_member  ON issued (issued_member_id);
CREATE INDEX idx_issued_book    ON issued (issued_book_isbn);
CREATE INDEX idx_issued_date    ON issued (issued_date);
CREATE INDEX idx_return_issued  ON return_status (issued_id);
CREATE INDEX idx_books_category ON books (category);
CREATE INDEX idx_employee_branch ON employee (branch_id);
