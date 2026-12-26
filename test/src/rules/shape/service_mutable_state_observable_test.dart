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

import 'package:fiber_services_lints/src/rules/shape/service_mutable_state_observable.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/services_rule_test_base.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(ServiceMutableStateObservableTest));

@reflectiveTest
final class ServiceMutableStateObservableTest extends ServicesRuleTest {
  static const String _file = 'src/polls/poll_service.dart';

  @override
  void setUp() {
    rule = ServiceMutableStateObservable();
    super.setUp();
  }

  static String _fileOf({required String members, String extension = ''}) =>
      '${ServicesRuleTest.import}'
      'final class Connection {\n'
      '  void close() {}\n'
      '}\n'
      '\n'
      'abstract interface class PollService {}\n'
      '\n'
      '@Service()\n'
      'final class PollServiceImpl extends ServiceImpl implements PollService {\n'
      '$members'
      '}\n'
      '\n'
      'extension on PollServiceImpl {\n'
      '$extension'
      '}\n';

  Future<void> test_fieldSetAgain() async {
    // Arrange
    final code = _fileOf(members: '  DateTime? _fetchedAt;\n');

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^_fetchedAt^']);
  }

  Future<void> test_collectionChangedInPlace() async {
    // Arrange
    final code = _fileOf(
      members: '  final Set<int> _votedPollIds = <int>{};\n',
      extension: '  void markVoted(int pollId) => _votedPollIds.add(pollId);\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^_votedPollIds^']);
  }

  Future<void> test_mapWrittenByIndex() async {
    // Arrange
    final code = _fileOf(
      members: '  final Map<int, int> _images = <int, int>{};\n',
      extension: '  void keep(int url, int size) => _images[url] = size;\n',
    );

    // Assert
    await assertInFile(file: _file, code: code, at: <String>['^_images^']);
  }

  Future<void> test_collectionOnlyRead() async {
    // Arrange
    final code = _fileOf(
      members: '  final List<int> _seeds = <int>[1, 2];\n',
      extension: '  int readFirst() => _seeds.first;\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_allowedFields() async {
    // Arrange
    final code = _fileOf(
      members:
          '  final ObservableBoolean _isBusy = ObservableBoolean();\n'
          '  Timer? _timer;\n'
          '  Connection? _connection;\n'
          '  StreamSubscription<int>? _countSub;\n',
    ).replaceFirst(ServicesRuleTest.import, "import 'dart:async';\n\n${ServicesRuleTest.import}");

    // Assert
    await assertInFile(file: _file, code: code);
  }

  Future<void> test_dependency() async {
    // Arrange
    final code = _fileOf(
      members: '  final List<int> _ids;\n\n  PollServiceImpl(this._ids);\n\n  void add() => _ids.add(1);\n',
    );

    // Assert
    await assertInFile(file: _file, code: code);
  }
}
