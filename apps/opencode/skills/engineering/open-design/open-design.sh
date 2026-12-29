#!/usr/bin/env bash
# Talk to the self-hosted Open Design daemon (RunTipi app "open-design") from a shell.
#
#   open-design.sh agents                             agent CLIs Open Design can run
#   open-design.sh systems [filter]                   design systems (brand kits), optional substring filter
#   open-design.sh skills [filter]                    skills (recipes) that drive a run, optional substring filter
#   open-design.sh list                               projects
#   open-design.sh generate [options] "<brief>"       new project + run; waits; downloads the files
#   open-design.sh run [options] <project> "<brief>"  another run on an existing project; waits; downloads with --dir
#   open-design.sh pull <project> --dir DIR           download a project's files
#   open-design.sh status <run-id>                    run status
#
# Options for generate / run / pull:
#   --dir DIR       download target (generate: ./<project-id>; run/pull: required to download)
#   --name NAME     project name (generate)
#   --system ID     design system id (generate)
#   --skill ID      skill id, repeatable (generate, run)
#   --agent ID      agent id (default: $OPEN_DESIGN_AGENT, else "opencode")
#   --model ID      model id (default: $OPEN_DESIGN_MODEL, else the agent's own default)
#   --timeout SECS  how long to wait for the run (default 1200)
#   --json          print one JSON object instead of text
#
# Connection: OPEN_DESIGN_URL (default http://open-design:7456) and OPEN_DESIGN_TOKEN, or a KEY=VALUE file in
# OPEN_DESIGN_ENV_FILE (default /mnt/open-design/open-design.env, published by the open-design app).
set -euo pipefail

URL="${OPEN_DESIGN_URL:-http://open-design:7456}"
env_file="${OPEN_DESIGN_ENV_FILE:-/mnt/open-design/open-design.env}"

need_token() {
  if [ -z "${OPEN_DESIGN_TOKEN:-}" ] && [ -f "$env_file" ]; then
    # shellcheck disable=SC1090
    . "$env_file"
  fi
  if [ -z "${OPEN_DESIGN_TOKEN:-}" ]; then
    echo "open-design: OPEN_DESIGN_TOKEN is not set and $env_file does not exist (is the open-design app installed?)" >&2
    exit 2
  fi
}

