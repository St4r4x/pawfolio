import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../album.dart';
import '../../../data/foods.dart';
import '../../../formatting.dart';
import '../../../models/pet.dart';
import '../../../pet_tag.dart';
import '../../../providers/clock_provider.dart';
import '../../../providers/pet_records_provider.dart';
import '../../../providers/sittings_provider.dart';
import '../../../sittings.dart';
import '../../../spending.dart';
import '../../../travel.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/large_text.dart';
import '../../../widgets/line_end.dart';
import '../../../widgets/record_tile.dart';
import '../../../widgets/section_title.dart';
import '../care_sheet_form.dart';

/// One that doesn't open a page opens a form.
typedef _Tool = ({
  IconData icon,
  String label,
  String? detail,
  bool opensPage,
  VoidCallback open,
});

/// What is looked for now and then, three by three: papers, money, and what to get ready.
class PetTools extends ConsumerWidget {
  const PetTools({required this.pet, required this.records, super.key});

  final Pet pet;
  final PetRecords records;

  static const _perRow = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void open(String path) => context.push('/pets/${pet.id}/$path');
    final now = ref.watch(clockProvider)();
    final spending = spendingOf(records, now: now);
    // Out of reach, there is still a new one to prepare.
    final sitting = sittingsOf(
      ref.watch(sittingsProvider).value ?? const [],
      pet.id,
      now: now,
    ).firstOrNull;
    // Their question marks stay with the last word: alone on a line, one would look lost.
    final tools = <_Tool>[
      (
        icon: Icons.folder_open_outlined,
        label: 'Documents',
        detail: switch (papersIn(records.documents).length) {
          0 => null,
          1 => '1 fichier',
          final count => '$count fichiers',
        },
        opensPage: true,
        open: () => open('documents'),
      ),
      if (!pet.isInMemory || spending.isNotEmpty)
        (
          icon: Icons.savings_outlined,
          label: 'Dépenses',
          detail: switch (spending.firstOrNull?.date.year) {
            final year? =>
              // To the cent, on the page it leads to.
              '${priceLabel(totalOf([for (final it in spending) if (it.date.year == year) it.price]).roundToDouble())} '
                  'en $year',
            null => null,
          },
          opensPage: true,
          open: () => open('depenses'),
        ),
      if (!pet.isInMemory && foodSpecies.contains(pet.species))
        (
          icon: Icons.restaurant_outlined,
          label: 'Peut-il en manger\u00A0?',
          detail: null,
          opensPage: true,
          open: () => context.push('/aliments?espece=${pet.species}'),
        ),
      if (!pet.isInMemory)
        (
          icon: Icons.house_outlined,
          label: 'Faire garder',
          detail: switch (sitting) {
            null => null,
            final sitting => sitting.statusLabel(now: now),
          },
          opensPage: false,
          open: () => showFormSheet(context, CareSheetForm(pet: pet, sitting: sitting)),
        ),
      if (canCheckTravel(pet))
        (
          icon: Icons.luggage_outlined,
          label: 'Prêt à voyager\u00A0?',
          detail: null,
          opensPage: true,
          open: () => open('voyage'),
        ),
      if (canWearTag(pet))
        (
          icon: Icons.qr_code_2,
          label: 'QR code pour sa médaille',
          detail: null,
          opensPage: true,
          open: () => open('medaille'),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Pratique'),
        // A row that isn't full would look like something is missing.
        if (usesLargeText(context) || tools.length < _perRow)
          TileCard(
            tiles: [
              for (final (:icon, :label, :detail, :opensPage, :open) in tools)
                ListTile(
                  leading: Icon(icon),
                  title: Text(label),
                  subtitle: detail == null ? null : Text(detail),
                  trailing: opensPage ? const LineEnd.page() : null,
                  onTap: open,
                ),
            ],
          )
        else
          Column(
            spacing: 10,
            children: [
              for (var i = 0; i < tools.length; i += _perRow)
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 10,
                    children: [
                      for (var j = i; j < i + _perRow; j++)
                        Expanded(
                          child: j < tools.length ? _ToolTile(tools[j]) : const SizedBox.shrink(),
                        ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _ToolTile extends StatelessWidget {
  const _ToolTile(this.tool);

  final _Tool tool;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (:icon, :label, :detail, opensPage: _, :open) = tool;
    return Card(
      child: InkWell(
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 14, 6, 12),
          child: Column(
            spacing: 6,
            children: [
              Icon(icon, size: 24),
              Column(
                children: [
                  Text(label, style: text.titleSmall, textAlign: TextAlign.center),
                  if (detail != null)
                    Text(detail, style: text.bodySmall, textAlign: TextAlign.center),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
