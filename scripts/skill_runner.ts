import fs from "node:fs";
import path from "node:path";

export interface SkillInputSpec {
  field: string;
  detail: string;
}

export interface WorkflowStepSpec {
  stepTitle: string;
  actions: string[];
}

export interface SkillSpecification {
  id: string;
  slug: string;
  title: string;
  description: string;
  category: string;
  language: string;
  inputsRequired: SkillInputSpec[];
  workflowSteps: WorkflowStepSpec[];
  rules: string[];
  pitfalls: string[];
  checklist: string[];
}

export interface ValidationSummary {
  slug: string;
  ready: boolean;
  readinessPercent: number;
  presentFields: string[];
  missingFields: string[];
}

export const SKILL_SPEC: SkillSpecification = {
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
};

export function createInputTemplate(): Record<string, string> {
  const template: Record<string, string> = {};
  for (const item of SKILL_SPEC.inputsRequired) {
    template[item.field] = "";
  }
  return template;
}

export function validateSkillInput(payload: Record<string, unknown>): ValidationSummary {
  const presentFields: string[] = [];
  const missingFields: string[] = [];
  for (const item of SKILL_SPEC.inputsRequired) {
    const raw = payload[item.field];
    const hasValue = raw !== undefined && raw !== null && String(raw).trim().length > 0;
    if (hasValue) presentFields.push(item.field);
    else missingFields.push(item.field);
  }
  const total = SKILL_SPEC.inputsRequired.length;
  const readinessPercent = total > 0 ? Math.round((presentFields.length / total) * 1000) / 10 : 100;
  return { slug: SKILL_SPEC.slug, ready: missingFields.length === 0, readinessPercent, presentFields, missingFields };
}

function runCli(): void {
  const args = process.argv.slice(2);
  if (args.includes("--checklist")) {
    console.log(SKILL_SPEC.checklist.map((item, idx) => `${idx + 1}. [ ] ${item}`).join("\n"));
    return;
  }
  const tplIdx = args.indexOf("--template");
  if (tplIdx !== -1 && args[tplIdx + 1]) {
    const outPath = path.resolve(args[tplIdx + 1]);
    fs.writeFileSync(outPath, JSON.stringify(createInputTemplate(), null, 2) + "\n", "utf8");
    console.log("Wrote template:", outPath);
    return;
  }
  const valIdx = args.indexOf("--validate");
  if (valIdx !== -1 && args[valIdx + 1]) {
    const parsed = JSON.parse(fs.readFileSync(path.resolve(args[valIdx + 1]), "utf8")) as Record<string, unknown>;
    const result = validateSkillInput(parsed);
    console.log(JSON.stringify(result, null, 2));
    if (!result.ready) process.exitCode = 2;
    return;
  }
  console.log(JSON.stringify({
    id: SKILL_SPEC.id,
    slug: SKILL_SPEC.slug,
    title: SKILL_SPEC.title,
    category: SKILL_SPEC.category,
    inputs: SKILL_SPEC.inputsRequired.map((x) => x.field),
  }, null, 2));
}

if (process.argv[1] && process.argv[1].endsWith("skill_runner.ts")) {
  runCli();
}
