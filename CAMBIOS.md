# Bitácora de cambios · App

> Convención: una sola bitácora viva. Cada revisión **añade su sección arriba**;
> no se crean archivos nuevos por subversión. El `README.md` principal solo
> resume los cambios principales de la versión actual.

## 1.5.0-4 (actual)

Versión **1**, sub modificación semigrande **5**, subcambios menores **0**, revisión **4**.
Id de instalación único y señales de calidad de respuesta en cada evaluación, alineadas con los filtros del panel (perfil plano y primer test por perfil local).

### Cambios
- `sync_service.dart`: el payload envía `local_profile_id` con un **UUID estable por instalación** (persistido en `content_metadata.install_id`), en vez del id local fijo `'1'` con el que todos los aspirantes colapsaban en un solo perfil al deduplicar en el panel. El perfil interno del teléfono no cambia.
- Cada evaluación incluye además `item_answers` (pregunta, dimensión y valor, en el orden presentado —el orden aleatorio no cambia—) y un bloque `quality` con **racha** (longstring), **variabilidad intra-persona** (IRV) y **duración** de la sesión, calculados al terminar. El panel los acepta hoy (su validador no rechaza campos extra) y podrá guardarlos/filtrarlos después; nada bloquea al estudiante.
- `test_local_datasource.dart`: nuevo `getSessionStartedAt` para la duración; `thank_you_page.dart` pasa respuestas, orden presentado e inicio de sesión al envío.

### Verificación
- `flutter analyze` sin issues y suite completa en verde (52/52), con prueba de que `quality` e `item_answers` viajan en el payload encolado.
- Pendiente del panel (otro chat): guardar `quality`/`item_answers`, cambiar «primer test» por «última versión a conciencia por perfil» y ampliar el filtro de planos a rango ≤ 5 (mismo criterio que el aviso de la app).

---

## 1.5.0-3 (anterior)

Versión **1**, sub modificación semigrande **5**, subcambios menores **0**, revisión **3**.
Fase 2 del cálculo: el componente de congruencia de la afinidad (28%) ahora es el índice C de Brown & Gore (1994) escalado a 0–100, en lugar de la congruencia propia anterior.

### Evidencia de la simulación (perfiles fijos + auto-identificación)
- Fórmula actual (congruencia propia): con perfil dominado por I gana Bioquímica 54.2 contra 54.0 de Sistemas; auto-identificación 7/11 carreras primeras con su perfil ideal.
- Índice C como componente: Informática primera en perfiles I e I+C (56.9 y 67.1); auto-identificación 8/11.
- Coseno descartado: 11/11 de forma tautológica (un vector siempre maximiza su coseno contra sí mismo) e infla todo a 85–95%.
- Aevum Iter usa la misma fórmula 72/28 con congruencia propia; sus pesos se auto-identifican 11/11 bajo esa fórmula, pero bajan a 8/11 bajo el índice C: estaban calibrados para la congruencia anterior, no se adoptan tal cual.

### Cambios
- `result_calculator.dart`: `_calculateAffinity` usa `hollandCIndex / 18 * 100` como congruencia (campo `hollandCongruence`); se eliminan `_calculateHollandCongruence` y `_congruenceFromDistance`. El desempate por cubo de décima e índice C de la revisión 2 se mantiene.
- Recalibración del panel aplicada (otro chat, versión 1.5.0-2 del panel, catálogo v16) y traída al asset en la subsección siguiente.

### Catálogo inicial actualizado desde el panel (v16)
- `assets/database/app_vocacional_catalog.db`: `career_riasec_weights` reemplazados por los 66 pesos recalibrados del panel (52 cambiaron; verificados fila por fila contra `GET /api/catalogs` v16: iguales al snapshot), sin sembrar la escuela de prueba ni la lengua inactiva que trae el panel. `_assetDbVersion` sube de 9 a **10**: las instalaciones nuevas/sin red ya calculan con los pesos nuevos, y las instaladas reemplazan el catálogo conservando perfil/resultados/colas vía salvamento. Verificado con la fórmula de la app sobre el asset actualizado: auto-identificación **11/11** e I+C → Informática 67.2, Sistemas 62.4, Bioquímica 61.7.

### Verificación
- `flutter analyze` sin issues y suite completa en verde (51/51), con prueba de que el código idéntico gana con igual perfil de pesos y de que la congruencia guardada es el índice C escalado.

---

## 1.5.0-2 (anterior)

Versión **1**, sub modificación semigrande **5**, subcambios menores **0**, revisión **2**.
Desempate del ranking con el índice C de Brown & Gore (1994) dentro de la décima mostrada, y afinidad con un decimal en pantalla. La afinidad principal no cambia.

### Cambios
- `result_calculator.dart`: nuevo `hollandCIndex` (comparación posición por posición pesada 3-2-1 con cercanía hexagonal 3/2/1/0, rango 0–18; índice publicado y evaluado en la literatura, J. of Vocational Behavior, DOI 10.1006/jvbe.1994.1038). `CareerMatch` conserva `cIndex` (también en el ranking guardado y al decodificar historiales).
- `sortMatches`: ordena primero por **cubo de décima** de afinidad (lo que se lee igual en pantalla se trata como empate) y desempata por índice C desc, congruencia propia desc, ajuste del vector desc y nombre asc solo como último recurso. Ya no decide una centésima invisible.
- Pantallas con un decimal (`toStringAsFixed(1)`): ranking, círculo MATCH, detalle de carrera e historial. La afinidad guardada y enviada no cambia.

