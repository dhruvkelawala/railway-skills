#!/usr/bin/env bash
# Railway GraphQL API helper
# Usage: railway-api.sh '<graphql-query>' ['<variables-json>']

set -e

if ! command -v jq &>/dev/null; then
  echo '{"error": "jq not installed. Install with: brew install jq"}'
  exit 1
fi

# Token resolution order (matches Railway CLI behavior):
#   1. RAILWAY_API_TOKEN env var (account-scoped API token)
#   2. RAILWAY_TOKEN env var (project-scoped token)
#   3. ~/.railway/config.json user.token (legacy API token)
#   4. ~/.railway/config.json user.accessToken (browser OAuth session)
TOKEN=""
AUTH_HEADER=""

if [[ -n "$RAILWAY_API_TOKEN" ]]; then
  TOKEN="$RAILWAY_API_TOKEN"
  AUTH_HEADER="Authorization: Bearer $TOKEN"
elif [[ -n "$RAILWAY_TOKEN" ]]; then
  TOKEN="$RAILWAY_TOKEN"
  # Project tokens use the project-access-token header
  AUTH_HEADER="project-access-token: $TOKEN"
else
  CONFIG_FILE="$HOME/.railway/config.json"
  if [[ ! -f "$CONFIG_FILE" ]]; then
    echo '{"error": "Railway config not found. Run: railway login or set RAILWAY_API_TOKEN"}'
    exit 1
  fi
  TOKEN=$(jq -r '.user.token // .user.accessToken // empty' "$CONFIG_FILE")
  if [[ -z "$TOKEN" || "$TOKEN" == "null" ]]; then
    echo '{"error": "No Railway token found. Run: railway login or set RAILWAY_API_TOKEN"}'
    exit 1
  fi
  AUTH_HEADER="Authorization: Bearer $TOKEN"
fi

if [[ -z "$1" ]]; then
  echo '{"error": "No query provided"}'
  exit 1
fi

# Build payload with query and optional variables
if [[ -n "$2" ]]; then
  PAYLOAD=$(jq -n --arg q "$1" --argjson v "$2" '{query: $q, variables: $v}')
else
  PAYLOAD=$(jq -n --arg q "$1" '{query: $q}')
fi

curl -s https://backboard.railway.com/graphql/v2 \
  -H "$AUTH_HEADER" \
  -H "Content-Type: application/json" \
  -d "$PAYLOAD"
