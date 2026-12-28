import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../error_message.dart';
import '../../formatting.dart';
import '../../models/pet.dart';
import '../../models/sitter_sheet.dart';
import '../../providers/clock_provider.dart';
import '../../providers/sittings_provider.dart';
import '../../widgets/emergency_button.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/fact_grid.dart';
import '../../widgets/load_error.dart';
import '../../widgets/pet_avatar.dart';
import '../../widgets/record_tile.dart';
import '../../widgets/skeleton.dart';
import 'sitter_actions.dart';
import 'widgets/help_section.dart';
import 'widgets/today_card.dart';

/// What the link of a stay opens, for someone who has neither the app nor an account: what to
/// do today, how each pet lives, and whom to call.
class SitterScreen extends ConsumerWidget {
  const SitterScreen({required this.secret, this.isPreview = false, super.key});

  /// What the link ends with.
  final String secret;

  /// Whether the household is looking at what it sent. Nothing can be ticked.
  final bool isPreview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sheet = ref.watch(sitterSheetProvider(secret));
    return switch (sheet) {
      AsyncValue(:final value?) => _Stay(
        value,
        secret: secret,
        isPreview: isPreview,
        // What was loaded before still stands.
        failure: sheet.hasError && !sheet.isLoading ? sheet.error : null,
      ),
      AsyncValue(hasValue: true) => const _Message(
        child: EmptyState(
          illustration: Icon(Icons.link_off, size: 64),
          title: 'Ce lien ne marche plus',
          subtitle:
              "La garde est finie, ou l'accès a été arrêté. Demande un nouveau lien à la personne "
              "qui t'a envoyé celui-ci.",
        ),
      ),
      AsyncError(:final error) => _Message(
        child: LoadError(
          error: error,
          onRetry: () => ref.invalidate(sitterSheetProvider(secret)),
        ),
      ),
      _ => _Message(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Skeleton.list(lines: 4),
        ),
      ),
    };
  }
}

/// The page while there is nothing to read on it.
class _Message extends StatelessWidget {
  const _Message({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pawfolio')),
    body: child,
  );
}

class _Stay extends ConsumerStatefulWidget {
  const _Stay(this.sheet, {required this.secret, required this.isPreview, required this.failure});

  final SitterSheet sheet;
  final String secret;
  final bool isPreview;

  /// Why what is shown may be out of date.
  final Object? failure;

  @override
  ConsumerState<_Stay> createState() => _StayState();
}

class _StayState extends ConsumerState<_Stay> {
  final _help = GlobalKey();

  void _showHelp() {
    final help = _help.currentContext;
    if (help == null) return;
    Scrollable.ensureVisible(
      help,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 300),
    );
  }

  /// "Tu gardes Rex et Mia pour Camille, du 26 déc. au 2 janv. 2027."
  String _about(DateTime now) {
    final SitterSheet(:host, :from, :until, :pets) = widget.sheet;
    final names = listLabel([for (final it in pets) it.pet.name]);
    final days = daysUntil(until, now: from) == 0
        ? 'le ${shortDate(from)}'
        : 'du ${dayMonth(from)} au ${shortDate(until)}';
    return 'Tu gardes $names${host == null ? '' : ' pour $host'}, $days.';
  }

  @override
  Widget build(BuildContext context) {
    final sheet = widget.sheet;
    final now = ref.watch(clockProvider)();
    final theme = Theme.of(context);
    final hasBegun = sheet.hasBegun(now: now);
    final muted = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    return Scaffold(
      appBar: AppBar(
        title: Text(listLabel([for (final it in sheet.pets) it.pet.name])),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 20),
            child: EmergencyButton(onPressed: _showHelp),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(sitterSheetProvider(widget.secret).future),
        // All at once, for the button above to find what is at the end.
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.isPreview) ...[
                _Notice(
                  Icons.visibility_outlined,
                  'Voici ce que voit ${sheet.sitter}. Ici, les boutons ne notent rien.',
                ),
                const SizedBox(height: 16),
              ],
              Semantics(
                header: true,
                child: Text('Bonjour ${sheet.sitter}', style: theme.textTheme.headlineMedium),
              ),
              const SizedBox(height: 2),
              Text(_about(now), style: muted),
              if (widget.failure case final failure?) ...[
                const SizedBox(height: 16),
                _Notice(Icons.cloud_off_outlined, errorMessage(failure)),
              ],
              if (!hasBegun) ...[
                const SizedBox(height: 16),
                _Notice(
                  Icons.event_outlined,
                  'Ça commence ${weekdayDate(sheet.from)}. Ce jour-là, tu pourras cocher ici ce '
                  'qui est fait.',
                ),
              ],
              for (final it in sheet.pets)
                _PetSection(
                  it,
                  sheet: sheet,
                  secret: widget.secret,
                  isPreview: widget.isPreview,
                  now: now,
                ),
              HelpSection(sheet, secret: widget.secret, key: _help),
              const SizedBox(height: 28),
              Text(
                'Ce lien marche jusqu\'au ${shortDate(sheet.until)} inclus. Garde-le pour toi : qui '
                "l'a peut ouvrir cette page.",
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Something to know before reading the rest.
class _Notice extends StatelessWidget {
  const _Notice(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [Icon(icon), Expanded(child: Text(text))],
      ),
    ),
  );
}

/// One of the pets: what to do for it today, then what to know about it.
class _PetSection extends StatelessWidget {
  const _PetSection(
    this.it, {
    required this.sheet,
    required this.secret,
    required this.isPreview,
    required this.now,
  });

  final PetInCare it;
  final SitterSheet sheet;
  final String secret;
  final bool isPreview;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final PetInCare(:pet) = it;
    final description = petDescription(pet, now: now);
    final tasks = it.tasksOf(sheet, now: now);
    final facts = [
      if (pet.allergies case final allergies?) Fact('Allergies', allergies),
      if (pet.conditions case final conditions?) Fact('Maladies chroniques', conditions),
      if (pet.care.meals case final meals?) Fact('Ses repas', meals),
      if (pet.care.habits case final habits?) Fact('Habitudes et consignes', habits),
      if (pet.microchip case final microchip?) Fact('Puce', microchipLabel(microchip)),
      if (pet.tattoo case final tattoo?) Fact('Tatouage', tattoo),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            spacing: 14,
            children: [
              PetAvatar(species: pet.species, radius: 28, photoUrl: pet.photoUrl),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(pet.name, style: theme.textTheme.titleLarge),
                    ),
                    if (description.isNotEmpty)
                      Text(description, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          if (sheet.hasBegun(now: now))
            TodayCard(
              it,
              secret: secret,
              names: {sitterId: isPreview ? sheet.sitter : 'toi'},
              isPreview: isPreview,
            ),
          if (facts.isNotEmpty)
            Card(child: Padding(padding: const EdgeInsets.all(16), child: FactGrid(facts))),
          if (tasks.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                header: true,
                child: Text('Prévu pendant la garde', style: theme.textTheme.titleMedium),
              ),
            ),
            TileCard(
              tiles: [
                for (final task in tasks)
                  ListTile(
                    title: Text(task.label),
                    subtitle: Text([task.when, ?task.notes].join('\n')),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