### Fase 2 (pendiente, resumen de propuesta documentada)
- Validar pesos y congruencia contra métodos documentados antes de tocar la afinidad principal: comparar el índice C como componente completo (escalado 0–100) contra la congruencia propia actual con perfiles de prueba, tomar como referencia de calibración los pesos que en Aevum Iter rindieron bien con estudiantes de carreras avanzadas (su fórmula era la misma; lo que difería eran los datos), y solo entonces decidir si se reemplaza el 28% o se recalibra algún peso en el panel.

### Verificación
- `flutter analyze` sin issues y suite completa en verde (50/50), con pruebas del índice C (idéntico 18, intercambio 15, opuesto 0) y del desempate por décima.

---

## 1.5.0-1 (anterior)

Versión **1**, sub modificación semigrande **5**, subcambios menores **0**, revisión **1**.
Cambio mediano de validez de respuesta: el slider ya no trae respuesta implícita y los perfiles planos se avisan como poco diferenciados (el desempate documentado del punto 3 queda pendiente de decisión: ver la nota al final de esta sección).

### Cambios
- Sin respuesta fantasma en el slider y aviso de perfil poco diferenciado (detalle en la sección 1.4.0-9, que se incorpora a esta revisión).
- Esta revisión incluye también el estado de la sugerencia de escuela, la procedencia persistida y el catálogo inicial v9 de la 1.4.0-9, ya commiteados; se documentan en su sección (abajo) sin cambio de contenido.

### Pendiente documentado (punto 3, sin aplicar aún)
- Desempate cuando la afinidad mostrada empata entre 2–3 carreras: hoy manda la afinidad exacta y solo empatan valores idénticos. La literatura de congruencia Holland ofrece índices publicados y evaluados —índice C de Brown & Gore (1994, «An Evaluation of Interest Congruence Indices», J. Vocational Behavior, DOI 10.1006/jvbe.1994.1038), que en ese estudio fue uno de los mejor comportados en distribución y propiedades de medición, y el índice M de Iachan (1990, DOI 10.1016/0001-8791(90)90025-W), basado en distancias hexagonales— frente a la congruencia propia actual (máx. por dimensión con pesos 1.0/0.85/0.70). Propuesta para decidir: reemplazar la congruencia propia por el índice C como componente de desempate, validando con perfiles de prueba antes de tocar la afinidad principal.
- **Resuelto en la revisión 2 de esta línea (1.5.0-2)**: el índice C entra solo como desempate dentro de la décima mostrada; la afinidad principal no cambió. Queda pendiente la fase 2 ahí descrita.

### Verificación
- `flutter analyze` sin issues y suite completa en verde (47/47).

---

## 1.4.0-9 (anterior)

Versión **1**, sub modificación semigrande **4**, subcambios menores **0**, revisión **9**.
La app consulta el estado de la escuela sugerida antes de enviar una evaluación: una sugerencia rechazada deja de reenviarse, una aprobada se enlaza como escuela real y una pendiente se sigue enviando. También se enlaza sola al sincronizar el catálogo si la escuela ya llegó.

### Estado de la sugerencia de escuela
- `dashboard_api.dart`: nuevo `fetchSuggestionStatus` → `GET /api/suggestion-status` con `kind`, `name`, `municipality_id`, `state_id` y `variant` opcionales. Devuelve `{status, suggestion_id, school_id?}` o null si no hay red o el panel no expone el endpoint (paneles viejos); en ese caso no se limpia nada local.
- `sync_service.dart` (`_resolvePendingSchool`, antes de armar `pending_school`):
  - `rejected` → **no** se envía `pending_school`, pero el nombre escrito se conserva en el perfil para que el estudiante siga viendo su escuela (antes se borraba y el perfil mostraba «No especificada»).
  - `approved` con `school_id` → se envía `school_id` (y el nombre sugerido como `school` mientras el catálogo local no lo tenga) y se limpia el pendiente.
  - `pending` o sin estado → se envía `pending_school` con nombre y municipio del perfil, como hoy.
  - Si la consulta falla por red no se limpia nada: se reintenta en el siguiente envío.
- Si la escuela pendiente ya existe en el catálogo local (mismo municipio, sin distinguir mayúsculas), se enlaza directo sin consultar el panel.
- `catalog_sync_service.dart`: tras aplicar el snapshot se intenta enlazar la escuela pendiente al catálogo y limpiar el pendiente.
- Cola de sugerencias sin reenvíos: se reutiliza la fila existente en vez de duplicarla (el `UNIQUE` antiguo ya no existe) y se marca `sent_at` al entregarse; el vaciado de cola solo manda lo nunca enviado (las escuelas se conservan por la FK del perfil, las demás se borran). La tabla gana `sent_at` en la misma migración aditiva del asset.
- Alineado al panel (revisado en solo lectura, 1.4.0-2): `normalizeGender` acepta exactamente `Masculino`/`Femenino`/`Otro` (la app ya envía eso) y `/api/evaluations` reutiliza la sugerencia pendiente enlazando al alumno sin duplicarla, por eso `pending_school` se sigue enviando mientras esté pendiente (cada registro queda enlazado; el panel ya evita repetirla).
- Lo aprendido se persiste en el perfil con **migración aditiva** del asset (versión 8): `user_profile` gana `pending_school_name` y `pending_school_status` con `ALTER TABLE` (sin recrear la tabla); `_assetDbVersion` sube a 8 y el salvamento existente conserva los datos del usuario al actualizar. Así, una sugerencia rechazada tampoco se reenvía cuando el siguiente envío ocurre sin red.
- `suggestSchool()` sigue devolviendo el id local de la cola: el endpoint trabaja por nombre+municipio, así que no se guarda el id del servidor.

### Criterios de aceptación cubiertos
- Rechazada: el siguiente test no incluye `pending_school` (con o sin red).
- Aprobada: el test envía `school_id` y el panel muestra la escuela real.
- Pendiente: se sigue enviando y los registros nuevos quedan enlazados.
- Reiniciar el test conserva `state_id`/`municipality_id` (persistidos desde la revisión 8).

