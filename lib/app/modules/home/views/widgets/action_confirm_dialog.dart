// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../data/models/bloat_entry.dart';
import 'safety_badge.dart';

bool _isUninstallAction(DebloatAction action) =>
    action == DebloatAction.uninstallUser0 ||
    action == DebloatAction.uninstallUserApp;

Future<bool> showActionConfirmDialog(
  BuildContext context, {
  required List<DevicePackage> packages,
  required DebloatAction action,
  required bool isRecoverTab,
}) async {
  if (packages.isEmpty) return false;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => _ActionConfirmDialog(
      packages: packages,
      action: action,
      isRecoverTab: isRecoverTab,
    ),
  );
  return confirmed == true;
}

class _ActionConfirmDialog extends StatefulWidget {
  const _ActionConfirmDialog({
    required this.packages,
    required this.action,
    required this.isRecoverTab,
  });

  final List<DevicePackage> packages;
  final DebloatAction action;
  final bool isRecoverTab;

  @override
  State<_ActionConfirmDialog> createState() => _ActionConfirmDialogState();
}

class _ActionConfirmDialogState extends State<_ActionConfirmDialog> {
  bool _acknowledgedBulkUninstall = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final packages = widget.packages;
    final action = widget.action;
    final isUninstall = _isUninstallAction(action);
    final requiresCheckbox = isUninstall && packages.length > 1;
    final hasCaution =
        packages.any((p) => p.safety == SafetyLevel.caution) &&
        !widget.isRecoverTab;

    final systemCount = packages.where((p) => !p.isUserApp).length;
    final userCount = packages.length - systemCount;
    final safetyCounts = <SafetyLevel, int>{};
    for (final pkg in packages) {
      safetyCounts[pkg.safety] = (safetyCounts[pkg.safety] ?? 0) + 1;
    }

    final actionLabel = switch (action) {
      DebloatAction.disable => 'action_disable'.tr,
      DebloatAction.uninstallUser0 => 'action_uninstall'.tr,
      DebloatAction.uninstallUserApp => 'action_uninstall'.tr,
      DebloatAction.restore => 'action_restore'.tr,
    };

    final consequence = switch (action) {
      DebloatAction.disable => 'confirm_desc_disable'.tr,
      DebloatAction.restore => 'confirm_desc_restore'.tr,
      DebloatAction.uninstallUser0 || DebloatAction.uninstallUserApp => [
          if (systemCount > 0) 'confirm_desc_uninstall_system'.tr,
          if (userCount > 0) 'confirm_desc_uninstall_user'.tr,
        ].join(' '),
    };

    final canProceed = !requiresCheckbox || _acknowledgedBulkUninstall;

    return AlertDialog(
      title: Text('$actionLabel ${packages.length} package(s)'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(consequence, style: theme.textTheme.bodySmall),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (systemCount > 0)
                    _CountChip(label: 'System: $systemCount'),
                  if (userCount > 0) _CountChip(label: 'User: $userCount'),
                  for (final level in SafetyLevel.values)
                    if ((safetyCounts[level] ?? 0) > 0)
                      _CountChip(
                        label: '${level.translationKey.tr}: ${safetyCounts[level]}',
                      ),
                ],
              ),
              if (hasCaution) ...[
                const SizedBox(height: 10),
                Text(
                  'Caution: install and set a replacement app first.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              const Divider(height: 1),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: (MediaQuery.sizeOf(context).height * 0.35)
                      .clamp(120.0, 280.0),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: packages.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, index) {
                    final p = packages[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  p.packageName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontFamily: 'monospace',
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          SafetyBadge(safety: p.safety, compact: true),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const Divider(height: 1),
              if (requiresCheckbox) ...[
                const SizedBox(height: 4),
                CheckboxListTile(
                  value: _acknowledgedBulkUninstall,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  dense: true,
                  title: Text(
                    'confirm_bulk_uninstall_ack'.tr,
                    style: theme.textTheme.bodySmall,
                  ),
                  onChanged: (value) => setState(
                    () => _acknowledgedBulkUninstall = value ?? false,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text('confirm_cancel'.tr),
        ),
        FilledButton(
          style: isUninstall
              ? FilledButton.styleFrom(
                  backgroundColor: theme.colorScheme.error,
                  foregroundColor: theme.colorScheme.onError,
                )
              : null,
          onPressed: canProceed ? () => Navigator.of(context).pop(true) : null,
          child: Text('$actionLabel ${packages.length}'),
        ),
      ],
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(label, style: theme.textTheme.labelSmall),
    );
  }
}
