import 'package:bloatguard/app/core/translations/app_translations.dart';
import 'package:bloatguard/app/data/models/bloat_entry.dart';
import 'package:bloatguard/app/modules/home/views/widgets/action_confirm_dialog.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

DevicePackage _pkg(
  int index, {
  SafetyLevel safety = SafetyLevel.recommended,
  bool isUserApp = false,
  PackageStatus status = PackageStatus.enabled,
}) {
  return DevicePackage(
    packageName: 'com.example.pkg$index',
    name: 'App $index',
    vendor: isUserApp ? 'User Installed' : 'OEM',
    category: isUserApp ? 'User Apps' : 'System / OEM',
    safety: safety,
    description: 'Test package $index',
    status: status,
    isUserApp: isUserApp,
  );
}

Widget _host({
  required List<DevicePackage> packages,
  required DebloatAction action,
  required void Function(bool result) onResult,
  bool isRecoverTab = false,
}) {
  return GetMaterialApp(
    translations: AppTranslations(),
    locale: const Locale('en', 'US'),
    home: Scaffold(
      body: Builder(
        builder: (context) => ElevatedButton(
          onPressed: () async {
            final ok = await showActionConfirmDialog(
              context,
              packages: packages,
              action: action,
              isRecoverTab: isRecoverTab,
            );
            onResult(ok);
          },
          child: const Text('Open'),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('returns false without opening dialog when packages is empty', (
    tester,
  ) async {
    bool? result;
    await tester.pumpWidget(
      _host(
        packages: const [],
        action: DebloatAction.disable,
        onResult: (r) => result = r,
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(result, isFalse);
  });

  testWidgets('shows full scrollable list and counts for more than 8 packages', (
    tester,
  ) async {
    final packages = [
      for (var i = 0; i < 12; i++)
        _pkg(
          i,
          safety: i < 6
              ? SafetyLevel.recommended
              : (i < 10 ? SafetyLevel.safe : SafetyLevel.caution),
          isUserApp: i >= 9,
        ),
    ];

    bool? result;
    await tester.pumpWidget(
      _host(
        packages: packages,
        action: DebloatAction.disable,
        onResult: (r) => result = r,
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.textContaining('12 package(s)'), findsOneWidget);
    expect(find.text('System: 9'), findsOneWidget);
    expect(find.text('User: 3'), findsOneWidget);
    expect(find.text('Recommended: 6'), findsOneWidget);
    expect(find.text('Safe to Remove: 4'), findsOneWidget);
    expect(find.text('Caution: 2'), findsOneWidget);
    expect(find.textContaining('...and'), findsNothing);

    final listFinder = find.byType(ListView);
    expect(listFinder, findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('App 11'),
      200,
      scrollable: find.descendant(
        of: listFinder,
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('App 11'), findsOneWidget);
    expect(find.text('com.example.pkg11'), findsOneWidget);

    await tester.tap(find.text('Disable 12'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('gates bulk uninstall behind an explicit acknowledgment checkbox', (
    tester,
  ) async {
    final packages = [
      _pkg(1, isUserApp: false),
      _pkg(2, isUserApp: true),
    ];

    bool? result;
    await tester.pumpWidget(
      _host(
        packages: packages,
        action: DebloatAction.uninstallUser0,
        onResult: (r) => result = r,
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.textContaining('pm uninstall -k --user 0'), findsOneWidget);
    expect(find.textContaining('permanently uninstalled'), findsOneWidget);

    final proceedFinder = find.widgetWithText(FilledButton, 'Uninstall 2');
    expect(tester.widget<FilledButton>(proceedFinder).onPressed, isNull);

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();

    expect(tester.widget<FilledButton>(proceedFinder).onPressed, isNotNull);

    await tester.tap(proceedFinder);
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('does not require checkbox for single uninstall or restore', (
    tester,
  ) async {
    bool? result;
    await tester.pumpWidget(
      _host(
        packages: [_pkg(1, isUserApp: false)],
        action: DebloatAction.uninstallUser0,
        onResult: (r) => result = r,
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.byType(Checkbox), findsNothing);
    final proceedFinder = find.widgetWithText(FilledButton, 'Uninstall 1');
    expect(tester.widget<FilledButton>(proceedFinder).onPressed, isNotNull);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });
}
