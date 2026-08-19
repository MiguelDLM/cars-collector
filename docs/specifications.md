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
2. **Búsqueda web** (marketplaces de coleccionistas y listados de tienda) para
   lo que la wiki no cubre. Consulta: `"<nombre> Mattel Disney Pixar Cars die-cast"`.

### Regla de asignación estricta

Una foto se asigna automáticamente **solo si los tokens de identidad del nombre
del archivo son iguales a los del lanzamiento**. Cualquier token extra
significativo implica que la foto es de otro producto, y el registro se manda a
la cola de revisión.

Esto no es pedantería: la coincidencia laxa por subcadena es exactamente lo que
produjo los errores del catálogo anterior, donde
`color_changer_mcqueen.png` era una foto del Sheriff y `francesco.png` una de
McQueen. Un registro sin foto es mejor que uno con la foto equivocada.

Todo lo que viene de búsqueda web se marca `needsReview` sin excepción, porque
no hay convención de nombres que lo respalde.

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

## 5. Mantenimiento

El catálogo se reconstruye con una tubería de etapas en `tools/`, no con
scripts sueltos. Ver `tools/README.md`.
