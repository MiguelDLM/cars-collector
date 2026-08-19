#!/usr/bin/env python3
"""Stage 4a: derive the grouping keys the three collector levels browse by.

The catalog holds every distinct release, which is what a completist wants and
what overwhelms everyone else: Lightning McQueen alone spans ~200 records. Each
release therefore gets two extra keys so the app can collapse the list:

  * `character` -- who the car is, ignoring deco, line and year.
    Beginner level shows one card per character.
  * `variant`   -- a distinct product: character + deco + collection line, but
    ignoring the year and packaging re-releases of the same toy.
    Enthusiast level shows one card per variant.

Pro level does no grouping at all.

The character vocabulary is derived from the data rather than hand-listed: a
name that appears undecorated somewhere in the catalog is a candidate, and a
candidate that properly contains a shorter candidate is a decorated form of it
("Race & Rescue Lightning McQueen" -> "Lightning McQueen"). Folding to the
SHORTEST contained core is what makes the decorated forms collapse; folding to
the longest just makes every decoration its own character.
"""
import json, re, collections
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def strip_parens(name):
    """Remove parenthetical qualifiers, including nested ones."""
    prev = None
    while prev != name:
        prev = name
        name = re.sub(r'\s*\([^()]*\)', '', name)
    return re.sub(r'[\s(),]+$', '', name).strip()


def norm(s):
    return re.sub(r'\s+', ' ', re.sub(r'[^a-z0-9 ]', ' ', s.lower())).strip()


def contains_words(haystack, needle):
    return re.search(r'\b' + re.escape(needle) + r'\b', haystack) is not None


def build_character_vocab(names):
    """Undecorated names, reduced to the shortest core each one contains."""
    bare = {strip_parens(n) for n in names}
    # Two-character names are real characters here (CB, DJ, T.J.), so the floor
    # has to admit them; anything shorter is noise.
    bare = {b for b in bare if len(norm(b).replace(' ', '')) >= 2}
    normed = {b: norm(b) for b in bare}

    # A candidate that properly contains a shorter candidate is a decorated
    # form of it. Resolve to the shortest core, transitively.
    parent = {}
    # Sort by length, then by the normalised and raw forms. The extra keys are
    # what make the result reproducible: `bare` is a set, and two spellings of
    # one name normalise to the same length ("GoGo Logano"/"Gogo Logano",
    # "Ryan 'Inside' Laney"/'Ryan "Inside" Laney'). Sorting on length alone
    # left that tie to set iteration order, which Python randomises per
    # process -- so rebuilding the catalog changed two labels at random and
    # showed a diff in a versioned asset for no reason.
    by_len = sorted(bare, key=lambda b: (len(normed[b]), normed[b], b))
    for b in bare:
        nb = normed[b]
        for other in by_len:
            no = normed[other]
            if len(no) < len(nb) and contains_words(nb, no):
                parent[b] = other
                break

    def resolve(b, seen=None):
        seen = seen or set()
        while b in parent and b not in seen:
            seen.add(b)
            b = parent[b]
        return b

    return {b: resolve(b) for b in bare}


