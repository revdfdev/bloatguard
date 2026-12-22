import 'package:get/get.dart';

import '../../../data/repositories/bloat_repository.dart';
import '../../../services/device_service.dart';
import '../controllers/settings_controller.dart';

class SettingsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<SettingsController>(
      () => SettingsController(
        Get.find<DeviceService>(),
        repository: Get.isRegistered<BloatRepository>()
            ? Get.find<BloatRepository>()
            : null,
      ),
    );
  }
}
