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
import 'package:fiber_lint/fiber_lint.dart';

/// The text of the members of a class, with their comments and their
/// indentation, as the quick fixes that move a member write it.
///
/// ```dart
/// final source = MemberSource(content);
/// source.textOf(method); // '  void reload() { ... }'
/// ```
final class MemberSource {
  /// The text of the file.
  final String content;

  /// The members of the file whose text is [content].
  const MemberSource(this.content);

  /// Where [member] starts: the start of its line, above its comments, when
  /// only spaces come before it on that line.
  int startOf(ClassMember member) {
    final comment = member.beginToken.precedingComments;
    final offset = comment == null || comment.offset > member.offset ? member.offset : comment.offset;
    final line = lineStartOf(offset);
    return content.substring(line, offset).trim().isEmpty ? line : offset;
  }

  /// The text of [member], from [startOf] to its end.
  String textOf(ClassMember member) => content.substring(startOf(member), member.end);

  /// Whether [member] starts on the line right after the end of [previous].
  bool isRightAfter({required ClassMember member, required ClassMember previous}) {
    final end = content.indexOf('\n', previous.end);
    return end >= 0 && end + 1 == lineStartOf(startOf(member));
  }

  /// The start of the line of [offset].
  int lineStartOf(int offset) => content.lastIndexOf('\n', offset - 1) + 1;

  /// The text of [members], written in the order of the file, from the
  /// start of the first to the end of the last, written over with [text]:
  /// how a quick fix reorders them.
  Replacement replacing({required List<ClassMember> members, required String text}) =>
      Replacement.between(offset: startOf(members.first), end: members.last.end, text: text);
}
