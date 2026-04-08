-- ============================================================
--  FACTORY ERP SYSTEM — WIP & Automation Extension
--  Extends: schema.sql (Phase 1 base tables)
--  Adds: WIP, GRN, RFQ, AP/Accounting, BOM, Production Stages
-- ============================================================

-- ============================================================
-- 1. BILL OF MATERIALS (BOM)
-- ============================================================
CREATE TABLE bom_headers (
    id              SERIAL PRIMARY KEY,
    product_code    VARCHAR(50) NOT NULL UNIQUE,
    product_name    VARCHAR(200) NOT NULL,
    version         VARCHAR(10) DEFAULT '1.0',
    is_active       BOOLEAN DEFAULT TRUE,
    created_at      TIMESTAMP DEFAULT NOW()
);

CREATE TABLE bom_lines (
    id              SERIAL PRIMARY KEY,
    bom_id          INTEGER REFERENCES bom_headers(id) ON DELETE CASCADE,
    item_id         INTEGER REFERENCES items(id),
    quantity        NUMERIC(12,4) NOT NULL,
    unit            VARCHAR(20),
    stage_used      INTEGER,                         -- which production stage this material is consumed
    notes           TEXT
);

-- ============================================================
-- 2. PRODUCTION STAGES DEFINITION
-- ============================================================
CREATE TABLE production_stages (
    id          SERIAL PRIMARY KEY,
    stage_number INTEGER NOT NULL,                   -- 1-5
    stage_name  VARCHAR(100) NOT NULL,               -- Material Prep, Machining, Assembly, QC, Packing
    description TEXT,
    sequence    INTEGER NOT NULL
);

-- Seed stages
INSERT INTO production_stages (stage_number, stage_name, description, sequence) VALUES
    (1, 'Material Preparation', 'Issue raw materials, cut to spec, label', 1),
    (2, 'Machining',            'CNC/Lathe operations, dimension check',    2),
    (3, 'Assembly',             'Sub-assembly, component fitment, torque',  3),
    (4, 'Quality Control',      'Final check, functional test, approve',    4),
    (5, 'Packing & FG Transfer','Pack, label, QR print, transfer to FG',   5);

-- ============================================================
-- 3. WIP — WORK IN PROCESS
-- ============================================================
CREATE TABLE wip_orders (
    id                  SERIAL PRIMARY KEY,
    wip_number          VARCHAR(30) NOT NULL UNIQUE, -- e.g. WIP-2026-0512
    production_order_id INTEGER REFERENCES production_orders(id),
    bom_id              INTEGER REFERENCES bom_headers(id),
    current_stage_id    INTEGER REFERENCES production_stages(id),
    status              VARCHAR(20) DEFAULT 'in_progress', -- in_progress, completed, on_hold, cancelled
    planned_start       TIMESTAMP,
    planned_end         TIMESTAMP,
    actual_start        TIMESTAMP,
    actual_end          TIMESTAMP,
    quantity_planned    NUMERIC(12,3),
    quantity_completed  NUMERIC(12,3) DEFAULT 0,
    quantity_rejected   NUMERIC(12,3) DEFAULT 0,
    created_by          INTEGER REFERENCES users(id),
    created_at          TIMESTAMP DEFAULT NOW(),
    updated_at          TIMESTAMP DEFAULT NOW()
);

CREATE TABLE wip_stage_log (
    id              SERIAL PRIMARY KEY,
    wip_order_id    INTEGER REFERENCES wip_orders(id) ON DELETE CASCADE,
    stage_id        INTEGER REFERENCES production_stages(id),
    status          VARCHAR(20) DEFAULT 'pending',  -- pending, in_progress, completed, failed
    started_at      TIMESTAMP,
    completed_at    TIMESTAMP,
    operator_id     INTEGER REFERENCES users(id),
    qty_in          NUMERIC(12,3),
    qty_out         NUMERIC(12,3),
    qty_rejected    NUMERIC(12,3) DEFAULT 0,
    notes           TEXT,
    qc_result       VARCHAR(20),                    -- pass, fail, rework
    qc_by           INTEGER REFERENCES users(id),
    qc_at           TIMESTAMP
);

CREATE TABLE wip_material_issues (
    id              SERIAL PRIMARY KEY,
    wip_order_id    INTEGER REFERENCES wip_orders(id),
    item_id         INTEGER REFERENCES items(id),
    stage_id        INTEGER REFERENCES production_stages(id),
    qty_required    NUMERIC(12,3),
    qty_issued      NUMERIC(12,3),
    issued_by       INTEGER REFERENCES users(id),
    issued_at       TIMESTAMP DEFAULT NOW(),
    barcode_lot     VARCHAR(100)
);

