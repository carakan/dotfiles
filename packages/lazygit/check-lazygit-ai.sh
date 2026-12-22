#!/bin/bash
# check-lazygit-ai.sh — verify bin/lazygit-ai without a model, a server or a
# network: the local LLM server and the omp agent are replaced by fakes that
# record exactly what the script hands them.
#
# WHY THIS EXISTS
# ---------------
# lazygit-ai used to paste the whole staged diff into one chat request, so a
# long diff overflowed the model's context and the lazygit command died with
# the server's token-count error. It now writes the staged diff into a private
# snapshot directory and asks the local agent (omp) to read it with
# read-only tools: the script itself sends nothing but that directory. Every
# part of that is a contract which breaks silently:
#
#   - a tool list that regains bash/edit lets a local model loose in the
#     repository from inside lazygit;
#   - a snapshot whose DIGEST drifts from what packages/lazygit/prompt
#     tells the agent to read strands it with nothing to answer from;
#   - any code path that goes back to passing diff text on argv or stdin
#     brings the context crash back;
#   - an uncut 15k-character line (a minified bundle, a source map) makes
#     the read tool report ~500 pseudo-lines, and the model pages through
#     them until the run times out.
#   - a run that cannot be cut short lets a model that keeps reading hold
#     lazygit's spinner until the deadline.
#
# None of that is visible until someone presses Ctrl+G in lazygit — the worst
# possible time to find out. This script turns each into a non-zero exit that
# is reproducible from the repo.
#
# HOW IT WORKS
# ------------
# PATH is prefixed with a directory of fakes: `curl` answers /v1/models with a
# canned list (or refuses, when a test wants the server down) and `omp` records
# its argv, its environment and the RPC commands it receives. In RPC mode the
# fake acts out a run over the real protocol - as many tool calls as the test
# asks for, obedient or stubborn to the script's abort - or fails the way the
# test tells it to. The script under test runs with a scrubbed environment
# (env -i, so the user's gitconfig cannot change the diffs) against throw-away
# git repositories built here with a known staged state: modified, added,
# deleted, binary, renamed and space-in-name files, a first commit with no
# history, and a 40k-line diff with a 15k-character line inside - the inputs
# that used to crash or hang. No model is loaded and nothing leaves the
# machine.
#
# Run it after editing bin/lazygit-ai or packages/lazygit/prompt.
#
# ELSEWHERE
# ---------
# The script under test is bin/lazygit-ai; the prompt it hands the agent is
# packages/lazygit/prompt (linked to ~/.config/lazygit-ai/prompt). The
# contract the two have to keep with each other is asserted at the end.

set -uo pipefail

