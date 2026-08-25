#!/usr/bin/env python3
"""Decide what a release is, and what to call it.

Two questions, because they have different answers:

  * **What changed?** A push that only carries a rebuilt catalog and a few
    corrected photographs is not the same event as one that changes the app.
    The first ships the same program with better data; the second ships a
    different program.

  * **What version is that?** The build number always advances -- Android
    refuses an update whose `versionCode` did not -- but the version *name*
    only advances when the app itself did. Bumping 1.0.0 to 1.0.1 because
    somebody fixed a car's release year would make the version meaningless as
    a description of the app.

So: data-only changes move `1.2.3+7` to `1.2.3+8`. App changes move it to
`1.2.4+8`, or further when the commits ask for it.

Both commands read plain files rather than shelling out to git, so the
decision is a pure function of its inputs and can be tested without a
repository. The workflow does the git part.

    python3 tools/release_version.py classify --changes changed.txt
    python3 tools/release_version.py bump --kind data --write
"""
import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Paths that change the program. A release built from these is a different
# app, so its version name moves.
APP_PREFIXES = (
    'lib/',
    'android/',
    'ios/',
    'web/',
    'linux/',
    'macos/',
    'windows/',
    'assets/ico.png',
    'analysis_options.yaml',
)

# Paths that change what the app knows, not what it does: the catalog, the
# photographs, and the pipeline that produces both.
DATA_PREFIXES = (
    'assets/data/',
    'assets/photos/',
    'tools/',
)

# Paths that are not shipped at all. A docs typo should not cut a release.
IGNORED_PREFIXES = (
    'docs/',
    'test/',
    '.github/',
    '.vscode/',
    'tools/release_version.py',
    'tools/test_',
)
IGNORED_EXACT = {
    'README.md',
    '.gitignore',
    '.metadata',
}

VERSION_RE = re.compile(r'^(?P<pre>version:\s*)(?P<name>\d+\.\d+\.\d+)\+(?P<build>\d+)\s*$')


def classify(changed_paths, pubspec_diff=''):
    """Returns 'app', 'data' or 'none' for a set of changed paths.

    `pubspec.yaml` needs the diff, not just the filename: this tool rewrites
    the version line in it on every release, so the previous release's own
    commit is inside the range being classified. Treating any pubspec change
    as an app change would make every release look like an app release, one
    after the other, forever.
    """
    kind = 'none'
    for raw in changed_paths:
        path = raw.strip()
        if not path:
            continue
        if path == 'pubspec.yaml':
            found = 'app' if _pubspec_is_substantive(pubspec_diff) else 'none'
        elif path == 'pubspec.lock':
            # Only ever changes with a dependency change, which is an app
            # change; but it is also rewritten by `pub get` in CI, so it only
            # counts when something else already made this an app release.
            found = 'none'
        elif path.startswith(IGNORED_PREFIXES) or path in IGNORED_EXACT:
            found = 'none'
        elif path.startswith(APP_PREFIXES):
            found = 'app'
        elif path.startswith(DATA_PREFIXES):
            found = 'data'
        else:
            # An unrecognised path is treated as an app change on purpose:
            # the failure mode is a needless version bump, which is noise,
            # rather than shipping a changed app under an unchanged version.
            found = 'app'
        if found == 'app':
            return 'app'
        if found == 'data':
            kind = 'data'
    return kind


def _pubspec_is_substantive(diff):
    """True when a pubspec diff changes anything other than the version line."""
    for line in diff.splitlines():
        if not line.startswith(('+', '-')) or line.startswith(('+++', '---')):
            continue
        body = line[1:].strip()
        if not body:
            continue
        if body.startswith('version:'):
            continue
        return True
    return False


def level_from_messages(messages):
    """Reads an explicit bump level out of the commit messages.

    `[major]` and `[minor]` in a commit subject are the escape hatch for the
    cases the path rules cannot see -- a rewrite that happens to touch only
    `lib/`, or a release worth announcing.
    """
    text = messages.lower()
    if '[major]' in text:
        return 'major'
    if '[minor]' in text:
        return 'minor'
    if '[patch]' in text:
        return 'patch'
    return None


def read_version(pubspec):
    for line in pubspec.read_text().splitlines():
        m = VERSION_RE.match(line)
        if m:
            return m.group('name'), int(m.group('build'))
    raise SystemExit(f'{pubspec}: no "version: X.Y.Z+B" line found')


def next_version(name, build, kind, level):
    """The version a release of `kind` should carry.

    The build number always advances, including for an app release: Android
    compares `versionCode` and nothing else when deciding whether an APK is an
    update, so a version name alone would install as a downgrade.
    """
    major, minor, patch = (int(p) for p in name.split('.'))
    if level == 'major':
        major, minor, patch = major + 1, 0, 0
    elif level == 'minor':
        minor, patch = minor + 1, 0
    elif level == 'patch':
        patch += 1
    elif level == 'build':
        pass
    elif level == 'auto':
        if kind == 'app':
            patch += 1
    else:
        raise SystemExit(f'unknown level: {level}')
    return f'{major}.{minor}.{patch}', build + 1


def write_version(pubspec, name, build):
    lines = pubspec.read_text().splitlines(keepends=True)
    for i, line in enumerate(lines):
        if VERSION_RE.match(line):
            lines[i] = f'version: {name}+{build}\n'
            pubspec.write_text(''.join(lines))
            return
    raise SystemExit(f'{pubspec}: no version line to write')


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='command', required=True)

    c = sub.add_parser('classify', help='app | data | none')
    c.add_argument('--changes', required=True,
                   help='file with one changed path per line')
    c.add_argument('--pubspec-diff', default=None,
                   help='file with `git diff -U0 -- pubspec.yaml`')

    b = sub.add_parser('bump', help='print, and optionally write, the next version')
    b.add_argument('--pubspec', default=str(ROOT / 'pubspec.yaml'))
    b.add_argument('--kind', required=True, choices=['app', 'data', 'none'])
    b.add_argument('--level', default='auto',
                   choices=['auto', 'build', 'patch', 'minor', 'major'])
    b.add_argument('--messages', default=None,
                   help='file with the commit messages in the release range')
    b.add_argument('--write', action='store_true')

    args = parser.parse_args(argv)

    if args.command == 'classify':
        paths = Path(args.changes).read_text().splitlines()
        diff = ''
        if args.pubspec_diff and Path(args.pubspec_diff).exists():
            diff = Path(args.pubspec_diff).read_text()
        print(classify(paths, diff))
        return 0

    pubspec = Path(args.pubspec)
    name, build = read_version(pubspec)
    level = args.level
    if level == 'auto' and args.messages and Path(args.messages).exists():
        # An explicit request in a commit outranks the path rules, but only
        # upwards -- it can promote a data release to a minor one, never
        # demote an app change to a silent build bump.
        asked = level_from_messages(Path(args.messages).read_text())
        if asked:
            level = asked
    new_name, new_build = next_version(name, build, args.kind, level)
    if args.write:
        write_version(pubspec, new_name, new_build)
    print(f'{new_name}+{new_build}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
