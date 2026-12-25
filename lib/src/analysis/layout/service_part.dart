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

/// What a declaration of a file of services is, in the order the file
/// declares them: its constants, its log messages, its analytics events,
/// its jobs, its events,
/// its contract, its implementation right below it, then the extension of
/// the implementation.
enum ServicePart {
  /// A top-level `const` or `final` variable.
  constant('a constant'),

  /// A class annotated with `@Log`.
  logMessages('a group of log messages'),

  /// A class annotated with `@Analytics`.
  analytics('a group of analytics events'),

  /// A job, a class annotated with `@Job` that extends `JobTask`.
  job('a job'),

  /// An event, a class annotated with `@Event`.
  event('an event'),

  /// The contract of a service of the file.
  contract('the contract'),

  /// A service, an implementation of its contract.
  implementation('an implementation'),

  /// The unnamed extension of the implementation, where its helpers live.
  helpers('the extension of the implementation'),

  /// Any other declaration, which is not ordered but never sits between a
  /// contract and its implementation.
  other('a declaration');

  /// How a diagnostic names the part.
  final String label;

  const ServicePart(this.label);
}
