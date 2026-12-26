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

/// What a member of an implementation is, in the order the class declares
/// them.
enum ImplementationPart {
  /// A field a constructor sets, with `this._x` or an initializer: a
  /// dependency of the service.
  dependency('a field its constructor sets'),

  /// A constructor.
  constructor('a constructor'),

  /// A field no constructor sets: initialized where it is declared, `late`
  /// or set later.
  field('a field its constructor does not set'),

  /// An override of a member of the contract, or of another supertype; of
  /// a service without a contract, a public member, which the app reads.
  contract('a member of the contract'),

  /// A member that overrides nothing, which `service_helpers_in_extension`
  /// moves to the extension of the service.
  helper('a helper'),

  /// An override of a hook of `ServiceImpl`, such as `initialize` or `log`.
  lifecycle("a hook of 'ServiceImpl'"),

  /// A field that keeps a `Timer`, `_expiryTimer`, below the hooks.
  timer('a timer'),

  /// A field that keeps a subscription to a stream, `_pendingSub`, which
  /// comes last, below the timers.
  subscription('a subscription to a stream');

  /// How a diagnostic names the part.
  final String label;

  const ImplementationPart(this.label);
}
