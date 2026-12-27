import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../error_message.dart';
import '../providers/outbox_provider.dart';
import '../providers/pets_provider.dart';
import 'deletion.dart';
import 'inline_error.dart';
import 'pet_avatar.dart';
import 'quick_action.dart';

/// Opens [form], a widget built on [AppFormSheet], from the bottom of the
/// screen. Returns whether it was saved.
Future<bool> showFormSheet(BuildContext context, Widget form) async =>
    await showModalBottomSheet<bool>(
      context: context,
      // Above the navigation bar, not wedged on top of it.
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => form,
    ) ??
    false;

/// Below this height, a header and a button that stay in view would leave no
/// room to see the field being filled in.
const _minHeightForPinnedButton = 480.0;

/// The frame every form shares: a title, the fields, and a save button that
/// stays in view. Saving closes the sheet; a failure is explained inside it.
///
/// What else can be done, such as deleting, is in a menu at the top: a thumb on its way to
/// the save button never meets it.
class AppFormSheet extends ConsumerStatefulWidget {
  const AppFormSheet({
    required this.title,
    required this.fields,
    required this.validate,
    required this.onSave,
    this.petId,
    this.action = 'Enregistrer',
    this.deletion,
    this.actions = const [],
    this.note,
    super.key,
  });

  final String title;

  /// The pet this is about, shown next to the title.
  final String? petId;
  final List<Widget> fields;

  /// Says what is missing, or null when the form can be saved.
  final String? Function() validate;

  /// Receives the app's provider container rather than closing over a `ref`: with
  /// documents to send, saving can outlast the sheet.
  final Future<void> Function(ProviderContainer container) onSave;

  /// The save button's label.
  final String action;

  /// How to delete what is being changed. Null for something new.
  final Deletion? deletion;

  /// What else can be done, before deleting.
  final List<QuickAction> actions;

  /// Said at the end of the menu, such as why deleting isn't in it.
  final String? note;

  @override
  ConsumerState<AppFormSheet> createState() => _AppFormSheetState();
}

class _AppFormSheetState extends ConsumerState<AppFormSheet> {
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    final problem = widget.validate();
    setState(() {
      _error = problem;
      _saving = problem == null;
    });
    if (problem != null) return;
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final waiting = container.read(waitingProvider);
    try {
      await widget.onSave(container);
      if (container.read(waitingProvider) > waiting) {
        messenger
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(
              content: Text("C'est noté sur ce téléphone. L'envoi se fera dès qu'il y aura du réseau."),
            ),
          );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      final message = errorMessage(error);
      if (mounted) {
        setState(() {
          _error = message;
          _saving = false;
        });
      } else {
        // The sheet was closed in the meantime: say that nothing was saved.
        messenger.showSnackBar(SnackBar(content: Text('${widget.title} : $message')));
      }
    }
  }

  Future<void> _delete(Deletion deletion) async {
    // Looked up before the sheet closes: "Annuler" is still on screen after
    // this widget, and even the pet's page, are gone.
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await deletion.run(messenger, container);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = errorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final roomLeft = MediaQuery.sizeOf(context).height - keyboard;
    final pinned =
        roomLeft >= MediaQuery.textScalerOf(context).scale(_minHeightForPinnedButton);

    // One structure for both cases: rebuilding a different one as the keyboard
    // opens would take the focus away from the field, and close the keyboard.
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        max(keyboard, MediaQuery.viewPaddingOf(context).bottom) + 16,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: pinned ? constraints.maxHeight : double.infinity),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(
                  title: widget.title,
                  petId: widget.petId,
                  actions: [
                    ...widget.actions,
                    if (widget.deletion case final deletion?)
                      QuickAction(
                        deletion.destructive ? Icons.delete_outline : Icons.undo,
                        deletion.label,
                        () => _delete(deletion),
                        destructive: deletion.destructive,
                      ),
                  ],
                  note: widget.note,
                  enabled: !_saving,
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 18,
                      children: widget.fields,
                    ),
                  ),
                ),
                if (_error != null) InlineError(_error!),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Un instant…' : widget.action),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({
    required this.title,
    required this.petId,
    required this.actions,
    required this.note,
    required this.enabled,
  });

  final String title;
  final String? petId;
  final List<QuickAction> actions;
  final String? note;

  /// Whether nothing is being saved or deleted already.
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final pet = petId == null
        ? null
        : ref.watch(petsProvider).value?.where((pet) => pet.id == petId).firstOrNull;
    return Row(
      children: [
        if (pet != null) ...[
          PetAvatar(species: pet.species, radius: 22, photoUrl: pet.photoUrl),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleLarge),
              if (pet != null) Text(pet.name, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        if (actions.isNotEmpty || note != null)
          PopupMenuButton<QuickAction>(
            icon: const Icon(Icons.more_horiz),
            tooltip: "Plus d'actions",
            enabled: enabled,
            onSelected: (action) => action.run(),
            itemBuilder: (_) => [
              for (final action in actions)
                PopupMenuItem(
                  value: action,
                  child: Row(
                    spacing: 12,
                    children: [
                      Icon(
                        action.icon,
                        size: 20,
                        color: action.destructive ? theme.colorScheme.error : null,
                      ),
                      Flexible(
                        child: Text(
                          action.label,
                          style: action.destructive
                              ? TextStyle(color: theme.colorScheme.error)
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              if (note case final note?)
                PopupMenuItem(
                  enabled: false,
                  child: Text(note, style: theme.textTheme.bodySmall),
                ),
            ],
          ),
        IconButton(
          icon: const Icon(Icons.close, size: 20),
          tooltip: 'Fermer',
          style: IconButton.styleFrom(
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            foregroundColor: theme.colorScheme.onSurface,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
