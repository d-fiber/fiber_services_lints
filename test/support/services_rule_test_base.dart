// Copyright (C) 2026 Fiber
//
// All rights reserved. This script, including its code and logic, is the
// exclusive property of Fiber. Redistribution, reproduction,
// or modification of any part of this script is strictly prohibited
// without prior written permission from Fiber.
//
// Conditions of use:
// - The code may not be copied, duplicated, or used, in whole or in part,
//   for any purpose without explicit authorization.
// - Redistribution of this code, with or without modification, is not
//   permitted unless expressly agreed upon by Fiber.
// - The name "Fiber" and any associated branding, logos, or
//   trademarks may not be used to endorse or promote derived products
//   or services without prior written approval.
//
// Disclaimer:
// THIS SCRIPT AND ITS CODE ARE PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE, OR NON-INFRINGEMENT. IN NO EVENT SHALL
// Fiber BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
// EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING BUT NOT LIMITED TO LOSS OF USE,
// DATA, PROFITS, OR BUSINESS INTERRUPTION) ARISING OUT OF OR RELATED TO THE USE
// OR INABILITY TO USE THIS SCRIPT, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
//
// Unauthorized copying or reproduction of this script, in whole or in part,
// is a violation of applicable intellectual property laws and will result
// in legal action.

import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
// `ExpectedDiagnostic` is not exported by the public library.
// ignore: implementation_imports
import 'package:analyzer_testing/src/analysis_rule/pub_package_resolution.dart' show ExpectedDiagnostic;

/// `@Service` and `ServiceImpl`, at the paths fiber_services declares them,
/// and the annotations of the log messages it exports.
const String _service = '''
final class Service {
  final String? name;

  final bool isInternal;

  final bool isLazy;

  final int? order;

  const Service({this.name, this.isInternal = false, this.isLazy = false, this.order});
}
''';

const String _logMessages = '''
final class Log {
  const Log({required String tag, String? name});
}

final class InfoLog {
  const InfoLog(String template);
}

final class WarningLog {
  const WarningLog(String template);
}

final class ErrorLog {
  const ErrorLog(String template);
}
''';

/// `LogWriter` and `Logan` of fiber_log, which write a free text.
const String _fiberLog = '''
final class LogWriter {
  const LogWriter();

  void info({required String message, String? tag, Map<String, Object?>? data}) {}

  void error({required String message, Object? error, StackTrace? stackTrace}) {}
}

abstract final class Logan {
  static void info({required String message, String? tag}) {}
}
''';

const String _jobTask = '''
import 'package:fiber_log/fiber_log.dart';

import '../events/events.dart';

extension type const JobKey(String value) implements Object {}

extension type const JobId(int value) implements Object {}

final class RetryPolicy {
  const RetryPolicy.none();

  const RetryPolicy.exponential({Duration first = const Duration(seconds: 1), int attempts = 5});
}

final class JobOutcome {
  const JobOutcome.done();

  const JobOutcome.retry([Duration? after]);

  const JobOutcome.fail(String reason);
}

final class JobContext {
  const JobContext();

  T service<T extends Object>() => throw UnimplementedError();
}

final class AnalytikaWriter {
  const AnalytikaWriter();

  void track(Object event) {}
}

final class Daemon {
  static const Daemon instance = Daemon._();

  const Daemon._();
}

abstract class JobTask {
  const JobTask();

  Duration? get every => null;

  JobKey? get unique => null;

  RetryPolicy? get retry => null;

  LogWriter get log => const LogWriter();

  AnalytikaWriter get analytika => const AnalytikaWriter();

  Daemon get daemon => Daemon.instance;

  EventsWriter get events => const EventsWriter();

  Future<JobOutcome> run(JobContext context) async => const JobOutcome.done();
}

final class Job {
  final String name;

  final bool isBackground;

  const Job(this.name, {this.isBackground = false});
}

final class JobQueue<T extends JobTask> {
  const JobQueue.internal();

  Future<JobId> add(T task, {List<JobId> after = const [], DateTime? runAt}) async => const JobId(1);
}

final class JobsWriter {
  const JobsWriter();

  Future<bool> cancel(JobId id) async => true;

  Future<void> retry(JobId id) async {}

  Object get pending => Object();
}

abstract final class Jobs {
  static Future<JobId> enqueue({required JobTask task, List<JobId> after = const [], DateTime? runAt}) async =>
      const JobId(1);

  static Future<bool> cancel(JobId id) async => true;

  static Future<void> retry(JobId id) async {}

  static Object get pending => Object();

  static void pause() {}
}
''';