def derive(releases):
    """Return (character_by_id, variant_by_id, ordered_character_names).

    `releases` are stage-1 records: dicts with `id`, `nameEn`, `collectionType`.
    """
    names = [r['nameEn'] for r in releases]
    vocab = build_character_vocab(names)
    # Same total ordering as build_character_vocab, and for the same reason:
    # the first core whose normalised form matches wins, so a tie left to set
    # iteration order picks a different spelling on each run.
    cores = sorted(set(vocab.values()), key=lambda c: (len(norm(c)), norm(c), c))
    core_normed = [(norm(c), c) for c in cores]

    # Trailing accessory and disguise phrases qualify the car, they do not name
    # a different one: "Lightning McQueen with Racing Wheels" is still McQueen,
    # and "Cruz Ramirez as Frances Beltline" is still Cruz.
    TAIL = re.compile(r'\s+\b(with|as|w/)\b.*$', re.I)
    # An alias marker and everything after it: "Strip Weathers aka The King".
    ALIAS = re.compile(r'\s+\baka\b.*$', re.I)
    # A trailing descriptor rather than a surname: "Frank the Combine
    # Harvester", "Ivy the Monster Truck". The leading "the" is what separates
    # this from "Frank Pinkerton", where the extra word is a different
    # character's surname and must NOT be stripped.
    DESCRIPTOR = re.compile(r'\s+\bthe\b\s+\S.*$', re.I)

    # Three releases drop the given name ("Dirt Track McQueen"). Restoring it
    # lets them reach the "lightning mcqueen" core instead of each becoming its
    # own character. This is deliberately a short, checked list rather than a
    # general "same last word" rule: the data has Becky vs Jesse Wheelin, Petey
    # vs Tubbs Pacer and Tolga vs Vladimir Trunkov, which such a rule would
    # wrongly merge into one character each.
    SHORTHAND = [(re.compile(r'\bmcqueen\b'), 'lightning mcqueen', 'lightning')]

    def expand_shorthand(n):
        for pattern, full, guard in SHORTHAND:
            if guard not in n and pattern.search(n):
                n = pattern.sub(full, n, count=1)
        return n

    def character_of(name):
        base = strip_parens(name)
        base = ALIAS.sub('', TAIL.sub('', base))
        base = DESCRIPTOR.sub('', base)
        n = expand_shorthand(norm(base))
        if not n:
            return strip_parens(name) or name
        # These names decorate from the LEFT ("Race & Rescue Red", "Artist
        # Ramone", "Racing Red Sally"), so a core only identifies the character
        # when it runs to the end of the name. Requiring that is what keeps
        # "Frank Pinkerton" and "Frank Clutchenson" out of Frank's group: there
        # the shared word is a given name followed by a different surname, which
        # makes them different characters, not decorated Franks.
        # Among cores ending at the tail, the longest wins, so "Lightning
        # McQueen" beats the bare "McQueen" inside it.
        best = None
        for cn, orig in core_normed:
            if not n.endswith(cn):
                continue
            if len(n) > len(cn) and not n[len(n) - len(cn) - 1].isspace():
                continue  # not a whole-word boundary
            if best is None or len(cn) > best[0]:
                best = (len(cn), orig)
        return best[1] if best else strip_parens(name)

    # Year tokens and packaging-run wording separate Pro records, not variants.
    YEAR = re.compile(r'\b(19|20)\d{2}\b')
    NOISE = re.compile(
        r'\b(mainline|series|batch|lote|singles|edition|edicion|'
        r'[a-z]\d{1,2}[a-z]?/\d{1,3})\b')

    def variant_of(name, ctype):
        v = norm(name)
        v = YEAR.sub(' ', v)
        v = NOISE.sub(' ', v)
        v = re.sub(r'\s+', ' ', v).strip()
        return f'{v}|{ctype}'

    chars, variants = {}, {}
    for r in releases:
        chars[r['id']] = character_of(r['nameEn'])
        variants[r['id']] = variant_of(r['nameEn'], r.get('collectionType', ''))

    ordered = sorted(set(chars.values()))
    return chars, variants, ordered


def main():
    releases = json.loads((ROOT / 'tools' / 'stage1_clean.json').read_text())
    chars, variants, ordered = derive(releases)

    print(f'releases (nivel Pro)           : {len(releases)}')
    print(f'variantes (nivel Entusiasta)   : {len(set(variants.values()))}')
    print(f'personajes (nivel Principiante): {len(ordered)}')

    counts = collections.Counter(chars.values())
    sizes = collections.Counter(counts.values())
    print(f'\npersonajes con un solo release: {sizes[1]}')
    for c, n in counts.most_common(8):
        print(f'  {n:4d}  {c}')


if __name__ == '__main__':
    main()
