# Threat Intelligence Pipeline — Example Plan

## Overview

An automated threat intelligence pipeline that collects Indicators of Compromise (IOCs) from open-source feeds, enriches them with context, correlates across sources, prioritizes by risk severity, and generates analyst briefs for the security team. Runs continuously on a schedule.

This example showcases AO as a **security operations system** — multiple specialized agents form an intel pipeline where raw threat data flows through collection, enrichment, correlation, and analysis phases before producing actionable intelligence. Decision contracts determine severity, and verdict-based routing ensures critical threats get immediate escalation while low-priority indicators are batched.

---

## Agents

| Agent | Model | Role |
|---|---|---|
| **ioc-collector** | `claude-haiku-4-5` | Fast feed scanner — ingests IOC feeds, deduplicates, normalizes to structured format |
| **threat-enricher** | `claude-sonnet-4-6` | Context builder — enriches IOCs with MITRE ATT&CK mappings, affected software, known campaigns |
| **correlation-analyst** | `claude-sonnet-4-6` | Pattern finder — correlates IOCs across sources, identifies clusters and campaigns |
| **risk-assessor** | `claude-opus-4-6` | Senior analyst — scores threat severity, prioritizes by organizational risk, issues triage verdicts |
| **brief-writer** | `claude-sonnet-4-6` | Intelligence writer — produces analyst-ready briefs, executive summaries, and distribution-ready reports |

**Models used:** 3 different models (Haiku, Sonnet, Opus) — Haiku for high-volume feed ingestion, Sonnet for enrichment and writing, Opus for the critical risk assessment decision.

---

## Phase Pipeline

```
1. fetch-feeds            (command)   — Pull IOC data from configured feeds, write to data/
2. collect-iocs           (agent)     — ioc-collector normalizes, deduplicates, structures raw IOC data
3. enrich-threats         (agent)     — threat-enricher adds ATT&CK mappings, campaign context, CVE links
4. correlate-indicators   (agent)     — correlation-analyst clusters IOCs, identifies campaigns, finds patterns
5. assess-risk            (agent)     — risk-assessor scores severity, issues triage verdict
                                        Decision contract: { verdict: critical|elevated|routine }
   on_verdict:
     critical → write-brief (urgent brief) → generate-alert
     elevated → write-brief (standard brief)
     routine  → generate-summary (batch into daily digest, skip individual brief)
6. write-brief            (agent)     — brief-writer produces analyst-ready threat intelligence brief
7. generate-alert         (command)   — Format and write urgent alert for immediate distribution
8. generate-summary       (command)   — Compile routine IOCs into daily digest report
```

### Key Routing

- **Collection → Enrichment → Correlation** runs in strict sequence (each phase builds on the previous)
- **Risk assessment** uses a decision contract with 3 severity levels: critical, elevated, routine
- **Critical threats** get a full brief AND an alert file for immediate distribution
- **Elevated threats** get a standard brief but no immediate alert
- **Routine indicators** skip individual briefs entirely — batched into daily digest
- This routing prevents alert fatigue: only genuinely critical threats trigger urgent output

---

## Workflows

### `threat-sweep` (default)
Full pipeline: fetch feeds → collect → enrich → correlate → assess risk → route by severity → output

### `quick-check`
Lightweight scan: fetch feeds → collect IOCs → output raw collection (no enrichment/correlation)
Useful for quick pulse checks or when feeds are down.

### `reprocess`
Skip feed fetching, re-run enrichment → correlation → assessment on existing collected IOCs.
Useful when enrichment sources are updated or risk scoring criteria change.

---

## Schedule

```yaml
continuous-sweep:
  cron: "0 */4 * * *"       # Every 4 hours, 24/7
  workflow_ref: threat-sweep
  description: "Continuous threat intelligence sweep — collect, enrich, assess"

morning-brief:
  cron: "0 8 * * 1-5"       # 8 AM ET, weekdays
  workflow_ref: threat-sweep
  description: "Morning sweep producing daily brief for analyst shift handoff"
  timezone: America/New_York

quick-hourly:
  cron: "30 * * * *"        # Every hour at :30
  workflow_ref: quick-check
  description: "Hourly quick check for new IOCs — lightweight, no enrichment"
```

---

## MCP Servers

- **filesystem** — read/write IOC data files, threat briefs, alert outputs, configuration
- **sequential-thinking** — used by risk-assessor for structured reasoning through threat severity scoring
- **web search** — used by threat-enricher to look up CVE details, campaign attribution, vendor advisories

---

## Supporting Files

```
examples/threat-intel/
├── .ao/workflows/
│   ├── agents.yaml
│   ├── phases.yaml
│   ├── workflows.yaml
│   ├── schedules.yaml
│   └── mcp-servers.yaml
├── config/
│   ├── feeds.yaml              # IOC feed URLs and source configuration
│   ├── risk-scoring.yaml       # Severity scoring weights and thresholds
│   └── mitre-mappings.yaml     # MITRE ATT&CK tactic/technique reference subset
├── data/                       # Raw and processed IOC data (gitignored except .gitkeep)
├── briefs/                     # Generated analyst briefs (gitignored except .gitkeep)
├── alerts/                     # Urgent alert files (gitignored except .gitkeep)
├── scripts/
│   ├── fetch-feeds.sh          # Pulls IOC data from configured feeds (simulated for demo)
│   ├── generate-alert.sh       # Formats critical threat alert for distribution
│   └── generate-summary.sh     # Compiles routine IOCs into daily digest
├── sample-data/
│   └── sample-iocs.json        # Example IOC feed data for testing without live feeds
├── PLAN.md
├── CLAUDE.md
└── README.md
```

