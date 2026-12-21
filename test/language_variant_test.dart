import 'package:app_vocacional/features/catalog/domain/models/catalog_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Language.fromMap variante', () {
    test('conserva la variante del catalogo', () {
      final language = Language.fromMap({
        'id': 'lan_7',
        'name': 'Mixteco',
        'type': 'lengua',
        'variant': 'Alta',
        'active': 1,
      });
      expect(language.variant, 'Alta');
      expect(language.name, 'Mixteco');
      expect(language.type, 'lengua');
    });

    test('sin columna variant (catalogos viejos) queda null', () {
      final language = Language.fromMap({
        'id': 'idioma_01',
        'name': 'Catalán',
        'type': 'idioma',
        'active': 1,
      });
      expect(language.variant, isNull);
    });

    test('variante vacia o de espacios queda null', () {
      for (final raw in ['', '   ']) {
        final language = Language.fromMap({
          'id': 'x',
          'name': 'Zapoteco',
          'type': 'lengua',
          'variant': raw,
        });
        expect(language.variant, isNull);
      }
    });
  });
}
