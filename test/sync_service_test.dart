import 'package:app_vocacional/core/network/dashboard_api.dart';
import 'package:app_vocacional/core/sync/sync_queue.dart';
import 'package:app_vocacional/core/sync/sync_service.dart';
import 'package:app_vocacional/features/avatar/domain/models/avatar_config.dart';
import 'package:app_vocacional/features/profile/data/repositories/profile_repository.dart';
import 'package:app_vocacional/features/profile/domain/entities/user_profile.dart';
import 'package:app_vocacional/features/result/data/result_local_datasource.dart';
import 'package:app_vocacional/features/result/domain/models/career_match.dart';
import 'package:app_vocacional/features/result/domain/models/riasec_result.dart';
import 'package:app_vocacional/core/constants/riasec_constants.dart';
import 'package:app_vocacional/features/test/data/test_local_datasource.dart';
import 'package:app_vocacional/features/test/domain/models/question.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApi extends DashboardApi {
  bool sendResult = true;
  int sendCalls = 0;
  Map<String, dynamic>? suggestionStatus;
  int statusCalls = 0;

  @override
  Future<bool> sendEvaluation(Map<String, dynamic> payload) async {
    sendCalls++;
    return sendResult;
  }

  @override
  Future<Map<String, dynamic>?> fetchSuggestionStatus({
    required String kind,
    required String name,
    String? variant,
    String? municipalityId,
    String? stateId,
  }) async {
    statusCalls++;
    return suggestionStatus;
  }
}

class _FakeProfiles extends ProfileRepository {
  Map<String, Object?>? state;
  final List<Map<String, Object?>> updates = [];

  @override
  Future<Map<String, Object?>?> getPendingSchoolState(String profileId) async =>
      state;

  @override
  Future<void> updatePendingSchool({
    required String profileId,
    required String? status,
    String? schoolId,
    bool clearPending = false,
    String? pendingName,
  }) async {
    updates.add({
      'status': status,
      'school_id': schoolId,
      'clearPending': clearPending,
    });
  }
}

class _FakeItem {
  _FakeItem(this.id, this.payload, this.attempts, this.status);
  final String id;
  final Map<String, dynamic> payload;
  int attempts;
  String status;
}

class _FakeQueue extends SyncQueue {
  final List<_FakeItem> items = [];
  Map<String, dynamic>? lastPayload;

  @override
  Future<void> addToQueue({
    required String id,
    required String sessionId,
    required Map<String, dynamic> payload,
  }) async {
    lastPayload = payload;
    items.removeWhere((i) => i.id == id);
    items.add(_FakeItem(id, payload, 0, 'pending'));
  }

  @override
  Future<List<SyncItem>> getPendingItems() async => items
      .where((i) => i.status == 'pending')
      .map((i) => SyncItem(
            id: i.id,
            sessionId: 's',
            payload: i.payload,
            attempts: i.attempts,
          ))
      .toList();

  @override
  Future<void> remove(String id) async => items.removeWhere((i) => i.id == id);

  @override
  Future<void> incrementAttempts(String id, int currentAttempts) async {
    for (final i in items) {
      if (i.id == id) i.attempts = currentAttempts + 1;
    }
  }

  @override
  Future<void> markFailed(String id) async {
    for (final i in items) {
      if (i.id == id) i.status = 'failed';
    }
  }

  @override
  Future<void> resetAttempts(String id) async {
    for (final i in items) {
      if (i.id == id) {
        i.status = 'pending';
        i.attempts = 0;
      }
    }
  }

  @override
  Future<int> resetFailed() async {
    var n = 0;
    for (final i in items) {
      if (i.status == 'failed') {
        i.status = 'pending';
        i.attempts = 0;
        n++;
      }
    }
    return n;
  }

  @override
  Future<String?> getStatus(String id) async {
    for (final i in items) {
      if (i.id == id) return i.status;
    }
    return null;
  }
}

class _FakeResults extends ResultLocalDatasource {
  final Set<String> synced = {};

  @override
  Future<void> markSynced(String resultId) async => synced.add(resultId);

  @override
  Future<bool> isSynced(String resultId) async => synced.contains(resultId);
}

class _FakeTests extends TestLocalDatasource {
  @override
  Future<List<Map<String, String>>> getCareerOpenAnswers(
          String sessionId) async =>
      [];

  @override
  Future<DateTime?> getSessionStartedAt(String sessionId) async => null;
}

SyncService _service({
  required _FakeApi api,
  required _FakeQueue queue,
  required _FakeResults results,
  required bool backend,
  _FakeProfiles? profiles,
}) =>
    SyncService(
      api: api,
      queue: queue,
      results: results,
      tests: _FakeTests(),
      profiles: profiles ?? _FakeProfiles(),
      hasBackend: () async => backend,
    );

