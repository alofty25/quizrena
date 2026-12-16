#!/usr/bin/env bash
# ==============================================================================
# Quizrena Automated ADB Test Runner (Linux / Bash)
# ==============================================================================
# Runs end-to-end with zero human interaction:
#   1. Verifies required tools (flutter, dart, adb) and an online ADB device/emulator
#   2. Resolves Flutter dependencies (flutter pub get)
#   3. Runs static analysis (flutter analyze)
#   4. Builds debug APK, installs via ADB, and runs an ADB app-launch smoke check
#   5. Runs all Unit, Widget, and Integration tests with per-case PASS/FAIL logs
#   6. Writes a timestamped log file with a final summary and clear exit code:
#        0 = all checks and tests passed
#        1 = build, analysis, install, smoke check, or test failure
#        2 = missing prerequisite tool or no online ADB device/emulator
# ==============================================================================

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

# Load test environment defaults
ENV_CONF="${SCRIPT_DIR}/test_env.conf"
if [[ -f "${ENV_CONF}" ]]; then
    # shellcheck disable=SC1090
    source "${ENV_CONF}"
else
    APP_PACKAGE="${APP_PACKAGE:-com.quizrena.quizrena}"
    APP_ACTIVITY="${APP_ACTIVITY:-.MainActivity}"
    APK_RELATIVE_PATH="${APK_RELATIVE_PATH:-build/app/outputs/flutter-apk/app-debug.apk}"
    ADB_DEVICE_ID="${ADB_DEVICE_ID:-}"
    LAUNCH_SMOKE_WAIT_SECONDS="${LAUNCH_SMOKE_WAIT_SECONDS:-2}"
    RUN_ANALYZE="${RUN_ANALYZE:-true}"
    RUN_BUILD="${RUN_BUILD:-true}"
    RUN_ADB_SMOKE="${RUN_ADB_SMOKE:-true}"
fi

LOG_DIR="${SCRIPT_DIR}/logs"

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Runs the full Quizrena automated build, ADB install, and test suite with zero
human interaction and writes timestamped results to a log file.

Options:
  -d, --device <serial>   Target a specific ADB device/emulator serial
                          (overrides ADB_DEVICE_ID in test_env.conf)
  --log-dir <path>        Directory where log files are written
                          (default: test_package/logs)
  --skip-build            Skip 'flutter build apk --debug' (installs existing APK)
  --skip-analyze          Skip 'flutter analyze'
  --skip-smoke            Skip ADB app launch smoke check
  -h, --help              Show this help message and exit

Exit codes:
  0  All checks and tests passed
  1  Build, analysis, install, smoke check, or test failure
  2  Prerequisite tool missing or no online ADB device/emulator found
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -d|--device)
            if [[ $# -lt 2 ]]; then
                echo "Error: --device requires a device serial argument." >&2
                exit 2
            fi
            ADB_DEVICE_ID="$2"
            shift 2
            ;;
        --log-dir)
            if [[ $# -lt 2 ]]; then
                echo "Error: --log-dir requires a directory path argument." >&2
                exit 2
            fi
            LOG_DIR="$2"
            shift 2
            ;;
        --skip-build)
            RUN_BUILD="false"
            shift
            ;;
        --skip-analyze)
            RUN_ANALYZE="false"
            shift
            ;;
        --skip-smoke)
            RUN_ADB_SMOKE="false"
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Error: Unknown option '$1'. Run with --help for usage." >&2
            exit 2
            ;;
    esac
done

mkdir -p "${LOG_DIR}"
RUN_START_EPOCH="$(date +%s)"
RUN_START_ISO="$(date '+%Y-%m-%d %H:%M:%S')"
LOG_STAMP="$(date '+%Y%m%d_%H%M%S')"
LOG_FILE="${LOG_DIR}/auto_test_${LOG_STAMP}.log"
: > "${LOG_FILE}"

TMP_DIR="$(mktemp -d)"
cleanup() {
    rm -rf "${TMP_DIR}"
}
trap cleanup EXIT

# Logging helpers: always write clean plain text with timestamps to LOG_FILE
ts() {
    date '+%Y-%m-%d %H:%M:%S'
}

