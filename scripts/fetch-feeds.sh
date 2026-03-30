#!/usr/bin/env bash
# fetch-feeds.sh — Pull IOC data from configured feed sources
#
# In demo mode (default): generates simulated IOC feed data so the pipeline runs without
# any API keys or external feed subscriptions.
#
# For live feeds: set LIVE_FEEDS=true and configure feed credentials in config/feeds.yaml.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
RAW_FEEDS_DIR="${PROJECT_DIR}/data/raw-feeds"
SAMPLE_DATA="${PROJECT_DIR}/sample-data/sample-iocs.json"

mkdir -p "${RAW_FEEDS_DIR}"

LIVE_FEEDS="${LIVE_FEEDS:-false}"

if [[ "${LIVE_FEEDS}" == "true" ]]; then
  echo "Live feed mode enabled. Fetching from configured sources..."

  # AlienVault OTX
  if [[ -n "${OTX_API_KEY:-}" ]]; then
    echo "  Fetching AlienVault OTX..."
    SINCE=$(date -u -d '24 hours ago' +%Y-%m-%dT%H:%M:%S 2>/dev/null || date -u -v-24H +%Y-%m-%dT%H:%M:%S)
    curl -s -H "X-OTX-API-KEY: ${OTX_API_KEY}" \
      "https://otx.alienvault.com/api/v1/pulses/subscribed?modified_since=${SINCE}&limit=100" \
      > "${RAW_FEEDS_DIR}/otx-$(date -u +%Y%m%dT%H%M%S).json" || echo "  OTX fetch failed — skipping"
  fi

  # AbuseIPDB
  if [[ -n "${ABUSEIPDB_API_KEY:-}" ]]; then
    echo "  Fetching AbuseIPDB blacklist..."
    curl -s -H "Key: ${ABUSEIPDB_API_KEY}" -H "Accept: application/json" \
      "https://api.abuseipdb.com/api/v2/blacklist?confidenceMinimum=90&limit=500" \
      > "${RAW_FEEDS_DIR}/abuseipdb-$(date -u +%Y%m%dT%H%M%S).json" || echo "  AbuseIPDB fetch failed — skipping"
  fi

  # URLHaus
  echo "  Fetching URLHaus recent payloads..."
  curl -s "https://urlhaus-api.abuse.ch/v1/payloads/recent/" \
    > "${RAW_FEEDS_DIR}/urlhaus-$(date -u +%Y%m%dT%H%M%S).json" || echo "  URLHaus fetch failed — skipping"

  FEED_COUNT=$(ls "${RAW_FEEDS_DIR}"/*.json 2>/dev/null | wc -l | tr -d ' ')
  echo "Fetched ${FEED_COUNT} feed file(s) to ${RAW_FEEDS_DIR}/"

else
  # Demo mode — copy sample data as a feed file
  echo "Demo mode: using sample IOC data (set LIVE_FEEDS=true for real feeds)"
  TIMESTAMP=$(date -u +%Y%m%dT%H%M%S)
  cp "${SAMPLE_DATA}" "${RAW_FEEDS_DIR}/demo-feed-${TIMESTAMP}.json"
  echo "Wrote demo feed to ${RAW_FEEDS_DIR}/demo-feed-${TIMESTAMP}.json"
  echo "Feed contains $(python3 -c "import json; d=json.load(open('${SAMPLE_DATA}')); print(len(d))" 2>/dev/null || echo '?') IOCs"
fi