UserProfile _profile({
  List<String> languageIds = const [],
  List<String> languagesList = const [],
  List<String?> languageVariants = const [],
  String? stateId = '20',
  String? municipalityId = '20-184',
  String? schoolId,
  String? pendingSchoolName,
  String? pendingSchoolStatus,
}) =>
    UserProfile(
      id: 'p1',
      name: 'Ana',
      age: 17,
      gender: 'Femenino',
      stateId: stateId,
      state: 'Oaxaca',
      municipalityId: municipalityId,
      municipality: 'Tuxtepec',
      schoolId: schoolId,
      pendingSchoolName: pendingSchoolName,
      pendingSchoolStatus: pendingSchoolStatus,
      school: 'Escuela',
      speaksLanguages: languagesList.isNotEmpty,
      languageIds: languageIds,
      languagesList: languagesList,
      languageVariants: languageVariants,
      avatarConfig: const AvatarConfig(
        baseAvatarId: 'avatar_01',
        avatarPath: 'assets/avatars/avatar_01.png',
      ),
      createdAt: DateTime(2026, 1, 1),
    );

Future<bool> _process(SyncService s, {UserProfile? profile}) =>
    s.processStudentResult(
      resultId: 'r1',
      sessionId: 's1',
      profile: profile ?? _profile(),
      riasec: RiasecResult(
        scoreR: 10,
        scoreI: 0,
        scoreA: 0,
        scoreS: 0,
        scoreE: 0,
        scoreC: 0,
        hollandCode: 'RIA',
      ),
      topCareer: CareerMatch(
        careerId: 'isc',
        name: 'Sistemas',
        affinityPercentage: 80,
        demandTag: '',
      ),
    );

