import 'dart:async';
import 'dart:typed_data';

import 'package:get/get.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../data/models/bloat_entry.dart';
import '../../../data/models/package_snapshot.dart';
import '../../../data/repositories/bloat_repository.dart';
import '../../../routes/app_routes.dart';
import '../../../services/device_service.dart';

enum AppSourceFilter { all, system, user }

class HomeController extends GetxController {
  HomeController(this._deviceService, this._repository);

  final DeviceService _deviceService;
  final BloatRepository _repository;

  final TextEditingController searchController = TextEditingController();

  final RxBool isLoading = true.obs;
  final RxBool isBusy = false.obs;
  final RxnString errorMessage = RxnString();
  final RxInt activeTab = 0.obs;
  final Rx<AppSourceFilter> sourceFilter = AppSourceFilter.all.obs;
  final Rxn<SafetyLevel> safetyFilter = Rxn<SafetyLevel>();
  final RxnString vendorFilter = RxnString();
  final RxString searchQuery = ''.obs;

  RxBool get useUninstallForSystem => _deviceService.useUninstallForSystem;

  final RxList<DevicePackage> allPackages = <DevicePackage>[].obs;
  final Rx<ScanStatus> scanStatus = ScanStatus.complete.obs;
  final RxList<FailedQuery> failedQueries = <FailedQuery>[].obs;
  final RxSet<String> selectedPackages = <String>{}.obs;
  final Rxn<DevicePackage> focusedPackage = Rxn<DevicePackage>();
  final RxMap<String, Uint8List> appIcons = <String, Uint8List>{}.obs;
  final Set<String> _loadingIcons = <String>{};

  bool get isReadOnly => scanStatus.value != ScanStatus.complete;

  bool get isDesktop => _deviceService.isDesktop;
  bool get isConnected => _deviceService.isConnected.value;
  DeviceInfo? get deviceInfo => _deviceService.deviceInfo.value;
  List<String> get availableSerials => _deviceService.availableSerials;
  String? get selectedSerial => _deviceService.selectedSerial.value;

  Worker? _unlistedWorker;
  Worker? _catalogWorker;

  @override
  void onInit() {
    super.onInit();
    _unlistedWorker = ever<bool>(_deviceService.showUnlistedSystem, (_) {
      refreshAll();
    });
    _catalogWorker = ever<int>(_repository.catalogVersion, (_) {
      refreshAll();
    });
    refreshAll();
  }

  @override
  void onClose() {
    _unlistedWorker?.dispose();
    _catalogWorker?.dispose();
    searchController.dispose();
    super.onClose();
  }

