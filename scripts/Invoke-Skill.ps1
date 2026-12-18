<#
.SYNOPSIS
PowerShell runner for standalone skill repository dvo-zero-downtime-bluegreen-canary.
#>
[CmdletBinding()]
param(
    [ValidateSet('Info', 'Checklist', 'Template', 'Validate', 'InstallLocal')]
    [string]$Mode = 'Info',
    [string]$Path = '',
    [string]$TargetDir = '.agents/skills/dvo-zero-downtime-bluegreen-canary'
)

$ErrorActionPreference = 'Stop'
$SkillId = '139'
$SkillSlug = 'dvo-zero-downtime-bluegreen-canary'
$RepoUrl = 'https://github.com/vbc-official/dvo-zero-downtime-bluegreen-canary.git'

$RequiredInputs = @(
    @{ Field = 'Traffic Router'; Detail = 'Ingress/Mesh/LB mechanism (Argo Rollouts, Istio/Envoy, ALB target groups, Cloud Run).' },
    @{ Field = 'Rollout Strategy'; Detail = 'Blue-Green (instant cutover + preview) or Canary (stepped percentage weights).' },
    @{ Field = 'Analysis Metrics'; Detail = 'Prometheus/Datadog queries for HTTP 5xx rate, P99 latency, and business KPIs.' },
    @{ Field = 'Schema Compatibility'; Detail = 'Whether the release modifies database tables, columns, or queue message formats.' }
)
$Checklist = @(
    'Blue-Green or Canary rollout manifest with stepped traffic weights',
    'Automated AnalysisTemplate / health-gate queries and abort thresholds',
    'Expand-and-contract migration plan verified for N / N+1 compatibility',
    'Zero-downtime load test and verified automatic rollback drill'
)

switch ($Mode) {
    'Info' {
        [PSCustomObject]@{
            Id = $SkillId
            Slug = $SkillSlug
            Title = 'Zero-Downtime Blue-Green and Canary Progressive Rollouts'
            Category = 'Cloud, DevOps & Platform'
            RequiredInputs = $RequiredInputs.Count
            ChecklistItems = $Checklist.Count
            CloneCommand = "git clone $RepoUrl $TargetDir"
        } | Format-List
    }
    'Checklist' {
        for ($i = 0; $i -lt $Checklist.Count; $i++) {
            Write-Output ("{0}. [ ] {1}" -f ($i + 1), $Checklist[$i])
        }
    }
    'Template' {
        $outPath = if ($Path) { $Path } else { "$SkillSlug-input.json" }
        $tpl = [ordered]@{}
        foreach ($item in $RequiredInputs) { $tpl[$item.Field] = '' }
        $tpl | ConvertTo-Json -Depth 4 | Set-Content -Path $outPath -Encoding UTF8
        Write-Output "Created template at $outPath"
    }
    'Validate' {
        if (-not $Path -or -not (Test-Path $Path)) { throw "Provide an existing JSON file via -Path." }
        $payload = Get-Content -Path $Path -Raw -Encoding UTF8 | ConvertFrom-Json
        $missing = @()
        $present = @()
        foreach ($item in $RequiredInputs) {
            $f = $item.Field
            $val = $payload.$f
            if ($null -eq $val -or [string]::IsNullOrWhiteSpace([string]$val)) { $missing += $f } else { $present += $f }
        }
        [PSCustomObject]@{ Skill = $SkillSlug; Ready = ($missing.Count -eq 0); Present = $present; Missing = $missing } | ConvertTo-Json -Depth 4
        if ($missing.Count -gt 0) { exit 2 }
    }
    'InstallLocal' {
        git clone $RepoUrl $TargetDir
    }
}