log_raw() {
    printf '%s\n' "$1" | tee -a "${LOG_FILE}"
}

log_info() {
    log_raw "[$(ts)] [INFO] $1"
}

log_pass() {
    log_raw "[$(ts)] [PASS] $1"
}

log_fail() {
    log_raw "[$(ts)] [FAIL] $1"
}

log_warn() {
    log_raw "[$(ts)] [WARN] $1"
}

log_section() {
    log_raw ""
    log_raw "================================================================================"
    log_raw "[$(ts)] $1"
    log_raw "================================================================================"
}

# Stage & counter tracking
STAGE_PREREQ="NOT_RUN"
STAGE_PUB_GET="NOT_RUN"
STAGE_ANALYZE="NOT_RUN"
STAGE_BUILD_INSTALL="NOT_RUN"
STAGE_ADB_SMOKE="NOT_RUN"
STAGE_UNIT="NOT_RUN"
STAGE_WIDGET="NOT_RUN"
STAGE_EXTRA="SKIPPED"
STAGE_INTEGRATION="NOT_RUN"

SMOKE_PASSED=0
SMOKE_FAILED=0

UNIT_PASSED=0
UNIT_FAILED=0
UNIT_SKIPPED=0

WIDGET_PASSED=0
WIDGET_FAILED=0
WIDGET_SKIPPED=0

EXTRA_PASSED=0
EXTRA_FAILED=0
EXTRA_SKIPPED=0

INTEGRATION_PASSED=0
INTEGRATION_FAILED=0
INTEGRATION_SKIPPED=0

DEVICE_ID=""
DEVICE_MODEL="N/A"
DEVICE_ANDROID="N/A"
DEVICE_API="N/A"

OVERALL_EXIT=0

print_summary() {
    local end_epoch end_iso elapsed
    end_epoch="$(date +%s)"
    end_iso="$(date '+%Y-%m-%d %H:%M:%S')"
    elapsed=$((end_epoch - RUN_START_EPOCH))

    local total_passed=$((SMOKE_PASSED + UNIT_PASSED + WIDGET_PASSED + EXTRA_PASSED + INTEGRATION_PASSED))
    local total_failed=$((SMOKE_FAILED + UNIT_FAILED + WIDGET_FAILED + EXTRA_FAILED + INTEGRATION_FAILED))
    local total_skipped=$((UNIT_SKIPPED + WIDGET_SKIPPED + EXTRA_SKIPPED + INTEGRATION_SKIPPED))
    local total_cases=$((total_passed + total_failed + total_skipped))

    local verdict="PASSED"
    if [[ "${OVERALL_EXIT}" -ne 0 ]]; then
        verdict="FAILED"
    fi

    log_section "TEST EXECUTION SUMMARY"
    log_raw "Start time          : ${RUN_START_ISO}"
    log_raw "End time            : ${end_iso}"
    log_raw "Total duration      : ${elapsed}s"
    log_raw "Repository          : ${REPO_ROOT}"
    log_raw "Target ADB device   : ${DEVICE_ID:-NONE} (${DEVICE_MODEL}, Android ${DEVICE_ANDROID}, API ${DEVICE_API})"
    log_raw "--------------------------------------------------------------------------------"
    log_raw "Stage Results:"
    log_raw "  1. Prerequisites & ADB Device : ${STAGE_PREREQ}"
    log_raw "  2. Dependencies (pub get)     : ${STAGE_PUB_GET}"
    log_raw "  3. Static Analysis            : ${STAGE_ANALYZE}"
    log_raw "  4. Build & ADB Install        : ${STAGE_BUILD_INSTALL}"
    log_raw "  5. ADB Launch Smoke Check     : ${STAGE_ADB_SMOKE}"
    log_raw "  6. Unit Tests (test/unit)     : ${STAGE_UNIT}"
    log_raw "  7. Widget Tests (test/widget) : ${STAGE_WIDGET}"
    if [[ "${STAGE_EXTRA}" != "SKIPPED" ]]; then
        log_raw "  *. Top-Level Tests (test/)    : ${STAGE_EXTRA}"
    fi
    log_raw "  8. Integration Tests          : ${STAGE_INTEGRATION}"
    log_raw "--------------------------------------------------------------------------------"
    log_raw "Test Case Counts:"
    log_raw "  ADB Smoke Checks   : ${SMOKE_PASSED} passed, ${SMOKE_FAILED} failed"
    log_raw "  Unit Tests         : ${UNIT_PASSED} passed, ${UNIT_FAILED} failed, ${UNIT_SKIPPED} skipped"
    log_raw "  Widget Tests       : ${WIDGET_PASSED} passed, ${WIDGET_FAILED} failed, ${WIDGET_SKIPPED} skipped"
    if [[ "${STAGE_EXTRA}" != "SKIPPED" ]]; then
        log_raw "  Top-Level Tests    : ${EXTRA_PASSED} passed, ${EXTRA_FAILED} failed, ${EXTRA_SKIPPED} skipped"
    fi
    log_raw "  Integration Tests  : ${INTEGRATION_PASSED} passed, ${INTEGRATION_FAILED} failed, ${INTEGRATION_SKIPPED} skipped"
    log_raw "  ------------------------------------------------------------------------------"
    log_raw "  TOTAL              : ${total_passed} passed, ${total_failed} failed, ${total_skipped} skipped (${total_cases} total)"
    log_raw "--------------------------------------------------------------------------------"
    log_raw "OVERALL STATUS      : ${verdict} (exit code ${OVERALL_EXIT})"
    log_raw "LOG FILE            : ${LOG_FILE}"
    log_raw "================================================================================"
}

