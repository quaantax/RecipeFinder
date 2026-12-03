# RecipeFinder

Addon de World of Warcraft **Forever** (cliente `_forever_`, Interface `16001`) para ver las recetas de profesión que te faltan y **dónde se consiguen**, sin tener que ir a Wowhead.

## Qué hace

### Ventana de recetas (`/rfinder`, o clic izquierdo en el icono del minimapa)
- Una **pestaña con el icono** de cada profesión de tu personaje en el borde derecho de la ventana, como en las profesiones del juego (al pasar el ratón: nombre y nivel). Arriba a la izquierda se ve la profesión activa y tu nivel.
- **Ver la lista de otro personaje**: el título de la ventana ("RecipeFinder - Personaje") es un desplegable con tus personajes guardados, con el color de su clase y los iconos de sus profesiones. Al elegir uno, las pestañas, la lista, los niveles, "Puedo aprenderla ya" y "Mostrar ya aprendidas" pasan a ser los suyos. Sus datos son los guardados la última vez que entraste con él (abre la ventana de sus profesiones para que la detección de conocidas sea completa).
- **Otras profesiones**: la pestaña del libro, encima de la tuerca, abre un desplegable con las profesiones que no tienes. Al elegir una ves todas sus recetas (con el nivel en rojo, porque no la tienes) y la pestaña toma su icono; arriba pone "(no aprendida)". Pulsa una de tus profesiones para volver.
- Lista de las recetas que **aún no conoces** (con el nombre corto: sin "Fórmula:", "Receta:"… ni "encantar"), con el nivel requerido en verde si ya puedes aprenderla o en rojo si no.
- Cabecera de columnas (**Nombre**, **Fuente**, **Nivel**): clic en una para ordenar la lista por ella y otro clic para invertir el orden. La activa va en blanco con una flecha y se recuerda. Por defecto, por nivel requerido.
- Iconos en cada fila con las formas de conseguirla. Al pasar el ratón por un icono se explica qué significa:
  - Bolsa: botín de mobs (se puede comerciar)
  - Calavera: botín que se liga al recogerlo
  - "!": recompensa de misión
  - Bolsa de mercader: vendedor
  - Libro: instructor
  - Caja: cofre u objeto del mundo (los cofres genéricos se agrupan por nombre)
  - Regalo: contenedor que se abre desde la bolsa (cajas, sacos, alijos…)
- **Buscador** por nombre y **desplegable de filtros** por categoría (Botín, Cofre / objeto, Contenedor, Misión, Vendedor, Instructor; todas activas por defecto). Encima del botón de filtros, la casilla **Mostrar ya aprendidas** añade a la lista las recetas que ya conoces, en gris y con una marca verde (se recuerda).
- Casilla **Puedo aprenderla ya** debajo de la lista, a la derecha: oculta las recetas que piden más nivel del que tienes ahora (se recuerda). No se aplica al ver una profesión que no tienes.
- Tooltip de la receta al mantener **Mayúsculas** sobre una fila (configurable); aparece fuera de la ventana para no tapar el detalle. Mayúsculas + clic enlaza la receta en el chat.
- Al pasar el ratón por el **nombre de la receta** (arriba del detalle) se ve qué hace: el efecto del encantamiento o el objeto que fabrica. Mayúsculas + clic la enlaza en el chat.
- **Detalle** de la receta seleccionada, por secciones. Clic en el título de una sección (+/-) para plegarla o desplegarla; se recuerda para todas las recetas y entre sesiones:
  - Mobs que la sueltan, con nivel, rango (élite, jefe…), probabilidad y ubicación.
  - Drops mundiales: lista de mobs ordenada por probabilidad, de 20 en 20 ("Mostrar 20 más").
  - Cofres y objetos del mundo, con su probabilidad y ubicación clicable (si están en varios sitios, se indica cuántos).
  - Contenedores que la pueden dar al abrirlos.
  - Vendedores (indicando si tienen stock limitado), misiones (con quién las da) e instructores (con el coste).
  - Cada fuente es una **fila**: nombre a la izquierda (nivel y rango en gris), probabilidad en dorado a la derecha y, debajo, la ubicación con un icono de mapa. Las filas alternan el fondo para distinguirlas.
  - Si la fila tiene ubicación, **clic en cualquier parte de ella** abre el mapa en la zona y pone un marcador (con TomTom si está instalado, o el marcador del juego). Si el NPC o cofre aparece en varios sitios, se usa **el más cercano a ti**.

