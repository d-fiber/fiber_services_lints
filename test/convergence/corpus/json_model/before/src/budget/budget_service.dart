import 'package:fiber_services/fiber_services.dart';

import '../../models/budget/cost.dart';

final PreferenceObject<Cost> _budget = PreferenceObject(
  key: 'budget',
  defaultValue: const Cost(minorUnits: 5000, currencyCode: 'EUR'),
);

/// Keeps the budget of the user.
abstract interface class BudgetService {
  /// The budget, kept between two launches.
  Observable<Cost> get budget;

  /// Reads a budget sent by the server.
  Cost parse(Object? body);
}

@Service()
final class BudgetServiceImpl extends ServiceImpl implements BudgetService {
  @override
  Observable<Cost> get budget => _budget.observable();

  @override
  Cost parse(Object? body) => readCost(body);
}

extension on BudgetServiceImpl {
  Cost readCost(Object? body) => Cost.fromJson(body);
}
