# Quizrena Automated ADB Test Package (`test_package/`)

One-command, zero-interaction automated test runner for **Quizrena** on Linux.

It verifies that an Android device or emulator is connected via `adb`, installs dependencies, checks static analysis, builds and installs the debug APK onto the device, runs an ADB launch smoke check, executes all unit, widget, and integration tests, and writes a timestamped per-test-case log with a summary and clear exit code.

---

## Package Contents

| File / Folder | Purpose |
|---------------|---------|
| `adb_auto_test.sh` | Main Linux Bash entry point (runs everything end-to-end with no manual steps) |
| `parse_test_results.dart` | Zero-dependency Dart helper that parses `flutter test --machine` JSON into timestamped per-case `[PASS]` / `[FAIL]` / `[SKIP]` log lines and totals |
| `test_env.conf` | Configurable test environment defaults (Android package ID, activity, APK path, smoke wait time, optional fixed device serial) |
| `logs/` | Output directory for timestamped test logs (`auto_test_YYYYMMDD_HHMMSS.log`, git-ignored) |
| `README.md` | Setup, prerequisites, usage, log format, and troubleshooting guide |

---

## Prerequisites

Make sure the following are installed on your Linux machine:

1. **Bash** (standard on Linux)
2. **Flutter SDK & Dart SDK** (project requires Dart `^3.13.4` — see `pubspec.yaml`), with `flutter` and `dart` in your `PATH`
3. **Android SDK Platform-Tools (`adb`)** in your `PATH` (or under `$ANDROID_HOME/platform-tools`, `$ANDROID_SDK_ROOT/platform-tools`, or `$HOME/Android/Sdk/platform-tools`)
4. **Java / Android SDK** configured for Flutter Android builds (check once with `flutter doctor`)
5. **One online Android device or emulator**:
   - **Physical phone**: Enable **Developer Options → USB debugging**, connect via USB, unlock the phone, and accept the **Allow USB debugging** prompt.
   - **Android Emulator**: Start an AVD from Android Studio or `emulator -avd <avd_name>` and wait until it finishes booting.

Quick check before running:

```bash
flutter --version
adb devices
```

You should see at least one device listed as `device` (not `unauthorized` or `offline`), for example:

```text
List of devices attached
emulator-5554          device
```

---

## Quick Start (From a Clean Clone)

No manual `flutter pub get`, build, or install step is needed—one command handles everything:

```bash
git clone <repository-url>
cd quizrena
./test_package/adb_auto_test.sh
```

> If execute permissions were stripped by your filesystem, run `chmod +x test_package/adb_auto_test.sh` or invoke it with `bash test_package/adb_auto_test.sh`.

---

## What the Script Runs (End-to-End)

1. **Prerequisites & ADB Device Check** — Verifies `flutter`, `dart`, and `adb`, ensures an online device/emulator is connected, and logs its serial, model, Android version, and API level.
2. **Resolve Dependencies** — Runs `flutter pub get` so clean clones work immediately.
3. **Static Analysis** — Runs `flutter analyze --no-pub`.
4. **Build & ADB Install** — Builds `build/app/outputs/flutter-apk/app-debug.apk` and installs it on the target device via `adb -s <serial> install -r`.
5. **ADB Install & Launch Smoke Check** — Verifies `com.quizrena.quizrena` via `pm path`, launches `.MainActivity` via `am start -W`, verifies the process stays alive (`pidof`), and cleanly stops it (`am force-stop`).
6. **Unit Tests (`test/unit/`)** — Runs every unit test and logs each individual test case with timestamp, `[PASS]`/`[FAIL]`/`[SKIP]`, file path, test name, and duration.
7. **Widget Tests (`test/widget/`)** — Runs every widget test (plus any top-level `test/*_test.dart`) with per-case timestamped logging.
8. **Integration Tests (`integration_test/`)** — Automatically discovers all `*_test.dart` files under `integration_test/` and runs them on the connected ADB device/emulator with per-case timestamped logging. (If no integration test files exist yet, this stage logs `SKIPPED (0 test files)` without failing the run.)

---

## CLI Options & Configuration

```bash
./test_package/adb_auto_test.sh [OPTIONS]
```

