## 1.0.0

* Provides the `fiber_services_lints` analyzer plugin, which `package:fiber_services/lints.yaml` turns on in a services package.
* Registers the rules of `fiber_lint_foundation` with their quick fixes, such as `prefer_arrow_body`, `named_parameters_from_two`, `use_log` and `no_fiber_ignore`, as warnings.
* Exports `servicesLints`, the rules of the services side, which `dart run fiber_services:fix` applies with the shared rules.
* Provides the rules of the services, which keep a service in one file named after its contract (`clock_service.dart` for `ClockService`): `service_in_contract_file`, `service_file_order` (constants, log messages, contract, then implementations), `service_name_suffix`, `service_file_name`, `service_impl_name` (`ClockServiceImpl`), `service_impl_contract`, `service_annotation`, `private_service_dependencies`, `log_messages_in_service` and `observable_in_contract`. `service_file_order`, `service_name_suffix`, `service_impl_name`, `service_annotation` and `observable_in_contract` have a quick fix.