# Helper: run a Flutter test target via --machine + parse_test_results.dart
# Sets LAST_PASSED, LAST_FAILED, LAST_SKIPPED, LAST_TOTAL, and returns flutter test exit code.
run_flutter_test_suite() {
    local label="$1"
    shift
    local summary_file="${TMP_DIR}/summary_$(echo "${label}" | tr ' /' '__').env"
    : > "${summary_file}"

    local err_file="${TMP_DIR}/stderr_$(echo "${label}" | tr ' /' '__').log"
    : > "${err_file}"

    log_info "Running: flutter test $*"

    local flutter_rc=0
    (
        cd "${REPO_ROOT}" && \
        flutter test "$@" --machine 2>"${err_file}"
    ) | dart run "${SCRIPT_DIR}/parse_test_results.dart" \
            --repo-root "${REPO_ROOT}" \
            --log-file "${LOG_FILE}" \
            --summary-file "${summary_file}"
    flutter_rc="${PIPESTATUS[0]}"

    # Append any stderr lines (e.g. compilation failures) to the log
    if [[ -s "${err_file}" ]]; then
        while IFS= read -r err_line; do
            if [[ -n "${err_line}" ]]; then
                log_warn "[stderr] ${err_line}"
            fi
        done < "${err_file}"
    fi

    LAST_PASSED=0
    LAST_FAILED=0
    LAST_SKIPPED=0
    LAST_TOTAL=0
    if [[ -s "${summary_file}" ]]; then
        # shellcheck disable=SC1090
        source "${summary_file}"
        LAST_PASSED="${PASSED:-0}"
        LAST_FAILED="${FAILED:-0}"
        LAST_SKIPPED="${SKIPPED:-0}"
        LAST_TOTAL="${TOTAL:-0}"
    fi

    return "${flutter_rc}"
}

# ==============================================================================
# Begin Execution
# ==============================================================================
log_section "QUIZRENA AUTOMATED ADB TEST RUN"
log_info "Started at ${RUN_START_ISO}"
log_info "Repository root: ${REPO_ROOT}"
log_info "Log file: ${LOG_FILE}"

# ------------------------------------------------------------------------------
# Step 1: Prerequisites & ADB Device Check
# ------------------------------------------------------------------------------
log_section "STEP 1/8: Prerequisites & ADB Device Check"

# Ensure common Android SDK platform-tools locations are in PATH if adb isn't found
if ! command -v adb >/dev/null 2>&1; then
    for candidate in \
        "${ANDROID_HOME:-}/platform-tools" \
        "${ANDROID_SDK_ROOT:-}/platform-tools" \
        "${HOME}/Android/Sdk/platform-tools"; do
        if [[ -n "${candidate}" && -x "${candidate}/adb" ]]; then
            export PATH="${candidate}:${PATH}"
            log_info "Added ${candidate} to PATH for adb"
            break
        fi
    done
