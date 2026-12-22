import 'package:bloatguard/app/core/translations/app_translations.dart';
import 'package:bloatguard/app/data/models/bloat_entry.dart';
import 'package:bloatguard/app/data/providers/device_provider.dart';
import 'package:bloatguard/app/data/repositories/bloat_repository.dart';
import 'package:bloatguard/app/modules/home/controllers/home_controller.dart';
import 'package:bloatguard/app/modules/home/views/widgets/snapshot_sheet.dart';
import 'package:bloatguard/app/services/device_service.dart';
import 'package:flutter/services.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _StubDeviceProvider implements DeviceProvider {
  final List<String> commands = [];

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
  Future<ShellResult> runShell(String command) async {
    commands.add(command);
    return const ShellResult(exitCode: 0, stdout: '', stderr: '');
  }

  @override
  void selectDevice(String? serial) {}
}

DevicePackage _pkg(String name, PackageStatus status) {
  return DevicePackage(
    packageName: name,
    name: name,
    vendor: 'OEM',
    category: 'System / OEM',
    safety: SafetyLevel.recommended,
    description: 'Test',
    status: status,
    isUserApp: false,
  );
}

Future<void> _pumpHost(
  WidgetTester tester,
  HomeController controller,
) async {
  await tester.pumpWidget(
    GetMaterialApp(
      translations: AppTranslations(),
      locale: const Locale('en', 'US'),
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => showSnapshotSheet(context, controller: controller),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('disables snapshot controls during partial scan', (tester) async {
    Get.reset();
    final provider = _StubDeviceProvider();
    final controller = HomeController(
      DeviceService(provider: provider),
      BloatRepository(provider),
    );
    controller.scanStatus.value = ScanStatus.partial;

    await _pumpHost(tester, controller);

    expect(
      find.textContaining('Snapshot export and apply are disabled'),
      findsOneWidget,
    );
    final exportBtn = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Copy current snapshot JSON'),
    );
    expect(exportBtn.onPressed, isNull);
  });

  testWidgets('shows inline error on invalid JSON and keeps input', (
    tester,
  ) async {
    Get.reset();
    final provider = _StubDeviceProvider();
    final controller = HomeController(
      DeviceService(provider: provider),
      BloatRepository(provider),
    );
    controller.scanStatus.value = ScanStatus.complete;

    await _pumpHost(tester, controller);

    await tester.enterText(find.byType(TextField), '{"version": 99}');
    await tester.tap(find.text('Preview diff'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Unsupported snapshot version'), findsOneWidget);
    expect(find.text('{"version": 99}'), findsOneWidget);
  });

  testWidgets('previews diff with user mismatch warning and exact action buttons', (
    tester,
  ) async {
    Get.reset();
    final provider = _StubDeviceProvider();
    final controller = HomeController(
      DeviceService(provider: provider),
      BloatRepository(provider),
    );
    controller.scanStatus.value = ScanStatus.complete;
    controller.allPackages.assignAll([
      _pkg('com.a.enable', PackageStatus.enabled),
      _pkg('com.b.remove', PackageStatus.enabled),
      _pkg('com.c.restore', PackageStatus.disabled),
    ]);

    await _pumpHost(tester, controller);

    const json =
        '{"version":1,"createdAt":"2026-12-22T00:00:00Z","userId":10,"disabled":["com.a.enable","com.missing.app"],"uninstalledSystem":["com.b.remove"]}';
    await tester.enterText(find.byType(TextField), json);
    await tester.tap(find.text('Preview diff'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('snapshot user ID does not match'),
      findsOneWidget,
    );
    expect(find.text('Disable 1'), findsOneWidget);
    expect(find.text('Uninstall 1'), findsOneWidget);
    expect(find.text('Restore 1'), findsOneWidget);
    expect(
      find.textContaining('1 package(s) from snapshot are not present'),
      findsOneWidget,
    );
  });

  testWidgets('reports match when device already equals snapshot', (
    tester,
  ) async {
    Get.reset();
    final provider = _StubDeviceProvider();
    final controller = HomeController(
      DeviceService(provider: provider),
      BloatRepository(provider),
    );
    controller.scanStatus.value = ScanStatus.complete;
    controller.allPackages.assignAll([
      _pkg('com.a.disabled', PackageStatus.disabled),
    ]);

    await _pumpHost(tester, controller);

    const json =
        '{"version":1,"createdAt":"2026-12-22T00:00:00Z","userId":0,"disabled":["com.a.disabled"],"uninstalledSystem":[]}';
    await tester.enterText(find.byType(TextField), json);
    await tester.tap(find.text('Preview diff'));
    await tester.pumpAndSettle();

    expect(
      find.text('Device already matches this snapshot.'),
      findsOneWidget,
    );
  });

  test('applySnapshotTargets skips unsafe packages on disable and uninstall', () async {
    Get.reset();
    Get.testMode = true;
    final provider = _StubDeviceProvider();
    final controller = HomeController(
      DeviceService(provider: provider),
      BloatRepository(provider),
    );
    controller.scanStatus.value = ScanStatus.complete;

    const unsafePkg = DevicePackage(
      packageName: 'com.android.systemui',
      name: 'System UI',
      vendor: 'AOSP',
      category: 'AOSP',
      safety: SafetyLevel.unsafe,
      description: 'Core system UI',
      status: PackageStatus.enabled,
      isUserApp: false,
    );

    await controller.applySnapshotTargets([unsafePkg], DebloatAction.disable);
    await controller.applySnapshotTargets(
      [unsafePkg],
      DebloatAction.uninstallUser0,
    );

    expect(
      provider.commands.where((c) => c.contains('com.android.systemui')),
      isEmpty,
    );
  });
}