# Resolve the repo root from this script's own location, not from the cwd
# (same idiom as packages/fzf/check-fzf.sh).
SCRIPT_PATH="$0"
case "$SCRIPT_PATH" in
    */*) ;;
    *) SCRIPT_PATH="${BASH_SOURCE[0]}" ;;
esac
case "$SCRIPT_PATH" in
    /*) ;;
    *) SCRIPT_PATH="$PWD/$SCRIPT_PATH" ;;
esac
REPO_ROOT="$(cd "$(dirname "$SCRIPT_PATH")/../.." && pwd)"
AI="$REPO_ROOT/bin/lazygit-ai"
PROMPT="$REPO_ROOT/packages/lazygit/prompt"

note() { echo "  $1"; }
fail() { echo "  FAIL: $1"; failures=$((failures + 1)); }
passed() { echo "  ok:   $1"; }
failures=0

echo "lazygit-ai check"
echo

for tool in git jq awk curl; do
    command -v "$tool" >/dev/null 2>&1 || {
        echo "  FAIL: $tool is not on PATH"
        exit 1
    }
done
if [ ! -x "$AI" ]; then
    echo "  FAIL: $AI is missing or not executable"
    exit 1
fi
if [ ! -f "$PROMPT" ]; then
    echo "  FAIL: $PROMPT is missing"
    exit 1
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/check-lazygit-ai.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
FAKE="$WORK/fake"
mkdir -p "$FAKE/bin" "$WORK/home/.config/toshllm" "$WORK/tmp" "$WORK/repos"
# The key the script must hand the agent through the environment - and never
# through argv, where every process on the machine could read it.
KEY="test-key-4c1d"
printf '%s\n' "$KEY" > "$WORK/home/.config/toshllm/api-key"
chmod 600 "$WORK/home/.config/toshllm/api-key"

cat > "$FAKE/bin/omp" <<'EOF'
#!/bin/bash
# fake agent: record the call, then answer the way the test asked. Outside
# RPC mode it only prints and exits. In RPC mode it acts out a run over the
# real protocol: FAKE_OMP_TOOLCALLS finished tool calls, then an answer -
# unless FAKE_OMP_RUNAWAY makes it read forever. It obeys the script's
# abort_and_prompt the way omp does, unless FAKE_OMP_STUBBORN is set.
printf '%s\0' "$@" > "$FAKE_OMP_ARGV"
env | grep -E '^(LLAMA_CPP_|PI_|LAZYGIT_AI)' | sort > "$FAKE_OMP_ENV"
rpc=0
for a in "$@"; do [ "$a" = rpc ] && rpc=1; done
if [ "$rpc" = 0 ]; then
    cat > "$FAKE_OMP_STDIN"
    printf '%s' "${FAKE_OMP_STDOUT-}"
    [ -z "${FAKE_OMP_STDERR:-}" ] || printf '%s' "$FAKE_OMP_STDERR" >&2
    exit "${FAKE_OMP_EXIT:-0}"
fi
[ -z "${FAKE_OMP_STDERR:-}" ] || printf '%s' "$FAKE_OMP_STDERR" >&2
[ -z "${FAKE_OMP_EXIT:-}" ] || exit "$FAKE_OMP_EXIT"
emit() { printf '%s\n' "$1"; }
answer() { # answer <prompt id>
    emit "$(jq -cn --arg t "${FAKE_OMP_STDOUT-}" \
        '{type:"message_end",message:{role:"assistant",content:[{type:"text",text:$t}]}}')"
    emit '{"type":"agent_end"}'
    emit "{\"type\":\"prompt_result\",\"id\":\"$1\",\"agentInvoked\":true,\"status\":\"completed\",\"sessionSettled\":true}"
    exit 0
}
reads() { # reads <n>: n finished tool calls in the current turn
    local i
    for ((i = 0; i < $1; i++)); do emit "{\"type\":\"tool_execution_end\",\"toolCallId\":\"t$i\"}"; done
}
emit '{"type":"ready","protocolVersion":1}'
emit '{"type":"available_commands_update","commands":[]}'
id=""
while IFS= read -r line; do
    printf '%s\n' "$line" >>"$FAKE_OMP_STDIN"
    type=$(printf '%s' "$line" | jq -r '.type')
    case "$type" in
    prompt)
        id=$(printf '%s' "$line" | jq -r '.id')
        emit "{\"type\":\"response\",\"id\":\"$id\",\"command\":\"prompt\",\"success\":true,\"data\":{\"agentInvoked\":true}}"
        emit '{"type":"agent_start"}'
        if [ -n "${FAKE_OMP_RPC_ERROR:-}" ]; then
            emit "$(jq -cn --arg id "$id" --arg e "$FAKE_OMP_RPC_ERROR" \
                '{type:"prompt_result",id:$id,agentInvoked:true,status:"error",error:{message:$e,retryable:false}}')"
            exit 0
        fi
        reads "${FAKE_OMP_TOOLCALLS:-0}"
        [ -n "${FAKE_OMP_RUNAWAY:-}" ] || answer "$id"
        ;;
    abort_and_prompt)
        emit "{\"type\":\"prompt_result\",\"id\":\"$id\",\"agentInvoked\":true,\"status\":\"aborted\",\"sessionSettled\":false}"
        emit '{"type":"agent_end"}'
        id=$(printf '%s' "$line" | jq -r '.id')
        emit "{\"type\":\"response\",\"id\":\"$id\",\"command\":\"abort_and_prompt\",\"success\":true,\"data\":{\"agentInvoked\":true}}"
        emit '{"type":"agent_start"}'
        if [ -n "${FAKE_OMP_STUBBORN:-}" ]; then reads "${FAKE_OMP_TOOLCALLS:-1}"; else answer "$id"; fi
        ;;
    esac
done
exit 0
EOF

cat > "$FAKE/bin/curl" <<'EOF'
#!/bin/bash
# fake LLM server: /v1/models with a canned list, unless the test wants it down
printf '%s\0' "$@" > "$FAKE_CURL_ARGV"
if [ -n "${FAKE_CURL_FAIL:-}" ]; then
    echo "curl: (7) Failed to connect to 127.0.0.1 port 8080" >&2
    exit 7
fi
printf '%s' '{"object":"list","data":[{"id":"model-a"},{"id":"model-b"}]}'
printf '\n%s' "${FAKE_CURL_CODE:-200}"
EOF
chmod +x "$FAKE/bin/omp" "$FAKE/bin/curl"

# A reply that needs no cleaning up, in the format lazygit's commit panel wants.
REPLY=$'feat(scope): do the thing\n\n- because of X\n- and Y'
# The same reply as lazygit stores it: its preserved-draft format is summary
# and description joined by a single newline, written without a trailing
# newline (lazygit pkg/gui/context/commit_message_context.go,
# SplitPreservedCommitMessage in controllers/helpers/commits_helper.go).
DRAFT_TEXT=$'feat(scope): do the thing\n- because of X\n- and Y'
MARKER="UNIQUE-STAGED-MARKER-9F3A"

gitcfg() {
    git -C "$1" config user.email t@example.com
    git -C "$1" config user.name T
    git -C "$1" config commit.gpgsign false
}

# Repository with a known staged state. The counts below are unambiguous
# (insertions of distinct lines, one deleted blank line, one replaced line),
# so they do not depend on the diff algorithm.
mkrepo() { # mkrepo <dir>
    local d="$1"
    rm -rf "$d"
    git init -q -b main "$d" && gitcfg "$d"
    mkdir -p "$d/src" "$d/docs"
    printf 'export function area(r) {\n  return Math.PI * r * r;\n}\n\nexport const TAU = 2 * Math.PI;\n' > "$d/src/app.js"
    printf 'export function clamp(v, lo, hi) {\n  return Math.min(hi, Math.max(lo, v));\n}\n' > "$d/src/util.js"
    printf 'one\ntwo\nthree\n' > "$d/old.txt"
    printf '\000\001\002OLD\377' > "$d/img.bin"
    git -C "$d" add -A
    git -C "$d" commit -q -m "feat(core): initial scaffolding" -m "- seeds the project"
    printf 'x\n' > "$d/filler1"
    git -C "$d" add -A
    git -C "$d" commit -q -m "fix(core): handle empty input"
    printf 'y\n' > "$d/filler2"
    git -C "$d" add -A
    git -C "$d" commit -q -m "docs: explain the build"
    # --- staged: modify, add, delete, binary, rename-with-edit -----------------
    printf 'export function area(r) {\n  // %s: negative radii are invalid\n  if (r < 0) throw new RangeError("negative radius");\n  return Math.PI * r * r;\n}\nexport const TAU = 2 * Math.PI;\nexport const HALF_TAU = Math.PI;\n' "$MARKER" > "$d/src/app.js"
    printf '# Guide\n\nShort, and deliberately in a path with a space.\n\nDone.\n' > "$d/docs/new guide.md"
    git -C "$d" rm -q --cached "$d/old.txt" && rm "$d/old.txt"
    printf '\000\001\002NEW\377' > "$d/img.bin"
    git -C "$d" mv "$d/src/util.js" "$d/src/helper.js"
    # one short line differs, so the pair stays above git's 50% rename threshold
    printf 'export function clamp(v, lo, hi) {\n  return Math.min(hi, Math.max(lo, v));\n} // %s\n' "$MARKER" > "$d/src/helper.js"
    git -C "$d" add -A
}

# 40 files x 1000 added lines: more diff than any local model context holds,
# i.e. exactly the input that crashed the one-shot chat request.
mkbigrepo() { # mkbigrepo <dir>
    local d="$1"
    rm -rf "$d"
    git init -q -b main "$d" && gitcfg "$d"
    mkdir -p "$d/src" "$d/gen"
    awk -v d="$d" 'BEGIN {
        for (f = 1; f <= 40; f++) {
            file = sprintf("%s/src/mod%02d.js", d, f)
            for (i = 0; i < 400; i++) print "export const c" f "_" i " = " i ";" > file
            close(file)
        }
    }'
    awk -v d="$d" 'BEGIN {
        s = ""
        for (i = 0; i < 400; i++) s = s "function f" i "(a,b){return a*i+b;}"
        print s > (d "/gen/bundle.min.js")
    }'
    git -C "$d" add -A
    git -C "$d" commit -q -m "chore: scaffold modules"
    awk -v d="$d" -v marker="BIG-STAGED-MARKER" 'BEGIN {
        for (f = 1; f <= 40; f++) {
            file = sprintf("%s/src/mod%02d.js", d, f)
            for (i = 0; i < 399; i++) print "export const c" f "_" i " = " i ";" > file
            for (i = 0; i < 1000; i++) print "// " marker " " f "_" i > file
            close(file)
        }
    }'
    awk -v d="$d" 'BEGIN {
        s = ""
        for (i = 0; i < 460; i++) s = s "function f" i "(a,b){return a*i+b;}"
        print s > (d "/gen/bundle.min.js")
    }'
    git -C "$d" add -A
}

# --- run the script under test in a scrubbed environment --------------------
OUT=""; ERR=""; RC=0
OMP_ARGS=""; OMP_CALLED=0
CURL_ARGS=""; CURL_CALLED=0
run() { # run <repo> <mode> [VAR=value ...]
    local repo="$1" mode="$2"
    shift 2
    rm -f "$WORK/omp.argv" "$WORK/omp.env" "$WORK/omp.stdin" "$WORK/curl.argv"
    (
        cd "$repo" && env -i \
            PATH="$FAKE/bin:$PATH" HOME="$WORK/home" TMPDIR="$WORK/tmp" \
            LANG=C LC_ALL=C GIT_CONFIG_NOSYSTEM=1 \
            FAKE_OMP_ARGV="$WORK/omp.argv" FAKE_OMP_ENV="$WORK/omp.env" \
            FAKE_OMP_STDIN="$WORK/omp.stdin" FAKE_CURL_ARGV="$WORK/curl.argv" \
            LAZYGIT_AI_PROMPT="$PROMPT" "$@" \
            "$AI" "$mode" >"$WORK/out" 2>"$WORK/err" </dev/null
    )
    RC=$?
    OUT="$(cat "$WORK/out")"
    ERR="$(cat "$WORK/err")"
    # A fake that did not run leaves no log; note that, then park an empty file
    # so the assertions below can read it without noise.
    if [ -e "$WORK/omp.argv" ]; then OMP_CALLED=1; else OMP_CALLED=0; : > "$WORK/omp.argv"; fi
    if [ -e "$WORK/curl.argv" ]; then CURL_CALLED=1; else CURL_CALLED=0; : > "$WORK/curl.argv"; fi
    [ -e "$WORK/omp.env" ] || : > "$WORK/omp.env"
    [ -e "$WORK/omp.stdin" ] || : > "$WORK/omp.stdin"
    OMP_ARGS="$(tr '\0' '\n' < "$WORK/omp.argv")"
    CURL_ARGS="$(tr '\0' '\n' < "$WORK/curl.argv")"
}

# What the script must reproduce: the staged diff with git's own defaults,
# independent of the user's gitconfig (the script under test runs with a
# scrubbed HOME, the harness does not).
oracle_diff() {
    GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 \
        git -C "$1" diff --cached --no-color --no-ext-diff --src-prefix=a/ --dst-prefix=b/
}

# argv is logged NUL-separated, so an argument that holds the prompt's
# newlines is still one field: read the value that follows a flag.
flag_value() { printf '%s\n' "$1" | awk -v f="$2" '$0 == f { getline; print; exit }'; }
has_arg() { printf '%s\n' "$1" | grep -qxF -- "$2"; }
omp_called() { [ "$OMP_CALLED" = 1 ]; }
curl_called() { [ "$CURL_CALLED" = 1 ]; }
snapshot_dir() { flag_value "$OMP_ARGS" "--cwd"; }
# The staged-file rows of a DIGEST: a status letter, a tab, then the counts.
digest_rows() { grep "^[AMDRCT]$(printf '\t')" "$1"; }
# Assertions on the snapshot need the directory the agent was pointed at.
snap_usable() { [ -n "$SNAP" ] && [ -d "$SNAP" ]; }
need_snap() { # need_snap <label> — one clean failure instead of a cascade
    if ! snap_usable; then fail "$1 - the agent was not pointed at a snapshot directory"; fi
}
sha256() {
    if command -v shasum >/dev/null 2>&1; then shasum -a 256 | cut -d" " -f1
    else sha256sum | cut -d" " -f1; fi
}

expect_rc() {
    if [ "$RC" -eq "$2" ]; then passed "$1"; else fail "$1 (exit $RC, expected $2)"; fi
}
expect_true() {
    if eval "$2"; then passed "$1"; else fail "$1"; fi
}
expect_eq() {
    if [ "$2" = "$3" ]; then passed "$1"; else fail "$1 - expected [$3], got [$2]"; fi
}
expect_err() {
    case "$ERR" in
        *"$2"*) passed "$1" ;;
        *) fail "$1 - stderr does not mention: $2" ;;
    esac
}

# ---------------------------------------------------------------------------
echo "guards"

R="$WORK/repos/state"
mkrepo "$R"
git -C "$R" reset -q
run "$R" message
expect_rc "nothing staged: exit 1" 1
expect_err "nothing staged: says so" "No staged changes"
expect_true "nothing staged: the agent is not started" '! omp_called'

run "$R" bogus
expect_rc "unknown mode: exit 2" 2
expect_true "unknown mode: the agent is not started" '! omp_called'

run "$R" message LAZYGIT_AI_PROMPT="$WORK/no-such-prompt"
expect_rc "missing prompt: exit 1" 1
expect_err "missing prompt: names the file" "no-such-prompt"
expect_true "missing prompt: the agent is not started" '! omp_called'

# ---------------------------------------------------------------------------
echo "message mode: the agent gets a directory and nothing else"

mkrepo "$R"
# The snapshot is kept so it can be inspected after the run; a parent session
# id is planted to prove the agent does not inherit it.
run "$R" message FAKE_OMP_STDOUT="$REPLY" LAZYGIT_AI_KEEP=1 PI_SESSION_ID=parent-session
expect_rc "message: exit 0" 0
expect_true "message: the agent is started exactly for this" 'omp_called'
SNAP="$(snapshot_dir)"
expect_true "message: agent cwd is a directory (--cwd)" 'snap_usable'
expect_true "message: the directory is not the repository" 'snap_usable && [ "$SNAP" != "$R" ]'
expect_eq "message: model is the one the server reports" "$(flag_value "$OMP_ARGS" --model)" "llama.cpp/model-a"
expect_true "message: agent gets the repo prompt" 'has_arg "$OMP_ARGS" "$(cat "$PROMPT")"'
expect_true "message: argv stays small (no diff on the command line)" \
    '[ "$(wc -c < "$WORK/omp.argv")" -lt 8192 ]'
expect_true "message: stdin carries RPC commands only, never the diff" \
    '[ "$(wc -c < "$WORK/omp.stdin")" -lt 4096 ] && ! grep -q "$MARKER" "$WORK/omp.stdin" &&
     jq -s "length > 0 and all(.[]; .type == \"prompt\" or .type == \"abort_and_prompt\")" "$WORK/omp.stdin" >/dev/null'
expect_eq "message: the task is the first command" "$(head -n 1 "$WORK/omp.stdin" | jq -r '.message')" \
    "The current directory is the snapshot of the staged changes. Write the commit message."
expect_true "message: the task travels over stdin, not argv" \
    '! has_arg "$OMP_ARGS" "The current directory is the snapshot of the staged changes. Write the commit message."'
expect_true "message: staged content never reaches argv" '! grep -q "$MARKER" "$WORK/omp.argv"'
expect_true "message: the script itself makes no chat request" \
    '! grep -q "chat/completions" "$WORK/curl.argv"'

echo "tools"
expect_true "tools: restricted to the allowlist (--no-tools)" 'has_arg "$OMP_ARGS" --no-tools'
expect_eq "tools: read-only set only" "$(flag_value "$OMP_ARGS" --tools)" "read,grep,glob"
expect_true "tools: session is not persisted" 'has_arg "$OMP_ARGS" --no-session'
expect_true "tools: no online fallback model" 'has_arg "$OMP_ARGS" --offline'
expect_true "tools: the run is driven over RPC" 'has_arg "$OMP_ARGS" --mode && has_arg "$OMP_ARGS" rpc'

echo "server handshake"
expect_eq "server: asks /v1/models for the served model" \
    "$(printf '%s\n' "$CURL_ARGS" | grep -c '^http://127.0.0.1:8080/v1/models$')" 1
expect_true "server: key goes to the server" 'grep -q "^Authorization: Bearer $KEY$" <<<"$CURL_ARGS"'
expect_true "server: base URL follows LAZYGIT_AI_URL" \
    'grep -qx "LLAMA_CPP_BASE_URL=http://127.0.0.1:8080" "$WORK/omp.env"'
expect_true "server: key reaches the agent through the environment" \
    'grep -qx "LLAMA_CPP_API_KEY=$KEY" "$WORK/omp.env"'
expect_true "server: key never on argv" '! grep -q "$KEY" "$WORK/omp.argv"'
expect_true "server: parent session id is not inherited" '! grep -q "^PI_SESSION_ID" "$WORK/omp.env"'

echo "snapshot"
need_snap "snapshot"
if snap_usable; then
    expect_true "snapshot: has DIGEST with the patches beside it" \
        '[ -f "$SNAP/DIGEST" ] && [ -f "$SNAP/0001.patch" ] && [ -f "$SNAP/0005.patch" ]'
    expect_eq "snapshot: patches are the staged diff, byte for byte" \
        "$(cat "$SNAP"/*.patch | sha256)" \
        "$(oracle_diff "$R" | sha256)"
    # status, +adds, -dels, patch file, path (the line-count column is checked below)
    expect_eq "snapshot: DIGEST rows" "$(digest_rows "$SNAP/DIGEST" | cut -f1,2,3,5,6)" \
        "$(printf 'A\t5\t0\t0001.patch\tdocs/new guide.md\nM\t-\t-\t0002.patch\timg.bin\nD\t0\t3\t0003.patch\told.txt\nM\t3\t1\t0004.patch\tsrc/app.js\nR\t1\t1\t0005.patch\tsrc/helper.js')"
    COUNT_OK=1
    while IFS="$(printf '\t')" read -r st adds dels lines patch path; do
        [ "$lines" = "$(wc -l < "$SNAP/$patch" | tr -d " ")" ] || COUNT_OK=0
    done < <(digest_rows "$SNAP/DIGEST")
    expect_true "snapshot: every patch line count matches its file" '[ "$COUNT_OK" = 1 ]'
    expect_eq "snapshot: DIGEST opens with the recent subjects, newest first" \
        "$(sed -n '2,4p' "$SNAP/DIGEST")" \
        "$(printf 'docs: explain the build\nfix(core): handle empty input\nfeat(core): initial scaffolding')"
    expect_eq "snapshot: the staged-file table follows" "$(sed -n '6p' "$SNAP/DIGEST" | cut -c1-14)" \
        "# Staged files"
    expect_true "snapshot: the digest carries the start of every patch" \
        '[ "$(grep -c "^## " "$SNAP/DIGEST")" = 5 ] && grep -q "^## 0004.patch  M +3 -1  src/app.js$" "$SNAP/DIGEST" && grep -q -- "$MARKER" "$SNAP/DIGEST"'
    expect_true "snapshot: a handful of files fits one read (300 lines)" \
        '[ "$(wc -l < "$SNAP/DIGEST")" -le 300 ]'
fi

echo "draft"
DRAFT="$(git -C "$R" rev-parse --absolute-git-dir)/LAZYGIT_PENDING_COMMIT"
expect_eq "draft: lazygit preserved-draft bytes (summary, newline, description)" \
    "$(cat "$DRAFT" 2>/dev/null)" "$DRAFT_TEXT"
expect_eq "draft: no trailing newline" "$(wc -c < "$DRAFT" 2>/dev/null | tr -d ' ')" "${#DRAFT_TEXT}"
rm -rf "$SNAP"

# A preamble ahead of the subject would become the commit summary in
# lazygit's panel. This reply quotes a subject inside the preamble, which
# must not be mistaken for the subject itself.
run "$R" message FAKE_OMP_STDOUT=$'The changes are clear: a div guard and a README. The recent style is `feat(calc): add basic`.\nfeat(calc): add div guard\n\n- throws on zero\n- documented'
expect_rc "preamble: exit 0" 0
expect_eq "preamble: dropped, the subject is the first line" "$(cat "$DRAFT")" \
    "$(printf 'feat(calc): add div guard\n- throws on zero\n- documented')"
run "$R" message FAKE_OMP_STDOUT=$'Tidy the calc helpers\n\nShorter, and easier to read.'
expect_eq "preamble: a message without a conventional subject is kept whole" "$(cat "$DRAFT")" \
    "$(printf 'Tidy the calc helpers\nShorter, and easier to read.')"

# ---------------------------------------------------------------------------
echo "model selection"

run "$R" message LAZYGIT_AI_MODEL=llama-pi/qwen3.8-pi
expect_eq "model: provider/id goes to the agent verbatim" \
    "$(flag_value "$OMP_ARGS" --model)" "llama-pi/qwen3.8-pi"
expect_true "model: no server lookup for an explicit selector" '! curl_called'

run "$R" message LAZYGIT_AI_MODEL=qwen-x LAZYGIT_AI_URL=http://127.0.0.1:9931/v1/chat/completions
expect_eq "model: bare name is the llama.cpp server's model" \
    "$(flag_value "$OMP_ARGS" --model)" "llama.cpp/qwen-x"
expect_true "model: server URL override is honoured" \
    'grep -qx "LLAMA_CPP_BASE_URL=http://127.0.0.1:9931" "$WORK/omp.env"'

# ---------------------------------------------------------------------------
echo "first commit (no history)"

F="$WORK/repos/first"
git init -q -b main "$F" && gitcfg "$F"
printf 'alpha\n' > "$F/a.txt"
mkdir "$F/b" && printf 'beta\n' > "$F/b/c.txt"
git -C "$F" add -A
run "$F" message FAKE_OMP_STDOUT="$REPLY" LAZYGIT_AI_KEEP=1
expect_rc "first commit: exit 0 without HEAD" 0
SNAP="$(snapshot_dir)"
need_snap "first commit"
if snap_usable; then
    expect_eq "first commit: every file is an addition" \
        "$(digest_rows "$SNAP/DIGEST" | cut -f1,2,3,5,6)" \
        "$(printf 'A\t1\t0\t0001.patch\ta.txt\nA\t1\t0\t0002.patch\tb/c.txt')"
    expect_eq "first commit: no subjects where there is no history" "$(sed -n '2p' "$SNAP/DIGEST")" ""
    expect_eq "first commit: the staged-file table follows" "$(sed -n '3p' "$SNAP/DIGEST" | cut -c1-14)" \
        "# Staged files"
    expect_true "first commit: the digest carries both additions" \
        '[ "$(grep -c "^## " "$SNAP/DIGEST")" = 2 ] && grep -qx "+alpha" "$SNAP/DIGEST"'
fi
rm -rf "$SNAP"

# ---------------------------------------------------------------------------
echo "long diff (the crash)"

B="$WORK/repos/big"
mkbigrepo "$B"
expect_true "long diff: fixture is bigger than a 32k-token context" \
    '[ "$(git -C "$B" diff --cached | wc -l)" -gt 40000 ]'
run "$B" message FAKE_OMP_STDOUT="$REPLY" LAZYGIT_AI_KEEP=1
expect_rc "long diff: exit 0" 0
SNAP="$(snapshot_dir)"
expect_true "long diff: argv stays small" '[ "$(wc -c < "$WORK/omp.argv")" -lt 8192 ]'
expect_true "long diff: stdin carries RPC commands only, never the diff" \
    '[ "$(wc -c < "$WORK/omp.stdin")" -lt 4096 ] && ! grep -q "BIG-STAGED-MARKER" "$WORK/omp.stdin"'
expect_true "long diff: staged content never reaches argv" \
    '! grep -q "BIG-STAGED-MARKER" "$WORK/omp.argv"'
need_snap "long diff"
if snap_usable; then
    expect_eq "long diff: every diff line has its patch line, structure intact" \
        "$(cat "$SNAP"/*.patch | wc -l | tr -d " ")" \
        "$(oracle_diff "$B" | wc -l | tr -d " ")"
    expect_eq "long diff: one digest row per file" \
        "$(digest_rows "$SNAP/DIGEST" | wc -l | tr -d " ")" 41
    expect_true "long diff: the digest fits one read (300 lines)" \
        '[ "$(wc -l < "$SNAP/DIGEST")" -le 300 ]'
    expect_true "long diff: the digest carries every patch's start" \
        '[ "$(grep -c "^## " "$SNAP/DIGEST")" = 41 ] && grep -q -- "BIG-STAGED-MARKER" "$SNAP/DIGEST"'
    # The one 15k-character line must not reach the model whole.
    expect_true "long diff: no patch line is longer than the cut" \
        '! awk "length(\$0) > 525" "$SNAP"/*.patch | grep .'
    expect_true "long diff: a cut line says so" 'grep -q "chars\]" "$SNAP/0001.patch"'
    expect_eq "long diff: every line within the cut is byte-identical to git's" \
        "$(oracle_diff "$B" | awk 'length($0) <= 500' | sort | sha256)" \
        "$(cat "$SNAP"/*.patch | awk 'length($0) <= 500' | sort | sha256)"
fi
DRAFT_B="$(git -C "$B" rev-parse --absolute-git-dir)/LAZYGIT_PENDING_COMMIT"
expect_eq "long diff: the draft is written" "$(cat "$DRAFT_B" 2>/dev/null | head -1)" \
    "feat(scope): do the thing"
rm -rf "$SNAP"

# ---------------------------------------------------------------------------
echo "read budget"

rm -f "$DRAFT"
run "$R" message FAKE_OMP_TOOLCALLS=3 FAKE_OMP_STDOUT="$REPLY"
expect_rc "budget: a turn under the budget completes on its own" 0
expect_eq "budget: it is not interrupted (one command on stdin)" "$(wc -l < "$WORK/omp.stdin" | tr -d " ")" 1
expect_eq "budget: its draft is written" "$(cat "$DRAFT")" "$DRAFT_TEXT"

rm -f "$DRAFT"
run "$R" message FAKE_OMP_TOOLCALLS=20 FAKE_OMP_RUNAWAY=1 FAKE_OMP_STDOUT="$REPLY"
expect_rc "budget: a runaway turn is cut off" 0
expect_eq "budget: the script aborts it and asks for the message" \
    "$(tail -n 1 "$WORK/omp.stdin" | jq -r '.type + " " + .message')" \
    "abort_and_prompt Stop reading. Write the commit message now, from what you have already read. Do not call any tools. Reply with the commit message only."
expect_eq "budget: the forced answer becomes the draft" "$(cat "$DRAFT")" "$DRAFT_TEXT"

rm -f "$DRAFT"
run "$R" message LAZYGIT_AI_MAX_READS=1 FAKE_OMP_TOOLCALLS=1 FAKE_OMP_RUNAWAY=1 FAKE_OMP_STDOUT="$REPLY"
expect_eq "budget: LAZYGIT_AI_MAX_READS lowers the budget" "$(wc -l < "$WORK/omp.stdin" | tr -d " ")" 2

rm -f "$DRAFT"
run "$R" message FAKE_OMP_TOOLCALLS=20 FAKE_OMP_RUNAWAY=1 FAKE_OMP_STUBBORN=1 LAZYGIT_AI_TIMEOUT=4
expect_rc "budget: a model that will not stop fails at the deadline" 1
expect_err "budget: the deadline is named" "did not answer within 4s"
expect_eq "budget: it is forced twice, then given up" "$(wc -l < "$WORK/omp.stdin" | tr -d " ")" 3
expect_true "budget: no draft after the deadline" '[ ! -e "$DRAFT" ]'

run "$R" message FAKE_OMP_RPC_ERROR="context overflow"
expect_rc "budget: a provider error is a failure" 1
expect_err "budget: the provider's reason is surfaced" "context overflow"
expect_true "budget: no draft after a provider error" '[ ! -e "$DRAFT" ]'

# ---------------------------------------------------------------------------
echo "failures leave no draft behind"

rm -f "$DRAFT"
run "$R" message FAKE_CURL_FAIL=1
expect_rc "server down: exit 1" 1
expect_err "server down: names the server" "127.0.0.1:8080"
expect_true "server down: the agent is not started" '! omp_called'
run "$R" message FAKE_CURL_CODE=401
expect_rc "rejected key: exit 1" 1
expect_err "rejected key: named as such, not as a dead server" "rejected the API key"
expect_true "rejected key: the agent is not started" '! omp_called'

run "$R" message FAKE_OMP_EXIT=7 FAKE_OMP_STDERR=$'noise\nmodel exploded\n'
expect_rc "agent failure: exit 1" 1
expect_err "agent failure: surfaces the agent's reason" "model exploded"
expect_true "agent failure: no draft" '[ ! -e "$DRAFT" ]'

run "$R" message FAKE_OMP_STDOUT=$'  \n'
expect_rc "empty reply: exit 1" 1
expect_err "empty reply: says so" "empty"
expect_true "empty reply: no draft" '[ ! -e "$DRAFT" ]'

# ---------------------------------------------------------------------------
echo "snapshot cleanup"

run "$R" message FAKE_OMP_STDOUT="$REPLY"
expect_true "cleanup: snapshot removed after the run" \
    's=$(snapshot_dir); [ -n "$s" ] && [ ! -e "$s" ]'

# ---------------------------------------------------------------------------
echo "commit mode"

run "$R" commit FAKE_OMP_STDOUT=$'<think>internal scratch</think>\n```\nfeat(api): tidy input\n\n- trims whitespace\n- rejects blanks\n```\n'
expect_rc "commit: exit 0" 0
expect_eq "commit: think block and code fence stripped, message committed as-is" \
    "$(git -C "$R" log -1 --format=%B)" \
    "$(printf 'feat(api): tidy input\n\n- trims whitespace\n- rejects blanks')"
expect_true "commit: no draft is left for the next c" '[ ! -e "$DRAFT" ]'

# ---------------------------------------------------------------------------
echo "prompt and snapshot agree"

for token in DIGEST ".patch"; do
    if grep -q -- "$token" "$PROMPT"; then
        passed "prompt: tells the agent about $token"
    else
        fail "prompt: does not mention $token, which the snapshot provides"
    fi
done

echo
if [ "$failures" -gt 0 ]; then
    echo "FAILED: ${failures} problem(s)"
    exit 1
fi
echo "OK: lazygit-ai hands the agent a directory and nothing else"
