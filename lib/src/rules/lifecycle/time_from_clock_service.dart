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

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';
import 'package:fiber_services_lints/src/analysis/services/service_source.dart';

/// A warning on a read of the time of the device, `DateTime.now()`,
/// `DateTime.timestamp()` or `clock.now()` of `package:clock`, in a services
/// package, outside the implementation of its `ClockService`: a service
/// that reads the time through the `ClockService` it receives gives a test
/// the time the test chose, with a fake clock.
///
/// Bad:
///
/// ```dart
/// final now = DateTime.now();
/// ```
///
/// Good:
///
/// ```dart
/// final now = _clock.now();
/// ```
///
/// The implementation of the contract named `ClockService`, and the
/// extension of its helpers, are the one place that reads the device.
/// `lib/init.dart` reads it too: its `@Initialize()` functions run before
/// any service, the `ClockService` included, exists.
final class TimeFromClockService extends AnalysisRule {
  /// The diagnostic: `{0}` is the read, such as `DateTime.now()`.
  static const LintCode code = LintCode(
    'time_from_clock_service',
    "'{0}' reads the time of the device: a service reads it from the 'ClockService', so a test can fix it.",
    correctionMessage:
        "Take the 'ClockService' as a dependency and call its 'now()'; only its implementation reads the device.",
    severity: DiagnosticSeverity.WARNING,
  );

  /// The name of the contract whose implementation reads the device.
  static const String clockService = 'ClockService';

  /// The rule, as the plugin registers it.
  TimeFromClockService()
    : super(name: 'time_from_clock_service', description: 'A service reads the time from the ClockService.');

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(RuleVisitorRegistry registry, RuleContext context) {
    final visitor = _Visitor(this);
    registry
      ..addInstanceCreationExpression(this, visitor)
      ..addMethodInvocation(this, visitor);
  }
}

/// Reports the reads that break [TimeFromClockService].
final class _Visitor extends SimpleAstVisitor<void> {
  static const List<String> _dateTimeReads = <String>['now', 'timestamp'];

  final TimeFromClockService rule;

  _Visitor(this.rule);

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final constructor = node.constructorName;
    final name = constructor.name?.name;
    final type = constructor.type.element;
    if (name == null || !_dateTimeReads.contains(name) || !_isDateTime(type)) return;
    _check(node: node, read: 'DateTime.$name()');
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name != 'now') return;
    final target = node.target;
    if (target is! SimpleIdentifier || target.name != 'clock') return;
    final library = target.element?.library?.uri;
    if (library == null || !library.isScheme('package') || library.pathSegments.first != 'clock') return;
    _check(node: node, read: 'clock.now()');
  }

  void _check({required Expression node, required String read}) {
    final unit = node.root;
    final source = unit is CompilationUnit ? ServiceSource.of(unit) : null;
    if (source == null || source.isInitFile || _isInClock(node)) return;
    rule.reportAtNode(node, arguments: <Object>[read]);
  }

  static bool _isDateTime(Element? element) =>
      element is ClassElement && element.name == 'DateTime' && element.library.isDartCore;

  static bool _isInClock(AstNode node) {
    for (AstNode? current = node; current != null; current = current.parent) {
      final element = switch (current) {
        ClassDeclaration() => current.declaredFragment?.element,
        ExtensionDeclaration() => current.onClause?.extendedType.type?.element,
        _ => null,
      };
      if (element is ClassElement) {
        return !element.isAbstract &&
            element.allSupertypes.any((type) => type.element.name == TimeFromClockService.clockService);
      }
    }
    return false;
  }
}
