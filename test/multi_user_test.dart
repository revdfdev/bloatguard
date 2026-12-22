import 'package:bloatguard/app/data/models/bloat_entry.dart';
import 'package:bloatguard/app/data/providers/device_provider.dart';
import 'package:bloatguard/app/data/repositories/bloat_repository.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class MultiUserFakeProvider implements DeviceProvider {
  MultiUserFakeProvider({this.usersResult});

  final ShellResult? usersResult;
  final List<String> commands = [];
  PackageStatus _simulatedStatus = PackageStatus.enabled;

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
    if (command == 'pm list users') {
      return usersResult ??
          const ShellResult(
            exitCode: 0,
            stdout:
                'Users:\n\tUserInfo{0:Owner:4c13} running\n\tUserInfo{10:Work profile:1030}\n',
            stderr: '',
          );
    }
    if (command.startsWith('pm disable-user ')) {
      _simulatedStatus = PackageStatus.disabled;
      return const ShellResult(exitCode: 0, stdout: 'Success', stderr: '');
    }
    if (command.startsWith('pm uninstall -k ')) {
      _simulatedStatus = PackageStatus.uninstalledSystem;
      return const ShellResult(exitCode: 0, stdout: 'Success', stderr: '');
    }
    if (command.startsWith('pm uninstall ')) {
      _simulatedStatus = PackageStatus.notInstalled;
      return const ShellResult(exitCode: 0, stdout: 'Success', stderr: '');
    }
    if (command.startsWith('cmd package install-existing ') ||
        command.startsWith('pm enable ')) {
      _simulatedStatus = PackageStatus.enabled;
      return const ShellResult(exitCode: 0, stdout: 'Success', stderr: '');
    }
    if (command.startsWith('pm list packages --user 10 -e ')) {
      return ShellResult(
        exitCode: 0,
        stdout: _simulatedStatus == PackageStatus.enabled
            ? 'package:com.example.app\n'
            : '',
        stderr: '',
      );
    }
    if (command.startsWith('pm list packages --user 10 -d ')) {
      return ShellResult(
        exitCode: 0,
        stdout: _simulatedStatus == PackageStatus.disabled
            ? 'package:com.example.app\n'
            : '',
        stderr: '',
      );
    }
    if (command.startsWith('pm list packages --user 10 -u ')) {
      return ShellResult(
        exitCode: 0,
        stdout: _simulatedStatus != PackageStatus.notInstalled
            ? 'package:com.example.app\n'
            : '',
        stderr: '',
      );
    }
    if (command.startsWith('pm list packages')) {
      return const ShellResult(exitCode: 0, stdout: '', stderr: '');
    }
    if (command.startsWith('dumpsys usagestats')) {
      return const ShellResult(exitCode: 0, stdout: '', stderr: '');
    }
    return const ShellResult(exitCode: 0, stdout: 'Success', stderr: '');
  }
}

const _samplePkg = DevicePackage(
  packageName: 'com.example.app',
  name: 'Example',
  vendor: 'OEM',
  category: 'System / OEM',
  safety: SafetyLevel.recommended,
  description: 'Test',
  status: PackageStatus.enabled,
  isUserApp: false,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('parses primary and work profile users from pm list users', () async {
    final repo = BloatRepository(MultiUserFakeProvider());

    final users = await repo.fetchAndroidUsers();

    expect(users, hasLength(2));
    expect(users[0].id, 0);
    expect(users[0].name, 'Owner');
    expect(users[1].id, 10);
    expect(users[1].name, 'Work profile');
  });

  test('throws DeviceException when pm list users fails', () async {
    final repo = BloatRepository(
      MultiUserFakeProvider(
        usersResult: const ShellResult(
          exitCode: 1,
          stdout: '',
          stderr: 'Permission denied',
        ),
      ),
    );

    expect(
      () => repo.fetchAndroidUsers(),
      throwsA(
        isA<DeviceException>().having(
          (e) => e.message,
          'message',
          contains('Permission denied'),
        ),
      ),
    );
  });

  test('passes explicit --user <id> on all scan queries', () async {
    final provider = MultiUserFakeProvider();
    final repo = BloatRepository(provider);

    await repo.scanDevicePackages(includeUnlistedSystem: true, userId: 10);

    expect(provider.commands, contains('pm list packages --user 10 -e'));
    expect(provider.commands, contains('pm list packages --user 10 -d'));
    expect(provider.commands, contains('pm list packages --user 10 -3'));
    expect(provider.commands, contains('pm list packages --user 10 -s'));
    expect(provider.commands, contains('pm list packages --user 10 -u'));
  });

  test('passes explicit --user <id> on disable, uninstall, and restore', () async {
    final provider = MultiUserFakeProvider();
    final repo = BloatRepository(provider);

    await repo.performAction(_samplePkg, DebloatAction.disable, userId: 10);
    await repo.performAction(
      _samplePkg,
      DebloatAction.uninstallUser0,
      userId: 10,
    );
    await repo.performAction(
      _samplePkg,
      DebloatAction.uninstallUserApp,
      userId: 10,
    );
    await repo.performAction(
      _samplePkg.copyWith(status: PackageStatus.disabled),
      DebloatAction.restore,
      userId: 10,
    );
    await repo.performAction(
      _samplePkg.copyWith(status: PackageStatus.uninstalledSystem),
      DebloatAction.restore,
      userId: 10,
    );

    final actionCommands = provider.commands
        .where((c) => !c.startsWith('pm list packages'))
        .toList();
    expect(
      actionCommands,
      equals([
        'pm disable-user --user 10 com.example.app',
        'pm uninstall -k --user 10 com.example.app',
        'pm uninstall --user 10 com.example.app',
        'pm enable --user 10 com.example.app',
        'cmd package install-existing --user 10 com.example.app && pm enable --user 10 com.example.app',
      ]),
    );
  });

  test('rejects negative userId', () async {
    final repo = BloatRepository(MultiUserFakeProvider());

    expect(
      () => repo.scanDevicePackages(userId: -1),
      throwsA(isA<DeviceException>()),
    );
    expect(
      () => repo.performAction(_samplePkg, DebloatAction.disable, userId: -1),
      throwsA(isA<DeviceException>()),
    );
  });
}