CREATE TABLE wip_to_fg_transfers (
    id              SERIAL PRIMARY KEY,
    transfer_number VARCHAR(30) NOT NULL UNIQUE,    -- e.g. TRF-2026-0089
    wip_order_id    INTEGER REFERENCES wip_orders(id),
    warehouse_id    INTEGER REFERENCES warehouses(id),
    item_id         INTEGER REFERENCES items(id),
    quantity        NUMERIC(12,3) NOT NULL,
    transfer_date   TIMESTAMP DEFAULT NOW(),
    transferred_by  INTEGER REFERENCES users(id),
    confirmed_by    INTEGER REFERENCES users(id),
    barcode_printed BOOLEAN DEFAULT FALSE,
    notes           TEXT
);

-- ============================================================
-- 4. MATERIAL REQUISITION
-- ============================================================
CREATE TABLE material_requisitions (
    id              SERIAL PRIMARY KEY,
    mr_number       VARCHAR(30) NOT NULL UNIQUE,    -- e.g. MR-2026-0145
    production_order_id INTEGER REFERENCES production_orders(id),
    wip_order_id    INTEGER REFERENCES wip_orders(id),
    requested_by    INTEGER REFERENCES users(id),
    status          VARCHAR(20) DEFAULT 'pending',  -- pending, approved, issued, cancelled
    requested_date  DATE DEFAULT CURRENT_DATE,
    required_date   DATE,
    notes           TEXT,
    created_at      TIMESTAMP DEFAULT NOW()
);

CREATE TABLE mr_lines (
    id              SERIAL PRIMARY KEY,
    mr_id           INTEGER REFERENCES material_requisitions(id) ON DELETE CASCADE,
    item_id         INTEGER REFERENCES items(id),
    qty_required    NUMERIC(12,3) NOT NULL,
    qty_issued      NUMERIC(12,3) DEFAULT 0,
    stage_id        INTEGER REFERENCES production_stages(id)
);

-- ============================================================
-- 5. RFQ — REQUEST FOR QUOTATION
-- ============================================================
CREATE TABLE rfq_headers (
    id              SERIAL PRIMARY KEY,
    rfq_number      VARCHAR(30) NOT NULL UNIQUE,    -- e.g. RFQ-2026-0312
    triggered_by    VARCHAR(30),                    -- auto_stock, manual
    trigger_ref     VARCHAR(50),                    -- e.g. MR-2026-0145
    status          VARCHAR(20) DEFAULT 'sent',     -- draft, sent, received, evaluated, closed
    deadline_date   DATE,
    created_by      INTEGER REFERENCES users(id),
    created_at      TIMESTAMP DEFAULT NOW(),
    is_auto         BOOLEAN DEFAULT FALSE
);

CREATE TABLE rfq_lines (
    id              SERIAL PRIMARY KEY,
    rfq_id          INTEGER REFERENCES rfq_headers(id) ON DELETE CASCADE,
    item_id         INTEGER REFERENCES items(id),
    qty_required    NUMERIC(12,3) NOT NULL,
    unit            VARCHAR(20)
);

CREATE TABLE rfq_vendors (
    id              SERIAL PRIMARY KEY,
    rfq_id          INTEGER REFERENCES rfq_headers(id) ON DELETE CASCADE,
    supplier_id     INTEGER REFERENCES suppliers(id),
    sent_at         TIMESTAMP DEFAULT NOW(),
    responded_at    TIMESTAMP,
    status          VARCHAR(20) DEFAULT 'sent'      -- sent, responded, no_response
);

CREATE TABLE rfq_quotations (
    id              SERIAL PRIMARY KEY,
    rfq_id          INTEGER REFERENCES rfq_headers(id),
    supplier_id     INTEGER REFERENCES suppliers(id),
    rfq_line_id     INTEGER REFERENCES rfq_lines(id),
    unit_price      NUMERIC(15,2),
    lead_time_days  INTEGER,
    validity_date   DATE,
    notes           TEXT,
    submitted_at    TIMESTAMP DEFAULT NOW(),
    is_selected     BOOLEAN DEFAULT FALSE           -- auto-selected: best price
);