### Avisos fuera de la ventana
- **Tooltip de los mobs**: "Suelta recetas que te faltan:" con cada receta y su probabilidad.
- **Placas de nombre**: icono de pergamino junto a los enemigos que sueltan recetas que te faltan.
- **Tooltip de los objetos de receta**: de dónde se consigue y **a qué personajes les falta** ("Le falta a: Fulano (150), Mengano (80)"), con el color de su clase y su nivel de profesión en verde si ya pueden aprenderla o en rojo si no. "Le falta a:" va en rojo. Debajo, **quién la conoce ya** ("Ya la conocen: Zutano"), en verde. Funciona también con las **recetas nuevas de Forever** que no están en los datos de vanilla: se reconocen por ser objetos de tipo receta (la profesión sale de su tipo) y se sabe si las conoces por el "Ya aprendido" del tooltip del juego o por el nombre guardado al abrir la ventana de la profesión.
- **Vendedores y casa de subastas**: un **!** sobre las recetas que faltan: amarillo si te falta a ti, azul si sólo le falta a otro de tus personajes. Al abrir un vendedor, el chat lista sus recetas que os faltan, con el stock si es limitado.

Para saber qué les falta a tus otros personajes, cada uno guarda sus profesiones y recetas al conectarse: **entra una vez con cada personaje** (y abre la ventana de sus profesiones si quieres la detección completa). Sólo se cuentan los personajes del mismo reino y facción.

Los drops mundiales (recetas que sueltan más de 20 mobs) no se avisan en mobs ni placas, para no llenar de avisos todo el juego.

### Opciones
En la **pestaña de la tuerca** (abajo del todo en el lateral derecho de la ventana) y también en **Opciones → AddOns → RecipeFinder** del juego. Se guardan para todos tus personajes.

| Opción | Por defecto |
|---|---|
| Icono en el minimapa | Sí |
| Icono en placas de enemigos | Sí |
| Avisos en el tooltip de los mobs | Sí |
| Avisos en el tooltip de las recetas | Sí |
| Decir a qué personajes les falta una receta | Sí |
| Decir qué personajes ya conocen una receta | Sí |
| Marcar recetas en vendedores y subasta | Sí |
| Avisar en el chat al abrir un vendedor | Sí |
| Tooltip de la lista sólo con Mayúsculas | Sí |
| Mostrar vendedores y misiones de la otra facción | No |

### Comandos
| Comando | Qué hace |
|---|---|
| `/rfinder` o `/recipefinder` | Abre/cierra la ventana |
| `/rfinder options` | Abre la pestaña de opciones |
| `/rfinder target` | Lista las recetas que suelta el mob seleccionado |
| `/rfinder plates` | Activa/desactiva el icono en las placas |
| `/rfinder debug` | Diagnóstico: versión, facción, profesiones y recetas conocidas por método (hechizo, caché, objeto, nombre) |

## De dónde salen los datos

El juego dice qué recetas conoces, pero **no** quién suelta cada una. Esa información va dentro del addon (`Data/`), generada con un script a partir de bases de datos de servidores de la comunidad:

