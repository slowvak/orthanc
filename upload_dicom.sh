#!/usr/bin/env bash
# Recursively upload every file in a directory to Orthanc via the REST API,
# bypassing the classic Explorer web UI's drag-and-drop, which silently
# drops files and reports bare "Failure" with no detail (Orthanc issue #21).
set -euo pipefail

DIR="${1:?Usage: $0 <directory> [orthanc-url]}"
URL="${2:-http://localhost:8042}"

find "$DIR" -type f -print0 | xargs -0 -n1 -P4 -I{} bash -c '
  code=$(curl -s -o /tmp/orthanc_upload_resp.$$ -w "%{http_code}" -X POST "'"$URL"'/instances" --data-binary @"{}")
  if [ "$code" != "200" ]; then
    echo "FAILED ($code): {}"
    cat /tmp/orthanc_upload_resp.$$
  fi
  rm -f /tmp/orthanc_upload_resp.$$
'
echo "Done."
