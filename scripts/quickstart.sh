#!/usr/bin/env bash
set -euo pipefail

SKILL_ID="139"
SKILL_SLUG="dvo-zero-downtime-bluegreen-canary"
REPO_URL="https://github.com/vbc-official/dvo-zero-downtime-bluegreen-canary.git"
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
  printf '  - %s: %s\n' "Traffic Router" "Ingress/Mesh/LB mechanism (Argo Rollouts, Istio/Envoy, ALB target groups, Cloud Run)."
  printf '  - %s: %s\n' "Rollout Strategy" "Blue-Green (instant cutover + preview) or Canary (stepped percentage weights)."
  printf '  - %s: %s\n' "Analysis Metrics" "Prometheus/Datadog queries for HTTP 5xx rate, P99 latency, and business KPIs."
  printf '  - %s: %s\n' "Schema Compatibility" "Whether the release modifies database tables, columns, or queue message formats."
}

show_checklist() {
  printf 'Verification checklist for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. [ ] Blue-Green or Canary rollout manifest with stepped traffic weights"
  printf '%s\n' "2. [ ] Automated AnalysisTemplate / health-gate queries and abort thresholds"
  printf '%s\n' "3. [ ] Expand-and-contract migration plan verified for N / N+1 compatibility"
  printf '%s\n' "4. [ ] Zero-downtime load test and verified automatic rollback drill"
}

MODE="${1:---info}"
case "${MODE}" in
  --help|-h) show_help ;;
  --info) show_info ;;
  --inputs) show_inputs ;;
  --checklist) show_checklist ;;
  --playbook)
    printf 'Workflow Playbook for %s:\n' "${SKILL_SLUG}"
  printf '%s\n' "1. Verify Backward Compatibility (Expand-and-Contract)"
  printf '   - %s\n' "Ensure N and N+1 application versions can run concurrently against the same database schema and cache keys."
  printf '   - %s\n' "Defer column drops or breaking API removals to a subsequent cleanup release."
  printf '%s\n' "2. Define Progressive Traffic Steps and Preview Routes"
  printf '   - %s\n' "Configure Rollout or Load Balancer weights (e.g., 5% for 5m -> 25% for 10m -> 50% for 10m -> 100%)."
  printf '   - %s\n' "Expose a header-based or preview Service route so QA/smoke tests can hit the new version at 0% public traffic."
  printf '%s\n' "3. Attach Automated Analysis and Abort Gates"
  printf '   - %s\n' "Create AnalysisTemplate queries comparing canary vs baseline 5xx rate and P99 latency."
  printf '   - %s\n' "Configure automatic abort and traffic shift back to stable if failure thresholds breach."
  printf '%s\n' "4. Ensure Graceful Connection Draining"
  printf '   - %s\n' "Configure preStop hooks and load-balancer deregistration delay so in-flight requests finish cleanly."
  printf '   - %s\n' "Set keepalive timeouts on the app slightly higher than the upstream LB idle timeout."
  printf '%s\n' "5. Execute Dry-Run, Live Canary, and Rollback Drill"
  printf '   - %s\n' "Run a synthetic load test during rollout and verify zero dropped requests across pod transitions."
  printf '   - %s\n' "Test an intentional canary failure to confirm automated rollback completes within target SLA."
    printf '\nRules & Guardrails:\n'
  printf '  * %s\n' "App keepalive_timeout > Load Balancer idle_timeout (prevents race-condition 502s on reused connections)."
  printf '  * %s\n' "Abort gate baseline: canary 5xx > 1% OR canary P99 > 1.5x baseline over 2 consecutive intervals -> auto-rollback."
  printf '  * %s\n' "Minimum canary sample size: do not judge error percentages on < 100 requests; extend step duration on low-traffic services."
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
