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

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// The names a file of services is named after: the contract of each of
/// its services, or the service itself when it is read as itself.
///
/// A file declares one service, so it has one such name, and the file is
/// that name in snake case: `ClockService` lives in `clock_service.dart`,
/// next to `ClockServiceImpl`, which is read as a `ClockService`.
///
/// ```dart
/// ServiceNames.fileNameOf('LaunchCounterService'); // 'launch_counter_service.dart'
/// ServiceNames.withSuffix('Clock'); // 'ClockService'
/// ```
abstract final class ServiceNames {
  /// The word every service name ends with.
  static const String suffix = 'Service';

  /// The declaration names of the types [unit] is named after, each once,
  /// in the order they are written.
  ///
  /// A service whose contract is declared in another file gives no name:
  /// `service_in_contract_file` reports it.
  static List<Token> declaredIn({required CompilationUnit unit, required ServiceSource source}) {
    final named = <Element>[];
    final names = <Token>[];
    for (final service in ServiceDeclaration.inUnit(unit)) {
      final contract = service.contract;
      if (contract == null && service.interfaceNames.length > 1) continue;
      final element = contract ?? service.node.declaredFragment?.element;
      if (element == null || named.contains(element) || (contract != null && !source.declares(contract))) continue;
      final name = contract == null ? service.name : _nameOf(unit: unit, element: contract);
      if (name == null) continue;
      named.add(element);
      names.add(name);
    }
    return names;
  }

  /// [name], with [suffix] at its end.
  static String withSuffix(String name) => name.endsWith(suffix) ? name : '$name$suffix';

  /// The name of the file of the type [name], with [suffix]: the words of
  /// [name] in lower case, joined by `_`, so `HTTPClientService` gives
  /// `http_client_service.dart`.
  static String fileNameOf(String name) {
    final full = withSuffix(name);
    final buffer = StringBuffer();
    for (var i = 0; i < full.length; i++) {
      final char = full[i];
      final isUpper = char != char.toLowerCase();
      if (isUpper && i > 0 && _startsWord(text: full, index: i)) {
        buffer.write('_');
      }
      buffer.write(char.toLowerCase());
    }
    return '$buffer.dart';
  }

  static bool _startsWord({required String text, required int index}) {
    final previous = text[index - 1];
    final isPreviousUpper = previous != previous.toLowerCase();
    if (!isPreviousUpper) return previous != '_';
    final isNextPresent = index + 1 < text.length;
    return isNextPresent && text[index + 1] != text[index + 1].toUpperCase();
  }

  static Token? _nameOf({required CompilationUnit unit, required Element element}) {
    for (final declaration in unit.declarations) {
      if (declaration is ClassDeclaration && declaration.declaredFragment?.element == element) {
        return declaration.namePart.typeName;
      }
      if (declaration is MixinDeclaration && declaration.declaredFragment?.element == element) {
        return declaration.name;
      }
    }
    return null;
  }
}
