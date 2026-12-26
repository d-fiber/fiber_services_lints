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

import 'package:fiber_services_lints/src/fixes/streams/drop_subscription_field.dart';
import 'package:fiber_services_lints/src/fixes/streams/fix_subscription_field.dart';
import 'package:fiber_services_lints/src/fixes/streams/keep_subscription_in_field.dart';
import 'package:fiber_services_lints/src/rules/streams/service_stream_subscription_field.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/event_service_file.dart';
import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';
import '../../../support/stream_service_file.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(ServiceStreamSubscriptionFieldTest));

@reflectiveTest
final class ServiceStreamSubscriptionFieldTest extends ServicesRuleTest {
  static const String _hooks =
      '  @override\n'
      '  Future<void> initialize() async => listenToNetwork();\n';

  /// `listenToNetwork`, called once from `initialize()`, whose handler calls
  /// `listenToUser`, which runs again on each value.
  static String _again({required String user, String fields = ''}) => StreamServiceFile.of(
    members: '$_hooks$fields',
    extension:
        '  void listenToNetwork() => _network.stream.listen(onNetwork);\n'
        '\n'
        '  void onNetwork(bool isOnline) => listenToUser();\n'
        '\n'
        '$user',
  );

  @override
  void setUp() {
    rule = ServiceStreamSubscriptionField();
    super.setUp();
  }

