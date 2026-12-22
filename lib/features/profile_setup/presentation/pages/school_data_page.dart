import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/institutional_components.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/searchable_dropdown_field.dart';
import '../../../avatar/presentation/providers/avatar_provider.dart';
import '../../../catalog/domain/models/catalog_models.dart';
import '../../../catalog/presentation/providers/catalog_providers.dart';
import '../../../profile/domain/entities/user_profile.dart';
import '../../../profile/presentation/providers/profile_provider.dart';

class SchoolDataPage extends ConsumerStatefulWidget {
  const SchoolDataPage({super.key});

  @override
  ConsumerState<SchoolDataPage> createState() => _SchoolDataPageState();
}

class _SchoolDataPageState extends ConsumerState<SchoolDataPage> {
  String? stateId = '20';
  String? municipalityId;
  String? schoolId;
  bool speaksLanguages = false;
  final selectedLanguageIds = <String>{};
  final selectedLanguageNames = <String>{};
  // Nombre por id elegido: permite conservar una selección aunque su fila
  // desaparezca del catálogo (p. ej. el panel dio de baja esa variante).
  final selectedLanguageNamesById = <String, String>{};
  final selectedLanguageVariants = <String, String?>{};
  final customLanguageNames = <String, String>{};
  final customLanguageVariants = <String, String>{};
  final _customLanguageController = TextEditingController();
  final _customIdiomController = TextEditingController();
  final _customSchoolController = TextEditingController();
  bool _schoolNotListed = false;
  bool _sendingSuggestion = false;

