import 'package:flutter/material.dart';

import 'large_text.dart';

/// Something known about a pet, under its name: "Allergies", then "Poulet".
class Fact {
  const Fact(this.label, this.value, {this.trailing});

  final String label;
  final String value;

  /// A button about it, at the end.
  final Widget? trailing;

  /// Whether it needs the whole width: half of it holds two short lines.
  bool get isWide => trailing != null || value.length > 26 || value.contains('\n');
}

/// Facts two by two, or one under the other when text is enlarged.
class FactGrid extends StatelessWidget {
  const FactGrid(this.facts, {super.key});

  final List<Fact> facts;

  @override
  Widget build(BuildContext context) {
    final rows = <List<Fact>>[];
    for (final fact in facts) {
      final last = rows.lastOrNull;
      if (!fact.isWide && last?.length == 1 && !last!.first.isWide && !usesLargeText(context)) {
        last.add(fact);
      } else {
        rows.add([fact]);
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        for (final row in rows)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [
              for (final fact in row) Expanded(child: _FactText(fact)),
            ],
          ),
      ],
    );
  }
}

class _FactText extends StatelessWidget {
  const _FactText(this.fact);

  final Fact fact;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final said = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Text(fact.label, style: text.bodySmall), Text(fact.value, style: text.titleMedium)],
    );
    return fact.trailing == null
        ? said
        : Row(children: [Expanded(child: said), fact.trailing!]);
  }
}
