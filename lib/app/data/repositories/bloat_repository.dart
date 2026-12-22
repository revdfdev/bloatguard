import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../models/bloat_entry.dart';
import '../providers/device_provider.dart';
import '../providers/uad_ng_provider.dart';

/// Loads the bloat catalog and executes package queries/actions on the device.
class BloatRepository {
  BloatRepository(this._provider, {UadNgProvider? uadNgProvider})
      : _uadNgProvider = uadNgProvider ?? UadNgProvider();

  final DeviceProvider _provider;
  final UadNgProvider _uadNgProvider;
  List<BloatCatalogEntry>? _bundledCatalog;
  List<BloatCatalogEntry>? _activeCatalog;

  final RxString catalogSourceLabel = 'Bundled catalog'.obs;
  final RxInt catalogVersion = 0.obs;

  static final RegExp _safePackageRegex = RegExp(r'^[a-zA-Z0-9._-]+$');

  Future<List<BloatCatalogEntry>> _loadBundledCatalog() async {
    if (_bundledCatalog != null) return _bundledCatalog!;
    final raw = await rootBundle.loadString('assets/bloat_catalog.json');
    final decoded = jsonDecode(raw) as List<dynamic>;
    _bundledCatalog = decoded
        .map((e) => BloatCatalogEntry.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
    return _bundledCatalog!;
  }

  Future<List<BloatCatalogEntry>> loadCatalog() async {
    if (_activeCatalog != null) return _activeCatalog!;
    final bundled = await _loadBundledCatalog();
    _activeCatalog = bundled;
    catalogSourceLabel.value = 'Bundled (${bundled.length} entries)';
    return _activeCatalog!;
  }

  Future<UadNgSyncResult> syncUadNgCatalog() async {
    final bundled = await _loadBundledCatalog();
    final bundledByPkg = {
      for (final entry in bundled) entry.packageName: entry,
    };
    final result = await _uadNgProvider.fetchCatalog(
      bundledByPkg: bundledByPkg,
    );
    _activeCatalog = result.entries;
    catalogSourceLabel.value =
        'UAD-ng (${result.sourceVersion}, ${result.entries.length} entries)';
    catalogVersion.value++;
    return result;
  }

  Future<DeviceInfo> fetchDeviceInfo() async {
    final res = await _provider.runShell(
      'getprop ro.product.manufacturer && getprop ro.product.model && getprop ro.build.version.release && getprop ro.build.display.id',
    );
    if (!res.isSuccess) {
      throw DeviceException(
        res.combinedOutput.isEmpty
            ? 'Failed to read device properties.'
            : res.combinedOutput,
      );
    }
    final lines = res.stdout
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    String at(int i) => i < lines.length ? lines[i] : 'Unknown';
    return DeviceInfo(
      manufacturer: at(0),
      model: at(1),
      androidVersion: at(2),
      buildId: at(3),
      backendLabel: _provider.isDesktop ? 'ADB' : 'Shizuku',
    );
  }

  Future<List<AndroidUser>> fetchAndroidUsers() async {
    final res = await _provider.runShell('pm list users');
    if (!res.isSuccess) {
      throw DeviceException(
        res.combinedOutput.isEmpty
            ? 'Failed to list Android users.'
            : res.combinedOutput,
      );
    }
    final userRe = RegExp(r'UserInfo\{(\d+):([^:]*):[^}]*\}');
    final users = <AndroidUser>[];
    for (final line in res.stdout.split('\n')) {
      final match = userRe.firstMatch(line);
      if (match == null) continue;
      final id = int.tryParse(match.group(1)!);
      if (id == null) continue;
      final rawName = match.group(2)!.trim();
      users.add(AndroidUser(id: id, name: rawName.isEmpty ? 'User $id' : rawName));
    }
    return users;
  }

  /// Queries all packages on the device and merges them with the catalog.
  Future<ScanResult> scanDevicePackages({
    bool includeUnlistedSystem = false,
    int userId = 0,
  }) async {
    _validateUserId(userId);
    final catalog = await loadCatalog();
    final failedQueries = <FailedQuery>[];
    var requiredCount = 4;

    Future<Set<String>> runRequired(String cmd) async {
      final res = await _queryPackageSet(cmd);
      if (res.failure != null) {
        failedQueries.add(res.failure!);
      }
      return res.packages;
    }

    final enabledSet = await runRequired('pm list packages --user $userId -e');
    final disabledSet = await runRequired('pm list packages --user $userId -d');
    final userSet = await runRequired('pm list packages --user $userId -3');
    final allInstalledIncludingUninstalled =
        await runRequired('pm list packages --user $userId -u');

    var systemSet = const <String>{};
    if (includeUnlistedSystem) {
      requiredCount++;
      systemSet = await runRequired('pm list packages --user $userId -s');
    }

    if (failedQueries.length == requiredCount) {
      return ScanResult(
        packages: const [],
        status: ScanStatus.failed,
        failedQueries: List.unmodifiable(failedQueries),
      );
    }
    final lastUsedMap = await _queryUsageTimestamps();

    final unlistedPkgs = <String>[
      for (final pkg in userSet) pkg,
      if (includeUnlistedSystem)
        for (final pkg in systemSet) pkg,
    ];
    final labelsMap = await _provider.fetchAppLabels(unlistedPkgs);

    final seen = <String>{};
    final items = <DevicePackage>[];

    for (final entry in catalog) {
      final pkg = entry.packageName;
      final status = _resolveStatus(
        pkg,
        enabledSet: enabledSet,
        disabledSet: disabledSet,
        allWithUninstalled: allInstalledIncludingUninstalled,
      );
      if (status == PackageStatus.notInstalled) continue;
      seen.add(pkg);
      items.add(
        DevicePackage(
          packageName: pkg,
          name: labelsMap[pkg] ?? entry.name,
          vendor: entry.vendor,
          category: entry.category,
          safety: entry.safety,
          description: entry.description,
          alternative: entry.alternative,
          status: status,
          isUserApp: userSet.contains(pkg),
          lastUsedLabel: lastUsedMap[pkg],
          source: entry.source,
          sourceVersion: entry.sourceVersion,
          confidence: entry.confidence,
          androidVersions: entry.androidVersions,
          testedDevices: entry.testedDevices,
          dependencies: entry.dependencies,
        ),
      );
    }

    for (final pkg in userSet) {
      if (seen.contains(pkg)) continue;
      seen.add(pkg);
      final status = disabledSet.contains(pkg)
          ? PackageStatus.disabled
          : PackageStatus.enabled;
      items.add(
        DevicePackage(
          packageName: pkg,
          name: labelsMap[pkg] ?? _prettyNameFromPackage(pkg),
          vendor: 'User Installed',
          category: 'User Apps',
          safety: SafetyLevel.safe,
          description:
              'User-installed application. Review last-used info before removing.',
          status: status,
          isUserApp: true,
          lastUsedLabel: lastUsedMap[pkg] ?? 'No recent usage recorded',
        ),
      );
    }

    if (includeUnlistedSystem) {
      for (final pkg in systemSet) {
        if (seen.contains(pkg)) continue;
        final status = _resolveStatus(
          pkg,
          enabledSet: enabledSet,
          disabledSet: disabledSet,
          allWithUninstalled: allInstalledIncludingUninstalled,
        );
        if (status == PackageStatus.notInstalled) continue;
        items.add(
          DevicePackage(
            packageName: pkg,
            name: labelsMap[pkg] ?? _prettyNameFromPackage(pkg),
            vendor: 'System (Unlisted)',
            category: 'System / OEM',
            safety: SafetyLevel.caution,
            description:
                'System package not in the curated catalog. Verify before disabling or removing.',
            status: status,
            isUserApp: false,
            lastUsedLabel: lastUsedMap[pkg],
          ),
        );
      }
    }

    return ScanResult(
      packages: items,
      status: failedQueries.isEmpty ? ScanStatus.complete : ScanStatus.partial,
      failedQueries: List.unmodifiable(failedQueries),
    );
  }

  Future<Map<String, Uint8List>> fetchAppIcons(List<String> packages) =>
      _provider.fetchAppIcons(packages);

  Future<ShellResult> performAction(
    DevicePackage pkg,
    DebloatAction action, {
    int userId = 0,
  }) async {
    _validateUserId(userId);
    if (!_safePackageRegex.hasMatch(pkg.packageName)) {
      throw DeviceException('Invalid package name: ${pkg.packageName}');
    }
    final name = pkg.packageName;
    final cmd = switch (action) {
      DebloatAction.disable => 'pm disable-user --user $userId $name',
      DebloatAction.uninstallUser0 => 'pm uninstall -k --user $userId $name',
      DebloatAction.uninstallUserApp => 'pm uninstall --user $userId $name',
      DebloatAction.restore => pkg.status == PackageStatus.uninstalledSystem
          ? 'cmd package install-existing --user $userId $name && pm enable --user $userId $name'
          : 'pm enable --user $userId $name',
    };
    final result = await _provider.runShell(cmd);
    if (!result.isSuccess) {
      throw DeviceException(
        result.combinedOutput.isEmpty
            ? 'Command failed (exit ${result.exitCode}).'
            : result.combinedOutput,
      );
    }
    final expected = switch (action) {
      DebloatAction.disable => PackageStatus.disabled,
      DebloatAction.uninstallUser0 => PackageStatus.uninstalledSystem,
      DebloatAction.uninstallUserApp => PackageStatus.notInstalled,
      DebloatAction.restore => PackageStatus.enabled,
    };
    await _verifyPackageStatus(name, expected, userId: userId);
    return result;
  }

  void _validateUserId(int userId) {
    if (userId < 0) {
      throw DeviceException('Invalid Android user id: $userId');
    }
  }

  Future<void> _verifyPackageStatus(
    String packageName,
    PackageStatus expected, {
    int userId = 0,
  }) async {
    Future<bool> isInFlag(String flag) async {
      final cmd = 'pm list packages --user $userId $flag $packageName';
      final res = await _provider.runShell(cmd);
      if (!res.isSuccess) {
        final detail = res.combinedOutput.isEmpty
            ? 'exit ${res.exitCode}'
            : res.combinedOutput;
        throw DeviceException(
          'Action ran, but failed to verify state for $packageName ($cmd: $detail).',
        );
      }
      return res.stdout
          .split('\n')
          .map((line) => line.trim())
          .any((line) => line == 'package:$packageName');
    }

    final PackageStatus actual;
    if (await isInFlag('-e')) {
      actual = PackageStatus.enabled;
    } else if (await isInFlag('-d')) {
      actual = PackageStatus.disabled;
    } else if (await isInFlag('-u')) {
      actual = PackageStatus.uninstalledSystem;
    } else {
      actual = PackageStatus.notInstalled;
    }

    if (actual != expected) {
      throw DeviceException(
        'Command exited 0 but $packageName is ${actual.name} (expected ${expected.name}).',
      );
    }
  }

  Future<({Set<String> packages, FailedQuery? failure})> _queryPackageSet(
    String cmd,
  ) async {
    try {
      final res = await _provider.runShell(cmd);
      if (!res.isSuccess) {
        final msg = res.combinedOutput.isEmpty
            ? 'exit ${res.exitCode}'
            : res.combinedOutput;
        return (
          packages: const <String>{},
          failure: FailedQuery(
            command: cmd,
            exitCode: res.exitCode,
            message: msg,
          ),
        );
      }
      final packages = res.stdout
          .split('\n')
          .map((line) => line.trim())
          .where((line) => line.startsWith('package:'))
          .map((line) => line.substring('package:'.length).trim())
          .where((name) => name.isNotEmpty)
          .toSet();
      return (packages: packages, failure: null);
    } on DeviceException catch (e) {
      return (
        packages: const <String>{},
        failure: FailedQuery(
          command: cmd,
          exitCode: -1,
          message: e.message,
        ),
      );
    }
  }

  /// Best-effort lastTimeUsed lookup from `dumpsys usagestats`.
  Future<Map<String, String>> _queryUsageTimestamps() async {
    final res = await _provider.runShell(
      'dumpsys usagestats | grep -E "package=.*lastTimeUsed=" | head -n 400',
    );
    if (!res.isSuccess) return const {};
    final map = <String, String>{};
    final pkgRe = RegExp(r'package=([^\s]+)');
    final timeRe = RegExp(r'lastTimeUsed="([^"]+)"');
    for (final line in res.stdout.split('\n')) {
      final pkgMatch = pkgRe.firstMatch(line);
      final timeMatch = timeRe.firstMatch(line);
      if (pkgMatch == null || timeMatch == null) continue;
      final pkg = pkgMatch.group(1)!;
      final time = timeMatch.group(1)!;
      if (time.startsWith('1970')) continue;
      map[pkg] = 'Last used: $time';
    }
    return map;
  }

  PackageStatus _resolveStatus(
    String pkg, {
    required Set<String> enabledSet,
    required Set<String> disabledSet,
    required Set<String> allWithUninstalled,
  }) {
    if (enabledSet.contains(pkg)) return PackageStatus.enabled;
    if (disabledSet.contains(pkg)) return PackageStatus.disabled;
    if (allWithUninstalled.contains(pkg)) return PackageStatus.uninstalledSystem;
    return PackageStatus.notInstalled;
  }

  String _prettyNameFromPackage(String pkg) {
    final parts = pkg.split('.');
    final tail = parts.length >= 2 ? parts.last : pkg;
    if (tail == 'android' || tail == 'app' || tail == 'mobile') {
      return parts.length >= 2 ? parts[parts.length - 2] : pkg;
    }
    return tail[0].toUpperCase() + tail.substring(1);
  }
}
