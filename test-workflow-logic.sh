#!/usr/bin/env bash
# Smoke test: validates the bash loop logic from keyvault-sync.yml
# Uses dummy data to prove JSON parsing, secret extraction, and loop mechanics work.

set -eo pipefail

echo "=== Creating dummy test data ==="

# Dummy secrets-map.json
cat > /tmp/test-secrets-map.json <<'EOF'
{
  "secrets": [
    { "github_secret_name": "KV_SYNC_ADMIN_PASSWORD", "kv_secret_name": "admin-password" },
    { "github_secret_name": "KV_SYNC_DB_CONNECTION_STRING", "kv_secret_name": "db-connection-string" },
    { "github_secret_name": "KV_SYNC_MISSING_SECRET", "kv_secret_name": "missing-secret" }
  ]
}
EOF

# Simulate what GitHub Actions passes via toJson(secrets)
SECRETS_JSON=$(jq -n '{
  "KV_SYNC_ADMIN_PASSWORD": "SuperSecret123!",
  "KV_SYNC_DB_CONNECTION_STRING": "Server=db;Database=app;",
  "AZURE_CREDENTIALS": "should-not-appear",
  "KV_NAME": "my-kv"
}')

KEYVAULT_NAME="test-kv"
SYNC_COUNT=0
SKIP_COUNT=0

echo ""
echo "=== Running core loop logic ==="

SECRET_COUNT=$(jq '.secrets | length' /tmp/test-secrets-map.json)
echo "Found $SECRET_COUNT secret(s) to process"

for i in $(seq 0 $((SECRET_COUNT - 1))); do
  GITHUB_SECRET=$(jq -r ".secrets[$i].github_secret_name" /tmp/test-secrets-map.json)
  KV_SECRET=$(jq -r ".secrets[$i].kv_secret_name" /tmp/test-secrets-map.json)

  echo ""
  echo "--- Entry $i ---"
  echo "GITHUB_SECRET: $GITHUB_SECRET"
  echo "KV_SECRET:     $KV_SECRET"

  SECRET_VALUE=$(echo "$SECRETS_JSON" | jq -r --arg name "$GITHUB_SECRET" '.[$name] // empty')

  if [ "$SECRET_VALUE" == "null" ] || [ -z "$SECRET_VALUE" ]; then
    echo "⚠️  SKIP: GitHub secret '$GITHUB_SECRET' not found"
    SKIP_COUNT=$((SKIP_COUNT + 1))
    continue
  fi

  MASKED=$(echo -n "$SECRET_VALUE" | sed 's/./*/g')
  echo "✅ FOUND: value='$MASKED' (masked for safety)"
  echo "=> Would run: az keyvault secret set --vault-name $KEYVAULT_NAME --name $KV_SECRET --value <HIDDEN>"
  SYNC_COUNT=$((SYNC_COUNT + 1))
done

echo ""
echo "==============================================="
echo "Smoke Test Summary:"
echo "  ✅ Would sync:  $SYNC_COUNT"
echo "  ⚠️  Would skip: $SKIP_COUNT"
echo "==============================================="

# Validate outcomes
if [ "$SYNC_COUNT" -ne 2 ] || [ "$SKIP_COUNT" -ne 1 ]; then
  echo "FAIL: Expected sync=2, skip=1"
  exit 1
fi

echo ""
echo "🎉 SMOKE TEST PASSED: Loop logic, JSON parsing, and dynamic secret lookup all work correctly."
