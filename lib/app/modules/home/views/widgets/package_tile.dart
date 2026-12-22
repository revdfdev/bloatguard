import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../../data/models/bloat_entry.dart';
import 'safety_badge.dart';

class PackageAvatar extends StatelessWidget {
  const PackageAvatar({
    super.key,
    required this.package,
    this.iconBytes,
    this.radius = 18,
  });

  final DevicePackage package;
  final Uint8List? iconBytes;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (iconBytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius * 0.45),
        child: Image.memory(
          iconBytes!,
          width: radius * 2,
          height: radius * 2,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
      );
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: theme.colorScheme.surfaceContainerHighest,
      child: Icon(
        iconForPackage(package),
        size: radius * 1.05,
        color: theme.colorScheme.primary,
      ),
    );
  }
}

/// Resolves a meaningful icon for known app categories and package names.
IconData iconForPackage(DevicePackage package) {
  final pkg = package.packageName.toLowerCase();
  if (pkg.contains('youtube.music') || pkg.contains('player')) {
    return Icons.music_note_outlined;
  }
  if (pkg.contains('youtube') || pkg.contains('video')) {
    return Icons.play_circle_outline;
  }
  if (pkg.contains('maps')) return Icons.map_outlined;
  if (pkg.contains('photos') || pkg.contains('gallery')) {
    return Icons.photo_library_outlined;
  }
  if (pkg.contains('.gm') || pkg.contains('mail')) return Icons.mail_outline;
  if (pkg.contains('docs') || pkg.contains('cloud') || pkg.contains('skydrive')) {
    return Icons.cloud_outlined;
  }
  if (pkg.contains('dialer') || pkg.contains('phone')) {
    return Icons.phone_outlined;
  }
  if (pkg.contains('messaging') || pkg.contains('sms')) {
    return Icons.sms_outlined;
  }
  if (pkg.contains('inputmethod') || pkg.contains('keyboard')) {
    return Icons.keyboard_outlined;
  }
  if (pkg.contains('calendar')) return Icons.calendar_today_outlined;
  if (pkg.contains('contacts')) return Icons.contacts_outlined;
  if (pkg.contains('calculator')) return Icons.calculate_outlined;
  if (pkg.contains('deskclock') || pkg.contains('clock')) {
    return Icons.alarm_outlined;
  }
  if (pkg.contains('camera')) return Icons.camera_alt_outlined;
  if (pkg.contains('launcher')) return Icons.home_outlined;
  if (pkg.contains('browser') || pkg.contains('chrome')) {
    return Icons.public_outlined;
  }
  if (pkg.contains('game')) return Icons.sports_esports_outlined;
  if (pkg.contains('pay') || pkg.contains('paisa')) {
    return Icons.payments_outlined;
  }
  if (pkg.contains('verifier') ||
      pkg.contains('safety') ||
      pkg.contains('permission')) {
    return Icons.security_outlined;
  }
  if (package.category == 'Telemetry') return Icons.analytics_outlined;
  if (package.isUserApp) return Icons.apps_rounded;
  return Icons.android_rounded;
}

class PackageTile extends StatelessWidget {
  const PackageTile({
    super.key,
    required this.package,
    this.iconBytes,
    required this.selected,
    required this.isRecoverTab,
    this.actionsDisabled = false,
    this.isDestructiveAction = false,
    required this.actionTooltip,
    required this.actionIcon,
    required this.onTapDetails,
    required this.onToggleSelect,
    required this.onAction,
  });

  final DevicePackage package;
  final Uint8List? iconBytes;
  final bool selected;
  final bool isRecoverTab;
  final bool actionsDisabled;
  final bool isDestructiveAction;
  final String actionTooltip;
  final IconData actionIcon;
  final VoidCallback onTapDetails;
  final VoidCallback onToggleSelect;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isBlocked =
        actionsDisabled || (package.safety == SafetyLevel.unsafe && !isRecoverTab);

    return Material(
      color: selected
          ? theme.colorScheme.primary.withValues(alpha: 0.08)
          : Colors.transparent,
      child: InkWell(
        onTap: onTapDetails,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Checkbox(
                value: selected,
                visualDensity: VisualDensity.compact,
                onChanged: isBlocked ? null : (_) => onToggleSelect(),
              ),
              PackageAvatar(package: package, iconBytes: iconBytes),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      package.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      package.packageName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SafetyBadge(safety: package.safety, compact: true),
                        if (isRecoverTab)
                          _MetaPill(
                            label: package.status ==
                                    PackageStatus.uninstalledSystem
                                ? 'Uninstalled'
                                : 'Disabled',
                          )
                        else if (package.isUserApp)
                          const _MetaPill(label: 'User'),
                        if (package.alternative != null)
                          Tooltip(
                            message: 'Alternative: ${package.alternative}',
                            child: Icon(
                              Icons.swap_horiz_rounded,
                              size: 15,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                tooltip: actionTooltip,
                style: isDestructiveAction && !isBlocked
                    ? IconButton.styleFrom(
                        backgroundColor:
                            theme.colorScheme.error.withValues(alpha: 0.16),
                        foregroundColor: theme.colorScheme.error,
                      )
                    : null,
                onPressed: isBlocked ? null : onAction,
                icon: Icon(actionIcon, size: 19),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
