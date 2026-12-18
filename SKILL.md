---
name: sql-soft-delete-audit-history
description: >-
  Use when: Users or compliance require 'undo' / trash-bin recovery or retaining referential history for deleted records. Implements soft deletes without breaking unique constraints or foreign keys, paired with tamper-evident audit history triggers. Produces: Soft-delete DDL with deleted_at TIMESTAMPTZ and partial unique indexes. | Kích hoạt khi cần: Thiết kế Soft Delete An toàn, Ràng buộc Duy nhất và Audit Triggers - Triển khai xóa mềm soft delete không làm hỏng ràng buộc unique hoặc khóa ngoại, kết hợp cùng trigger ghi lịch sử kiểm toán chống giả mạo..
---

# Designing Safe Soft Deletes, Unique Constraints, and Audit Triggers (Thiết kế Soft Delete An toàn, Ràng buộc Duy nhất và Audit Triggers)

> **Language Rule / Quy tắc ngôn ngữ:** Respond in the user's language (English or Vietnamese) or bilingually when requested.
> **Category / Danh mục:** Database & SQL Engineering | **Repository:** `vbc-official/sql-soft-delete-audit-history`
> **VI Summary:** Triển khai xóa mềm soft delete không làm hỏng ràng buộc unique hoặc khóa ngoại, kết hợp cùng trigger ghi lịch sử kiểm toán chống giả mạo.

## 1. When to Use / Khi nào kích hoạt
- Users or compliance require 'undo' / trash-bin recovery or retaining referential history for deleted records.
- Soft-deleted records collide with UNIQUE constraints (e.g., re-registering an email after account deletion).
- Recording who changed what row, when, and from which old value to new value.

## 2. Core Principles & Standards / Nguyên tắc & Tiêu chuẩn
- Soft delete (deleted_at TIMESTAMPTZ) adds complexity to every query, unique index, and foreign key; use it only where business/undo logic requires it, and prefer audit/archive tables for pure compliance.
- Protect uniqueness on active rows with partial unique indexes (WHERE deleted_at IS NULL) rather than dropping uniqueness.
- Capture audit logs via database triggers reading transaction-local session metadata (actor_id, request_id) so direct SQL changes are also logged.

## 3. Required Inputs / Dữ liệu đầu vào
| Input Field | Requirement & Format |
| :--- | :--- |
| **Soft-Delete Scope** | Tables requiring soft delete and whether child records cascade soft-delete. |
| **Uniqueness Rules** | Unique columns (email, slug, code) that must allow reuse after deletion. |
| **Audit Requirements** | Fields to capture (actor, timestamp, old/new JSONB diff) and retention. |
| **PII & GDPR Erasure** | Whether 'right to be forgotten' requires hard-anonymizing soft-deleted rows. |

## 4. Step-by-Step Workflow / Quy trình thực hiện
### Step 1: Add Nullable deleted_at and Partial Unique Indexes
  - Use deleted_at TIMESTAMPTZ NULL (not a boolean is_deleted) so deletion time is recorded.
  - Replace table-wide UNIQUE (email) with CREATE UNIQUE INDEX uq_users_email_active ON users (email) WHERE deleted_at IS NULL;

### Step 2: Protect Active Queries and Cascading Semantics
  - Provide active-only views or partial indexes (WHERE deleted_at IS NULL) for hot queries.
  - Define explicit application/trigger behavior for child entities when a parent is soft-deleted (e.g., prevent orphan active children).

### Step 3: Build an Append-Only Audit History Table
  - Create audit_log (id, table_name, record_id, action [INSERT/UPDATE/DELETE], actor_id, request_id, old_data JSONB, new_data JSONB, changed_at TIMESTAMPTZ).
  - Partition audit_log by month and restrict UPDATE/DELETE privileges on it.

### Step 4: Attach Lightweight Audit Triggers
  - Write a generic PL/pgSQL trigger function that skips no-op updates (IF NEW IS NOT DISTINCT FROM OLD THEN RETURN NEW; END IF).
  - Read actor context via current_setting('app.actor_id', true) set with set_config(..., true) in the request transaction.

### Step 5: Support GDPR Hard Erasure
  - Provide an explicit hard-delete or PII-scrubbing procedure for expired soft-deleted records to satisfy legal erasure requests.
  - Verify scrubbed records do not break historical aggregate reports.

## 5. Rules, Formulas & Guardrails / Quy tắc kiểm soát
- Partial Unique Rule: CREATE UNIQUE INDEX ... ON tbl (col) WHERE deleted_at IS NULL allows re-creation after soft delete.
- No-Op Guard: Audit triggers must ignore updates where OLD and NEW are identical to prevent log bloat.
- GDPR Rule: Soft delete is NOT erasure; pair with a scheduled hard-anonymization job if PII retention limits apply.

## 6. Common Pitfalls & Verification Checklist / Lỗi thường gặp & Checklist nghiệm thu
### Common Pitfalls to Avoid
- [!] Keeping a standard UNIQUE constraint on email with soft deletes, blocking users from re-registering after deleting their account.
- [!] Forgetting WHERE deleted_at IS NULL in raw SQL reports or joins, leaking deleted records into analytics and UIs.
- [!] Storing audit logs in an unpartitioned table in the same hot schema without retention, eventually filling disk.

### Verification Checklist
- [ ] Soft-delete DDL with deleted_at TIMESTAMPTZ and partial unique indexes.
- [ ] Partitioned audit_log table and reusable PL/pgSQL audit trigger.
- [ ] Session actor-context injection pattern (set_config).
- [ ] Hard-erasure / PII scrubbing runbook for expired soft-deleted rows.