  Future<void> test_runsOnceInNoField() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _hooks,
      extension: '  void listenToNetwork() => _network.stream.listen(print);\n',
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code);
  }

  Future<void> test_runsOnceInAField() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: '$_hooks\n  StreamSubscription<bool>? _networkSub;\n',
      extension: '  void listenToNetwork() => _networkSub = _network.stream.listen(print);\n',
    );

    // Assert
    await assertInFile(
      file: StreamServiceFile.path,
      code: code,
      at: <String>['StreamSubscription<bool>? ^_networkSub^;'],
    );
  }

  Future<void> test_runsOnceFromInitializeInAField() async {
    // Arrange
    final code = StreamServiceFile.of(
      members:
          '  @override\n'
          '  Future<void> initialize() async {\n'
          '    _networkSub = _network.stream.listen(print);\n'
          '  }\n'
          '\n'
          '  StreamSubscription<bool>? _networkSub;\n',
    );

    // Assert
    await assertInFile(
      file: StreamServiceFile.path,
      code: code,
      at: <String>['StreamSubscription<bool>? ^_networkSub^;'],
    );
  }

  Future<void> test_runsAgainInAField() async {
    // Arrange
    final code = _again(
      user: '  void listenToUser() => _userSub = _user.stream.listen(print);\n',
      fields: '\n  StreamSubscription<bool>? _userSub;\n',
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code);
  }

  Future<void> test_runsAgainInNoField() async {
    // Arrange
    final code = _again(user: '  void listenToUser() => _user.stream.listen(print);\n');

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code, at: <String>['_user.stream.^listen^']);
  }

  Future<void> test_overrideRunsAgain() async {
    // Arrange
    final code = StreamServiceFile.of(members: '  void watch() => _user.stream.listen(print);\n');

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code, at: <String>['_user.stream.^listen^']);
  }

  Future<void> test_runsAgainBadlyNamedLateAndAbove() async {
    // Arrange
    final code = _again(
      user: '  void listenToUser() => _userChanges = _user.stream.listen(print);\n',
      fields: '\n  late StreamSubscription<bool> _userChanges;\n\n  int get count => 0;\n',
    );

    // Assert
    await assertInFile(
      file: StreamServiceFile.path,
      code: code,
      at: <String>['StreamSubscription<bool> ^_userChanges^;'],
    );
  }

  Future<void> test_messagesNameTheCode() async {
    // Arrange
    final once = await resolve(
      file: StreamServiceFile.path,
      code: StreamServiceFile.of(
        members: '$_hooks\n  StreamSubscription<bool>? _networkSub;\n',
        extension: '  void listenToNetwork() => _networkSub = _network.stream.listen(print);\n',
      ),
    );
    final again = await resolve(
      file: 'src/sync/other.dart',
      code: _again(user: '  void listenToUser() => _user.stream.listen(print);\n'),
    );

    // Act
    final onceDiagnostic = once.diagnostics
        .where((diagnostic) => diagnostic.diagnosticCode.lowerCaseName == 'service_stream_subscription_field')
        .single;
    final againDiagnostic = again.diagnostics
        .where((diagnostic) => diagnostic.diagnosticCode.lowerCaseName == 'service_stream_subscription_field')
        .single;

    // Assert
    expect(
      onceDiagnostic.message,
      "'_networkSub' keeps the subscription of 'listenToNetwork', which runs once: a subscription that runs once is "
      'never cancelled, so it is kept in no field.',
    );
    expect(onceDiagnostic.correctionMessage, "Remove '_networkSub' and its assignment.");
    expect(
      againDiagnostic.message,
      "The subscription of 'listenToUser' can run again and is kept in no field: a subscription that can run again "
      'is kept in a field, to cancel it before it subscribes again.',
    );
    expect(
      againDiagnostic.correctionMessage,
      "Declare 'StreamSubscription<T>? _userSub;' at the bottom of 'SyncServiceImpl', and write the subscription to "
      'it.',
    );
  }

  Future<void> test_fixDropsTheFieldOfASubscriptionThatRunsOnce() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: '$_hooks\n  StreamSubscription<bool>? _networkSub;\n',
      extension: '  void listenToNetwork() => _networkSub = _network.stream.listen(print);\n',
    );
    final unit = await resolve(file: StreamServiceFile.path, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(DropSubscriptionField.new);

    // Assert
    expect(
      fixed,
      StreamServiceFile.of(members: _hooks, extension: '  void listenToNetwork() => _network.stream.listen(print);\n'),
    );
  }

  Future<void> test_fixLeavesAFieldReadElsewhere() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: '$_hooks\n  StreamSubscription<bool>? _networkSub;\n',
      extension:
          '  void listenToNetwork() => _networkSub = _network.stream.listen(print);\n'
          '\n'
          '  void cancelNetwork() => _networkSub?.cancel();\n',
    );
    final unit = await resolve(file: StreamServiceFile.path, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(DropSubscriptionField.new);

    // Assert
    expect(fixed, code);
  }

  Future<void> test_fixKeepsASubscriptionThatRunsAgain() async {
    // Arrange
    final code = _again(user: '  void listenToUser() => _user.stream.listen(print);\n');
    final unit = await resolve(file: StreamServiceFile.path, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(KeepSubscriptionInField.new);

    // Assert
    expect(
      fixed,
      _again(
        user: '  void listenToUser() => _userSub = _user.stream.listen(print);\n',
        fields: '\n  StreamSubscription<bool>? _userSub;\n',
      ),
    );
  }

  Future<void> test_fixRenamesMakesNullableAndMovesDown() async {
    // Arrange
    final code = _again(
      user: '  void listenToUser() => _userChanges = _user.stream.listen(print);\n',
      fields: '\n  late StreamSubscription<bool> _userChanges;\n\n  int get count => 0;\n',
    );
    final unit = await resolve(file: StreamServiceFile.path, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(FixSubscriptionField.new);

    // Assert
    expect(
      fixed,
      _again(
        user: '  void listenToUser() => _userSub = _user.stream.listen(print);\n',
        fields: '\n  int get count => 0;\n\n  StreamSubscription<bool>? _userSub;\n',
      ),
    );
  }

  Future<void> test_fixReadsTheFieldWithQuestionMarks() async {
    // Arrange
    final code = _again(
      user:
          '  void listenToUser() => _userSub = _user.stream.listen(print);\n'
          '\n'
          '  Future<void> cancelUser() => _userSub.cancel();\n',
      fields: '\n  late StreamSubscription<bool> _userSub;\n\n  int get count => 0;\n',
    );
    final unit = await resolve(file: StreamServiceFile.path, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(FixSubscriptionField.new);

    // Assert
    expect(fixed, contains('  Future<void> cancelUser() async => _userSub?.cancel();\n'));
  }

  Future<void> test_eventListenThatRunsAgainIsLeftToTheEventRule() async {
    // Arrange
    EventServiceFile.writeGenerated(this);
    write(file: EventServiceFile.path, code: EventServiceFile.emitter());
    final code = EventServiceFile.listener(
      members: '  @override\n  Future<void> initialize() async => _network.stream.listen(onNetwork);\n\n  final ObservableBoolean _network = ObservableBoolean();\n',
      extension:
          '  void onNetwork(bool isOnline) => listenToPaymentSucceeded();\n'
          '\n'
          '  void listenToPaymentSucceeded() => events.payments.paymentSucceeded.listen(print);\n',
    );

    // Assert
    await assertInFile(file: EventServiceFile.listenerPath, code: code);
  }
}
