#!/usr/bin/env bash
# Claude Code statusLine, Tokyo Night themed.
#
# Renders:  Opus 5 folder [███░░░░░░░] 100k/400k | 5h limit: 12% (4h:22m)
#
# The last segment depends on how the account pays:
#   Enterprise, usage-based   budget: $149.88/$300.00 (49%)   this month
#   API key, Bedrock, Vertex  session: $1.84                  this session
#   Pro, Max, Team            5h limit: 12% (4h:22m)
#
# Drawing never waits on the network. The monthly budget is not in the JSON on
# stdin, so it is fetched in the background and read from a cache.
#
# Field paths verified against the Claude Code binary's statusline payload
# builder:
#   model.display_name                  active model, e.g. "Opus 5"
#   context_window.total_input_tokens   input + cache_creation + cache_read
#   context_window.total_output_tokens
#   context_window.context_window_size  max tokens for the active model
#   context_window.used_percentage      pre-computed, null before first response
#   rate_limits.five_hour.used_percentage
#   rate_limits.five_hour.resets_at     epoch SECONDS (number)
#   cost.total_cost_usd                 this session's estimated cost
# rate_limits appears only for Claude.ai subscribers, and only once a window
# has been reported by the API; each segment is omitted when its data is absent.
#
# Optional: set CLAUDE_STATUSLINE_BUDGET_USD (e.g. 20) to show the session cost
# of an API account against a limit: "session: $1.84/$20.00".

input=$(cat)

# Where Claude Code compacts by itself. used_percentage is counted against this,
# but the payload gives only the model's full window (1M). After changing it with
# /autocompact, change it here too.
COMPACT_WINDOW=400000

# Tokyo Night (Storm) palette, matching ~/.config/alacritty/alacritty.toml.
# To retheme, change only these seven values -- nothing below references a
# colour directly.
C_DIM=$'\033[38;2;68;75;106m'      # #444b6a  chrome, separators, empty bar
C_FG=$'\033[38;2;169;177;214m'     # #a9b1d6  numbers
C_ACCENT=$'\033[38;2;122;162;247m' # #7aa2f7  folder
C_LABEL=$'\033[38;2;187;154;247m'  # #bb9af7  labels
C_OK=$'\033[38;2;158;206;106m'     # #9ece6a  under 50%
C_WARN=$'\033[38;2;224;175;104m'   # #e0af68  50-79%
C_BAD=$'\033[38;2;247;118;142m'    # #f7768e  80%+
BOLD=$'\033[1m'
RESET=$'\033[0m'

