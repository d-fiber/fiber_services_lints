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

import 'package:fiber_services_lints/src/fixes/streams/move_out_of_listener.dart';
import 'package:fiber_services_lints/src/rules/streams/service_stream_listener_alone.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';
import '../../../support/stream_service_file.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(ServiceStreamListenerAloneTest));

@reflectiveTest
final class ServiceStreamListenerAloneTest extends ServicesRuleTest {
  static const String _members =
      '  @override\n'
      '  Future<void> initialize() async {\n'
      '    listenToNetwork();\n'
      '    reload();\n'
      '  }\n'
      '\n'
      '  StreamSubscription<bool>? _networkSub;\n'
      '  StreamSubscription<bool>? _userSub;\n';

  @override
  void setUp() {
    rule = ServiceStreamListenerAlone();
    super.setUp();
  }

  Future<void> test_subscriptionAlone() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension:
          '  void listenToNetwork() => _networkSub = _network.stream.listen(print);\n'
          '\n'
          '  void reload() {}\n',
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code);
  }

  Future<void> test_otherStatementsAndSecondSubscription() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension:
          '  void listenToNetwork() {\n'
          '    _networkSub = _network.stream.listen(print);\n'
          '    print(_user.value);\n'
          '    _userSub = _user.stream.listen(print);\n'
          '  }\n'
          '\n'
          '  void reload() {}\n',
    );

    // Assert
    await assertInFile(
      file: StreamServiceFile.path,
      code: code,
      at: <String>['^print(_user.value);^', '^_userSub = _user.stream.listen(print);^'],
    );
  }

  Future<void> test_subscriptionInAnIf() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension:
          '  void listenToNetwork() {\n'
          '    if (_user.value) _networkSub = _network.stream.listen(print);\n'
          '  }\n'
          '\n'
          '  void reload() {}\n',
    );

    // Assert
    await assertInFile(
      file: StreamServiceFile.path,
      code: code,
      at: <String>['^if (_user.value) _networkSub = _network.stream.listen(print);^'],
    );
  }

  Future<void> test_fixMovesTheOtherStatementsAfterTheCall() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension:
          '  void listenToNetwork() {\n'
          '    _networkSub = _network.stream.listen(print);\n'
          '    _user.value = true;\n'
          '  }\n'
          '\n'
          '  void reload() {}\n',
    );
    final unit = await resolve(file: StreamServiceFile.path, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(MoveOutOfListener.new);

    // Assert
    expect(
      fixed,
      StreamServiceFile.of(
        members: _members.replaceFirst('    listenToNetwork();\n', '    listenToNetwork();\n    setUser();\n'),
        extension:
            '  void listenToNetwork() {\n'
            '    _networkSub = _network.stream.listen(print);\n'
            '  }\n'
            '\n'
            '  void reload() {}\n'
            '\n'
            '  void setUser() => _user.value = true;\n',
      ),
    );
  }

  Future<void> test_fixMovesTheStatementsBeforeTheSubscriptionBeforeTheCall() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension:
          '  void listenToNetwork() {\n'
          '    _user.value = false;\n'
          '    _networkSub = _network.stream.listen(print);\n'
          '  }\n'
          '\n'
          '  void reload() {}\n',
    );
    final unit = await resolve(file: StreamServiceFile.path, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(MoveOutOfListener.new);

    // Assert
    expect(
      fixed,
      StreamServiceFile.of(
        members: _members.replaceFirst('    listenToNetwork();\n', '    setUser();\n    listenToNetwork();\n'),
        extension:
            '  void listenToNetwork() {\n'
            '    _networkSub = _network.stream.listen(print);\n'
            '  }\n'
            '\n'
            '  void reload() {}\n'
            '\n'
            '  void setUser() => _user.value = false;\n',
      ),
    );
  }

  Future<void> test_fixMovesASecondSubscriptionToItsOwnMethod() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension:
          '  void listenToNetwork() {\n'
          '    _networkSub = _network.stream.listen(print);\n'
          '    _userSub = _user.stream.listen(print);\n'
          '  }\n'
          '\n'
          '  void reload() {}\n',
    );
    final unit = await resolve(file: StreamServiceFile.path, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(MoveOutOfListener.new);

    // Assert
    expect(
      fixed,
      StreamServiceFile.of(
        members: _members.replaceFirst('    listenToNetwork();\n', '    listenToNetwork();\n    listenToUser();\n'),
        extension:
            '  void listenToNetwork() {\n'
            '    _networkSub = _network.stream.listen(print);\n'
            '  }\n'
            '\n'
            '  void reload() {}\n'
            '\n'
            '  void listenToUser() => _userSub = _user.stream.listen(print);\n',
      ),
    );
  }

  Future<void> test_noFixWhenCalledTwice() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members.replaceFirst('    reload();\n', '    listenToNetwork();\n'),
      extension:
          '  void listenToNetwork() {\n'
          '    _networkSub = _network.stream.listen(print);\n'
          '    print(_user.value);\n'
          '  }\n',
    );
    final unit = await resolve(file: StreamServiceFile.path, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(MoveOutOfListener.new);

    // Assert
    expect(fixed, code);
  }

  Future<void> test_subscriptionThatCancelsThePreviousOne() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension:
          '  void listenToNetwork() {\n'
          '    _networkSub?.cancel();\n'
          '    _networkSub = null;\n'
          '    _networkSub = _network.stream.listen(print);\n'
          '  }\n'
          '\n'
          '  void reload() {}\n',
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code);
  }
}
