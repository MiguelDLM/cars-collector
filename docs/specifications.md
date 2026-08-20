# Especificaciones

> **Versión**: 4.0

## 1. Fotografías: el juguete, no la caricatura

**Regla:** cada imagen debe mostrar el **die-cast físico de Mattel**. Los
renders CGI de las películas no son aceptables.

La versión anterior falló justamente aquí: 4,086 de 4,157 registros tenían
`imageSource: "wiki-render"` — arte de las películas — porque la especificación
anterior listaba `wiki-render` como una fuente válida y apuntaba a
`pixarcars.fandom.com`, que es la wiki de **personajes**, no de juguetes.

### Fuentes, en orden de preferencia

1. **`dpcarswiki.com`** — la wiki de die-casts. Aloja ~2,900 fotografías de las
   piezas físicas, nombradas por personaje + variante + fábrica
   (`Dinoco_Lightning_McQueen_diecast_main.png`). Es la fuente primaria.
2. **Búsqueda web**, pero **desactivada por defecto**. Ver abajo.

### La línea es parte de la identidad

Un Mini Racer es un juguete **físicamente distinto** del 1:55 del mismo
personaje; un Glow Racer va moldeado en plástico translúcido y un Color Changer
lleva otra pintura. Por eso una foto solo sirve para un lanzamiento si **ambos
coinciden en la línea**.

La primera versión del matcher no lo hacía: al no encontrar foto para el nombre
completo caía al nombre pelado del personaje, y así 111 fotos terminaron
compartidas entre líneas, afectando a 977 lanzamientos (36%). Rayo McQueen usaba
la misma imagen para Mainline, Mini, Glow y Color Changers.

Ahora el nombre del archivo y el del lanzamiento se comparan en dos partes
separadas — **identidad** (quién es) y **línea** (de qué serie) — y las dos
tienen que coincidir. Si no hay foto de la línea correcta, el lanzamiento se
queda sin foto y pasa a la búsqueda web con la línea incluida en la consulta;
nunca hereda la del 1:55.

Esto obligó a ampliar el pool: muchas fotos por línea no llevan "die-cast" en el
nombre (`Cars_3_McQueen_Mini_Racer.png`, `Glow_Racer_Ramone_Diecast.png`,
`Color_Changers_Jackson_Storm.jpg`), así que el filtro las admite por el nombre
de la línea además de por "die-cast".

### Regla de asignación estricta

Una foto se asigna automáticamente **solo si los tokens de identidad del nombre
del archivo son iguales a los del lanzamiento**. Cualquier token extra
significativo implica que la foto es de otro producto, y el registro se manda a
la cola de revisión.

Esto no es pedantería: la coincidencia laxa por subcadena es exactamente lo que
produjo los errores del catálogo anterior, donde
`color_changer_mcqueen.png` era una foto del Sheriff y `francesco.png` una de
McQueen. Un registro sin foto es mejor que uno con la foto equivocada.

### La búsqueda web es opt-in

La búsqueda de imágenes para estos productos devuelve **listados de tienda**, y
un listado de tienda fotografía el **empaque**. Una auditoría visual de los 133
resultados encontró que la gran mayoría eran blísters, multipacks, playsets o
transportadores en vez del juguete suelto, y varios mostraban otro producto
distinto (un "Race & Rescue Doc Hudson" resultó ser un multipack con otros
autos; un "Race & Rescue Jackson Storm", un mainline encartonado).

Por eso esas fotos ya **no llegan a la app**. Se descargan a `tools/review/`,
fuera del bundle, y solo se copian a `assets/photos/` las que alguien apruebe a
mano en `tools/verified_web_photos.txt` tras verlas en
`tools/review_photos.html`.

Cuesta cobertura — de 98.1% a 91.3% — y es el precio correcto: un lanzamiento
sin foto es honesto, uno con la foto de otro producto no.

### La salida de emergencia: la foto del usuario

Las dos reglas anteriores dejan huecos a propósito, y aun con la regla estricta
una foto puede acabar en la tarjeta equivocada. La app deja al coleccionista
reemplazar cualquier foto desde la galería, la cámara o una búsqueda en
internet.

