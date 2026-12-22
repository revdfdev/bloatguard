import 'dart:convert';
import 'dart:io';

import 'package:bloatguard/app/data/models/bloat_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('bloat_catalog.json has valid schema, unique package ids, and non-empty descriptions', () {
    final raw = File('assets/bloat_catalog.json').readAsStringSync();
    final decoded = jsonDecode(raw) as List<dynamic>;

    expect(decoded, isNotEmpty);

    final validSafety = SafetyLevel.values.map((e) => e.jsonValue).toSet();
    final validConfidence =
        ConfidenceLevel.values.map((e) => e.jsonValue).toSet();
    final seenPackages = <String>{};
    final duplicates = <String>[];

    for (var i = 0; i < decoded.length; i++) {
      final entry = decoded[i] as Map<String, dynamic>;
      final pkg = entry['package'] as String?;
      final name = entry['name'] as String?;
      final description = entry['description'] as String?;
      final safety = entry['safety'] as String?;
      final confidence = entry['confidence'] as String?;

      expect(pkg, isNotNull, reason: 'missing package at index $i');
      expect(pkg!.trim(), isNotEmpty, reason: 'empty package at index $i');
      if (!seenPackages.add(pkg)) {
        duplicates.add(pkg);
      }

      expect(name?.trim(), isNotEmpty, reason: 'empty name for $pkg');
      expect(
        description?.trim(),
        isNotEmpty,
        reason: 'empty description for $pkg',
      );
      expect(
        validSafety.contains(safety),
        isTrue,
        reason: 'invalid safety "$safety" for $pkg',
      );
      if (confidence != null) {
        expect(
          validConfidence.contains(confidence),
          isTrue,
          reason: 'invalid confidence "$confidence" for $pkg',
        );
      }
    }

    expect(duplicates, isEmpty, reason: 'duplicate package IDs: $duplicates');
  });

  test('BloatCatalogEntry defaults confidence to unverified when provenance is omitted', () {
    final entry = BloatCatalogEntry.fromJson(const {
      'package': 'com.example.legacy',
      'name': 'Legacy',
      'vendor': 'OEM',
      'category': 'System / OEM',
      'safety': 'recommended',
      'description': 'Legacy entry without provenance.',
    });

    expect(entry.confidence, ConfidenceLevel.unverified);
    expect(entry.source, isNull);
    expect(entry.sourceVersion, isNull);
    expect(entry.androidVersions, isEmpty);
    expect(entry.testedDevices, isEmpty);
    expect(entry.dependencies, isEmpty);
  });

  test('BloatCatalogEntry parses optional provenance fields', () {
    final entry = BloatCatalogEntry.fromJson(const {
      'package': 'com.example.verified',
      'name': 'Verified App',
      'vendor': 'AOSP',
      'category': 'AOSP',
      'safety': 'safe',
      'description': 'Verified entry.',
      'source': 'uad-ng',
      'sourceVersion': '2026-10-01',
      'confidence': 'verified',
      'androidVersions': ['14', '15'],
      'testedDevices': ['Pixel 8'],
      'dependencies': ['com.example.widget'],
    });

    expect(entry.confidence, ConfidenceLevel.verified);
    expect(entry.source, 'uad-ng');
    expect(entry.sourceVersion, '2026-10-01');
    expect(entry.androidVersions, ['14', '15']);
    expect(entry.testedDevices, ['Pixel 8']);
    expect(entry.dependencies, ['com.example.widget']);
  });
}
