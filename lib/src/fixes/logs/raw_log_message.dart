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
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';

/// The text of a raw log as a typed message: its template, its parameters
/// and the arguments of its call.
final class RawLogMessage {
  /// The types a typed message takes as they are; another value is written
  /// as a `String`.
  static const List<String> loggable = <String>['String', 'int', 'double', 'num', 'bool', 'DateTime', 'Duration'];

  /// The text of the message, with a `{name}` for each value.
  final String template;

  /// The words of the text, its values left out.
  final List<String> words;

  /// How many of [words] come before the first value or punctuation.
  final int leadingWords;

  /// The parameters of the typed message, as written in its declaration.
  final String parameters;

  /// The arguments of its call.
  final String arguments;

  /// The getters named with what they are read on, `winnerId`.
  static const List<String> _ownedProperties = <String>['id', 'name', 'key', 'code'];

  const RawLogMessage._({
    required this.template,
    required this.words,
    required this.leadingWords,
    required this.parameters,
    required this.arguments,
  });

  /// The message of the raw log [invocation], or null when it is not
  /// written with plain named arguments.
  static RawLogMessage? of(MethodInvocation invocation) {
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
    final leading = StringBuffer();
    var isLeading = true;
    void addLiteral(String value) {
      literals.write(' $value ');
      if (!isLeading) return;
      final end = value.indexOf(RegExp('[:.,;!?]'));
      leading.write(' ${end < 0 ? value : value.substring(0, end)} ');
      if (end >= 0) isLeading = false;
    }

    if (text is SimpleStringLiteral) {
      if (text.value.contains(RegExp('[{}]'))) return null;
      template.write(text.value);
      addLiteral(text.value);
    } else if (text is StringInterpolation) {
      for (final element in text.elements) {
        if (element is InterpolationString) {
          if (element.value.contains(RegExp('[{}]'))) return null;
          template.write(element.value);
          addLiteral(element.value);
          continue;
        }
        if (element is! InterpolationExpression) return null;
        if (leading.toString().trim().isNotEmpty) isLeading = false;
        final expression = _enumOf(element.expression) ?? element.expression;
        final source = expression.toSource();
        var index = sources.indexOf(source);
        if (index < 0) {
          final staticType = expression.staticType;
          if (staticType == null || staticType is DynamicType || staticType is InvalidType) return null;
          final loggable = _typeOf(staticType);
          final isNullable = staticType.nullabilitySuffix == NullabilitySuffix.question;
          final type = loggable ?? (isNullable ? 'String?' : 'String');
          final base = _nameOf(expression);
          var name = base;
          for (var number = 2; names.contains(name) || passed.contains(name); number++) {
            name = '$base$number';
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
    return RawLogMessage._(
      template: template.toString(),
      words: RegExp('[A-Za-z]+').allMatches(literals.toString()).map((match) => match.group(0)!).toList(),
      leadingWords: RegExp('[A-Za-z]+').allMatches(leading.toString()).length,
      parameters: declared.isEmpty ? '' : '{${declared.join(', ')}}',
      arguments: arguments.join(', '),
    );
  }

  /// The enum whose `name` [expression] reads, `reason` for
  /// `reason.name`, which the message then takes as an enum, or null.
  static Expression? _enumOf(Expression expression) {
    final target = _targetOf(expression);
    return _propertyOf(expression) == 'name' && target?.staticType?.element is EnumElement ? target : null;
  }

  static Expression? _targetOf(Expression expression) => switch (expression) {
    PrefixedIdentifier(:final prefix) => prefix,
    PropertyAccess(:final target) => target,
    _ => null,
  };

  static String? _propertyOf(Expression expression) => switch (expression) {
    PrefixedIdentifier(:final identifier) => identifier.name,
    PropertyAccess(:final propertyName) => propertyName.name,
    _ => null,
  };

  /// The name of the parameter that takes [expression]: the variable, the
  /// getter or what a method is called on, past `value`; `lineCount` for
  /// `_cart.lines.length`, and `winnerId` for `winner.id`.
  static String _nameOf(Expression expression) {
    final target = _targetOf(expression);
    final property = _propertyOf(expression);
    final name = switch (expression) {
      SimpleIdentifier(:final name) => name,
      _ when target != null && property == 'value' => _nameOf(target),
      _ when target != null && property == 'length' => '${_singularOf(_nameOf(target))}Count',
      _ when target != null && target is! ThisExpression && _ownedProperties.contains(property) =>
        '${_nameOf(target)}${property![0].toUpperCase()}${property.substring(1)}',
      _ when property != null => property,
      MethodInvocation(:final target?) => _nameOf(target),
      MethodInvocation(:final methodName) => methodName.name,
      _ => 'value',
    };
    final bare = name.replaceFirst(RegExp('^_+'), '');
    return bare.isEmpty ? 'value' : '${bare[0].toLowerCase()}${bare.substring(1)}';
  }

  static String _singularOf(String name) =>
      name.length > 1 && name.endsWith('s') && !name.endsWith('ss') ? name.substring(0, name.length - 1) : name;

  static String? _typeOf(DartType? type) {
    if (type == null) return null;
    final element = type.element;
    final isLoggable =
        loggable.contains(element?.name) ||
        element is EnumElement ||
        (type is InterfaceType &&
            type.isDartCoreList &&
            type.typeArguments.length == 1 &&
            _typeOf(type.typeArguments.single) != null);
    return isLoggable ? type.getDisplayString() : null;
  }
}