Es la misma búsqueda de `fetch_web_photos.py` — mismo endpoint, mismo orden que
antepone tiendas y coleccionistas y hunde los wikis de fans — pero **quién
decide es distinto**. El script tenía que adivinar, por eso queda detrás de una
hoja de revisión; aquí el coleccionista está mirando los resultados con el
juguete en la mano, así que el orden solo tiene que subir los candidatos
plausibles y él elige.

Las fotos del usuario:

- **Siempre ganan** sobre la del catálogo. La única razón para poner una es que
  la del catálogo estuviera mal o faltara.
- **Nunca entran al bundle.** Viven en `<documentos>/user_photos/`, así que
  reconstruir el catálogo no las toca y publicar la app no las distribuye.
- **Se pueden deshacer**: quitar la del usuario devuelve la del catálogo.

Esto no relaja la regla estricta de la tubería, la complementa: la tubería
sigue prefiriendo no poner foto antes que poner una equivocada, y el
coleccionista rellena el hueco cuando puede verificarlo él mismo.

### Y vuelven al catálogo

Una foto verificada contra el objeto real es mejor evidencia que cualquier
emparejamiento por nombre, así que no se queda en un solo dispositivo:
`Perfil → Exportar e importar → Aportación al catálogo` la empaqueta y
`tools/import_contribution.py` la devuelve a la tubería, donde gana tanto a la
foto de la wiki como a la de búsqueda web.

Esto convierte la app en la superficie de edición del catálogo, que es donde
tiene sentido que esté: es el único sitio donde alguien está mirando la tarjeta
y el juguete a la vez.

## 2. Prioridad móvil

La app móvil manda; la página web se genera a partir del mismo catálogo y con el
mismo lenguaje visual.

- Navegación inferior de 4 destinos, dentro del alcance del pulgar.
- Los filtros viven en una hoja inferior, no en una fila permanente: en un
  teléfono cada fila de interfaz cuesta una fila de autos.
- Cuadrícula virtualizada; las fotos se decodifican al tamaño de la celda
  (`cacheWidth`) y no a resolución completa.
- La búsqueda usa un `searchKey` en minúsculas precalculado al cargar, con
  rebote de 180 ms.
- Las entradas de texto usan 16 px para que iOS no haga zoom al enfocarlas.

## 3. Niveles de coleccionista

El catálogo completo son 3,473 lanzamientos y solo Rayo McQueen ocupa 351. Eso
es lo que quiere un completista y lo que satura a todos los demás, así que el
nivel decide cuántas tarjetas se ven — **sin ocultar nada**: lo que un nivel
agrupa sigue listado dentro de la ficha, y cada versión se puede marcar por
separado.

| Nivel | Tarjetas | Agrupa por |
|---|---:|---|
| Principiante | 625 | personaje |
| Entusiasta | 1,373 | personaje + decoración + línea |
| Pro | 3,473 | nada |

Se elige al primer arranque y se cambia en **Perfil**.

### Cómo se deriva el personaje

El vocabulario sale de los propios datos, no de una lista escrita a mano: un
nombre que aparece sin decoración en algún lugar del catálogo es candidato, y un
candidato que contiene a otro más corto es una forma decorada de él.

La regla que lo hace funcionar es que **el núcleo debe terminar el nombre**,
porque estos nombres decoran por la izquierda:

- `Race & Rescue Red` → **Red** ✅
- `Racing Red Sally` → **Sally** ✅ (no Red, aunque "Red" sea más corto)
- `Frank the Combine Harvester` → **Frank** ✅ (descriptor con "the")
- `Frank Pinkerton` → **Frank Pinkerton** ✅ (apellido, personaje distinto)

Esa distinción no es pedantería: los datos tienen *Becky* y *Jesse* **Wheelin**,
*Petey* y *Tubbs* **Pacer**, *Tolga* y *Vladimir* **Trunkov**. Una regla de
"mismo último token" los fusionaría en un solo personaje cada par.