-- ============================================================
-- 6. GRN — GOODS RECEIPT NOTE
-- ============================================================
CREATE TABLE grn_headers (
    id              SERIAL PRIMARY KEY,
    grn_number      VARCHAR(30) NOT NULL UNIQUE,    -- e.g. GRN-2026-0089
    po_id           INTEGER REFERENCES purchase_orders(id),
    supplier_id     INTEGER REFERENCES suppliers(id),
    warehouse_id    INTEGER REFERENCES warehouses(id),
    received_by     INTEGER REFERENCES users(id),
    received_date   TIMESTAMP DEFAULT NOW(),
    status          VARCHAR(20) DEFAULT 'draft',    -- draft, qc_pending, confirmed, rejected
    delivery_note   VARCHAR(100),
    vehicle_no      VARCHAR(30),
    notes           TEXT,
    is_auto_created BOOLEAN DEFAULT FALSE,          -- auto-created when PO confirmed
    created_at      TIMESTAMP DEFAULT NOW()
);

CREATE TABLE grn_lines (
    id              SERIAL PRIMARY KEY,
    grn_id          INTEGER REFERENCES grn_headers(id) ON DELETE CASCADE,
    po_item_id      INTEGER REFERENCES po_items(id),
    item_id         INTEGER REFERENCES items(id),
    qty_ordered     NUMERIC(12,3),
    qty_received    NUMERIC(12,3),
    qty_accepted    NUMERIC(12,3),
    qty_rejected    NUMERIC(12,3) DEFAULT 0,
    qc_status       VARCHAR(20) DEFAULT 'pending',  -- pending, pass, fail, hold
    qc_notes        TEXT,
    warehouse_location VARCHAR(50),                 -- bin/shelf location
    lot_number      VARCHAR(50),
    barcode         VARCHAR(100)
);

-- ============================================================
-- 7. QC INSPECTION
-- ============================================================
CREATE TABLE qc_inspections (
    id              SERIAL PRIMARY KEY,
    inspection_number VARCHAR(30) NOT NULL UNIQUE,
    type            VARCHAR(20),                    -- incoming, in_process, final
    reference_type  VARCHAR(20),                    -- GRN, WIP
    reference_id    INTEGER,
    item_id         INTEGER REFERENCES items(id),
    quantity        NUMERIC(12,3),
    inspected_by    INTEGER REFERENCES users(id),
    inspected_at    TIMESTAMP DEFAULT NOW(),
    result          VARCHAR(20),                    -- pass, fail, rework
    defect_type     VARCHAR(100),
    notes           TEXT,
    certificate_ref VARCHAR(100)                    -- CoC reference
);

-- ============================================================
-- 8. ACCOUNTING — AP / INVOICES / PAYMENTS
-- ============================================================
CREATE TABLE ap_invoices (
    id              SERIAL PRIMARY KEY,
    invoice_number  VARCHAR(30) NOT NULL UNIQUE,    -- e.g. AP-INV-2026-0234
    supplier_id     INTEGER REFERENCES suppliers(id),
    grn_id          INTEGER REFERENCES grn_headers(id),
    po_id           INTEGER REFERENCES purchase_orders(id),
    invoice_date    DATE NOT NULL,
    due_date        DATE NOT NULL,
    subtotal        NUMERIC(15,2),
    tax_amount      NUMERIC(15,2) DEFAULT 0,
    total_amount    NUMERIC(15,2),
    status          VARCHAR(20) DEFAULT 'pending',  -- pending, matched, approved, paid
    three_way_match BOOLEAN DEFAULT FALSE,          -- PO+GRN+Invoice matched
    is_auto_created BOOLEAN DEFAULT FALSE,          -- auto on GRN confirm
    created_at      TIMESTAMP DEFAULT NOW()
);

CREATE TABLE ap_invoice_lines (
    id              SERIAL PRIMARY KEY,
    invoice_id      INTEGER REFERENCES ap_invoices(id) ON DELETE CASCADE,
    item_id         INTEGER REFERENCES items(id),
    description     VARCHAR(255),
    qty             NUMERIC(12,3),
    unit_price      NUMERIC(15,2),
    total           NUMERIC(15,2) GENERATED ALWAYS AS (qty * unit_price) STORED
);

CREATE TABLE payment_runs (
    id              SERIAL PRIMARY KEY,
    run_number      VARCHAR(30) NOT NULL UNIQUE,    -- e.g. PAY-2026-0045
    run_date        DATE NOT NULL,
    total_amount    NUMERIC(15,2),
    status          VARCHAR(20) DEFAULT 'pending',  -- pending, approved, processed
    approved_by     INTEGER REFERENCES users(id),
    bank_reference  VARCHAR(100),
    created_at      TIMESTAMP DEFAULT NOW()
);

CREATE TABLE payment_items (
    id              SERIAL PRIMARY KEY,
    payment_run_id  INTEGER REFERENCES payment_runs(id),
    invoice_id      INTEGER REFERENCES ap_invoices(id),
    amount_paid     NUMERIC(15,2),
    payment_method  VARCHAR(20)                     -- bank_transfer, cheque
);

