import 'package:bloatguard/app/data/models/bloat_entry.dart';
import 'package:bloatguard/app/data/providers/device_provider.dart';
import 'package:bloatguard/app/data/repositories/bloat_repository.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class VerifyingFakeProvider implements DeviceProvider {
  VerifyingFakeProvider({
    this.actionResult = const ShellResult(
      exitCode: 0,
      stdout: 'Success',
      stderr: '',
    ),
    this.enabled = const {},
    this.disabled = const {},
    this.allWithUninstalled = const {},
    this.failingQuery,
  });

  final ShellResult actionResult;
  final Set<String> enabled;
  final Set<String> disabled;
  final Set<String> allWithUninstalled;
  final String? failingQuery;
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
    if (failingQuery != null && command == failingQuery) {
      return const ShellResult(
        exitCode: 1,
        stdout: '',
        stderr: 'query failed',
      );
    }
    if (command.startsWith('pm list packages --user 0 -e ')) {
      final filter = command.split(' ').last;
      return ShellResult(
        exitCode: 0,
        stdout: enabled
            .where((p) => p.contains(filter))
            .map((p) => 'package:$p')
            .join('\n'),
        stderr: '',
      );
    }
    if (command.startsWith('pm list packages --user 0 -d ')) {
      final filter = command.split(' ').last;
      return ShellResult(
        exitCode: 0,
        stdout: disabled
            .where((p) => p.contains(filter))
            .map((p) => 'package:$p')
            .join('\n'),
        stderr: '',
      );
    }
    if (command.startsWith('pm list packages --user 0 -u ')) {
      final filter = command.split(' ').last;
      return ShellResult(
        exitCode: 0,
        stdout: allWithUninstalled
            .where((p) => p.contains(filter))
            .map((p) => 'package:$p')
            .join('\n'),
        stderr: '',
      );
    }
    return actionResult;
  }
}

const _sysPkg = DevicePackage(
  packageName: 'com.foo.bar',
  name: 'Bar',
  vendor: 'OEM',
  category: 'System / OEM',
  safety: SafetyLevel.recommended,
  description: 'Test',
  status: PackageStatus.enabled,
  isUserApp: false,
);

void main() {
  test('succeeds when disable is reflected in disabled packages list', () async {
    final provider = VerifyingFakeProvider(
      disabled: {'com.foo.bar'},
      allWithUninstalled: {'com.foo.bar'},
    );
    final repo = BloatRepository(provider);

    await repo.performAction(_sysPkg, DebloatAction.disable);

    expect(provider.commands.first, 'pm disable-user --user 0 com.foo.bar');
  });

  test('fails when disable exits 0 but package remains enabled', () async {
    final provider = VerifyingFakeProvider(
      enabled: {'com.foo.bar'},
      allWithUninstalled: {'com.foo.bar'},
    );
    final repo = BloatRepository(provider);

    expect(
      () => repo.performAction(_sysPkg, DebloatAction.disable),
      throwsA(
        isA<DeviceException>().having(
          (e) => e.message,
          'message',
          allOf(contains('enabled'), contains('disabled')),
        ),
      ),
    );
  });

  test('does not falsely match prefix package names during verification', () async {
    final provider = VerifyingFakeProvider(
      enabled: {'com.foo.bar.overlay'},
      allWithUninstalled: {'com.foo.bar.overlay'},
    );
    final repo = BloatRepository(provider);

    expect(
      () => repo.performAction(
        _sysPkg.copyWith(status: PackageStatus.disabled),
        DebloatAction.restore,
      ),
      throwsA(
        isA<DeviceException>().having(
          (e) => e.message,
          'message',
          contains('notInstalled'),
        ),
      ),
    );
  });

  test('verifies uninstallUser0 removes package from enabled/disabled while keeping -u', () async {
    final provider = VerifyingFakeProvider(
      allWithUninstalled: {'com.foo.bar'},
    );
    final repo = BloatRepository(provider);

    await repo.performAction(_sysPkg, DebloatAction.uninstallUser0);
    expect(provider.commands.first, 'pm uninstall -k --user 0 com.foo.bar');
  });

  test('fails when restore exits 0 but verification query fails', () async {
    final provider = VerifyingFakeProvider(
      enabled: {'com.foo.bar'},
      failingQuery: 'pm list packages --user 0 -e com.foo.bar',
    );
    final repo = BloatRepository(provider);

    expect(
      () => repo.performAction(
        _sysPkg.copyWith(status: PackageStatus.uninstalledSystem),
        DebloatAction.restore,
      ),
      throwsA(
        isA<DeviceException>().having(
          (e) => e.message,
          'message',
          contains('verify state'),
        ),
      ),
    );
  });

  test('verifies uninstallUserApp removes package from -u as well', () async {
    final provider = VerifyingFakeProvider(
      allWithUninstalled: {'com.foo.bar'},
    );
    final repo = BloatRepository(provider);

    expect(
      () => repo.performAction(_sysPkg, DebloatAction.uninstallUserApp),
      throwsA(
        isA<DeviceException>().having(
          (e) => e.message,
          'message',
          allOf(contains('uninstalledSystem'), contains('notInstalled')),
        ),
      ),
    );
  });
}
