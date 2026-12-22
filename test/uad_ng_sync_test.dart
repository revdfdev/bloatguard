import 'package:bloatguard/app/data/models/bloat_entry.dart';
import 'package:bloatguard/app/data/providers/device_provider.dart';
import 'package:bloatguard/app/data/providers/uad_ng_provider.dart';
import 'package:bloatguard/app/data/repositories/bloat_repository.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _StubUadNgProvider extends UadNgProvider {
  _StubUadNgProvider({this.rawJson, this.error, this.responses});

  final String? rawJson;
  final Object? error;
  final List<String>? responses;
  int _index = 0;

  @override
  Future<UadNgSyncResult> fetchCatalog({
    Map<String, BloatCatalogEntry> bundledByPkg = const {},
  }) async {
    if (error != null) throw error!;
    final body = responses != null ? responses![_index++] : rawJson!;
    return UadNgSyncResult(
      entries: parseUadNgJson(
        body,
        sourceVersion: '2026-12-22',
        bundledByPkg: bundledByPkg,
      ),
      sourceVersion: '2026-12-22',
    );
  }
}

class _NoopDeviceProvider implements DeviceProvider {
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

const _sampleUadJson = '''
{
  "com.facebook.appmanager": {
    "list": "Oem",
    "description": "Facebook background updater.",
    "dependencies": ["com.facebook.services"],
    "neededBy": [],
    "removal": "Recommended"
  },
  "com.example.uncertain": {
    "list": "Oem",
    "description": "Not sure what this does.",
    "dependencies": [],
    "neededBy": ["com.example.launcher"],
    "removal": "Advanced"
  },
  "com.example.expert": {
    "list": "Aosp",
    "description": "Needed for some features.",
    "dependencies": [],
    "neededBy": [],
    "removal": "Expert"
  },
  "com.example.unsafe": {
    "list": "Aosp",
    "description": "Breaks boot.",
    "dependencies": [],
    "neededBy": [],
    "removal": "Unsafe"
  }
}
''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('maps UAD-ng tiers, dependencies, neededBy, and uncertainty flags', () {
    final entries = parseUadNgJson(
      _sampleUadJson,
      sourceVersion: '2026-12-22',
      bundledByPkg: const {
        'com.facebook.appmanager': BloatCatalogEntry(
          packageName: 'com.facebook.appmanager',
          name: 'Meta App Manager',
          vendor: 'OEM',
          category: 'System / OEM',
          safety: SafetyLevel.recommended,
          description: 'Bundled',
          alternative: 'Aurora Store',
        ),
      },
    );

    expect(entries, hasLength(4));

    final fb = entries.firstWhere(
      (e) => e.packageName == 'com.facebook.appmanager',
    );
    expect(fb.name, 'Meta App Manager');
    expect(fb.alternative, 'Aurora Store');
    expect(fb.safety, SafetyLevel.recommended);
    expect(fb.confidence, ConfidenceLevel.conditional);
    expect(fb.source, 'uad-ng');
    expect(fb.sourceVersion, '2026-12-22');
    expect(fb.dependencies, ['com.facebook.services']);

    final uncertain = entries.firstWhere(
      (e) => e.packageName == 'com.example.uncertain',
    );
    expect(uncertain.safety, SafetyLevel.safe);
    expect(uncertain.confidence, ConfidenceLevel.unverified);
    expect(uncertain.description, contains('Needed by: com.example.launcher'));

    expect(
      entries.firstWhere((e) => e.packageName == 'com.example.expert').safety,
      SafetyLevel.caution,
    );
    expect(
      entries.firstWhere((e) => e.packageName == 'com.example.unsafe').safety,
      SafetyLevel.unsafe,
    );
  });

  test('rejects invalid or empty UAD-ng JSON', () {
    expect(
      () => parseUadNgJson('[]', sourceVersion: '2026-12-22'),
      throwsFormatException,
    );
    expect(
      () => parseUadNgJson('{}', sourceVersion: '2026-12-22'),
      throwsFormatException,
    );
  });

  test('syncUadNgCatalog replaces active catalog and preserves bundled fallback on failure', () async {
    final repo = BloatRepository(
      _NoopDeviceProvider(),
      uadNgProvider: _StubUadNgProvider(rawJson: _sampleUadJson),
    );

    final bundled = await repo.loadCatalog();
    expect(bundled.length, greaterThan(1000));
    expect(repo.catalogSourceLabel.value, contains('Bundled'));

    final synced = await repo.syncUadNgCatalog();
    expect(synced.entries, hasLength(4));
    expect(repo.catalogSourceLabel.value, 'UAD-ng (2026-12-22, 4 entries)');
    expect(await repo.loadCatalog(), hasLength(4));

    final failingRepo = BloatRepository(
      _NoopDeviceProvider(),
      uadNgProvider: _StubUadNgProvider(error: const FormatException('offline')),
    );
    final before = await failingRepo.loadCatalog();
    await expectLater(
      failingRepo.syncUadNgCatalog(),
      throwsA(isA<FormatException>()),
    );
    expect(await failingRepo.loadCatalog(), hasLength(before.length));
  });

  test('repeated syncUadNgCatalog calls preserve original bundled names and alternatives', () async {
    const withoutFb = '''
{
  "com.example.other": {
    "list": "Oem",
    "description": "Other package.",
    "dependencies": [],
    "neededBy": [],
    "removal": "Recommended"
  }
}
''';
    final repo = BloatRepository(
      _NoopDeviceProvider(),
      uadNgProvider: _StubUadNgProvider(
        responses: [withoutFb, _sampleUadJson],
      ),
    );

    final bundledFb = (await repo.loadCatalog()).firstWhere(
      (e) => e.packageName == 'com.facebook.appmanager',
    );
    final first = await repo.syncUadNgCatalog();
    expect(
      first.entries.any((e) => e.packageName == 'com.facebook.appmanager'),
      isFalse,
    );

    final second = await repo.syncUadNgCatalog();
    final fb = second.entries.firstWhere(
      (e) => e.packageName == 'com.facebook.appmanager',
    );
    expect(fb.name, bundledFb.name);
    expect(fb.alternative, bundledFb.alternative);
  });
}