  @override
  void dispose() {
    _customLanguageController.dispose();
    _customIdiomController.dispose();
    _customSchoolController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final extra =
        GoRouterState.of(context).extra as Map<String, dynamic>? ?? {};
    final statesAsync = ref.watch(statesProvider);
    final municipalitiesAsync = stateId == null
        ? const AsyncData<List<Municipality>>([])
        : ref.watch(municipalitiesProvider(stateId!));
    final schoolsAsync = municipalityId == null
        ? const AsyncData<List<School>>([])
        : ref.watch(schoolsByMunicipalityProvider(municipalityId));
    final languagesAsync = ref.watch(allLanguagesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Información académica')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 28),
          children: [
            const Text(
              'Un último dato',
              style: AppTypography.display,
            ),
            const SizedBox(height: 8),
            Text(
              'Selecciona tu estado, municipio y escuela de procedencia. Los catálogos se guardan en el dispositivo y se actualizan desde el servidor institucional cuando hay conexión.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 26),
            statesAsync.when(
              data: (states) => SearchableDropdownField<StateCatalog, String>(
                label: 'Estado de procedencia',
                value: stateId,
                prefixIcon: Icons.location_on_outlined,
                items: states,
                itemName: (s) => s.name,
                itemId: (s) => s.id,
                onChanged: (v) => setState(() {
                  stateId = v;
                  municipalityId = null;
                  schoolId = null;
                }),
              ),
              loading: () => const _LoadingField(label: 'Cargando estados…'),
              error: (_, __) =>
                  const _ErrorField(label: 'No se pudieron cargar los estados'),
            ),
            const SizedBox(height: 14),
            municipalitiesAsync.when(
              data: (items) => SearchableDropdownField<Municipality, String>(
                label: 'Municipio',
                value: municipalityId,
                prefixIcon: Icons.map_outlined,
                items: items,
                itemName: (m) => m.name,
                itemId: (m) => m.id,
                onChanged: (value) => setState(() {
                  municipalityId = value;
                  schoolId = null;
                }),
              ),
              loading: () => const _LoadingField(label: 'Cargando municipios…'),
              error: (_, __) => const _ErrorField(
                  label: 'No se pudieron cargar los municipios'),
            ),
            const SizedBox(height: 14),
            schoolsAsync.when(
              data: (schools) => SearchableDropdownField<School, String>(
                label: 'Escuela de procedencia',
                value: schoolId,
                prefixIcon: Icons.school_outlined,
                items: schools,
                itemName: (s) => s.name,
                itemId: (s) => s.id,
                onChanged: (value) => setState(() => schoolId = value),
              ),
              loading: () => const _LoadingField(label: 'Cargando escuelas…'),
              error: (_, __) => const _ErrorField(
                  label: 'No se pudieron cargar las escuelas'),
            ),
            const SizedBox(height: 10),
            Material(
              color: Colors.transparent,
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: _schoolNotListed
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.outline,
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: CheckboxListTile(
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  tileColor: _schoolNotListed
                      ? Theme.of(context)
                          .colorScheme
                          .primaryContainer
                          .withValues(alpha: 0.15)
                      : Colors.transparent,
                  selectedTileColor: Theme.of(context)
                      .colorScheme
                      .primaryContainer
                      .withValues(alpha: 0.25),
                  title: Row(
                    children: [
                      Icon(
                        Icons.school_outlined,
                        color: _schoolNotListed
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'No encuentro mi escuela',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: _schoolNotListed
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).colorScheme.onSurface,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                  subtitle: Text(
                    'Puedes proponerla para que un administrador la revise.',
                    style: TextStyle(
                      color: _schoolNotListed
                          ? Theme.of(context)
                              .colorScheme
                              .primary
                              .withValues(alpha: 0.8)
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  value: _schoolNotListed,
                  checkColor: Colors.white,
                  onChanged: municipalityId == null
                      ? null
                      : (value) => setState(() {
                            _schoolNotListed = value ?? false;
                            if (_schoolNotListed) schoolId = null;
                          }),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_schoolNotListed)
              TextField(
                controller: _customSchoolController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nombre de la escuela',
                  prefixIcon: Icon(Icons.add_business_outlined),
                  helperText:
                      'La sugerencia quedará asociada al municipio seleccionado.',
                ),
                onChanged: (_) => setState(() {}),
              ),
            const SizedBox(height: 18),
            InstitutionalCard(
              padding: EdgeInsets.zero,
              child: SwitchListTile.adaptive(
                title: const Text(
                  '¿Hablas alguna lengua originaria o algún idioma adicional?',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                value: speaksLanguages,
                activeThumbColor: AppColors.primary,
                onChanged: (value) => setState(() {
                  speaksLanguages = value;
                  if (!value) {
                    selectedLanguageIds.clear();
                    selectedLanguageNames.clear();
                    selectedLanguageVariants.clear();
                    customLanguageNames.clear();
                    customLanguageVariants.clear();
                  }
                }),
              ),
            ),
            if (speaksLanguages) ...[
              const SizedBox(height: 18),
              const Text('Lenguas originarias',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              languagesAsync.when(
                data: (items) => _buildLanguageChips(
                  items.where((item) => item.type == 'lengua').toList(),
                ),
                loading: () => const LinearProgressIndicator(),
                error: (_, __) =>
                    const Text('No fue posible cargar el catálogo de lenguas.'),
              ),
              const SizedBox(height: 12),
              _CustomCatalogInput(
                controller: _customLanguageController,
                label: '¿No aparece tu lengua? Escríbela aquí',
                icon: Icons.record_voice_over_outlined,
                enabled: !_sendingSuggestion,
                onAdd: () => _addCustom(
                    kind: 'lengua', controller: _customLanguageController),
              ),
              if (customLanguageNames.entries
                  .any((e) => e.key.startsWith('lengua_'))) ...[
                const SizedBox(height: 8),
                _customChips('lengua'),
              ],
              const SizedBox(height: 22),
              const Text('Idiomas',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              languagesAsync.when(
                data: (items) => _buildLanguageChips(
                  items.where((item) => item.type == 'idioma').toList(),
                ),
                loading: () => const LinearProgressIndicator(),
                error: (_, __) =>
                    const Text('No fue posible cargar el catálogo de idiomas.'),
              ),
              const SizedBox(height: 12),
              _CustomCatalogInput(
                controller: _customIdiomController,
                label: '¿No aparece tu idioma? Escríbelo aquí',
                icon: Icons.translate_rounded,
                enabled: !_sendingSuggestion,
                onAdd: () => _addCustom(
                    kind: 'idioma', controller: _customIdiomController),
              ),
              if (customLanguageNames.entries
                  .any((e) => e.key.startsWith('idioma_'))) ...[
                const SizedBox(height: 8),
                _customChips('idioma'),
              ],
              const SizedBox(height: 8),
              Text(
                'Los nombres escritos se guardan para tu perfil y se envían como sugerencia al panel. Un administrador puede aprobarlos para que aparezcan en el catálogo de todos los dispositivos.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.45,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 34),
            PrimaryButton(
              text: 'Guardar y comenzar test',
              icon: Icons.arrow_forward_rounded,
              onPressed: stateId == null ||
                      municipalityId == null ||
                      (!_schoolNotListed && schoolId == null) ||
                      (_schoolNotListed &&
                          _customSchoolController.text.trim().length < 2)
                  ? null
                  : () => _saveProfile(extra),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageChips(List<Language> languages) {
    // Una fila por variante en el catálogo: se agrupa por nombre y, si la
    // lengua tiene variantes, el usuario elige cuál (o «Sin variante»
    // cuando existe la fila base).
    final groups = <String, List<Language>>{};
    for (final language in languages) {
      groups.putIfAbsent(language.name.toLowerCase(), () => []).add(language);
    }
    for (final group in groups.values) {
      group.sort((a, b) {
        if (a.variant == null && b.variant != null) return -1;
        if (a.variant != null && b.variant == null) return 1;
        return (a.variant ?? '').compareTo(b.variant ?? '');
      });
    }
    // Lenguas ya elegidas que quedaron sin variante (la fila base): se les
    // ofrece escribir la suya aunque el catálogo aún no la tenga dada de
    // alta, sin obligar a cada toque a abrir un diálogo.
    final selectedWithoutVariant = languages.where((l) {
      if (!selectedLanguageIds.contains(l.id)) return false;
      // Sin variante elegida, o la única variante registrada tampoco tiene
      // por qué ser la suya: en ambos casos puede escribir la suya.
      if (l.variant == null) return true;
      return groups[l.name.toLowerCase()]?.length == 1;
    }).toList();
    // Selecciones fantasma (id fuera del catálogo) sin variante: también
    // pueden escribir la suya en vez de perderla al guardar.
    for (final group in groups.values) {
      final first = group.first;
      if (group.any((l) => selectedLanguageIds.contains(l.id))) continue;
      final ghostId = _ghostSelectedId(first.name);
      if (ghostId != null && selectedLanguageVariants[ghostId] == null) {
        selectedWithoutVariant.add(
          Language(id: ghostId, name: first.name, type: first.type),
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: groups.values.map((group) {
            final first = group.first;
            Language? selectedRow;
            for (final candidate in group) {
              if (selectedLanguageIds.contains(candidate.id)) {
                selectedRow = candidate;
                break;
              }
            }
            final ghostId =
                selectedRow == null ? _ghostSelectedId(first.name) : null;
            final isSelected = selectedRow != null || ghostId != null;
            final selectedVariant = selectedRow?.variant ??
                (ghostId == null ? null : selectedLanguageVariants[ghostId]);
            final label = (isSelected && selectedVariant != null)
                ? '${first.name} · $selectedVariant'
                : first.name;
            return FilterChip(
              label: Text(label),
              selected: isSelected,
              selectedColor: Theme.of(context).brightness == Brightness.dark
                  ? AppColors.primaryOnDarkContainer
                  : AppColors.secondaryLight,
              onSelected: (value) async {
                if (!value) {
                  _clearGroupSelection(group);
                  return;
                }
                if (group.length == 1) {
                  _selectCatalogLanguage(group, group.single);
                  return;
                }
                final result = await _pickLanguageVariant(group);
                if (result == null || !mounted) return;
                if (result.writeOwn) {
                  await _addVariantToExistingLanguage(group.first);
                } else if (result.noVariant) {
                  _clearGroupSelection(group);
                  await _registerCustomLanguage(
                    kind: first.type,
                    name: first.name,
                    notifyPanel: false,
                    showChip: false,
                  );
                } else if (result.picked != null) {
                  _selectCatalogLanguage(group, result.picked!);
                }
              },
            );
          }).toList(),
        ),
        for (final language in selectedWithoutVariant) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Flexible(
                child: Text(
                  language.variant == null
                      ? '${language.name}: sin variante'
                      : '${language.name} · ${language.variant}',
                ),
              ),
              TextButton(
                onPressed: _sendingSuggestion
                    ? null
                    : () => _addVariantToExistingLanguage(language),
                child: const Text('Agregar mi variante'),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// Id elegido cuyo nombre coincide pero cuya fila ya no llega del
  /// catálogo (se conserva para poder mostrarlo y quitarlo).
  String? _ghostSelectedId(String name) {
    final normalized = name.toLowerCase();
    for (final id in selectedLanguageIds) {
      if ((selectedLanguageNamesById[id] ?? '').toLowerCase() == normalized) {
        return id;
      }
    }
    return null;
  }

  /// Quita la selección de un grupo (fila de catálogo o fantasma) y su nombre.
  void _clearGroupSelection(List<Language> group) {
    final name = group.first.name.toLowerCase();
    setState(() {
      final ids = <String>{
        ...group.map((row) => row.id),
        ...selectedLanguageIds.where(
          (id) => (selectedLanguageNamesById[id] ?? '').toLowerCase() == name,
        ),
      };
      for (final id in ids) {
        selectedLanguageIds.remove(id);
        selectedLanguageVariants.remove(id);
        selectedLanguageNamesById.remove(id);
        customLanguageNames.remove(id);
        customLanguageVariants.remove(id);
      }
      selectedLanguageNames.remove(group.first.name);
    });
  }

  void _selectCatalogLanguage(List<Language> group, Language picked) {
    _clearGroupSelection(group);
    setState(() {
      selectedLanguageIds.add(picked.id);
      selectedLanguageNames.add(picked.name);
      selectedLanguageNamesById[picked.id] = picked.name;
      selectedLanguageVariants[picked.id] = picked.variant;
    });
  }

  Future<({Language? picked, bool writeOwn, bool noVariant})?>
      _pickLanguageVariant(List<Language> group) {
    // «Sin variante» se muestra siempre igual (icono + subtítulo), como en
    // el diseño aprobado: las variantes van como filas planas y la base no
    // se mezcla con ellas. Si existe la fila base se elige esa; si no
    // (p. ej. se dio de baja), se elige la opción sintética.
    Language? baseRow;
    for (final row in group) {
      if (row.variant == null) {
        baseRow = row;
        break;
      }
    }
    return showDialog<({Language? picked, bool writeOwn, bool noVariant})>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(group.first.name),
        children: [
          ...group.where((row) => row.variant != null).map(
                (row) => ListTile(
                  title: Text(row.variant!),
                  trailing: selectedLanguageIds.contains(row.id)
                      ? const Icon(Icons.check_rounded)
                      : null,
                  onTap: () => Navigator.pop(
                    dialogContext,
                    (picked: row, writeOwn: false, noVariant: false),
                  ),
                ),
              ),
          ListTile(
            leading: const Icon(Icons.remove_circle_outline_rounded),
            title: const Text('Sin variante'),
            subtitle: const Text('Si tu lengua o idioma no tiene variante'),
            trailing:
                baseRow != null && selectedLanguageIds.contains(baseRow.id)
                    ? const Icon(Icons.check_rounded)
                    : null,
            onTap: () => Navigator.pop(
              dialogContext,
              baseRow != null
                  ? (picked: baseRow, writeOwn: false, noVariant: false)
                  : (picked: null, writeOwn: false, noVariant: true),
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: const Text('Escribir mi variante…'),
            subtitle: const Text('Si hablas otra variante no listada'),
            onTap: () => Navigator.pop(
              dialogContext,
              (picked: null, writeOwn: true, noVariant: false),
            ),
          ),
        ],
      ),
    );
  }

  /// Pregunta la variante de una lengua/idioma escrito por el usuario.
  /// Devuelve null si cancela; '' si procede sin variante; el texto si
  /// escribió una variante.
  Future<String?> _askCustomVariant({
    required String name,
    required String kind,
  }) async {
    final variantController = TextEditingController();
    final result = await showDialog<String?>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              kind == 'lengua'
                  ? '¿Tu lengua tiene una variante? Por ejemplo: Alta, Baja, de la Costa… Déjalo vacío si no aplica.'
                  : '¿Tu idioma tiene una variante? Por ejemplo: Americano, Británico… Déjalo vacío si no aplica.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: variantController,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Variante (opcional)',
              ),
              onSubmitted: (_) =>
                  Navigator.pop(dialogContext, variantController.text),
            ),
          ],
        ),
        // Dos acciones en horizontal (Cancelar / Guardar): con tres, el
        // OverflowBar las apilaba en vertical. «Guardar» con el campo vacío
        // equivale al antiguo «Sin variante» (el texto de ayuda ya indica
        // que se deje vacío si no aplica).
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, variantController.text),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (result == null) return null;
    final trimmed = result.trim().replaceAll(RegExp(r'\s+'), ' ');
    return trimmed;
  }

  Widget _customChips(String kind) {
    final entries = customLanguageNames.entries
        .where((e) => e.key.startsWith('${kind}_'))
        .toList();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: entries.map((entry) {
        final variant = customLanguageVariants[entry.key];
        final label = (variant == null || variant.isEmpty)
            ? entry.value
            : '${entry.value} · $variant';
        return InputChip(
          label: Text(label),
          selected: true,
          onDeleted: () => setState(() {
            customLanguageNames.remove(entry.key);
            customLanguageVariants.remove(entry.key);
            selectedLanguageIds.remove(entry.key);
            selectedLanguageVariants.remove(entry.key);
            selectedLanguageNamesById.remove(entry.key);
            selectedLanguageNames.remove(entry.value);
          }),
        );
      }).toList(),
    );
  }

  Future<void> _addCustom({
    required String kind,
    required TextEditingController controller,
  }) async {
    final name = _sentenceCase(controller.text);
    if (name.length < 2) return;

    final normalized = name.toLowerCase();
    if (selectedLanguageNames.any((item) => item.toLowerCase() == normalized)) {
      controller.clear();
      return;
    }

    // Si no está en el catálogo, el usuario puede decir su variante
    // (o decir que no tiene) antes de guardarla en su perfil y sugerirla.
    final variantResult = await _askCustomVariant(name: name, kind: kind);
    if (variantResult == null || !mounted) return;
    final variant = variantResult.isEmpty ? null : variantResult;

    controller.clear();
    await _registerCustomLanguage(
      kind: kind,
      name: name,
      variant: variant,
    );
  }

  /// Registra una lengua/idioma escrito por el usuario en el perfil (con su
  /// variante) y, si [notifyPanel], la sugiere al panel. [replacesIds] retira
  /// selecciones previas del mismo grupo para no duplicar el nombre.
  /// [showChip] controla si aparece como chip propio (las selecciones
  /// sintéticas del catálogo no lo necesitan).
  Future<void> _registerCustomLanguage({
    required String kind,
    required String name,
    String? variant,
    Iterable<String> replacesIds = const [],
    bool notifyPanel = true,
    bool showChip = true,
  }) async {
    final id = '${kind}_custom_${DateTime.now().microsecondsSinceEpoch}';
    setState(() {
      for (final replaced in replacesIds) {
        selectedLanguageIds.remove(replaced);
        selectedLanguageVariants.remove(replaced);
        selectedLanguageNamesById.remove(replaced);
      }
      selectedLanguageIds.add(id);
      selectedLanguageNames.add(name);
      selectedLanguageNamesById[id] = name;
      selectedLanguageVariants[id] = variant;
      if (variant != null) customLanguageVariants[id] = variant;
      if (showChip) customLanguageNames[id] = name;
      if (notifyPanel) _sendingSuggestion = true;
    });
    if (!notifyPanel) return;

    final sent = await ref
        .read(catalogSyncServiceProvider)
        .suggest(kind: kind, name: name, variant: variant);
    if (!mounted) return;
    setState(() => _sendingSuggestion = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          sent
              ? 'Sugerencia enviada al panel para revisión.'
              : 'Se guardó en tu perfil. La sugerencia se enviará cuando el servidor esté disponible.',
        ),
      ),
    );
  }

  /// La lengua sí está en el catálogo, pero su variante no: el usuario la
  /// escribe aquí y reemplaza la selección base por la personalizada.
  Future<void> _addVariantToExistingLanguage(Language language) async {
    final variantResult = await _askCustomVariant(
      name: language.name,
      kind: language.type,
    );
    if (variantResult == null || variantResult.isEmpty || !mounted) return;
    await _registerCustomLanguage(
      kind: language.type,
      name: language.name,
      variant: variantResult,
      replacesIds: [language.id],
      // El chip del catálogo ya muestra «Nombre · Variante»; registrar
      // además el chip de personalización duplicaba la misma lengua en
      // pantalla (se veía en idiomas: «Japonés · Hsisis» dos veces).
      showChip: false,
    );
  }

  Future<void> _saveProfile(Map<String, dynamic> extra) async {
    final states = await ref.read(statesProvider.future);
    final municipalities =
        await ref.read(municipalitiesProvider(stateId!).future);
    final schools =
        await ref.read(schoolsByMunicipalityProvider(municipalityId).future);
    final state = states.firstWhere((item) => item.id == stateId);
    final municipality =
        municipalities.firstWhere((item) => item.id == municipalityId);
    final selectedSchool = schoolId == null
        ? null
        : schools.firstWhere((item) => item.id == schoolId);

    int? pendingSchoolSuggestionId;
    String? pendingSchoolName;
    if (_schoolNotListed) {
      pendingSchoolName = _sentenceCase(_customSchoolController.text);
      pendingSchoolSuggestionId =
          await ref.read(catalogSyncServiceProvider).suggestSchool(
                name: pendingSchoolName,
                municipalityId: municipalityId!,
              );
      if (pendingSchoolSuggestionId == null) return;
    }

    final ids = selectedLanguageIds.toList();
    final catalog = await ref.read(allLanguagesProvider.future);
    final catalogById = {for (final item in catalog) item.id: item.name};
    final catalogVariantById = {
      for (final item in catalog) item.id: item.variant
    };
    final keptIds = <String>[];
    final names = <String>[];
    final variants = <String?>[];
    for (final id in ids) {
      final name = catalogById[id] ??
          customLanguageNames[id] ??
          selectedLanguageNamesById[id] ??
          '';
      if (name.isEmpty) continue;
      keptIds.add(id);
      names.add(name);
      variants.add(selectedLanguageVariants[id] ??
          catalogVariantById[id] ??
          customLanguageVariants[id]);
    }

    final profile = UserProfile(
      id: '1',
      name: extra['name']?.toString() ?? 'Aspirante',
      age: (extra['age'] as num?)?.toInt() ?? 18,
      gender: extra['gender']?.toString() ?? 'Otro',
      stateId: stateId,
      state: state.name,
      municipalityId: municipalityId,
      municipality: municipality.name,
      schoolId: _schoolNotListed ? null : schoolId,
      pendingSchoolSuggestionId: pendingSchoolSuggestionId,
      school: pendingSchoolName ?? selectedSchool?.name ?? 'No especificada',
      pendingSchoolName: pendingSchoolName,
      speaksLanguages: speaksLanguages,
      languageIds: keptIds,
      languagesList: names,
      languageVariants: variants,
      avatarConfig: ref.read(avatarProvider),
      createdAt: DateTime.now(),
    );
    await ref.read(profileProvider.notifier).saveProfile(profile);
    if (mounted) context.go('/path-home');
  }
}

String _sentenceCase(String value) {
  final clean = value.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (clean.isEmpty) return '';
  final lower = clean.toLowerCase();
  return lower[0].toUpperCase() + lower.substring(1);
}

class _CustomCatalogInput extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool enabled;
  final VoidCallback onAdd;

  const _CustomCatalogInput({
    required this.controller,
    required this.label,
    required this.icon,
    required this.enabled,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              enabled: enabled,
              textCapitalization: TextCapitalization.words,
              decoration:
                  InputDecoration(labelText: label, prefixIcon: Icon(icon)),
              onSubmitted: (_) => onAdd(),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(
            tooltip: 'Agregar y sugerir',
            onPressed: enabled ? onAdd : null,
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      );
}

class _LoadingField extends StatelessWidget {
  final String label;
  const _LoadingField({required this.label});
  @override
  Widget build(BuildContext context) => InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: const LinearProgressIndicator(),
      );
}

class _ErrorField extends StatelessWidget {
  final String label;
  const _ErrorField({required this.label});
  @override
  Widget build(BuildContext context) => InputDecorator(
        decoration: const InputDecoration(errorText: 'Error de catálogo'),
        child: Text(label),
      );
}
