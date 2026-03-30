# threat-intel

Automated threat intelligence pipeline — IOC collection, enrichment, correlation, risk prioritization, and analyst briefs.

---

## Workflow Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                    THREAT SWEEP PIPELINE                        │
└─────────────────────────────────────────────────────────────────┘

  [fetch-feeds]           Shell script
       │                  Pulls IOC data from configured feeds
       │                  (demo mode: uses sample-data/sample-iocs.json)
       ▼
  [collect-iocs]          ioc-collector (Haiku)
       │                  Normalizes, deduplicates, structures raw IOCs
       │                  → data/collected-iocs.json
       ▼
  [enrich-threats]        threat-enricher (Sonnet)
       │                  MITRE ATT&CK mappings, CVE context, campaign attribution
       │                  → data/enriched-iocs.json
       ▼
  [correlate-indicators]  correlation-analyst (Sonnet)
       │                  Clusters IOCs, identifies campaigns, scores cluster risk
       │                  → data/correlation-report.json
       ▼
  [assess-risk]           risk-assessor (Opus) ← DECISION CONTRACT
       │                  Scores severity, issues aggregate verdict
       │                  → data/risk-verdicts.json
       │
       ├── verdict: critical ──► [write-brief] ──► [generate-alert] ──► [complete]
       │                          Full brief          Urgent alert txt
       │
       ├── verdict: elevated ──► [write-brief] ──────────────────────► [complete]
       │                          Standard brief
       │
       └── verdict: routine ───► [generate-summary] ─────────────────► [complete]
                                  Appends to daily digest


  QUICK-CHECK PIPELINE (hourly, no enrichment):
  [quick-fetch] → [quick-collect] → [quick-complete]

  REPROCESS PIPELINE (re-analyze existing collection):
  [reprocess-enrich] → [reprocess-correlate] → [assess-risk] → (routes by verdict)
```

---

## Quick Start

```bash
cd examples/threat-intel
ao daemon start
```

The default `threat-sweep` workflow runs immediately. It uses demo IOC data — no API keys required.

To run a specific workflow:
```bash
ao run threat-sweep      # Full pipeline
ao run quick-check       # Lightweight pulse check
ao run reprocess         # Re-analyze existing collected-iocs.json
```

To use live threat feeds:
```bash
export LIVE_FEEDS=true
export OTX_API_KEY=your-key        # AlienVault OTX
export ABUSEIPDB_API_KEY=your-key  # AbuseIPDB
export BRAVE_API_KEY=your-key      # Brave Search (for enricher web search)
ao run threat-sweep
```

---

## Agents

| Agent | Model | Role |
|---|---|---|
| **ioc-collector** | `claude-haiku-4-5` | Fast feed scanner — ingests IOC feeds, deduplicates, normalizes to structured JSON |
| **threat-enricher** | `claude-sonnet-4-6` | Context builder — MITRE ATT&CK mappings, CVE links, campaign attribution via web search |
| **correlation-analyst** | `claude-sonnet-4-6` | Pattern finder — clusters IOCs, identifies actor campaigns, scores cluster risk |
| **risk-assessor** | `claude-opus-4-6` | Senior analyst — scores aggregate severity, issues critical/elevated/routine verdict |
| **brief-writer** | `claude-sonnet-4-6` | Intelligence writer — analyst-ready briefs, executive summaries, detection opportunities |

**3 models in use:** Haiku for high-volume feed ingestion, Sonnet for enrichment and writing, Opus reserved for the highest-stakes judgment (is this critical?).

---

## How the Intel Cycle Works

### 1. Collection
`fetch-feeds.sh` pulls raw IOC data from configured feeds (or sample data in demo mode).
`ioc-collector` normalizes all indicators to a consistent schema, deduplicates across sources,
and merges multi-source IOCs into single entries with a `sources[]` array.

### 2. Enrichment
`threat-enricher` maps each IOC to MITRE ATT&CK tactics and techniques based on indicator type
and context tags. It uses web search to look up CVE details, campaign attributions, and threat
actor profiles. Each IOC gets a confidence score reflecting source quality and corroboration.

### 3. Correlation
`correlation-analyst` clusters IOCs that share infrastructure, malware families, or actor
attribution. Clusters of 3+ IOCs with consistent attribution become named campaigns. The agent
uses `sequential-thinking` MCP for complex clustering decisions. Orphan IOCs (no cluster match)
are flagged for manual review.

### 4. Risk Assessment
`risk-assessor` (Opus) reviews the correlation report and issues a severity verdict:

| Verdict | Meaning | Response |
|---|---|---|
| **critical** | Active threat, sector-targeted, high-confidence | Immediate brief + urgent alert |
| **elevated** | Notable activity, analyst attention warranted | Standard brief |
| **routine** | Background noise, no sector relevance | Daily digest entry only |

The three-tier system prevents alert fatigue: only genuinely critical threats trigger immediate response.

### 5. Output
- **Critical**: Full brief in `briefs/` + alert file in `alerts/` formatted for distribution
- **Elevated**: Standard analyst brief in `briefs/`
- **Routine**: Entry appended to `briefs/daily-digest-YYYY-MM-DD.md`

---

## Schedules

| Schedule | Cron | Workflow | Purpose |
|---|---|---|---|
| `continuous-sweep` | `0 */4 * * *` | `threat-sweep` | Full pipeline every 4 hours |
| `morning-brief` | `0 13 * * 1-5` | `threat-sweep` | Daily analyst shift handoff (8 AM ET) |
| `quick-hourly` | `30 * * * *` | `quick-check` | Lightweight hourly pulse check |

---

## Configuration

### config/feeds.yaml
Configure which IOC feeds to pull from. By default only the demo feed is enabled.
Supports AlienVault OTX, AbuseIPDB, URLHaus, and MISP.

### config/risk-scoring.yaml
Scoring weights and thresholds. Customize `organizational_context.sectors` and
`technology_stack` to tune severity scoring for your environment.

### config/mitre-mappings.yaml
ATT&CK tactic/technique quick-reference for common IOC type/context combinations.
Used by `threat-enricher` to assign mappings without a full STIX bundle lookup.

---

## Output Formats

### Analyst Brief (`briefs/brief-<timestamp>-<SEVERITY>.md`)
```
# CRITICAL Threat Intelligence Brief — 2026-03-30T0800

