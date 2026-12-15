import 'package:app_vocacional/features/catalog/data/catalog_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CatalogRepository.isCatalogUpToDate', () {
    test('misma versión: al día, no descarga', () {
      expect(CatalogRepository.isCatalogUpToDate(5, 5), isTrue);
    });

    test('versión remota mayor: hay novedades', () {
      expect(CatalogRepository.isCatalogUpToDate(5, 6), isFalse);
    });

    test('versión remota menor (reinicio de BD): también sincroniza', () {
      expect(CatalogRepository.isCatalogUpToDate(5, 4), isFalse);
    });

    test('sin versión remota (panel viejo): sincroniza como respaldo', () {
      expect(CatalogRepository.isCatalogUpToDate(5, null), isFalse);
    });

    test('local en cero: sincroniza', () {
      expect(CatalogRepository.isCatalogUpToDate(0, 1), isFalse);
    });
  });
}
