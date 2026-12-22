import 'package:bloatguard/app/data/models/bloat_entry.dart';
import 'package:bloatguard/app/data/models/package_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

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

void main() {
  test('round-trips a sorted deterministic snapshot from a complete scan', () {
    final scan = ScanResult(
      status: ScanStatus.complete,
      failedQueries: const [],
      packages: [
        _pkg('com.z.disabled', PackageStatus.disabled),
        _pkg('com.a.disabled', PackageStatus.disabled),
        _pkg('com.b.removed', PackageStatus.uninstalledSystem),
        _pkg('com.c.enabled', PackageStatus.enabled),
      ],
    );

    final snapshot = PackageSnapshot.fromScan(
      scan,
      userId: 0,
      device: const DeviceInfo(
        manufacturer: 'OnePlus',
        model: 'AC2001',
        androidVersion: '12',
        buildId: 'F.24',
        backendLabel: 'ADB',
      ),
      createdAt: DateTime.utc(2026, 12, 22, 10, 0),
    );

    final parsed = PackageSnapshot.fromJsonString(snapshot.toJsonString());
    expect(parsed.version, PackageSnapshot.currentVersion);
    expect(parsed.userId, 0);
    expect(parsed.deviceModel, 'OnePlus AC2001');
    expect(parsed.androidVersion, '12');
    expect(parsed.disabled, ['com.a.disabled', 'com.z.disabled']);
    expect(parsed.uninstalledSystem, ['com.b.removed']);
  });

  test('refuses to create or diff snapshot using an incomplete scan', () {
    const partial = ScanResult(
      status: ScanStatus.partial,
      packages: [],
      failedQueries: [
        FailedQuery(command: 'pm list packages -d', exitCode: 1, message: 'err'),
      ],
    );

    expect(
      () => PackageSnapshot.fromScan(partial, userId: 0),
      throwsStateError,
    );

    const snapshot = PackageSnapshot(
      version: 1,
      createdAt: '2026-12-22T10:00:00.000Z',
      userId: 0,
      disabled: [],
      uninstalledSystem: [],
    );
    expect(
      () => diffSnapshot(snapshot, partial, currentUserId: 0),
      throwsStateError,
    );
  });

  test('rejects unsupported versions, bad package names, and overlaps', () {
    expect(
      () => PackageSnapshot.fromJsonString(
        '{"version": 99, "createdAt": "2026-12-22T00:00:00Z", "userId": 0, "disabled": [], "uninstalledSystem": []}',
      ),
      throwsFormatException,
    );
    expect(
      () => PackageSnapshot.fromJsonString(
        '{"version": 1, "createdAt": "2026-12-22T00:00:00Z", "userId": 0, "disabled": ["com.bad;rm -rf /"], "uninstalledSystem": []}',
      ),
      throwsFormatException,
    );
    expect(
      () => PackageSnapshot.fromJsonString(
        '{"version": 1, "createdAt": "2026-12-22T00:00:00Z", "userId": 0, "disabled": ["com.dup"], "uninstalledSystem": ["com.dup"]}',
      ),
      throwsFormatException,
    );
  });

  test('computes restore, disable, uninstall, missing, and user mismatch', () {
    const snapshot = PackageSnapshot(
      version: 1,
      createdAt: '2026-12-22T10:00:00.000Z',
      userId: 10,
      disabled: ['com.keep.disabled', 'com.need.disable', 'com.missing.app'],
      uninstalledSystem: ['com.need.uninstall'],
    );
    final current = ScanResult(
      status: ScanStatus.complete,
      failedQueries: const [],
      packages: [
        _pkg('com.keep.disabled', PackageStatus.disabled),
        _pkg('com.need.disable', PackageStatus.enabled),
        _pkg('com.need.uninstall', PackageStatus.enabled),
        _pkg('com.need.restore', PackageStatus.disabled),
      ],
    );

    final diff = diffSnapshot(snapshot, current, currentUserId: 0);

    expect(diff.userMismatch, isTrue);
    expect(diff.toDisable.map((p) => p.packageName), ['com.need.disable']);
    expect(diff.toUninstall.map((p) => p.packageName), ['com.need.uninstall']);
    expect(diff.toRestore.map((p) => p.packageName), ['com.need.restore']);
    expect(diff.missingOnDevice, ['com.missing.app']);
    expect(diff.isEmpty, isFalse);
  });
}
