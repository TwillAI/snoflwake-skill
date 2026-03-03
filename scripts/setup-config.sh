#!/usr/bin/env bash
# Writes ~/.snowflake/rsa_key.p8 and ~/.snowflake/config.toml from env vars.
# Required: SNOWFLAKE_ACCOUNT, SNOWFLAKE_USER, SNOWFLAKE_PRIVATE_KEY
# Optional: SNOWFLAKE_WAREHOUSE, SNOWFLAKE_DATABASE, SNOWFLAKE_SCHEMA, SNOWFLAKE_ROLE

set -euo pipefail

CONFIG_DIR="$HOME/.snowflake"
CONFIG_FILE="$CONFIG_DIR/config.toml"
KEY_FILE="$CONFIG_DIR/rsa_key.p8"

missing=()
[ -z "${SNOWFLAKE_ACCOUNT:-}" ] && missing+=("SNOWFLAKE_ACCOUNT")
[ -z "${SNOWFLAKE_USER:-}" ] && missing+=("SNOWFLAKE_USER")
[ -z "${SNOWFLAKE_PRIVATE_KEY:-}" ] && missing+=("SNOWFLAKE_PRIVATE_KEY")

if [ ${#missing[@]} -gt 0 ]; then
  echo "ERROR: Missing required env vars: ${missing[*]}"
  echo ""
  echo "Set these in your shell or .env file:"
  echo '  SNOWFLAKE_ACCOUNT=orgname-accountname'
  echo '  SNOWFLAKE_USER=USERNAME'
  echo '  SNOWFLAKE_PRIVATE_KEY="-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----"'
  exit 1
fi

mkdir -p "$CONFIG_DIR"

echo "$SNOWFLAKE_PRIVATE_KEY" > "$KEY_FILE"
chmod 600 "$KEY_FILE"
echo "Private key written to $KEY_FILE"

if [ -f "$CONFIG_FILE" ]; then
  BACKUP="$CONFIG_FILE.bak.$(date +%s)"
  cp "$CONFIG_FILE" "$BACKUP"
  echo "Backed up existing config to $BACKUP"
fi

cat > "$CONFIG_FILE" <<TOML
[connections.default]
account = "${SNOWFLAKE_ACCOUNT}"
user = "${SNOWFLAKE_USER}"
authenticator = "SNOWFLAKE_JWT"
private_key_path = "${KEY_FILE}"
TOML

[ -n "${SNOWFLAKE_WAREHOUSE:-}" ] && echo "warehouse = \"${SNOWFLAKE_WAREHOUSE}\"" >> "$CONFIG_FILE"
[ -n "${SNOWFLAKE_DATABASE:-}" ] && echo "database = \"${SNOWFLAKE_DATABASE}\"" >> "$CONFIG_FILE"
[ -n "${SNOWFLAKE_SCHEMA:-}" ] && echo "schema = \"${SNOWFLAKE_SCHEMA}\"" >> "$CONFIG_FILE"
[ -n "${SNOWFLAKE_ROLE:-}" ] && echo "role = \"${SNOWFLAKE_ROLE}\"" >> "$CONFIG_FILE"

chmod 600 "$CONFIG_FILE"
echo "Config written to $CONFIG_FILE"
echo ""
echo "Test with: snow connection test -c default"
