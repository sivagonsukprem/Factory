-- ============================================================
--  FACTORY ERP SYSTEM — Database Schema
--  Replaces: CD Organizer
--  Database: PostgreSQL 15+
-- ============================================================

-- ============================================================
-- 1. USERS & ROLES
-- ============================================================
CREATE TABLE roles (
    id          SERIAL PRIMARY KEY,
    name        VARCHAR(50) NOT NULL UNIQUE,        -- admin, purchasing, warehouse, production, viewer
    description TEXT
);

CREATE TABLE users (
    id            SERIAL PRIMARY KEY,
    username      VARCHAR(100) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    full_name     VARCHAR(150) NOT NULL,
    email         VARCHAR(150) UNIQUE,
    department    VARCHAR(100),
    role_id       INTEGER REFERENCES roles(id),
    is_active     BOOLEAN DEFAULT TRUE,
    last_login    TIMESTAMP,
    created_at    TIMESTAMP DEFAULT NOW(),
    updated_at    TIMESTAMP DEFAULT NOW()
);

-- ============================================================
-- 2. SUPPLIERS
-- ============================================================
CREATE TABLE suppliers (
    id            SERIAL PRIMARY KEY,
    code          VARCHAR(20) NOT NULL UNIQUE,       -- e.g. SUP-0001
    name          VARCHAR(200) NOT NULL,
    contact_name  VARCHAR(150),
    phone         VARCHAR(30),
    email         VARCHAR(150),
    address       TEXT,
    tax_id        VARCHAR(50),
    payment_terms INTEGER DEFAULT 30,                -- days
    is_active     BOOLEAN DEFAULT TRUE,
    created_at    TIMESTAMP DEFAULT NOW(),
    updated_at    TIMESTAMP DEFAULT NOW()
);

-- ============================================================
-- 3. ITEMS / MATERIALS (Master)
-- ============================================================
CREATE TABLE items (
    id            SERIAL PRIMARY KEY,
    code          VARCHAR(50) NOT NULL UNIQUE,       -- e.g. MAT-0001
    name          VARCHAR(200) NOT NULL,
    description   TEXT,
    unit          VARCHAR(20),                       -- kg, pcs, litre
    unit_price    NUMERIC(15,2) DEFAULT 0,
    category      VARCHAR(100),
    barcode       VARCHAR(100) UNIQUE,
    created_at    TIMESTAMP DEFAULT NOW()
);

-- ============================================================
-- 4. PURCHASE ORDERS
-- ============================================================
CREATE TABLE purchase_orders (
    id              SERIAL PRIMARY KEY,
    po_number       VARCHAR(30) NOT NULL UNIQUE,     -- e.g. PO-2026-10045
    supplier_id     INTEGER REFERENCES suppliers(id),
    created_by      INTEGER REFERENCES users(id),
    approved_by     INTEGER REFERENCES users(id),
    status          VARCHAR(20) DEFAULT 'draft',     -- draft, pending, approved, received, cancelled
    po_date         DATE NOT NULL DEFAULT CURRENT_DATE,
    expected_date   DATE,
    received_date   DATE,
    total_amount    NUMERIC(15,2) DEFAULT 0,
    notes           TEXT,
    created_at      TIMESTAMP DEFAULT NOW(),
    updated_at      TIMESTAMP DEFAULT NOW()
);

CREATE TABLE po_items (
    id              SERIAL PRIMARY KEY,
    po_id           INTEGER REFERENCES purchase_orders(id) ON DELETE CASCADE,
    item_id         INTEGER REFERENCES items(id),
    description     VARCHAR(255),
    quantity        NUMERIC(12,3) NOT NULL,
    unit_price      NUMERIC(15,2) NOT NULL,
    total_price     NUMERIC(15,2) GENERATED ALWAYS AS (quantity * unit_price) STORED,
    received_qty    NUMERIC(12,3) DEFAULT 0
);

CREATE TABLE po_approvals (
    id          SERIAL PRIMARY KEY,
    po_id       INTEGER REFERENCES purchase_orders(id),
    user_id     INTEGER REFERENCES users(id),
    action      VARCHAR(20),                         -- approved, rejected, reviewed
    comment     TEXT,
    action_at   TIMESTAMP DEFAULT NOW()
);

-- ============================================================
-- 5. DOCUMENTS
-- ============================================================
CREATE TABLE document_categories (
    id      SERIAL PRIMARY KEY,
    name    VARCHAR(100) NOT NULL,                   -- PO, Invoice, Scan, Contract, Production
    icon    VARCHAR(50)
);

CREATE TABLE documents (
    id              SERIAL PRIMARY KEY,
    doc_number      VARCHAR(50) UNIQUE,
    title           VARCHAR(255) NOT NULL,
    category_id     INTEGER REFERENCES document_categories(id),
    supplier_id     INTEGER REFERENCES suppliers(id),
    po_id           INTEGER REFERENCES purchase_orders(id),
    file_path       VARCHAR(500),                    -- path in storage (MinIO/S3)
    file_name       VARCHAR(255),
    file_type       VARCHAR(20),                     -- pdf, jpg, tiff, png
    file_size       BIGINT,                          -- bytes
    barcode         VARCHAR(100),
    tags            TEXT[],                          -- array of tags
    uploaded_by     INTEGER REFERENCES users(id),
    is_archived     BOOLEAN DEFAULT FALSE,
    created_at      TIMESTAMP DEFAULT NOW(),
    updated_at      TIMESTAMP DEFAULT NOW()
);

