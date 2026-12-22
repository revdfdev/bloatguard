import 'package:bloatguard/app/core/theme/app_theme.dart';
import 'package:bloatguard/app/core/translations/app_translations.dart';
import 'package:bloatguard/app/data/models/bloat_entry.dart';
import 'package:bloatguard/app/data/providers/device_provider.dart';
import 'package:bloatguard/app/data/repositories/bloat_repository.dart';
import 'package:bloatguard/app/modules/home/controllers/home_controller.dart';
import 'package:bloatguard/app/modules/home/views/widgets/package_tile.dart';
import 'package:bloatguard/app/services/device_service.dart';
import 'package:flutter/services.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _NoopProvider implements DeviceProvider {
  @override
  bool get isDesktop => true;

  @override
  Future<BackendState> checkState() async => BackendState.connected;

  @override
  Future<Map<String, Uint8List>> fetchAppIcons(List<String> packages) async =>
      const {};

  @override
  Future<Map<String, String>> fetchAppLabels(List<String> packages) async =>
      const {};

  @override
  Future<bool> isReady() async => true;

  @override
  Future<List<String>> listAdbDevices() async => const ['FAKE'];

  @override
  Future<void> openShizuku() async {}

  @override
  Future<bool> requestAccess() async => true;

  @override
  Future<ShellResult> runShell(String command) async =>
      const ShellResult(exitCode: 0, stdout: '', stderr: '');

  @override
  void selectDevice(String? serial) {}
}

DevicePackage _pkg(
  String name, {
  required PackageStatus status,
  SafetyLevel safety = SafetyLevel.recommended,
  bool isUserApp = false,
}) {
  return DevicePackage(
    packageName: name,
    name: name,
    vendor: 'OEM',
    category: 'System / OEM',
    safety: safety,
    description: 'Test',
    status: status,
    isUserApp: isUserApp,
  );
}

void main() {
  test('filter chip counts reflect the active tab and source filter', () {
    Get.reset();
    final provider = _NoopProvider();
    final controller = HomeController(
      DeviceService(provider: provider),
      BloatRepository(provider),
    );
    controller.allPackages.assignAll([
      _pkg('sys.en.rec', status: PackageStatus.enabled),
      _pkg(
        'user.en.opt',
        status: PackageStatus.enabled,
        safety: SafetyLevel.safe,
        isUserApp: true,
      ),
      _pkg('sys.dis.rec', status: PackageStatus.disabled),
      _pkg(
        'sys.uninst.caut',
        status: PackageStatus.uninstalledSystem,
        safety: SafetyLevel.caution,
      ),
    ]);

    expect(controller.activeTabCount, 2);
    expect(controller.recommendedCount, 1);
    expect(controller.safeCount, 1);
    expect(controller.cautionCount, 0);

    controller.setSourceFilter(AppSourceFilter.user);
    expect(controller.activeTabCount, 1);
    expect(controller.recommendedCount, 0);
    expect(controller.safeCount, 1);

    controller.setTab(1);
    expect(controller.activeTabCount, 2);
    expect(controller.recommendedCount, 1);
    expect(controller.safeCount, 0);
    expect(controller.cautionCount, 1);
  });

  testWidgets('PackageTile labels Disabled, Uninstalled, and User packages', (
    tester,
  ) async {
    await tester.pumpWidget(
      GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('en', 'US'),
        theme: AppTheme.buildTheme('cyan-night'),
        home: Scaffold(
          body: Column(
            children: [
              PackageTile(
                package: _pkg('p.dis', status: PackageStatus.disabled),
                selected: false,
                isRecoverTab: true,
                actionTooltip: 'Recover',
                actionIcon: Icons.restore,
                onTapDetails: () {},
                onToggleSelect: () {},
                onAction: () {},
              ),
              PackageTile(
                package: _pkg('p.un', status: PackageStatus.uninstalledSystem),
                selected: false,
                isRecoverTab: true,
                actionTooltip: 'Recover',
                actionIcon: Icons.restore,
                onTapDetails: () {},
                onToggleSelect: () {},
                onAction: () {},
              ),
              PackageTile(
                package: _pkg(
                  'p.user',
                  status: PackageStatus.enabled,
                  isUserApp: true,
                ),
                selected: false,
                isRecoverTab: false,
                isDestructiveAction: true,
                actionTooltip: 'Uninstall',
                actionIcon: Icons.delete_outline,
                onTapDetails: () {},
                onToggleSelect: () {},
                onAction: () {},
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Disabled'), findsOneWidget);
    expect(find.text('Uninstalled'), findsOneWidget);
    expect(find.text('User'), findsOneWidget);
  });
}
