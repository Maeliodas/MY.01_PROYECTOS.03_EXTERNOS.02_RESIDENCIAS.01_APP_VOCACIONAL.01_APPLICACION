import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/sync/sync_service.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/institutional_logos.dart';
import '../../../catalog/presentation/providers/catalog_providers.dart';
import '../../../profile/presentation/providers/profile_provider.dart';
import '../../../result/data/result_local_datasource.dart';
import '../../../result/domain/services/result_calculator.dart';
import '../../../result/presentation/providers/result_provider.dart';
import '../../data/test_local_datasource.dart';
import '../providers/test_provider.dart';

class ThankYouPage extends ConsumerStatefulWidget {
  const ThankYouPage({super.key});

  @override
  ConsumerState<ThankYouPage> createState() => _ThankYouPageState();
}

class _ThankYouPageState extends ConsumerState<ThankYouPage> {
  bool saving = true;
  String status = 'Calculando tu resultado…';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _save());
  }

  void _setStatus(String value) {
    if (mounted) setState(() => status = value);
  }

  Future<void> _save() async {
    final test = ref.read(testProvider);
    // Test incompleto: no hay resultado que mostrar, se regresa al test.
    if (test.questions.isEmpty || test.answers.length < test.questions.length) {
      if (mounted) context.go('/test');
      return;
    }
    try {
      final careers = await ref.read(careersCatalogProvider.future);
      _setStatus('Calculando tu resultado…');
      final riasec = ResultCalculator.calculate(test.answers, test.questions);
      final ranking = ResultCalculator.calculateCareerMatches(
        riasec,
        careers,
      );
      if (ranking.isEmpty) {
        if (mounted) setState(() => saving = false);
        return;
      }
      final sessionId =
          test.sessionId ?? DateTime.now().millisecondsSinceEpoch.toString();
      // La pregunta abierta es obligatoria: si existe pregunta para el
      // departamento del top 1 y aún no hay respuesta, se regresa a ella.
      // Se fija el top calculado aquí para que coincida con lo guardado.
      final topCareer = ranking.first;
      String topDepartment = '';
      for (final c in careers) {
        if (c.id == topCareer.careerId) {
          topDepartment = c.department;
          break;
        }
      }
      final needsOpen = topDepartment.isNotEmpty &&
          (await ref.read(departmentQuestionsProvider.future))
              .any((q) => q.department == topDepartment);
      if (needsOpen) {
        final openAnswers =
            await TestLocalDatasource().getCareerOpenAnswers(sessionId);
        final hasTopAnswer = openAnswers.any(
          (a) =>
              (a['career_id'] ?? '') == topCareer.careerId &&
              (a['answer'] ?? '').trim().length >= 10,
        );
        if (!hasTopAnswer) {
          if (mounted) context.go('/open-question');
          return;
        }
      }
      _setStatus('Guardando tu resultado…');
      final datasource = ref.read(resultDatasourceProvider);
      // Guardia de reentrada: si esta sesión ya guardó resultado, se
      // reutiliza el mismo id en vez de duplicar historial y evaluación.
      final existingResult = await datasource.getBySessionId(sessionId);
      final resultId = existingResult?['id']?.toString() ??
          await datasource.saveResult(
            sessionId: sessionId,
            scoreR: riasec.scoreR,
            scoreI: riasec.scoreI,
            scoreA: riasec.scoreA,
            scoreS: riasec.scoreS,
            scoreE: riasec.scoreE,
            scoreC: riasec.scoreC,
            hollandCode: riasec.hollandCode,
            topCareerId: topCareer.careerId,
            topCareerName: topCareer.name,
            topCareerAffinity: topCareer.affinityPercentage,
            fullRanking: ranking
                .map((c) => {
                      'career_id': c.careerId,
                      'name': c.name,
                      'affinity': c.affinityPercentage,
                      'profile': c.profileScore,
                      'congruence': c.hollandCongruence,
                      'cIndex': c.cIndex,
                    })
                .toList(),
          );

      var profile = ref.read(profileProvider);
      if (profile == null) {
        // El perfil puede no haber terminado de cargar: se fuerza la carga
        // antes de rendirse, para que el envío sí se intente o se encole.
        await ref.read(profileProvider.notifier).loadProfile();
        profile = ref.read(profileProvider);
      }
      if (profile != null) {
        _setStatus('Enviando tu resultado…');
        final startedAt =
            await TestLocalDatasource().getSessionStartedAt(sessionId);
        await SyncService().processStudentResult(
          resultId: resultId,
          sessionId: sessionId,
          profile: profile,
          riasec: riasec,
          topCareer: topCareer,
          itemAnswers: test.answers,
          orderedQuestions: test.questions,
          startedAt: startedAt,
        );
      }
      ref.invalidate(latestResultProvider);
      ref.invalidate(resultHistoryProvider);
    } catch (error) {
      debugPrint(
          'ThankYouPage: no se pudo completar el guardado/envío: $error');
      // Se conserva el resultado local ya guardado (si existe) y se muestra
      // la pantalla para continuar; la cola reintentará el envío.
    }
    if (mounted) setState(() => saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = dark ? AppColors.textPrimaryDark : AppColors.textPrimary;
    final secondaryColor =
        dark ? AppColors.textSecondaryDark : AppColors.textSecondary;
    final accentColor = dark ? AppColors.primaryOnDark : AppColors.primary;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(
                  color: dark
                      ? AppColors.primaryOnDarkContainer
                      : AppColors.blue100,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check_circle_rounded,
                  size: 72,
                  color: accentColor,
                ),
              ),
              const SizedBox(height: 26),
              Text(
                '¡Gracias por responder!',
                textAlign: TextAlign.center,
                style: AppTypography.display.copyWith(color: titleColor),
              ),
              const SizedBox(height: 12),
              Text(
                'Tus datos han sido procesados. Ya puedes descubrir tu vocación y las carreras más afines.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  height: 1.45,
                  color: secondaryColor,
                ),
              ),
              const SizedBox(height: 40),
              if (saving)
                Text(
                  status,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: secondaryColor,
                  ),
                ),
              if (saving) const SizedBox(height: 12),
              PrimaryButton(
                text: saving ? 'Procesando...' : 'Ver mis resultados',
                icon: saving ? null : Icons.arrow_forward_rounded,
                isLoading: saving,
                onPressed: saving ? null : () => context.go('/result-analysis'),
              ),
              const SizedBox(height: 44),
              const InstitutionalFooter(showNames: false),
            ],
          ),
        ),
      ),
    );
  }
}