CREATE TABLE document_folders (
    id          SERIAL PRIMARY KEY,
    name        VARCHAR(150) NOT NULL,
    parent_id   INTEGER REFERENCES document_folders(id), -- self-reference for nesting
    created_by  INTEGER REFERENCES users(id),
    created_at  TIMESTAMP DEFAULT NOW()
);

CREATE TABLE document_folder_items (
    folder_id   INTEGER REFERENCES document_folders(id) ON DELETE CASCADE,
    document_id INTEGER REFERENCES documents(id) ON DELETE CASCADE,
    PRIMARY KEY (folder_id, document_id)
);

-- ============================================================
-- 6. WAREHOUSE / STOCK
-- ============================================================
CREATE TABLE warehouses (
    id          SERIAL PRIMARY KEY,
    code        VARCHAR(20) NOT NULL UNIQUE,
    name        VARCHAR(150) NOT NULL,
    location    VARCHAR(200)
);

CREATE TABLE stock (
    id              SERIAL PRIMARY KEY,
    item_id         INTEGER REFERENCES items(id),
    warehouse_id    INTEGER REFERENCES warehouses(id),
    quantity        NUMERIC(12,3) DEFAULT 0,
    min_quantity    NUMERIC(12,3) DEFAULT 0,         -- low-stock alert threshold
    last_updated    TIMESTAMP DEFAULT NOW(),
    UNIQUE(item_id, warehouse_id)
);

CREATE TABLE stock_movements (
    id              SERIAL PRIMARY KEY,
    item_id         INTEGER REFERENCES items(id),
    warehouse_id    INTEGER REFERENCES warehouses(id),
    movement_type   VARCHAR(20),                     -- in, out, transfer, adjust
    quantity        NUMERIC(12,3) NOT NULL,
    reference_type  VARCHAR(30),                     -- PO, production, adjustment
    reference_id    INTEGER,
    barcode_scan    VARCHAR(100),
    moved_by        INTEGER REFERENCES users(id),
    moved_at        TIMESTAMP DEFAULT NOW(),
    notes           TEXT
);

-- ============================================================
-- 7. PRODUCTION
-- ============================================================
CREATE TABLE production_orders (
    id              SERIAL PRIMARY KEY,
    order_number    VARCHAR(30) NOT NULL UNIQUE,     -- e.g. PROD-2026-0512
    product_name    VARCHAR(200) NOT NULL,
    quantity        NUMERIC(12,3) NOT NULL,
    status          VARCHAR(20) DEFAULT 'planned',   -- planned, in_progress, completed, cancelled
    start_date      DATE,
    end_date        DATE,
    created_by      INTEGER REFERENCES users(id),
    created_at      TIMESTAMP DEFAULT NOW(),
    updated_at      TIMESTAMP DEFAULT NOW()
);

CREATE TABLE production_materials (
    id                  SERIAL PRIMARY KEY,
    production_order_id INTEGER REFERENCES production_orders(id) ON DELETE CASCADE,
    item_id             INTEGER REFERENCES items(id),
    required_qty        NUMERIC(12,3) NOT NULL,
    used_qty            NUMERIC(12,3) DEFAULT 0
);

CREATE TABLE production_po_links (
    production_order_id INTEGER REFERENCES production_orders(id),
    po_id               INTEGER REFERENCES purchase_orders(id),
    PRIMARY KEY (production_order_id, po_id)
);

-- ============================================================
-- 8. NOTIFICATIONS
-- ============================================================
CREATE TABLE notifications (
    id          SERIAL PRIMARY KEY,
    user_id     INTEGER REFERENCES users(id),
    type        VARCHAR(50),                         -- po_approved, stock_low, doc_uploaded
    message     TEXT NOT NULL,
    is_read     BOOLEAN DEFAULT FALSE,
    reference   VARCHAR(100),                        -- e.g. PO-2026-10045
    created_at  TIMESTAMP DEFAULT NOW()
);

-- ============================================================
-- INDEXES for performance
-- ============================================================
CREATE INDEX idx_po_supplier     ON purchase_orders(supplier_id);
CREATE INDEX idx_po_status       ON purchase_orders(status);
CREATE INDEX idx_po_date         ON purchase_orders(po_date);
CREATE INDEX idx_docs_po         ON documents(po_id);
CREATE INDEX idx_docs_supplier   ON documents(supplier_id);
CREATE INDEX idx_docs_category   ON documents(category_id);
CREATE INDEX idx_docs_created    ON documents(created_at);
CREATE INDEX idx_stock_item      ON stock(item_id);
CREATE INDEX idx_stock_warehouse ON stock(warehouse_id);
CREATE INDEX idx_movements_item  ON stock_movements(item_id);
CREATE INDEX idx_notif_user      ON notifications(user_id, is_read);

-- ============================================================
-- SEED: Default roles
-- ============================================================
INSERT INTO roles (name, description) VALUES
    ('admin',       'Full system access'),
    ('purchasing',  'Manage PO and suppliers'),
    ('warehouse',   'Manage stock and movements'),
    ('production',  'View and manage production orders'),
    ('viewer',      'Read-only access to documents');

INSERT INTO document_categories (name, icon) VALUES
    ('Purchase Order', 'file-text'),
    ('Invoice',        'dollar-sign'),
    ('Scanned Doc',    'scan'),
    ('Contract',       'briefcase'),
    ('Production',     'settings'),
    ('Archive',        'archive');
