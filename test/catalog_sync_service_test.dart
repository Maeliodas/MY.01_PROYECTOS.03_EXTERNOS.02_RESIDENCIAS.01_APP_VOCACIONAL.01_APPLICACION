import 'package:app_vocacional/core/network/dashboard_api.dart';
import 'package:app_vocacional/core/sync/catalog_sync_service.dart';
import 'package:app_vocacional/features/catalog/data/catalog_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApi extends DashboardApi {
  int? versionResult;
  int versionCalls = 0;
  int snapshotCalls = 0;
  Duration snapshotDelay = Duration.zero;

  @override
  Future<int?> fetchCatalogVersion() async {
    versionCalls++;
    return versionResult;
  }

  @override
  Future<Map<String, dynamic>?> fetchCatalogSnapshot() async {
    snapshotCalls++;
    if (snapshotDelay > Duration.zero) {
      await Future<void>.delayed(snapshotDelay);
    }
    return {'version': '7'};
  }

  @override
  Future<bool> sendCatalogSuggestion({
    required String kind,
    required String name,
    String? municipalityId,
  }) async =>
      true;
}

class _FakeRepo extends CatalogRepository {
  int applied = 0;

  @override
  Future<void> applyServerSnapshot(Map<String, dynamic> snapshot) async {
    applied++;
  }
}

class _TestSyncService extends CatalogSyncService {
  _TestSyncService({
    required DashboardApi api,
    required CatalogRepository repository,
    required bool backend,
    required this.localVersion,
  }) : super(
          api: api,
          repository: repository,
          hasBackend: () async => backend,
        );

  final int localVersion;

  @override
  Future<int> getLocalCatalogVersion() async => localVersion;
}

_TestSyncService _service({
  required _FakeApi api,
  required _FakeRepo repo,
  bool backend = true,
  int localVersion = 0,
}) =>
    _TestSyncService(
      api: api,
      repository: repo,
      backend: backend,
      localVersion: localVersion,
    );

void main() {
  group('CatalogSyncService vuelo unico', () {
    test('syncs concurrentes comparten una sola descarga', () async {
      final api = _FakeApi()
        ..versionResult = 99
        ..snapshotDelay = const Duration(milliseconds: 100);
      final repo = _FakeRepo();
      final service = _service(api: api, repo: repo);

      final results = await Future.wait([
        service.sync(),
        service.sync(),
        service.checkAndSync(),
      ]);

      expect(results, [true, true, true]);
      expect(api.snapshotCalls, 1);
      expect(repo.applied, 1);
    });
  });

  group('CatalogSyncService.checkAndSync', () {
    test('version igual: no descarga nada', () async {
      final api = _FakeApi()..versionResult = 7;
      final repo = _FakeRepo();
      final service = _service(api: api, repo: repo, localVersion: 7);

      expect(await service.checkAndSync(), isFalse);
      expect(api.snapshotCalls, 0);
      expect(repo.applied, 0);
    });

    test('sin endpoint de version (panel viejo): descarga directo', () async {
      final api = _FakeApi()..versionResult = null;
      final repo = _FakeRepo();
      final service = _service(api: api, repo: repo);

      expect(await service.checkAndSync(), isTrue);
      expect(api.snapshotCalls, 1);
      expect(repo.applied, 1);
    });

    test('version remota menor (reinicio de BD): tambien sincroniza', () async {
      final api = _FakeApi()..versionResult = 7;
      final repo = _FakeRepo();
      final service = _service(api: api, repo: repo, localVersion: 9);

      expect(await service.checkAndSync(), isTrue);
      expect(repo.applied, 1);
    });

    test('sin backend: no llama a la API', () async {
      final api = _FakeApi()..versionResult = 99;
      final repo = _FakeRepo();
      final service = _service(api: api, repo: repo, backend: false);

      expect(await service.sync(), isFalse);
      expect(await service.checkAndSync(), isFalse);
      expect(api.versionCalls, 0);
      expect(api.snapshotCalls, 0);
    });
  });
}