---

## AO Features Demonstrated

1. **Scheduled workflows** — continuous 4-hour sweeps, daily morning brief, hourly quick checks
2. **Command phases** — shell scripts for feed fetching, alert generation, digest compilation
3. **Decision contracts** — structured severity verdicts (critical/elevated/routine) with confidence scores
4. **Multi-agent pipeline** — 5 agents forming a full intelligence cycle: collect → enrich → correlate → assess → write
5. **Verdict-based routing** — critical threats get full briefs + alerts, elevated get briefs, routine get batched
6. **Multi-model routing** — Haiku for high-volume collection, Sonnet for enrichment/writing, Opus for risk decisions
7. **Output contracts** — structured IOC JSON, standardized brief format, alert templates
8. **Multiple workflows** — full sweep, quick check, and reprocess workflows for different operational needs

---

## Output Contracts

### Collected IOCs (`data/collected-iocs.json`)
```json
[
  {
    "id": "ioc-001",
    "type": "ip" | "domain" | "hash" | "url" | "email" | "cve",
    "value": "203.0.113.42",
    "source": "feed-name",
    "first_seen": "2026-03-30T08:00:00Z",
    "tags": ["malware", "c2"],
    "raw_context": "description from feed"
  }
]
```

### Enriched IOCs (`data/enriched-iocs.json`)
```json
[
  {
    "id": "ioc-001",
    "type": "ip",
    "value": "203.0.113.42",
    "mitre_tactics": ["TA0011"],
    "mitre_techniques": ["T1071.001"],
    "associated_malware": ["Cobalt Strike"],
    "associated_campaigns": ["APT29-2026Q1"],
    "cves": ["CVE-2026-XXXX"],
    "confidence": 0.85,
    "enrichment_sources": ["mitre", "web-search"]
  }
]
```

### Risk Verdicts (`data/risk-verdicts.json`)
```json
[
  {
    "ioc_id": "ioc-001",
    "severity": "critical" | "elevated" | "routine",
    "risk_score": 9.2,
    "reasoning": "Active C2 infrastructure linked to APT29 campaign targeting our sector",
    "recommended_actions": ["block at firewall", "scan endpoints for beacon activity"],
    "confidence": 0.9
  }
]
```

---

## Decision Contracts

### Risk Assessment Verdict
```yaml
field: aggregate_severity
logic: |
  If any IOC scored "critical" → aggregate_severity = "critical"
  If no critical but any "elevated" → aggregate_severity = "elevated"
  If all IOCs are "routine" → aggregate_severity = "routine"
options:
  - verdict: critical
    description: Active threat requiring immediate response — produce urgent brief and alert
  - verdict: elevated
    description: Notable threat requiring awareness — produce standard analyst brief
  - verdict: routine
    description: Low-priority indicators — batch into daily digest, no individual brief
```

---

## README Outline

1. One-liner: "Automated threat intelligence pipeline — IOC collection, enrichment, correlation, risk prioritization, and analyst briefs"
2. Workflow diagram (ASCII showing the phase flow with severity-based routing)
3. Quick start: `cd examples/threat-intel && ao daemon start`
4. Agent roster table
5. How the intel cycle works (collect → enrich → correlate → assess → brief)
6. Decision contracts and severity routing explained
7. Configuration (feeds, risk scoring weights, MITRE mappings)
8. Output formats (IOC JSON, briefs, alerts)
9. AO features demonstrated
10. Connecting real feeds (STIX/TAXII, OTX, AbuseIPDB — noted in README for users who want live data)

---

## Design Decisions

- **No real threat feeds** — this is a demo. The fetch-feeds command writes simulated IOC data so the example runs without API keys or feed subscriptions. The README notes where you'd plug in real STIX/TAXII feeds, AlienVault OTX, AbuseIPDB, etc.
- **Opus for risk assessment only** — expensive model reserved for the highest-stakes judgment (is this threat critical?). Haiku handles the high-volume collection work.
- **Three severity tiers, not two** — binary critical/not-critical causes alert fatigue. The elevated tier captures threats worth knowing about without triggering immediate response.
- **Correlation before assessment** — individual IOCs are often low-signal. Clustering them into campaigns before risk scoring produces much better severity judgments.
- **Separate alert vs brief outputs** — critical threats produce both a detailed brief and a short alert. The alert format is designed for immediate consumption (Slack, PagerDuty, email), while the brief is for deeper analyst review.
- **Hourly quick-check workflow** — lightweight pulse check that catches new IOCs between full sweeps without the cost of enrichment/correlation on every run.