| Option | Description |
|--------|-------------|
| `-d, --device <serial>` | Target a specific ADB device/emulator serial (useful when multiple devices are connected) |
| `--log-dir <path>` | Write log files to a custom directory instead of `test_package/logs` |
| `--skip-build` | Skip `flutter build apk --debug` and install the existing debug APK |
| `--skip-analyze` | Skip `flutter analyze` |
| `--skip-smoke` | Skip the ADB app launch smoke check |
| `-h, --help` | Print usage help and exit |

Default settings live in `test_package/test_env.conf` and can also be overridden via environment variables (for example: `ADB_DEVICE_ID=emulator-5554 ./test_package/adb_auto_test.sh`).

---

## Log Output & Exit Codes

Every run creates a timestamped log file at:

```text
test_package/logs/auto_test_YYYYMMDD_HHMMSS.log
```

### Example Log Snippet

```text
[2026-12-15 16:18:10] [PASS] adb_smoke :: Package com.quizrena.quizrena verified installed (package:/data/app/.../base.apk)
[2026-12-15 16:18:13] [PASS] adb_smoke :: App launched cleanly on QK7H5DCQBMEUBUJB (PID=28104, TotalTime=612ms)
...
[2026-12-15 16:18:24] [PASS] test/unit/score_calculator_test.dart :: ScoreCalculator - base points & time bonus boundaries awards 100 base + 50 max time bonus when answered at 0s elapsed (17ms)
[2026-12-15 16:18:24] [PASS] test/unit/score_calculator_test.dart :: ScoreCalculator - streak growth, cap, and resets matches worked examples documented in docs/scoring_rules.md (1ms)
...
================================================================================
[2026-12-15 16:18:45] TEST EXECUTION SUMMARY
================================================================================
Start time          : 2026-12-15 16:18:01
End time            : 2026-12-15 16:18:45
Total duration      : 44s
Target ADB device   : QK7H5DCQBMEUBUJB (2201117SG, Android 13, API 33)
...
Test Case Counts:
  ADB Smoke Checks   : 2 passed, 0 failed
  Unit Tests         : ... passed, 0 failed, 0 skipped
  Widget Tests       : ... passed, 0 failed, 0 skipped
  Integration Tests  : 0 passed, 0 failed, 0 skipped
  ------------------------------------------------------------------------------
  TOTAL              : ... passed, 0 failed, 0 skipped (... total)
--------------------------------------------------------------------------------
OVERALL STATUS      : PASSED (exit code 0)
LOG FILE            : .../test_package/logs/auto_test_20261215_161801.log
================================================================================
```

### Exit Codes

| Exit Code | Meaning |
|-----------|---------|
| `0` | All stages and every executed test case passed |
| `1` | One or more tests failed, or `pub get` / analysis / build / install / smoke check failed |
| `2` | Prerequisite tool (`flutter`, `dart`, `adb`) missing or no online ADB device/emulator connected |

---

## Adding New Tests

You do **not** need to update `adb_auto_test.sh` when adding new tests:

- Place unit tests in `test/unit/*_test.dart`
- Place widget tests in `test/widget/*_test.dart`
- Place device/emulator integration tests in `integration_test/*_test.dart`

The script automatically discovers and runs all `*_test.dart` files in those directories on every run.

---

## Troubleshooting

- **`No online Android device or emulator detected`**: Connect a phone with USB debugging enabled or start an emulator, then verify with `adb devices`.
- **`Device detected but UNAUTHORIZED`**: Unlock your phone and tap **Allow** on the USB debugging dialog (check *Always allow from this computer* for non-interactive runs).
- **USB install blocked on Xiaomi / MIUI / HyperOS phones**: Enable **Developer Options → Install via USB** and **USB debugging (Security settings)** so `adb install` runs without requiring a tap on the phone screen.
- **Multiple devices attached**: Pass `-d <serial>` (e.g., `./test_package/adb_auto_test.sh -d emulator-5554`).
- **`flutter` or `adb` not found**: Add Flutter's `bin/` directory and Android SDK's `platform-tools/` directory to your shell `PATH` (e.g. in `~/.bashrc` or `~/.zshrc`).
