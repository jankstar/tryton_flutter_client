#!/usr/bin/env python3
"""Writes the package list of COPYRIGHT (section 5) from pubspec.lock.

Development tool, not part of the app, standard library only. Version,
use (direct, dev, transitive) and source come from pubspec.lock, license
and copyright from the LICENSE file of each package in the pub cache
(found through .dart_tool/package_config.json). The packages of the
Flutter SDK are covered by section 4 of COPYRIGHT.

    flutter pub get
    python3 tool/update_copyright.py            # write COPYRIGHT
    python3 tool/update_copyright.py --check    # only compare, exit 1 if outdated

It stops when a package has an unknown license or no copyright line:
check the package then and add it to LICENSES (is it compatible with
GPL-3.0-or-later? also update the license summary in COPYRIGHT) or HOLDERS.
"""
import json
import os
import re
import sys
from urllib.parse import unquote, urljoin, urlparse

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
COPYRIGHT = os.path.join(ROOT, 'COPYRIGHT')
PACKAGE_CONFIG = os.path.join(ROOT, '.dart_tool', 'package_config.json')

# License → text that identifies it, all compatible with GPL-3.0-or-later.
LICENSES = (
    ('Apache-2.0', 'Apache License Version 2.0'),
    ('MPL-2.0', 'Mozilla Public License Version 2.0'),
    ('MIT', 'Permission is hereby granted, free of charge'),
    ('BSD-3-Clause', 'Neither the name'),
)

# Packages whose LICENSE file names no copyright holder (only the text of
# the license); the holders from the package's sources or pub.dev page.
HOLDERS = {
    'app_links': 'Copyright (c) llfbandit (https://github.com/llfbandit/app_links)',
    'app_links_linux': 'Copyright (c) llfbandit',
    'app_links_platform_interface': 'Copyright (c) llfbandit',
    'app_links_web': 'Copyright (c) llfbandit',
    'barcode': 'Copyright (c) David PHAM-VAN',
    'clock': 'Copyright the Dart project authors',
    'dbus': 'Copyright Canonical Ltd.',
    'diff_match_patch':
        'Copyright Google Inc. (Neil Fraser); Dart port by jheyne',
    'fake_async': 'Copyright the Dart project authors',
    'pdf': 'Copyright (c) David PHAM-VAN',
    'pdf_widget_wrapper': 'Copyright (c) David PHAM-VAN',
    'printing': 'Copyright (c) David PHAM-VAN',
    'quiver': 'Copyright Google Inc. (quiver-dart authors)',
}

USES = {
    'direct main': 'direct',
    'direct dev': 'direct, dev',
    'direct overridden': 'direct, overridden',
    'transitive': 'transitive',
}
HEADER = ('Package', 'Version', 'License', 'Use', 'Source', 'Copyright')


def locked_packages():
    "name → {dependency, source, url, version} of pubspec.lock"
    packages, name = {}, None
    with open(os.path.join(ROOT, 'pubspec.lock'), encoding='utf-8') as f:
        for line in f:
            if line.startswith('sdks:'):
                break
            match = re.match(r'^  (\w+):$', line)
            if match:
                name = match.group(1)
                packages[name] = {}
                continue
            match = re.match(
                r'^ +(dependency|source|url|version): "?([^"\n]*)"?$', line)
            if match and name:
                packages[name][match.group(1)] = match.group(2)
    return packages


def package_roots():
    "name → directory of the package"
    if not os.path.exists(PACKAGE_CONFIG):
        sys.exit('no .dart_tool/package_config.json: run "flutter pub get"')
    with open(PACKAGE_CONFIG, encoding='utf-8') as f:
        config = json.load(f)
    base = 'file://' + PACKAGE_CONFIG
    return {
        p['name']: unquote(urlparse(urljoin(base, p['rootUri'])).path)
        for p in config['packages']}


def license_text(name, version, directory):
    # the pub cache names the directory <package>-<version>
    if os.path.basename(directory.rstrip('/')) != f'{name}-{version}':
        sys.exit(f'{name}: {directory} is not version {version}, '
            'run "flutter pub get"')
    for file in ('LICENSE', 'LICENSE.md', 'LICENSE.txt', 'COPYING'):
        path = os.path.join(directory, file)
        if os.path.exists(path):
            with open(path, encoding='utf-8', errors='replace') as f:
                return f.read()
    sys.exit(f'{name}: no LICENSE file in {directory}')


def license_name(name, text):
    flat = re.sub(r'[\s,]+', ' ', text).lower()
    for license_, mark in LICENSES:
        if re.sub(r'[\s,]+', ' ', mark).lower() in flat:
            return license_
    sys.exit(f'{name}: unknown license, see LICENSES')


def holders(name, text):
    lines = []
    for line in text.splitlines():
        line = line.strip()
        if not re.match(r'copyright\b.*(\d{4}|\(c\)|©)', line, re.IGNORECASE):
            continue
        line = re.sub(r'\s*All rights reserved\.?$', '', line,
                      flags=re.IGNORECASE)
        if '[yyyy]' not in line and line not in lines:
            lines.append(line)
    if lines:
        return ' ; '.join(lines)
    if name not in HOLDERS:
        sys.exit(f'{name}: no copyright line in its LICENSE, see HOLDERS')
    return HOLDERS[name]


def source(package):
    if package['source'] == 'hosted':
        return urlparse(package['url']).netloc
    return package.get('url') or package['source']


def table():
    roots, rows = package_roots(), [HEADER]
    for name, package in sorted(locked_packages().items()):
        if package['source'] == 'sdk':
            continue
        if name not in roots:
            sys.exit(f'{name}: not in package_config.json, '
                'run "flutter pub get"')
        text = license_text(name, package['version'], roots[name])
        rows.append((
            name, package['version'], license_name(name, text),
            USES[package['dependency']], source(package),
            holders(name, text)))
    widths = [max(len(row[i]) for row in rows) for i in range(len(HEADER))]
    widths[-1] = 40  # the last column is not padded
    rows.insert(1, tuple('-' * w for w in widths))
    return [
        ' '.join(cell.ljust(w) for cell, w in zip(row, widths)).rstrip()
        for row in rows]


def main(check):
    with open(COPYRIGHT, encoding='utf-8') as f:
        old = f.read()
    lines = table()
    new, count = re.subn(
        r'^Package +Version .*?\n(?=\nLicense summary:)',
        lambda _: '\n'.join(lines) + '\n', old,
        flags=re.MULTILINE | re.DOTALL)
    if count != 1:
        sys.exit('COPYRIGHT: package list not found')
    packages = f'{len(lines) - 2} packages'
    if new == old:
        print(f'COPYRIGHT is up to date ({packages})')
    elif check:
        sys.exit('COPYRIGHT is outdated: run tool/update_copyright.py')
    else:
        with open(COPYRIGHT, 'w', encoding='utf-8') as f:
            f.write(new)
        print(f'COPYRIGHT written ({packages})')


if __name__ == '__main__':
    main('--check' in sys.argv[1:])
