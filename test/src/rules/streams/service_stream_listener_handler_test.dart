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

import 'package:fiber_services_lints/src/fixes/streams/extract_handler.dart';
import 'package:fiber_services_lints/src/fixes/streams/inline_handler.dart';
import 'package:fiber_services_lints/src/rules/streams/service_stream_listener_handler.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../../../support/fix_runner.dart';
import '../../../support/services_rule_test_base.dart';
import '../../../support/stream_service_file.dart';

void main() => defineReflectiveSuite(() => defineReflectiveTests(ServiceStreamListenerHandlerTest));

@reflectiveTest
final class ServiceStreamListenerHandlerTest extends ServicesRuleTest {
  static const String _members =
      '  StreamSubscription<bool>? _networkSub;\n'
      '  StreamSubscription<bool>? _userSub;\n';

  @override
  void setUp() {
    rule = ServiceStreamListenerHandler();
    super.setUp();
  }

  Future<void> test_simpleFunctionAndComplexMethod() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension:
          '  void listenToUser() => _userSub = _user.stream.listen((isSignedIn) {\n'
          '    _network.value = isSignedIn;\n'
          '    print(isSignedIn);\n'
          '  });\n'
          '\n'
          '  void listenToNetwork() => _networkSub = _network.stream.listen(onNetwork);\n'
          '\n'
          '  void onNetwork(bool isOnline) {\n'
          '    for (var index = 0; index < 2; index++) {\n'
          '      print(index);\n'
          '    }\n'
          '  }\n',
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code);
  }

  Future<void> test_nestedSubscriptionAndItsResetsCountAsOne() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension:
          '  void listenToNetwork() => _networkSub = _network.stream.listen((isOnline) {\n'
          '    print(isOnline);\n'
          '    _userSub?.cancel();\n'
          '    _userSub = null;\n'
          '    _userSub = _user.stream.listen((isSignedIn) => print(isSignedIn));\n'
          '  });\n',
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code);
  }

  Future<void> test_guardBetweenTheResetsAndTheSubscription() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension:
          '  void listenToNetwork() => _networkSub = _network.stream.listen((isOnline) {\n'
          '    _userSub?.cancel();\n'
          '    _userSub = null;\n'
          '    if (!isOnline) return;\n'
          '    print(isOnline);\n'
          '    _userSub = _user.stream.listen((isSignedIn) => print(isSignedIn));\n'
          '  });\n',
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code);
  }

  Future<void> test_complexFunction() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension:
          '  void listenToNetwork() => _networkSub = _network.stream.listen((isOnline) {\n'
          '    for (var index = 0; index < 2; index++) {\n'
          '      print(index);\n'
          '    }\n'
          '  });\n',
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code, at: <String>['^(isOnline)^ {']);
  }

  Future<void> test_tooManyStatements() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension:
          '  void listenToNetwork() => _networkSub = _network.stream.listen((isOnline) {\n'
          '    print(1);\n'
          '    print(2);\n'
          '    print(3);\n'
          '    print(4);\n'
          '  });\n',
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code, at: <String>['^(isOnline)^ {']);
  }

  Future<void> test_simpleMethodUsedOnce() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension:
          '  void listenToUser() => _userSub = _user.stream.listen(showUser);\n'
          '\n'
          '  void showUser(bool isSignedIn) => _network.value = isSignedIn;\n',
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code, at: <String>['listen(^showUser^)']);
  }

  Future<void> test_simpleMethodUsedTwice() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension:
          '  void listenToUser() => _userSub = _user.stream.listen(showUser);\n'
          '\n'
          '  void listenToNetwork() => _networkSub = _network.stream.listen(showUser);\n'
          '\n'
          '  void showUser(bool isSignedIn) => _network.value = isSignedIn;\n',
    );

    // Assert
    await assertInFile(file: StreamServiceFile.path, code: code);
  }

  Future<void> test_fixInlinesTheSimpleMethod() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension:
          '  void listenToUser() => _userSub = _user.stream.listen(showUser);\n'
          '\n'
          '  void showUser(bool isSignedIn) => _network.value = isSignedIn;\n',
    );
    final unit = await resolve(file: StreamServiceFile.path, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(InlineHandler.new);

    // Assert
    expect(
      fixed,
      StreamServiceFile.of(
        members: _members,
        extension:
            '  void listenToUser() => _userSub = _user.stream.listen((isSignedIn) => _network.value = isSignedIn);\n',
      ),
    );
  }

  Future<void> test_fixExtractsTheComplexFunction() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension:
          '  void listenToNetwork() => _networkSub = _network.stream.listen((isOnline) {\n'
          '    for (var index = 0; index < 2; index++) {\n'
          '      print(index);\n'
          '    }\n'
          '  });\n',
    );
    final unit = await resolve(file: StreamServiceFile.path, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ExtractHandler.new);

    // Assert
    expect(
      fixed,
      StreamServiceFile.of(
        members: _members,
        extension:
            '  void listenToNetwork() => _networkSub = _network.stream.listen(onNetwork);\n'
            '\n'
            '  void onNetwork(bool isOnline) {\n'
            '    for (var index = 0; index < 2; index++) {\n'
            '      print(index);\n'
            '    }\n'
            '  }\n',
      ),
    );
  }

  Future<void> test_fixMovesANestedSubscriptionToItsOwnListener() async {
    // Arrange
    final code = StreamServiceFile.of(
      members: _members,
      extension:
          '  void listenToNetwork() => _networkSub = _network.stream.listen((isOnline) {\n'
          '    _userSub?.cancel();\n'
          '    _userSub = null;\n'
          '    if (!isOnline) return;\n'
          '    print(isOnline);\n'
          '    print(isOnline);\n'
          '    _userSub = _user.stream.listen((isSignedIn) {\n'
          '      print(isSignedIn);\n'
          '    });\n'
          '  });\n',
    );
    final unit = await resolve(file: StreamServiceFile.path, code: code);

    // Act
    final fixed = await FixRunner(unit).fix(ExtractHandler.new);

    // Assert
    expect(
      fixed,
      StreamServiceFile.of(
        members: _members,
        extension:
            '  void listenToNetwork() => _networkSub = _network.stream.listen(onNetwork);\n'
            '\n'
            '  void onNetwork(bool isOnline) {\n'
            '    _userSub?.cancel();\n'
            '    _userSub = null;\n'
            '    if (!isOnline) return;\n'
            '    print(isOnline);\n'
            '    print(isOnline);\n'
            '    listenToUser();\n'
            '  }\n'
            '\n'
            '  void listenToUser() => _userSub = _user.stream.listen((isSignedIn) {\n'
            '    print(isSignedIn);\n'
            '  });\n',
      ),
    );
  }
}
