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

import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_lint/fiber_lint.dart';
import 'package:fiber_services_lints/src/analysis/helpers/helper_name.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';
import 'package:fiber_services_lints/src/fixes/edits/renaming.dart';

/// The quick fix of `service_helper_name`: renames a helper after its one
/// instruction, with its calls in the file.
///
/// ```dart
/// Future<bool> setIsMeteredSyncAllowed(bool isAllowed) => _isMeteredSyncAllowed.set(isAllowed);
///
/// // becomes
///
/// Future<bool> saveIsMeteredSyncAllowed(bool isAllowed) => _isMeteredSyncAllowed.set(isAllowed);
/// ```
final class RenameServiceHelper extends AutomaticFix with FileEdits {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.renameServiceHelper',
    DartFixKindPriority.standard,
    'Name the helper after its instruction',
  );

  /// The fix for the diagnostic of [context].
  RenameServiceHelper({required super.context}) : super(fixKind: kind);

  @override
  List<TextEdit> get edits {
    final method = node.thisOrAncestorOfType<MethodDeclaration>();
    final declaration = method?.parent?.parent;
    final element = method?.declaredFragment?.element;
    if (method == null || element == null || declaration is! ExtensionDeclaration) return const <TextEdit>[];
    final helper = HelperName.of(method);
    final unit = unitResult.unit;
    final service = ServiceExtension.serviceOf(unit: unit, extension: declaration);
    if (helper == null || service == null || helper.name == method.name.lexeme) return const <TextEdit>[];
    if (!ServiceExtension(service: service, unit: unit, content: unitResult.content).isFree(helper.name)) {
      return const <TextEdit>[];
    }
    return Renaming.of(name: method.name, element: element, root: unit, to: helper.name);
  }
}
