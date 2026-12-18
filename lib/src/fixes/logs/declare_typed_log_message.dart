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
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/source/source_range.dart';
import 'package:analyzer_plugin/utilities/change_builder/change_builder_core.dart';
import 'package:analyzer_plugin/utilities/fixes/fixes.dart';
import 'package:fiber_services_lints/src/analysis/logs/log_groups.dart';
import 'package:fiber_services_lints/src/analysis/logs/raw_log_call.dart';
import 'package:fiber_services_lints/src/analysis/naming/snake_case.dart';
import 'package:fiber_services_lints/src/analysis/services/service_declaration.dart';
import 'package:fiber_services_lints/src/analysis/services/service_names.dart';

/// The quick fix of `typed_log_messages_only`: declares the text as a
/// typed message of the group of the file, and calls it.
///
/// ```dart
/// log.info(message: 'Paying $amountCents cents for ${_cart.lines.length} lines.');
///
/// // becomes
///
/// @LogMessages(tag: 'payment')
/// abstract final class PaymentLogs {
///   @InfoLog('Paying {amountCents} cents for {lines} lines.')
///   void paying({required int amountCents, required int lines});
/// }
///
/// log.payment.paying(amountCents: amountCents, lines: _cart.lines.length);
/// ```
///
/// A value the text shows becomes a parameter named after its variable, or
/// after its last getter past `length` and `value`, or after what a method
/// is called on; a value of a type a log
/// message cannot take, such as a `Uri`, is given as its `toString()`. The method is named
/// after the first word of the text, with the next ones while the name is
/// taken. Without a group, the fix writes one before the contract, named
/// after the service, with its `part`. `dart run fiber_services:build`
/// then writes the message.
final class DeclareTypedLogMessage extends ResolvedCorrectionProducer {
  /// The fix kind.
  static const kind = FixKind(
    'fiber.fix.declareTypedLogMessage',
    DartFixKindPriority.standard,
    'Declare it as a typed log message',
  );

  /// The types a parameter of a log message takes, nullable or in a `List`.
  static const List<String> loggable = <String>['String', 'int', 'double', 'num', 'bool', 'DateTime', 'Duration'];

  /// The words a method is never named after.
  static const List<String> _articles = <String>['a', 'an', 'the'];

  /// The getters a parameter is not named after, such as `length` in
  /// `_cart.lines.length`.
  static const List<String> _plainGetters = <String>['length', 'value'];

  /// The fix for the diagnostic of [context].
  DeclareTypedLogMessage({required super.context});

  @override
  CorrectionApplicability get applicability => CorrectionApplicability.singleLocation;

  @override
  FixKind get fixKind => kind;

  @override
  Future<void> compute(ChangeBuilder builder) async {
    final invocation = node.thisOrAncestorOfType<MethodInvocation>();
    final call = invocation == null ? null : RawLogCall.of(invocation);
    final annotation = call?.annotation;
    if (invocation == null || call == null || annotation == null) return;
    final receiver = call.isStatic ? _logOf(invocation) : invocation.target?.toSource();
    final message = _Message.of(invocation);
    if (receiver == null || message == null) return;
    final unit = unitResult.unit;
    final group = LogGroups.of(unit).firstOrNull;
    final getter = group == null ? null : _getterOf(group);
    final service = ServiceDeclaration.inUnit(unit).firstOrNull;
    final anchor = LogGroups.anchorOf(unit);
    if (group != null && getter == null) return;
    if (group == null && (service == null || anchor == null)) return;
    final taken = <String>[
      if (group != null)
        for (final member in group.body is BlockClassBody ? (group.body as BlockClassBody).members : <ClassMember>[])
          if (member is MethodDeclaration) member.name.lexeme,
    ];
    final name = _nameOf(words: message.words, taken: taken);
    final declaration =
        '  @$annotation(${_literalOf(message.template)})\n'
        '  void $name(${message.parameters});';
    final base = service == null ? '' : _baseOf(service);
    final tag = SnakeCase.of(base);
    final groupGetter = getter ?? _camelOf(tag);
    final replacement = '$receiver.$groupGetter.$name(${message.arguments})';
    await builder.addDartFileEdit(file, (builder) {
      builder.addSimpleReplacement(SourceRange(invocation.offset, invocation.length), replacement);
      if (group != null) {
        final body = group.body;
        if (body is! BlockClassBody) return;
        final isEmpty = body.members.isEmpty;
        builder.addSimpleInsertion(body.rightBracket.offset, isEmpty ? '\n$declaration\n' : '\n$declaration\n');
        return;
      }
      builder.addSimpleInsertion(
        anchor!.offset,
        "@LogMessages(tag: '$tag')\nabstract final class ${base}Logs {\n$declaration\n}\n\n",
      );
      if (!_hasLogPart(unit)) {
        final part = "part '${_partPathOf(unitResult.uri)}';";
        final directives = unit.directives;
        if (directives.isEmpty) {
          builder.addSimpleInsertion(unit.declarations.first.offset, '$part\n\n');
        } else {
          builder.addSimpleInsertion(directives.last.end, '\n\n$part');
        }
      }
    });
  }

