## 1.0.0

* Provides the `fiber_services_lints` analyzer plugin, which `package:fiber_services/lints.yaml` turns on in a services package.
* Registers the rules of `fiber_lint_foundation` with their quick fixes, such as `prefer_arrow_body`, `named_parameters_from_two`, `use_log` and `no_fiber_ignore`, as warnings.
* Exports `servicesLints`, the rules of the services side, which `dart run fiber_services:fix` applies with the shared rules.
