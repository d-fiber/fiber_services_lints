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

import 'package:fiber_services_lints/src/fixes/streams/fix_subscription_field.dart';
import 'package:fiber_services_lints/src/rules/streams/service_stream_subscription_field.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';
import '../../../support/stream_service_file.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceStreamSubscriptionFieldTest);
  });
}

@reflectiveTest
final class ServiceStreamSubscriptionFieldTest extends ServicesRuleTest {
  static const String _hooks =
      '  @override\n'
      '  Future<void> init() async => listenToNetwork();\n'
      '\n'
      '  @override\n'
      '  Future<void> dispose() async => _networkSub?.cancel();\n';

  @override
  void setUp() {
    rule = ServiceStreamSubscriptionField();
    super.setUp();
  }

  Future<void> test_privateNullableAndLast() async {
    // Arrange
    final code = StreamServiceFile.of(
      '$_hooks\n  StreamSubscription<bool>? _networkSub;\n',
      extension: '  void listenToNetwork() => _networkSub = _network.stream.listen(print);\n',
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code);
  }

  Future<void> test_keptNowhere() async {
    // Arrange
    final code = StreamServiceFile.of(
      '$_hooks\n  StreamSubscription<bool>? _networkSub;\n',
      extension:
          '  void listenToNetwork() => _networkSub = _network.stream.listen(print);\n'
          '\n'
          '  void listenToUser() => _user.stream.listen(print);\n',
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code, at: <String>['_user.stream.^listen^']);
  }

  Future<void> test_badlyNamedLateAndAbove() async {
    // Arrange
    final code = StreamServiceFile.of(
      '  late StreamSubscription<bool> _networkChanges;\n\n${_hooks.replaceAll('_networkSub?', '_networkChanges')}',
      extension: '  void listenToNetwork() => _networkChanges = _network.stream.listen(print);\n',
    );

    // Assert
    await assertInFile(
      file: StreamServiceFile.path,
      code: code,
      at: <String>['StreamSubscription<bool> ^_networkChanges^;'],
    );
  }

  Future<void> test_fixRenamesMakesNullableAndMovesDown() async {
    // Arrange
    final code = StreamServiceFile.of(
      '  late StreamSubscription<bool> _networkChanges;\n\n${_hooks.replaceAll('_networkSub', '_networkChanges')}',
      extension: '  void listenToNetwork() => _networkChanges = _network.stream.listen(print);\n',
    );
    final unit = await resolve(file: StreamServiceFile.path, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(FixSubscriptionField.new);

    // Assert
    expect(
      fixed,
      StreamServiceFile.of(
        '$_hooks\n  StreamSubscription<bool>? _networkSub;\n',
        extension: '  void listenToNetwork() => _networkSub = _network.stream.listen(print);\n',
      ),
    );
  }

  Future<void> test_fixReadsTheFieldWithQuestionMarks() async {
    // Arrange
    final code = StreamServiceFile.of(
      '  late StreamSubscription<bool> _networkSub;\n\n$_hooks',
      extension:
          '  void listenToNetwork() => _networkSub = _network.stream.listen(print);\n'
          '\n'
          '  Future<void> cancelNetwork() => _networkSub.cancel();\n',
    );
    final unit = await resolve(file: StreamServiceFile.path, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(FixSubscriptionField.new);

    // Assert
    expect(fixed, contains('  Future<void> cancelNetwork() async => _networkSub?.cancel();\n'));
  }
}
