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

import 'package:fiber_services_lints/src/fixes/streams/rename_listener.dart';
import 'package:fiber_services_lints/src/rules/streams/service_stream_listener_name.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/event_service_file.dart';
import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';
import '../../../support/stream_service_file.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(ServiceStreamListenerNameTest));

@reflectiveTest
final class ServiceStreamListenerNameTest extends ServicesRuleTest {
  static const String _members =
      '  @override\n'
      '  Future<void> initialize() async => follow();\n'
      '\n'
      '  StreamSubscription<bool>? _networkSub;\n';

  @override
  void setUp() {
    rule = ServiceStreamListenerName();
    super.setUp();
  }

  Future<void> test_namedListenTo() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: '  StreamSubscription<bool>? _networkSub;\n',
      extension: '  void listenToNetwork() => _networkSub = _network.stream.listen(print);\n',
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code);
  }

  Future<void> test_namedOtherwise() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension:
          '  void follow() => _networkSub = _network.stream.listen(print);\n'
          '\n'
          '  void read() => print(_user.value);\n',
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code, at: <String>['void ^follow^()']);
  }

  Future<void> test_nestedSubscriptionBelongsToTheOuterMethod() async {
    // Arrange
    final code = StreamServiceFile.of(
      members:
          '  StreamSubscription<bool>? _networkSub;\n'
          '  StreamSubscription<bool>? _userSub;\n',
      extension:
          '  void listenToNetwork() => _networkSub = _network.stream.listen((isOnline) {\n'
          '    _userSub?.cancel();\n'
          '    _userSub = null;\n'
          '    _userSub = _user.stream.listen(print);\n'
          '  });\n',
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code);
  }

  Future<void> test_fixRenamesTheMethodAndItsCalls() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension: '  void follow() => _networkSub = _network.stream.listen(print);\n',
    );
    final unit = await resolve(file: StreamServiceFile.path, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(RenameListener.new);

    // Assert
    expect(fixed, code.replaceAll('follow()', 'listenToNetwork()'));
  }

  Future<void> test_eventAfterCastNamedAfterTheEvent() async {
    // Arrange
    EventServiceFile.writeGenerated(this);
    write(file: EventServiceFile.path, code: EventServiceFile.emitter());
    final code = EventServiceFile.listener(
      members: '  @override\n  Future<void> initialize() async => listenToPaymentSucceeded();\n',
      extension:
          '  void listenToPaymentSucceeded() => events.payments.paymentSucceeded\n'
          '      .cast<PaymentSucceeded>()\n'
          '      .listen(print);\n',
    );

    // Assert
    await assertInFile(file: EventServiceFile.listenerPath, code: code);
  }

  Future<void> test_fixNamesAnEventAfterCastAfterTheEvent() async {
    // Arrange
    EventServiceFile.writeGenerated(this);
    write(file: EventServiceFile.path, code: EventServiceFile.emitter());
    final code = EventServiceFile.listener(
      members: '  @override\n  Future<void> initialize() async => follow();\n',
      extension: '  void follow() => events.payments.paymentSucceeded.cast<PaymentSucceeded>().listen(print);\n',
    );
    final unit = await resolve(file: EventServiceFile.listenerPath, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(RenameListener.new);

    // Assert
    expect(fixed, code.replaceAll('follow()', 'listenToPaymentSucceeded()'));
  }
}
