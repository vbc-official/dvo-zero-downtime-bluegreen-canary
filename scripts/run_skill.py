#!/usr/bin/env python3
"""Python runner and input validator for dvo-zero-downtime-bluegreen-canary."""

import argparse
import json
import sys
from pathlib import Path
from typing import Any, Dict, List

SKILL_SPEC: Dict[str, Any] = json.loads(r"""{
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
