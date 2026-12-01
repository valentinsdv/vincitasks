#!/usr/bin/env bash
set -euo pipefail
EXPECTED="$1"
echo "Version attendue : ${EXPECTED}"
for i in $(seq 1 20); do
  if BODY=$(curl --fail --retry 10 --retry-delay 2 \
                 --retry-all-errors --max-time 5 \
                 http://127.0.0.1:8000/health 2>&1); then
    echo "Réponse de l'application : $BODY"
    if echo "$BODY" | grep -q "\"version\":\"${EXPECTED}\""; then
      echo "Smoke test réussi"
      exit 0
    fi
    echo "Version inattendue : $BODY"; exit 1
  else
    echo "$BODY"
  fi
  sleep 2
done
echo "L'application ne répond pas"; exit 1