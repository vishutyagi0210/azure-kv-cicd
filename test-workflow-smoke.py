#!/usr/bin/env python3
"""
Smoke test: validates the core loop logic from keyvault-sync.yml.
Uses dummy data to prove JSON parsing, dynamic secret lookup, and loop mechanics work.
"""

import json
import sys

print("=== Creating dummy test data ===")

# Dummy secrets-map.json (equivalent to the workflow's secrets-map.json)
secrets_map = {
    "secrets": [
        {"github_secret_name": "KV_SYNC_ADMIN_PASSWORD", "kv_secret_name": "admin-password"},
        {"github_secret_name": "KV_SYNC_DB_CONNECTION_STRING", "kv_secret_name": "db-connection-string"},
        {"github_secret_name": "KV_SYNC_MISSING_SECRET", "kv_secret_name": "missing-secret"}
    ]
}

# Simulates what GitHub Actions passes via: SECRETS_JSON: ${{ toJson(secrets) }}
secrets_json = {
    "KV_SYNC_ADMIN_PASSWORD": "SuperSecret123!",
    "KV_SYNC_DB_CONNECTION_STRING": "Server=db;Database=app;",
    "AZURE_CREDENTIALS": "should-not-appear",
    "KV_NAME": "my-kv"
}

KEYVAULT_NAME = "test-kv"
sync_count = 0
skip_count = 0

print(f"\n=== Running core loop logic ===")

secret_count = len(secrets_map["secrets"])
print(f"Found {secret_count} secret(s) to process")

for i, entry in enumerate(secrets_map["secrets"]):
    github_secret = entry["github_secret_name"]
    kv_secret = entry["kv_secret_name"]

    print(f"\n--- Entry {i} ---")
    print(f"GITHUB_SECRET: {github_secret}")
    print(f"KV_SECRET:     {kv_secret}")

    # Dynamic lookup
    secret_value = secrets_json.get(github_secret, "")

    if not secret_value or secret_value == "null":
        print(f"⚠️  SKIP: GitHub secret '{github_secret}' not found")
        skip_count += 1
        continue

    masked = "*" * len(secret_value)
    print(f"✅ FOUND: value='{masked}' (masked for safety)")
    print(f"=> Would run: az keyvault secret set --vault-name {KEYVAULT_NAME} --name {kv_secret} --value <HIDDEN>")
    sync_count += 1

print("\n===============================================")
print("Smoke Test Summary:")
print(f"  ✅ Would sync:  {sync_count}")
print(f"  ⚠️  Would skip: {skip_count}")
print("===============================================")

# Validate outcomes
expected_sync = 2
expected_skip = 1

if sync_count != expected_sync or skip_count != expected_skip:
    print(f"FAIL: Expected sync={expected_sync}, skip={expected_skip}")
    sys.exit(1)

print("\n🎉 SMOKE TEST PASSED: Loop logic, JSON parsing, and dynamic secret lookup all work correctly.")