# Joined on "|" rather than @tsv: tab is IFS whitespace, so bash collapses
# runs of tabs and drops empty fields, shifting present values into absent
# fields' slots.
IFS='|' read -r model cwd ctx_in ctx_out ctx_size ctx_pct five_pct five_reset cost_cents budget_cents <<< "$(
  printf '%s' "$input" | jq -r '[
    (.model.display_name // .model.id // ""),
    (.workspace.current_dir // .cwd // ""),
    (.context_window.total_input_tokens // ""),
    (.context_window.total_output_tokens // ""),
    (.context_window.context_window_size // ""),
    (.context_window.used_percentage // ""),
    (.rate_limits.five_hour.used_percentage // ""),
    (.rate_limits.five_hour.resets_at // ""),
    # Money is passed on as whole cents, because bash cannot do decimals.
    (if .cost.total_cost_usd != null then (.cost.total_cost_usd * 100 | round) else "" end),
    ((($ENV.CLAUDE_STATUSLINE_BUDGET_USD // "") | tonumber? // null) | if . != null and . > 0 then (. * 100 | round) else "" end)
  ] | map(tostring) | join("|")')"

folder="${cwd##*/}"
[ -z "$folder" ] && folder="/"

# Green under 50%, amber 50-79%, red at 80%+.
pct_color() {
  if   [ "$1" -ge 80 ]; then printf '%s' "$C_BAD"
  elif [ "$1" -ge 50 ]; then printf '%s' "$C_WARN"
  else printf '%s' "$C_OK"
  fi
}

# Model first, in the same dim tone as the reset timer, then the folder.
# Drop any parenthetical suffix so "Opus 5 (1M context)" renders as "Opus 5".
model="${model%% (*}"
line=""
[ -n "$model" ] && line="${C_DIM}${model}${RESET} "
line="${line}${C_ACCENT}${BOLD}${folder}${RESET}"

# --- context: progress bar + absolute token counts ---
if [ -n "$ctx_pct" ]; then
  pct=$(printf '%.0f' "$ctx_pct")
  [ "$pct" -lt 0 ] && pct=0
  [ "$pct" -gt 100 ] && pct=100
  used_tok=""
  if [ -n "$ctx_in" ] && [ -n "$ctx_size" ]; then
    # Documented "used" figure is input + output tokens.
    used_tok=$(( $(printf '%.0f' "$ctx_in") + $(printf '%.0f' "${ctx_out:-0}") ))
  fi

  color=$(pct_color "$pct")

  width=10
  filled=$(( (pct * width + 50) / 100 ))
  bar=""
  for ((i = 0; i < width; i++)); do
    if [ "$i" -lt "$filled" ]; then bar="${bar}█"; else bar="${bar}░"; fi
  done
  # Colour the filled run and the empty run separately.
  line="${line} ${C_DIM}[${RESET}${color}${bar:0:filled}${C_DIM}${bar:filled}${C_DIM}]${RESET}"

  if [ -n "$used_tok" ]; then
    used_k=$(( ( used_tok + 500 ) / 1000 ))
    size=$(printf '%.0f' "$ctx_size")
    [ "$size" -gt "$COMPACT_WINDOW" ] && size=$COMPACT_WINDOW
    size_k=$(( ( size + 500 ) / 1000 ))
    line="${line} ${C_FG}${used_k}k${C_DIM}/${C_FG}${size_k}k${RESET}"
  fi
fi

# --- 5-hour rate limit window: percentage + time until reset ---
if [ -n "$five_pct" ]; then
  lpct=$(printf '%.0f' "$five_pct")
  lcolor=$(pct_color "$lpct")
  seg="${C_LABEL}5h limit:${RESET} ${lcolor}${lpct}%${RESET}"

  if [ -n "$five_reset" ]; then
    now=${EPOCHSECONDS:-$(date +%s)}
    # resets_at is epoch seconds; tolerate an ISO string just in case.
    case $five_reset in
      *[!0-9.]*) reset=$(date -d "$five_reset" +%s 2>/dev/null) ;;
      *)         reset=$(printf '%.0f' "$five_reset") ;;
    esac
    if [ -n "$reset" ]; then
      left=$(( reset - now ))
      [ "$left" -lt 0 ] && left=0
      seg="${seg} ${C_DIM}($(printf '%dh:%02dm' $(( left / 3600 )) $(( (left % 3600) / 60 )))"$'\033[0m'"${C_DIM})${RESET}"
    fi
  fi
  line="${line} ${C_DIM}|${RESET} ${seg}"
fi

# --- money: monthly budget for Enterprise, session cost for API ---
SPEND_CACHE="$HOME/.claude/.cache/spend.json"
SPEND_LOCK="$SPEND_CACHE.lock"
SPEND_MAX_AGE=300
LOCK_MAX_AGE=60

# Prints "enterprise", "api" or "subscription".
billing_type() {
  # These win over a claude.ai login, so they are checked first.
  if [ -n "$ANTHROPIC_API_KEY$ANTHROPIC_AUTH_TOKEN$CLAUDE_CODE_USE_BEDROCK$CLAUDE_CODE_USE_VERTEX$CLAUDE_CODE_USE_FOUNDRY" ]; then
    echo api
    return
  fi

  local account
  account=$(jq -r '.oauthAccount // empty | "\(.organizationType)/\(.seatTier)"' "$HOME/.claude.json" 2>/dev/null)
  case $account in
    "")                                       echo api ;;
    claude_enterprise/enterprise_usage_based) echo enterprise ;;
    *)                                        echo subscription ;;
  esac
}

# Seconds since a file changed. GNU stat first, then the macOS one.
file_age() {
  local modified
  modified=$(stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null)
  echo $(( $(date +%s) - ${modified:-0} ))
}

# macOS keeps the login in the keychain, Linux in a file.
read_credentials() {
  if [ "$(uname)" = Darwin ]; then
    security find-generic-password -s "Claude Code-credentials" -w 2>/dev/null
    return
  fi
  cat "$HOME/.claude/.credentials.json" 2>/dev/null
}

# The same endpoint /usage reads.
fetch_spend() {
  local token
  token=$(read_credentials | jq -r '.claudeAiOauth.accessToken // empty' 2>/dev/null)
  [ -z "$token" ] && return 1

  # The header goes in on stdin so the token never shows up in `ps`.
  printf 'Authorization: Bearer %s\n' "$token" \
    | curl -sf -m 5 -H @- -H 'anthropic-beta: oauth-2025-04-20' https://api.anthropic.com/api/oauth/usage \
    | jq -ce '.extra_usage'
}

# Only one refresh runs at a time. A lock left by a killed one is taken over.
take_spend_lock() {
  mkdir "$SPEND_LOCK" 2>/dev/null && return
  [ "$(file_age "$SPEND_LOCK")" -lt "$LOCK_MAX_AGE" ] && return 1
  rmdir "$SPEND_LOCK" 2>/dev/null
  mkdir "$SPEND_LOCK" 2>/dev/null
}

refresh_spend() {
  mkdir -p "${SPEND_CACHE%/*}"
  take_spend_lock || return

  if fetch_spend > "$SPEND_CACHE.tmp"; then
    mv "$SPEND_CACHE.tmp" "$SPEND_CACHE"
  else
    # Offline or expired login: keep the old figure, and touch it so the next
    # try waits its turn instead of running on every redraw.
    rm -f "$SPEND_CACHE.tmp"
    touch "$SPEND_CACHE"
  fi
  rmdir "$SPEND_LOCK"
}

format_dollars() {
  printf '$%d.%02d' $(( $1 / 100 )) $(( $1 % 100 ))
}

# Prints nothing until the first fetch lands, or when there is no monthly cap.
monthly_budget_segment() {
  if [ ! -f "$SPEND_CACHE" ] || [ "$(file_age "$SPEND_CACHE")" -ge "$SPEND_MAX_AGE" ]; then
    ( refresh_spend & ) >/dev/null 2>&1
  fi

  local used limit percent
  read -r used limit <<< "$(jq -r 'select(.is_enabled and (.monthly_limit // 0) > 0)
    | "\(.used_credits // 0 | round) \(.monthly_limit | round)"' "$SPEND_CACHE" 2>/dev/null)"
  [ -z "$limit" ] && return

  percent=$(( used * 100 / limit ))
  printf '%s' "${C_LABEL}budget:${RESET} $(pct_color "$percent")$(format_dollars "$used")${C_DIM}/${C_FG}$(format_dollars "$limit") ${C_DIM}(${C_FG}${percent}%${C_DIM})${RESET}"
}

# The payload's cost is an estimate for this session, not a monthly total.
session_cost_segment() {
  [ -z "$cost_cents" ] && return
  if [ -z "$budget_cents" ]; then
    printf '%s' "${C_LABEL}session:${RESET} ${C_FG}$(format_dollars "$cost_cents")${RESET}"
    return
  fi
  printf '%s' "${C_LABEL}session:${RESET} $(pct_color $(( cost_cents * 100 / budget_cents )))$(format_dollars "$cost_cents")${C_DIM}/${C_FG}$(format_dollars "$budget_cents")${RESET}"
}

case $(billing_type) in
  enterprise) seg=$(monthly_budget_segment) ;;
  api)        seg=$(session_cost_segment) ;;
  *)          seg="" ;;
esac
[ -n "$seg" ] && line="${line} ${C_DIM}|${RESET} ${seg}"

printf '%s' "$line"
