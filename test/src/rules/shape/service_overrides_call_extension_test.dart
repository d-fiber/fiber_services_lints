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

import 'package:fiber_services_lints/src/fixes/shape/extract_to_service_extension.dart';
import 'package:fiber_services_lints/src/rules/shape/service_overrides_call_extension.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/event_service_file.dart';
import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(ServiceOverridesCallExtensionTest));

@reflectiveTest
final class ServiceOverridesCallExtensionTest extends ServicesRuleTest {
  static const String _file = 'src/tasks/task_service.dart';
  static const String _top = '''
final PreferenceBoolean _isDoneShown = PreferenceBoolean(key: 'show_done');

const String _key = 'tasks';

enum Kind { open, done }

final class TaskTitleEmptyError extends Error {}

final class Store {
  static Store open() => Store();

  int count() => 0;

  Future<void> close() async {}

  Future<void> keep(String title) async {}
}

abstract interface class TaskService {
  Observable<bool> get isDoneShown;

  Observable<bool> get count;

  int get total;

  Future<void> add(String title);

  Future<void> setDoneShown({required bool isShown});
}

''';
  static const String _contractMembers = '''
  @override
  Observable<bool> get isDoneShown => _isDoneShown.observable();

  @override
  Observable<bool> get count => _count.observable();

''';

  @override
  String get serviceImpl => '''
import 'dart:async';

import '../events/events.dart';

final class LogWriter {
  const LogWriter();

  void info(String message) {}
}

abstract base class ServiceImpl {
  const ServiceImpl();

  Future<void> initialize() async {}

  LogWriter get log => const LogWriter();

  EventsWriter get events => const EventsWriter();
}
''';

  @override
  void setUp() {
    rule = ServiceOverridesCallExtension();
    super.setUp();
  }

  /// The file of [members], the body of `TaskServiceImpl`, and of [below],
  /// what follows the class.
  static String _fileOf({required String members, String below = ''}) =>
      '${ServicesRuleTest.import}$_top'
      '@Service()\n'
      'final class TaskServiceImpl extends ServiceImpl implements TaskService {\n'
      '  final ObservableBoolean _count = ObservableBoolean();\n'
      '  late final Store _store;\n'
      '\n'
      '$members'
      '}\n'
      '$below';