### Catálogo inicial actualizado desde el panel (versión de datos 15)
- `assets/database/app_vocacional_catalog.db`: `career_riasec_weights` reemplazados por los 66 pesos recalibrados del panel (verificados uno a uno contra `GET /api/catalogs`), `questions.related_career_id` queda todo en NULL como en el panel, y se eliminan 2 municipios que el panel ya no tiene (`20-209`, `20-319`, sin escuelas que los referencien). Se conservan a propósito la escuela de prueba y la lengua inactiva «c» del panel: no se siembran datos basura (deben limpiarse en el panel).
- `_assetDbVersion` sube de 8 a **9**: los dispositivos instalados reemplazan el catálogo empaquetado y `DbSalvage` conserva perfil, resultados y colas. Una instalación nueva sin red ya calcula con los pesos nuevos; con red converge al snapshot del panel en el primer arranque (`server_catalog_version` del asset sigue en 1 a propósito).
- Verificado con la fórmula de la app sobre el asset actualizado: un perfil I+C deja Informática/Sistemas por delante de Bioquímica (antes ganaba Bioquímica).

### Desempate del ranking con sentido
- `career_match.dart`: `CareerMatch` conserva ahora `profileScore` y `hollandCongruence` (0 por defecto para rankings antiguos guardados sin ellos).
- `result_calculator.dart`: `_calculateAffinity` devuelve la afinidad y sus dos componentes; nuevo `sortMatches` ordena por afinidad desc y desempata por congruencia Holland desc, ajuste del vector desc y nombre asc solo como último recurso (ya no es alfabético lo primero). El ranking guardado incluye `profile` y `congruence` para futuros historiales.
- `result_provider.dart`: al decodificar rankings guardados lee los componentes si existen (los viejos quedan en 0).

### Pruebas
- Suite de 36 a **46 pruebas**: estado rechazado/aprobado/pendiente/sin red en `SyncService`, rechazo persistido sin red, captura del payload encolado, y desempates del ranking (congruencia antes que alfabético, perfil, nombre como último recurso, afinidad manda, componentes llenados). `flutter analyze` sin issues.

### Repositorio
- `.gitignore`: la carpeta `/test/` ya no se versiona (las pruebas quedan solo locales). Las pruebas ya comprometidas en el historial se retiran con `git rm -r --cached test` cuando se haga el siguiente commit.

---

## 1.4.0-8 (anterior)

Versión **1**, sub modificación semigrande **4**, subcambios menores **0**, revisión **8**.
Se elimina el chip duplicado al agregar una variante a una lengua o idioma que ya existe en el catálogo: la selección del catálogo ya muestra «Nombre · Variante», así que la vía «Agregar mi variante» ya no registra además un chip de personalización. Se vio en el video de prueba con «Japonés · Hsisis» apareciendo dos veces (chip de catálogo marcado + chip personalizado). Aplica igual a lenguas originarias e idiomas porque comparten el mismo flujo.
El selector de variantes muestra siempre «Sin variante» con el mismo diseño aprobado (icono + «Si tu lengua o idioma no tiene variante»): las variantes quedan como filas planas y la fila base ya no se mezcla con ellas. Antes esto dependía de si el catálogo traía o no la fila base (en el video, Akateko salía con icono y Portugués como fila plana). Si la base existe se elige esa; si no, la opción sintética.

### Slider sin respuesta fantasma y aviso de perfil poco diferenciado
- `test_page.dart`: el slider ya no trae respuesta implícita. «Continuar» queda deshabilitado hasta que el aspirante mueve el control (o la pregunta ya trae respuesta guardada al reanudar); el círculo central muestra `–` en vez de un `5` falso. Así, dejar todo en el centro ya no se puede confundir con responder 5 en todo.
- `result_calculator.dart` + `result_provider.dart`: nueva guarda `isLowDifferentiation` (rango entre la dimensión mayor y la menor ≤ 5 en escala 0–50, constante `lowDifferentiationRange`). Las páginas de resultado (top 3 y desbloqueo) muestran el aviso «Perfil poco diferenciado… el orden es referencial» cuando aplica, sin cambiar el ranking ni el envío.
- Comparación con la iteración anterior (Aevum Iter, probada con estudiantes de carreras avanzadas en Innovatec): su `result_calculator.dart` es idéntico al actual en fórmula (promedio ponderado 72% + congruencia hexagonal 28%) y también arrancaba el slider en 5; la diferencia de precisión observada allá venía de sus datos (otros pesos), no de otra fórmula.

### Procedencia persistida en el perfil (estado/municipio que llegaban nulos al panel)
- Causa: `user_profile` no tenía columnas `state_id`/`municipality_id` y `UserProfile.toMap()` nunca las escribía; al releer el perfil la app las re-derivaba de la escuela o de la sugerencia pendiente, y si eso no resolvía, el envío salía con estado/municipio nulos (el panel guarda tal cual lo que recibe, así que el segundo test podía llegar vacío aunque el primero no).
- Arreglo: el asset (versión 7) agrega `state_id` y `municipality_id` a `user_profile`, y `toMap()` las persiste. Al leerlas, `getProfile` las usa de entrada y sigue resolviendo nombres/escuela igual. Los perfiles guardados antes se rellenan como siempre desde escuela/sugerencia y quedan persistidos en el siguiente guardado.
- Diagnóstico: `SyncService` imprime en consola (solo ids y banderas, sin nombres) si la procedencia llegara incompleta justo antes de encolar el envío, para confirmarlo en la próxima corrida.
- Con esto se cumple el criterio: tras reiniciar el test, el segundo POST lleva el mismo `state_id`/`municipality_id` que el primero, y `pending_school.municipality_id` sale del perfil aunque la fila de la sugerencia ya no exista.

