-- =====================================================
-- Pharmacy Inventory Management System - MySQL 8 Schema
-- =====================================================

DROP DATABASE IF EXISTS pharmacy_db;
CREATE DATABASE pharmacy_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE pharmacy_db;

-- ---------- 1. SECURITY: roles & users ----------
CREATE TABLE roles (
    id          INT AUTO_INCREMENT PRIMARY KEY,
    name        VARCHAR(30) NOT NULL UNIQUE      -- ADMIN, PHARMACIST, MANAGER, CASHIER
);

CREATE TABLE users (
    id            BIGINT AUTO_INCREMENT PRIMARY KEY,
    full_name     VARCHAR(100) NOT NULL,
    username      VARCHAR(50)  NOT NULL UNIQUE,
    email         VARCHAR(100) UNIQUE,
    password_hash VARCHAR(255) NOT NULL,          -- BCrypt hash, never plain password
    role_id       INT NOT NULL,
    is_active     BOOLEAN NOT NULL DEFAULT TRUE,
    created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (role_id) REFERENCES roles(id)
);

-- ---------- 2. MASTER DATA ----------
CREATE TABLE categories (
    id    INT AUTO_INCREMENT PRIMARY KEY,
    name  VARCHAR(80) NOT NULL UNIQUE             -- Tablet, Syrup, Injection, Ointment...
);

CREATE TABLE medicines (
    id             BIGINT AUTO_INCREMENT PRIMARY KEY,
    name           VARCHAR(150) NOT NULL,         -- Brand name: Crocin 500
    generic_name   VARCHAR(150),                  -- Salt: Paracetamol
    manufacturer   VARCHAR(100),
    category_id    INT,
    hsn_code       VARCHAR(10),
    gst_percent    DECIMAL(4,2) NOT NULL DEFAULT 12.00,
    schedule_type  ENUM('OTC','H','H1','X') NOT NULL DEFAULT 'OTC',
    pack_size      VARCHAR(30),                   -- 10 tablets / 100 ml
    reorder_level  INT NOT NULL DEFAULT 10,       -- is se kam stock = low stock alert
    is_active      BOOLEAN NOT NULL DEFAULT TRUE,
    created_by     BIGINT,
    created_at     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (category_id) REFERENCES categories(id),
    FOREIGN KEY (created_by)  REFERENCES users(id),
    INDEX idx_medicine_name (name),
    INDEX idx_medicine_generic (generic_name)
);

