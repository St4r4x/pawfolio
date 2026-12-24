import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../date_only.dart';
import '../../../error_message.dart';
import '../../../models/vaccination.dart';
import '../../../providers/reminders_provider.dart';
import '../../../providers/vaccinations_provider.dart';
import '../../../theme.dart';
import '../../../widgets/delete_record_button.dart';
import '../../../widgets/empty_state.dart';
import '../../../widgets/inline_error.dart';
import '../../../widgets/load_error.dart';
import '../../../widgets/record_leading_icon.dart';
import '../../../widgets/reminder_date_tile.dart';

class VaccinationsTab extends ConsumerWidget {
  const VaccinationsTab({required this.petId, super.key});

  final String petId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vaccinationsAsync = ref.watch(vaccinationsProvider(petId));

    return Scaffold(
      body: vaccinationsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => LoadError(
          error: error,
          onRetry: () => ref.invalidate(vaccinationsProvider(petId)),
        ),
        data: (vaccinations) => vaccinations.isEmpty
            ? EmptyState(
                illustration: SvgPicture.asset(
                  'assets/illustrations/no_vaccinations.svg',
                  colorFilter: const ColorFilter.mode(
                    AppColors.muted,
                    BlendMode.srcIn,
                  ),
                ),
                title: 'Aucun vaccin enregistré',
                subtitle:
                    'Ajoute le premier vaccin avec le bouton + ci-dessous.',
              )
            : ListView.builder(
                itemCount: vaccinations.length,
                itemBuilder: (context, index) {
                  final vaccination = vaccinations[index];
                  final nextDue = vaccination.nextDueDate;
                  return ListTile(
                    leading: const RecordLeadingIcon(
                      icon: Icons.vaccines,
                      color: AppColors.accentPositive,
                    ),
                    title: Text(vaccination.name),
                    subtitle: Text(
                      'Fait le ${dateOnly(vaccination.dateAdministered)}'
                      '${nextDue != null ? ' · rappel le ${dateOnly(nextDue)}' : ''}',
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.edit),
                      onPressed: () => _showAddVaccinationSheet(
                        context,
                        ref,
                        existing: vaccination,
                      ),
                    ),
                  );
                },
              ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddVaccinationSheet(context, ref),
        child: const Icon(Icons.add),
      ),
    );
  }

  void _showAddVaccinationSheet(
    BuildContext context,
    WidgetRef ref, {
    Vaccination? existing,
  }) {
    final nameController = TextEditingController(text: existing?.name ?? '');
    DateTime dateAdministered = existing?.dateAdministered ?? DateTime.now();
    DateTime? nextDueDate = existing?.nextDueDate;
    String? saveError;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
        ),
        child: StatefulBuilder(
          builder: (sheetContext, setState) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Nom du vaccin'),
              ),
              ListTile(
                title: Text('Administré le ${dateOnly(dateAdministered)}'),
                trailing: const Icon(Icons.calendar_today),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: sheetContext,
                    initialDate: dateAdministered,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) setState(() => dateAdministered = picked);
                },
              ),
              ReminderDateTile(
                date: nextDueDate,
                onChanged: (date) => setState(() => nextDueDate = date),
              ),
              if (saveError != null) InlineError(saveError!),
              FilledButton(
                onPressed: () async {
                  if (nameController.text.trim().isEmpty) return;
                  try {
                    if (existing == null) {
                      await ref
                          .read(vaccinationsRepositoryProvider)
                          .create(
                            Vaccination(
                              id: '',
                              petId: petId,
                              name: nameController.text.trim(),
                              dateAdministered: dateAdministered,
                              nextDueDate: nextDueDate,
                            ),
                          );
                    } else {
                      await ref
                          .read(vaccinationsRepositoryProvider)
                          .update(
                            Vaccination(
                              id: existing.id,
                              petId: petId,
                              name: nameController.text.trim(),
                              dateAdministered: dateAdministered,
                              nextDueDate: nextDueDate,
                              notes: existing.notes,
                            ),
                          );
                    }
                    ref.invalidate(vaccinationsProvider(petId));
                    ref.invalidate(upcomingRemindersProvider);
                    if (sheetContext.mounted) Navigator.of(sheetContext).pop();
                  } catch (error) {
                    if (sheetContext.mounted) {
                      setState(() => saveError = errorMessage(error));
                    }
                  }
                },
                child: Text(existing == null ? 'Ajouter' : 'Enregistrer'),
              ),
              if (existing != null)
                DeleteRecordButton(
                  deletedMessage: 'Vaccin supprimé',
                  onDelete: (container) =>
                      container.read(vaccinationsRepositoryProvider).delete(existing.id),
                  onRestore: (container) =>
                      container.read(vaccinationsRepositoryProvider).create(existing),
                  refreshes: [
                    vaccinationsProvider(petId),
                    upcomingRemindersProvider,
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