### Verificación
- `flutter analyze` sin issues y suite completa en verde (36/36), con pruebas de persistencia de la procedencia.

---

## 1.4.0-7 (anterior)

Versión **1**, sub modificación semigrande **4**, subcambios menores **0**, revisión **7**.
El selector de variantes nunca se queda sin «Sin variante» y las selecciones que desaparecen del catálogo ya no se pierden en silencio al guardar.

### Cambios
- `school_data_page.dart` (`_pickLanguageVariant`): «Sin variante» siempre se ofrece. Si el catálogo trae la fila base se elige esa; si no (p. ej. fue dada de baja en el panel), aparece como opción sintética que guarda la lengua sin variante en el perfil, sin volver a sugerirla al panel (evita ciclos de alta/baja).
- `school_data_page.dart` (selección fantasma): se conserva el nombre por id (`selectedLanguageNamesById`). Si una fila elegida deja de llegar tras una sincronización, el chip sigue marcado (con su variante guardada), el renglón «Agregar mi variante» sigue disponible y al guardar el perfil no se descarta: se registra como entrada del usuario sin FK al catálogo. Deseleccionar o editar limpia también esos ids.
- Verificación del panel (otra sesión, versión 1.3.12-6): el panel NO desactiva la fila base al crear variantes; el snapshot devuelve base + variantes activas. Este cambio de la app cubre igualmente catálogos viejos o filas dadas de baja a mano.

### Verificación
- `flutter analyze` sin issues y suite completa en verde (34/34).

---

## 1.4.0-6 (anterior)

Versión **1**, sub modificación semigrande **4**, subcambios menores **0**, revisión **6**.
Diálogo de variante con dos acciones en horizontal (`Cancelar` / `Guardar`) y avatar sin datos muertos: el JSON del perfil guarda solo lo que la app muestra.

### Cambios
- `school_data_page.dart` (`_askCustomVariant`): se retira la acción «Sin variante»; sobraban tres acciones y el `OverflowBar` del `AlertDialog` las apilaba en vertical. «Guardar» con el campo vacío produce exactamente lo mismo que «Sin variante» (variante null), y el texto de ayuda ya indica dejar vacío si no aplica. Con dos acciones caben en horizontal incluso con letra moderadamente grande; a escalas extremas se apilan solas sin romperse.
- **Avatar sin datos muertos**: `AvatarConfig` guarda solo `baseAvatarId` y `avatarPath` (lo único que la app muestra); ya no escribe `hairStyle`, `hairColor`, `outfit`, `accessory` ni `skinTone` en `user_profile.avatar_config_json`. El lector ignora llaves viejas (perfiles existentes siguen cargando y se normalizan al siguiente guardado), se retiran los métodos de personalización sin uso del provider y se elimina la página huérfana `simple_avatar_editor_page.dart` (sin ruta ni caller).

### Verificación
- `flutter analyze` sin issues y suite completa en verde (34/34), con prueba nueva de compatibilidad del JSON viejo del avatar y de la serialización reducida.

---

## 1.4.0-5 (anterior)

Versión **1**, sub modificación semigrande **4**, subcambios menores **0**, revisión **5**.
Acceso directo para poner la variante cuando la lengua sí está en el catálogo pero su variante no: seleccionada la fila base (sin variante), debajo de los chips aparece «Nombre: sin variante» con el botón **«Agregar mi variante»**; al escribirla, la selección base se reemplaza por la personalizada (chip «Nombre · Variante», guardada en el perfil y sugerida con `variant` igual que una lengua nueva), sin deseleccionar ni reescribir el nombre a mano. Cancelar o elegir «Sin variante» conserva la selección base tal cual.

### Detalle
- `school_data_page.dart`: `_buildLanguageChips` ahora regresa una columna (chips + renglones por lengua base seleccionada sin variante, en ambas secciones: lenguas originarias e idiomas). El registro de la variante personalizada se comparte con el flujo de escritura libre vía `_registerCustomLanguage(..., replacesCatalogId)`, que retira la fila base antes de registrar la personalizada para no duplicar el nombre en el perfil ni en el envío.
- **Otra variante no registrada aunque la lengua sí tenga variantes dadas de alta**: el selector de variantes ahora incluye al final «Escribir mi variante…» (para quien habla una variante distinta de las listadas), y el renglón «Agregar mi variante» también aparece cuando la única variante registrada no es la suya (antes solo salía con la fila base sin variante).
- **Correcciones de esquema y salvamento (auditoría de la generación de la BD)**: no hay script generador en el repo — el asset se genera fuera (el `export:seed` del roadmap sigue pendiente) — así que se auditó el esquema binario contra todo lo que el código inserta/consulta y se arreglaron tres cosas: (1) el salvamento ahora restaura primero `catalog_suggestion_queue` y luego el perfil (con FK activas, restaurar el perfil antes que su escuela sugerida pendiente reventaba la transacción y se perdía todo el salvamento); (2) al aplicar el snapshot, las **carreras suben antes que las preguntas** (una carrera nueva con su pregunta relacionada en el mismo snapshot violaba la FK y tiraba toda la sincronización); (3) el asset sube a versión 6 y reconstruye `catalog_suggestion_queue` sin el `UNIQUE(kind, name, municipality_id)` que en cola sin red colisionaba variantes distintas del mismo nombre (el panel sí las distingue). Se elimina además la BD vieja `database_model/app_vocacional_ittux_sqlite.db` (traía la tabla ya eliminada `avatar_configuration` y solo 19 escuelas; la app no la usa).
- Sin cambios de contrato, esquema ni payload respecto a la revisión 4 (mismo objeto `{name, variant}` y misma sugerencia con variante).

