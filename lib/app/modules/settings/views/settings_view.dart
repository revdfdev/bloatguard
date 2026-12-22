// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/theme/theme_service.dart';
import '../../../data/models/bloat_entry.dart';
import '../../../routes/app_routes.dart';
import '../controllers/settings_controller.dart';

class SettingsView extends GetView<SettingsController> {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        children: [
          _SectionHeader(title: 'Appearance', theme: theme),
          Obx(() {
            final svc = ThemeService.to;
            final label = svc.isFollowingSystem
                ? 'Follow System (${svc.currentInfo.name})'
                : svc.currentInfo.name;
            return ListTile(
              leading: const Icon(Icons.palette_outlined),
              title: const Text('Theme Studio'),
              subtitle: Text(label),
              onTap: () => Get.toNamed(AppRoutes.themes),
            );
          }),
          const Divider(),
          _SectionHeader(title: 'Connection & Device', theme: theme),
          Obx(() {
            final state = controller.backendState;
            return ListTile(
              leading: Icon(
                controller.isDesktop ? Icons.usb : Icons.security,
              ),
              title: Text(controller.isDesktop ? 'ADB Connection' : 'Shizuku'),
              subtitle: Text(_backendSummary(state, controller.isDesktop)),
              trailing: controller.isDesktop
                  ? null
                  : TextButton(
                      onPressed: controller.openShizuku,
                      child: Text('open_shizuku'.tr),
                    ),
              onTap: controller.connectOrRefresh,
            );
          }),
          Obx(() {
            final info = controller.deviceInfo;
            return ListTile(
              leading: const Icon(Icons.phone_android_outlined),
              title: const Text('Connected Device'),
              subtitle: Text(
                info == null
                    ? 'No device connected'
                    : '${info.displayTitle}\nBuild: ${info.buildId}',
              ),
              isThreeLine: info != null,
            );
          }),
          if (controller.isDesktop)
            Obx(() {
              final serials = controller.availableSerials;
              if (serials.length <= 1) return const SizedBox.shrink();
              return ListTile(
                leading: const Icon(Icons.devices_other),
                title: const Text('Target ADB Serial'),
                subtitle: DropdownButton<String>(
                  value: controller.selectedSerial,
                  isExpanded: true,
                  isDense: true,
                  underline: const SizedBox.shrink(),
                  items: serials
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) controller.selectSerial(val);
                  },
                ),
              );
            }),
          const Divider(),
          _SectionHeader(title: 'Behaviour', theme: theme),
          Obx(
            () => SwitchListTile(
              secondary: const Icon(Icons.delete_sweep_outlined),
              title: const Text('Uninstall system bloat for user 0'),
              subtitle: Text(
                controller.useUninstallForSystem
                    ? 'On: Uninstall for user 0 (data kept)'
                    : 'Off: Disable and keep data (safer)',
              ),
              value: controller.useUninstallForSystem,
              onChanged: controller.toggleUninstallMode,
            ),
          ),
          Obx(
            () => SwitchListTile(
              secondary: const Icon(Icons.visibility_outlined),
              title: const Text('Show unlisted system packages'),
              subtitle: const Text('Include system apps outside the catalog'),
              value: controller.showUnlistedSystem,
              onChanged: controller.toggleShowUnlistedSystem,
            ),
          ),
          const Divider(),
          _SectionHeader(title: 'Catalog', theme: theme),
          if (controller.canSyncCatalog)
            Obx(
              () => ListTile(
                leading: controller.isSyncingCatalog.value
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync_outlined),
                title: const Text('Sync UAD-ng package list'),
                subtitle: Text(controller.catalogSourceLabel),
                onTap: controller.isSyncingCatalog.value
                    ? null
                    : controller.syncCatalog,
              ),
            ),
          const Divider(),
          _SectionHeader(title: 'Help', theme: theme),
          ListTile(
            leading: const Icon(Icons.help_outline),
            title: Text('setup_guide'.tr),
            subtitle: const Text('Connection steps and flag guide'),
            onTap: controller.openSetupGuide,
          ),
        ],
      ),
    );
  }

  String _backendSummary(BackendState state, bool isDesktop) {
    if (isDesktop) {
      return state == BackendState.connected
          ? 'Connected via ADB. Tap to refresh.'
          : 'No authorized ADB device detected. Tap to retry.';
    }
    return switch (state) {
      BackendState.notInstalled => 'Not installed. Tap to get Shizuku.',
      BackendState.notRunning =>
        'Installed, but not started. Open Shizuku and start it.',
      BackendState.tooOld => 'This Shizuku is too old. Update it.',
      BackendState.notAllowed => 'Running. Tap to allow BloatGuard to use it.',
      BackendState.connecting => 'Connecting…',
      BackendState.connected => 'Connected, with shell (adb) access',
      BackendState.adbDisconnected => 'Disconnected',
    };
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.theme});

  final String title;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Text(
        title,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
