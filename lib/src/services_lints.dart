// Copyright (C) 2026 Fiber
//
// All rights reserved. This script, including its code and logic, is the
// exclusive property of Fiber. Redistribution, reproduction,
// or modification of any part of this script is strictly prohibited
// without prior written permission from Fiber.
//
// Conditions of use:
// - The code may not be copied, duplicated, or used, in whole or in part,
//   for any purpose without explicit authorization.
// - Redistribution of this code, with or without modification, is not
//   permitted unless expressly agreed upon by Fiber.
// - The name "Fiber" and any associated branding, logos, or
//   trademarks may not be used to endorse or promote derived products
//   or services without prior written approval.
//
// Disclaimer:
// THIS SCRIPT AND ITS CODE ARE PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE, OR NON-INFRINGEMENT. IN NO EVENT SHALL
// Fiber BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
// EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING BUT NOT LIMITED TO LOSS OF USE,
// DATA, PROFITS, OR BUSINESS INTERRUPTION) ARISING OUT OF OR RELATED TO THE USE
// OR INABILITY TO USE THIS SCRIPT, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
//
// Unauthorized copying or reproduction of this script, in whole or in part,
// is a violation of applicable intellectual property laws and will result
// in legal action.

import 'package:fiber_lint/fiber_lint.dart';
import 'package:fiber_lint/rule_kit.dart';
import 'package:fiber_services_lints/src/fixes/analytics/rename_analytics_group.dart';
import 'package:fiber_services_lints/src/fixes/analytics/use_analytika_writer.dart';
import 'package:fiber_services_lints/src/fixes/database/write_table_name_in_snake_case.dart';
import 'package:fiber_services_lints/src/fixes/events/add_event_annotation.dart';
import 'package:fiber_services_lints/src/fixes/events/freeze_event.dart';
import 'package:fiber_services_lints/src/fixes/events/name_event_after_class.dart';
import 'package:fiber_services_lints/src/fixes/events/snake_case_event_name.dart';
import 'package:fiber_services_lints/src/fixes/flow/remove_async.dart';
import 'package:fiber_services_lints/src/fixes/jobs/add_job_annotation.dart';
import 'package:fiber_services_lints/src/fixes/jobs/delete_unique_getter.dart';
import 'package:fiber_services_lints/src/fixes/jobs/make_periodic_constructor_const.dart';
import 'package:fiber_services_lints/src/fixes/jobs/use_jobs_writer.dart';
import 'package:fiber_services_lints/src/fixes/layout/move_up_in_service_file.dart';
import 'package:fiber_services_lints/src/fixes/layout/order_contract_members.dart';
import 'package:fiber_services_lints/src/fixes/layout/order_service_extension_members.dart';
import 'package:fiber_services_lints/src/fixes/layout/order_service_impl_members.dart';
import 'package:fiber_services_lints/src/fixes/layout/sort_service_dependencies.dart';
import 'package:fiber_services_lints/src/fixes/lifecycle/delete_service_constructor.dart';
import 'package:fiber_services_lints/src/fixes/lifecycle/fix_timer_field.dart';
import 'package:fiber_services_lints/src/fixes/lifecycle/inline_into_initialize.dart';
import 'package:fiber_services_lints/src/fixes/lifecycle/keep_thirty_days.dart';
import 'package:fiber_services_lints/src/fixes/lifecycle/remove_empty_initialize.dart';
import 'package:fiber_services_lints/src/fixes/lifecycle/write_hook_signature.dart';
import 'package:fiber_services_lints/src/fixes/logs/declare_typed_log_message.dart';
import 'package:fiber_services_lints/src/fixes/logs/rename_log_group.dart';
import 'package:fiber_services_lints/src/fixes/naming/add_service_suffix.dart';
import 'package:fiber_services_lints/src/fixes/naming/rename_service_dependency.dart';
import 'package:fiber_services_lints/src/fixes/naming/rename_service_helper.dart';
import 'package:fiber_services_lints/src/fixes/naming/rename_service_impl.dart';
import 'package:fiber_services_lints/src/fixes/shape/add_service_annotation.dart';
import 'package:fiber_services_lints/src/fixes/shape/end_doc_sentence.dart';
import 'package:fiber_services_lints/src/fixes/shape/export_contract.dart';
import 'package:fiber_services_lints/src/fixes/shape/export_only_contracts.dart';
import 'package:fiber_services_lints/src/fixes/shape/extract_to_service_extension.dart';
import 'package:fiber_services_lints/src/fixes/shape/inline_service_helper.dart';
import 'package:fiber_services_lints/src/fixes/shape/make_service_internal.dart';
import 'package:fiber_services_lints/src/fixes/shape/move_to_service_extension.dart';
import 'package:fiber_services_lints/src/fixes/shape/return_read_only_view.dart';
import 'package:fiber_services_lints/src/fixes/shape/toggle_top_level_privacy.dart';
import 'package:fiber_services_lints/src/fixes/shape/use_observable_in_contract.dart';
import 'package:fiber_services_lints/src/fixes/shape/use_read_only_observable.dart';
import 'package:fiber_services_lints/src/fixes/shape/write_preference_key.dart';
import 'package:fiber_services_lints/src/fixes/shape/write_service_class_shape.dart';
import 'package:fiber_services_lints/src/fixes/streams/cancel_before_resubscribe.dart';
import 'package:fiber_services_lints/src/fixes/streams/drop_subscription_field.dart';
import 'package:fiber_services_lints/src/fixes/streams/extract_handler.dart';
import 'package:fiber_services_lints/src/fixes/streams/fix_subscription_field.dart';
import 'package:fiber_services_lints/src/fixes/streams/inline_handler.dart';
import 'package:fiber_services_lints/src/fixes/streams/keep_subscription_in_field.dart';
import 'package:fiber_services_lints/src/fixes/streams/move_cancel_into_listen_to.dart';
import 'package:fiber_services_lints/src/fixes/streams/move_out_of_listener.dart';
import 'package:fiber_services_lints/src/fixes/streams/rename_listener.dart';
import 'package:fiber_services_lints/src/rules/analytics/analytics_field_type.dart';
import 'package:fiber_services_lints/src/rules/analytics/analytics_group_name.dart';
import 'package:fiber_services_lints/src/rules/analytics/analytics_in_service.dart';
import 'package:fiber_services_lints/src/rules/analytics/analytics_name_format.dart';
import 'package:fiber_services_lints/src/rules/analytics/analytics_no_personal_data.dart';
import 'package:fiber_services_lints/src/rules/analytics/typed_analytics_only.dart';
import 'package:fiber_services_lints/src/rules/database/table_name_format.dart';
import 'package:fiber_services_lints/src/rules/events/event_annotation.dart';
import 'package:fiber_services_lints/src/rules/events/event_field_type.dart';
import 'package:fiber_services_lints/src/rules/events/event_in_service.dart';
import 'package:fiber_services_lints/src/rules/events/event_listen_in_initialize.dart';
import 'package:fiber_services_lints/src/rules/events/event_name_format.dart';
import 'package:fiber_services_lints/src/rules/events/event_name_matches_class.dart';
import 'package:fiber_services_lints/src/rules/events/event_service_scope.dart';
import 'package:fiber_services_lints/src/rules/events/typed_events_only.dart';
import 'package:fiber_services_lints/src/rules/flow/service_async_needs_await.dart';
import 'package:fiber_services_lints/src/rules/flow/service_no_swallowed_catch.dart';
import 'package:fiber_services_lints/src/rules/flow/service_override_single_guard.dart';
import 'package:fiber_services_lints/src/rules/jobs/background_job_access.dart';
import 'package:fiber_services_lints/src/rules/jobs/job_annotation.dart';
import 'package:fiber_services_lints/src/rules/jobs/job_every_constant.dart';
import 'package:fiber_services_lints/src/rules/jobs/job_field_type.dart';
import 'package:fiber_services_lints/src/rules/jobs/job_in_service_file.dart';
import 'package:fiber_services_lints/src/rules/jobs/job_name_format.dart';
import 'package:fiber_services_lints/src/rules/jobs/job_param_needs_default.dart';
import 'package:fiber_services_lints/src/rules/jobs/job_retry_without_attempts.dart';
import 'package:fiber_services_lints/src/rules/jobs/job_service_scope.dart';
import 'package:fiber_services_lints/src/rules/jobs/periodic_job_constructor.dart';
import 'package:fiber_services_lints/src/rules/jobs/periodic_job_unique.dart';
import 'package:fiber_services_lints/src/rules/jobs/service_no_jobs_facade.dart';
import 'package:fiber_services_lints/src/rules/layout/contract_member_order.dart';
import 'package:fiber_services_lints/src/rules/layout/model_in_models_folder.dart';
import 'package:fiber_services_lints/src/rules/layout/one_service_per_file.dart';
import 'package:fiber_services_lints/src/rules/layout/only_service_files_in_src.dart';
import 'package:fiber_services_lints/src/rules/layout/service_dependency_order.dart';
import 'package:fiber_services_lints/src/rules/layout/service_extension_layout.dart';
import 'package:fiber_services_lints/src/rules/layout/service_extension_member_order.dart';
import 'package:fiber_services_lints/src/rules/layout/service_file_order.dart';
import 'package:fiber_services_lints/src/rules/layout/service_impl_member_order.dart';
import 'package:fiber_services_lints/src/rules/layout/service_in_contract_file.dart';
import 'package:fiber_services_lints/src/rules/layout/service_in_src_folder.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/initialize_functions.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/late_field_set_in_initialize.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/retention_at_most_thirty_days.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/service_constructor.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/service_hook_signature.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/service_initialize_only.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/service_no_empty_initialize.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/service_single_database.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/service_start_order.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/service_timer_field.dart';
import 'package:fiber_services_lints/src/rules/lifecycle/time_from_clock_service.dart';
import 'package:fiber_services_lints/src/rules/logs/log_group_name.dart';
import 'package:fiber_services_lints/src/rules/logs/log_messages_in_service.dart';
import 'package:fiber_services_lints/src/rules/logs/log_name_format.dart';
import 'package:fiber_services_lints/src/rules/logs/typed_log_messages_only.dart';
import 'package:fiber_services_lints/src/rules/naming/service_dependency_name.dart';
import 'package:fiber_services_lints/src/rules/naming/service_file_name.dart';
import 'package:fiber_services_lints/src/rules/naming/service_helper_name.dart';
import 'package:fiber_services_lints/src/rules/naming/service_impl_name.dart';
import 'package:fiber_services_lints/src/rules/naming/service_name_format.dart';
import 'package:fiber_services_lints/src/rules/naming/service_name_suffix.dart';
import 'package:fiber_services_lints/src/rules/naming/service_reserved_names.dart';
import 'package:fiber_services_lints/src/rules/permissions/permission_request_in_initialize.dart';
import 'package:fiber_services_lints/src/rules/permissions/service_no_permissions_facade.dart';
import 'package:fiber_services_lints/src/rules/shape/barrel_exports_contracts.dart';
import 'package:fiber_services_lints/src/rules/shape/contract_exported.dart';
import 'package:fiber_services_lints/src/rules/shape/contract_no_stream_controller.dart';
import 'package:fiber_services_lints/src/rules/shape/contract_observable_state.dart';
import 'package:fiber_services_lints/src/rules/shape/contract_without_extension.dart';
import 'package:fiber_services_lints/src/rules/shape/documented_contract.dart';
import 'package:fiber_services_lints/src/rules/shape/empty_contract_internal.dart';
import 'package:fiber_services_lints/src/rules/shape/observable_in_contract.dart';
import 'package:fiber_services_lints/src/rules/shape/preference_from_another_service.dart';
import 'package:fiber_services_lints/src/rules/shape/preference_in_service_file.dart';
import 'package:fiber_services_lints/src/rules/shape/preference_key.dart';
import 'package:fiber_services_lints/src/rules/shape/private_service_dependencies.dart';
import 'package:fiber_services_lints/src/rules/shape/read_only_observable_from_service.dart';
import 'package:fiber_services_lints/src/rules/shape/read_only_observable_in_contract.dart';
import 'package:fiber_services_lints/src/rules/shape/service_annotation.dart';
import 'package:fiber_services_lints/src/rules/shape/service_class_shape.dart';
import 'package:fiber_services_lints/src/rules/shape/service_contract_types.dart';
import 'package:fiber_services_lints/src/rules/shape/service_doc_sentence.dart';
import 'package:fiber_services_lints/src/rules/shape/service_enum_in_its_file.dart';
import 'package:fiber_services_lints/src/rules/shape/service_getter_no_work.dart';
import 'package:fiber_services_lints/src/rules/shape/service_helper_inline.dart';
import 'package:fiber_services_lints/src/rules/shape/service_helpers_in_extension.dart';
import 'package:fiber_services_lints/src/rules/shape/service_impl_contract.dart';
import 'package:fiber_services_lints/src/rules/shape/service_json_by_hand.dart';
import 'package:fiber_services_lints/src/rules/shape/service_mutable_state_observable.dart';
import 'package:fiber_services_lints/src/rules/shape/service_no_services_facade.dart';
import 'package:fiber_services_lints/src/rules/shape/service_no_shadowing.dart';
import 'package:fiber_services_lints/src/rules/shape/service_no_static_state.dart';
import 'package:fiber_services_lints/src/rules/shape/service_overrides_call_extension.dart';
import 'package:fiber_services_lints/src/rules/shape/service_private_constants.dart';
import 'package:fiber_services_lints/src/rules/streams/service_stream_listener_alone.dart';
import 'package:fiber_services_lints/src/rules/streams/service_stream_listener_handler.dart';
import 'package:fiber_services_lints/src/rules/streams/service_stream_listener_name.dart';
import 'package:fiber_services_lints/src/rules/streams/service_stream_resubscribe.dart';
import 'package:fiber_services_lints/src/rules/streams/service_stream_subscription_field.dart';

