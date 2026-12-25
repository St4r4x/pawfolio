import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/tips.dart';
import '../../providers/clock_provider.dart';
import '../../providers/pets_provider.dart';
import '../../widgets/choice_chips.dart';

/// The tip of the day, then every tip about the user's pets, theme by theme.
class TipsScreen extends ConsumerStatefulWidget {
  const TipsScreen({super.key});

  @override
  ConsumerState<TipsScreen> createState() => _TipsScreenState();
}

class _TipsScreenState extends ConsumerState<TipsScreen> {
  late TipTheme _theme = _today.theme;

  Set<String> get _species => {
    for (final pet in ref.read(petsProvider).value ?? const []) pet.species,
  };

  Tip get _today => tipOfTheDay(ref.read(clockProvider)(), _species);

  @override
  Widget build(BuildContext context) {
    ref.watch(petsProvider);
    final text = Theme.of(context).textTheme;
    final today = _today;
    return Scaffold(
      appBar: AppBar(title: const Text('Conseils')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          Text('Conseil du jour', style: text.titleLarge),
          const SizedBox(height: 12),
          _TipCard(today),
          const SizedBox(height: 28),
          Text('Tous les conseils', style: text.titleLarge),
          const SizedBox(height: 8),
          ChoiceChips(
            options: {for (final theme in TipTheme.values) theme: theme.label},
            value: _theme,
            onChanged: (theme) => setState(() => _theme = theme),
          ),
          // What the season calls for comes first.
          for (final inSeason in [true, false])
            for (final tip in tips)
              if (tip != today &&
                  tip.theme == _theme &&
                  tip.suits(_species) &&
                  tip.inSeason(ref.read(clockProvider)()) == inSeason)
                Padding(padding: const EdgeInsets.only(top: 12), child: _TipCard(tip)),
          const SizedBox(height: 20),
          Text(
            "Ces conseils sont généraux et ne remplacent pas l'avis de ton véto.",
            style: text.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _TipCard extends StatelessWidget {
  const _TipCard(this.tip);

  final Tip tip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 14,
          children: [
            Icon(tip.icon, size: 24, semanticLabel: tip.theme.label),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(tip.title, style: theme.textTheme.titleMedium),
                  Text(tip.text, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
