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

import 'package:fiber_services_lints/src/fixes/streams/move_cancel_into_listen_to.dart';
import 'package:fiber_services_lints/src/rules/streams/service_stream_resubscribe.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';
import '../../../support/stream_service_file.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ServiceStreamResubscribeListenToTest);
  });
}

/// The `listenTo` methods that can run again, and the ones that run once.
@reflectiveTest
final class ServiceStreamResubscribeListenToTest extends ServicesRuleTest {
  static const String _members =
      '  @override\n'
      '  Future<void> init() async => listenToNetwork();\n'
      '\n'
      '  StreamSubscription<bool>? _networkSub;\n'
      '  StreamSubscription<bool>? _userSub;\n';

  static const String _listenToNetwork =
      '  void listenToNetwork() => _networkSub = _network.stream.listen(onNetwork);\n'
      '\n';

  static const String _cancel = '    _userSub?.cancel();\n    _userSub = null;\n';

  static const String _arrow = '  void listenToUser() => _userSub = _user.stream.listen(print);\n';

  static const String _block =
      '  void listenToUser() {\n'
      '$_cancel'
      '\n'
      '    _userSub = _user.stream.listen(print);\n'
      '  }\n';

  @override
  void setUp() {
    rule = ServiceStreamResubscribe();
    super.setUp();
  }

  static String _file({required String handler, required String listenToUser}) => StreamServiceFile.of(
    _members,
    extension: '$_listenToNetwork  void onNetwork(bool isOnline) {\n$handler  }\n\n$listenToUser',
  );

  static String _handler({required bool isCancelling}) =>
      '${isCancelling ? _cancel : ''}    if (!isOnline) return;\n    listenToUser();\n';

  Future<void> test_calledAgainAndCancelling() async {
    // Arrange
    final code = _file(handler: _handler(isCancelling: false), listenToUser: _block);

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code);
  }

  Future<void> test_calledAgainWithoutCancel() async {
    // Arrange
    final code = _file(handler: _handler(isCancelling: false), listenToUser: _arrow);

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code, at: <String>['_user.stream.^listen^']);
  }

  Future<void> test_cancelledByTheCaller() async {
    // Arrange
    final code = _file(handler: _handler(isCancelling: true), listenToUser: _arrow);

    // Assert
    await assertInFile(
      file: StreamServiceFile.path,
      code: code,
      at: <String>['    ^_userSub?.cancel();^\n    _userSub = null;\n    if', '_user.stream.^listen^'],
    );
  }

  Future<void> test_calledOnceFromInit() async {
    // Assert
    await assertInFile(
      file: StreamServiceFile.path,
      code: StreamServiceFile.of(_members, extension: _listenToNetwork.replaceFirst('onNetwork', 'print')),
    );
  }

  Future<void> test_calledOnceFromInitWithACancel() async {
    // Arrange
    final code = StreamServiceFile.of(
      _members,
      extension:
          '  void listenToNetwork() {\n'
          '    _networkSub?.cancel();\n'
          '    _networkSub = null;\n'
          '\n'
          '    _networkSub = _network.stream.listen(print);\n'
          '  }\n',
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code, at: <String>['_networkSub?.cancel();']);
  }

  Future<void> test_messageOfAMissingCancel() async {
    // Arrange
    final unit = await resolve(
      file: StreamServiceFile.path,
      code: _file(handler: _handler(isCancelling: false), listenToUser: _arrow),
    );

    // Act
    final message = unit.diagnostics
        .singleWhere((diagnostic) => diagnostic.diagnosticCode == ServiceStreamResubscribe.code)
        .message;

    // Assert
    expect(
      message,
      "'listenToUser' can run again while '_userSub' is subscribed: it first cancels the previous subscription.",
    );
  }

  Future<void> test_fixWritesTheCancelInTheListenTo() async {
    // Arrange
    final unit = await resolve(
      file: StreamServiceFile.path,
      code: _file(handler: _handler(isCancelling: false), listenToUser: _arrow),
    );

    // Act
    final fixed = await FixRunner(unit).fix(MoveCancelIntoListenTo.new);

    // Assert
    expect(fixed, _file(handler: _handler(isCancelling: false), listenToUser: _block));
  }

  Future<void> test_fixMovesTheCancelOfTheCaller() async {
    // Arrange
    final unit = await resolve(
      file: StreamServiceFile.path,
      code: _file(handler: _handler(isCancelling: true), listenToUser: _arrow),
    );

    // Act
    final fixed = await FixRunner(unit).fix(MoveCancelIntoListenTo.new);

    // Assert
    expect(fixed, _file(handler: _handler(isCancelling: false), listenToUser: _block));
  }

  Future<void> test_fixRemovesTheCancelOfAMethodThatRunsOnce() async {
    // Arrange
    final code = StreamServiceFile.of(
      _members,
      extension:
          '  void listenToNetwork() {\n'
          '    _networkSub?.cancel();\n'
          '    _networkSub = null;\n'
          '\n'
          '    _networkSub = _network.stream.listen(print);\n'
          '  }\n',
    );
    final unit = await resolve(file: StreamServiceFile.path, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(MoveCancelIntoListenTo.new);

    // Assert
    expect(
      fixed,
      StreamServiceFile.of(
        _members,
        extension: '  void listenToNetwork() => _networkSub = _network.stream.listen(print);\n',
      ),
    );
  }
}
