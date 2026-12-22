import 'dart:convert';

import 'package:dio/dio.dart';

import '../models/bloat_entry.dart';

const String defaultUadNgUrl =
    'https://raw.githubusercontent.com/Universal-Debloater-Alliance/universal-android-debloater-next-generation/main/resources/assets/uad_lists.json';

final List<String> _uncertaintyPhrases = [
  'not sure',
  'not exactly sure',
  "doesn't seem to",
  '????',
];

SafetyLevel _mapRemoval(String? removal) {
  return switch (removal?.toLowerCase()) {
    'recommended' => SafetyLevel.recommended,
    'advanced' => SafetyLevel.safe,
    'expert' => SafetyLevel.caution,
    'unsafe' => SafetyLevel.unsafe,
    _ => SafetyLevel.caution,
  };
}

ConfidenceLevel _inferConfidence(String? removal, String description) {
  final lower = description.toLowerCase();
  if (_uncertaintyPhrases.any(lower.contains)) {
    return ConfidenceLevel.unverified;
  }
  return switch (removal?.toLowerCase()) {
    'recommended' || 'advanced' || 'expert' || 'unsafe' =>
      ConfidenceLevel.conditional,
    _ => ConfidenceLevel.unverified,
  };
}

String _prettyPackageLabel(String pkg) {
  final parts = pkg.split('.');
  final tail = parts.length >= 2 ? parts.last : pkg;
  if (tail.isEmpty) return pkg;
  if (tail == 'android' || tail == 'app' || tail == 'mobile') {
    final prev = parts.length >= 2 ? parts[parts.length - 2] : pkg;
    return prev.isEmpty ? pkg : prev[0].toUpperCase() + prev.substring(1);
  }
  return tail[0].toUpperCase() + tail.substring(1);
}

List<String> _stringList(dynamic value) {
  if (value is! List) return const [];
  return value.whereType<String>().where((s) => s.trim().isNotEmpty).toList(
        growable: false,
      );
}

/// Parses upstream UAD-ng `uad_lists.json` into [BloatCatalogEntry] items.
/// Preserves display names and FOSS alternatives from [bundledByPkg] when known.
List<BloatCatalogEntry> parseUadNgJson(
  String rawJson, {
  required String sourceVersion,
  Map<String, BloatCatalogEntry> bundledByPkg = const {},
}) {
  final decoded = jsonDecode(rawJson);
  if (decoded is! Map<String, dynamic> || decoded.isEmpty) {
    throw const FormatException('UAD-ng JSON must be a non-empty object.');
  }

  final entries = <BloatCatalogEntry>[];
  decoded.forEach((pkg, rawValue) {
    final trimmedPkg = pkg.trim();
    if (trimmedPkg.isEmpty || rawValue is! Map<String, dynamic>) return;

    final listName = (rawValue['list'] as String?)?.trim();
    final vendor =
        (listName == null || listName.isEmpty) ? 'UAD-ng' : listName;
    final removal = rawValue['removal'] as String?;
    final rawDesc = (rawValue['description'] as String?)?.trim() ?? '';
    final neededBy = _stringList(rawValue['neededBy']);
    final description = [
      rawDesc.isEmpty ? 'Listed in UAD-ng ($vendor).' : rawDesc,
      if (neededBy.isNotEmpty) 'Needed by: ${neededBy.join(', ')}',
    ].join('\n');

    final bundled = bundledByPkg[trimmedPkg];
    entries.add(
      BloatCatalogEntry(
        packageName: trimmedPkg,
        name: bundled?.name ?? _prettyPackageLabel(trimmedPkg),
        vendor: vendor,
        category: vendor,
        safety: _mapRemoval(removal),
        description: description,
        alternative: bundled?.alternative,
        source: 'uad-ng',
        sourceVersion: sourceVersion,
        confidence: _inferConfidence(removal, rawDesc),
        dependencies: _stringList(rawValue['dependencies']),
      ),
    );
  });

  if (entries.isEmpty) {
    throw const FormatException('UAD-ng JSON contained no valid entries.');
  }
  return entries;
}

class UadNgSyncResult {
  const UadNgSyncResult({
    required this.entries,
    required this.sourceVersion,
  });

  final List<BloatCatalogEntry> entries;
  final String sourceVersion;
}

/// Fetches the upstream UAD-ng package list over HTTPS.
class UadNgProvider {
  UadNgProvider({Dio? dio, this.url = defaultUadNgUrl})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 30),
                responseType: ResponseType.plain,
              ),
            );

  final Dio _dio;
  final String url;

  Future<UadNgSyncResult> fetchCatalog({
    Map<String, BloatCatalogEntry> bundledByPkg = const {},
  }) async {
    final response = await _dio.get<String>(url);
    final body = response.data;
    if (body == null || body.trim().isEmpty) {
      throw const FormatException('Empty response from UAD-ng.');
    }
    final now = DateTime.now().toUtc();
    final version =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final entries = parseUadNgJson(
      body,
      sourceVersion: version,
      bundledByPkg: bundledByPkg,
    );
    return UadNgSyncResult(entries: entries, sourceVersion: version);
  }
}