### Verificación
- `flutter analyze` sin issues y suite completa en verde (30/30, sin cambios de lógica de datos en esta revisión). La confirmación visual del botón en pantalla queda para la corrida en dispositivo.

---

## 1.4.0-4 (anterior)

Versión **1**, sub modificación semigrande **4**, subcambios menores **0**, revisión **4**.
Variante regional de lenguas/idiomas de punta a punta, siguiendo el contrato que el panel ya acepta: en el catálogo cada variante es su propia fila (la base lleva `variant` null), el aspirante elige la suya o la escribe si su lengua no está, el perfil la guarda y la evaluación la envía como objeto `{name, variant}`.

### Base de datos local
- `assets/database/app_vocacional_catalog.db`: nueva columna `variant TEXT` en `languages`, `user_languages` y `catalog_suggestion_queue` (la semilla actual queda toda en null; el panel manda las filas con variante al sincronizar). `_assetDbVersion` sube de 4 a 5: al actualizar, el salvamento existente rescata perfil/resultados/colas y los restaura en la BD nueva (las filas viejas quedan con variante null y se completan desde el catálogo al leer el perfil).

### Catálogo y perfil
- `Language.variant` (en `catalog_models.dart`): se lee del snapshot y tolera filas de catálogos viejos sin la columna (queda null). La sincronización ya guardaba cualquier columna extra del snapshot, así que las variantes nuevas del panel aterrizan solas en la tabla local.
- Registro (`school_data_page.dart`): los chips se agrupan por nombre; si una lengua tiene variantes, tocar su chip abre el selector con cada variante y la opción «Sin variante» (fila base), y la elegida se ve en el chip como «Nombre · Variante». Sin variantes en catálogo, el comportamiento es idéntico al anterior. La variante elegida viaja en `UserProfile.languageVariants` (paralela a ids/nombres) y `ProfileRepository` la persiste en `user_languages.variant` (con respaldo desde el catálogo por id para perfiles guardados antes de esta función).

### Lengua/idioma no listado (escrito por el usuario)
- Al escribir una lengua/idioma que no aparece, un diálogo pregunta su variante (opcional: «Alta», «de la Costa», «Americano»… o «Sin variante»). Queda visible en su chip («Nombre · Variante»), se guarda en el perfil y la sugerencia sale con `variant` al panel (directo si hay red, o en la cola local con su columna nueva; al vaciar la cola se reenvía con la variante). El panel deduplica por tipo+nombre+variante y al aprobarla la crea en el catálogo.

### Envío de evaluaciones
- `SyncService`: `student.languages` y `student.idioms` ahora son siempre objetos `{name, variant}` (antes solo el nombre), con `variant` null cuando no aplica. Precedencia al armar el payload: variante guardada en el renglón relacional del perfil → variante del catálogo por id → variante del perfil en memoria. `language_ids` no cambia.

### Pruebas y verificación
- Suite de 24 a **30 pruebas**: payload con objetos `{name, variant}`, sugerencia que reenvía la variante capturada (y variante vacía como null), y `Language.fromMap` con/sin columna. `flutter analyze` sin issues; asset verificado (integridad ok, 29 lenguas, ninguna con variante registrada todavía).
- Para probar la selección de variantes contra datos reales hay que dar de alta variantes en el panel (otra sesión) o sugerir una con variante desde la app y aprobarla; sin variantes dadas de alta, la experiencia es la misma de la revisión anterior. Género no cambia: ya viaja `Masculino`/`Femenino`/`Otro` en `student.gender`.

---

## 1.4.0-3 (anterior)

Versión **1**, sub modificación semigrande **4**, subcambios menores **0**, revisión **3**.
Correcciones detectadas en una corrida debug real en dispositivo (Moto G84 5G): la consola marcaba dos problemas repetidos y un aviso del sistema. Ninguno tumbaba la app, pero dejaban la experiencia trabada o sin respuesta visual.

### Problemas vistos en el log y su arreglo
- **Excepción repetida «ListTile background may be invisible»**: las tarjetas institucionales pintaban su fondo **encima** del área de toque, así que el efecto al tocar opciones dentro de tarjetas (interruptores de Ajustes, «¿Hablas alguna lengua…?» en registro) no se veía y en debug la consola se llenaba de excepciones. Arreglo en `institutional_components.dart`: la tarjeta ahora envuelve su contenido en un `Material` transparente **dentro** de la decoración; el efecto de toque se pinta sobre la tarjeta, como en los menús que ya funcionaban.
- **«Database has been locked for 0:00:10»**: al aplicar un snapshot nuevo del catálogo (~14 mil UPSERTs) se guardaba fila por fila reteniendo la BD más de 10 s; las consultas de la pantalla esperaban detrás. Arreglo en `catalog_repository.dart`: los UPSERTs se envían en lotes de 500 dentro de la misma transacción (misma atomicidad, un viaje por lote en vez de uno por fila).
- **`OnBackInvokedCallback is not enabled`** (aviso de Android): activado `android:enableOnBackInvokedCallback="true"` en el manifiesto principal, que habilita el gesto atrás predictivo del sistema.

### Verificación
- Corrida en dispositivo real con la URL HTTPS de ngrok y API key cargada; la línea de salvamento de BD de la revisión anterior se ejecutó sin errores en el teléfono.
- Tras los arreglos: `flutter analyze` sin issues y suite completa en verde (24/24). El resto del log de la corrida (Impeller/Vulkan, propiedades del vendor, teclado, jank del primer frame en debug) es ruido del sistema, no de la app. Una segunda corrida en el mismo dispositivo confirmó que ya no salen ni las excepciones de `ListTile` ni el aviso de bloqueo de BD.

