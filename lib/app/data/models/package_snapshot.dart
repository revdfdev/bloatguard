import 'dart:convert';

import 'bloat_entry.dart';

/// Serializable snapshot of non-enabled package states for one Android user.
/// Stores package states only (not APKs or app data).
class PackageSnapshot {
  const PackageSnapshot({
    required this.version,
    required this.createdAt,
    required this.userId,
    required this.disabled,
    required this.uninstalledSystem,
    this.deviceModel,
    this.androidVersion,
  });

  static const int currentVersion = 1;
  static final RegExp _safePackageRegex = RegExp(r'^[a-zA-Z0-9._-]+$');

  final int version;
  final String createdAt;
  final int userId;
  final String? deviceModel;
  final String? androidVersion;
  final List<String> disabled;
  final List<String> uninstalledSystem;

  factory PackageSnapshot.fromScan(
    ScanResult scan, {
    required int userId,
    DeviceInfo? device,
    DateTime? createdAt,
  }) {
    if (!scan.isComplete) {
      throw StateError(
        'Cannot create a snapshot from a ${scan.status.name} scan.',
      );
    }
    if (userId < 0) {
      throw ArgumentError.value(userId, 'userId', 'Must be non-negative.');
    }

    final disabledSet = <String>{};
    final uninstalledSet = <String>{};
    for (final pkg in scan.packages) {
      if (pkg.status == PackageStatus.disabled) {
        disabledSet.add(pkg.packageName);
      } else if (pkg.status == PackageStatus.uninstalledSystem) {
        uninstalledSet.add(pkg.packageName);
      }
    }

    final ts = (createdAt ?? DateTime.now()).toUtc().toIso8601String();
    return PackageSnapshot(
      version: currentVersion,
      createdAt: ts,
      userId: userId,
      deviceModel: device == null ? null : '${device.manufacturer} ${device.model}',
      androidVersion: device?.androidVersion,
      disabled: disabledSet.toList()..sort(),
      uninstalledSystem: uninstalledSet.toList()..sort(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'version': version,
      'createdAt': createdAt,
      'userId': userId,
      if (deviceModel != null) 'deviceModel': deviceModel,
      if (androidVersion != null) 'androidVersion': androidVersion,
      'disabled': disabled,
      'uninstalledSystem': uninstalledSystem,
    };
  }

  String toJsonString({bool pretty = true}) {
    final encoder =
        pretty ? const JsonEncoder.withIndent('  ') : const JsonEncoder();
    return encoder.convert(toJson());
  }

  factory PackageSnapshot.fromJsonString(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Snapshot JSON must be an object.');
    }
    return PackageSnapshot.fromJson(decoded);
  }

  factory PackageSnapshot.fromJson(Map<String, dynamic> json) {
    final version = json['version'];
    if (version is! int || version != currentVersion) {
      throw FormatException('Unsupported snapshot version: $version.');
    }

    final userId = json['userId'];
    if (userId is! int || userId < 0) {
      throw FormatException('Invalid snapshot userId: $userId.');
    }

    final createdAt = json['createdAt'];
    if (createdAt is! String || createdAt.trim().isEmpty) {
      throw const FormatException('Snapshot createdAt is required.');
    }

    final disabled = _parsePackageList(json['disabled'], 'disabled');
    final uninstalled = _parsePackageList(
      json['uninstalledSystem'],
      'uninstalledSystem',
    );
    final overlap = disabled.toSet().intersection(uninstalled.toSet());
    if (overlap.isNotEmpty) {
      throw FormatException(
        'Packages cannot be in both disabled and uninstalledSystem: ${overlap.join(', ')}.',
      );
    }

    return PackageSnapshot(
      version: version,
      createdAt: createdAt.trim(),
      userId: userId,
      deviceModel: json['deviceModel'] as String?,
      androidVersion: json['androidVersion'] as String?,
      disabled: disabled,
      uninstalledSystem: uninstalled,
    );
  }

  static List<String> _parsePackageList(dynamic value, String field) {
    if (value is! List) {
      throw FormatException('Snapshot field "$field" must be a list.');
    }
    final set = <String>{};
    for (final item in value) {
      if (item is! String || !_safePackageRegex.hasMatch(item)) {
        throw FormatException(
          'Invalid package name in "$field": $item.',
        );
      }
      set.add(item);
    }
    return set.toList()..sort();
  }
}

class SnapshotDiff {
  const SnapshotDiff({
    required this.userMismatch,
    required this.toDisable,
    required this.toUninstall,
    required this.toRestore,
    required this.missingOnDevice,
  });

  final bool userMismatch;
  final List<DevicePackage> toDisable;
  final List<DevicePackage> toUninstall;
  final List<DevicePackage> toRestore;
  final List<String> missingOnDevice;

  bool get isEmpty =>
      toDisable.isEmpty && toUninstall.isEmpty && toRestore.isEmpty;
}

/// Computes what actions would move [current] toward [snapshot].
SnapshotDiff diffSnapshot(
  PackageSnapshot snapshot,
  ScanResult current, {
  required int currentUserId,
}) {
  if (!current.isComplete) {
    throw StateError(
      'Cannot diff a snapshot against a ${current.status.name} scan.',
    );
  }

  final byPkg = {
    for (final pkg in current.packages) pkg.packageName: pkg,
  };
  final targetDisabled = snapshot.disabled.toSet();
  final targetUninstalled = snapshot.uninstalledSystem.toSet();

  final toDisable = <DevicePackage>[];
  final toUninstall = <DevicePackage>[];
  final toRestore = <DevicePackage>[];

  for (final pkg in current.packages) {
    final name = pkg.packageName;
    if (targetDisabled.contains(name)) {
      if (pkg.status == PackageStatus.enabled) {
        toDisable.add(pkg);
      }
    } else if (targetUninstalled.contains(name)) {
      if (pkg.status == PackageStatus.enabled ||
          pkg.status == PackageStatus.disabled) {
        toUninstall.add(pkg);
      }
    } else if (pkg.status == PackageStatus.disabled ||
        pkg.status == PackageStatus.uninstalledSystem) {
      toRestore.add(pkg);
    }
  }

  final missingOnDevice = <String>{
    for (final name in snapshot.disabled)
      if (!byPkg.containsKey(name)) name,
    for (final name in snapshot.uninstalledSystem)
      if (!byPkg.containsKey(name)) name,
  }.toList()
    ..sort();

  return SnapshotDiff(
    userMismatch: snapshot.userId != currentUserId,
    toDisable: toDisable,
    toUninstall: toUninstall,
    toRestore: toRestore,
    missingOnDevice: missingOnDevice,
  );
}