  /// The `log` a static call of `Log` is written with: the one of the
  /// service, inside the service or its extension.
  String? _logOf(MethodInvocation invocation) {
    final services = <Element>[for (final service in ServiceDeclaration.inUnit(unitResult.unit)) service.element];
    final container = invocation.thisOrAncestorMatching(
      (entry) => entry is ClassDeclaration || entry is ExtensionDeclaration,
    );
    final Element? owner = switch (container) {
      ClassDeclaration(:final declaredFragment) => declaredFragment?.element,
      ExtensionDeclaration(:final onClause) => onClause?.extendedType.type?.element,
      _ => null,
    };
    return owner != null && services.contains(owner) ? 'log' : null;
  }

  static String? _getterOf(ClassDeclaration group) {
    for (final meta in group.metadata) {
      if (meta.name.name != LogGroups.annotation) continue;
      String? tag;
      String? name;
      for (final argument in meta.arguments?.arguments ?? const <Argument>[]) {
        if (argument is! NamedArgument) continue;
        final value = argument.argumentExpression;
        if (value is! SimpleStringLiteral) return null;
        if (argument.name.lexeme == 'tag') tag = value.value;
        if (argument.name.lexeme == 'name') name = value.value;
      }
      return name ?? (tag == null ? null : _camelOf(tag));
    }
    return null;
  }

  static String _baseOf(ServiceDeclaration service) {
    final owner = service.contract?.name ?? service.name.lexeme;
    return owner.endsWith(ServiceNames.suffix) ? owner.substring(0, owner.length - ServiceNames.suffix.length) : owner;
  }

  static String _camelOf(String tag) {
    final words = tag.split('_').where((word) => word.isNotEmpty).toList();
    if (words.isEmpty) return tag;
    return <String>[
      words.first,
      for (final word in words.skip(1)) '${word[0].toUpperCase()}${word.substring(1)}',
    ].join();
  }

  static String _nameOf({required List<String> words, required List<String> taken}) {
    final usable = <String>[
      for (final word in words)
        if (Keyword.keywords[word.toLowerCase()] == null && !_articles.contains(word.toLowerCase())) word,
    ];
    if (usable.isEmpty) return _numbered(base: 'message', taken: taken);
    var name = usable.first.toLowerCase();
    for (final word in usable.skip(1)) {
      if (!taken.contains(name)) return name;
      name = '$name${word[0].toUpperCase()}${word.substring(1).toLowerCase()}';
    }
    return _numbered(base: name, taken: taken);
  }

  static String _numbered({required String base, required List<String> taken}) {
    if (!taken.contains(base)) return base;
    var index = 2;
    while (taken.contains('$base$index')) {
      index++;
    }
    return '$base$index';
  }

  static String _literalOf(String text) =>
      "'${text.replaceAll(r'\', r'\\').replaceAll("'", r"\'").replaceAll(r'$', r'\$').replaceAll('\n', r'\n')}'";

  static bool _hasLogPart(CompilationUnit unit) =>
      unit.directives.whereType<PartDirective>().any((part) => part.uri.stringValue?.contains('gen/log/') ?? false);

  /// The path of the part fiber_log writes for the file of [uri], from it:
  /// `../../gen/log/cloud/sync_service.g.dart` for `lib/src/cloud/sync_service.dart`.
  static String _partPathOf(Uri uri) {
    final segments = uri.pathSegments;
    final inSrc = segments.skip(2).toList();
    final file = inSrc.removeLast().replaceFirst(RegExp(r'\.dart$'), '.g.dart');
    return '${'../' * (segments.length - 2)}gen/log/${<String>[...inSrc, file].join('/')}';
  }
}