### Ajustes visuales de la misma revisión (capturas del dispositivo)
- **Letras recortadas en botones**: con la escala de fuente del teléfono, el texto excedía la altura fija de 52 (48 en «Ir al sitio oficial») y el botón lo cortaba por arriba/abajo descentrado. Ahora los botones usan altura **mínima** (`minimumSize`) con padding vertical menor: crecen si la letra viene grande en vez de recortar (`primary_button.dart`, «Continuar» y botones del diálogo de salida en `test_page.dart`, «Ir al sitio oficial» en `career_ranking_page.dart`); `AppTypography.button` gana `height: 1.2` y el tema baja su padding vertical de 15 a 12. El texto de `PrimaryButton` además es `Flexible` con elipsis a una línea para no desbordar en pantallas angostas.
- **Tarjeta del historial gris**: `_HistoryCard` usaba su propio `Material`+`Container` en vez del componente común. Ahora usa `InstitutionalCard` (la misma tarjeta blanca con sombra del perfil), conservando el toque, el estado de envío y el reintentar.

---

## 1.4.0-2 (anterior)

Versión **1**, sub modificación semigrande **4**, subcambios menores **0**, revisión **2**.
Blindaje frente a acciones del usuario y a prueba de cambios de versión de la BD de catálogo, sin tocar el flujo que ya funciona: los envíos se encolan antes de intentar (cerrar la app ya no puede perder una evaluación), la BD reemplaza su asset sin perder jamás los datos del usuario, y los catálogos se descargan una sola vez aunque coincidan splash, fondo, sync en vivo y botón manual.

### Dependencias
- `pubspec.lock`: actualización dentro de las constraints ya declaradas (36 paquetes; p. ej. `http`, `sqflite`, `uuid` a su menor/patch más nuevo resoluble). Los majors de `flutter_riverpod` (3.x) y `go_router` (18.x) quedan congelados a propósito: exigen migración de código y son proyecto posterior a residencias.
- `sqflite_common_ffi` en `dev_dependencies` (solo pruebas de escritorio; no viaja en el APK, sin impacto en compilaciones).

### Blindaje frente al usuario
- `sync_service.dart`: el envío de una evaluación entra **primero** a la cola y solo después se intenta en el momento; si el usuario cierra la app durante el intento, al reabrir la cola reenvía (el servidor deduplica por `result_id`). `syncPendingQueue()` además es de vuelo único (arranque y reintentos manuales ya no procesan en paralelo).
- `test_page.dart`: el botón «Continuar ›» se deshabilita mientras guarda (doble toque ya no salta preguntas) y si el guardado falla muestra aviso sin avanzar.
- `test_provider.dart`: `answerQuestion`/`nextQuestion`/`completeTest` persisten en BD **antes** de actualizar el estado en memoria (un fallo de escritura ya no pierde el avance en silencio).
- `thank_you_page.dart` + `result_local_datasource.dart`: guardia de reentrada por sesión (`getBySessionId`); reentrar a la pantalla de gracias reutiliza el mismo resultado en vez de duplicar historial y evaluación.
- `splash_page.dart` + `catalog_live_sync.dart`: tras sincronizar también se invalida `municipalitiesProvider` (permanecía con datos viejos hasta reiniciar).

### Base de datos a prueba de cambio de versión de asset
- Nuevo `lib/core/database/db_salvage.dart`: al reemplazar la BD local por una versión nueva del asset, `AppDatabase` primero salva las tablas de usuario (`user_profile`, `user_languages`, `test_sessions`, `test_answers`, `career_open_answers`, `test_results`, `sync_queue`, `catalog_suggestion_queue`) y las llaves locales de `content_metadata` (`server_catalog_version`, `active_session_id`), y las restaura en la BD nueva en una sola transacción, filtrando columnas/tablas que el esquema nuevo ya no tenga (se omite sin romper). Los catálogos no se salvan: los posee el asset y la sincronización. El camino normal no cambia (primer inicio copia el asset; sin cambio de versión no se toca nada), pero subir `_assetDbVersion` ya no borra los datos del usuario.
- Prueba con BDs temporales reales: esquema viejo → esquema nuevo sin una columna y sin una tabla → perfil, respuestas, resultados, cola y metadata sobreviven intactos.

### Sincronización de catálogos optimizada
- `catalog_sync_service.dart`: vuelo único en la descarga/aplicación del snapshot (splash acotado, reintento en fondo, sync en vivo cada 5 min, al reanudar y botón manual comparten la misma operación en vez de descargar dos veces); el fallback de `checkAndSync()` cuando falta el endpoint de versión ya no repite el chequeo `/health`; un fallo al vaciar la cola de sugerencias ya no bloquea la descarga de catálogos (la cola se reintenta en el siguiente sync).

### Pruebas y verificación
- Suite de 12 a **24 pruebas** (nuevas: `sync_service_test.dart` encolar→enviar/reintento/agotar intentos con fakes inyectados; `catalog_sync_service_test.dart` vuelo único y decisión de versión; `db_salvage_test.dart` con `sqflite_common_ffi`). `flutter analyze` sin issues; asset verificado intacto (`integrity_check`, conteos).
- Sigue pendiente (consciente, sin tocar): migrar Riverpod/go_router majors, las migraciones formales `onCreate`/`onUpgrade` de sqflite (sustitutas del salvamento cuando se reescriba la capa de BD) y la prueba del APK en dispositivo físico (en esta máquina no hay Android SDK).

---

## 1.4.0-1 (anterior)

