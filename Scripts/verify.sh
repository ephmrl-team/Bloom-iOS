#!/usr/bin/env bash
#
# One gate for the whole project: docs, sizes, security, format, lint and builds.
# Usage: ./Scripts/verify.sh            (exit 0 = everything passes)
#
set -uo pipefail
cd "$(dirname "$0")/.."
export PATH="/usr/local/bin:/opt/homebrew/bin:$PATH"

fail=0
step() { printf '\n== %s ==\n' "$1"; }
fail_step() { printf 'FAIL: %s\n' "$1"; fail=1; }

mkdir -p build

step "AGENTS.md length"
lines=$(wc -l < AGENTS.md | tr -d ' ')
if [ "$lines" -le 75 ]; then
    echo "AGENTS.md: $lines lines (limit 75)"
else
    echo "AGENTS.md: $lines lines, limit is 75"
    fail_step "AGENTS.md length"
fi

# Static checks and both builds are independent; run them concurrently and cap each
# xcodebuild to half the cores so two builds do not fight over the CPU.
ncpu=$(sysctl -n hw.ncpu 2>/dev/null || echo 4)
jobs=$((ncpu / 2))
[ "$jobs" -lt 2 ] && jobs=2

run_bg() {
    local name=$1
    shift
    "$@" > "build/verify-$name.log" 2>&1
    echo $? > "build/verify-$name.status"
}

static_checks=()
run_bg filesize ./Scripts/check-file-size.sh &
static_checks+=("filesize:$!")

run_bg security ./Scripts/security-audit.sh &
static_checks+=("security:$!")

if command -v swiftformat > /dev/null 2>&1; then
    run_bg format swiftformat --lint Bloom --quiet --cache build/verify-swiftformat.cache &
    static_checks+=("format:$!")
else
    echo "warning: swiftformat is not installed (brew install swiftformat), skipping" > build/verify-format.log
    echo 0 > build/verify-format.status
fi

if command -v swiftlint > /dev/null 2>&1; then
    run_bg lint swiftlint lint --strict --quiet --cache-path build/verify-swiftlint-cache &
    static_checks+=("lint:$!")
else
    echo "warning: swiftlint is not installed (brew install swiftlint), skipping" > build/verify-lint.log
    echo 0 > build/verify-lint.status
fi

build_bg() {
    local label=$1
    shift
    local log="build/verify-$label.log"
    local derived="build/verify-derived-$label"
    xcodebuild -project Bloom.xcodeproj -scheme Bloom \
        -destination 'generic/platform=iOS' \
        -derivedDataPath "$derived" \
        -skipPackageUpdates \
        -jobs "$jobs" \
        -configuration Debug CODE_SIGNING_ALLOWED=NO COMPILER_INDEX_STORE_ENABLE=NO "$@" build > "$log" 2>&1
    echo $? > "build/verify-$label.status"
}

run_bg debug build_bg debug &
run_bg strict build_bg strict SWIFT_STRICT_CONCURRENCY=complete &

show_static() {
    local name=$1 title=$2
    step "$title"
    cat "build/verify-$name.log"
    local code
    code=$(cat "build/verify-$name.status" 2>/dev/null || echo 1)
    if [ "$code" -ne 0 ]; then
        fail_step "$title"
    fi
}

wait_for() {
    local pids=("$@")
    for pid in "${pids[@]}"; do
        wait "$pid" 2>/dev/null || true
    done
}

wait_for "${static_checks[@]#*:}" $(jobs -p)

show_static filesize "File size limits"
show_static security "Security audit"
step "SwiftFormat"
cat build/verify-format.log
[ "$(cat build/verify-format.status 2>/dev/null || echo 1)" -eq 0 ] || fail_step "swiftformat --lint Bloom"
step "SwiftLint"
cat build/verify-lint.log
[ "$(cat build/verify-lint.status 2>/dev/null || echo 1)" -eq 0 ] || fail_step "swiftlint lint --strict"

show_build() {
    local label=$1
    step "Build: $label"
    local log="build/verify-$label.log"
    if [ "$(cat "build/verify-$label.status" 2>/dev/null || echo 1)" -eq 0 ]; then
        echo "BUILD SUCCEEDED ($label), log: $log"
        grep -E "warning:" "$log" | grep -v appintentsmetadataprocessor | sort -u | head -10
    else
        echo "BUILD FAILED ($label), log: $log"
        grep -E "error:" "$log" | sort -u | head -20
        fail_step "build $label"
    fi
}

show_build debug
show_build strict

printf '\n== Result ==\n'
if [ "$fail" -eq 0 ]; then
    echo "verify.sh: all checks passed"
else
    echo "verify.sh: failures above"
fi
exit "$fail"