/// `@Event`, `EventsWriter` and `EventStream` of fiber_services.
const String _events = '''
import 'dart:async';

extension type const EventName(String value) implements Object {}

final class Event {
  final String name;

  const Event(this.name);
}

final class EventsWriter {
  const EventsWriter();
}

final class EventStream<T extends Object> extends Stream<T> {
  final EventName name;

  const EventStream.internal(this.name);

  @override
  StreamSubscription<T> listen(
    void Function(T event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => throw UnimplementedError();

  void sendInternal(T event) {}
}

abstract final class EventHub {
  static void reset() {}
}
''';

const String _analytics = '''
final class Analytics {
  const Analytics({required String tag, String? name});
}

final class Track {
  const Track();
}

final class Json {
  const Json();
}
''';

const String _serviceImpl = '''
import 'dart:async';

import '../events/events.dart';
import '../jobs/job_task.dart';
import '../permissions/permissions.dart';

abstract base class ServiceImpl {
  const ServiceImpl();

  FutureOr<void> init() {}

  JobsWriter get jobs => const JobsWriter();

  EventsWriter get events => const EventsWriter();

  Permissions get permissions => Permissions.instance;
}
''';

const String _permissions = '''
enum PermissionStatus { granted, denied, notDetermined }

final class PermissionPart {
  const PermissionPart();

  Future<PermissionStatus> request() async => PermissionStatus.granted;
}

final class Permissions {
  static const Permissions instance = Permissions._();

  const Permissions._();

  PermissionPart get camera => const PermissionPart();

  Future<List<PermissionStatus>> requestAll(List<PermissionPart> parts) async => const [];
}
''';

const String _observable = '''
abstract interface class Observable<T> {
  T get value;

  Stream<T> get stream;
}

abstract base class MutableObservable<T> implements Observable<T> {
  Observable<T> observable() => throw UnimplementedError();

  Future<void> close() async {}
}

final class ObservableBoolean extends MutableObservable<bool> {
  @override
  bool value = false;

  void set(bool isTrue) => value = isTrue;

  @override
  Stream<bool> get stream => const Stream<bool>.empty();
}

final class ObservableObject<T extends Object> extends MutableObservable<T> {
  @override
  T get value => throw UnimplementedError();

  @override
  Stream<T> get stream => const Stream.empty();
}
''';

const String _preference = '''
import 'package:fiber_observable/fiber_observable.dart';

abstract base class Preference<T> implements Observable<T> {
  Future<bool> set(T value) async => true;

  Observable<T> observable() => this;
}

final class PreferenceBoolean extends Preference<bool> {
  final String key;

  PreferenceBoolean({required this.key});

  @override
  bool get value => false;

  @override
  Stream<bool> get stream => const Stream<bool>.empty();
}

final class PreferenceStringOrNull extends Preference<String?> {
  final String key;

  PreferenceStringOrNull({required this.key});

  @override
  String? get value => null;

  @override
  Stream<String?> get stream => const Stream<String?>.empty();
}
''';

