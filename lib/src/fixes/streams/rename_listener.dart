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
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_extension.dart';
import 'package:fiber_services_lints/src/analysis/services/service_listen.dart';
import 'package:fiber_services_lints/src/analysis/services/stream_listen.dart';

/// The quick fix of `service_stream_listener_name`: renames the method
/// `listenTo` and what its stream gives, and its uses in the file.
///
/// ```dart
/// void followNetwork() => _networkSub = daemon.network.stream.listen(syncWhenOnline);
///
/// // becomes
///
/// void listenToNetwork() => _networkSub = daemon.network.stream.listen(syncWhenOnline);
/// ```
final class RenameListener extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind('fiber.fix.renameListener', DartFixKindPriority.standard, "Rename it 'listenTo...'");

  /// The fix for the diagnostic of [context].
  RenameListener({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final method = node.thisOrAncestorOfType<MethodDeclaration>();
    final extension = method?.parent?.parent;
    final element = method?.declaredFragment?.element;
    if (method == null || element == null || extension is! ExtensionDeclaration) return;
    final unit = unitResult.unit;
    final serviceNode = _serviceOf(unit: unit, extension: extension);
    final service = serviceNode == null ? null : ServiceDeclaration.of(serviceNode);
    if (service == null) return;
    final listen = ServiceListen.firstByExtensionMethod(service: service, unit: unit)[method];
    if (listen == null) return;
    final name = ServiceExtension(
      service: service,
      unit: unit,
      content: unitResult.content,
    ).freeName(StreamListen.nameOf(listen.node));
    if (name == null) return;
    final uses = _Uses(element);
    unit.accept(uses);
    await builder.addDartFileEdit(file, (builder) {
      builder.addSimpleReplacement(SourceRange(method.name.offset, method.name.length), name);
      for (final use in uses.found) {
        builder.addSimpleReplacement(SourceRange(use.offset, use.length), name);
      }
    });
  }

  static ClassDeclaration? _serviceOf({required CompilationUnit unit, required ExtensionDeclaration extension}) {
    final element = extension.onClause?.extendedType.type?.element;
    for (final declaration in unit.declarations) {
      if (declaration is ClassDeclaration && declaration.declaredFragment?.element == element) return declaration;
    }
    return null;
  }
}

/// The uses of a method in a file.
final class _Uses extends RecursiveAstVisitor<void> {
  final Element target;
  final List<SimpleIdentifier> found = <SimpleIdentifier>[];

  _Uses(this.target);

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (!node.inDeclarationContext() && node.element == target) {
      found.add(node);
    }
  }
}
