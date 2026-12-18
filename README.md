# Designing Safe Soft Deletes, Unique Constraints, and Audit Triggers (Thiết kế Soft Delete An toàn, Ràng buộc Duy nhất và Audit Triggers)

> **Category / Danh mục:** Database & SQL Engineering | **Repository:** `vbc-official/sql-soft-delete-audit-history` | **License:** MIT

- **EN:** Implements soft deletes without breaking unique constraints or foreign keys, paired with tamper-evident audit history triggers.
- **VI:** **Thiết kế Soft Delete An toàn, Ràng buộc Duy nhất và Audit Triggers** - Triển khai xóa mềm soft delete không làm hỏng ràng buộc unique hoặc khóa ngoại, kết hợp cùng trigger ghi lịch sử kiểm toán chống giả mạo.

---

## 1. Overview & Core Capabilities / Tổng quan & Chức năng

This bilingual SEO skill equips AI agents and practitioners with a complete, repeatable execution workflow for **Designing Safe Soft Deletes, Unique Constraints, and Audit Triggers** (**Thiết kế Soft Delete An toàn, Ràng buộc Duy nhất và Audit Triggers**):
1. **Input Schema Enforcement / Kiểm tra đầu vào:** Validates 4 required input fields before execution begins.
2. **Structured 5-Step Workflow / Quy trình 5 bước chuẩn:** Guides execution from discovery and standards checks through final deliverable generation.
3. **Guardrails & Quality Gate / Kiểm soát chất lượng:** Enforces domain rules, highlights common failure modes, and provides a 4-item verification checklist.

## 2. When to Use & Sample Prompts / Khi nào sử dụng & Câu lệnh mẫu

- Users or compliance require 'undo' / trash-bin recovery or retaining referential history for deleted records.
- Soft-deleted records collide with UNIQUE constraints (e.g., re-registering an email after account deletion).
- Recording who changed what row, when, and from which old value to new value.

**Sample Prompts (EN / VI):**
- *"Use `sql-soft-delete-audit-history` to execute Designing Safe Soft Deletes, Unique Constraints, and Audit Triggers for my current project."*
- *"Áp dụng skill `sql-soft-delete-audit-history` (Thiết kế Soft Delete An toàn, Ràng buộc Duy nhất và Audit Triggers) cho dự án hiện tại và xuất checklist nghiệm thu."*
- *"Generate the required input template and verification checklist for Designing Safe Soft Deletes, Unique Constraints, and Audit Triggers."*

## 3. Core Principles & Standards / Nguyên tắc & Tiêu chuẩn

- Soft delete (deleted_at TIMESTAMPTZ) adds complexity to every query, unique index, and foreign key; use it only where business/undo logic requires it, and prefer audit/archive tables for pure compliance.
- Protect uniqueness on active rows with partial unique indexes (WHERE deleted_at IS NULL) rather than dropping uniqueness.
- Capture audit logs via database triggers reading transaction-local session metadata (actor_id, request_id) so direct SQL changes are also logged.

## 4. Required Inputs / Dữ liệu đầu vào

| Input Field | Requirement & Format |
| :--- | :--- |
| **Soft-Delete Scope** | Tables requiring soft delete and whether child records cascade soft-delete. |
| **Uniqueness Rules** | Unique columns (email, slug, code) that must allow reuse after deletion. |
| **Audit Requirements** | Fields to capture (actor, timestamp, old/new JSONB diff) and retention. |
| **PII & GDPR Erasure** | Whether 'right to be forgotten' requires hard-anonymizing soft-deleted rows. |

**Sample JSON Payload (`input.json`):**
```json
{
  "Soft-Delete Scope": "<Tables requiring soft delete and whether child r>",
  "Uniqueness Rules": "<Unique columns (email, slug, code) that must all>",
  "Audit Requirements": "<Fields to capture (actor, timestamp, old/new JSO>",
  "PII & GDPR Erasure": "<Whether 'right to be forgotten' requires hard-an>"
}
```

## 5. Step-by-Step Workflow / Quy trình thực hiện từng bước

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

## 6. Rules, Formulas & Guardrails / Quy tắc & Định mức kiểm soát

- Partial Unique Rule: CREATE UNIQUE INDEX ... ON tbl (col) WHERE deleted_at IS NULL allows re-creation after soft delete.
- No-Op Guard: Audit triggers must ignore updates where OLD and NEW are identical to prevent log bloat.
- GDPR Rule: Soft delete is NOT erasure; pair with a scheduled hard-anonymization job if PII retention limits apply.

## 7. Common Pitfalls & Verification Checklist / Lỗi thường gặp & Checklist nghiệm thu

### Common Pitfalls to Avoid
- [!] Keeping a standard UNIQUE constraint on email with soft deletes, blocking users from re-registering after deleting their account.
- [!] Forgetting WHERE deleted_at IS NULL in raw SQL reports or joins, leaking deleted records into analytics and UIs.
- [!] Storing audit logs in an unpartitioned table in the same hot schema without retention, eventually filling disk.

### Verification Checklist
- [ ] Soft-delete DDL with deleted_at TIMESTAMPTZ and partial unique indexes.
- [ ] Partitioned audit_log table and reusable PL/pgSQL audit trigger.
- [ ] Session actor-context injection pattern (set_config).
- [ ] Hard-erasure / PII scrubbing runbook for expired soft-deleted rows.

## 8. Installation & Repository Layout / Hướng dẫn Cài đặt & Cấu trúc Kho

### Quick Install / Cài đặt nhanh
```bash
git clone https://github.com/vbc-official/sql-soft-delete-audit-history.git
```

- **Antigravity Plugin:** Copy this repository into `%USERPROFILE%\.gemini\config\plugins\sql-soft-delete-audit-history` (Windows) or `~/.gemini/config/plugins/sql-soft-delete-audit-history` (macOS/Linux).
- **Standalone Skill (Antigravity / Claude Code / Codex / Cursor / Gemini CLI):** Copy `skills/sql-soft-delete-audit-history/` into `.agents/skills/sql-soft-delete-audit-history` or `.claude/skills/sql-soft-delete-audit-history`.

### Repository Layout / Cấu trúc tệp
```text
sql-soft-delete-audit-history/
├── SKILL.md                              # Bilingual EN/VI agent instruction specification
├── skills/sql-soft-delete-audit-history/SKILL.md         # Plugin-compatible skill path
├── plugin.json                           # Antigravity plugin manifest
├── README.md                             # Bilingual EN/VI user & SEO guide
└── assets/icon.svg
```

## License / Giấy phép

MIT License - Copyright (c) 2026 Vietnam Enterprise Community Development Co., Ltd. (VBC).
