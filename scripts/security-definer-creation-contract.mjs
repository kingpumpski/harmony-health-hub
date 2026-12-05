#!/usr/bin/env node
import fs from "node:fs";
import path from "node:path";
import assert from "node:assert/strict";

const migrationsDir = path.join(process.cwd(), "supabase", "migrations");
const baselineMigration = "20260929230000_appointment_facility_authorization_hardening.sql";

function walk(dir, out = []) {
  if (!fs.existsSync(dir)) return out;
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(full, out);
    else if (entry.name.endsWith(".sql")) out.push(full);
  }
  return out;
}

const files = walk(migrationsDir)
  .filter((file) => path.basename(file) >= baselineMigration)
  .sort();

const overrideMigration = fs.readFileSync(
  path.join(migrationsDir, "20261205230000_harden_remaining_security_definer_search_paths.sql"),
  "utf8",
);
const forwardOverrides = new Set([
  "public.create_ai_report_request",
  "public.schedule_video_session",
  "public.transition_fertility_cycle_workflow",
  "public.has_facility_access",
  "public.current_user_has_facility_access",
  "public.get_missing_billing_tariffs",
  "public.patient_coverage_details",
  "public.pay_selected_invoice_items",
  "public.update_insurance_claim_financials",
  "public.transition_insurance_claim_canonical",
]);
for (const [signature] of [
  ["public.create_ai_report_request(uuid,text)"],
  ["public.schedule_video_session(uuid,timestamp with time zone,text)"],
  ["public.transition_fertility_cycle_workflow(uuid,text,text)"],
  ["public.has_facility_access(uuid,uuid)"],
  ["public.current_user_has_facility_access(uuid)"],
  ["public.get_missing_billing_tariffs(uuid)"],
  ["public.patient_coverage_details(uuid)"],
  ["public.pay_selected_invoice_items(uuid,uuid[],text,text)"],
  ["public.update_insurance_claim_financials(uuid,numeric,numeric,text,text)"],
  ["public.transition_insurance_claim_canonical(uuid,text,numeric,numeric,text,text)"],
]) {
  if (!overrideMigration.includes(`ALTER FUNCTION ${signature} SET search_path = '';`)) {
    throw new Error("Missing exact forward search_path override: " + signature);
  }
}

const failures = [];
let definerCount = 0;

for (const file of files) {
  const source = fs.readFileSync(file, "utf8").replace(/--.*$/gm, "");
  const declarations = [
    ...source.matchAll(
      /CREATE\s+(?:OR\s+REPLACE\s+)?FUNCTION\s+((?:public|private|[a-zA-Z_][a-zA-Z0-9_]*)\.[a-zA-Z_][a-zA-Z0-9_]*)\s*\([^)]*\)[\s\S]*?\bSECURITY\s+DEFINER\b[\s\S]*?(?=CREATE\s+(?:OR\s+REPLACE\s+)?FUNCTION\s+|$)/gi,
    ),
  ];

  for (const match of declarations) {
    const block = match[0];
    definerCount += 1;
    if (!/\bSET\s+search_path\s*(?:=|TO)\s*''/i.test(block) && !forwardOverrides.has(match[1])) {
      failures.push(
        `${path.relative(process.cwd(), file)}: ${match[1]} SECURITY DEFINER must use SET search_path = '' or an exact later ALTER FUNCTION override`,
      );
    }
  }
}

assert.equal(
  failures.length,
  0,
  "SECURITY DEFINER creation contract failed:\n" + failures.join("\n"),
);

console.log(
  "SECURITY DEFINER creation contract passed for " +
    definerCount +
    " post-baseline migration declarations.",
);
