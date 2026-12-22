import 'package:bloatguard/app/core/theme/theme_service.dart';
import 'package:bloatguard/app/data/models/bloat_entry.dart';
import 'package:bloatguard/app/data/providers/device_provider.dart';
import 'package:bloatguard/app/data/repositories/bloat_repository.dart';
import 'package:bloatguard/app/services/device_service.dart';
import 'package:bloatguard/app/services/prefs_service.dart';
import 'package:bloatguard/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class FakeDeviceProvider implements DeviceProvider {
  final List<String> commands = [];

  @override
  bool get isDesktop => true;

  @override
  Future<BackendState> checkState() async => BackendState.connected;

  @override
  Future<void> openShizuku() async {}

  @override
  Future<Map<String, Uint8List>> fetchAppIcons(List<String> packages) async =>
      const {};

  @override
  Future<Map<String, String>> fetchAppLabels(List<String> packages) async =>
      const {};

  @override
  Future<bool> isReady() async => true;

  @override
  Future<List<String>> listAdbDevices() async => ['FAKE123'];

  @override
  Future<bool> requestAccess() async => true;

  @override
  void selectDevice(String? serial) {}

  @override
  Future<ShellResult> runShell(String command) async {
    commands.add(command);
    if (command.startsWith('getprop')) {
      return const ShellResult(
        exitCode: 0,
        stdout: 'OnePlus\nAC2001\n12\nAC2001_11_F.24\n',
        stderr: '',
      );
    }
    if (command == 'pm list packages --user 0 -e') {
      return const ShellResult(
        exitCode: 0,
        stdout: 'package:com.facebook.appmanager\npackage:com.custom.forgotten\n',
        stderr: '',
      );
    }
    if (command == 'pm list packages --user 0 -d') {
      return const ShellResult(
        exitCode: 0,
        stdout: 'package:com.google.android.youtube\n',
        stderr: '',
      );
    }
    if (command == 'pm list packages --user 0 -3') {
      return const ShellResult(
        exitCode: 0,
        stdout: 'package:com.custom.forgotten\n',
        stderr: '',
      );
    }
    if (command == 'pm list packages --user 0 -u') {
      return const ShellResult(
        exitCode: 0,
        stdout:
            'package:com.facebook.appmanager\npackage:com.google.android.youtube\npackage:com.oplus.statistics.rom\npackage:com.custom.forgotten\n',
        stderr: '',
      );
    }
    if (command == 'pm list packages --user 0 -e com.google.android.youtube') {
      return const ShellResult(
        exitCode: 0,
        stdout: 'package:com.google.android.youtube\n',
        stderr: '',
      );
    }
    if (command.startsWith('dumpsys usagestats')) {
      return const ShellResult(
        exitCode: 0,
        stdout: 'package=com.custom.forgotten lastTimeUsed="2026-01-10 10:00:00"',
        stderr: '',
      );
    }
    return const ShellResult(exitCode: 0, stdout: 'Success', stderr: '');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads catalog and resolves enabled, disabled, uninstalled, and user packages', () async {
    final provider = FakeDeviceProvider();
    final repo = BloatRepository(provider);

    final info = await repo.fetchDeviceInfo();
    expect(info.displayTitle, 'OnePlus AC2001 (Android 12)');

    final scan = await repo.scanDevicePackages();
    expect(scan.status, ScanStatus.complete);
    final items = scan.packages;
    final fb = items.firstWhere((e) => e.packageName == 'com.facebook.appmanager');
    expect(fb.status, PackageStatus.enabled);
    expect(fb.safety, SafetyLevel.recommended);

    final yt = items.firstWhere((e) => e.packageName == 'com.google.android.youtube');
    expect(yt.status, PackageStatus.disabled);

    final stats = items.firstWhere((e) => e.packageName == 'com.oplus.statistics.rom');
    expect(stats.status, PackageStatus.uninstalledSystem);

    final user = items.firstWhere((e) => e.packageName == 'com.custom.forgotten');
    expect(user.isUserApp, isTrue);
    expect(user.lastUsedLabel, 'Last used: 2026-01-10 10:00:00');
  });

  test('runs disable and recover commands properly', () async {
    final provider = FakeDeviceProvider();
    final repo = BloatRepository(provider);

    const disabledPkg = DevicePackage(
      packageName: 'com.google.android.youtube',
      name: 'YouTube',
      vendor: 'Google',
      category: 'Google',
      safety: SafetyLevel.safe,
      description: 'Video',
      status: PackageStatus.disabled,
      isUserApp: false,
    );

    await repo.performAction(disabledPkg, DebloatAction.restore);
    expect(
      provider.commands,
      contains('pm enable --user 0 com.google.android.youtube'),
    );

    final uninstalledSys = disabledPkg.copyWith(status: PackageStatus.uninstalledSystem);
    await repo.performAction(uninstalledSys, DebloatAction.restore);
    expect(
      provider.commands,
      contains(
        'cmd package install-existing --user 0 com.google.android.youtube && pm enable --user 0 com.google.android.youtube',
      ),
    );
  });

  testWidgets('renders onboarding, persists completion, and opens home directly on next launch', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    Get.reset();
    final prefs = await PrefsService.init();
    Get.put<PrefsService>(prefs, permanent: true);
    Get.put<ThemeService>(ThemeService(), permanent: true);
    Get.put<DeviceService>(
      DeviceService(provider: FakeDeviceProvider()),
      permanent: true,
    );
    await tester.pumpWidget(const BloatGuardApp());
    await tester.pump();

    expect(find.text('Clean Your Phone Safely'), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump();

    expect(prefs.onboardingCompleted, isTrue);
    expect(find.text('BloatGuard'), findsOneWidget);
    expect(find.text('Meta App Manager'), findsOneWidget);
  });

  testWidgets('skips onboarding on launch when onboardingCompleted is true', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({'onboarding_completed': 'true'});
    Get.reset();
    final prefs = await PrefsService.init();
    Get.put<PrefsService>(prefs, permanent: true);
    Get.put<ThemeService>(ThemeService(), permanent: true);
    Get.put<DeviceService>(
      DeviceService(provider: FakeDeviceProvider()),
      permanent: true,
    );
    await tester.pumpWidget(const BloatGuardApp());
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump();

    expect(find.text('Clean Your Phone Safely'), findsNothing);
    expect(find.text('BloatGuard'), findsOneWidget);
  });
}
