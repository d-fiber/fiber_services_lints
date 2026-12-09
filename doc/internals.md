# fiber_services_lints internals

For the people who change this package: why it is a package of its own, where a rule lives and how it is tested. The [README](../README.md) and the docs site are for the people who use it.

## Why a package of its own

The analysis server compiles a plugin with `dart compile`, which refuses Flutter and any package with build hooks. `fiber_services` needs both, so its plugin lives here, in pure Dart, nested in `fiber/services/lints`, and `fiber_services` depends on it. `dart run bin/check_analyzer_plugins.dart`, from `tool/ci` at the root of the repository, fails as soon as this package reaches Flutter or a package with build hooks, even through another package.

`lib/lints.yaml` of `fiber_services` loads the plugin with a `path:`, which is why a project never declares it.

| Library | What it holds |
| --- | --- |
| `main.dart` | `ServicesPlugin`, the plugin the analysis server loads. It registers `commonLints` of `fiber_lint_foundation`, then `servicesLints`. |
| `services_lints.dart` | `servicesLints`, the rules of the services side, which `bin/fix.dart` of `fiber_services` also applies. |

## Adding a rule

A rule of the services side follows the layout of `fiber_lint_foundation`:

```
lib/src/rules/<category>/<rule_name>.dart        the rule
lib/src/fixes/<category>/<fix_name>.dart         its quick fix, if it has one
lib/src/analysis/<topic>/                        code that a rule and its fix both need
test/src/rules/<category>/<rule_name>_test.dart  its tests
```

Then it is one `Lint` in the list of `lib/src/services_lints.dart`. A rule about how Dart is written, whatever the side, goes in `commonLints` of `fiber_lint_foundation` instead. Document the rule in `docs/tooling/services-lints.mdx`, the page [fiber_services_lints](https://docs.page/d-fiber/fiber_flutter/tooling/services-lints#rules) of the docs site.

## Testing

```shell
dart pub get
dart test
```