fi

MISSING_TOOLS=0
for tool in flutter dart adb; do
    if ! command -v "${tool}" >/dev/null 2>&1; then
        log_fail "Required tool '${tool}' not found in PATH."
        MISSING_TOOLS=1
    fi
done

if [[ "${MISSING_TOOLS}" -ne 0 ]]; then
    log_fail "Install missing tools and ensure they are in PATH (see test_package/README.md)."
    STAGE_PREREQ="FAILED"
    OVERALL_EXIT=2
    print_summary
    exit "${OVERALL_EXIT}"
fi

log_info "Flutter : $(flutter --version 2>&1 | head -n 1)"
log_info "Dart    : $(dart --version 2>&1 | head -n 1)"
log_info "ADB     : $(adb version 2>&1 | head -n 1)"

adb start-server >/dev/null 2>&1 || true

ADB_DEVICES_RAW="$(adb devices -l 2>&1)"
log_info "Connected ADB devices:"
while IFS= read -r line; do
    if [[ -n "${line}" ]]; then
        log_raw "  ${line}"
    fi
done <<< "${ADB_DEVICES_RAW}"

mapfile -t ONLINE_DEVICES < <(
    printf '%s\n' "${ADB_DEVICES_RAW}" \
        | awk 'NR>1 && $2=="device" {print $1}'
)

if [[ -n "${ADB_DEVICE_ID}" ]]; then
    FOUND_TARGET=0
    for dev in "${ONLINE_DEVICES[@]}"; do
        if [[ "${dev}" == "${ADB_DEVICE_ID}" ]]; then
            FOUND_TARGET=1
            break
        fi
    done
    if [[ "${FOUND_TARGET}" -ne 1 ]]; then
        log_fail "Requested ADB device '${ADB_DEVICE_ID}' is not online."
        STAGE_PREREQ="FAILED"
        OVERALL_EXIT=2
        print_summary
        exit "${OVERALL_EXIT}"
    fi
    DEVICE_ID="${ADB_DEVICE_ID}"
else
    if [[ "${#ONLINE_DEVICES[@]}" -eq 0 ]]; then
        if printf '%s\n' "${ADB_DEVICES_RAW}" | grep -q "unauthorized"; then
            log_fail "Device detected but UNAUTHORIZED. Unlock your phone and accept the 'Allow USB debugging' prompt."
        elif printf '%s\n' "${ADB_DEVICES_RAW}" | grep -q "offline"; then
            log_fail "Device detected but OFFLINE. Reconnect USB cable or restart the emulator."
        else
            log_fail "No online Android device or emulator detected via 'adb devices'."
        fi
        STAGE_PREREQ="FAILED"
        OVERALL_EXIT=2
        print_summary
        exit "${OVERALL_EXIT}"
    fi
    DEVICE_ID="${ONLINE_DEVICES[0]}"
    if [[ "${#ONLINE_DEVICES[@]}" -gt 1 ]]; then
        log_warn "Multiple online devices detected (${ONLINE_DEVICES[*]}). Using first: ${DEVICE_ID} (override with --device <serial>)."
    fi
fi

DEVICE_MODEL="$(adb -s "${DEVICE_ID}" shell getprop ro.product.model 2>/dev/null | tr -d '\r' || echo 'unknown')"
DEVICE_ANDROID="$(adb -s "${DEVICE_ID}" shell getprop ro.build.version.release 2>/dev/null | tr -d '\r' || echo 'unknown')"
DEVICE_API="$(adb -s "${DEVICE_ID}" shell getprop ro.build.version.sdk 2>/dev/null | tr -d '\r' || echo 'unknown')"

STAGE_PREREQ="PASSED"
log_pass "ADB device ready: ${DEVICE_ID} (${DEVICE_MODEL}, Android ${DEVICE_ANDROID}, API ${DEVICE_API})"

# ------------------------------------------------------------------------------
# Step 2: Dependencies (flutter pub get)
# ------------------------------------------------------------------------------
log_section "STEP 2/8: Resolve Dependencies (flutter pub get)"