Versión **1**, sub modificación semigrande **4**, subcambios menores **0**, revisión **1**.
Endurecimiento de sincronización y datos sin tocar el flujo que ya funciona: el splash usa el chequeo ligero de versión, el historial muestra el estado de envío con reintento manual, y Android solo permite HTTP plano en builds debug/profile (release exige HTTPS).

### Sincronización de catálogos y envíos
- `splash_page.dart`: el arranque usa `checkAndSync()` (versión ligera) en vez de descargar el snapshot completo en cada apertura; el snapshot solo baja si hay versión nueva o el panel viejo no expone `/api/catalog-version`.
- `catalog_repository.dart` + `catalog_sync_service.dart`: nueva decisión pura `isCatalogUpToDate(local, remote)`; una versión remota **menor** (reinicio de BD del panel) también fuerza sincronización, ya no queda atrapada la copia local.
- `sync_service.dart` / `sync_queue.dart`: al agotar los 5 intentos la evaluación queda `failed` **visible** (el payload nunca se borra sin confirmación del servidor); nuevos `retryItem()` / `retryFailed()` con intentos en cero.
- `test_history_page.dart` + `result_provider.dart`: cada evaluación muestra su estado («Enviado al panel», «Pendiente de envío», «No enviado») con botón **Reintentar** cuando está en cola; `is_synced` por fin se lee en la interfaz.
- `dashboard_api.dart`: los fallos (HTTP 401/500, timeouts, sin red) se registran con `debugPrint` por método; las firmas no cambian.
- `thank_you_page.dart`: si el perfil aún no cargó, se fuerza `loadProfile()` antes de enviar/encolar (ya no se pierde el envío en silencio); el `catch` final deja diagnóstico en consola.
- `sync_service.dart`: el tipo lengua/idioma se resuelve también desde la tabla `languages` por id cuando falta la fila relacional del perfil (los ids `lan_...` del panel no se distinguen por prefijo).

### Datos y cálculo
- `catalog_repository.dart`: `getSchools(municipalityId)` excluye escuelas con `municipality_id NULL` («Globales») al filtrar por municipio.
- `result_calculator.dart`: fuera los parámetros sin uso `answers`/`questionIds` en `calculateCareerMatches`/`_calculateAffinity` (y sus callers); comentario corregido a la fórmula real **72 % perfil vectorial + 28 % congruencia Holland** (las preguntas por carrera no suman puntos).
- `result_local_datasource.dart`: `isSynced()` y `getQueueStates()`; desempate estable `created_at DESC, id DESC` en listados de resultados.

### Limpieza y Android
- Fuera código muerto: `lib/core/database/database_seed.dart` (nunca se invocaba) y `NetworkInfo.hasConnection()` (sin uso; la verificación vigente es contra `/health` del panel).
- `assets/database/app_vocacional_catalog.db`: se elimina el `active_session_id` residual de `content_metadata`; conteos intactos (32 estados, 2,469 municipios, 13,347 escuelas, 29 lenguas, 11 carreras, 30 preguntas) y `server_catalog_version` sigue en 1.
- `android/app/src/main/res/xml/network_security_config.xml` (nuevo), referenciado **solo** desde los manifiestos `debug`/`profile`: HTTP plano permitido en desarrollo (emulador/LAN). El manifiesto principal no lo referencia, así que en release el tráfico claro queda bloqueado y la entrega va por HTTPS (ngrok/dominio con `--dart-define`).

### Pruebas
- Nueva carpeta `test/` con 12 pruebas: `result_calculator_test.dart` (normalización 0–50, código Holland con desempate RIASEC, acotamiento 0–10, orden y rango de afinidad) y `catalog_version_test.dart` (decisión de versión, incluido el caso de reinicio de BD). `flutter analyze` sin issues y 12/12 tests en verde.
- Pendiente de verificación en equipo con Android SDK/dispositivo: el build APK (aquí no hay SDK) para confirmar la fusión de manifiestos.
- Pendiente consciente y sin tocar: la migración de BD local sin pérdida de datos al subir la versión del asset (sigue la copia del asset); no se aplica hasta poder probarla en dispositivo con datos reales.

---

## 1.4.0-0 (anterior)

Versión **1**, sub modificación semigrande **4**, subcambios menores **0**, revisión **0**.
Unificación de catálogos institucional (app y panel): misma estructura y datos en SQLite de la app y MySQL del panel.

### Base de datos unificada (SQLite app + MySQL panel)
- `assets/database/app_vocacional_catalog_v15.db` (nueva): 32 estados, 2,469 municipios, 13,347 escuelas, 29 idiomas, 30 preguntas RIASEC, 11 carreras, 6 preguntas departamentales, 66 pesos RIASEC, 55 relaciones carrera-pregunta. Generada desde `schema_clean_catalog.sql` y adaptada a la estructura SQLite de la app.
- `admin_panel/sql/schema.sql` (panel): misma estructura y datos que la app SQLite. Tabla `students` con columnas `state_id` y `municipality_id` (sin FK de `school_id` para evitar error 1452 cuando el `school_id` de la app no existe en el panel).
- El panel guarda `state_id` y `municipality_id` al recibir evaluación (`/api/evaluations`).
- Las consultas del dashboard usan `COALESCE(s.municipality_id, sc.municipality_id)` y `COALESCE(s.state_id, m.state_id)` para obtener estado/municipio directamente de `students`, con fallback a JOIN por escuela.
- `getProfile()` ahora prioriza obtener estado/municipio desde `school_id` (escuela → municipio → estado) antes que desde los campos `state_id`/`municipality_id` del perfil, evitando que aparezca "No especificado" cuando el perfil tiene escuela pero no tiene esos IDs guardados directamente.

