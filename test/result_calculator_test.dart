import 'package:app_vocacional/core/constants/riasec_constants.dart';
import 'package:app_vocacional/features/catalog/domain/models/catalog_models.dart';
import 'package:app_vocacional/features/result/domain/models/career_match.dart';
import 'package:app_vocacional/features/result/domain/models/riasec_result.dart';
import 'package:app_vocacional/features/result/domain/services/result_calculator.dart';
import 'package:app_vocacional/features/test/domain/models/question.dart';
import 'package:flutter_test/flutter_test.dart';

Question _q(int id, RiasecDimension d) =>
    Question(id: id, text: 'P$id', dimension: d);

List<Question> _six() => [
      _q(1, RiasecDimension.realistic),
      _q(2, RiasecDimension.investigative),
      _q(3, RiasecDimension.artistic),
      _q(4, RiasecDimension.social),
      _q(5, RiasecDimension.enterprising),
      _q(6, RiasecDimension.conventional),
    ];

void main() {
  group('ResultCalculator.calculate', () {
    test('normaliza cada dimensión a la escala 0–50', () {
      final questions = [
        _q(1, RiasecDimension.realistic),
        _q(2, RiasecDimension.realistic),
        _q(3, RiasecDimension.investigative),
      ];
      final result = ResultCalculator.calculate(
        {1: 10, 2: 0, 3: 10},
        questions,
      );
      // R: promedio 5/10 -> 25; I: 10/10 -> 50; sin respuestas -> 0.
      expect(result.scoreR, 25);
      expect(result.scoreI, 50);
      expect(result.scoreA, 0);
      expect(result.hollandCode, 'IRA');
    });

    test('ignora respuestas de preguntas fuera del cuestionario', () {
      final result = ResultCalculator.calculate(
        {1: 10, 999: 10},
        [_q(1, RiasecDimension.realistic)],
      );
      expect(result.scoreR, 50);
      expect(result.scoreI, 0);
    });

    test('acota valores fuera del rango 0–10', () {
      final result = ResultCalculator.calculate(
        {1: 99, 2: -5},
        [
          _q(1, RiasecDimension.realistic),
          _q(2, RiasecDimension.investigative),
        ],
      );
      expect(result.scoreR, 50);
      expect(result.scoreI, 0);
    });

    test('desempata el código Holland por el orden RIASEC', () {
      final result = ResultCalculator.calculate(
        {1: 10, 2: 10, 3: 10, 4: 10, 5: 10, 6: 10},
        _six(),
      );
      expect(result.hollandCode, 'RIA');
    });
  });

  group('ResultCalculator.calculateCareerMatches', () {
    CareerCatalog career(
      String id,
      String code,
      Map<String, double> weights,
    ) =>
        CareerCatalog(
          id: id,
          name: 'Carrera $id',
          description: '',
          hollandCode: code,
          department: 'Dept',
          weights: weights,
          questionIds: const [],
        );

    test('ordena por afinidad y respeta el rango 0–100', () {
      final questions = _six();
      final riasec = ResultCalculator.calculate(
        {1: 10, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0},
        questions,
      );
      final matches = ResultCalculator.calculateCareerMatches(riasec, [
        career('c1', 'C', {'C': 10}),
        career('r1', 'R', {'R': 10}),
      ]);
      expect(matches.map((m) => m.careerId).toList(), ['r1', 'c1']);
      for (final m in matches) {
        expect(m.affinityPercentage, inInclusiveRange(0, 100));
      }
      expect(matches.first.affinityPercentage,
          greaterThan(matches.last.affinityPercentage));
    });

    test('omite carreras sin código o sin nombre', () {
      final riasec = ResultCalculator.calculate({1: 5}, _six());
      final matches = ResultCalculator.calculateCareerMatches(riasec, [
        career('x', '', {'R': 10}),
        career('y', 'R', {'R': 10}),
      ]);
      expect(matches.map((m) => m.careerId).toList(), ['y']);
    });

    test('sin carreras devuelve lista vacía', () {
      final riasec = ResultCalculator.calculate({1: 5}, _six());
      expect(ResultCalculator.calculateCareerMatches(riasec, []), isEmpty);
    });
  });

  group('ResultCalculator.sortMatches (desempate con sentido)', () {
    CareerMatch match({
      required String name,
      required double affinity,
      double congruence = 0,
      double profile = 0,
      double cIndex = 0,
    }) =>
        CareerMatch(
          careerId: name,
          name: name,
          affinityPercentage: affinity,
          hollandCongruence: congruence,
          profileScore: profile,
          cIndex: cIndex,
          demandTag: '',
        );

    test('afinidad empatada: gana mayor congruencia, no el alfabético', () {
      final matches = [
        match(name: 'aaa', affinity: 80, congruence: 10, profile: 90),
        match(name: 'zzz', affinity: 80, congruence: 50, profile: 10),
      ];
      ResultCalculator.sortMatches(matches);
      expect(matches.map((m) => m.name).toList(), ['zzz', 'aaa']);
    });

    test('congruencia empatada: gana mayor ajuste de perfil', () {
      final matches = [
        match(name: 'aaa', affinity: 80, congruence: 40, profile: 10),
        match(name: 'zzz', affinity: 80, congruence: 40, profile: 70),
      ];
      ResultCalculator.sortMatches(matches);
      expect(matches.map((m) => m.name).toList(), ['zzz', 'aaa']);
    });

    test('todo empatado: nombre ascendente como último recurso', () {
      final matches = [
        match(name: 'zzz', affinity: 80, congruence: 40, profile: 10),
        match(name: 'aaa', affinity: 80, congruence: 40, profile: 10),
      ];
      ResultCalculator.sortMatches(matches);
      expect(matches.map((m) => m.name).toList(), ['aaa', 'zzz']);
    });

    test('la afinidad manda sobre congruencia y nombre', () {
      final matches = [
        match(name: 'aaa', affinity: 70, congruence: 99, profile: 99),
        match(name: 'zzz', affinity: 90, congruence: 0, profile: 0),
      ];
      ResultCalculator.sortMatches(matches);
      expect(matches.map((m) => m.name).toList(), ['zzz', 'aaa']);
    });

    test('misma décima mostrada: manda el índice C, no la centésima', () {
      final matches = [
        match(name: 'aaa', affinity: 54.24, congruence: 99, cIndex: 15),
        match(name: 'zzz', affinity: 54.21, congruence: 0, cIndex: 18),
      ];
      ResultCalculator.sortMatches(matches);
      expect(matches.map((m) => m.name).toList(), ['zzz', 'aaa']);
    });

    test('décima distinta: manda la décima aunque el C sea menor', () {
      final matches = [
        match(name: 'aaa', affinity: 54.24, cIndex: 18),
        match(name: 'zzz', affinity: 54.26, cIndex: 0),
      ];
      ResultCalculator.sortMatches(matches);
      expect(matches.map((m) => m.name).toList(), ['zzz', 'aaa']);
    });

    test('hollandCIndex: idéntico 18, un intercambio 15, opuesto 0', () {
      expect(
          ResultCalculator.hollandCIndex(['I', 'C', 'R'], ['I', 'C', 'R']), 18);
      expect(
          ResultCalculator.hollandCIndex(['I', 'C', 'R'], ['I', 'R', 'C']), 15);
      expect(
          ResultCalculator.hollandCIndex(['R', 'I', 'A'], ['S', 'E', 'C']), 0);
      expect(
          ResultCalculator.hollandCIndex(['R', 'I', 'A'], ['I', 'A', 'R']), 11);
    });

    test('isLowDifferentiation: rango chico sí, rango amplio no', () {
      RiasecResult scores(
              double r, double i, double a, double s, double e, double c) =>
          RiasecResult(
            scoreR: r,
            scoreI: i,
            scoreA: a,
            scoreS: s,
            scoreE: e,
            scoreC: c,
            hollandCode: 'RIA',
          );
      expect(
          ResultCalculator.isLowDifferentiation(scores(25, 25, 25, 25, 25, 25)),
          isTrue);
      expect(
          ResultCalculator.isLowDifferentiation(scores(30, 25, 28, 26, 27, 25)),
          isTrue);
      expect(
          ResultCalculator.isLowDifferentiation(scores(31, 25, 28, 26, 27, 25)),
          isFalse);
      expect(
          ResultCalculator.isLowDifferentiation(scores(50, 10, 10, 10, 10, 10)),
          isFalse);
    });

    test('congruencia C: código idéntico gana con igual perfil de pesos', () {
      final riasec = RiasecResult(
        scoreR: 10,
        scoreI: 50,
        scoreA: 10,
        scoreS: 10,
        scoreE: 10,
        scoreC: 40,
        hollandCode: 'ICR',
      );
      CareerCatalog career(String id, String code) => CareerCatalog(
            id: id,
            name: id,
            description: '',
            hollandCode: code,
            department: 'Dept',
            weights: const {'I': 10},
            questionIds: const [],
          );
      final matches = ResultCalculator.calculateCareerMatches(riasec, [
        career('irc', 'IRC'),
        career('icr', 'ICR'),
      ]);
      expect(matches.first.careerId, 'icr');
      expect(matches.first.hollandCongruence, 100);
      expect(matches.last.hollandCongruence, closeTo(15 / 18 * 100, 0.001));
    });

    test('el ranking calculado llena los componentes de afinidad', () {
      final riasec = ResultCalculator.calculate({1: 10}, _six());
      final matches = ResultCalculator.calculateCareerMatches(riasec, [
        const CareerCatalog(
          id: 'c1',
          name: 'Uno',
          description: '',
          hollandCode: 'RIA',
          department: 'Dept',
          weights: {'R': 10, 'I': 5},
          questionIds: [],
        ),
      ]);
      expect(matches.single.profileScore, inInclusiveRange(0, 100));
      expect(matches.single.hollandCongruence, inInclusiveRange(0, 100));
      expect(matches.single.cIndex, inInclusiveRange(0, 18));
    });
  });
}
