// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/l10n/locale_provider.dart';
import 'update_check.dart';

/// The bar at the top of the main window announcing a new version (TODO
/// T8, Python `check_version` info bar): „Download“ opens the asset of the
/// platform, the close button dismisses this version.
class UpdateBanner extends ConsumerWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final release = ref.watch(updateProvider.select((s) => s.available));
    if (release == null) return const SizedBox.shrink();
    final notifier = ref.read(updateProvider.notifier);
    final cs = Theme.of(context).colorScheme;
    final l = context.l10n;
    return Material(
      key: const ValueKey('update-banner'),
      color: cs.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        child: Row(children: [
          Icon(Icons.system_update_alt, size: 18, color: cs.onSecondaryContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l.updateAvailable(release.version.toString()),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: cs.onSecondaryContainer),
            ),
          ),
          TextButton(
            key: const ValueKey('update-download'),
            onPressed: () => launchUrl(
                Uri.parse(notifier.downloadUrl(release)),
                mode: LaunchMode.externalApplication),
            child: Text(l.updateDownload),
          ),
          IconButton(
            key: const ValueKey('update-close'),
            tooltip: l.close,
            iconSize: 18,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close),
            onPressed: notifier.dismiss,
          ),
        ]),
      ),
    );
  }
}

/// The „Updates“ section of the appearance dialog: automatic check, test
/// versions and „Check now“ with its result. Empty where updates are not
/// checked (iOS, web).
class UpdateSettingsSection extends ConsumerStatefulWidget {
  const UpdateSettingsSection({super.key, this.heading});

  final TextStyle? heading;

  @override
  ConsumerState<UpdateSettingsSection> createState() =>
      _UpdateSettingsSectionState();
}

class _UpdateSettingsSectionState extends ConsumerState<UpdateSettingsSection> {
  UpdateCheckResult? _result;

  Future<void> _checkNow() async {
    setState(() => _result = null);
    final result = await ref.read(updateProvider.notifier).checkNow();
    if (mounted) setState(() => _result = result);
  }

  @override
  Widget build(BuildContext context) {
    final notifier = ref.read(updateProvider.notifier);
    if (!notifier.supported) return const SizedBox.shrink();
    final state = ref.watch(updateProvider);
    final l = context.l10n;
    final cs = Theme.of(context).colorScheme;
    final result = switch (_result) {
      UpdateCheckResult.available when state.available != null =>
        l.updateAvailable(state.available!.version.toString()),
      UpdateCheckResult.none => l.updateNone,
      UpdateCheckResult.failed => l.updateCheckFailed,
      _ => null,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
          child: Text(l.updates, style: widget.heading),
        ),
        SwitchListTile(
          key: const ValueKey('update-check-enabled'),
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          title: Text(l.updateCheck),
          value: state.enabled,
          onChanged: notifier.setEnabled,
        ),
        SwitchListTile(
          key: const ValueKey('update-include-beta'),
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          title: Text(l.updateIncludeBeta),
          value: state.includeBeta,
          onChanged: notifier.setIncludeBeta,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Wrap(
            spacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton(
                key: const ValueKey('update-check-now'),
                onPressed: state.checking ? null : _checkNow,
                child: Text(l.updateCheckNow),
              ),
              if (state.checking)
                const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
              else if (result != null)
                Text(result,
                    key: const ValueKey('update-check-result'),
                    style: TextStyle(fontSize: 12, color: cs.outline)),
            ],
          ),
        ),
      ],
    );
  }
}
