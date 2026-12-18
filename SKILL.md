---
name: dvo-zero-downtime-bluegreen-canary
description: >-
  Use when: Deployments cause brief 502/504 errors, dropped WebSockets, or customer-visible regressions across 100% of users simultaneously. Orchestrates zero-downtime blue-green and canary releases with automated metric gates, backward-compatible database migrations, and instant traffic rollback. Produces: Blue-Green or Canary rollout manifest with stepped traffic weights. | Kích hoạt khi cần: Triển khai không gián đoạn theo mô hình Blue-Green và Canary - Điều phối phát hành Blue-Green và Canary không downtime với cổng kiểm tra chỉ số tự động, migration database tương thích ngược và rollback lưu lượng tức thì..
---

# Zero-Downtime Blue-Green and Canary Progressive Rollouts (Triển khai không gián đoạn theo mô hình Blue-Green và Canary)

> **Language Rule / Quy tắc ngôn ngữ:** Respond in the user's language (English or Vietnamese) or bilingually when requested.
> **Category / Danh mục:** Cloud, DevOps & Platform | **Repository:** `vbc-official/dvo-zero-downtime-bluegreen-canary`
> **VI Summary:** Điều phối phát hành Blue-Green và Canary không downtime với cổng kiểm tra chỉ số tự động, migration database tương thích ngược và rollback lưu lượng tức thì.

## 1. When to Use / Khi nào kích hoạt
- Deployments cause brief 502/504 errors, dropped WebSockets, or customer-visible regressions across 100% of users simultaneously.
- Adopting Argo Rollouts, Flagger, AWS ALB weighted target groups, or Nginx/Envoy traffic splitting.
- Coordinating application rollouts that include schema changes or API contract updates.

## 2. Core Principles & Standards / Nguyên tắc & Tiêu chuẩn
- Never couple destructive database migrations with code deploys; always use expand-and-contract (backward-compatible) migrations.
- Gate every canary traffic increment (e.g., 5% -> 25% -> 50% -> 100%) on automated error-rate and P99 latency checks.
- Verify instant rollback (< 30 seconds) by keeping the previous version warm until soak checks pass.

## 3. Required Inputs / Dữ liệu đầu vào
| Input Field | Requirement & Format |
| :--- | :--- |
| **Traffic Router** | Ingress/Mesh/LB mechanism (Argo Rollouts, Istio/Envoy, ALB target groups, Cloud Run). |
| **Rollout Strategy** | Blue-Green (instant cutover + preview) or Canary (stepped percentage weights). |
| **Analysis Metrics** | Prometheus/Datadog queries for HTTP 5xx rate, P99 latency, and business KPIs. |
| **Schema Compatibility** | Whether the release modifies database tables, columns, or queue message formats. |

## 4. Step-by-Step Workflow / Quy trình thực hiện
### Step 1: Verify Backward Compatibility (Expand-and-Contract)
  - Ensure N and N+1 application versions can run concurrently against the same database schema and cache keys.
  - Defer column drops or breaking API removals to a subsequent cleanup release.

### Step 2: Define Progressive Traffic Steps and Preview Routes
  - Configure Rollout or Load Balancer weights (e.g., 5% for 5m -> 25% for 10m -> 50% for 10m -> 100%).
  - Expose a header-based or preview Service route so QA/smoke tests can hit the new version at 0% public traffic.

### Step 3: Attach Automated Analysis and Abort Gates
  - Create AnalysisTemplate queries comparing canary vs baseline 5xx rate and P99 latency.
  - Configure automatic abort and traffic shift back to stable if failure thresholds breach.

### Step 4: Ensure Graceful Connection Draining
  - Configure preStop hooks and load-balancer deregistration delay so in-flight requests finish cleanly.
  - Set keepalive timeouts on the app slightly higher than the upstream LB idle timeout.

### Step 5: Execute Dry-Run, Live Canary, and Rollback Drill
  - Run a synthetic load test during rollout and verify zero dropped requests across pod transitions.
  - Test an intentional canary failure to confirm automated rollback completes within target SLA.

## 5. Rules, Formulas & Guardrails / Quy tắc kiểm soát
- App keepalive_timeout > Load Balancer idle_timeout (prevents race-condition 502s on reused connections).
- Abort gate baseline: canary 5xx > 1% OR canary P99 > 1.5x baseline over 2 consecutive intervals -> auto-rollback.
- Minimum canary sample size: do not judge error percentages on < 100 requests; extend step duration on low-traffic services.

## 6. Common Pitfalls & Verification Checklist / Lỗi thường gặp & Checklist nghiệm thu
### Common Pitfalls to Avoid
- [!] Running DROP COLUMN or NOT NULL without default in a pre-deploy migration while old blue pods are still serving traffic.
- [!] Using sticky sessions or in-memory local state that breaks when requests split across canary and stable.
- [!] Deleting old ReplicaSets immediately on cutover, forcing a slow image pull/rebuild on rollback.

### Verification Checklist
- [ ] Blue-Green or Canary rollout manifest with stepped traffic weights
- [ ] Automated AnalysisTemplate / health-gate queries and abort thresholds
- [ ] Expand-and-contract migration plan verified for N / N+1 compatibility
- [ ] Zero-downtime load test and verified automatic rollback drill
