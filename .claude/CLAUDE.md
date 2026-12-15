# fiber_services_lints

This repository holds the Dart package `fiber_services_lints`, at its root: the analyzer plugin of `fiber_services`. It is public and published on pub.dev. It comes from `fiber/services/lints` of the former monorepo `d-fiber/fiber_flutter`, whose history it keeps.

`fiber_services` (repository `d-fiber/fiber_services`) depends on it as `fiber_services_lints: ^1.0.0` and turns it on from `package:fiber_services/lints.yaml`. The shared rules come from `fiber_lint` on pub.dev. The package is pure Dart, without Flutter and without build hooks, because the analysis server compiles it.

## Commands

Run everything from the root of the repository:

| What | Command |
| --- | --- |
| dependencies | `dart pub get` |
| format | `dart format --set-exit-if-changed .` (120 columns, from `analysis_options.yaml`) |
| analyze | `dart analyze --fatal-infos` |
| test | `dart test` |
| coverage | `dart test --coverage-path=coverage/lcov.info --coverage-package=fiber_services_lints`, then `bash .github/scripts/check_coverage.sh coverage/lcov.info 95` |
| publish check | `dart pub publish --dry-run`, which must end without a warning |

To try a change in `fiber_services` before it is released, add an uncommitted `pubspec_overrides.yaml` to the clone of `fiber_services`:

```yaml
dependency_overrides:
  fiber_services_lints:
    path: ../fiber_services_lints
```

## Rules

- Every Dart file starts with the Fiber license header, the one of `LICENSE`, then a blank line.
- Commits and pull request titles follow Conventional Commits (`feat: ...`, `fix(rules): ...`), in English, without a final dot. `.github/scripts/check_title.sh` checks the title of a pull request.
- No commit, title or body mentions a tool or an AI, and none carries a `Co-Authored-By` trailer.
- Commits use the identity `Larsson <246274805+daf-ep@users.noreply.github.com>`. Set it in the clone with `git config user.name` and `git config user.email`, and check `git log --format='%ae %ce'` before each push.
- Every change goes through a pull request to `main`, squash-merged. Never push to `main` and never force-push.
- The CI thresholds stay as they are: coverage of at least 95 %, and a pana score with at most 10 missing points (the 10 points of the "all rights reserved" license).

## Releases

A release is a pull request that raises `version` in `pubspec.yaml` and adds `## x.y.z` at the top of `CHANGELOG.md`. Once it is merged, the CI tags `vx.y.z` and starts `publish.yml`, which waits for an approval on the `pub.dev` environment. The first version, 1.0.0, is published by hand from a clean clone of `main`.

The CHANGELOG follows the style of the packages of Fiber: `## x.y.z`, newest first, one bullet per change, each line starting with a verb in the third person (`Adds`, `Fixes`), nothing internal.