## Executive Summary
[3 sentences: what, who, what to do NOW]

## Threat Overview
Campaign: APT29-2026Q1
Actor: APT29 (Cozy Bear) | Confidence: 85%
TTPs: TA0011 (C&C) → T1071.001 (Web Protocols)

## Indicators
| Value | Type | Risk | Action |
|---|---|---|---|
| 203.0.113.42 | IP | 9.2 | Block at perimeter |

## Recommended Immediate Actions
1. Block 203.0.113.42 at firewall...

## Detection Opportunities
SIEM query: process_name="powershell.exe" AND ...
```

### Alert File (`alerts/alert-<timestamp>-CRITICAL.txt`)
Short-form alert for immediate distribution to Slack, PagerDuty, or email.

### Daily Digest (`briefs/daily-digest-YYYY-MM-DD.md`)
Accumulated routine sweep entries for analyst end-of-day review.

---

## AO Features Demonstrated

1. **Scheduled workflows** — three schedules (4-hour sweep, morning brief, hourly quick-check)
2. **Decision contracts** — structured severity verdicts (`critical`/`elevated`/`routine`) with routing
3. **Verdict-based routing** — `on_verdict` maps each severity to a different downstream phase sequence
4. **Multi-agent pipeline** — 5 agents forming a complete intelligence cycle
5. **Multi-model routing** — Haiku for collection, Sonnet for enrichment/correlation/writing, Opus for risk judgment
6. **Command phases** — shell scripts for feed fetching, alert generation, digest compilation, cleanup
7. **Output contracts** — structured JSON schemas for every inter-agent data handoff
8. **Multiple workflows** — `threat-sweep`, `quick-check`, `reprocess` for different operational needs
9. **Retry policies** — feed fetching retries with `on_failure: continue` to prevent pipeline stalls
10. **MCP servers** — `filesystem`, `web-search`, and `sequential-thinking` used across agents

---

## Requirements

| Requirement | Purpose | Required? |
|---|---|---|
| `BRAVE_API_KEY` | Web search for threat enrichment | Optional (enricher skips web search without it) |
| `OTX_API_KEY` | AlienVault OTX feed | Optional (demo mode works without) |
| `ABUSEIPDB_API_KEY` | AbuseIPDB blacklist feed | Optional |
| Python 3 | Script JSON parsing | Required (usually pre-installed) |
| bash | Shell scripts | Required |

In demo mode (default), **no API keys are required**. The pipeline runs end-to-end using
`sample-data/sample-iocs.json` as the IOC source.

---

## Connecting Real Feeds

To connect live threat intelligence feeds:

**AlienVault OTX** — free registration at otx.alienvault.com, provides community pulses
**AbuseIPDB** — free tier at abuseipdb.com, IP reputation data
**URLHaus** — no API key required, malicious URL feed from abuse.ch
**MISP** — self-hosted threat sharing platform with STIX/TAXII support
**Commercial feeds** — Recorded Future, Mandiant, CrowdStrike can be integrated via API

Set `LIVE_FEEDS=true` in your environment and configure credentials in `config/feeds.yaml`.
