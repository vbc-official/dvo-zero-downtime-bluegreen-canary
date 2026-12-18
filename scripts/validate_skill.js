#!/usr/bin/env node
"use strict";

const fs = require("fs");
const path = require("path");

const SKILL_SPEC = {
  "id": "139",
  "slug": "dvo-zero-downtime-bluegreen-canary",
  "title": "Zero-Downtime Blue-Green and Canary Progressive Rollouts",
  "description": "Orchestrates zero-downtime blue-green and canary releases with automated metric gates, backward-compatible database migrations, and instant traffic rollback.",
  "category": "Cloud, DevOps & Platform",
  "language": "en",
  "nd30Compliant": false,
  "inputsRequired": [
    {
      "field": "Traffic Router",
      "detail": "Ingress/Mesh/LB mechanism (Argo Rollouts, Istio/Envoy, ALB target groups, Cloud Run)."
    },
    {
      "field": "Rollout Strategy",
      "detail": "Blue-Green (instant cutover + preview) or Canary (stepped percentage weights)."
    },
    {
      "field": "Analysis Metrics",
      "detail": "Prometheus/Datadog queries for HTTP 5xx rate, P99 latency, and business KPIs."
    },
    {
      "field": "Schema Compatibility",
      "detail": "Whether the release modifies database tables, columns, or queue message formats."
    }
  ],
  "workflowSteps": [
    {
      "stepTitle": "Verify Backward Compatibility (Expand-and-Contract)",
      "actions": [
        "Ensure N and N+1 application versions can run concurrently against the same database schema and cache keys.",
        "Defer column drops or breaking API removals to a subsequent cleanup release."
      ]
    },
    {
      "stepTitle": "Define Progressive Traffic Steps and Preview Routes",
      "actions": [
        "Configure Rollout or Load Balancer weights (e.g., 5% for 5m -> 25% for 10m -> 50% for 10m -> 100%).",
        "Expose a header-based or preview Service route so QA/smoke tests can hit the new version at 0% public traffic."
      ]
    },
    {
      "stepTitle": "Attach Automated Analysis and Abort Gates",
      "actions": [
        "Create AnalysisTemplate queries comparing canary vs baseline 5xx rate and P99 latency.",
        "Configure automatic abort and traffic shift back to stable if failure thresholds breach."
      ]
    },
    {
      "stepTitle": "Ensure Graceful Connection Draining",
      "actions": [
        "Configure preStop hooks and load-balancer deregistration delay so in-flight requests finish cleanly.",
        "Set keepalive timeouts on the app slightly higher than the upstream LB idle timeout."
      ]
    },
    {
      "stepTitle": "Execute Dry-Run, Live Canary, and Rollback Drill",
      "actions": [
        "Run a synthetic load test during rollout and verify zero dropped requests across pod transitions.",
        "Test an intentional canary failure to confirm automated rollback completes within target SLA."
      ]
    }
  ],
  "rules": [
    "App keepalive_timeout > Load Balancer idle_timeout (prevents race-condition 502s on reused connections).",
    "Abort gate baseline: canary 5xx > 1% OR canary P99 > 1.5x baseline over 2 consecutive intervals -> auto-rollback.",
    "Minimum canary sample size: do not judge error percentages on < 100 requests; extend step duration on low-traffic services."
  ],
  "pitfalls": [
    "Running DROP COLUMN or NOT NULL without default in a pre-deploy migration while old blue pods are still serving traffic.",
    "Using sticky sessions or in-memory local state that breaks when requests split across canary and stable.",
    "Deleting old ReplicaSets immediately on cutover, forcing a slow image pull/rebuild on rollback."
  ],
  "checklist": [
    "Blue-Green or Canary rollout manifest with stepped traffic weights",
    "Automated AnalysisTemplate / health-gate queries and abort thresholds",
    "Expand-and-contract migration plan verified for N / N+1 compatibility",
    "Zero-downtime load test and verified automatic rollback drill"
  ]
};

function buildTemplate() {
  const tpl = {};
  for (const item of SKILL_SPEC.inputsRequired) {
    tpl[item.field] = "";
  }
  return tpl;
}

function validateInput(payload) {
  const present = [];
  const missing = [];
  for (const item of SKILL_SPEC.inputsRequired) {
    const val = payload[item.field];
    if (val === undefined || val === null || String(val).trim() === "") missing.push(item.field);
    else present.push(item.field);
  }
  const total = SKILL_SPEC.inputsRequired.length;
  const score = total > 0 ? Math.round((present.length / total) * 1000) / 10 : 100;
  return { slug: SKILL_SPEC.slug, ready: missing.length === 0, readinessPercent: score, presentFields: present, missingFields: missing };
}

function main() {
  const args = process.argv.slice(2);
  const tplIdx = args.indexOf("--template");
  if (tplIdx !== -1 && args[tplIdx + 1]) {
    const target = path.resolve(args[tplIdx + 1]);
    fs.writeFileSync(target, JSON.stringify(buildTemplate(), null, 2) + "\n", "utf8");
    console.log("Created template:", target);
    return;
  }
  const valIdx = args.indexOf("--validate");
  if (valIdx !== -1 && args[valIdx + 1]) {
    const result = validateInput(JSON.parse(fs.readFileSync(path.resolve(args[valIdx + 1]), "utf8")));
    console.log(JSON.stringify(result, null, 2));
    if (!result.ready) process.exitCode = 2;
    return;
  }
  if (args.includes("--checklist")) {
    SKILL_SPEC.checklist.forEach((item, i) => console.log(`${i + 1}. [ ] ${item}`));
    return;
  }
  console.log(JSON.stringify({
    id: SKILL_SPEC.id,
    slug: SKILL_SPEC.slug,
    title: SKILL_SPEC.title,
    category: SKILL_SPEC.category,
    requiredFields: SKILL_SPEC.inputsRequired.map((x) => x.field),
  }, null, 2));
}

if (require.main === module) {
  main();
}

module.exports = { SKILL_SPEC, buildTemplate, validateInput };