### Pantalla de editar perfil
- `lib/features/profile/presentation/pages/edit_profile_page.dart`: campos nombre, edad y género ahora editables (antes edad y género eran de solo lectura).
- Botón "Guardar cambios" desbloqueado: ya no requiere `state_id`, `municipality_id` ni `school_id` para habilitarse.
- Validación: nombre obligatorio (SnackBar si está vacío); edad se parsea a entero (usa edad actual si no es válida); género usa valor actual si no se selecciona.
- Estado, municipio y escuela se muestran como solo lectura (no editables desde esta pantalla).
- Pantalla dividida en dos secciones: "Información personal" (nombre, edad, género editables) y "Procedencia académica" (estado, municipio, escuela de solo lectura).
- Base de datos: se eliminó la tabla `avatar_configuration` (inútil, no se usaba). Los datos del avatar se guardan como JSON en `user_profile.avatar_config_json`.

## 1.3.3-11

### Tema institucional azul TecNM (Pantone 294 C, §§2.3–2.5)
- Fuente: Manual de Identidad Gráfica TecNM 2026 — `Pantone 294 C / C100 M85 Y30 K20 / R27 G57 B106 / #1B396A`. Solo azul.
- `lib/app/theme/app_colors.dart`: primario `#1B396A`, escala `50 #EEF2F7 → 900 #0B1A30`, secundario `#2F6AAE`, acero `#5A8AC0` (reemplaza morado), fondos `light #F1F5FA / dark #0B1526`, `onPrimary #FFFFFF`.
- `lib/app/theme/app_theme.dart`: responsivo claro/oscuro, `ColorScheme.fromSeed(primary)`, `indicatorColor` primario con etiqueta seleccionada blanca, sliders/switches/inputs en azules.
- Migración de duros verdes a azules en 16 pantallas (`0xFF00923F→0xFF1B396A`, claros `→#DCE9F8/#CBD8EA`, dark verdosos `→#0B1526/#111E33/#1A2A45`, cian `0xFF18A9D3→0xFF2F6AAE`, morado `0xFF6C2BC8→0xFF5A8AC0`).
- `pubspec.yaml`: `0.3.0+3 → 1.3.3+11` para alinear con esquema `X.Y.Z-R`.
- `README.md`: título/badge/versionado/footer a `1.3.3-11`, badge a `1B396A`, fila de tema + roadmap marcado.

## 1.3.2-10

Versión **1**, sub modificación semigrande **3**, subcambios menores **2**, revisión **10**.
Solo lógica: misma UI, colores, rutas y esquema de BD (SQLite v16 / MySQL sin ALTERs).

## App Flutter

### Catálogos en vivo y al arranque
- `lib/core/sync/catalog_live_sync.dart` (nuevo): observa el ciclo de vida y cada 5 min
  compara la versión ligera del panel; si hay novedades descarga, aplica, refresca
  pantallas y avisa con snackbar. No toca el test en curso.
- `lib/app/app.dart`: monta el observador vía `builder` (cubre todas las rutas).
- `lib/features/splash/presentation/pages/splash_page.dart`: el sync corre **acotado
  (8s) antes de navegar** para que lo nuevo del panel se vea desde la 1ª apertura;
  timeout global 25s con pantalla de error + **Reintentar** (adiós spinner infinito);
  texto de estado (“Actualizando catálogos…” / “Cargando…”).
- `lib/features/catalog/data/catalog_repository.dart`: si la versión no cambió se
  omite toda la escritura; si cambió, UPSERT de 1 sentencia por fila (sin REPLACE
  para no disparar cascadas de FK) y error con tabla e id exactos.

### Envío de resultados
- `lib/core/sync/sync_service.dart`: lenguas/idiomas por tipo relacional (ya no por
  prefijo `idioma_`, que fallaba con IDs `lan_...` del panel); conexión verificada
  contra el backend (`/health`) en vez de `google.com`; cola con tope de 5 intentos
  (`failed` se archiva, no reintenta infinito).
- `lib/core/sync/sync_queue.dart`: `markFailed()`.
- `lib/features/result/data/result_local_datasource.dart`: IDs de resultado UUID.
- `lib/core/network/dashboard_api.dart`: `fetchCatalogVersion()` (chequeo ligero, 8s).
- `lib/core/sync/catalog_sync_service.dart`: `getLocalCatalogVersion()` y
  `checkAndSync()` (solo descarga si la versión remota es mayor; sin red, difiere
  al siguiente arranque con red).
- `lib/core/network/network_info.dart`: `hasBackendConnection()` (conserva
  `hasConnection()` original).

### Test y abierta obligatoria
- `lib/features/test/presentation/pages/open_question_page.dart`: mínimo 10
  caracteres para finalizar (antes 1).
- `lib/features/test/presentation/pages/thank_you_page.dart`: test incompleto
  regresa a `/test`; sin abierta del top 1 (existiendo pregunta) regresa a
  `/open-question`; el top se fija y reutiliza al guardar; estados de progreso
  (“Calculando… → Guardando… → Enviando…”).
- `lib/features/profile/data/repositories/profile_repository.dart`: tipo de lengua
  resuelto desde el catálogo local con respaldo a prefijo.
- `lib/features/settings/presentation/pages/settings_page.dart`: diálogo de espera
  al actualizar manual + timeout de 60s (siempre cierra con mensaje).

## Panel web
- `admin_panel/src/server.js`: `GET /api/catalog-version` (con `API key`,
  `{version, updated_at}`) para el chequeo ligero de la app.

## Probar en físico
1. Agregar pregunta en el panel → abrir la app **una vez** (sin “Actualizar”) →
   test nuevo → debe aparecer.
2. Con red: cambiar algo en el panel → reanudar la app → snackbar de novedad.
3. Sin red: usar la app normal → al volver la red, entra en el siguiente arranque.