PUB_LOG="${TMP_DIR}/pub_get.log"
if (cd "${REPO_ROOT}" && flutter pub get) >"${PUB_LOG}" 2>&1; then
    while IFS= read -r line; do
        log_raw "  ${line}"
    done < "${PUB_LOG}"
    STAGE_PUB_GET="PASSED"
    log_pass "flutter pub get succeeded"
else
    while IFS= read -r line; do
        log_raw "  ${line}"
    done < "${PUB_LOG}"
    STAGE_PUB_GET="FAILED"
    log_fail "flutter pub get failed"
    OVERALL_EXIT=1
    print_summary
    exit "${OVERALL_EXIT}"
fi

# ------------------------------------------------------------------------------
# Step 3: Static Analysis (flutter analyze)
# ------------------------------------------------------------------------------
log_section "STEP 3/8: Static Analysis (flutter analyze)"

if [[ "${RUN_ANALYZE}" == "true" ]]; then
    ANALYZE_LOG="${TMP_DIR}/analyze.log"
    if (cd "${REPO_ROOT}" && flutter analyze --no-pub) >"${ANALYZE_LOG}" 2>&1; then
        while IFS= read -r line; do
            log_raw "  ${line}"
        done < "${ANALYZE_LOG}"
        STAGE_ANALYZE="PASSED"
        log_pass "flutter analyze found no issues"
    else
        while IFS= read -r line; do
            log_raw "  ${line}"
        done < "${ANALYZE_LOG}"
        STAGE_ANALYZE="FAILED"
        log_fail "flutter analyze reported issues"
        OVERALL_EXIT=1
    fi
else
    STAGE_ANALYZE="SKIPPED"
    log_info "Static analysis skipped (--skip-analyze)"
fi

# ------------------------------------------------------------------------------
# Step 4: Build Debug APK & Install via ADB
# ------------------------------------------------------------------------------
log_section "STEP 4/8: Build Debug APK & Install via ADB"

APK_FULL_PATH="${REPO_ROOT}/${APK_RELATIVE_PATH}"
BUILD_OK=true

if [[ "${RUN_BUILD}" == "true" ]]; then
    log_info "Building Android debug APK (flutter build apk --debug --no-pub)..."
    BUILD_LOG="${TMP_DIR}/build_apk.log"
    if (cd "${REPO_ROOT}" && flutter build apk --debug --no-pub) >"${BUILD_LOG}" 2>&1; then
        while IFS= read -r line; do
            log_raw "  ${line}"
        done < "${BUILD_LOG}"
        log_pass "Debug APK built: ${APK_RELATIVE_PATH}"
    else
        while IFS= read -r line; do
            log_raw "  ${line}"
        done < "${BUILD_LOG}"
        log_fail "flutter build apk --debug failed"
        BUILD_OK=false
    fi
else
    log_info "APK build skipped (--skip-build); using existing APK at ${APK_RELATIVE_PATH}"
fi

if [[ "${BUILD_OK}" == "true" && ! -f "${APK_FULL_PATH}" ]]; then
    log_fail "APK not found at ${APK_FULL_PATH}"
    BUILD_OK=false
fi

if [[ "${BUILD_OK}" == "true" ]]; then
    log_info "Installing APK onto ${DEVICE_ID} via ADB..."
    INSTALL_LOG="${TMP_DIR}/adb_install.log"
    if adb -s "${DEVICE_ID}" install -r "${APK_FULL_PATH}" >"${INSTALL_LOG}" 2>&1; then
        while IFS= read -r line; do
            log_raw "  ${line}"
        done < "${INSTALL_LOG}"
        STAGE_BUILD_INSTALL="PASSED"
        log_pass "APK installed on ${DEVICE_ID}"
    else
        while IFS= read -r line; do
            log_raw "  ${line}"
        done < "${INSTALL_LOG}"
        STAGE_BUILD_INSTALL="FAILED"
        log_fail "adb install failed on ${DEVICE_ID}"
        OVERALL_EXIT=1
    fi
else
    STAGE_BUILD_INSTALL="FAILED"
    OVERALL_EXIT=1
fi

