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

import 'package:fiber_services_lints/src/analysis/naming/text_name.dart';
import 'package:test/test.dart';

void main() {
  test('a name in snake_case gives its member in lowerCamelCase', () {
    // Act
    final members = <String>[
      const TextName('tasks').member,
      const TextName('shared_prefs').member,
      const TextName('task_sync_v2').member,
    ];

    // Assert
    expect(members, ['tasks', 'sharedPrefs', 'taskSyncV2']);
  });

  test('only snake_case starting with a letter is valid', () {
    // Act
    final verdicts = <bool>[
      const TextName('shared_prefs').isValid,
      const TextName('sharedPrefs').isValid,
      const TextName('shared__prefs').isValid,
      const TextName('_prefs').isValid,
      const TextName('2fa').isValid,
      const TextName('switch').isValid,
    ];

    // Assert
    expect(verdicts, [true, false, false, false, false, false]);
  });

  test('the fault says what is wrong', () {
    // Act
    final faults = <String?>[
      const TextName('tasks').fault,
      const TextName('Tasks').fault,
      const TextName('class').fault,
    ];

    // Assert
    expect(faults, [null, 'is not in snake_case starting with a letter', "gives 'class', a reserved word of Dart"]);
  });

  test('the suggestion is the snake_case form, else the example', () {
    // Act
    final suggestions = <String>[
      const TextName('SharedPrefs').suggestion('tasks'),
      const TextName('task-sync').suggestion('tasks'),
      const TextName('2fa').suggestion('tasks'),
    ];

    // Assert
    expect(suggestions, ['shared_prefs', 'task_sync', 'tasks']);
  });
}
