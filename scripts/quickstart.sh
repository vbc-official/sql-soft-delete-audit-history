#!/usr/bin/env bash
set -euo pipefail

SKILL_ID="069"
SKILL_SLUG="sql-soft-delete-audit-history"
REPO_URL="https://github.com/vbc-official/sql-soft-delete-audit-history.git"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

show_help() {
  cat <<EOF
Usage: bash scripts/quickstart.sh [--info | --inputs | --checklist | --template FILE | --validate FILE | --install DIR]
Skill: [${SKILL_ID}] ${SKILL_SLUG}
EOF
}

show_info() {
  printf 'Skill ID: %s\n' "${SKILL_ID}"
  printf 'Slug:     %s\n' "${SKILL_SLUG}"
  printf 'Repo:     %s\n' "${REPO_URL}"
}

show_inputs() {
  printf 'Required inputs for %s:\n' "${SKILL_SLUG}"
  printf '  - %s: %s\n' "Soft-Delete Scope" "Tables requiring soft delete and whether child records cascade soft-delete."
  printf '  - %s: %s\n' "Uniqueness Rules" "Unique columns (email, slug, code) that must allow reuse after deletion."
  printf '  - %s: %s\n' "Audit Requirements" "Fields to capture (actor, timestamp, old/new JSONB diff) and retention."
  printf '  - %s: %s\n' "PII & GDPR Erasure" "Whether 'right to be forgotten' requires hard-anonymizing soft-deleted rows."
}

show_checklist() {
  printf 'Verification checklist for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. [ ] Soft-delete DDL with deleted_at TIMESTAMPTZ and partial unique indexes."
  printf '%s\n' "2. [ ] Partitioned audit_log table and reusable PL/pgSQL audit trigger."
  printf '%s\n' "3. [ ] Session actor-context injection pattern (set_config)."
  printf '%s\n' "4. [ ] Hard-erasure / PII scrubbing runbook for expired soft-deleted rows."
}

MODE="${1:---info}"
case "${MODE}" in
  --help|-h) show_help ;;
  --info) show_info ;;
  --inputs) show_inputs ;;
  --checklist) show_checklist ;;
  --playbook)
    printf 'Workflow Playbook for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. Add Nullable deleted_at and Partial Unique Indexes"
  printf '   - %s\n' "Use deleted_at TIMESTAMPTZ NULL (not a boolean is_deleted) so deletion time is recorded."
  printf '   - %s\n' "Replace table-wide UNIQUE (email) with CREATE UNIQUE INDEX uq_users_email_active ON users (email) WHERE deleted_at IS NULL;"
  printf '%s\n' "2. Protect Active Queries and Cascading Semantics"
  printf '   - %s\n' "Provide active-only views or partial indexes (WHERE deleted_at IS NULL) for hot queries."
  printf '   - %s\n' "Define explicit application/trigger behavior for child entities when a parent is soft-deleted (e.g., prevent orphan active children)."
  printf '%s\n' "3. Build an Append-Only Audit History Table"
  printf '   - %s\n' "Create audit_log (id, table_name, record_id, action [INSERT/UPDATE/DELETE], actor_id, request_id, old_data JSONB, new_data JSONB, changed_at TIMESTAMPTZ)."
  printf '   - %s\n' "Partition audit_log by month and restrict UPDATE/DELETE privileges on it."
  printf '%s\n' "4. Attach Lightweight Audit Triggers"
  printf '   - %s\n' "Write a generic PL/pgSQL trigger function that skips no-op updates (IF NEW IS NOT DISTINCT FROM OLD THEN RETURN NEW; END IF)."
  printf '   - %s\n' "Read actor context via current_setting('app.actor_id', true) set with set_config(..., true) in the request transaction."
  printf '%s\n' "5. Support GDPR Hard Erasure"
  printf '   - %s\n' "Provide an explicit hard-delete or PII-scrubbing procedure for expired soft-deleted records to satisfy legal erasure requests."
  printf '   - %s\n' "Verify scrubbed records do not break historical aggregate reports."
    printf '\nRules & Guardrails:\n'
  printf '  * %s\n' "Partial Unique Rule: CREATE UNIQUE INDEX ... ON tbl (col) WHERE deleted_at IS NULL allows re-creation after soft delete."
  printf '  * %s\n' "No-Op Guard: Audit triggers must ignore updates where OLD and NEW are identical to prevent log bloat."
  printf '  * %s\n' "GDPR Rule: Soft delete is NOT erasure; pair with a scheduled hard-anonymization job if PII retention limits apply."
    ;;
  --template)
    OUT_FILE="${2:-input-template.json}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --template "${OUT_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --template "${OUT_FILE}"; fi
    ;;
  --validate)
    IN_FILE="${2:?Missing input JSON file path}"
    if command -v python >/dev/null 2>&1; then python "${SCRIPT_DIR}/run_skill.py" --validate "${IN_FILE}"; else node "${SCRIPT_DIR}/validate_skill.js" --validate "${IN_FILE}"; fi
    ;;
  --install)
    TARGET_DIR="${2:-.agents/skills/${SKILL_SLUG}}"
    git clone "${REPO_URL}" "${TARGET_DIR}"
    ;;
  *)
    show_help
    exit 1
    ;;
esac