# ------------------------------------------------------------------------------
# Step 5: ADB App Install & Launch Smoke Check
# ------------------------------------------------------------------------------
log_section "STEP 5/8: ADB Install & Launch Smoke Check"

if [[ "${RUN_ADB_SMOKE}" == "true" && "${STAGE_BUILD_INSTALL}" == "PASSED" ]]; then
    SMOKE_STAGE_FAILED=0

    # Smoke case 1: Verify package is registered in Android PackageManager
    PM_PATH="$(adb -s "${DEVICE_ID}" shell pm path "${APP_PACKAGE}" 2>/dev/null | tr -d '\r')"
    if [[ -n "${PM_PATH}" ]]; then
        log_pass "adb_smoke :: Package ${APP_PACKAGE} verified installed (${PM_PATH})"
        SMOKE_PASSED=$((SMOKE_PASSED + 1))
    else
        log_fail "adb_smoke :: Package ${APP_PACKAGE} not found via 'pm path'"
        SMOKE_FAILED=$((SMOKE_FAILED + 1))
        SMOKE_STAGE_FAILED=1
    fi

    # Smoke case 2: Launch MainActivity via ADB and verify process stays alive
    adb -s "${DEVICE_ID}" shell am force-stop "${APP_PACKAGE}" >/dev/null 2>&1 || true
    START_OUT="$(adb -s "${DEVICE_ID}" shell am start -W -n "${APP_PACKAGE}/${APP_ACTIVITY}" 2>&1 | tr -d '\r')"
    START_RC=$?
    sleep "${LAUNCH_SMOKE_WAIT_SECONDS}"
    APP_PID="$(adb -s "${DEVICE_ID}" shell pidof "${APP_PACKAGE}" 2>/dev/null | tr -d '\r' || true)"

    if [[ "${START_RC}" -eq 0 && -n "${APP_PID}" ]] && printf '%s\n' "${START_OUT}" | grep -q "Status: ok"; then
        TOTAL_TIME="$(printf '%s\n' "${START_OUT}" | awk -F': ' '/TotalTime/ {print $2}' | head -n 1)"
        log_pass "adb_smoke :: App launched cleanly on ${DEVICE_ID} (PID=${APP_PID}, TotalTime=${TOTAL_TIME:-?}ms)"
        SMOKE_PASSED=$((SMOKE_PASSED + 1))
    else
        log_fail "adb_smoke :: App failed to stay running after ADB launch (rc=${START_RC}, pid='${APP_PID}')"
        while IFS= read -r line; do
            if [[ -n "${line}" ]]; then
                log_raw "         ${line}"
            fi
        done <<< "${START_OUT}"
        SMOKE_FAILED=$((SMOKE_FAILED + 1))
        SMOKE_STAGE_FAILED=1
    fi

    # Stop app cleanly after smoke test
    adb -s "${DEVICE_ID}" shell am force-stop "${APP_PACKAGE}" >/dev/null 2>&1 || true

    if [[ "${SMOKE_STAGE_FAILED}" -eq 0 ]]; then
        STAGE_ADB_SMOKE="PASSED"
    else
        STAGE_ADB_SMOKE="FAILED"
        OVERALL_EXIT=1
    fi
elif [[ "${RUN_ADB_SMOKE}" != "true" ]]; then
    STAGE_ADB_SMOKE="SKIPPED"
    log_info "ADB launch smoke check skipped (--skip-smoke)"
else
    STAGE_ADB_SMOKE="SKIPPED"
    log_warn "ADB launch smoke check skipped because build/install failed"
fi

# ------------------------------------------------------------------------------
# Step 6: Unit Tests (test/unit)
# ------------------------------------------------------------------------------
log_section "STEP 6/8: Unit Tests (test/unit)"

if [[ -d "${REPO_ROOT}/test/unit" ]] && find "${REPO_ROOT}/test/unit" -type f -name '*_test.dart' | grep -q .; then
    if run_flutter_test_suite "unit" test/unit --no-pub; then
        STAGE_UNIT="PASSED"
    else
        STAGE_UNIT="FAILED"
        OVERALL_EXIT=1
    fi
    UNIT_PASSED="${LAST_PASSED}"
    UNIT_FAILED="${LAST_FAILED}"
    UNIT_SKIPPED="${LAST_SKIPPED}"
    log_info "Unit test totals: ${UNIT_PASSED} passed, ${UNIT_FAILED} failed, ${UNIT_SKIPPED} skipped"
