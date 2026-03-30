# Threat Intelligence Pipeline — Project Context

## What This Project Does

Automated threat intelligence pipeline for security operations. Runs on a schedule to:
1. Collect IOCs (Indicators of Compromise) from configured feeds
2. Enrich with MITRE ATT&CK mappings, campaign attribution, CVE context
3. Correlate into clusters and campaigns
4. Score risk severity (critical / elevated / routine)
5. Produce analyst-ready threat briefs and urgent alerts for critical threats

## Agent Roles

| Agent | Reads | Writes | Purpose |
|---|---|---|---|
| `ioc-collector` | `data/raw-feeds/*.json` | `data/collected-iocs.json` | Normalize, deduplicate raw IOC feed data |
| `threat-enricher` | `data/collected-iocs.json` | `data/enriched-iocs.json` | Add MITRE mappings, campaign context, CVE links |
| `correlation-analyst` | `data/enriched-iocs.json` | `data/correlation-report.json` | Cluster IOCs, identify campaigns |
| `risk-assessor` | `data/enriched-iocs.json`, `data/correlation-report.json` | `data/risk-verdicts.json` | Score severity, issue triage verdict |
| `brief-writer` | all data/ files | `briefs/brief-<timestamp>-<SEVERITY>.md` | Write analyst-ready intelligence brief |

## Output Contracts

### data/collected-iocs.json
```json
[
  {
    "id": "ioc-001",
    "type": "ip|domain|hash|url|email|cve",
    "value": "203.0.113.42",
    "sources": ["feed-name"],
    "first_seen": "2026-03-30T08:00:00Z",
    "tags": ["malware", "c2"],
    "raw_context": "description from feed"
  }
]
```

### data/enriched-iocs.json
```json
[
  {
    "id": "ioc-001",
    "type": "ip",
    "value": "203.0.113.42",
    "sources": ["feed-name"],
    "first_seen": "2026-03-30T08:00:00Z",
    "tags": ["malware", "c2"],
    "raw_context": "...",
    "mitre_tactics": ["TA0011"],
    "mitre_techniques": ["T1071.001"],
    "associated_malware": ["Cobalt Strike"],
    "associated_campaigns": ["APT29-2026Q1"],
    "associated_actors": ["APT29"],
    "cves": [],
    "confidence": 0.85,
    "enrichment_sources": ["mitre-mappings", "web-search"]
  }
]
```

### data/correlation-report.json
```json
{
  "generated_at": "2026-03-30T08:15:00Z",
  "clusters": [
    {
      "cluster_id": "cluster-001",
      "label": "APT29-C2-Infrastructure-2026Q1",
      "member_ioc_ids": ["ioc-001", "ioc-005"],
      "summary": "Cobalt Strike C2 infrastructure linked to APT29",
      "campaign": {
        "campaign_name": "APT29-2026Q1",
        "actor_hypothesis": "APT29",
        "confidence": 0.85,
        "affected_sectors": ["financial_services"],
        "ttps": ["T1071.001", "T1568"]
      },
      "preliminary_risk": "critical"
    }
  ],
  "orphan_iocs": ["ioc-008"],
  "changes_from_prior": "2 new IOCs added to cluster-001 since last run"
}
```

### data/risk-verdicts.json
```json
{
  "generated_at": "2026-03-30T08:30:00Z",
  "aggregate": {
    "severity": "critical",
    "risk_score": 9.2,
    "reasoning": "Active C2 infrastructure linked to APT29 targeting financial sector",
    "recommended_actions": [
      "Block 203.0.113.42 and telemetry-data.analytics-reporting.xyz at perimeter firewall",
      "Hunt for Cobalt Strike beacon activity on all endpoints",
      "Patch CVE-2025-44228 on all VPN appliances within 24 hours"
    ],
    "confidence": 0.9
  },
  "ioc_verdicts": [
    {
      "ioc_id": "ioc-001",
      "value": "203.0.113.42",
      "type": "ip",
      "severity": "critical",
      "risk_score": 9.2,
      "reasoning": "Active C2 infrastructure linked to APT29",
      "recommended_actions": ["Block at firewall", "Scan for beacon activity"],
      "confidence": 0.9
    }
  ]
}
```

## Decision Contract

The `risk-assessor` agent issues one of three verdicts at the end of its phase:

| Verdict | Condition | Downstream Actions |
|---|---|---|
| `critical` | Any IOC/cluster is active, high-confidence, sector-targeted threat | `write-brief` → `generate-alert` → `complete` |
| `elevated` | Notable threat activity, analyst attention warranted | `write-brief` → `complete` |
| `routine` | Background noise, no sector relevance | `generate-summary` → `complete` |

## Directory Layout

```
threat-intel/
├── .ao/workflows/         # AO configuration
├── config/
│   ├── feeds.yaml         # Feed source configuration
│   ├── risk-scoring.yaml  # Scoring weights and thresholds
│   └── mitre-mappings.yaml # ATT&CK reference data
├── data/                  # Runtime IOC data (gitignored)
│   ├── raw-feeds/         # Raw feed files from fetch-feeds.sh
│   ├── collected-iocs.json
│   ├── enriched-iocs.json
│   ├── correlation-report.json
│   ├── risk-verdicts.json
│   └── sweep-log.txt
├── briefs/                # Generated analyst briefs (gitignored)
├── alerts/                # Urgent alert files (gitignored)
├── scripts/
│   ├── fetch-feeds.sh
│   ├── generate-alert.sh
│   ├── generate-summary.sh
│   └── cleanup-old-data.sh
└── sample-data/
    └── sample-iocs.json   # 10-IOC demo dataset
```

## Demo vs. Live Mode

By default the pipeline runs in **demo mode** — `fetch-feeds.sh` copies `sample-data/sample-iocs.json`
rather than hitting real APIs. Set `LIVE_FEEDS=true` and provide API keys to use real feeds.

Real feed integrations documented in README.md.
