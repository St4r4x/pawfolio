import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../error_message.dart';
import '../providers/push_provider.dart';

/// Turns notifications on or off in a browser that can receive them.
class PushTile extends ConsumerStatefulWidget {
  const PushTile({this.onClose, super.key});

  /// Adds a cross that hides the tile, instead of the switch.
  final VoidCallback? onClose;

  @override
  ConsumerState<PushTile> createState() => _PushTileState();
}

class _PushTileState extends ConsumerState<PushTile> {
  bool _busy = false;

  Future<void> _change({required bool wanted}) async {
    final messenger = ScaffoldMessenger.of(context);
    final push = ref.read(pushProvider.notifier);
    setState(() => _busy = true);
    try {
      if (!wanted) return await push.stop();
      // The home page takes this tile away as soon as it is settled.
      final said = switch (await push.start()) {
        PushState.on => "C'est noté : Pawfolio te préviendra le moment venu.",
        PushState.blocked => 'Tu peux changer d\'avis dans les réglages du téléphone.',
        _ => null,
      };
      if (said != null) messenger.showSnackBar(SnackBar(content: Text(said)));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(pushProvider).value ?? PushState.off;
    final isOn = state == PushState.on;
    final isBlocked = state == PushState.blocked;
    final icon = _busy
        ? const SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(switch (state) {
            PushState.on => Icons.notifications_active_outlined,
            PushState.blocked => Icons.notifications_off_outlined,
            _ => Icons.notifications_outlined,
          });
    final subtitle = Text(switch (state) {
      PushState.on => 'Ce téléphone te prévient, même Pawfolio fermé',
      PushState.blocked =>
        'Autorise-les dans les réglages du téléphone : Notifications, puis Pawfolio',
      _ => 'Pour que ce téléphone te prévienne, même Pawfolio fermé',
    });
    if (isBlocked || widget.onClose != null) {
      return ListTile(
        enabled: !_busy,
        leading: icon,
        title: Text(isBlocked ? 'Notifications bloquées' : 'Recevoir les rappels'),
        subtitle: subtitle,
        trailing: switch (widget.onClose) {
          final onClose? => IconButton(
            icon: const Icon(Icons.close, size: 20),
            tooltip: 'Ne plus proposer',
            onPressed: onClose,
          ),
          null => null,
        },
        onTap: isBlocked ? null : () => _change(wanted: true),
      );
    }
    return SwitchListTile(
      secondary: icon,
      title: const Text('Recevoir les rappels'),
      subtitle: subtitle,
      value: isOn,
      onChanged: _busy ? null : (wanted) => _change(wanted: wanted),
    );
  }
}
