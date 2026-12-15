# fiber_services_lints

[![pub package](https://img.shields.io/pub/v/fiber_services_lints.svg)](https://pub.dev/packages/fiber_services_lints)
[![CI](https://github.com/d-fiber/fiber_services_lints/actions/workflows/ci.yml/badge.svg)](https://github.com/d-fiber/fiber_services_lints/actions/workflows/ci.yml)

The analyzer plugin of the services side of a Fiber project: it reports, in `dart analyze` and in your editor, code of a services package that breaks the rules of Fiber, with a quick fix for most of them.

You never declare this package: it comes with `fiber_services`, and its rules run only in a package whose `analysis_options.yaml` includes `package:fiber_services/lints.yaml`. The rules cannot be silenced: `no_fiber_ignore` reports an `// ignore:` of a rule of the plugin. The rules shared with the app side come from [fiber_lint](https://pub.dev/packages/fiber_lint).

## Usage

The `analysis_options.yaml` of your services package starts with one line:

```yaml
include: package:fiber_services/lints.yaml
```

After the first `pub get`, restart the analysis server once so it loads the plugin. Then `dart analyze` reports the rules, and `dart run fiber_services:fix` applies their quick fixes to the whole package.

## What it checks

- A service lives in one file named after its contract, `clock_service.dart` for `ClockService`, with its implementation `ClockServiceImpl` and its helpers in one unnamed extension right below it.
- The contract of a service only holds what the app may read: models of `lib/models/`, other contracts, and read-only `Observable<T>` values.
- A preference belongs to the service that reads it.
- `lib/services.dart` exports the contracts and the models, never an implementation.
- `dispose()` releases every resource the implementation keeps, and `init()` sets every `late` field.
- Log groups and analytics events are named after their owner.

[CHANGELOG.md](https://github.com/d-fiber/fiber_services_lints/blob/main/CHANGELOG.md) lists every rule.
