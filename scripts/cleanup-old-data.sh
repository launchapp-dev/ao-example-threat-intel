#!/usr/bin/env bash
# cleanup-old-data.sh — Remove stale raw feed files older than 48 hours
# Run as post_success action after threat-sweep to prevent data/raw-feeds/ from growing unbounded.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
RAW_FEEDS_DIR="${PROJECT_DIR}/data/raw-feeds"

if [[ ! -d "${RAW_FEEDS_DIR}" ]]; then
  exit 0
fi

DELETED=$(find "${RAW_FEEDS_DIR}" -name "*.json" -mtime +2 -delete -print | wc -l | tr -d ' ')
if [[ "${DELETED}" -gt 0 ]]; then
  echo "Cleaned up ${DELETED} raw feed file(s) older than 48h"
fi