usage() { sed -n '2,/^set -euo pipefail/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; }

# api METHOD PATH [JSON body] -> response body on stdout; non-2xx goes to stderr with exit 1
api() {
  local method="$1" path="$2" body="${3:-}" resp code out
  need_token
  if [ -n "$body" ]; then
    resp=$(curl -sS --max-time 120 -X "$method" -H "Authorization: Bearer $OPEN_DESIGN_TOKEN" \
      -H 'Content-Type: application/json' --data-binary "$body" -w '\n%{http_code}' "$URL$path" 2>&1) \
      || true
  else
    resp=$(curl -sS --max-time 120 -X "$method" -H "Authorization: Bearer $OPEN_DESIGN_TOKEN" \
      -w '\n%{http_code}' "$URL$path" 2>&1) \
      || true
  fi
  code=${resp##*$'\n'}
  out=${resp%$'\n'*}
  if [ "$code" = 000 ]; then
    echo "open-design: cannot reach $URL ($path): ${out#curl: }" >&2
    exit 3
  fi
  if [ "$code" -ge 400 ]; then
    echo "open-design: HTTP $code for $method $path" >&2
    printf '%s\n' "$out" >&2 | cut -c1-2000
    exit 1
  fi
  printf '%s\n' "$out"
}

j() { jq -r "$@"; }

cmd_systems() {
  local filter="${1:-}"
  api GET /api/design-systems | j -r --arg f "$filter" '
    (.designSystems // .) as $all
    | $all
    | map(select(($f == "") or ((.id // "") | ascii_downcase | contains($f)) or ((.title // .name // "") | ascii_downcase | contains($f))))
    | (.[0:200][]) | [(.id // "-"), (.title // .name // "-"), ((.summary // .description // "") | gsub("\\s+"; " ") | .[0:90])] | @tsv'
}

cmd_skills() {
  local filter="${1:-}"
  api GET /api/skills | j -r --arg f "$filter" '
    (.skills // .items // .) as $all
    | ($all | if type == "array" then . else to_entries | map(.value + ({id: (.id // .key)}) ) end)
    | map(select(($f == "") or ((.id // .name // "") | ascii_downcase | contains($f))))
    | (.[0:200][]) | [(.id // "-"), (.name // "-"), ((.description // "") | gsub("\\s+"; " ") | .[0:90])] | @tsv'
}

cmd_agents() {
  api GET /api/agents | j -r '.agents[] | select(.available) | [(.id), (.name // "-"), (.version // "-")] | @tsv'
}

cmd_list() {
  api GET /api/projects | j -r '(.projects // [])[] | [(.id // "-"), (.name // "-")] | @tsv'
}

cmd_status() {
  api GET "/api/runs/$1"
}

# wait_run RUN_ID TIMEOUT -> prints the final run object
wait_run() {
  need_token
  local rid="$1" deadline=$((SECONDS + $2)) run status
  while :; do
    run=$(api GET "/api/runs/$rid")
    status=$(printf '%s' "$run" | j -r '.status // "?"')
    case "$status" in succeeded | failed | canceled) printf '%s\n' "$run"; return ;; esac
    if [ "$SECONDS" -ge "$deadline" ]; then
      echo "open-design: run $rid is still $status after $2s (check later with: open-design.sh status $rid)" >&2
      exit 4
    fi
    sleep 3
  done
}

# pull PROJECT DIR -> prints the downloaded relative paths
pull() {
  local project="$1" dir="$2" paths p target
  need_token
  mkdir -p "$dir"
  paths=$(api GET "/api/projects/$project/files" | j -r '
    (.files // .)[] | (.path // .name) as $p
    | select(($p | test("(^|/)\\.")) | not)           # dot-directories owned by Open Design (.od-frames, .file-versions)
    | select(($p | endswith(".artifact.json")) | not) # artifact manifests
    | $p')
  if [ -z "$paths" ]; then
    echo "open-design: project $project has no files" >&2
    return 1
  fi
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    case "$p" in *../* | ../* | /*) echo "open-design: refusing path $p" >&2; continue ;; esac
    target="$dir/$p"
    mkdir -p "${target%/*}"
    curl -sS --fail --max-time 120 -H "Authorization: Bearer $OPEN_DESIGN_TOKEN" \
      "$(printf '%s/api/projects/%s/raw/' "$URL" "$project")$(printf '%s' "$p" | tr '/' '\n' | j -Rr '@uri' | paste -sd / -)" \
      -o "$target"
    printf '%s\n' "$p"
  done <<< "$paths"
}

# report RUN_JSON PROJECT DIR FILES_TEXT AS_JSON
report() {
  local run="$1" project="$2" dir="$3" files="$4" as_json="$5"
  local status error entry
  status=$(printf '%s' "$run" | j -r '.status // "?"')
  error=$(printf '%s' "$run" | j -r '.error // ""')
  entry=$(printf '%s' "$run" | j -r '.deliverableEntryFile // empty')
  if [ -z "$entry" ]; then
    entry=$(api GET "/api/projects/$project" | j -r '.project.metadata.entryFile // .project.entryFile // empty' 2>/dev/null || true)
  fi
  if [ -n "$as_json" ]; then
    j -c -n --arg project "$project" --arg run "$(printf '%s' "$run" | j -r '.runId // .id // empty')" --arg status "$status" \
      --arg error "$error" --arg entry "${entry:-}" --arg dir "${dir:-}" --arg files "$files" \
      '{project: $project, run: $run, status: $status, error: (if $error == "" then null else $error end), entry: (if $entry == "" then null else $entry end), dir: (if $dir == "" then null else $dir end), files: ($files | split("\n") | map(select(length > 0)))}'
  else
    echo "project: $project"
    echo "status: $status"
    [ -n "$entry" ] && echo "entry: $entry"
    [ -n "$dir" ] && echo "dir: $dir"
    if [ -n "$files" ]; then echo "files:"; printf '%s\n' "$files" | sed 's/^/  /'; fi
    [ -n "$error" ] && echo "error: $error"
  fi
  [ "$status" = succeeded ]
}

run_options() { # sets name/system/agent/model/timeout/as_json/dir + skills[] + positional[]
  name=""; system=""; agent="${OPEN_DESIGN_AGENT:-opencode}"; model="${OPEN_DESIGN_MODEL:-}"; timeout=1200; as_json=""; dir=""
  skills=()
  positional=()
}

# parse_options ARGS...: options anywhere, everything else collected in positional[]
parse_options() {
  while [ $# -gt 0 ]; do
    case "$1" in
      --dir) [ $# -ge 2 ] || { echo "open-design: $1 needs a value" >&2; exit 2; }; dir="$2"; shift 2 ;;
      --name) [ $# -ge 2 ] || { echo "open-design: $1 needs a value" >&2; exit 2; }; name="$2"; shift 2 ;;
      --system) [ $# -ge 2 ] || { echo "open-design: $1 needs a value" >&2; exit 2; }; system="$2"; shift 2 ;;
      --skill) [ $# -ge 2 ] || { echo "open-design: $1 needs a value" >&2; exit 2; }; skills+=("$2"); shift 2 ;;
      --agent) [ $# -ge 2 ] || { echo "open-design: $1 needs a value" >&2; exit 2; }; agent="$2"; shift 2 ;;
      --model) [ $# -ge 2 ] || { echo "open-design: $1 needs a value" >&2; exit 2; }; model="$2"; shift 2 ;;
      --timeout) [ $# -ge 2 ] || { echo "open-design: $1 needs a value" >&2; exit 2; }; timeout="$2"; shift 2 ;;
      --json) as_json=1; shift ;;
      --) shift; while [ $# -gt 0 ]; do positional+=("$1"); shift; done ;;
      --*) echo "open-design: unknown option $1" >&2; exit 2 ;;
      *) positional+=("$1"); shift ;;
    esac
  done
}

need_project() { # rejects an empty id: the daemon would otherwise run on an implicit context
  [ -n "$1" ] || { echo "open-design: $2 needs a project id (see: open-design.sh list)" >&2; exit 2; }
}

skill_json() { # 'null' or a JSON string with the primary skill
  if [ ${#skills[@]} -gt 0 ]; then printf '%s\n' "${skills[0]}" | jq -R .; else printf 'null'; fi
}

extra_skills_json() { # JSON array of the additional skills
  if [ ${#skills[@]} -gt 1 ]; then printf '%s\n' "${skills[@]:1}" | jq -R . | jq -s .; else printf '[]'; fi
}

start_run() { # PROJECT BRIEF -> prints the run object returned by POST /api/runs
  local project="$1" brief="$2" body run
  body=$(j -n --arg project "$project" --arg brief "$brief" --arg agent "$agent" --arg model "$model" \
    --arg request "$(cat /proc/sys/kernel/random/uuid 2>/dev/null || uuidgen)" \
    --argjson skill "$(skill_json)" --argjson extra "$(extra_skills_json)" '
    {projectId: $project, clientRequestId: $request, message: $brief, currentPrompt: $brief, agentId: $agent}
    + (if $model == "" then {} else {model: $model} end)
    + (if $skill == null then {} else {skillId: $skill} end)
    + (if ($extra | length) > 0 then {skillIds: $extra} else {} end)')
  run=$(api POST /api/runs "$body")
  printf '%s\n' "$run"
}

cmd_generate() {
  run_options
  parse_options "$@"
  [ ${#positional[@]} -ge 1 ] && [ -n "${positional[0]}" ] || { echo "open-design: generate needs a brief" >&2; usage; exit 2; }
  local brief="${positional[0]}" project body created run files=""
  project="od-$(date +%s)-$$"
  [ -n "$name" ] || name="Open Design $(date +%F\ %T)"
  [ -n "$dir" ] || dir="./$project"
  local body
  body=$(j -n --arg id "$project" --arg name "$name" --arg system "$system" --argjson skill "$(skill_json)" '
    {id: $id, name: $name, skipDiscoveryBrief: true}
    + (if $system == "" then {} else {designSystemId: $system} end)
    + (if $skill == null then {} else {skillId: $skill} end)')
  created=$(api POST /api/projects "$body")
  run=$(start_run "$project" "$brief")
  run=$(wait_run "$(printf '%s' "$run" | j -r '.runId // .id')" "$timeout")
  if [ "$(printf '%s' "$run" | j -r '.status')" = succeeded ]; then
    files=$(pull "$project" "$dir" 2>/dev/null || true)
    dir=$(cd "$dir" 2>/dev/null && pwd -P || printf '%s' "$dir")
  fi
  report "$run" "$project" "$dir" "$files" "$as_json"
}

cmd_run() {
  run_options
  parse_options "$@"
  [ ${#positional[@]} -ge 2 ] && [ -n "${positional[1]}" ] || { echo "open-design: run needs a project id and a brief" >&2; usage; exit 2; }
  need_project "${positional[0]}" run
  local project="${positional[0]}" brief="${positional[1]}" run files=""
  run=$(start_run "$project" "$brief")
  run=$(wait_run "$(printf '%s' "$run" | j -r '.runId // .id')" "$timeout")
  if [ "$(printf '%s' "$run" | j -r '.status')" = succeeded ] && [ -n "$dir" ]; then
    files=$(pull "$project" "$dir" 2>/dev/null || true)
    dir=$(cd "$dir" 2>/dev/null && pwd -P || printf '%s' "$dir")
  else
    dir=""
  fi
  report "$run" "$project" "$dir" "$files" "$as_json"
}

cmd_pull() {
  run_options
  parse_options "$@"
  [ ${#positional[@]} -ge 1 ] && [ -n "$dir" ] || { echo "open-design: pull needs a project id and --dir" >&2; usage; exit 2; }
  need_project "${positional[0]}" pull
  local files
  files=$(pull "${positional[0]}" "$dir") || exit 1
  dir=$(cd "$dir" && pwd -P)
  if [ -n "$as_json" ]; then
    j -c -n --arg project "${positional[0]}" --arg dir "$dir" --arg files "$files" '{project: $project, dir: $dir, files: ($files | split("\n"))}'
  else
    echo "project: ${positional[0]}"; echo "dir: $dir"; echo "files:"; printf '%s\n' "$files" | sed 's/^/  /'
  fi
}

case "${1:-}" in
  agents) cmd_agents ;;
  systems) shift; cmd_systems "${1:-}" ;;
  skills) shift; cmd_skills "${1:-}" ;;
  list) cmd_list ;;
  generate) shift; cmd_generate "$@" ;;
  run) shift; cmd_run "$@" ;;
  pull) shift; cmd_pull "$@" ;;
  status) [ $# -ge 2 ] && [ -n "$2" ] || { usage; exit 2; }; cmd_status "$2" ;;
  -h | --help | help | "") usage ;;
  *) echo "open-design: unknown command $1" >&2; usage; exit 2 ;;
esac
