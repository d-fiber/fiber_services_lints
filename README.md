<h1 align="center">fiber_services_lints</h1>

<p align="center">
  <strong>The analyzer plugin of the services side of a Fiber project, with a quick fix for most of its rules.</strong>
</p>

<p align="center">
  <a href="https://pub.dev/packages/fiber_services_lints"><img src="https://img.shields.io/pub/v/fiber_services_lints.svg" alt="pub version"></a>
  <a href="https://github.com/d-fiber/fiber_services_lints/actions/workflows/ci.yml"><img src="https://github.com/d-fiber/fiber_services_lints/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <a href="https://pub.dev/packages/fiber_services_lints/score"><img src="https://img.shields.io/pub/points/fiber_services_lints" alt="pub points"></a>
  <a href="https://github.com/d-fiber/fiber_services_lints/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-proprietary-lightgrey.svg" alt="License"></a>
</p>

<p align="center">
  <a href="https://pub.dev/documentation/fiber_services_lints/latest/">API reference</a> |
  <a href="https://github.com/d-fiber/fiber_services_lints/blob/main/example/example.md">Example</a> |
  <a href="https://github.com/d-fiber/fiber_services_lints/blob/main/CHANGELOG.md">Changelog</a>
</p>

It reports, in `dart analyze` and in your editor, code of a services package that breaks the rules of Fiber. The rules shared with the app side come from [fiber_lint](https://pub.dev/packages/fiber_lint).

## Features

- **One file per service.** A service lives in a file named after its contract, `clock_service.dart` for `ClockService`, with its implementation right below it and its helpers at the bottom; `lib/src/` holds nothing else, and its constants and enums stay in that file.
- **A contract the app can trust.** It only holds models of `lib/models/`, other contracts and read-only `Observable<T>` values, and `lib/services.dart` never exports an implementation.
- **Overrides that orchestrate.** An override of a service only calls the methods of its extension, each named after what it does: `initializeDatabase()`, `logLoaded()`, `listenToNetwork()`.
- **Subscriptions kept only when they restart.** A `listenTo` method holds one subscription. Called once from `initialize()`, it keeps no field; when it can run again, it keeps its subscription in a nullable `_<what>Sub` field at the bottom of the class and cancels the previous one first.
- **Work at start in its place.** `initialize()` sets every `late` field, and a service that only runs work once at start is an `@Initialize()` function of `lib/init.dart`.
- **Jobs that belong to their service.** A job lives in the file of the service that adds it through `jobs`, reads that service with `context.service`, keeps only fields the queue stores, and a background task reaches nothing of the main isolate.
- **Typed logs.** A service writes only the messages of its `@Log` group, `log.payment.paying(amountCents: 300)`, never a free text.
- **Typed analytics.** A service sends only the events of its `@Analytics` group, `analytika.payment.succeeded(amountCents: 300)`, never through the `Analytika` facade, and an event keeps counts, choices and flags, never a text nor a name that points at a person.
- **Names that tell the owner.** A preference belongs to the service that reads it, and log groups and analytics events are named after their owner.
- **No silencing.** `no_fiber_ignore` reports an `// ignore:` of a rule of the plugin.

## Installation

You never declare this package: it comes with [fiber_services](https://github.com/d-fiber/fiber_services). The `analysis_options.yaml` of your services package starts with one line:

```yaml
include: package:fiber_services/lints.yaml
```

## Quick start

After the first `pub get`, restart the analysis server once so it loads the plugin. A service whose contract hands out its mutable observable:

```dart
@Service()
final class SyncServiceImpl extends ServiceImpl implements SyncService {
  final ObservableBoolean _isSyncing = ObservableBoolean();

  @override
  Observable<bool> get isSyncing => _isSyncing;
}
```

`dart analyze` reports `read_only_observable_from_service` on `_isSyncing`. `dart run fiber_services:fix` writes its fix, a view the app can only read:

```dart
  @override
  Observable<bool> get isSyncing => _isSyncing.observable();
}
```

## Documentation

- [Example](https://github.com/d-fiber/fiber_services_lints/blob/main/example/example.md) for a service reported by the rules and fixed.
- [Changelog](https://github.com/d-fiber/fiber_services_lints/blob/main/CHANGELOG.md) for every rule and the changes of each version.
- [API reference](https://pub.dev/documentation/fiber_services_lints/latest/) for `servicesLints`, which the fix command applies.

## License

Copyright (C) 2026 Fiber. All rights reserved. The terms are in [LICENSE](https://github.com/d-fiber/fiber_services_lints/blob/main/LICENSE).
