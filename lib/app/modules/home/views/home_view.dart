// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/widgets/shield_graphic.dart';
import '../../../data/models/bloat_entry.dart';
import '../controllers/home_controller.dart';
import 'widgets/action_confirm_dialog.dart';
import 'widgets/package_detail_sheet.dart';
import 'widgets/package_tile.dart';
import 'widgets/snapshot_sheet.dart';

class HomeView extends GetView<HomeController> {
  const HomeView({super.key});

  static const double _wideBreakpoint = 840;

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;

    return Scaffold(
      appBar: AppBar(
        title: Text('app_title'.tr),
        actions: [
          IconButton(
            tooltip: 'Snapshots',
            onPressed: () => showSnapshotSheet(context, controller: controller),
            icon: const Icon(Icons.restore_page_outlined),
          ),
          IconButton(
            tooltip: 'refresh'.tr,
            onPressed: () => controller.refreshAll(),
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: controller.openSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 12),
                Text(
                  'Scanning packages…',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          );
        }
        if (controller.errorMessage.value != null && !controller.isConnected) {
          return _ConnectionPrompt(
            message: controller.errorMessage.value!,
            isDesktop: controller.isDesktop,
            onRetry: controller.refreshAll,
            onRequestShizuku: controller.requestShizuku,
            onOpenSetup: controller.openSetupGuide,
          );
        }
        if (!controller.isConnected) {
          return _ConnectionPrompt(
            message: controller.isDesktop
                ? 'no_device_desktop'.tr
                : 'no_device_android'.tr,
            isDesktop: controller.isDesktop,
            onRetry: controller.refreshAll,
            onRequestShizuku: controller.requestShizuku,
            onOpenSetup: controller.openSetupGuide,
          );
        }

        final items = controller.filteredPackages;
        final isRecoverTab = controller.activeTab.value == 1;
        final isReadOnly = controller.isReadOnly;
        final isFailedScan = controller.scanStatus.value == ScanStatus.failed;
        if (isFailedScan) {
          return _ConnectionPrompt(
            message: controller.errorMessage.value ??
                'scan_failed_title'.tr,
            isDesktop: controller.isDesktop,
            onRetry: controller.refreshAll,
            onRequestShizuku: controller.requestShizuku,
            onOpenSetup: controller.openSetupGuide,
          );
        }
        final listPane = Column(
          children: [
            _FilterBar(controller: controller),
            const Divider(height: 1),
            if (controller.scanStatus.value == ScanStatus.partial)
              MaterialBanner(
                content: Text(
                  '${'scan_partial_readonly'.tr}\n${controller.failedQueries.map((q) => q.displayLine).join('\n')}',
                ),
                actions: [
                  TextButton(
                    onPressed: controller.refreshAll,
                    child: Text('retry'.tr),
                  ),
                ],
              )
            else if (controller.errorMessage.value != null)
              MaterialBanner(
                content: Text(controller.errorMessage.value!),
                actions: [
                  TextButton(
                    onPressed: controller.refreshAll,
                    child: Text('retry'.tr),
                  ),
                ],
              ),
            Expanded(
              child: items.isEmpty
                  ? _EmptyPackagesView(isRecoverTab: isRecoverTab)
                  : ListView.separated(
                      padding: const EdgeInsets.only(bottom: 84),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final pkg = items[index];
                        final action = controller.actionForPackage(pkg);
                        final actionLabel = _actionLabel(action);
                        final actionIcon = _actionIcon(action);
                        final isDestructive =
                            action == DebloatAction.uninstallUser0 ||
                            action == DebloatAction.uninstallUserApp;
                        return Obx(() {
                          final isSelected = controller.selectedPackages
                              .contains(pkg.packageName);
                          final iconBytes =
                              controller.appIcons[pkg.packageName];
                          return PackageTile(
                            package: pkg,
                            iconBytes: iconBytes,
                            selected: isSelected,
                            isRecoverTab: isRecoverTab,
                            actionsDisabled: isReadOnly,
                            isDestructiveAction: isDestructive,
                            actionTooltip: actionLabel,
                            actionIcon: actionIcon,
                            onTapDetails: () {
                              if (isWide) {
                                controller.focusPackage(pkg);
                              } else {
                                showPackageDetailSheet(
                                  context,
                                  package: pkg,
                                  iconBytes: iconBytes,
                                  isRecoverTab: isRecoverTab,
                                  actionsDisabled: isReadOnly,
                                  isDestructiveAction: isDestructive,
                                  actionLabel: actionLabel,
                                  actionIcon: actionIcon,
                                  onAction: () => _confirmAndRun(
                                    context,
                                    packages: [pkg],
                                    onConfirm: () =>
                                        controller.runSingleAction(pkg),
                                  ),
                                );
                              }
                            },
                            onToggleSelect: () =>
                                controller.toggleSelection(pkg),
                            onAction: () => _confirmAndRun(
                              context,
                              packages: [pkg],
                              onConfirm: () => controller.runSingleAction(pkg),
                            ),
                          );
                        });
                      },
                    ),
            ),
          ],
        );

        if (!isWide) return listPane;

        final focused = controller.focusedPackage.value ??
            (items.isNotEmpty ? items.first : null);
        return Row(
          children: [
            NavigationRail(
              selectedIndex: controller.activeTab.value,
              onDestinationSelected: controller.setTab,
              labelType: NavigationRailLabelType.all,
              destinations: [
                const NavigationRailDestination(
                  icon: Icon(Icons.apps_outlined),
                  label: Text('Apps'),
                ),
                NavigationRailDestination(
                  icon: const Icon(Icons.restore_outlined),
                  label: Text('tab_recover'.tr),
                ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(flex: 3, child: listPane),
            const VerticalDivider(width: 1),
            Expanded(
              flex: 2,
              child: focused == null
                  ? const Center(child: Text('Select an app'))
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Obx(
                        () {
                          final focusedAction =
                              controller.actionForPackage(focused);
                          return PackageDetailContent(
                            package: focused,
                            iconBytes: controller.appIcons[focused.packageName],
                            isRecoverTab: isRecoverTab,
                            actionsDisabled: isReadOnly,
                            isDestructiveAction:
                                focusedAction == DebloatAction.uninstallUser0 ||
                                focusedAction == DebloatAction.uninstallUserApp,
                            actionLabel: _actionLabel(focusedAction),
                            actionIcon: _actionIcon(focusedAction),
                            onAction: () => _confirmAndRun(
                              context,
                              packages: [focused],
                              onConfirm: () =>
                                  controller.runSingleAction(focused),
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        );
      }),
      bottomNavigationBar: isWide
          ? null
          : Obx(
              () => NavigationBar(
                selectedIndex: controller.activeTab.value,
                onDestinationSelected: controller.setTab,
                destinations: [
                  const NavigationDestination(
                    icon: Icon(Icons.apps_outlined),
                    label: 'Apps',
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.restore_outlined),
                    label: 'tab_recover'.tr,
                  ),
                ],
              ),
            ),
      floatingActionButton: Obx(() {
        final count = controller.selectedPackages.length;
        if (count == 0 || controller.isBusy.value) {
          return const SizedBox.shrink();
        }
        final tab = controller.activeTab.value;
        final targets = controller.allPackages
            .where((p) => controller.selectedPackages.contains(p.packageName))
            .toList(growable: false);

        return Card(
          elevation: 6,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'selected_count'.trParams({'count': '$count'}),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                if (tab == 1)
                  FilledButton.icon(
                    onPressed: () => _confirmAndRun(
                      context,
                      packages: targets,
                      overrideAction: DebloatAction.restore,
                      onConfirm: () => controller.runSelectedBatch(
                        overrideAction: DebloatAction.restore,
                      ),
                    ),
                    icon: const Icon(Icons.restore, size: 18),
                    label: Text('action_restore'.tr),
                  )
                else ...[
                  FilledButton.tonalIcon(
                    onPressed: () => _confirmAndRun(
                      context,
                      packages: targets,
                      overrideAction: DebloatAction.disable,
                      onConfirm: () => controller.runSelectedBatch(
                        overrideAction: DebloatAction.disable,
                      ),
                    ),
                    icon: const Icon(Icons.pause_circle_outline, size: 18),
                    label: Text('action_disable'.tr),
                  ),
                  FilledButton.icon(
                    onPressed: () => _confirmAndRun(
                      context,
                      packages: targets,
                      overrideAction: DebloatAction.uninstallUser0,
                      onConfirm: () => controller.runSelectedBatch(
                        overrideAction: DebloatAction.uninstallUser0,
                      ),
                    ),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: Text('action_uninstall'.tr),
                  ),
                ],
                IconButton(
                  tooltip: 'clear_selection'.tr,
                  onPressed: controller.clearSelection,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  String _actionLabel(DebloatAction action) {
    return switch (action) {
      DebloatAction.disable => 'action_disable'.tr,
      DebloatAction.uninstallUser0 => 'action_uninstall'.tr,
      DebloatAction.uninstallUserApp => 'action_uninstall'.tr,
      DebloatAction.restore => 'action_restore'.tr,
    };
  }

  IconData _actionIcon(DebloatAction action) {
    return switch (action) {
      DebloatAction.disable => Icons.pause_circle_outline,
      DebloatAction.uninstallUser0 => Icons.delete_outline,
      DebloatAction.uninstallUserApp => Icons.delete_outline,
      DebloatAction.restore => Icons.restore,
    };
  }

  Future<void> _confirmAndRun(
    BuildContext context, {
    required List<DevicePackage> packages,
    DebloatAction? overrideAction,
    required Future<void> Function() onConfirm,
  }) async {
    if (packages.isEmpty) return;
    final action = overrideAction ?? controller.actionForPackage(packages.first);
    final confirmed = await showActionConfirmDialog(
      context,
      packages: packages,
      action: action,
      isRecoverTab: controller.activeTab.value == 1,
    );
    if (confirmed) {
      await onConfirm();
    }
  }
}

class _EmptyPackagesView extends StatelessWidget {
  const _EmptyPackagesView({required this.isRecoverTab});

  final bool isRecoverTab;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isRecoverTab ? Icons.restore_outlined : Icons.filter_list_off,
              size: 40,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            Text(
              isRecoverTab ? 'empty_recover'.tr : 'empty_list'.tr,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.controller});

  final HomeController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final useWrap = controller.isDesktop ||
        MediaQuery.sizeOf(context).width >= HomeView._wideBreakpoint;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: controller.searchController,
            onChanged: controller.onSearchChanged,
            decoration: InputDecoration(
              hintText: 'search_hint'.tr,
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Obx(() {
            final current = controller.safetyFilter.value;
            final source = controller.sourceFilter.value;
            final isAppsTab = controller.activeTab.value == 0;
            final safetyChips = <Widget>[
              FilterChip(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                label: Text('All (${controller.activeTabCount})'),
                selected: current == null,
                onSelected: (_) => controller.setSafetyFilter(null),
              ),
              ...SafetyLevel.values.map(
                (level) {
                  final countSuffix = switch (level) {
                    SafetyLevel.recommended =>
                      ' (${controller.recommendedCount})',
                    SafetyLevel.safe => ' (${controller.safeCount})',
                    SafetyLevel.caution => ' (${controller.cautionCount})',
                    SafetyLevel.unsafe => '',
                  };
                  final shortLabel = switch (level) {
                    SafetyLevel.recommended => 'safety_recommended_short'.tr,
                    SafetyLevel.safe => 'safety_safe_short'.tr,
                    SafetyLevel.caution => 'safety_caution_short'.tr,
                    SafetyLevel.unsafe => 'safety_unsafe_short'.tr,
                  };
                  return FilterChip(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    label: Text('$shortLabel$countSuffix'),
                    selected: current == level,
                    onSelected: (_) => controller.setSafetyFilter(
                      current == level ? null : level,
                    ),
                  );
                },
              ),
            ];

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isAppsTab) ...[
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<AppSourceFilter>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: AppSourceFilter.all,
                          label: Text('All'),
                        ),
                        ButtonSegment(
                          value: AppSourceFilter.system,
                          label: Text('System'),
                        ),
                        ButtonSegment(
                          value: AppSourceFilter.user,
                          label: Text('User'),
                        ),
                      ],
                      selected: {source},
                      onSelectionChanged: (sel) {
                        if (sel.isNotEmpty) {
                          controller.setSourceFilter(sel.first);
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (useWrap)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: safetyChips,
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (var i = 0; i < safetyChips.length; i++) ...[
                          safetyChips[i],
                          if (i < safetyChips.length - 1)
                            const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    if (isAppsTab)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: controller.isReadOnly
                            ? null
                            : controller.selectRecommended,
                        icon: const Icon(Icons.done_all, size: 16),
                        label: const Text('Select Low Risk'),
                      ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: controller.isReadOnly
                          ? null
                          : controller.selectAllVisible,
                      icon: const Icon(Icons.select_all, size: 16),
                      label: const Text('Select Visible'),
                    ),
                    const Spacer(),
                    if (controller.selectedPackages.isNotEmpty)
                      TextButton(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: theme.colorScheme.onSurfaceVariant,
                        ),
                        onPressed: controller.clearSelection,
                        child: Text('clear_selection'.tr),
                      ),
                  ],
                ),
              ],
            );
          }),
        ],
      ),
    );
  }
}

class _ConnectionPrompt extends StatelessWidget {
  const _ConnectionPrompt({
    required this.message,
    required this.isDesktop,
    required this.onRetry,
    required this.onRequestShizuku,
    required this.onOpenSetup,
  });

  final String message;
  final bool isDesktop;
  final Future<void> Function() onRetry;
  final Future<void> Function() onRequestShizuku;
  final VoidCallback onOpenSetup;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ShieldPhoneGraphic(size: 100, isConnected: false),
              const SizedBox(height: 12),
              Text(
                'no_device_title'.tr,
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  if (!isDesktop)
                    FilledButton.icon(
                      onPressed: onRequestShizuku,
                      icon: const Icon(Icons.security),
                      label: Text('grant_shizuku'.tr),
                    ),
                  FilledButton.tonalIcon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh),
                    label: Text('retry'.tr),
                  ),
                  OutlinedButton.icon(
                    onPressed: onOpenSetup,
                    icon: const Icon(Icons.help_outline),
                    label: Text('setup_guide'.tr),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
