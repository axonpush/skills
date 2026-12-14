#!/usr/bin/env bash
# api.sh: thin axonpush REST client for the no-MCP fallback.
# Usage:
#   bash api.sh publish-event <identifier> <payloadJSON> [channelId]
#   bash api.sh list-events [channelId] [limit]
#   bash api.sh list-traces [limit]
#   bash api.sh list-apps
#   bash api.sh list-app <appId>
#   bash api.sh create-app <name>
#   bash api.sh create-channel <name> <appId>
#
# Reads from env:
#   AXONPUSH_API_KEY    (required)
#   AXONPUSH_BASE_URL   (default: https://api.axonpush.xyz)
#   AXONPUSH_CHANNEL_ID (optional; publish-event falls back to the default channel)
#   AXONPUSH_TENANT_ID  (optional; keys already name their organisation)
#
# A publish key (events:publish, events:read, observe:read) can publish and read
# events and traces. list-apps and create-app need apps:manage; create-channel
# needs channels:manage.
#
# All commands print JSON to stdout. Errors go to stderr with non-zero exit.

set -euo pipefail

if ! command -v curl >/dev/null 2>&1; then
  echo "api.sh: 'curl' is required." >&2
  exit 127
fi
if ! command -v jq >/dev/null 2>&1; then
  echo "api.sh: 'jq' is required. Install: brew install jq  |  apt-get install jq" >&2
  exit 127
fi

cmd="${1:-}"
shift || true

case "$cmd" in
  ""|-h|--help|help)
    cat >&2 <<EOF
api.sh: axonpush REST client.

Commands:
  publish-event <identifier> <payloadJSON> [channelId]   (default channel when omitted)
  list-events [channelId] [limit]                        (default limit=10)
  list-traces [limit]                                    (default limit=10)
  list-apps                                              (needs apps:manage)
  list-app <appId>                                       (needs apps:manage)
  create-app <name>                                      (needs apps:manage)
  create-channel <name> <appId>                          (needs channels:manage)

Env: AXONPUSH_API_KEY, AXONPUSH_BASE_URL (default https://api.axonpush.xyz),
     AXONPUSH_CHANNEL_ID and AXONPUSH_TENANT_ID (both optional)
EOF
    [[ -z "$cmd" ]] && exit 2 || exit 0
    ;;
esac

: "${AXONPUSH_API_KEY:?api.sh: AXONPUSH_API_KEY is required}"
BASE_URL="${AXONPUSH_BASE_URL:-https://api.axonpush.xyz}"
BASE_URL="${BASE_URL%/}"

req() {
  local method="$1" path="$2" body="${3:-}"
  local url="${BASE_URL}${path}"
  local args=(
    -sS -L
    -X "$method"
    -H "X-API-Key: ${AXONPUSH_API_KEY}"
    -H "Content-Type: application/json"
    -w '\n__HTTP_STATUS__:%{http_code}'
  )
  if [[ -n "${AXONPUSH_TENANT_ID:-}" ]]; then
    args+=( -H "x-tenant-id: ${AXONPUSH_TENANT_ID}" )
  fi
  if [[ -n "$body" ]]; then
    args+=( --data "$body" )
  fi
  local raw
  raw=$(curl "${args[@]}" "$url")
  local status="${raw##*__HTTP_STATUS__:}"
  local payload="${raw%$'\n'__HTTP_STATUS__:*}"
  if (( status < 200 || status >= 300 )); then
    echo "api.sh: ${method} ${path} failed (HTTP ${status})" >&2
    [[ -n "$payload" ]] && echo "$payload" >&2
    exit 1
  fi
  if [[ -z "$payload" ]]; then
    echo "{}"
  elif echo "$payload" | jq -e . >/dev/null 2>&1; then
    echo "$payload" | jq .
  else
    printf '%s\n' "$payload"
  fi
}

uri() {
  jq -rn --arg value "$1" '$value | @uri'
}

check_limit() {
  if ! [[ "$1" =~ ^[0-9]+$ ]] || (( $1 < 1 || $1 > 500 )); then
    echo "api.sh: limit must be 1-500" >&2
    exit 2
  fi
}

case "$cmd" in
  publish-event)
    identifier="${1:-}"; payload="${2:-}"; channel_id="${3:-${AXONPUSH_CHANNEL_ID:-}}"
    [[ -z "$identifier" || -z "$payload" ]] && {
      echo "api.sh: publish-event <identifier> <payloadJSON> [channelId]" >&2; exit 2;
    }
    if ! echo "$payload" | jq -e . >/dev/null 2>&1; then
      echo "api.sh: payload must be valid JSON" >&2; exit 2;
    fi
    req POST /event "$(jq -n --arg id "$identifier" --arg ch "$channel_id" --argjson p "$payload" \
      '{identifier: $id, payload: $p, eventType: "custom"} + (if $ch == "" then {} else {channel_id: $ch} end)')"
    ;;
  list-events)
    channel_id="${1:-${AXONPUSH_CHANNEL_ID:-}}"; limit="${2:-10}"
    check_limit "$limit"
    query="limit=${limit}"
    [[ -n "$channel_id" ]] && query="channelId=$(uri "$channel_id")&${query}"
    req GET "/events?${query}"
    ;;
  list-traces)
    limit="${1:-10}"
    check_limit "$limit"
    req GET "/traces?limit=${limit}"
    ;;
  list-apps)
    req GET /apps
    ;;
  list-app)
    app_id="${1:-}"
    [[ -z "$app_id" ]] && { echo "api.sh: list-app <appId>" >&2; exit 2; }
    req GET "/apps/$(uri "$app_id")"
    ;;
  create-app)
    name="${1:-}"
    [[ -z "$name" ]] && { echo "api.sh: create-app <name>" >&2; exit 2; }
    req POST /apps "$(jq -n --arg name "$name" '{name: $name}')"
    ;;
  create-channel)
    name="${1:-}"; app_id="${2:-}"
    [[ -z "$name" || -z "$app_id" ]] && { echo "api.sh: create-channel <name> <appId>" >&2; exit 2; }
    req POST "/apps/$(uri "$app_id")/channels" "$(jq -n --arg name "$name" '{name: $name}')"
    ;;
  *)
    echo "api.sh: unknown command '$cmd'" >&2
    exit 2
    ;;
esac
