#!/usr/bin/env bash
# generate-summary.sh — Compile routine IOCs into daily digest report
# Called by the generate-summary phase after a ROUTINE verdict.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
COLLECTED_FILE="${PROJECT_DIR}/data/collected-iocs.json"
VERDICTS_FILE="${PROJECT_DIR}/data/risk-verdicts.json"
BRIEFS_DIR="${PROJECT_DIR}/briefs"

mkdir -p "${BRIEFS_DIR}"

DATE=$(date -u +%Y-%m-%d)
DIGEST_FILE="${BRIEFS_DIR}/daily-digest-${DATE}.md"

IOC_COUNT=$(python3 -c "
import json
try:
    d = json.load(open('${COLLECTED_FILE}'))
    print(len(d))
except:
    print(0)
" 2>/dev/null || echo 0)

BREAKDOWN=$(python3 -c "
import json
from collections import Counter
try:
    d = json.load(open('${COLLECTED_FILE}'))
    counts = Counter(ioc.get('type','unknown') for ioc in d)
    for ioc_type, count in sorted(counts.items()):
        print(f'| {ioc_type:<10} | {count:>5} |')
except Exception as e:
    print('| (error reading data) | - |')
" 2>/dev/null || echo "| (unavailable) | - |")

# Append to today's digest (create if it doesn't exist, append if it does)
cat >> "${DIGEST_FILE}" << EOF

---

## Routine Sweep — $(date -u +"%Y-%m-%d %H:%M UTC")

**Total IOCs:** ${IOC_COUNT}
**Verdict:** ROUTINE — no immediate action required

### IOC Breakdown

| Type       | Count |
|------------|-------|
${BREAKDOWN}

### Notes
- No critical or elevated threats detected in this sweep
- IOCs batched into this digest for analyst awareness
- Full data: data/collected-iocs.json, data/risk-verdicts.json

EOF

echo "Routine sweep appended to daily digest: ${DIGEST_FILE}"