/// A test of one rule of services_lints, with `package:fiber_services/fiber_services.dart`
/// reduced to `@Service`, `ServiceImpl`, `JobTask`, `@Event`, `EventStream`, `@Log`, `@InfoLog`,
/// `@Analytics`, `@Track` and `@Json`, and `package:clock/clock.dart`,
/// a package that declares the contract `ClockService`. Each file is
/// written in the package under test, `package:test`, from its path in
/// `lib/`.
abstract base class ServicesRuleTest extends AnalysisRuleTest {
  /// The import every snippet of a service starts with.
  static const String import = "import 'package:fiber_services/fiber_services.dart';\n\n";

  /// The source of `ServiceImpl`, which a test of its tools, such as `log`,
  /// gives them.
  String get serviceImpl => _serviceImpl;

  @override
  void setUp() {
    newPackage('fiber_services')
      ..addFile('lib/src/service/service.dart', _service)
      ..addFile('lib/src/service/service_impl.dart', serviceImpl)
      ..addFile('lib/src/log/log_messages.dart', _logMessages)
      ..addFile('lib/src/service/initialize.dart', 'final class Initialize {\n  const Initialize();\n}\n')
      ..addFile('lib/src/jobs/job_task.dart', _jobTask)
      ..addFile('lib/src/events/events.dart', _events)
      ..addFile('lib/src/preferences/preference.dart', _preference)
      ..addFile('lib/src/analytics/analytics.dart', _analytics)
      ..addFile('lib/src/permissions/permissions.dart', _permissions)
      ..addFile(
        'lib/fiber_services.dart',
        "export 'package:fiber_database/fiber_database.dart';\n"
            "export 'package:fiber_observable/fiber_observable.dart';\n"
            "export 'src/analytics/analytics.dart';\n"
            "export 'src/events/events.dart';\n"
            "export 'src/jobs/job_task.dart';\n"
            "export 'src/preferences/preference.dart';\n"
            "export 'src/log/log_messages.dart';\n"
            "export 'src/permissions/permissions.dart';\n"
            "export 'src/service/initialize.dart';\n"
            "export 'src/service/service.dart';\n"
            "export 'src/service/service_impl.dart';\n",
      );
    newPackage('fiber_log').addFile('lib/fiber_log.dart', _fiberLog);
    newPackage('fiber_observable').addFile('lib/fiber_observable.dart', _observable);
    newPackage('fiber_database').addFile(
      'lib/fiber_database.dart',
      'final class Table {\n  final String? name;\n\n  final String? renamedFrom;\n\n'
          '  const Table({this.name, this.renamedFrom});\n}\n\n'
          'final class DatabaseView {\n  final String name;\n\n  final String query;\n\n'
          '  const DatabaseView({required this.name, required this.query});\n}\n\n'
          'final class ColumnName {\n  final String name;\n\n  const ColumnName(this.name);\n}\n\n'
          'final class RenamedFrom {\n  final String name;\n\n  const RenamedFrom(this.name);\n}\n',
    );
    newPackage('clock').addFile('lib/clock.dart', 'abstract interface class ClockService {\n  DateTime now();\n}\n');
    super.setUp();
  }

  /// Writes [code] at `lib/[file]`, without checking it.
  void write({required String file, required String code}) => newFile('$testPackageLibPath/$file', code);

  /// Writes [code] at `lib/[file]`, then resolves it.
  Future<ResolvedUnitResult> resolve({required String file, required String code}) =>
      resolveFile(newFile('$testPackageLibPath/$file', code).path);

  /// Asserts the diagnostics of [code], written in `lib/[file]`, on the
  /// first occurrence of each of [at].
  ///
  /// A `^` in a snippet of [at] starts the diagnostic inside it, and a
  /// second `^` ends it: `'final TaskService ^tasks^;'` expects it on the
  /// `tasks` of the first `final TaskService tasks;`.
  Future<void> assertInFile({required String file, required String code, List<String> at = const <String>[]}) {
    final written = newFile('$testPackageLibPath/$file', code);
    return assertDiagnosticsInFile(written.path, <ExpectedDiagnostic>[
      for (final snippet in at) _inside(code: code, snippet: snippet),
    ]);
  }

  ExpectedDiagnostic _inside({required String code, required String snippet}) {
    final start = snippet.indexOf('^');
    final text = snippet.replaceAll('^', '');
    final offset = code.indexOf(text);
    if (start < 0) return lint(offset, text.length);
    final end = snippet.indexOf('^', start + 1) - 1;
    return lint(offset + start, end - start);
  }
}