CREATE TABLE gl_entries (
    id              SERIAL PRIMARY KEY,
    entry_number    VARCHAR(30) NOT NULL UNIQUE,
    reference_type  VARCHAR(30),                    -- GRN, AP_INVOICE, PAYMENT, WIP_TRANSFER
    reference_id    INTEGER,
    account_code    VARCHAR(20),
    account_name    VARCHAR(100),
    debit           NUMERIC(15,2) DEFAULT 0,
    credit          NUMERIC(15,2) DEFAULT 0,
    entry_date      DATE NOT NULL,
    description     TEXT,
    posted_by       INTEGER REFERENCES users(id),
    posted_at       TIMESTAMP DEFAULT NOW()
);

-- ============================================================
-- 9. AUTOMATION RULES ENGINE
-- ============================================================
CREATE TABLE automation_rules (
    id              SERIAL PRIMARY KEY,
    rule_name       VARCHAR(100) NOT NULL,
    trigger_event   VARCHAR(50) NOT NULL,           -- stock_below_min, grn_confirmed, po_approved
    action          VARCHAR(50) NOT NULL,           -- create_rfq, create_grn, create_ap_invoice
    is_active       BOOLEAN DEFAULT TRUE,
    conditions      JSONB,                          -- e.g. {"min_stock": 50}
    created_at      TIMESTAMP DEFAULT NOW()
);

CREATE TABLE automation_log (
    id              SERIAL PRIMARY KEY,
    rule_id         INTEGER REFERENCES automation_rules(id),
    trigger_data    JSONB,
    action_taken    VARCHAR(100),
    result          VARCHAR(20),                    -- success, failed
    reference_type  VARCHAR(30),
    reference_id    INTEGER,
    executed_at     TIMESTAMP DEFAULT NOW(),
    error_message   TEXT
);

-- ============================================================
-- INDEXES for new tables
-- ============================================================
CREATE INDEX idx_wip_status        ON wip_orders(status);
CREATE INDEX idx_wip_stage         ON wip_orders(current_stage_id);
CREATE INDEX idx_wip_prod          ON wip_orders(production_order_id);
CREATE INDEX idx_wip_log_order     ON wip_stage_log(wip_order_id);
CREATE INDEX idx_grn_po            ON grn_headers(po_id);
CREATE INDEX idx_grn_status        ON grn_headers(status);
CREATE INDEX idx_ap_invoice_status ON ap_invoices(status);
CREATE INDEX idx_ap_supplier       ON ap_invoices(supplier_id);
CREATE INDEX idx_rfq_status        ON rfq_headers(status);
CREATE INDEX idx_auto_log_rule     ON automation_log(rule_id);
CREATE INDEX idx_gl_ref            ON gl_entries(reference_type, reference_id);

-- ============================================================
-- SEED: Default Automation Rules
-- ============================================================
INSERT INTO automation_rules (rule_name, trigger_event, action, conditions) VALUES
    ('Auto RFQ on Low Stock',
     'stock_below_min',
     'create_rfq',
     '{"check_interval_minutes": 30, "notify_buyers": true}'::jsonb),

    ('Auto GRN on PO Confirmed',
     'vendor_po_confirmed',
     'create_grn_draft',
     '{"status": "draft", "notify_warehouse": true}'::jsonb),

    ('Auto AP Invoice on GRN Confirm',
     'grn_confirmed',
     'create_ap_invoice',
     '{"run_3way_match": true, "notify_accounting": true}'::jsonb),

    ('Auto GL Post on Payment',
     'payment_approved',
     'post_gl_entry',
     '{"debit_account": "AP-2000", "credit_account": "BANK-1001"}'::jsonb),

    ('Auto FG Stock on WIP Complete',
     'wip_stage5_complete',
     'update_fg_stock',
     '{"create_transfer_note": true, "print_barcode": true}'::jsonb);

-- ============================================================
-- WAREHOUSES: Add types
-- ============================================================
ALTER TABLE warehouses ADD COLUMN IF NOT EXISTS warehouse_type VARCHAR(30) DEFAULT 'general';
-- Types: raw_material, wip, finished_goods, quarantine

INSERT INTO warehouses (code, name, location, warehouse_type) VALUES
    ('WH-RAW', 'Raw Material Warehouse',   'Zone A',   'raw_material'),
    ('WH-WIP', 'WIP Staging Area',         'Zone B',   'wip'),
    ('WH-FG',  'Finished Goods Warehouse', 'Zone C',   'finished_goods'),
    ('WH-QC',  'QC Hold / Quarantine',     'Zone D',   'quarantine')
ON CONFLICT (code) DO NOTHING;
