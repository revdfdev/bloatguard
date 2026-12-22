import 'package:bloatguard/app/data/models/bloat_entry.dart';
import 'package:bloatguard/app/data/providers/device_provider.dart';
import 'package:bloatguard/app/data/repositories/bloat_repository.dart';
import 'package:bloatguard/app/modules/home/controllers/home_controller.dart';
import 'package:bloatguard/app/services/device_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class ConfigurableFakeDeviceProvider implements DeviceProvider {
  ConfigurableFakeDeviceProvider({
    Set<String>? failingCommands,
    Map<String, ShellResult>? overrides,
    Set<String>? throwingCommands,
  })  : failingCommands = failingCommands ?? const {},
        overrides = overrides ?? const {},
        throwingCommands = throwingCommands ?? const {};

  final Set<String> failingCommands;
  final Map<String, ShellResult> overrides;
  final Set<String> throwingCommands;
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
    if (throwingCommands.contains(command)) {
      throw DeviceException('Timeout running $command');
    }
    if (overrides.containsKey(command)) {
      return overrides[command]!;
    }
    if (failingCommands.contains(command)) {
      return ShellResult(
        exitCode: 1,
        stdout: '',
        stderr: 'Error executing $command',
      );
    }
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
    if (command == 'pm list packages --user 0 -s') {
      return const ShellResult(
        exitCode: 0,
        stdout: 'package:com.unlisted.sys\n',
        stderr: '',
      );
    }
    if (command == 'pm list packages --user 0 -u') {
      return const ShellResult(
        exitCode: 0,
        stdout:
            'package:com.facebook.appmanager\npackage:com.google.android.youtube\npackage:com.oplus.statistics.rom\npackage:com.custom.forgotten\npackage:com.unlisted.sys\n',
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

  test('returns complete scan when all required queries succeed', () async {
    final repo = BloatRepository(ConfigurableFakeDeviceProvider());

    final result = await repo.scanDevicePackages();

    expect(result.status, ScanStatus.complete);
    expect(result.isComplete, isTrue);
    expect(result.failedQueries, isEmpty);
    expect(
      result.packages.any((p) => p.packageName == 'com.facebook.appmanager'),
      isTrue,
    );
  });

  test('returns partial scan when one required query fails', () async {
    final repo = BloatRepository(
      ConfigurableFakeDeviceProvider(
        failingCommands: {'pm list packages --user 0 -d'},
      ),
    );

    final result = await repo.scanDevicePackages();

    expect(result.status, ScanStatus.partial);
    expect(result.isComplete, isFalse);
    expect(result.failedQueries, hasLength(1));
    expect(result.failedQueries.first.command, 'pm list packages --user 0 -d');
    expect(result.failedQueries.first.exitCode, 1);
    expect(
      result.failedQueries.first.message,
      contains('Error executing pm list packages --user 0 -d'),
    );
  });

  test('returns partial scan when optional -s query is required and fails', () async {
    final repo = BloatRepository(
      ConfigurableFakeDeviceProvider(
        failingCommands: {'pm list packages --user 0 -s'},
      ),
    );

    final result = await repo.scanDevicePackages(includeUnlistedSystem: true);

    expect(result.status, ScanStatus.partial);
    expect(
      result.failedQueries.map((q) => q.command),
      ['pm list packages --user 0 -s'],
    );
  });

  test('records DeviceException from a required query as a failed query', () async {
    final repo = BloatRepository(
      ConfigurableFakeDeviceProvider(
        throwingCommands: {'pm list packages --user 0 -u'},
      ),
    );

    final result = await repo.scanDevicePackages();

    expect(result.status, ScanStatus.partial);
    expect(result.failedQueries, hasLength(1));
    expect(result.failedQueries.first.command, 'pm list packages --user 0 -u');
    expect(result.failedQueries.first.exitCode, -1);
    expect(result.failedQueries.first.message, contains('Timeout'));
  });

  test('returns failed scan when all required queries fail', () async {
    final repo = BloatRepository(
      ConfigurableFakeDeviceProvider(
        failingCommands: {
          'pm list packages --user 0 -e',
          'pm list packages --user 0 -d',
          'pm list packages --user 0 -3',
          'pm list packages --user 0 -u',
        },
      ),
    );

    final result = await repo.scanDevicePackages();

    expect(result.status, ScanStatus.failed);
    expect(result.isComplete, isFalse);
    expect(result.packages, isEmpty);
    expect(result.failedQueries, hasLength(4));
  });

  test('keeps scan complete when best-effort usagestats fails', () async {
    final repo = BloatRepository(
      ConfigurableFakeDeviceProvider(
        failingCommands: {
          'dumpsys usagestats | grep -E "package=.*lastTimeUsed=" | head -n 400',
        },
      ),
    );

    final result = await repo.scanDevicePackages();

    expect(result.status, ScanStatus.complete);
    expect(result.failedQueries, isEmpty);
    final userPkg =
        result.packages.firstWhere((p) => p.packageName == 'com.custom.forgotten');
    expect(userPkg.lastUsedLabel, 'No recent usage recorded');
  });

  test('ignores blank, duplicate, and malformed package lines', () async {
    final repo = BloatRepository(
      ConfigurableFakeDeviceProvider(
        overrides: {
          'pm list packages --user 0 -e': const ShellResult(
            exitCode: 0,
            stdout:
                '\nWARNING: noise\npackage:\npackage:com.facebook.appmanager\n  package:com.facebook.appmanager  \n',
            stderr: '',
          ),
        },
      ),
    );

    final result = await repo.scanDevicePackages();

    expect(result.status, ScanStatus.complete);
    final fbMatches = result.packages
        .where((p) => p.packageName == 'com.facebook.appmanager')
        .toList();
    expect(fbMatches, hasLength(1));
  });

  test('HomeController blocks selection and actions on partial scan', () async {
    Get.reset();
    Get.testMode = true;
    final provider = ConfigurableFakeDeviceProvider(
      failingCommands: {'pm list packages --user 0 -d'},
    );
    final service = DeviceService(provider: provider);
    final repo = BloatRepository(provider);
    final controller = HomeController(service, repo);

    await controller.refreshAll();

    expect(controller.scanStatus.value, ScanStatus.partial);
    expect(controller.failedQueries, hasLength(1));
    expect(controller.isReadOnly, isTrue);

    final fb = controller.allPackages
        .firstWhere((p) => p.packageName == 'com.facebook.appmanager');
    controller.toggleSelection(fb);
    expect(controller.selectedPackages, isEmpty);

    controller.selectRecommended();
    expect(controller.selectedPackages, isEmpty);

    controller.selectAllVisible();
    expect(controller.selectedPackages, isEmpty);

    final commandCountBefore = provider.commands.length;
    await controller.runSingleAction(fb);
    await controller.runSelectedBatch(overrideAction: DebloatAction.disable);
    expect(provider.commands.length, commandCountBefore);
  });
}
