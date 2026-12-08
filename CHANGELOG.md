## Unreleased

- Builds on `fiber_lint_foundation`, in `packages/lint_foundation`, the new name of `fiber_common_lints`: the shared rules and the `Lint` model are the same.
- The package moves from `packages/lints/services` to `fiber/services/lints`, nested in `fiber_services`. Its name, its rules and the name of the plugin, `fiber_services_lints`, do not change, so `// ignore: fiber_services_lints/<rule>` and `package:fiber_services/lints.yaml` stay the same.

## 1.0.0

- **Breaking**: the package services_lints is renamed fiber_services_lints: import `package:fiber_services_lints/...` and declare `fiber_services_lints` in the pubspec. No class changes its name.
- First version: the `services_lints` plugin, turned on by `package:fiber_services/lints.yaml`, which checks the rules of common_lints, `prefer_arrow_body` first.
