import 'package:get/get.dart';

import '../../../core/theme/theme_service.dart';
import '../../../data/models/bloat_entry.dart';
import '../../../data/repositories/bloat_repository.dart';
import '../../../routes/app_routes.dart';
import '../../../services/device_service.dart';

class SettingsController extends GetxController {
  SettingsController(this._deviceService, {this.repository});

  final DeviceService _deviceService;
  final BloatRepository? repository;

  final RxBool isSyncingCatalog = false.obs;

  String get catalogSourceLabel =>
      repository?.catalogSourceLabel.value ?? 'Bundled catalog';
  bool get canSyncCatalog => repository != null;

  Future<void> syncCatalog() async {
    final repo = repository;
    if (repo == null || isSyncingCatalog.value) return;
    isSyncingCatalog.value = true;
    try {
      final result = await repo.syncUadNgCatalog();
      if (Get.overlayContext != null) {
        Get.snackbar(
          'UAD-ng synced',
          'Loaded ${result.entries.length} entries (${result.sourceVersion}).',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      if (Get.overlayContext != null) {
        Get.snackbar(
          'UAD-ng sync failed',
          '$e',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      isSyncingCatalog.value = false;
    }
  }

  bool get isDesktop => _deviceService.isDesktop;
  BackendState get backendState => _deviceService.backendState.value;
  DeviceInfo? get deviceInfo => _deviceService.deviceInfo.value;
  List<String> get availableSerials => _deviceService.availableSerials;
  String? get selectedSerial => _deviceService.selectedSerial.value;
  String get currentThemeName => ThemeService.to.currentInfo.name;
  bool get useUninstallForSystem => _deviceService.useUninstallForSystem.value;
  bool get showUnlistedSystem => _deviceService.showUnlistedSystem.value;

  void toggleUninstallMode(bool value) {
    _deviceService.useUninstallForSystem.value = value;
  }

  void toggleShowUnlistedSystem(bool value) {
    _deviceService.showUnlistedSystem.value = value;
  }

  Future<void> connectOrRefresh() async {
    if (!isDesktop && backendState != BackendState.connected) {
      await _deviceService.requestAccess();
    } else {
      await _deviceService.checkConnection();
    }
  }

  Future<void> openShizuku() => _deviceService.openShizuku();

  void selectSerial(String serial) => _deviceService.selectSerial(serial);

  void openSetupGuide() {
    Get.toNamed(AppRoutes.onboarding);
  }
}
