# fiber_services_lints

The analyzer plugin of the services side of a Fiber project: it reports, in `dart analyze` and in your editor, code of a services package that breaks the rules of Fiber.

A services package never declares it. It comes with [fiber_services](../README.md), and the rules run only in a package that includes `package:fiber_services/lints.yaml`.

## Usage

The `analysis_options.yaml` of your services package starts with one line:

```yaml
include: package:fiber_services/lints.yaml
```

After the first `pub get`, restart the analysis server once so it loads the plugin. Every rule is on from then on, as a warning, with nothing to list.

The rules cannot be silenced: `no_fiber_ignore` reports an `// ignore: fiber_services_lints/<rule>`, an `// ignore_for_file:` of a rule of the plugin, and `type=lint`. Fix the code instead; [Silencing a rule](../../../packages/lint/README.md#silencing-a-rule) lists the exceptions a rule allows.

## Rules

The plugin checks the rules that hold on both sides of a Fiber project, such as `prefer_arrow_body`, `use_log` and `no_fiber_ignore`, and has no rule of its own yet. Each rule is documented, with what it reports and how to fix it, in [the rules of fiber_lint_foundation](../../../packages/lint/README.md#the-rules).

## Fixing a whole package

Your editor applies a quick fix one diagnostic at a time. To apply them all, run from the services package:

```shell
dart run fiber_services:fix
dart run fiber_services:fix lib/tasks
```

Without arguments it fixes the whole package; otherwise the files and folders you give it.