else
    STAGE_UNIT="SKIPPED (no test files)"
    log_warn "No *_test.dart files found in test/unit/"
fi

# ------------------------------------------------------------------------------
# Step 7: Widget Tests (test/widget)
# ------------------------------------------------------------------------------
log_section "STEP 7/8: Widget Tests (test/widget)"

if [[ -d "${REPO_ROOT}/test/widget" ]] && find "${REPO_ROOT}/test/widget" -type f -name '*_test.dart' | grep -q .; then
    if run_flutter_test_suite "widget" test/widget --no-pub; then
        STAGE_WIDGET="PASSED"
    else
        STAGE_WIDGET="FAILED"
        OVERALL_EXIT=1
    fi
    WIDGET_PASSED="${LAST_PASSED}"
    WIDGET_FAILED="${LAST_FAILED}"
    WIDGET_SKIPPED="${LAST_SKIPPED}"
    log_info "Widget test totals: ${WIDGET_PASSED} passed, ${WIDGET_FAILED} failed, ${WIDGET_SKIPPED} skipped"
else
    STAGE_WIDGET="SKIPPED (no test files)"
    log_warn "No *_test.dart files found in test/widget/"
fi

# Also run any top-level test/*_test.dart files (outside unit/ and widget/) so nothing is missed
mapfile -t TOP_LEVEL_TESTS < <(
    find "${REPO_ROOT}/test" -maxdepth 1 -type f -name '*_test.dart' 2>/dev/null | sort
)
if [[ "${#TOP_LEVEL_TESTS[@]}" -gt 0 ]]; then
    log_section "STEP 7b: Top-Level Tests (test/*_test.dart)"
    if run_flutter_test_suite "top_level" "${TOP_LEVEL_TESTS[@]}" --no-pub; then
        STAGE_EXTRA="PASSED"
    else
        STAGE_EXTRA="FAILED"
        OVERALL_EXIT=1
    fi
    EXTRA_PASSED="${LAST_PASSED}"
    EXTRA_FAILED="${LAST_FAILED}"
    EXTRA_SKIPPED="${LAST_SKIPPED}"
    log_info "Top-level test totals: ${EXTRA_PASSED} passed, ${EXTRA_FAILED} failed, ${EXTRA_SKIPPED} skipped"
fi

# ------------------------------------------------------------------------------
# Step 8: Integration Tests (integration_test/) on ADB Device
# ------------------------------------------------------------------------------
log_section "STEP 8/8: Integration Tests (integration_test/) on ${DEVICE_ID}"

mapfile -t INTEGRATION_FILES < <(
    find "${REPO_ROOT}/integration_test" -type f -name '*_test.dart' 2>/dev/null | sort
)

if [[ "${#INTEGRATION_FILES[@]}" -gt 0 ]]; then
    log_info "Found ${#INTEGRATION_FILES[@]} integration test file(s); running on ${DEVICE_ID}..."
    if run_flutter_test_suite "integration" integration_test -d "${DEVICE_ID}" --no-pub; then
        STAGE_INTEGRATION="PASSED"
    else
        STAGE_INTEGRATION="FAILED"
        OVERALL_EXIT=1
    fi
    INTEGRATION_PASSED="${LAST_PASSED}"
    INTEGRATION_FAILED="${LAST_FAILED}"
    INTEGRATION_SKIPPED="${LAST_SKIPPED}"
    log_info "Integration test totals: ${INTEGRATION_PASSED} passed, ${INTEGRATION_FAILED} failed, ${INTEGRATION_SKIPPED} skipped"
else
    STAGE_INTEGRATION="SKIPPED (0 test files in integration_test/)"
    log_info "No *_test.dart files found under integration_test/ yet. New files added there will run automatically on ${DEVICE_ID}."
fi

# ------------------------------------------------------------------------------
# Final Summary & Exit
# ------------------------------------------------------------------------------
print_summary
exit "${OVERALL_EXIT}"
