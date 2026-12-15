import 'dart:convert';
import 'dart:io';

/// Parses newline-delimited JSON output from `flutter test --machine` on stdin
/// and emits timestamped per-test-case PASS / FAIL / SKIP lines to both stdout
/// and an optional log file, plus machine-readable totals to a summary file.
Future<void> main(List<String> args) async {
  String repoRoot = '';
  String? logFilePath;
  String? summaryFilePath;

  for (int i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--repo-root':
        if (i + 1 < args.length) {
          repoRoot = args[++i];
        }
      case '--log-file':
        if (i + 1 < args.length) {
          logFilePath = args[++i];
        }
      case '--summary-file':
        if (i + 1 < args.length) {
          summaryFilePath = args[++i];
        }
    }
  }

  if (repoRoot.isNotEmpty && !repoRoot.endsWith(Platform.pathSeparator)) {
    repoRoot = '$repoRoot${Platform.pathSeparator}';
  }

  final IOSink? logSink = logFilePath != null
      ? File(logFilePath).openWrite(mode: FileMode.append)
      : null;

  void emitLine(String line) {
    stdout.writeln(line);
    logSink?.writeln(line);
  }

  final Map<int, String> suitePaths = <int, String>{};
  final Map<int, _TestInfo> tests = <int, _TestInfo>{};
  final Map<int, List<String>> testErrors = <int, List<String>>{};
  final Map<int, List<String>> testPrints = <int, List<String>>{};

  int passed = 0;
  int failed = 0;
  int skipped = 0;

  try {
    await for (final String rawLine
        in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
      final String trimmed = rawLine.trim();
      if (trimmed.isEmpty || !trimmed.startsWith('{')) {
        continue;
      }

      Object? decoded;
      try {
        decoded = jsonDecode(trimmed);
      } on FormatException {
        continue;
      }

      if (decoded is! Map<String, dynamic>) {
        continue;
      }

      final Object? type = decoded['type'];
      final int eventTime = _asInt(decoded['time']);

      if (type == 'suite') {
        final Object? suiteObj = decoded['suite'];
        if (suiteObj is Map<String, dynamic>) {
          final int id = _asInt(suiteObj['id']);
          String path = (suiteObj['path'] as String?) ?? 'unknown';
          if (repoRoot.isNotEmpty && path.startsWith(repoRoot)) {
            path = path.substring(repoRoot.length);
          }
          suitePaths[id] = path;
        }
      } else if (type == 'testStart') {
        final Object? testObj = decoded['test'];
        if (testObj is Map<String, dynamic>) {
          final int id = _asInt(testObj['id']);
          final int suiteId = _asInt(testObj['suiteID']);
          final String name = (testObj['name'] as String?) ?? 'unnamed test';
          tests[id] = _TestInfo(
            name: name,
            suiteId: suiteId,
            startTimeMs: eventTime,
          );
        }
      } else if (type == 'print') {
        final int testId = _asInt(decoded['testID']);
        final String message = (decoded['message'] as String?) ?? '';
        if (message.trim().isNotEmpty) {
          testPrints.putIfAbsent(testId, () => <String>[]).add(message);
        }
      } else if (type == 'error') {
        final int testId = _asInt(decoded['testID']);
        final String errorText = (decoded['error'] as String?) ?? '';
        final String stackTrace = (decoded['stackTrace'] as String?) ?? '';
        final List<String> list = testErrors.putIfAbsent(
          testId,
          () => <String>[],
        );
        if (errorText.isNotEmpty) {
          list.add(errorText);
        }
        if (stackTrace.isNotEmpty) {
          final List<String> topFrames = stackTrace
              .split('\n')
              .where((String l) => l.trim().isNotEmpty)
              .take(6)
              .toList();
          if (topFrames.isNotEmpty) {
            list.add(topFrames.join('\n'));
          }
        }
      } else if (type == 'testDone') {
        final int testId = _asInt(decoded['testID']);
        final String result = (decoded['result'] as String?) ?? 'error';
        final bool isSkipped = decoded['skipped'] == true;
        final bool isHidden = decoded['hidden'] == true;

        // Flutter emits hidden synthetic tests (e.g. "loading ...", "(setUpAll)").
        // Omit them on success, but always surface them if they fail.
        if (isHidden && result == 'success' && !isSkipped) {
          continue;
        }

        final _TestInfo? info = tests[testId];
        final String suitePath = info != null
            ? (suitePaths[info.suiteId] ?? 'unknown')
            : 'unknown';
        final String testName = info?.name ?? 'test#$testId';
        final int durationMs = info != null
            ? (eventTime - info.startTimeMs).clamp(0, 1 << 30)
            : 0;

        final String status;
        if (isSkipped) {
          status = 'SKIP';
          skipped++;
        } else if (result == 'success') {
          status = 'PASS';
          passed++;
        } else {
          status = 'FAIL';
          failed++;
        }

        final String ts = _timestamp();
        emitLine('[$ts] [$status] $suitePath :: $testName (${durationMs}ms)');

        if (status == 'FAIL') {
          final List<String>? prints = testPrints[testId];
          if (prints != null && prints.isNotEmpty) {
            for (final String msg in prints) {
              for (final String msgLine in msg.split('\n')) {
                if (msgLine.trim().isNotEmpty) {
                  emitLine('[$ts]        $msgLine');
                }
              }
            }
          }
          final List<String>? errs = testErrors[testId];
          if (errs != null && errs.isNotEmpty) {
            for (final String err in errs) {
              for (final String errLine in err.split('\n')) {
                if (errLine.trim().isNotEmpty) {
                  emitLine('[$ts]        $errLine');
                }
              }
            }
          }
        }
      }
    }
  } finally {
    await logSink?.flush();
    await logSink?.close();
  }

  if (summaryFilePath != null) {
    final int total = passed + failed + skipped;
    final String summaryContent =
        'PASSED=$passed\n'
        'FAILED=$failed\n'
        'SKIPPED=$skipped\n'
        'TOTAL=$total\n';
    await File(summaryFilePath).writeAsString(summaryContent);
  }
}

class _TestInfo {
  const _TestInfo({
    required this.name,
    required this.suiteId,
    required this.startTimeMs,
  });

  final String name;
  final int suiteId;
  final int startTimeMs;
}

int _asInt(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return 0;
}

String _timestamp() {
  final DateTime now = DateTime.now();
  final String y = now.year.toString().padLeft(4, '0');
  final String mo = now.month.toString().padLeft(2, '0');
  final String d = now.day.toString().padLeft(2, '0');
  final String h = now.hour.toString().padLeft(2, '0');
  final String mi = now.minute.toString().padLeft(2, '0');
  final String s = now.second.toString().padLeft(2, '0');
  return '$y-$mo-$d $h:$mi:$s';
}
