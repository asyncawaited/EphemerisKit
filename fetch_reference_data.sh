#!/usr/bin/env bash
set -euo pipefail
cases=(
  "Tokyo|35.6895|139.6917|2026-06-21"
  "New_York|40.7128|-74.0060|2026-06-21"
  "London|51.5074|-0.1278|2026-12-21"
  "Sydney|-33.8688|151.2093|2026-06-21"
  "Quito|-0.1807|-78.4678|2026-03-20"
  "Reykjavik|64.1466|-21.9426|2026-04-15"
  "Singapore|1.3521|103.8198|2026-09-01"
  "Cape_Town|-33.9249|18.4241|2026-01-15"
  "Anchorage|61.2181|-149.9003|2026-11-01"
  "Delhi|28.6139|77.2090|2026-07-01"
)

for c in "${cases[@]}"; do
  IFS='|' read -r name lat lon date <<< "$c"
  echo "==== $name $date ===="
  curl -s "https://api.sunrise-sunset.org/json?lat=${lat}&lng=${lon}&date=${date}&formatted=0"
  echo
  echo
 done