/// The text of a raw log as a typed message: its template, its parameters
/// and the arguments of its call.
final class _Message {
  final String template;
  final List<String> words;
  final String parameters;
  final String arguments;

  const _Message._({required this.template, required this.words, required this.parameters, required this.arguments});

  static _Message? of(MethodInvocation invocation) {
    Expression? text;
    final passed = <String>[];
    for (final argument in invocation.argumentList.arguments) {
      if (argument is! NamedArgument) return null;
      switch (argument.name.lexeme) {
        case 'message':
          text = argument.argumentExpression;
        case 'tag':
          continue;
        case 'error' || 'stackTrace':
          passed.add(argument.name.lexeme);
        default:
          return null;
      }
    }
    final template = StringBuffer();
    final names = <String>[];
    final types = <String>[];
    final values = <String>[];
    final sources = <String>[];
    final literals = StringBuffer();
    if (text is SimpleStringLiteral) {
      if (text.value.contains(RegExp('[{}]'))) return null;
      template.write(text.value);
      literals.write(text.value);
    } else if (text is StringInterpolation) {
      for (final element in text.elements) {
        if (element is InterpolationString) {
          if (element.value.contains(RegExp('[{}]'))) return null;
          template.write(element.value);
          literals.write(' ${element.value} ');
          continue;
        }
        if (element is! InterpolationExpression) return null;
        final expression = element.expression;
        final source = expression.toSource();
        var index = sources.indexOf(source);
        if (index < 0) {
          final staticType = expression.staticType;
          if (staticType == null || staticType is DynamicType || staticType is InvalidType) return null;
          final loggable = _typeOf(staticType);
          final isNullable = staticType.nullabilitySuffix == NullabilitySuffix.question;
          final type = loggable ?? (isNullable ? 'String?' : 'String');
          var name = _nameOf(expression);
          while (names.contains(name) || passed.contains(name)) {
            name = '${name}Value';
          }
          names.add(name);
          sources.add(source);
          types.add(type);
          values.add(
            loggable != null
                ? source
                : '${expression is SimpleIdentifier || expression is PrefixedIdentifier || expression is PropertyAccess ? source : '($source)'}${isNullable ? '?' : ''}.toString()',
          );
          index = values.length - 1;
        }
        template.write('{${names[index]}}');
      }
    } else {
      return null;
    }
    final optional = <String>[
      if (passed.contains('error')) 'Object? error',
      if (passed.contains('stackTrace')) 'StackTrace? stackTrace',
    ];
    final declared = <String>[
      for (var index = 0; index < names.length; index++) 'required ${types[index]} ${names[index]}',
      ...optional,
    ];
    final arguments = <String>[
      for (var index = 0; index < names.length; index++) '${names[index]}: ${values[index]}',
      for (final argument in invocation.argumentList.arguments)
        if (argument is NamedArgument && passed.contains(argument.name.lexeme))
          '${argument.name.lexeme}: ${argument.argumentExpression.toSource()}',
    ];
    return _Message._(
      template: template.toString(),
      words: RegExp('[A-Za-z]+').allMatches(literals.toString()).map((match) => match.group(0)!).toList(),
      parameters: declared.isEmpty ? '' : '{${declared.join(', ')}}',
      arguments: arguments.join(', '),
    );
  }

  static String _nameOf(Expression expression) {
    final name = switch (expression) {
      SimpleIdentifier(:final name) => name,
      PrefixedIdentifier(:final prefix, :final identifier) =>
        DeclareTypedLogMessage._plainGetters.contains(identifier.name) ? prefix.name : identifier.name,
      PropertyAccess(:final target?, :final propertyName) =>
        DeclareTypedLogMessage._plainGetters.contains(propertyName.name) ? _nameOf(target) : propertyName.name,
      MethodInvocation(:final target?) => _nameOf(target),
      MethodInvocation(:final methodName) => methodName.name,
      _ => 'value',
    };
    final bare = name.replaceFirst(RegExp('^_+'), '');
    return bare.isEmpty ? 'value' : bare;
  }

  static String? _typeOf(DartType? type) {
    if (type == null) return null;
    final element = type.element;
    final isLoggable =
        DeclareTypedLogMessage.loggable.contains(element?.name) ||
        element is EnumElement ||
        (type is InterfaceType &&
            type.isDartCoreList &&
            type.typeArguments.length == 1 &&
            _typeOf(type.typeArguments.single) != null);
    return isLoggable ? type.getDisplayString() : null;
  }
}
