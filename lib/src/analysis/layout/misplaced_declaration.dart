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
import 'package:fiber_services_lints/src/analysis/layout/service_file_layout.dart';
import 'package:fiber_services_lints/src/analysis/layout/service_part.dart';

/// A declaration of a file of services written below one that comes after
/// it, with the first such declaration, which it moves above.
///
/// ```dart
/// final misplaced = ServiceFileLayout.misplacedIn(unit);
/// misplaced.first.part; // ServicePart.constant
/// misplaced.first.above.name.lexeme; // 'SyncLogs'
/// ```
final class MisplacedDeclaration {
  /// The declaration written too low.
  final CompilationUnitMember declaration;

  /// What [declaration] is.
  final ServicePart part;

  /// The first declaration above [declaration] that comes after it.
  final CompilationUnitMember above;

  /// What [above] is.
  final ServicePart abovePart;

  /// The contract [declaration] implements, when it is written away from
  /// it rather than out of order.
  final String? contract;

  /// The [declaration], of the [part], written below [above], of the [abovePart].
  const MisplacedDeclaration({
    required this.declaration,
    required this.part,
    required this.above,
    required this.abovePart,
    this.contract,
  });

  /// The name of [declaration], where a diagnostic goes.
  Token get name => ServiceFileLayout.nameOf(declaration);
}
