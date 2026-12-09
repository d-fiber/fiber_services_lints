# fiber_services_lints

The analyzer plugin of the services side of a Fiber project: it reports, in `dart analyze` and in your editor, code of a services package that breaks the rules of Fiber.

A services package never declares it. It comes with [fiber_services](../README.md), and the rules run only in a package that includes `package:fiber_services/lints.yaml`. The rules cannot be silenced: `no_fiber_ignore` reports an `// ignore:` of a rule of the plugin.

## Usage

The `analysis_options.yaml` of your services package starts with one line:

```yaml
include: package:fiber_services/lints.yaml
```

After the first `pub get`, restart the analysis server once so it loads the plugin.

## Documentation

The [fiber_services_lints documentation](https://docs.page/d-fiber/fiber_flutter/tooling/services-lints) covers the rules and how to fix a whole package, and [the rules of fiber_lint_foundation](https://docs.page/d-fiber/fiber_flutter/tooling/lint-foundation#the-rules) documents each rule.

For maintainers, [fiber_services_lints internals](https://docs.page/d-fiber/fiber_flutter/contributing/tooling/services-lints) describes how the plugin is built. The changes are in [CHANGELOG.md](CHANGELOG.md).