CREATE TABLE suppliers (
    id               BIGINT AUTO_INCREMENT PRIMARY KEY,
    name             VARCHAR(120) NOT NULL,
    contact_person   VARCHAR(80),
    phone            VARCHAR(15),
    email            VARCHAR(100),
    address          VARCHAR(255),
    gstin            VARCHAR(15),
    drug_license_no  VARCHAR(40),
    is_active        BOOLEAN NOT NULL DEFAULT TRUE,
    created_at       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE customers (
    id          BIGINT AUTO_INCREMENT PRIMARY KEY,
    name        VARCHAR(100) NOT NULL,
    phone       VARCHAR(15) UNIQUE,
    address     VARCHAR(255),
    created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ---------- 3. PURCHASE (maal aana) ----------
CREATE TABLE purchases (
    id             BIGINT AUTO_INCREMENT PRIMARY KEY,
    invoice_no     VARCHAR(50) NOT NULL,          -- supplier ke bill ka number
    supplier_id    BIGINT NOT NULL,
    purchase_date  DATE NOT NULL,
    total_amount   DECIMAL(12,2) NOT NULL DEFAULT 0,
    payment_status ENUM('PAID','PARTIAL','UNPAID') NOT NULL DEFAULT 'UNPAID',
    created_by     BIGINT NOT NULL,
    created_at     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (supplier_id) REFERENCES suppliers(id),
    FOREIGN KEY (created_by)  REFERENCES users(id),
    UNIQUE KEY uq_supplier_invoice (supplier_id, invoice_no)
);

-- ---------- 4. STOCK: batches ----------
CREATE TABLE batches (
    id                 BIGINT AUTO_INCREMENT PRIMARY KEY,
    medicine_id        BIGINT NOT NULL,
    batch_no           VARCHAR(40) NOT NULL,
    expiry_date        DATE NOT NULL,
    mrp                DECIMAL(10,2) NOT NULL,
    purchase_rate      DECIMAL(10,2) NOT NULL,
    quantity_in_stock  INT NOT NULL DEFAULT 0,
    version            INT NOT NULL DEFAULT 0,    -- optimistic locking (@Version)
    created_at         TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (medicine_id) REFERENCES medicines(id),
    UNIQUE KEY uq_medicine_batch (medicine_id, batch_no),
    CHECK (quantity_in_stock >= 0),
    INDEX idx_batch_expiry (expiry_date)
);

CREATE TABLE purchase_items (
    id             BIGINT AUTO_INCREMENT PRIMARY KEY,
    purchase_id    BIGINT NOT NULL,
    batch_id       BIGINT NOT NULL,
    quantity       INT NOT NULL,
    purchase_rate  DECIMAL(10,2) NOT NULL,
    line_total     DECIMAL(12,2) NOT NULL,
    FOREIGN KEY (purchase_id) REFERENCES purchases(id),
    FOREIGN KEY (batch_id)    REFERENCES batches(id),
    CHECK (quantity > 0)
);

-- ---------- 5. SALES (billing) ----------
CREATE TABLE sales (
    id            BIGINT AUTO_INCREMENT PRIMARY KEY,
    bill_no       VARCHAR(30) NOT NULL UNIQUE,    -- INV-2026-000001
    customer_id   BIGINT,                         -- NULL = walk-in customer
    sale_date     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    subtotal      DECIMAL(12,2) NOT NULL,
    gst_amount    DECIMAL(12,2) NOT NULL DEFAULT 0,
    discount      DECIMAL(12,2) NOT NULL DEFAULT 0,
    total_amount  DECIMAL(12,2) NOT NULL,
    payment_mode  ENUM('CASH','UPI','CARD','CREDIT') NOT NULL DEFAULT 'CASH',
    created_by    BIGINT NOT NULL,
    FOREIGN KEY (customer_id) REFERENCES customers(id),
    FOREIGN KEY (created_by)  REFERENCES users(id),
    INDEX idx_sale_date (sale_date)
);

CREATE TABLE sale_items (
    id           BIGINT AUTO_INCREMENT PRIMARY KEY,
    sale_id      BIGINT NOT NULL,
    batch_id     BIGINT NOT NULL,                 -- kaun se batch se bika (FEFO)
    quantity     INT NOT NULL,
    mrp          DECIMAL(10,2) NOT NULL,
    gst_percent  DECIMAL(4,2) NOT NULL,
    line_total   DECIMAL(12,2) NOT NULL,
    FOREIGN KEY (sale_id)  REFERENCES sales(id),
    FOREIGN KEY (batch_id) REFERENCES batches(id),
    CHECK (quantity > 0)
);

-- Schedule H / H1 dawai ke liye doctor ki prescription ki details
CREATE TABLE prescriptions (
    id             BIGINT AUTO_INCREMENT PRIMARY KEY,
    sale_id        BIGINT NOT NULL UNIQUE,
    doctor_name    VARCHAR(100) NOT NULL,
    doctor_reg_no  VARCHAR(40),
    patient_name   VARCHAR(100) NOT NULL,
    patient_age    INT,
    FOREIGN KEY (sale_id) REFERENCES sales(id)
);

-- ---------- 6. TRACKING ----------
-- Stock mein har badlav ka record (audit trail)
CREATE TABLE stock_movements (
    id              BIGINT AUTO_INCREMENT PRIMARY KEY,
    batch_id        BIGINT NOT NULL,
    movement_type   ENUM('PURCHASE','SALE','ADJUSTMENT','EXPIRED_WRITEOFF','SUPPLIER_RETURN','CUSTOMER_RETURN') NOT NULL,
    quantity_change INT NOT NULL,                 -- +50 (aaya) ya -2 (gaya)
    reference_type  VARCHAR(20),                  -- 'PURCHASE' / 'SALE'
    reference_id    BIGINT,
    note            VARCHAR(255),
    created_by      BIGINT NOT NULL,
    created_at      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (batch_id)   REFERENCES batches(id),
    FOREIGN KEY (created_by) REFERENCES users(id),
    INDEX idx_movement_batch (batch_id)
);

-- Kisne kya kiya (login, delete, price change, etc.)
CREATE TABLE audit_logs (
    id          BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id     BIGINT,
    action      VARCHAR(50) NOT NULL,             -- LOGIN, CREATE_USER, DELETE_MEDICINE...
    entity      VARCHAR(50),
    entity_id   BIGINT,
    details     VARCHAR(500),
    created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id)
);

-- ---------- 7. SEED DATA ----------
INSERT INTO roles (name) VALUES ('ADMIN'), ('PHARMACIST'), ('MANAGER'), ('CASHIER');

INSERT INTO categories (name) VALUES
 ('Tablet'), ('Capsule'), ('Syrup'), ('Injection'), ('Ointment'), ('Drops'), ('Surgical'), ('General');

-- NOTE: Pehla ADMIN user SQL se nahi, Spring Boot ke startup seeder se banayenge
-- kyunki password BCrypt se hash hona chahiye.
