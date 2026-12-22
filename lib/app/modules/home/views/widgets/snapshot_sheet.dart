import 'package:flutter/services.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../data/models/bloat_entry.dart';
import '../../../../data/models/package_snapshot.dart';
import '../../controllers/home_controller.dart';
import 'action_confirm_dialog.dart';

Future<void> showSnapshotSheet(
  BuildContext context, {
  required HomeController controller,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        24 +
            MediaQuery.viewPaddingOf(ctx).bottom +
            MediaQuery.viewInsetsOf(ctx).bottom,
      ),
      child: _SnapshotSheetContent(controller: controller),
    ),
  );
}

class _SnapshotSheetContent extends StatefulWidget {
  const _SnapshotSheetContent({required this.controller});

  final HomeController controller;

  @override
  State<_SnapshotSheetContent> createState() => _SnapshotSheetContentState();
}

class _SnapshotSheetContentState extends State<_SnapshotSheetContent> {
  final TextEditingController _inputController = TextEditingController();
  String? _errorText;
  String? _statusMessage;
  SnapshotDiff? _diff;

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  Future<void> _exportSnapshot() async {
    setState(() {
      _errorText = null;
      _statusMessage = null;
    });
    try {
      final snapshot = widget.controller.buildCurrentSnapshot();
      await Clipboard.setData(ClipboardData(text: snapshot.toJsonString()));
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Copied snapshot: ${snapshot.disabled.length} disabled, ${snapshot.uninstalledSystem.length} uninstalled.';
      });
    } on StateError catch (e) {
      if (!mounted) return;
      setState(() => _errorText = e.message);
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || text.isEmpty || !mounted) return;
    setState(() {
      _inputController.text = text;
      _errorText = null;
      _statusMessage = null;
      _diff = null;
    });
  }

  void _previewDiff() {
    final raw = _inputController.text.trim();
    if (raw.isEmpty) {
      setState(() {
        _errorText = 'Paste a snapshot JSON first.';
        _diff = null;
      });
      return;
    }
    try {
      final snapshot = PackageSnapshot.fromJsonString(raw);
      final diff = widget.controller.previewSnapshotDiff(snapshot);
      setState(() {
        _errorText = null;
        _statusMessage = null;
        _diff = diff;
      });
    } on FormatException catch (e) {
      setState(() {
        _errorText = 'Invalid snapshot: ${e.message}';
        _diff = null;
      });
    } on StateError catch (e) {
      setState(() {
        _errorText = e.message;
        _diff = null;
      });
    }
  }

  Future<void> _applyAction(
    List<DevicePackage> targets,
    DebloatAction action,
  ) async {
    final confirmed = await showActionConfirmDialog(
      context,
      packages: targets,
      action: action,
      isRecoverTab: action == DebloatAction.restore,
    );
    if (!confirmed || !mounted) return;
    Navigator.of(context).pop();
    await widget.controller.applySnapshotTargets(targets, action);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Obx(() {
      final readOnly = widget.controller.isReadOnly;
      final busy = widget.controller.isBusy.value;
      final disabled = readOnly || busy;
      final diff = _diff;

      return SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Snapshots',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Save disabled and removed package states as JSON to re-apply after an OTA update or roll back.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (readOnly) ...[
              const SizedBox(height: 10),
              Text(
                'Snapshot export and apply are disabled until all package queries succeed.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Card(
              color: theme.colorScheme.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Export current state',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
                        onPressed: disabled ? null : _exportSnapshot,
                        icon: const Icon(Icons.copy_outlined),
                        label: const Text('Copy current snapshot JSON'),
                      ),
                    ),
                    if (_statusMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _statusMessage!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Restore or re-apply from JSON',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: disabled ? null : _pasteFromClipboard,
                  icon: const Icon(Icons.paste, size: 16),
                  label: const Text('Paste'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _inputController,
              maxLines: 4,
              minLines: 3,
              enabled: !disabled,
              style: theme.textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
              ),
              decoration: InputDecoration(
                hintText: '{"version": 1, "userId": 0, ...}',
                border: const OutlineInputBorder(),
                errorText: _errorText,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: disabled ? null : _previewDiff,
                icon: const Icon(Icons.compare_arrows),
                label: const Text('Preview diff'),
              ),
            ),
            if (diff != null) ...[
              const SizedBox(height: 12),
              if (diff.userMismatch)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Warning: snapshot user ID does not match the current user (0).',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              if (diff.isEmpty)
                Text(
                  'Device already matches this snapshot.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (diff.toDisable.isNotEmpty)
                      FilledButton.tonalIcon(
                        onPressed: () => _applyAction(
                          diff.toDisable,
                          DebloatAction.disable,
                        ),
                        icon: const Icon(Icons.pause_circle_outline, size: 18),
                        label: Text('Disable ${diff.toDisable.length}'),
                      ),
                    if (diff.toUninstall.isNotEmpty)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: theme.colorScheme.error,
                          foregroundColor: theme.colorScheme.onError,
                        ),
                        onPressed: () => _applyAction(
                          diff.toUninstall,
                          DebloatAction.uninstallUser0,
                        ),
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: Text('Uninstall ${diff.toUninstall.length}'),
                      ),
                    if (diff.toRestore.isNotEmpty)
                      FilledButton.icon(
                        onPressed: () => _applyAction(
                          diff.toRestore,
                          DebloatAction.restore,
                        ),
                        icon: const Icon(Icons.restore, size: 18),
                        label: Text('Restore ${diff.toRestore.length}'),
                      ),
                  ],
                ),
              if (diff.missingOnDevice.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  '${diff.missingOnDevice.length} package(s) from snapshot are not present on this device.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ],
        ),
      );
    });
  }
}
