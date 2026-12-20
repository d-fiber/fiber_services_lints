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

import 'package:fiber_services_lints/src/fixes/shape/inline_service_helper.dart';
import 'package:fiber_services_lints/src/rules/shape/service_helper_inline.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceHelperInlineTest);
  });
}

@reflectiveTest
final class ServiceHelperInlineTest extends ServicesRuleTest {
  static const String _file = 'src/drafts/draft_service.dart';

  static const String _top = '''
final class DraftId {
  final int value;

  const DraftId(this.value);
}

final class Draft {
  final DraftId id;
  final String text;
  final DateTime updatedAt;

  const Draft({required this.id, required this.text, required this.updatedAt});
}

final class DraftList {
  const DraftList();

  int indexWhere(bool Function(Draft draft) test) => -1;
}

final class Drafts {
  DraftList get value => const DraftList();

  Draft removeAt(int index) => Draft(id: DraftId(index), text: '', updatedAt: DateTime(0));

  void insert({required int index, required Draft item}) {}
}

final class Counter {
  int value = 0;
}

abstract interface class DraftService {
  Draft start(String text);

  void edit({required DraftId id, required String text});

  void discard(DraftId id);
}

''';

  static const String _members = '''
  final ClockService _clock;

  DraftServiceImpl(this._clock);

  final Drafts _drafts = Drafts();
  final Counter _lastId = Counter();

  @override
  Draft start(String text) {
    final draft = createDraft(text);
    logCreated(draft);
    return draft;
  }

  @override
  void edit({required DraftId id, required String text}) {
    final index = indexOf(id);
    if (index == -1) return;
    moveEditedFirst(index: index, text: text);
  }

  @override
  void discard(DraftId id) {
    final index = indexOf(id);
    if (index == -1) return;
    removeAt(index);
    logDiscarded(id);
  }
''';

  static const String _helpers = '''
  Draft createDraft(String text) {
    _lastId.value++;
    final draft = Draft(id: DraftId(_lastId.value), text: text, updatedAt: _clock.now());
    _drafts.insert(index: 0, item: draft);
    return draft;
  }

  void logCreated(Draft draft) => log.draft.created(id: draft.id);

  int indexOf(DraftId id) => _drafts.value.indexWhere((draft) => draft.id == id);

  void moveEditedFirst({required int index, required String text}) {
    final draft = _drafts.removeAt(index);
    _drafts.insert(
      index: 0,
      item: Draft(id: draft.id, text: text, updatedAt: _clock.now()),
    );
  }

  void removeAt(int index) => _drafts.removeAt(index);

  void logDiscarded(DraftId id) => log.draft.discarded(id: id);
''';

  @override
  String get serviceImpl => '''
import 'dart:async';

final class DraftLogs {
  const DraftLogs();

  void created({required Object id}) {}

  void discarded({required Object id}) {}
}

final class LogWriter {
  const LogWriter();

  DraftLogs get draft => const DraftLogs();
}

abstract base class ServiceImpl {
  const ServiceImpl();

  FutureOr<void> init() {}

  LogWriter get log => const LogWriter();
}
''';

  @override
  void setUp() {
    rule = ServiceHelperInline();
    super.setUp();
  }

  static String _fileOf({String members = _members, String helpers = _helpers}) =>
      "${ServicesRuleTest.import}import 'package:clock/clock.dart';\n\n$_top"
      '@Service()\n'
      'final class DraftServiceImpl extends ServiceImpl implements DraftService {\n'
      '$members'
      '}\n'
      '\n'
      'extension on DraftServiceImpl {\n'
      '$helpers'
      '}\n';

  Future<void> test_draftService() async {
    // Assert
    await assertInFile(
      file: _file,
      code: _fileOf(),
      at: <String>['void ^logCreated^(', 'void ^removeAt^(', 'void ^logDiscarded^('],
    );
  }

  Future<void> test_helperCalledTwice() async {
    // Arrange
    final members = _members.replaceFirst('    logDiscarded(id);\n', '    logDiscarded(id);\n    logDiscarded(id);\n');

    // Assert
    await assertInFile(
      file: _file,
      code: _fileOf(members: members),
      at: <String>['void ^logCreated^(', 'void ^removeAt^('],
    );
  }

  Future<void> test_argumentsThatDoWork() async {
    // Arrange
    final members = _members
        .replaceFirst('removeAt(index);', 'removeAt(index + 1);')
        .replaceFirst('logDiscarded(id);', 'logDiscarded(index == 0 ? id : id);');

    // Assert
    await assertInFile(
      file: _file,
      code: _fileOf(members: members),
      at: <String>['void ^logCreated^('],
    );
  }

  Future<void> test_helperReadingAField() async {
    // Arrange
    final helpers = _helpers.replaceFirst('log.draft.created(id: draft.id)', 'log.draft.created(id: _lastId.value)');

    // Assert
    await assertInFile(
      file: _file,
      code: _fileOf(helpers: helpers),
      at: <String>['void ^removeAt^(', 'void ^logDiscarded^('],
    );
  }

  Future<void> test_fixesConverge() async {
    // Arrange
    var code = _fileOf();

    // Act
    for (var pass = 0; pass < 3; pass++) {
      final unit = await resolve(file: _file, code: code);
      code = await FixRunner(unit).fix(InlineServiceHelper.new);
    }

    // Assert
    await assertInFile(file: _file, code: code);
    expect(
      code,
      contains('    final draft = createDraft(text);\n    log.draft.created(id: draft.id);\n    return draft;'),
    );
    expect(
      code,
      contains('    if (index == -1) return;\n    _drafts.removeAt(index);\n    log.draft.discarded(id: id);\n  }'),
    );
    expect(code, isNot(contains('void removeAt(int index)')));
    expect(code, isNot(contains('logDiscarded')));
    expect(code, isNot(contains('logCreated')));
    expect(code, contains('  int indexOf(DraftId id) =>'));
  }

  Future<void> test_fixDeletesTheExtensionOfItsOnlyHelper() async {
    // Arrange
    const members = '''
  final ClockService _clock;

  DraftServiceImpl(this._clock);

  final Drafts _drafts = Drafts();

  @override
  Draft start(String text) => throw UnimplementedError();

  @override
  void edit({required DraftId id, required String text}) {}

  @override
  void discard(DraftId id) {
    removeAt(0);
  }
''';
    final unit = await resolve(
      file: _file,
      code: _fileOf(members: members, helpers: '  void removeAt(int index) => _drafts.removeAt(index);\n'),
    );

    // Act
    final fixed = await FixRunner(unit).fix(InlineServiceHelper.new);

    // Assert
    expect(fixed, contains('    _drafts.removeAt(0);\n'));
    expect(fixed, endsWith('  }\n}\n'));
    expect(fixed, isNot(contains('extension on')));
  }
}
