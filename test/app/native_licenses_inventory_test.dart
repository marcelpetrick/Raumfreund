// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 Marcel Petrick <mail@marcelpetrick.it>

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:raumfreund/app/native_licenses.dart';

/// Name on the licence page for every shipped Apache-2.0 component, by the
/// start of its group and artifact. A new library needs an entry here and in
/// [androidLibraryPackages].
const List<(String group, String artifact, String name)> _names = [
  ('androidx.', '', 'AndroidX'),
  ('org.jetbrains.kotlin', 'kotlin-stdlib', 'Kotlin Standard Library'),
  ('org.jetbrains.kotlinx', 'kotlinx-coroutines-', 'kotlinx.coroutines'),
  ('org.jetbrains.kotlinx', 'kotlinx-serialization-', 'kotlinx.serialization'),
  ('com.squareup.okio', 'okio', 'Okio'),
  ('org.jetbrains', 'annotations', 'JetBrains Java Annotations'),
  ('com.google.guava', 'listenablefuture', 'Guava ListenableFuture'),
  ('com.getkeepsafe.relinker', 'relinker', 'ReLinker'),
  ('org.jspecify', 'jspecify', 'JSpecify'),
];

/// Dart packages that compile Apache-2.0 code of others into the APK.
const Map<String, String> _nativeCodeOf = {
  'jni': 'Android Open Source Project JNI header',
};

const String _androidHeading = '### Android and Gradle libraries (main, ships)';
const String _dartHeading = '### Dart packages (main, ships)';

/// Cells of the table rows below [heading] whose cell number [licenseCell]
/// names Apache-2.0.
Iterable<List<String>> _apacheRows(
  String inventory,
  String heading, {
  required int licenseCell,
}) {
  final lines = inventory.split('\n');
  final start = lines.indexOf(heading);
  if (start < 0) throw StateError('no section "$heading"');
  return lines
      .skip(start + 1)
      .takeWhile((line) => !line.startsWith('#'))
      .where((line) => line.startsWith('| `'))
      .map(
        (line) => [
          for (final cell in line.split('|').skip(1))
            cell.trim().replaceAll('`', ''),
        ],
      )
      .where((cells) => cells[licenseCell].contains('Apache-2.0'));
}

String? _nameOf(String group, String artifact) {
  for (final (knownGroup, knownArtifact, name) in _names) {
    final sameGroup = knownGroup.endsWith('.')
        ? group.startsWith(knownGroup)
        : group == knownGroup;
    if (sameGroup && artifact.startsWith(knownArtifact)) return name;
  }
  return null;
}

/// Every difference between [inventory] and the [listed] display names.
List<String> _differences(String inventory, List<String> listed) {
  final android = _apacheRows(inventory, _androidHeading, licenseCell: 3);
  final dart = _apacheRows(inventory, _dartHeading, licenseCell: 2);
  final shipped = <String>{};
  final problems = <String>[];
  void ship(String component, String? name) {
    if (name == null || !listed.contains(name)) {
      problems.add('$component has no name on the licence page');
    } else {
      shipped.add(name);
    }
  }

  for (final [group, artifact, ...] in android) {
    ship('$group:$artifact', _nameOf(group, artifact));
  }
  for (final [package, ...] in dart) {
    // Pure Dart packages are in Flutter's own NOTICES.
    if (_nativeCodeOf[package] case final name?) ship(package, name);
  }
  return [
    ...problems,
    for (final name in listed)
      if (!shipped.contains(name)) '$name is in no table of shipped libraries',
  ];
}

void main() {
  final inventory = File('docs/third-party-licenses.md').readAsStringSync();

  test('the licence page names exactly the shipped Apache-2.0 libraries', () {
    expect(_differences(inventory, androidLibraryPackages), isEmpty);
  });

  test('a new library without a name is reported', () {
    const row = '| `org.jspecify` | `jspecify` |';
    for (final (component, group, artifact) in [
      ('com.example:new', 'com.example', 'new'),
      (
        'org.jetbrains.kotlinx:kotlinx-datetime',
        'org.jetbrains.kotlinx',
        'kotlinx-datetime',
      ),
    ]) {
      final changed = inventory.replaceFirst(
        row,
        '| `$group` | `$artifact` | 1.0 | Apache-2.0 | Maven Central |\n$row',
      );
      expect(_differences(changed, androidLibraryPackages), [
        '$component has no name on the licence page',
      ]);
    }
  });

  test('a known library missing from the list is reported', () {
    final listed = [...androidLibraryPackages]..remove('JSpecify');
    expect(_differences(inventory, listed), [
      'org.jspecify:jspecify has no name on the licence page',
    ]);
  });

  test('a listed name without a table row is reported', () {
    String without(String start) => inventory
        .split('\n')
        .where((line) => !line.startsWith(start))
        .join('\n');
    expect(
      _differences(without('| `com.squareup.okio`'), androidLibraryPackages),
      ['Okio is in no table of shipped libraries'],
    );
    const header = 'Android Open Source Project JNI header';
    expect(_differences(without('| `jni` |'), androidLibraryPackages), [
      '$header is in no table of shipped libraries',
    ]);
    expect(
      _differences(inventory, [...androidLibraryPackages, 'Old library']),
      ['Old library is in no table of shipped libraries'],
    );
  });
}
