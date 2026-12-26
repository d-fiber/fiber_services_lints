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

import 'package:fiber_services_lints/src/fixes/streams/cancel_before_resubscribe.dart';
import 'package:fiber_services_lints/src/rules/streams/service_stream_resubscribe.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/event_service_file.dart';
import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';
import '../../../support/stream_service_file.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(ServiceStreamResubscribeTest));

@reflectiveTest
final class ServiceStreamResubscribeTest extends ServicesRuleTest {
  static const String _members =
      '  StreamSubscription<bool>? _networkSub;\n'
      '  StreamSubscription<bool>? _userSub;\n';

  @override
  void setUp() {
    rule = ServiceStreamResubscribe();
    super.setUp();
  }

  /// The extension whose nested subscription is written after [above].
  static String _extensionOf(String above) =>
      '  void listenToNetwork() => _networkSub = _network.stream.listen((isOnline) {\n'
      '$above'
      '    _userSub = _user.stream.listen(print);\n'
      '  });\n';

  Future<void> test_cancelledThenReset() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension: _extensionOf('    _userSub?.cancel();\n    _userSub = null;\n'),
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code);
  }

  Future<void> test_notCancelled() async {
    // Arrange
    final code = StreamServiceFile.of(members: _members, extension: _extensionOf(''));

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code, at: <String>['_user.stream.^listen^']);
  }

  Future<void> test_resetOfAnotherField() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension: _extensionOf('    _networkSub?.cancel();\n    _networkSub = null;\n'),
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code, at: <String>['_user.stream.^listen^']);
  }

  Future<void> test_notNested() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension: '  void listenToUser() => _userSub = _user.stream.listen(print);\n',
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code);
  }

  Future<void> test_fixWritesTheTwoStatements() async {
    // Arrange
    final code = StreamServiceFile.of(members: _members, extension: _extensionOf(''));
    final unit = await resolve(file: StreamServiceFile.path, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(CancelBeforeResubscribe.new);

    // Assert
    expect(
      fixed,
      StreamServiceFile.of(
        members: _members,
        extension: _extensionOf('    _userSub?.cancel();\n    _userSub = null;\n'),
      ),
    );
  }

  Future<void> test_fixTurnsAnArrowHandlerIntoABlock() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension:
          '  void listenToNetwork() =>\n'
          '      _networkSub = _network.stream.listen((isOnline) => _userSub = _user.stream.listen(print));\n',
    );
    final unit = await resolve(file: StreamServiceFile.path, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(CancelBeforeResubscribe.new);

    // Assert
    expect(
      fixed,
      contains(
        'listen((isOnline) {\n'
        '        _userSub?.cancel();\n'
        '        _userSub = null;\n'
        '        _userSub = _user.stream.listen(print);\n'
        '      });\n',
      ),
    );
  }

  Future<void> test_cancelledAboveAGuard() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension: _extensionOf('    _userSub?.cancel();\n    _userSub = null;\n    if (!isOnline) return;\n'),
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code);
  }

  Future<void> test_eventListenThatRunsAgainIsLeftToTheEventRule() async {
    // Arrange
    EventServiceFile.writeGenerated(this);
    write(file: EventServiceFile.path, code: EventServiceFile.emitter());
    final code =
        "import 'dart:async';\n\n"
        '${EventServiceFile.listener(members: '  final ObservableBoolean _network = ObservableBoolean();\n'
            '\n'
            '  @override\n'
            '  Future<void> initialize() async => _network.stream.listen(onNetwork);\n'
            '\n'
            '  StreamSubscription<PaymentSucceeded>? _paymentSucceededSub;\n', extension: '  void onNetwork(bool isOnline) => listenToPaymentSucceeded();\n'
            '\n'
            '  void listenToPaymentSucceeded() =>\n'
            '      _paymentSucceededSub = events.payments.paymentSucceeded.listen(print);\n')}';

    // Assert
    await assertInFile(file: EventServiceFile.listenerPath, code: code);
  }
}
