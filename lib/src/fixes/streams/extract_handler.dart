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

import 'package:analysis_server_plugin/edit/dart/correction_producer.dart';
import 'package:analysis_server_plugin/edit/dart/dart_fix_kind_priority.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/analysis/layout/indentation.dart';
import 'package:fiber_services_lints/src/analysis/services/misplaced_handler.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';
import 'package:fiber_services_lints/src/analysis/services/stream_listen.dart';

/// The quick fix of `service_stream_listener_handler` on a complex
/// function: moves it to a method of the extension named `on` and what the
/// stream gives, and gives that method to the `listen` by name.
///
/// ```dart
/// void listenToNetwork() => _networkSub = daemon.network.stream.listen((network) {
///   for (final task in _tasks.value) { ... }
/// });
///
/// // becomes
///
/// void listenToNetwork() => _networkSub = daemon.network.stream.listen(onNetwork);
///
/// void onNetwork(NetworkState network) {
///   for (final task in _tasks.value) { ... }
/// }
/// ```
///
/// The fix writes nothing when the function reads a local variable or a
/// parameter of the method around it.
final class ExtractHandler extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.extractHandler',
    DartFixKindPriority.standard,
    'Move it to a method of the extension',
  );

  /// The fix for the diagnostic of [context].
  ExtractHandler({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final function = node.thisOrAncestorOfType<FunctionExpression>();
    final declaration = node.thisOrAncestorOfType<ClassDeclaration>() ?? _serviceOfExtension();
    final service = declaration == null ? null : ServiceDeclaration.of(declaration);
    if (function == null || service == null) return;
    final unit = unitResult.unit;
    final misplaced = MisplacedHandler.of(
      service: service,
      unit: unit,
    ).where((entry) => entry.method == null && entry.handler == function).firstOrNull;
    final parameters = function.parameters;
    if (misplaced == null || parameters == null || _readsOutside(function)) return;
    final content = unitResult.content;
    final extension = ServiceExtension(service: service, unit: unit, content: content);
    final what = StreamListen.nameOf(misplaced.listen.node).substring(StreamListen.prefix.length);
    final name = extension.freeName('on$what');
    final declared = <String>[for (final parameter in parameters.parameters) _declared(parameter)];
    final body = function.body;
    final isAsync = body.isAsynchronous;
    final from = Indentation.of(content: content, offset: function.offset).length;
    final bodyText = Indentation.shift(text: content.substring(body.offset, body.end), by: 2 - from);
    final returned = isAsync ? 'Future<void>' : 'void';
    final ending = body is ExpressionFunctionBody ? ';' : '';
    final method = '  $returned $name(${declared.join(', ')}) $bodyText$ending';
    await builder.addDartFileEdit(file, (builder) {
      builder.addSimpleReplacement(SourceRange(function.offset, function.length), name);
      extension.addMember(builder: builder, member: method);
    });
  }

  ClassDeclaration? _serviceOfExtension() {
    final extension = node.thisOrAncestorOfType<ExtensionDeclaration>();
    final element = extension?.onClause?.extendedType.type?.element;
    for (final declaration in unitResult.unit.declarations) {
      if (declaration is ClassDeclaration && declaration.declaredFragment?.element == element) return declaration;
    }
    return null;
  }

  static String _declared(FormalParameter parameter) {
    final element = parameter.declaredFragment?.element;
    final name = parameter.name?.lexeme ?? element?.name ?? 'value';
    final type = parameter.type;
    if (parameter is RegularFormalParameter && type != null) return '${type.toSource()} $name';
    return '${element?.type.getDisplayString() ?? 'Object?'} $name';
  }

  static bool _readsOutside(FunctionExpression function) {
    final finder = _Outside(function);
    function.body.accept(finder);
    return finder.isFound;
  }
}

/// Finds a local variable or a parameter declared outside a function.
final class _Outside extends RecursiveAstVisitor<void> {
  final FunctionExpression function;
  bool isFound = false;

  _Outside(this.function);

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final element = node.element;
    if (element is! LocalVariableElement && element is! FormalParameterElement && element is! LocalFunctionElement) {
      return;
    }
    final offset = element?.firstFragment.nameOffset;
    if (offset != null && (offset < function.offset || offset >= function.end)) {
      isFound = true;
    }
  }
}
