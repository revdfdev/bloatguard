enum SafetyLevel {
  recommended('recommended', 'safety_recommended'),
  safe('safe', 'safety_safe'),
  caution('caution', 'safety_caution'),
  unsafe('unsafe', 'safety_unsafe');

  const SafetyLevel(this.jsonValue, this.translationKey);

  final String jsonValue;
  final String translationKey;

  static SafetyLevel fromJson(String value) {
    return SafetyLevel.values.firstWhere(
      (level) => level.jsonValue == value,
      orElse: () => SafetyLevel.caution,
    );
  }
}

enum PackageStatus {
  enabled,
  disabled,
  uninstalledSystem,
  notInstalled,
}

enum ScanStatus {
  complete,
  partial,
  failed,
}

class FailedQuery {
  const FailedQuery({
    required this.command,
    required this.exitCode,
    required this.message,
  });

  final String command;
  final int exitCode;
  final String message;

  String get displayLine => '$command ($message)';
}

class ScanResult {
  const ScanResult({
    required this.packages,
    required this.status,
    required this.failedQueries,
  });

  final List<DevicePackage> packages;
  final ScanStatus status;
  final List<FailedQuery> failedQueries;

  bool get isComplete => status == ScanStatus.complete;
}

enum DebloatAction {
  disable,
  uninstallUser0,
  uninstallUserApp,
  restore,
}

enum ConfidenceLevel {
  verified('verified', 'confidence_verified'),
  conditional('conditional', 'confidence_conditional'),
  unverified('unverified', 'confidence_unverified');

  const ConfidenceLevel(this.jsonValue, this.translationKey);

  final String jsonValue;
  final String translationKey;

  static ConfidenceLevel fromJson(String? value) {
    if (value == null) return ConfidenceLevel.unverified;
    return ConfidenceLevel.values.firstWhere(
      (level) => level.jsonValue == value,
      orElse: () => ConfidenceLevel.unverified,
    );
  }
}

class BloatCatalogEntry {
  const BloatCatalogEntry({
    required this.packageName,
    required this.name,
    required this.vendor,
    required this.category,
    required this.safety,
    required this.description,
    this.alternative,
    this.source,
    this.sourceVersion,
    this.confidence = ConfidenceLevel.unverified,
    this.androidVersions = const [],
    this.testedDevices = const [],
    this.dependencies = const [],
  });

  final String packageName;
  final String name;
  final String vendor;
  final String category;
  final SafetyLevel safety;
  final String description;
  final String? alternative;
  final String? source;
  final String? sourceVersion;
  final ConfidenceLevel confidence;
  final List<String> androidVersions;
  final List<String> testedDevices;
  final List<String> dependencies;

  static List<String> _stringList(dynamic value) {
    if (value is! List) return const [];
    return value.whereType<String>().toList(growable: false);
  }

  factory BloatCatalogEntry.fromJson(Map<String, dynamic> json) {
    return BloatCatalogEntry(
      packageName: json['package'] as String,
      name: json['name'] as String,
      vendor: json['vendor'] as String,
      category: json['category'] as String,
      safety: SafetyLevel.fromJson(json['safety'] as String),
      description: json['description'] as String,
      alternative: json['alternative'] as String?,
      source: json['source'] as String?,
      sourceVersion: json['sourceVersion'] as String?,
      confidence: ConfidenceLevel.fromJson(json['confidence'] as String?),
      androidVersions: _stringList(json['androidVersions']),
      testedDevices: _stringList(json['testedDevices']),
      dependencies: _stringList(json['dependencies']),
    );
  }
}

class DevicePackage {
  const DevicePackage({
    required this.packageName,
    required this.name,
    required this.vendor,
    required this.category,
    required this.safety,
    required this.description,
    required this.status,
    required this.isUserApp,
    this.alternative,
    this.lastUsedLabel,
    this.source,
    this.sourceVersion,
    this.confidence = ConfidenceLevel.unverified,
    this.androidVersions = const [],
    this.testedDevices = const [],
    this.dependencies = const [],
  });

  final String packageName;
  final String name;
  final String vendor;
  final String category;
  final SafetyLevel safety;
  final String description;
  final PackageStatus status;
  final bool isUserApp;
  final String? alternative;
  final String? lastUsedLabel;
  final String? source;
  final String? sourceVersion;
  final ConfidenceLevel confidence;
  final List<String> androidVersions;
  final List<String> testedDevices;
  final List<String> dependencies;

  DevicePackage copyWith({
    PackageStatus? status,
  }) {
    return DevicePackage(
      packageName: packageName,
      name: name,
      vendor: vendor,
      category: category,
      safety: safety,
      description: description,
      status: status ?? this.status,
      isUserApp: isUserApp,
      alternative: alternative,
      lastUsedLabel: lastUsedLabel,
      source: source,
      sourceVersion: sourceVersion,
      confidence: confidence,
      androidVersions: androidVersions,
      testedDevices: testedDevices,
      dependencies: dependencies,
    );
  }
}

enum BackendState {
  notInstalled,
  notRunning,
  tooOld,
  notAllowed,
  connecting,
  connected,
  adbDisconnected,
}

class AndroidUser {
  const AndroidUser({
    required this.id,
    required this.name,
  });

  final int id;
  final String name;
}

class DeviceInfo {
  const DeviceInfo({
    required this.manufacturer,
    required this.model,
    required this.androidVersion,
    required this.buildId,
    required this.backendLabel,
    this.serial,
  });

  final String manufacturer;
  final String model;
  final String androidVersion;
  final String buildId;
  final String backendLabel;
  final String? serial;

  String get displayTitle => '$manufacturer $model (Android $androidVersion)';
}

class ShellResult {
  const ShellResult({
    required this.exitCode,
    required this.stdout,
    required this.stderr,
  });

  final int exitCode;
  final String stdout;
  final String stderr;

  bool get isSuccess => exitCode == 0;
  String get combinedOutput =>
      [stdout.trim(), stderr.trim()].where((s) => s.isNotEmpty).join('\n');
}

class DeviceException implements Exception {
  const DeviceException(this.message);

  final String message;

  @override
  String toString() => message;
}