void main() {
  group('SyncService.processStudentResult (encolar primero)', () {
    test('sin backend: queda en cola sin intentar envío', () async {
      final api = _FakeApi();
      final queue = _FakeQueue();
      final service = _service(
          api: api, queue: queue, results: _FakeResults(), backend: false);

      expect(await _process(service), isFalse);
      expect(api.sendCalls, 0);
      expect(queue.items.single.status, 'pending');
    });

    test('con backend y envío OK: sale de la cola y queda sincronizado',
        () async {
      final api = _FakeApi()..sendResult = true;
      final queue = _FakeQueue();
      final results = _FakeResults();
      final service =
          _service(api: api, queue: queue, results: results, backend: true);

      expect(await _process(service), isTrue);
      expect(api.sendCalls, 1);
      expect(queue.items, isEmpty);
      expect(await results.isSynced('r1'), isTrue);
    });

    test('lenguas e idiomas viajan como objetos {name, variant}', () async {
      final api = _FakeApi();
      final queue = _FakeQueue();
      final service = _service(
          api: api, queue: queue, results: _FakeResults(), backend: false);
      final profile = _profile(
        languageIds: ['lan_1', 'idioma_1'],
        languagesList: ['Mixteco', 'Inglés'],
        languageVariants: ['Alta', null],
      );

      expect(await _process(service, profile: profile), isFalse);

      final student = queue.items.single.payload['student'] as Map;
      expect(student['languages'], [
        {'name': 'Mixteco', 'variant': 'Alta'},
      ]);
      expect(student['idioms'], [
        {'name': 'Inglés', 'variant': null},
      ]);
      // Los ids de catálogo no cambian (cada variante es su propia fila).
      expect(student['language_ids'], ['lan_1', 'idioma_1']);
    });

    test('calidad e item_answers viajan en el payload', () async {
      final api = _FakeApi();
      final queue = _FakeQueue();
      final service = _service(
          api: api, queue: queue, results: _FakeResults(), backend: false);
      final questions = [
        const Question(id: 1, text: 'p1', dimension: RiasecDimension.realistic),
        const Question(
            id: 2, text: 'p2', dimension: RiasecDimension.investigative),
        const Question(id: 3, text: 'p3', dimension: RiasecDimension.artistic),
      ];

      await service.processStudentResult(
        resultId: 'r1',
        sessionId: 's1',
        profile: _profile(),
        riasec: RiasecResult(
          scoreR: 35,
          scoreI: 35,
          scoreA: 35,
          scoreS: 0,
          scoreE: 0,
          scoreC: 0,
          hollandCode: 'RIA',
        ),
        topCareer: CareerMatch(
          careerId: 'isc',
          name: 'Sistemas',
          affinityPercentage: 50,
          demandTag: '',
        ),
        itemAnswers: const {1: 7, 2: 7, 3: 7},
        orderedQuestions: questions,
        startedAt: DateTime.now().subtract(const Duration(seconds: 90)),
      );

      final payload = queue.lastPayload!;
      expect(payload['item_answers'], [
        {'question_id': 1, 'dimension': 'R', 'value': 7.0},
        {'question_id': 2, 'dimension': 'I', 'value': 7.0},
        {'question_id': 3, 'dimension': 'A', 'value': 7.0},
      ]);
      final quality = payload['quality'] as Map;
      expect(quality['longstring'], 3);
      expect(quality['irv'], 0.0);
      expect(quality['duration_seconds'], inInclusiveRange(85, 95));
      expect(quality['answered_count'], 3);
    });

    test('con backend pero envío fallido: el payload permanece en cola',
        () async {
      final api = _FakeApi()..sendResult = false;
      final queue = _FakeQueue();
      final service = _service(
          api: api, queue: queue, results: _FakeResults(), backend: true);

      expect(await _process(service), isFalse);
      expect(queue.items.single.status, 'pending');
      expect(queue.items.single.payload['result_id'], 'r1');
    });
  });

  group('SyncService.syncPendingQueue / retryItem', () {
    test('al agotar los 5 intentos pasa a fallido y no se borra', () async {
      final api = _FakeApi()..sendResult = false;
      final queue = _FakeQueue()
        ..items.add(_FakeItem('r9', {'result_id': 'r9'}, 4, 'pending'));
      final service = _service(
          api: api, queue: queue, results: _FakeResults(), backend: true);

      await service.syncPendingQueue();

      expect(queue.items.single.status, 'failed');
    });

    test('reintento manual reactiva un fallido y lo sincroniza', () async {
      final api = _FakeApi()..sendResult = true;
      final queue = _FakeQueue()
        ..items.add(_FakeItem('r9', {'result_id': 'r9'}, 5, 'failed'));
      final results = _FakeResults();
      final service =
          _service(api: api, queue: queue, results: results, backend: true);

      expect(await service.retryItem('r9'), isTrue);
      expect(queue.items, isEmpty);
      expect(await results.isSynced('r9'), isTrue);
    });
  });

  group('SyncService escuela sugerida pendiente', () {
    Future<Map<String, dynamic>> studentPayload(
      SyncService service,
      _FakeQueue queue,
    ) async {
      await _process(service, profile: _profile(pendingSchoolName: 'Prueba10'));
      return Map<String, dynamic>.from(
        queue.lastPayload!['student'] as Map,
      );
    }

    test('pendiente: se sigue enviando pending_school con municipio', () async {
      final api = _FakeApi()..suggestionStatus = {'status': 'pending'};
      final queue = _FakeQueue();
      final profiles = _FakeProfiles();
      final service = _service(
          api: api,
          queue: queue,
          results: _FakeResults(),
          backend: true,
          profiles: profiles);

      final student = await studentPayload(service, queue);
      expect(student['pending_school'], {
        'name': 'Prueba10',
        'municipality_id': '20-184',
      });
      expect(student['school_id'], isNull);
      expect(profiles.updates.last['status'], 'pending');
    });

    test('rechazada: no se envía pending_school y se limpia', () async {
      final api = _FakeApi()..suggestionStatus = {'status': 'rejected'};
      final queue = _FakeQueue();
      final profiles = _FakeProfiles();
      final service = _service(
          api: api,
          queue: queue,
          results: _FakeResults(),
          backend: true,
          profiles: profiles);

      final student = await studentPayload(service, queue);
      expect(student.containsKey('pending_school'), isFalse);
      expect(profiles.updates.last['status'], 'rejected');
      // El nombre se conserva para mostrarlo en el perfil; solo no se envía.
      expect(profiles.updates.last['clearPending'], isFalse);
    });

    test('aprobada: se envía school_id y se limpia el pendiente', () async {
      final api = _FakeApi()
        ..suggestionStatus = {
          'status': 'approved',
          'school_id': 'escuela_9',
        };
      final queue = _FakeQueue();
      final profiles = _FakeProfiles();
      final service = _service(
          api: api,
          queue: queue,
          results: _FakeResults(),
          backend: true,
          profiles: profiles);

      final student = await studentPayload(service, queue);
      expect(student['school_id'], 'escuela_9');
      expect(student.containsKey('pending_school'), isFalse);
      expect(student['school'], 'Prueba10');
      expect(profiles.updates.last['status'], 'approved');
      expect(profiles.updates.last['school_id'], 'escuela_9');
    });

    test('sin red al consultar: no limpia nada y reintenta después', () async {
      final api = _FakeApi()..suggestionStatus = null;
      final queue = _FakeQueue();
      final profiles = _FakeProfiles();
      final service = _service(
          api: api,
          queue: queue,
          results: _FakeResults(),
          backend: true,
          profiles: profiles);

      final student = await studentPayload(service, queue);
      expect(student['pending_school']['name'], 'Prueba10');
      expect(profiles.updates, isEmpty);
    });

    test('rechazo persistido: sin red tampoco se reenvía', () async {
      final api = _FakeApi();
      final queue = _FakeQueue();
      final profiles = _FakeProfiles()
        ..state = {'pending_school_status': 'rejected'};
      final service = _service(
          api: api,
          queue: queue,
          results: _FakeResults(),
          backend: false,
          profiles: profiles);

      final student = await studentPayload(service, queue);
      expect(student.containsKey('pending_school'), isFalse);
    });
  });
}