  Future<void> refreshAll() async {
    isLoading.value = true;
    errorMessage.value = null;
    selectedPackages.clear();
    try {
      final ready = await _deviceService.checkConnection();
      if (!ready) {
        allPackages.clear();
        failedQueries.clear();
        scanStatus.value = ScanStatus.complete;
        return;
      }
      final info = await _repository.fetchDeviceInfo();
      _deviceService.deviceInfo.value = info;
      final scan = await _repository.scanDevicePackages(
        includeUnlistedSystem: _deviceService.showUnlistedSystem.value,
      );
      scanStatus.value = scan.status;
      failedQueries.assignAll(scan.failedQueries);
      if (scan.status == ScanStatus.failed) {
        allPackages.clear();
        errorMessage.value =
            'Package scan failed: ${scan.failedQueries.map((q) => q.displayLine).join('; ')}';
        return;
      }
      allPackages.assignAll(scan.packages);
      final visibleFirst =
          filteredPackages.take(24).map((p) => p.packageName).toList();
      final rest = scan.packages
          .where((p) => !visibleFirst.contains(p.packageName))
          .map((p) => p.packageName)
          .toList();
      unawaited(_loadIconsInBackground([...visibleFirst, ...rest]));
    } on DeviceException catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = 'Unexpected error: $e';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> requestShizuku() async {
    try {
      final granted = await _deviceService.requestAccess();
      if (granted) {
        await refreshAll();
      } else {
        errorMessage.value = 'Shizuku permission was denied.';
      }
    } on DeviceException catch (e) {
      errorMessage.value = e.message;
    }
  }

  Future<void> changeSerial(String serial) async {
    _deviceService.selectSerial(serial);
    await refreshAll();
  }

  Iterable<DevicePackage> get _activeTabPackages {
    final tab = activeTab.value;
    final source = sourceFilter.value;
    return allPackages.where((p) {
      if (tab == 0) {
        if (p.status != PackageStatus.enabled) return false;
        if (source == AppSourceFilter.system && p.isUserApp) return false;
        if (source == AppSourceFilter.user && !p.isUserApp) return false;
        return true;
      }
      return p.status == PackageStatus.disabled ||
          p.status == PackageStatus.uninstalledSystem;
    });
  }

  int get activeTabCount => _activeTabPackages.length;

  int get recommendedCount => _activeTabPackages
      .where((p) => p.safety == SafetyLevel.recommended)
      .length;

  int get safeCount =>
      _activeTabPackages.where((p) => p.safety == SafetyLevel.safe).length;

  int get cautionCount =>
      _activeTabPackages.where((p) => p.safety == SafetyLevel.caution).length;

  int get recoverableCount => allPackages
      .where(
        (p) =>
            p.status == PackageStatus.disabled ||
            p.status == PackageStatus.uninstalledSystem,
      )
      .length;

  void openSetupGuide() {
    Get.toNamed(AppRoutes.onboarding);
  }

  void openSettings() {
    Get.toNamed(AppRoutes.settings);
  }

  void setTab(int index) {
    activeTab.value = index;
    selectedPackages.clear();
    focusedPackage.value = null;
  }

  void focusPackage(DevicePackage pkg) {
    focusedPackage.value = pkg;
  }

  void setSourceFilter(AppSourceFilter filter) {
    sourceFilter.value = filter;
    selectedPackages.clear();
  }

  void setSafetyFilter(SafetyLevel? level) {
    safetyFilter.value = level;
  }

  void setVendorFilter(String? vendor) {
    vendorFilter.value = vendor;
  }

  void onSearchChanged(String value) {
    searchQuery.value = value.trim().toLowerCase();
  }

  List<String> get availableVendors {
    final vendors = allPackages.map((p) => p.vendor).toSet().toList()..sort();
    return vendors;
  }

  List<DevicePackage> get filteredPackages {
    final tab = activeTab.value;
    final source = sourceFilter.value;
    final safety = safetyFilter.value;
    final vendor = vendorFilter.value;
    final q = searchQuery.value;

    return allPackages.where((pkg) {
      if (tab == 0) {
        if (pkg.status != PackageStatus.enabled) return false;
        if (source == AppSourceFilter.system && pkg.isUserApp) return false;
        if (source == AppSourceFilter.user && !pkg.isUserApp) return false;
      } else {
        if (pkg.status != PackageStatus.disabled &&
            pkg.status != PackageStatus.uninstalledSystem) {
          return false;
        }
      }
      if (safety != null && pkg.safety != safety) return false;
      if (vendor != null && pkg.vendor != vendor) return false;
      if (q.isNotEmpty) {
        final hay =
            '${pkg.name} ${pkg.packageName} ${pkg.vendor} ${pkg.alternative ?? ''}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList(growable: false);
  }

  void _notifyReadOnly() {
    if (Get.overlayContext == null) return;
    Get.snackbar(
      'Incomplete scan',
      'scan_partial_readonly'.tr,
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  void toggleSelection(DevicePackage pkg) {
    if (isReadOnly) {
      _notifyReadOnly();
      return;
    }
    if (pkg.safety == SafetyLevel.unsafe && activeTab.value != 1) {
      Get.snackbar(
        pkg.name,
        'unsafe_blocked'.tr,
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    if (selectedPackages.contains(pkg.packageName)) {
      selectedPackages.remove(pkg.packageName);
    } else {
      selectedPackages.add(pkg.packageName);
    }
  }

  Future<void> _loadIconsInBackground(List<String> packageNames) async {
    if (packageNames.isEmpty) return;
    final chunkSize = isDesktop ? 8 : 50;
    final missing = packageNames
        .where((p) => !appIcons.containsKey(p) && _loadingIcons.add(p))
        .toList();
    try {
      for (var i = 0; i < missing.length; i += chunkSize) {
        final chunk = missing.sublist(
          i,
          i + chunkSize > missing.length ? missing.length : i + chunkSize,
        );
        final icons = await _repository.fetchAppIcons(chunk);
        if (icons.isNotEmpty) {
          appIcons.addAll(icons);
          appIcons.refresh();
        }
      }
    } finally {
      _loadingIcons.removeAll(missing);
    }
  }

  void selectRecommended() {
    if (isReadOnly) return;
    final targets = filteredPackages
        .where((p) => p.safety == SafetyLevel.recommended)
        .map((p) => p.packageName);
    selectedPackages.addAll(targets);
  }

  void selectAllVisible() {
    if (isReadOnly) return;
    final isRecover = activeTab.value == 1;
    final targets = filteredPackages
        .where((p) => isRecover || p.safety != SafetyLevel.unsafe)
        .map((p) => p.packageName);
    selectedPackages.addAll(targets);
  }

  void clearSelection() => selectedPackages.clear();

  DebloatAction actionForPackage(DevicePackage pkg) {
    if (activeTab.value == 1) return DebloatAction.restore;
    if (pkg.isUserApp) return DebloatAction.uninstallUserApp;
    return useUninstallForSystem.value
        ? DebloatAction.uninstallUser0
        : DebloatAction.disable;
  }

  Future<void> runSingleAction(
    DevicePackage pkg, {
    DebloatAction? overrideAction,
  }) async {
    if (isReadOnly) {
      _notifyReadOnly();
      return;
    }
    if (pkg.safety == SafetyLevel.unsafe && activeTab.value != 1) {
      Get.snackbar(
        pkg.name,
        'unsafe_blocked'.tr,
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    await _executeBatch([pkg], overrideAction: overrideAction);
  }

  Future<void> runSelectedBatch({DebloatAction? overrideAction}) async {
    if (isReadOnly) return;
    final targets = allPackages
        .where((p) => selectedPackages.contains(p.packageName))
        .toList(growable: false);
    if (targets.isEmpty) return;
    await _executeBatch(targets, overrideAction: overrideAction);
  }

  PackageSnapshot buildCurrentSnapshot() {
    return PackageSnapshot.fromScan(
      ScanResult(
        packages: List.of(allPackages),
        status: scanStatus.value,
        failedQueries: List.of(failedQueries),
      ),
      userId: 0,
      device: deviceInfo,
    );
  }

  SnapshotDiff previewSnapshotDiff(PackageSnapshot snapshot) {
    return diffSnapshot(
      snapshot,
      ScanResult(
        packages: List.of(allPackages),
        status: scanStatus.value,
        failedQueries: List.of(failedQueries),
      ),
      currentUserId: 0,
    );
  }

  Future<void> applySnapshotTargets(
    List<DevicePackage> targets,
    DebloatAction action,
  ) async {
    if (isReadOnly || targets.isEmpty) return;
    await _executeBatch(targets, overrideAction: action);
  }

  Future<void> _executeBatch(
    List<DevicePackage> targets, {
    DebloatAction? overrideAction,
  }) async {
    isBusy.value = true;
    var succeeded = 0;
    var skippedUnsafe = 0;
    final failures = <String>[];

    try {
      for (final pkg in targets) {
        var action = overrideAction ?? actionForPackage(pkg);
        if (action == DebloatAction.uninstallUser0 && pkg.isUserApp) {
          action = DebloatAction.uninstallUserApp;
        }
        if (pkg.safety == SafetyLevel.unsafe &&
            action != DebloatAction.restore) {
          skippedUnsafe++;
          continue;
        }
        try {
          await _repository.performAction(pkg, action);
          succeeded++;
        } on DeviceException catch (e) {
          failures.add('${pkg.packageName}: ${e.message}');
        }
      }
      selectedPackages.clear();
      await refreshAll();

      if (Get.overlayContext == null) return;
      final skippedNote =
          skippedUnsafe > 0 ? ' Skipped $skippedUnsafe unsafe package(s).' : '';
      if (failures.isEmpty) {
        Get.snackbar(
          'app_title'.tr,
          'Updated $succeeded package(s).$skippedNote',
          snackPosition: SnackPosition.BOTTOM,
        );
      } else {
        Get.snackbar(
          'Partial failure ($succeeded ok, ${failures.length} failed)',
          '${failures.first}$skippedNote',
          snackPosition: SnackPosition.BOTTOM,
          duration: const Duration(seconds: 5),
        );
      }
    } finally {
      isBusy.value = false;
    }
  }
}
