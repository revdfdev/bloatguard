import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../data/models/bloat_entry.dart';
import 'package_tile.dart';
import 'safety_badge.dart';

class PackageDetailContent extends StatelessWidget {
  const PackageDetailContent({
    super.key,
    required this.package,
    this.iconBytes,
    required this.isRecoverTab,
    this.actionsDisabled = false,
    this.isDestructiveAction = false,
    required this.actionLabel,
    required this.actionIcon,
    required this.onAction,
  });

  final DevicePackage package;
  final Uint8List? iconBytes;
  final bool isRecoverTab;
  final bool actionsDisabled;
  final bool isDestructiveAction;
  final String actionLabel;
  final IconData actionIcon;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUnsafe = package.safety == SafetyLevel.unsafe && !isRecoverTab;
    final isBlocked = actionsDisabled || isUnsafe;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            PackageAvatar(
              package: package,
              iconBytes: iconBytes,
              radius: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    package.name,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SelectableText(
                    package.packageName,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFamily: 'monospace',
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            SafetyBadge(safety: package.safety),
            if (isRecoverTab)
              Chip(
                label: Text(
                  package.status == PackageStatus.uninstalledSystem
                      ? 'Uninstalled'
                      : 'Disabled',
                ),
                visualDensity: VisualDensity.compact,
              )
            else if (package.isUserApp)
              const Chip(
                label: Text('User App'),
                visualDensity: VisualDensity.compact,
              ),
            Chip(
              label: Text(package.confidence.translationKey.tr),
              visualDensity: VisualDensity.compact,
            ),
            if (package.source != null)
              Chip(
                label: Text(
                  package.sourceVersion != null
                      ? '${package.source} (${package.sourceVersion})'
                      : package.source!,
                ),
                visualDensity: VisualDensity.compact,
              ),
            Chip(
              label: Text(package.vendor),
              visualDensity: VisualDensity.compact,
            ),
            if (package.category != package.vendor)
              Chip(
                label: Text(package.category),
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          package.description,
          style: theme.textTheme.bodyMedium,
        ),
        if (package.dependencies.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            'Dependencies: ${package.dependencies.join(', ')}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (package.androidVersions.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'Android versions: ${package.androidVersions.join(', ')}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (package.testedDevices.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'Tested devices: ${package.testedDevices.join(', ')}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (package.alternative != null) ...[
          const SizedBox(height: 12),
          Card(
            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
            child: ListTile(
              dense: true,
              leading: Icon(
                Icons.swap_horiz_rounded,
                color: theme.colorScheme.primary,
              ),
              title: const Text('Recommended FOSS Alternative'),
              subtitle: Text(package.alternative!),
            ),
          ),
        ],
        if (package.lastUsedLabel != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                Icons.history,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  package.lastUsedLabel!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: isDestructiveAction && !isBlocked
                ? FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.error,
                    foregroundColor: theme.colorScheme.onError,
                  )
                : null,
            onPressed: isBlocked ? null : onAction,
            icon: Icon(actionIcon),
            label: Text(
              isUnsafe
                  ? 'unsafe_blocked'.tr
                  : (actionsDisabled ? 'scan_readonly_button'.tr : actionLabel),
            ),
          ),
        ),
      ],
    );
  }
}

void showPackageDetailSheet(
  BuildContext context, {
  required DevicePackage package,
  Uint8List? iconBytes,
  required bool isRecoverTab,
  bool actionsDisabled = false,
  bool isDestructiveAction = false,
  required String actionLabel,
  required IconData actionIcon,
  required VoidCallback onAction,
}) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        24 + MediaQuery.viewPaddingOf(ctx).bottom,
      ),
      child: PackageDetailContent(
        package: package,
        iconBytes: iconBytes,
        isRecoverTab: isRecoverTab,
        actionsDisabled: actionsDisabled,
        isDestructiveAction: isDestructiveAction,
        actionLabel: actionLabel,
        actionIcon: actionIcon,
        onAction: () {
          Navigator.of(ctx).pop();
          onAction();
        },
      ),
    ),
  );
}