Las únicas excepciones escritas a mano son un alias (`McQueen` → `Lightning
McQueen`, 3 lanzamientos) y los sufijos que califican en vez de nombrar
(`with…`, `aka…`, `the …`).

## 4. Decodificador de bolsas sorpresa

Los Mini Racers vienen en bolsas opacas; el sello troquelado en la orilla
(`U45A/12`) es la única forma de saber qué trae antes de abrirla. La pantalla
abre el teclado al entrar, porque se usa de pie en el pasillo de una tienda.

## 5. Duplicados

El scrape original registró muchos productos **dos veces**, con ids y nombres
distintos: `mini_2022_15` / `mcqueen_mini_cave`, "Cave Lightning McQueen" /
"Lightning McQueen (Cave Lightning McQueen)". La primera pasada de limpieza
compara nombres exactos y no los ve.

Lo que sí los identifica es el **código de Mattel**: mismo personaje, mismo año,
misma línea y mismo SKU es un solo producto. Eso quita 739 registros.

### Los dos guardias

**1. El código debe tener forma de SKU real.** Hay dos familias en uso:
`DXV29`, `HHD30`, `GCB96-JA11` y la antigua `V2803`, `L4152`, `Y0515`. Códigos
como `CC` o los inventados `HMD-MCQUEEN` no cuentan — si contaran, `CC`
fusionaría cuatro McQueens de Color Changers genuinamente distintos.

**2. Los nombres deben anidarse.** Un código de paquete puede cubrir varias
figuras: **Uncle Topolino's Band** trae banjo, tuba, tambor y acordeón bajo
`Y0515`. Esos nombres no se contienen entre sí, así que sobreviven como cuatro
registros. La etiqueta de línea (`(Mainline 1:55)`) se ignora en la comparación,
porque la línea ya está en la llave: sin eso, "Lightning McQueen (Mainline
1:55)" parecería distinto de "Lightning McQueen (Classic Rust-eze #95)" bajo un
mismo SKU.

Lo que **no** se fusiona son productos con SKUs distintos aunque los nombres se
aniden: `DJ` [P7058] y `DJ with Metallic Finish` [R6514] son dos juguetes.

### Productos inventados

Los scripts `_auto` no solo rellenaron códigos: generaron un **producto
cartesiano** de personaje × sub-línea y le inventaron los datos. Para cada
personaje emitieron un `(Color Changers Shift)`, un `(Glow Racers Neon)` y un
`(Lights & Sounds LED)`, todos fechados 2023 y sin código.

**Mattel no tiene una línea "Lights & Sounds" de die-cast 1:55.** De los 21
registros, 17 no traían código y los 4 restantes eran `HDX25-LGT`..`HDX28-LGT`
con sellos `LGT01`..`LGT04` — una secuencia perfecta que ningún surtido real
produce. La wiki de die-casts no devuelve nada para ninguno de esos códigos.

Se eliminan **52 registros** con esa procedencia. Los 210 que quedan sin código
vienen todos del scrape de la wiki y **todos tienen al menos una imagen ahí**:
son productos reales cuyo SKU el scraper no capturó.

### Una línea, un nombre

`Rayo McQueen Neón (Glow Racers Brilla en Oscuridad)` apilaba el nombre inglés
de la línea, su traducción y la palabra de mercadotecnia para lo mismo, así que
una sola línea se leía como tres. El campo de colección ya dice a qué línea
pertenece un lanzamiento, así que el nombre solo conserva lo que lo distingue
de sus hermanos: `Rayo McQueen (#95)`.

### Códigos inventados

Los scrapers `_auto` rellenaron el SKU faltante pegando el nombre del personaje
a un prefijo (`HMD-MCQUEEN`, `CKD-CRUZ-PKG`). Un código real de Mattel nunca
deletrea quién es el auto. Donde existe el hermano con SKU real, el inventado se
borra; donde no, el registro se conserva y solo se limpia el código — mostrar un
SKU falso es peor que no mostrar ninguno.

## 6. Mantenimiento

El catálogo se reconstruye con una tubería de etapas en `tools/`, no con
scripts sueltos. Ver `tools/README.md`.
