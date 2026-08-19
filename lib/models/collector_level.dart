/// How much of the catalog the collector wants to see.
///
/// The full catalog holds every distinct release, which is what a completist
/// wants and what overwhelms everyone else -- Lightning McQueen alone spans 353
/// records. The level collapses the browse list without hiding anything: the
/// variants a level folds away are still listed inside the card's detail sheet.
enum CollectorLevel {
  /// One card per character. Ignores line, deco, year and packaging.
  beginner,

  /// One card per distinct product: character + deco + line, but the same toy
  /// re-released in another year or box counts once.
  enthusiast,

  /// Every release, including year and packaging differences.
  pro;

  static CollectorLevel fromName(String? name) => switch (name) {
        'beginner' => CollectorLevel.beginner,
        'enthusiast' => CollectorLevel.enthusiast,
        'pro' => CollectorLevel.pro,
        _ => CollectorLevel.beginner,
      };

  String titleFor(String lang) => switch (this) {
        CollectorLevel.beginner => lang == 'es' ? 'Principiante' : 'Beginner',
        CollectorLevel.enthusiast => lang == 'es' ? 'Entusiasta' : 'Enthusiast',
        CollectorLevel.pro => lang == 'es' ? 'Pro' : 'Pro',
      };

  String blurbFor(String lang) => switch (this) {
        CollectorLevel.beginner => lang == 'es'
            ? 'Un auto por personaje. No importa el año ni la línea.'
            : 'One car per character. Line and year do not matter.',
        CollectorLevel.enthusiast => lang == 'es'
            ? 'Cada versión distinta: color changers, glow, minis y decoraciones.'
            : 'Every distinct version: color changers, glow, minis and decos.',
        CollectorLevel.pro => lang == 'es'
            ? 'Todo, incluidas las variantes de año y de empaque.'
            : 'Everything, including year and packaging variants.',
      };

  /// What one card counts as at this level.
  ///
  /// The profile reports progress in the same unit the catalog browses in, so
  /// "312 de 625" is a claim about the list the collector is actually looking
  /// at. Reporting raw releases there instead made the number jump every time
  /// the level changed, against a total that had not moved.
  String unitFor(String lang, {bool plural = true}) => switch (this) {
        CollectorLevel.beginner => lang == 'es'
            ? (plural ? 'personajes' : 'personaje')
            : (plural ? 'characters' : 'character'),
        CollectorLevel.enthusiast => lang == 'es'
            ? (plural ? 'versiones' : 'versión')
            : (plural ? 'versions' : 'version'),
        CollectorLevel.pro => lang == 'es'
            ? (plural ? 'lanzamientos' : 'lanzamiento')
            : (plural ? 'releases' : 'release'),
      };

  /// What the level folds away, phrased as what stays visible on the card.
  String detailFor(String lang) => switch (this) {
        CollectorLevel.beginner => lang == 'es'
            ? 'Las variantes siguen ahí: ábrelas dentro de cada ficha.'
            : 'Variants are still there, inside each card.',
        CollectorLevel.enthusiast => lang == 'es'
            ? 'Los relanzamientos por año se agrupan en la ficha.'
            : 'Year re-releases are grouped inside the card.',
        CollectorLevel.pro => lang == 'es'
            ? 'Sin agrupar. Es la vista completista.'
            : 'No grouping. The completist view.',
      };
}