/// The rules of the services side of a Fiber project only: its services, tables, preferences, jobs and events.
///
/// Add each rule here as a [Lint] with its fixes. The rules of both sides
/// belong to `commonLints` of fiber_lint.
final List<Lint> servicesLints = <Lint>[
  Lint(rule: ServiceInContractFile()),
  Lint(rule: OneServicePerFile()),
  Lint(rule: ServiceFileOrder(), fixes: <FixFactory>[MoveUpInServiceFile.new]),
  Lint(rule: ServiceNameSuffix(), fixes: <FixFactory>[AddServiceSuffix.new]),
  Lint(rule: ServiceFileName()),
  Lint(rule: ServiceImplName(), fixes: <FixFactory>[RenameServiceImpl.new]),
  Lint(rule: ServiceReservedNames()),
  Lint(rule: ServiceNameFormat(), fixes: <FixFactory>[WriteNameInSnakeCase.new]),
  Lint(rule: ServiceDependencyName(), fixes: <FixFactory>[RenameServiceDependency.new]),
  Lint(rule: ServiceHelperName(), fixes: <FixFactory>[RenameServiceHelper.new]),
  Lint(rule: ServiceTimerField(), fixes: <FixFactory>[FixTimerField.new]),
  Lint(rule: ServiceStartOrder()),
  Lint(rule: InitializeFunctions(), fixes: <FixFactory>[InlineIntoInitialize.new]),
  Lint(rule: TypedLogMessagesOnly(), fixes: <FixFactory>[DeclareTypedLogMessage.new]),
  Lint(rule: TypedAnalyticsOnly(), fixes: <FixFactory>[UseAnalytikaWriter.new]),
  Lint(rule: ServiceImplContract()),
  Lint(rule: ServiceAnnotation(), fixes: <FixFactory>[AddServiceAnnotation.new]),
  Lint(rule: ServiceClassShape(), fixes: <FixFactory>[WriteServiceClassShape.new]),
  Lint(rule: ServiceConstructor(), fixes: <FixFactory>[DeleteServiceConstructor.new]),
  Lint(rule: JobAnnotation(), fixes: <FixFactory>[AddJobAnnotation.new]),
  Lint(rule: JobInServiceFile()),
  Lint(rule: JobServiceScope()),
  Lint(rule: BackgroundJobAccess()),
  Lint(rule: PeriodicJobConstructor(), fixes: <FixFactory>[MakePeriodicConstructorConst.new]),
  Lint(rule: PeriodicJobUnique(), fixes: <FixFactory>[DeleteUniqueGetter.new]),
  Lint(rule: JobEveryConstant()),
  Lint(rule: JobFieldType()),
  Lint(rule: JobNameFormat(), fixes: <FixFactory>[WriteNameInSnakeCase.new]),
  Lint(rule: JobParamNeedsDefault()),
  Lint(rule: JobRetryWithoutAttempts()),
  Lint(rule: ServiceNoJobsFacade(), fixes: <FixFactory>[UseJobsWriter.new]),
  Lint(rule: EventAnnotation(), fixes: <FixFactory>[AddEventAnnotation.new]),
  Lint(rule: EventInService()),
  Lint(rule: EventNameFormat(), fixes: <FixFactory>[SnakeCaseEventName.new]),
  Lint(rule: EventNameMatchesClass(), fixes: <FixFactory>[NameEventAfterClass.new]),
  Lint(rule: EventFieldType(), fixes: <FixFactory>[FreezeEvent.new]),
  Lint(rule: EventServiceScope()),
  Lint(rule: TypedEventsOnly()),
  Lint(rule: EventListenInInitialize()),
  Lint(rule: PrivateServiceDependencies()),
  Lint(rule: LogMessagesInService()),
  Lint(rule: AnalyticsInService()),
  Lint(rule: AnalyticsFieldType()),
  Lint(rule: AnalyticsNoPersonalData()),
  Lint(rule: ObservableInContract(), fixes: <FixFactory>[UseObservableInContract.new]),
  Lint(rule: ModelInModelsFolder()),
  Lint(rule: ServiceInSrcFolder()),
  Lint(rule: OnlyServiceFilesInSrc()),
  Lint(rule: ServiceHelpersInExtension(), fixes: <FixFactory>[MoveToServiceExtension.new]),
  Lint(rule: ServiceExtensionLayout()),
  Lint(rule: ContractWithoutExtension()),
  Lint(rule: ServicePrivateConstants(), fixes: <FixFactory>[ToggleTopLevelPrivacy.new]),
  Lint(rule: ServiceEnumInItsFile(), fixes: <FixFactory>[ToggleTopLevelPrivacy.new]),
  Lint(rule: ServiceImplMemberOrder(), fixes: <FixFactory>[OrderServiceImplMembers.new]),
  Lint(rule: ContractMemberOrder(), fixes: <FixFactory>[OrderContractMembers.new]),
  Lint(rule: ServiceDependencyOrder(), fixes: <FixFactory>[SortServiceDependencies.new]),
  Lint(rule: ServiceExtensionMemberOrder(), fixes: <FixFactory>[OrderServiceExtensionMembers.new]),
  Lint(rule: ServiceContractTypes()),
  Lint(rule: ReadOnlyObservableInContract(), fixes: <FixFactory>[UseReadOnlyObservable.new]),
  Lint(rule: ReadOnlyObservableFromService(), fixes: <FixFactory>[ReturnReadOnlyView.new]),
  Lint(rule: DocumentedContract()),
  Lint(rule: PreferenceInServiceFile()),
  Lint(rule: PreferenceKey(), fixes: <FixFactory>[WritePreferenceKey.new]),
  Lint(rule: PreferenceFromAnotherService()),
  Lint(rule: BarrelExportsContracts(), fixes: <FixFactory>[ExportOnlyContracts.new]),
  Lint(rule: ContractExported(), fixes: <FixFactory>[ExportContract.new]),
  Lint(rule: EmptyContractInternal(), fixes: <FixFactory>[MakeServiceInternal.new]),
  Lint(rule: LateFieldSetInInitialize()),
  Lint(rule: TimeFromClockService()),
  Lint(rule: RetentionAtMostThirtyDays(), fixes: <FixFactory>[KeepThirtyDays.new]),
  Lint(rule: LogGroupName(), fixes: <FixFactory>[RenameLogGroup.new]),
  Lint(rule: LogNameFormat(), fixes: <FixFactory>[WriteNameInSnakeCase.new]),
  Lint(rule: TableNameFormat(), fixes: <FixFactory>[WriteTableNameInSnakeCase.new]),
  Lint(rule: AnalyticsGroupName(), fixes: <FixFactory>[RenameAnalyticsGroup.new]),
  Lint(rule: AnalyticsNameFormat(), fixes: <FixFactory>[WriteNameInSnakeCase.new]),
  Lint(rule: ServiceOverridesCallExtension(), fixes: <FixFactory>[ExtractToServiceExtension.new]),
  Lint(rule: ServiceHelperInline(), fixes: <FixFactory>[InlineServiceHelper.new]),
  Lint(rule: ServiceStreamListenerName(), fixes: <FixFactory>[RenameListener.new]),
  Lint(rule: ServiceStreamListenerAlone(), fixes: <FixFactory>[MoveOutOfListener.new]),
  Lint(rule: ServiceStreamListenerHandler(), fixes: <FixFactory>[InlineHandler.new, ExtractHandler.new]),
  Lint(rule: ServiceStreamResubscribe(), fixes: <FixFactory>[CancelBeforeResubscribe.new, MoveCancelIntoListenTo.new]),
  Lint(rule: ServiceNoSwallowedCatch()),
  Lint(rule: ServiceAsyncNeedsAwait(), fixes: <FixFactory>[RemoveAsync.new]),
  Lint(rule: ServiceNoStaticState()),
  Lint(rule: ServiceSingleDatabase()),
  Lint(rule: ContractNoStreamController()),
  Lint(rule: ContractObservableState()),
  Lint(rule: ServiceGetterNoWork()),
  Lint(rule: ServiceMutableStateObservable()),
  Lint(rule: ServiceInitializeOnly()),
  Lint(rule: ServiceNoPermissionsFacade()),
  Lint(rule: PermissionRequestInInitialize()),
  Lint(rule: ServiceHookSignature(), fixes: <FixFactory>[WriteHookSignature.new]),
  Lint(rule: ServiceNoEmptyInitialize(), fixes: <FixFactory>[RemoveEmptyInitialize.new]),
  Lint(rule: ServiceNoShadowing()),
  Lint(rule: ServiceNoServicesFacade()),
  Lint(rule: ServiceJsonByHand()),
  Lint(rule: ServiceOverrideSingleGuard()),
  Lint(rule: ServiceDocSentence(), fixes: <FixFactory>[EndDocSentence.new]),
  Lint(
    rule: ServiceStreamSubscriptionField(),
    fixes: <FixFactory>[DropSubscriptionField.new, KeepSubscriptionInField.new, FixSubscriptionField.new],
  ),
];
