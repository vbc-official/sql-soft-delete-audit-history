#!/usr/bin/env python3
"""Python runner and input validator for sql-soft-delete-audit-history."""

import argparse
import json
import sys
from pathlib import Path
from typing import Any, Dict, List

SKILL_SPEC: Dict[str, Any] = json.loads(r"""{
  "id": "069",
  "slug": "sql-soft-delete-audit-history",
  "title": "Designing Safe Soft Deletes, Unique Constraints, and Audit Triggers",
  "description": "Implements soft deletes without breaking unique constraints or foreign keys, paired with tamper-evident audit history triggers.",
  "category": "Database & SQL Engineering",
  "language": "en",
  "nd30Compliant": false,
  "inputsRequired": [
    {
      "field": "Soft-Delete Scope",
      "detail": "Tables requiring soft delete and whether child records cascade soft-delete."
    },
    {
      "field": "Uniqueness Rules",
      "detail": "Unique columns (email, slug, code) that must allow reuse after deletion."
    },
    {
      "field": "Audit Requirements",
      "detail": "Fields to capture (actor, timestamp, old/new JSONB diff) and retention."
    },
    {
      "field": "PII & GDPR Erasure",
      "detail": "Whether 'right to be forgotten' requires hard-anonymizing soft-deleted rows."
    }
  ],
  "workflowSteps": [
    {
      "stepTitle": "Add Nullable deleted_at and Partial Unique Indexes",
      "actions": [
        "Use deleted_at TIMESTAMPTZ NULL (not a boolean is_deleted) so deletion time is recorded.",
        "Replace table-wide UNIQUE (email) with CREATE UNIQUE INDEX uq_users_email_active ON users (email) WHERE deleted_at IS NULL;"
      ]
    },
    {
      "stepTitle": "Protect Active Queries and Cascading Semantics",
      "actions": [
        "Provide active-only views or partial indexes (WHERE deleted_at IS NULL) for hot queries.",
        "Define explicit application/trigger behavior for child entities when a parent is soft-deleted (e.g., prevent orphan active children)."
      ]
    },
    {
      "stepTitle": "Build an Append-Only Audit History Table",
      "actions": [
        "Create audit_log (id, table_name, record_id, action [INSERT/UPDATE/DELETE], actor_id, request_id, old_data JSONB, new_data JSONB, changed_at TIMESTAMPTZ).",
        "Partition audit_log by month and restrict UPDATE/DELETE privileges on it."
      ]
    },
    {
      "stepTitle": "Attach Lightweight Audit Triggers",
      "actions": [
        "Write a generic PL/pgSQL trigger function that skips no-op updates (IF NEW IS NOT DISTINCT FROM OLD THEN RETURN NEW; END IF).",
        "Read actor context via current_setting('app.actor_id', true) set with set_config(..., true) in the request transaction."
      ]
    },
    {
      "stepTitle": "Support GDPR Hard Erasure",
      "actions": [
        "Provide an explicit hard-delete or PII-scrubbing procedure for expired soft-deleted records to satisfy legal erasure requests.",
        "Verify scrubbed records do not break historical aggregate reports."
      ]
    }
  ],
  "rules": [
    "Partial Unique Rule: CREATE UNIQUE INDEX ... ON tbl (col) WHERE deleted_at IS NULL allows re-creation after soft delete.",
    "No-Op Guard: Audit triggers must ignore updates where OLD and NEW are identical to prevent log bloat.",
    "GDPR Rule: Soft delete is NOT erasure; pair with a scheduled hard-anonymization job if PII retention limits apply."
  ],
  "pitfalls": [
    "Keeping a standard UNIQUE constraint on email with soft deletes, blocking users from re-registering after deleting their account.",
    "Forgetting WHERE deleted_at IS NULL in raw SQL reports or joins, leaking deleted records into analytics and UIs.",
    "Storing audit logs in an unpartitioned table in the same hot schema without retention, eventually filling disk."
  ],
  "checklist": [
    "Soft-delete DDL with deleted_at TIMESTAMPTZ and partial unique indexes.",
    "Partitioned audit_log table and reusable PL/pgSQL audit trigger.",
    "Session actor-context injection pattern (set_config).",
    "Hard-erasure / PII scrubbing runbook for expired soft-deleted rows."
  ]
}""")


def build_template() -> Dict[str, str]:
    """Create starter JSON keyed by every required field."""
    return {item["field"]: "" for item in SKILL_SPEC["inputsRequired"]}


def validate_payload(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Validate input JSON against required fields."""
    missing: List[str] = []
    present: List[str] = []
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        val = payload.get(field)
        if val is None or (isinstance(val, str) and not val.strip()):
            missing.append(field)
        else:
            present.append(field)
    total = len(SKILL_SPEC["inputsRequired"])
    score = round((len(present) / total) * 100, 1) if total else 100.0
    return {
        "skill": SKILL_SPEC["slug"],
        "ready": len(missing) == 0,
        "readinessPercent": score,
        "presentFields": present,
        "missingFields": missing,
    }


def render_runbook(payload: Dict[str, Any]) -> str:
    """Render structured Markdown runbook from supplied inputs."""
    lines = [
        f"# Runbook: [{SKILL_SPEC['id']}] {SKILL_SPEC['title']}",
        f"- Category: {SKILL_SPEC['category']}",
        "",
        "## Provided Inputs",
    ]
    for item in SKILL_SPEC["inputsRequired"]:
        field = item["field"]
        lines.append(f"- **{field}**: {payload.get(field, '<missing>')}")
    lines.append("")
    lines.append("## Workflow Steps")
    for idx, step in enumerate(SKILL_SPEC["workflowSteps"], start=1):
        lines.append(f"{idx}. **{step['stepTitle']}**")
        for act in step["actions"]:
            lines.append(f"   - {act}")
    lines.append("")
    lines.append("## Checklist")
    for chk in SKILL_SPEC["checklist"]:
        lines.append(f"- [ ] {chk}")
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=f"Runner for {SKILL_SPEC['slug']}")
    parser.add_argument("--info", action="store_true")
    parser.add_argument("--checklist", action="store_true")
    parser.add_argument("--template", metavar="FILE")
    parser.add_argument("--validate", metavar="FILE")
    parser.add_argument("--runbook", metavar="FILE")
    args = parser.parse_args()

    if args.template:
        out_path = Path(args.template)
        out_path.write_text(json.dumps(build_template(), indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"Wrote starter input template to {out_path}")
        return 0
    if args.validate:
        data = json.loads(Path(args.validate).read_text(encoding="utf-8"))
        report = validate_payload(data)
        print(json.dumps(report, indent=2, ensure_ascii=False))
        return 0 if report["ready"] else 2
    if args.runbook:
        data = json.loads(Path(args.runbook).read_text(encoding="utf-8"))
        print(render_runbook(data))
        return 0
    if args.checklist:
        for idx, chk in enumerate(SKILL_SPEC["checklist"], start=1):
            print(f"{idx}. [ ] {chk}")
        return 0

    print(json.dumps({
        "id": SKILL_SPEC["id"],
        "slug": SKILL_SPEC["slug"],
        "title": SKILL_SPEC["title"],
        "category": SKILL_SPEC["category"],
        "requiredInputCount": len(SKILL_SPEC["inputsRequired"]),
        "workflowStepCount": len(SKILL_SPEC["workflowSteps"]),
    }, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
