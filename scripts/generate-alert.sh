#!/usr/bin/env bash
# generate-alert.sh — Format and write critical threat alert for immediate distribution
# Called by the generate-alert phase after a CRITICAL verdict.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
VERDICTS_FILE="${PROJECT_DIR}/data/risk-verdicts.json"
ALERTS_DIR="${PROJECT_DIR}/alerts"

mkdir -p "${ALERTS_DIR}"

TIMESTAMP=$(date -u +%Y-%m-%dT%H%M%S)
ALERT_FILE="${ALERTS_DIR}/alert-${TIMESTAMP}-CRITICAL.txt"

if [[ ! -f "${VERDICTS_FILE}" ]]; then
  echo "ERROR: data/risk-verdicts.json not found — cannot generate alert"
  exit 1
fi

# Extract aggregate summary from verdicts
AGGREGATE_SCORE=$(python3 -c "
import json, sys
try:
    d = json.load(open('${VERDICTS_FILE}'))
    agg = d.get('aggregate', {})
    print(f\"Severity: {agg.get('severity','CRITICAL').upper()}\")
    print(f\"Risk Score: {agg.get('risk_score','N/A')}\")
    print(f\"Summary: {agg.get('reasoning','See full brief for details')}\")
    actions = agg.get('recommended_actions', [])
    if actions:
        print('Immediate Actions:')
        for i, a in enumerate(actions[:5], 1):
            print(f'  {i}. {a}')
except Exception as e:
    print(f'Summary: Critical threat detected — see briefs/ for full analysis')
" 2>/dev/null || echo "Summary: Critical threat detected — see briefs/ for full analysis")

CRITICAL_IOCS=$(python3 -c "
import json
try:
    d = json.load(open('${VERDICTS_FILE}'))
    iocs = [v for v in d.get('ioc_verdicts', []) if v.get('severity') == 'critical']
    for ioc in iocs[:10]:
        print(f\"  [{ioc.get('type','ioc').upper()}] {ioc.get('value','?')} — score: {ioc.get('risk_score','?')}\")
except:
    print('  (see data/risk-verdicts.json for IOC details)')
" 2>/dev/null || echo "  (see data/risk-verdicts.json for IOC details)")

cat > "${ALERT_FILE}" << EOF
================================================================================
CRITICAL THREAT ALERT
Threat Intelligence Pipeline — Automated Alert
Generated: $(date -u +"%Y-%m-%d %H:%M:%S UTC")
================================================================================

${AGGREGATE_SCORE}

CRITICAL INDICATORS:
${CRITICAL_IOCS}

--------------------------------------------------------------------------------
FULL ANALYSIS: See briefs/ directory for complete threat intelligence brief
DATA FILES: data/risk-verdicts.json, data/correlation-report.json
--------------------------------------------------------------------------------
This alert was generated automatically by the AO threat intelligence pipeline.
Verify findings before taking defensive action.
================================================================================
EOF

echo "Critical alert written to: ${ALERT_FILE}"
echo "Alert summary:"
cat "${ALERT_FILE}"