- **[CMaNGOS Classic-DB](https://github.com/cmangos/classic-db)** (GPL v3): objetos de receta, tablas de botín con probabilidades (mobs, contenedores y cofres), vendedores, misiones (también las que enseñan la receta directamente), instructores y posiciones de NPC y cofres.
- **[QuestieDB](https://github.com/Questie/QuestieDB)** (GPL v3), versión Forever, **en prueba**: recetas nuevas de Forever que no existen en vanilla (vendedores, mobs, cofres, contenedores y misiones de Forever) y fuentes nuevas de Forever para recetas que ya teníamos. No trae probabilidades de botín, ni nivel de profesión (el addon lo lee del tooltip), ni instructores. Va en un archivo aparte (`Data/Questie.lua`) que sólo añade cosas a los datos de CMaNGOS sin quitar ni cambiar nada.
- **[AzerothCore](https://github.com/azerothcore/azerothcore-wotlk)** (AGPL v3): `factiontemplate_dbc` (plantillas de facción, para saber si un NPC es de Alianza, de Horda o neutral) y `creature_template_locale`, `gameobject_template_locale` y `quest_template_locale` (nombres traducidos).

Son datos de **vanilla (1.12)**. Forever ha cambiado algunas cosas, así que el addon prefiere lo que dice el propio juego cuando puede:

- **Nivel de profesión requerido**: se lee del tooltip del objeto de receta y de la ventana del instructor (al abrirla), y se guarda.
- **Fuentes aprendidas en el juego**: cuando te cae una receta de un mob, de un cofre, de algo que abres de la bolsa o pescando, la ves en un vendedor o es recompensa de una misión, se guarda de dónde sale y dónde estabas (`RecipeFinderDB.seen`, común a todos tus personajes). Se mezcla con los datos: así aparecen en la lista las **recetas nuevas de Forever** y se añaden fuentes que vanilla no tenía, con su ubicación clicable, sus filtros y los avisos en mobs, placas y tooltips. Estas fuentes no llevan probabilidad. Además, al abrir la ventana de una profesión, las recetas que conoces y no están en los datos (nuevas de Forever) se añaden a la lista como **ya aprendidas** (visibles con "Mostrar ya aprendidas") con "Fuente desconocida"; a tus otros personajes con esa profesión les salen como pendientes. Si luego ves el objeto de esa receta (vendedor, botín), se junta con ella por el nombre de lo que enseña.
- **Recetas conocidas**: se consulta al juego (`IsPlayerSpell`) y, al abrir la ventana de cada profesión, se guarda de cada receta su hechizo, el objeto que fabrica y su nombre. También se guarda qué objetos de receta marca el juego como "Ya aprendido" al ver su tooltip (o en el vendedor y la subasta). Una receta cuenta como conocida si coincide cualquiera de ellos, así se detectan también las que Forever ha cambiado o renombrado. **Abre una vez la ventana de cada profesión** para que la detección sea completa.
- **Nombres**: los de recetas, contenedores y profesiones salen traducidos del juego. Los de NPC, cofres y misiones vienen traducidos de AzerothCore en un archivo por idioma (`Data/Locale_xxXX.lua`: alemán, español, francés, coreano, ruso, chino simplificado y tradicional). Cada uno sólo actúa con el cliente en su idioma y sólo guarda los nombres que cambian respecto al inglés. Con otros idiomas (p. ej. portugués o italiano) salen en inglés. Además, al ver un NPC (ratón encima, objetivo o placa) se guarda el nombre que da el juego, que manda sobre el de los datos.
- **Facción del personaje**: se filtra lo que tu facción no puede usar (vendedores y misiones de la otra).

### Regenerar los datos
Requiere Node.js. El volcado y la tabla de facciones se descargan en `tools/cache/` (ignorado por git):

```
tools/cache/ClassicDB.sql            (ClassicDB_1_12_1_z2815.sql.gz descomprimido)
tools/cache/factiontemplate_dbc.sql
tools/cache/creature_template_locale.sql     (AzerothCore, data/sql/base/db_world/)
tools/cache/gameobject_template_locale.sql
tools/cache/quest_template_locale.sql
```

```
node tools/build-data.js
```

Genera `Data/Recipes.lua` (recetas, NPC, misiones, cofres y contenedores) `Data/WorldDrops.lua` (mobs de cada drop mundial) y `Data/Locale_*.lua` (nombres traducidos por idioma; si faltan las tablas de traducción, se generan vacíos).

Datos de QuestieDB (prueba). Necesita el addon QuestieDB instalado junto a este (o la ruta a su `QuestieDB_Forever.toc` como argumento) y ejecutarse **después** de `build-data.js`, porque sólo añade lo que falta en `Data/Recipes.lua`:

```
node tools/build-questie.js
```

Genera `Data/Questie.lua`. Para quitar la prueba basta con borrar su línea del `.toc`.

## Estructura

```
RecipeFinder.toc        Manifiesto: versión del juego y archivos a cargar
Core.lua                Arranque, profesiones, recetas conocidas, facción,
                        nivel requerido real, opciones y comandos
Locales/enUS.lua        Textos de la interfaz en inglés (base para cualquier idioma)
Locales/esES.lua        Textos en español (sólo con el cliente en español)
Data/Recipes.lua        Recetas, NPC, misiones, cofres y contenedores (GENERADO)
Data/WorldDrops.lua     Mobs de los drops mundiales (GENERADO)
Data/Questie.lua        PRUEBA: recetas y fuentes de Forever sacadas de QuestieDB (GENERADO)
Data/Locale_*.lua       Nombres traducidos de NPC, cofres y misiones, uno por idioma (GENERADO)
Modules/Location.lua    Coordenadas del servidor -> zona (x, y) de NPC y cofres; mapa y marcadores
Modules/Tooltip.lua     Líneas en los tooltips de mobs y de recetas
Modules/Nameplates.lua  Icono en las placas de nombre
Modules/Options.lua     Página de opciones (ventana y menú del juego)
Modules/Shops.lua       Marcas y avisos en el vendedor y la casa de subastas
Modules/Learn.lua       Apunta de dónde salen las recetas que ves en el juego (botín, vendedores, misiones)
Modules/Minimap.lua     Botón del minimapa
Modules/Browser.lua     Ventana principal: lista, filtros y detalle
tools/sqldump.js        Lector de volcados SQL
tools/build-data.js     Generador de Data/
tools/questie.js        Lector de la base de datos de QuestieDB (CBOR dentro de su .toc)
tools/build-questie.js  Generador de Data/Questie.lua (prueba)
```

## Limitaciones conocidas
- Recetas de QuestieDB (prueba): sin probabilidad de botín; el nivel de profesión aparece como 0 hasta que el juego tiene el objeto en caché y el addon lo lee de su tooltip. Los NPC de mazmorra se señalan en la entrada de la mazmorra. Los nombres de los NPC nuevos de Forever salen en inglés.
- Las fuentes aprendidas en el juego sólo incluyen lo que veis tus personajes y no tienen probabilidad. El nombre de los cofres nuevos se toma del último tooltip de objeto del mundo que viste antes de abrirlo.
- 51 recetas no aparecen como botín, venta, misión ni instructor en los datos: se dejan fuera de la lista porque probablemente no se pueden conseguir.
- Algunas recetas salen de cofres genéricos o cajas fuertes que dan de todo con probabilidad muy baja.
- Si Forever ha cambiado drops, vendedores o recetas respecto a vanilla, los datos no lo reflejan.
- En alemán, español y francés unos 480 NPC no tienen traducción en los datos y salen en inglés hasta que los veas en el juego. En coreano las misiones salen en inglés.
- Los textos del propio addon están en español y en inglés; con el cliente en otro idioma salen en inglés. La salida de `/rfinder debug` está sólo en español.
- La ubicación más cercana se calcula al mostrar el detalle; si te mueves mucho, vuelve a seleccionar la receta para actualizarla.
- Las marcas de la subasta usan la ventana clásica de la casa de subastas; si Forever o otro addon la sustituye, sólo queda el aviso del tooltip.
- Los cofres que no aparecen en ningún sitio del mundo (sólo existen como plantilla en los datos) no se cuentan como origen.

## Historial
- **Prueba con datos de QuestieDB**: 879 recetas nuevas de Forever con su fuente (vendedores, mobs, cofres, contenedores, misiones) y 95 fuentes nuevas de Forever en 39 recetas que ya había; 346 NPC más con su posición (los de mazmorra, en la entrada). Los datos de CMaNGOS siguen igual: lo de Questie va aparte en `Data/Questie.lua`.
- **Ordenar por columnas**: clic en Nombre, Fuente o Nivel para ordenar la lista; otro clic invierte el orden.
- **Corregido**: error con los "valores secretos" de Forever (p. ej. el tooltip del minimapa): el addon ya no intenta comparar textos del juego protegidos.
- **Corregido**: la ventana de profesiones de Forever usa la API moderna (`C_TradeSkillUI`), así que el addon no llegaba a leerla. Ahora sí: se guardan las recetas conocidas al abrirla y aparecen las de Forever ya aprendidas.
- **Recetas de Forever ya aprendidas**: se leen de la ventana de la profesión y aparecen en la lista (con "Mostrar ya aprendidas") con fuente desconocida; se juntan con la receta vista si luego la encuentras.
- **Aprende de lo que ves**: guarda de dónde salen las recetas que saqueas (mobs, cofres, contenedores, pesca), ves en vendedores o recibes de misiones, y las añade a la lista y al detalle. Las recetas nuevas de Forever aparecen así en la ventana.
- **Recetas nuevas de Forever** (las que no existen en vanilla) en los avisos "Le falta a:" / "Ya la conocen:" y en las marcas de vendedor y subasta. Detección de recetas conocidas también por el "Ya aprendido" del tooltip del juego. "Le falta a:" en rojo.
- Las recetas conocidas de cada personaje se guardan también al detectar sus profesiones (no sólo al entrar y salir), por si al entrar el juego aún no las había dado.
- **"Ya la conocen:"** en el tooltip de las recetas, con tus personajes que ya la tienen aprendida (opción para quitarlo). El tooltip del título de la ventana sale ahora por encima.
- **Corregido**: las profesiones de cada personaje no se guardaban, así que los demás personajes no salían en el desplegable ni en "Le falta a:". También se guarda ya el personaje con su reino (antes quedaba como "Nombre-").
- Corregido un error al abrir la lista de personajes si alguno se había guardado sin el nombre del reino.
- **Ver la lista de otro personaje** desde el título de la ventana.
- **Puedo aprenderla ya**: casilla bajo la lista para ver sólo las recetas que tu nivel de profesión actual permite aprender.
- **Interfaz en inglés**: los textos del addon salen en inglés con cualquier cliente que no esté en español (antes salían siempre en español).
- **Nombres traducidos a todos los idiomas** con datos en AzerothCore: alemán, francés, coreano, ruso y chino (simplificado y tradicional), además del español. Un archivo por idioma (100-190 KB); sólo actúa el del idioma del cliente.
- **Nombres en español** de NPC (3381 de 3866), cofres y misiones, a partir de AzerothCore; archivo de 105 KB que sólo se carga con el cliente en español. El addon también aprende el nombre que da el juego al ver cada NPC.
- **Cabecera de columnas** en la lista: Nombre, Fuente y Nivel (la ventana crece un poco para que quepa).
- **Detalle más legible**: cada fuente en su propia fila con fondo alterno, la probabilidad alineada a la derecha en dorado y la ubicación debajo con icono de mapa; toda la fila es clicable.
- **Otras profesiones**: pestaña con un libro encima de la tuerca; abre un desplegable con las profesiones que no tienes para ver sus recetas.
- La casilla **Mostrar ya aprendidas** pasa encima del botón de filtros.
- La casilla **Mostrar ya aprendidas** sale del desplegable de filtros y pasa a la barra de arriba, junto al botón de filtros, para que esté siempre a la vista.
- **Avisos en vendedor y subasta**: marca **!** en las recetas que te faltan a ti o a tus otros personajes, resumen en el chat al abrir un vendedor y "Le falta a:" en el tooltip de las recetas. Cada personaje guarda sus profesiones al conectarse. Tres opciones nuevas.
- **Tooltip en el nombre de la receta** del detalle: qué hace el encantamiento o qué fabrica.
- **Nombres más legibles en la lista**: sin el prefijo común de la profesión, y los iconos pegados al nivel para dejar más sitio al nombre.
- **Mostrar ya aprendidas**: casilla en el desplegable de filtros para ver también las recetas que ya conoces.
- **Nueva maquetación**: lista y detalle en dos paneles del mismo tamaño con marco; las opciones pasan a una pestaña con una tuerca bajo las de profesión (se quitan los botones Recetas/Opciones de arriba).
- Pestañas ordenadas: primero las profesiones principales y después las secundarias.
- Pestañas de profesión más grandes (48 px); "Buscar" como texto de ayuda dentro del buscador.
- **Pestañas de profesión** con icono en el lateral derecho de la ventana.
- **Secciones plegables** en el detalle: el título es un botón con fondo azul oscuro (se ilumina al pasar el ratón); clic para plegar o desplegar al instante; se guarda.
- **Ubicación más cercana**: NPC y cofres con varias apariciones llevan a la más cercana al jugador; los cofres indican cuántos sitios hay en el mundo y ya no salen cofres sin aparición ("ubicación desconocida").
- **Detalle por secciones**: cada fuente con su icono, título en dorado y línea separadora; varios vendedores o misiones van bajo una sola cabecera.
- **Fondo más oscuro** en el desplegable de filtros y en los tooltips de los iconos y enlaces de la ventana.
- **Recetas sin origen**: ahora se leen cofres y objetos del mundo (con ubicación clicable), contenedores que se abren desde la bolsa y misiones que enseñan la receta directamente. Dos categorías y filtros nuevos.
- **Detección de recetas conocidas más robusta**: también por objeto fabricado y por nombre; `/rfinder debug` muestra qué método detecta cada una.
- **Recetas de instructor** y categorías con iconos del juego, desplegable de filtros y descripción al pasar el ratón por cada icono.
- **Nivel requerido real** leído del juego (Forever cambia muchos respecto a vanilla).
- **Filtro por facción** de vendedores y misiones.
- **Opciones** en pestaña propia y en el menú del juego; **botón del minimapa**.
- **Icono en placas de nombre** de enemigos.
- **Ubicaciones clicables** con marcador en el mapa (mobs, vendedores, quien da la misión); detección de ciudades.
- **Drops mundiales** paginados de 20 en 20.
- **Ventana** con lista, buscador y detalle.
- **Tooltips** en mobs y objetos de receta; detección de profesiones y recetas conocidas.
- **Generador de datos** a partir de CMaNGOS Classic-DB.

## Licencia
Los datos derivan de CMaNGOS Classic-DB (GPL v3), QuestieDB (GPL v3) y AzerothCore (GPL). World of Warcraft y su contenido son propiedad de Blizzard Entertainment.