  Future<void> test_overridesThatCallTheExtension() async {
    // Arrange
    final code = _fileOf(
      members: '''
  @override
  Observable<bool> get isDoneShown => _isDoneShown.observable();

  @override
  Observable<bool> get count => _count.observable();

  @override
  int get total => countAll();

  @override
  Future<void> add(String title) async {
    final trimmed = title;
    if (trimmed.isEmpty) {
      throw TaskTitleEmptyError();
    }
    const kind = Kind.open;
    await store(title: trimmed, kind: kind);
    logAdded();
  }

  @override
  Future<void> setDoneShown({required bool isShown}) => saveDoneShown(isShown);

  @override
  Future<void> initialize() async {
    await super.initialize();
    openStore();
  }
''',
      below: '''

extension on TaskServiceImpl {
  int countAll() => _store.count();

  Future<void> store({required String title, required Kind kind}) async {}

  void logAdded() => log.info(_key);

  Future<bool> saveDoneShown(bool isShown) => _isDoneShown.set(isShown);

  void openStore() => _store = Store.open();
}
''',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_workInOverrides() async {
    // Arrange
    final code = _fileOf(
      members: '''
  @override
  Observable<bool> get isDoneShown => _isDoneShown.observable();

  @override
  Observable<bool> get count => _count.observable();

  @override
  int get total => _store.count();

  @override
  Future<void> add(String title) async {
    log.info(_key.toString());
    _count.value = true;
    print(_key);
    throw TaskTitleEmptyError();
  }

  @override
  Future<void> setDoneShown({required bool isShown}) => _isDoneShown.set(isShown);

  @override
  Future<void> initialize() async {
    _store = Store.open();
    _count.stream.listen(print);
  }
''',
    );

    // Assert
    await assertInFile(
      file: _file,
      code: code,
      at: <String>[
        '=> ^_store^.count()',
        '^log^.info',
        '^_count^.value = true',
        '=> ^_isDoneShown^.set',
        '^_store^ = Store.open()',
        '^_count^.stream',
      ],
    );
  }

  Future<void> test_callsThatOnlyPassValuesAreWrittenInPlace() async {
    // Arrange
    final code = _fileOf(
      members:
          '''
$_contractMembers  @override
  int get total => countAll();

  @override
  Future<void> add(String title) async {
    final kept = title;
    await _store.keep(kept);
    log.info(title);
  }

  @override
  Future<void> setDoneShown({required bool isShown}) async {}
''',
      below: '\nextension on TaskServiceImpl {\n  int countAll() => 0;\n}\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_staticCallAndConstructor() async {
    // Arrange
    final code = _fileOf(
      members: '''
  @override
  Observable<bool> get isDoneShown => _isDoneShown.observable();

  @override
  Observable<bool> get count => _count.observable();

  @override
  int get total => Store.open().count();

  @override
  Future<void> add(String title) async {
    final list = List<String>.empty();
    print(list);
  }

  @override
  Future<void> setDoneShown({required bool isShown}) async {}
''',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['=> Store.^open^()', '= ^List<String>.empty^()']);
  }

  Future<void> test_streamOnAParameter() async {
    // Arrange
    final code = _fileOf(
      members: '''
  @override
  Observable<bool> get isDoneShown => _isDoneShown.observable();

  @override
  Observable<bool> get count => _count.observable();

  @override
  int get total => 0;

  @override
  Future<void> add(String title) async {}

  @override
  Future<void> setDoneShown({required bool isShown}) async {}

  void follow(Observable<bool> source) => source.stream.listen(print);
''',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_classThatIsNotAService() async {
    // Arrange
    const code = 'final class Cache {\n  int _count = 0;\n\n  @override\n  String toString() => "\$_count";\n}\n';

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_fixExtractsAStatementAndCreatesTheExtension() async {
    // Arrange
    final code = _fileOf(
      members: '''
  @override
  Observable<bool> get isDoneShown => _isDoneShown.observable();

  @override
  Observable<bool> get count => _count.observable();

  @override
  int get total => countAll();

  @override
  Future<void> add(String title) async {}

  @override
  Future<void> setDoneShown({required bool isShown}) async {}

  @override
  Future<void> initialize() async {
    _store = Store.open();
  }
''',
      below: '\nextension on TaskServiceImpl {\n  int countAll() => 0;\n}\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ExtractToServiceExtension.new);

    // Assert
    expect(fixed, contains('  Future<void> initialize() async {\n    openStore();\n  }\n'));
    expect(fixed, endsWith('  int countAll() => 0;\n\n  void openStore() => _store = Store.open();\n}\n'));
  }

  Future<void> test_fixKeepsTheVariableAndPassesTheParameter() async {
    // Arrange
    final code = _fileOf(
      members:
          '''
$_contractMembers  @override
  int get total => countAll();

  @override
  Future<void> add(String title) async {
    final isDone = _count.value;
    print(isDone);
  }

  @override
  Future<void> setDoneShown({required bool isShown}) => _isDoneShown.set(isShown);
''',
      below: '\nextension on TaskServiceImpl {\n  int countAll() => 0;\n}\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ExtractToServiceExtension.new);

    // Assert
    expect(fixed, contains('    final isDone = readIsDone();\n'));
    expect(fixed, endsWith('  int countAll() => 0;\n\n  bool readIsDone() => _count.value;\n}\n'));
  }

  Future<void> test_fixAnArrowBodyWithAParameter() async {
    // Arrange
    final code = _fileOf(
      members:
          '''
$_contractMembers  @override
  int get total => countAll();

  @override
  Future<void> add(String title) async {}

  @override
  Future<void> setDoneShown({required bool isShown}) => _isDoneShown.set(isShown);
''',
      below: '\nextension on TaskServiceImpl {\n  int countAll() => 0;\n}\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ExtractToServiceExtension.new);

    // Assert
    expect(fixed, contains('Future<void> setDoneShown({required bool isShown}) => saveIsDoneShown(isShown);\n'));
    expect(fixed, endsWith('  Future<bool> saveIsDoneShown(bool isShown) => _isDoneShown.set(isShown);\n}\n'));
  }

  Future<void> test_fixReturnsTheFutureOfAnAsyncArrow() async {
    // Arrange
    final code = _fileOf(
      members:
          '''
$_contractMembers  @override
  int get total => countAll();

  @override
  Future<void> add(String title) async => _store.keep(await _ask(title));

  @override
  Future<void> setDoneShown({required bool isShown}) async {}
''',
      below: '\nextension on TaskServiceImpl {\n  int countAll() => 0;\n}\n\nFuture<String> _ask(String title) async => title;\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ExtractToServiceExtension.new);

    // Assert
    expect(fixed, contains('  Future<void> add(String title) async => '));
    expect(fixed, isNot(contains('async => await ')));
  }

  Future<void> test_fixNamesASubscriptionListenTo() async {
    // Arrange
    final code = _fileOf(
      members:
          '''
$_contractMembers  @override
  int get total => countAll();

  @override
  Future<void> add(String title) async {}

  @override
  Future<void> setDoneShown({required bool isShown}) async {}

  @override
  Future<void> initialize() async {
    _count.stream.listen(print);
  }
''',
      below: '\nextension on TaskServiceImpl {\n  int countAll() => 0;\n}\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ExtractToServiceExtension.new);

    // Assert
    expect(fixed, contains('  Future<void> initialize() async {\n    listenToCount();\n  }\n'));
    expect(fixed, contains('  void listenToCount() => _count.stream.listen(print);\n'));
  }

  Future<void> test_fixLogsWithTheNameOfTheMessage() async {
    // Arrange
    final code = _fileOf(
      members:
          '''
$_contractMembers  @override
  int get total => countAll();

  @override
  Future<void> add(String title) async {
    log.info(title.trim());
  }

  @override
  Future<void> setDoneShown({required bool isShown}) async {}
''',
      below: '\nextension on TaskServiceImpl {\n  int countAll() => 0;\n}\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ExtractToServiceExtension.new);

    // Assert
    expect(fixed, contains('    logInfo(title);\n'));
    expect(fixed, contains('  void logInfo(String title) => log.info(title.trim());\n'));
  }

  Future<void> test_fixAnArrowInitializeThatSubscribes() async {
    // Arrange
    final code = _fileOf(
      members:
          r'''
$_contractMembers  @override
  int get total => countAll();

  @override
  Future<void> add(String title) async {}

  @override
  Future<void> setDoneShown({required bool isShown}) async {}

  @override
  Future<void> initialize() async => _countSub = _count.stream.listen((isCounted) {
    print(isCounted);
    print(_key);
  });

  StreamSubscription<bool>? _countSub;
'''
              .replaceFirst(r'$_contractMembers', _contractMembers),
      below: '\nextension on TaskServiceImpl {\n  int countAll() => 0;\n}\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ExtractToServiceExtension.new);

    // Assert
    expect(fixed, contains('  Future<void> initialize() async => listenToCount();\n'));
    expect(fixed, contains('  void listenToCount() => _countSub = _count.stream.listen((isCounted) {\n'));
  }

  Future<void> test_fixMovesTheValueOfAnIf() async {
    // Arrange
    final code = _fileOf(
      members:
          '''
$_contractMembers  @override
  int get total => countAll();

  @override
  Future<void> add(String title) async {
    var count = 0;
    if (_count.value) count++;
    print(count);
  }

  @override
  Future<void> setDoneShown({required bool isShown}) async {}
''',
      below: '\nextension on TaskServiceImpl {\n  int countAll() => 0;\n}\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ExtractToServiceExtension.new);

    // Assert
    expect(fixed, contains('    if (readCount()) count++;\n'));
    expect(fixed, contains('  bool readCount() => _count.value;\n'));
  }

  Future<void> test_fixPassesTheValueToASetterItReuses() async {
    // Arrange
    final code = _fileOf(
      members:
          '''
$_contractMembers  @override
  int get total => countAll();

  @override
  Future<void> add(String title) async {
    _count.value = title.isEmpty;
  }

  @override
  Future<void> setDoneShown({required bool isShown}) async {}
''',
      below: '\nextension on TaskServiceImpl {\n  int countAll() => 0;\n\n  void setCount(bool count) => _count.value = count;\n}\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ExtractToServiceExtension.new);

    // Assert
    expect(fixed, contains('    setCount(title.isEmpty);\n'));
    expect('void setCount('.allMatches(fixed).length, 1);
  }

  Future<void> test_fixWritesASetterForALiteral() async {
    // Arrange
    final code = _fileOf(
      members:
          '''
$_contractMembers  @override
  int get total => countAll();

  @override
  Future<void> add(String title) async {
    _count.value = false;
  }

  @override
  Future<void> setDoneShown({required bool isShown}) async {}
''',
      below: '\nextension on TaskServiceImpl {\n  int countAll() => 0;\n}\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ExtractToServiceExtension.new);

    // Assert
    expect(fixed, contains('    setCount(false);\n'));
    expect(fixed, contains('  void setCount(bool count) => _count.value = count;\n'));
  }

  Future<void> test_getterOfTheClassIsNamedAsAGetter() async {
    // Arrange
    final code = _fileOf(
      members:
          '''
$_contractMembers  @override
  int get total => countAll();

  @override
  Future<void> add(String title) async {
    print(_doubled);
  }

  @override
  Future<void> setDoneShown({required bool isShown}) async {}

  int get _doubled => 2;
''',
      below: '\nextension on TaskServiceImpl {\n  int countAll() => 0;\n}\n',
    );

    // Act
    await assertInFile(file: _file, code: code, at: <String>['print(^_doubled^)']);

    // Assert
    expect(
      result.diagnostics.map((diagnostic) => diagnostic.message),
      contains(startsWith("'add' uses the getter '_doubled' itself")),
    );
  }

  Future<void> test_fixSetsAPreferenceWithAParameter() async {
    // Arrange
    final code = _fileOf(
      members:
          '''
$_contractMembers  @override
  int get total => countAll();

  @override
  Future<void> add(String title) async {}

  @override
  Future<void> setDoneShown({required bool isShown}) async {
    await _isDoneShown.set(true);
  }
''',
      below: '\nextension on TaskServiceImpl {\n  int countAll() => 0;\n}\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ExtractToServiceExtension.new);

    // Assert
    expect(fixed, contains('    await saveIsDoneShown(true);\n'));
    expect(fixed, contains('  Future<bool> saveIsDoneShown(bool isDoneShown) => _isDoneShown.set(isDoneShown);\n'));
  }

  Future<void> test_fixReusesTheSetterInAnArrowBody() async {
    // Arrange
    final code = _fileOf(
      members:
          '''
$_contractMembers  @override
  int get total => countAll();

  @override
  Future<void> add(String title) => _isDoneShown.set(false);

  @override
  Future<void> setDoneShown({required bool isShown}) async {}
''',
      below:
          '\nextension on TaskServiceImpl {\n  int countAll() => 0;\n\n'
          '  Future<bool> setIsDoneShown(bool isDoneShown) => _isDoneShown.set(isDoneShown);\n}\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ExtractToServiceExtension.new);

    // Assert
    expect(fixed, contains('  Future<void> add(String title) => setIsDoneShown(false);\n'));
    expect(fixed, isNot(contains('saveIsDoneShown')));
  }

  Future<void> test_fixMovesOnlyTheValueGivenToTheExtension() async {
    // Arrange
    final code = _fileOf(
      members:
          '''
$_contractMembers  @override
  int get total => countAll();

  @override
  Future<void> add(String title) async {
    show(_count.value);
  }

  @override
  Future<void> setDoneShown({required bool isShown}) async {}
''',
      below: '\nextension on TaskServiceImpl {\n  int countAll() => 0;\n\n  void show(bool isShown) {}\n}\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ExtractToServiceExtension.new);

    // Assert
    expect(fixed, contains('    show(readCount());\n'));
    expect(fixed, contains('  bool readCount() => _count.value;\n'));
  }

  Future<void> test_fixClearsAPreferenceSetToNull() async {
    // Arrange
    final code = _fileOf(
      members:
          '''
$_contractMembers  @override
  int get total => countAll();

  @override
  Future<void> add(String title) async {
    await _token.set(null);
  }

  @override
  Future<void> setDoneShown({required bool isShown}) async {}
''',
      below:
          "\nfinal PreferenceStringOrNull _token = PreferenceStringOrNull(key: 'token');\n"
          '\nextension on TaskServiceImpl {\n  int countAll() => 0;\n}\n',
    );
    final unit = await resolve(file: _file, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ExtractToServiceExtension.new);

    // Assert
    expect(fixed, contains('    await clearToken();\n'));
    expect(fixed, contains('  Future<bool> clearToken() => _token.set(null);\n'));
  }

  Future<void> test_fixSendsWithTheNameOfTheEvent() async {
    // Arrange
    EventServiceFile.writeGenerated(this);
    final code = EventServiceFile.emitter(
      contract: '  void pay(String orderId);\n',
      members: '  @override\n  void pay(String orderId) {\n    events.payments.paymentSucceeded.send(PaymentSucceeded(orderId: orderId.trim()));\n  }\n',
    );
    final unit = await resolve(file: EventServiceFile.path, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ExtractToServiceExtension.new);

    // Assert
    expect(fixed, contains('    sendPaymentSucceeded(orderId);\n'));
  }
}
