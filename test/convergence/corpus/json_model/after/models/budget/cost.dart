/// An amount of money, in the minor units of its currency.
final class Cost {
  /// The amount, in cents for euros.
  final int minorUnits;

  /// The code of the currency, such as `EUR`.
  final String currencyCode;

  /// The cost of [minorUnits] in [currencyCode].
  const Cost({required this.minorUnits, required this.currencyCode});

  /// The cost written by [toJson].
  factory Cost.fromJson(Object? json) {
    final map = json! as Map<String, Object?>;
    return Cost(minorUnits: map['minor_units']! as int, currencyCode: map['currency']! as String);
  }

  /// The cost as JSON.
  Map<String, Object?> toJson() => <String, Object?>{'minor_units': minorUnits, 'currency': currencyCode};
}
