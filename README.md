# fiber_services_lints

An analyzer plugin for the services side of a Fiber project: its services, tables, preferences and jobs. It holds the rules of how Fiber services are written, so `dart analyze` and your editor point at a broken rule while you type, instead of a review weeks later.

## Install

A services package that depends on `fiber_services` already has it. Its `analysis_options.yaml` starts with one line:

```yaml
include: package:fiber_services/lints.yaml
```

After the first `pub get`, restart the analysis server once so it loads the plugin.

The package is nested in `fiber_services`, at `fiber/services/lints`, and ships with it: a project never declares it. It stays pure Dart, without Flutter or a package with build hooks, since the analysis server compiles a plugin with `dart compile`, which refuses both.

## Rules

The plugin checks the rules shared by both sides, from [fiber_lint_foundation](../../../packages/lint_foundation/README.md), such as `prefer_arrow_body`. Its own rules, those of the services side only, will be listed here with what they report and how to fix them.

## Add a rule

A rule of the services side follows the layout of fiber_lint_foundation: the rule in `lib/src/rules/<category>/`, its fix in `lib/src/fixes/<category>/`, its tests in `test/src/rules/<category>/`, then one line in the list of `lib/src/services_lints.dart`.
