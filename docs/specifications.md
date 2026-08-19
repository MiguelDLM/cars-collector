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

## 3. Decodificador de bolsas sorpresa

Los Mini Racers vienen en bolsas opacas; el sello troquelado en la orilla
(`U45A/12`) es la única forma de saber qué trae antes de abrirla. La pantalla
abre el teclado al entrar, porque se usa de pie en el pasillo de una tienda.

## 4. Mantenimiento

El catálogo se reconstruye con una tubería de etapas en `tools/`, no con
scripts sueltos. Ver `tools/README.md`.
