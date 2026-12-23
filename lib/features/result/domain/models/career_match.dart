class CareerMatch {
  final String careerId;
  final String name;
  final double affinityPercentage;

  /// Componentes de la afinidad (0–100), conservados para desempatar de
  /// forma estable: 72 % ajuste del vector RIASEC + 28 % congruencia
  /// Holland. Por defecto 0 para rankings antiguos guardados sin ellos.
  final double profileScore;
  final double hollandCongruence;

  final String demandTag;

  CareerMatch({
    required this.careerId,
    required this.name,
    required this.affinityPercentage,
    this.profileScore = 0,
    this.hollandCongruence = 0,
    required this.demandTag,
  });
}
