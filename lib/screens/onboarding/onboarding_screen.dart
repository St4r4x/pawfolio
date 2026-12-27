import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../error_message.dart';
import '../../models/pet.dart';
import '../../motion.dart';
import '../../providers/account_provider.dart';
import '../../providers/current_user_id_provider.dart';
import '../../providers/pets_provider.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/birth_field.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/breed_field.dart';
import '../../widgets/inline_error.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/pet_avatar.dart';
import '../../widgets/pet_photo_field.dart';
import '../../widgets/species_picker.dart';
import '../../widgets/submit_button.dart';
import '../records/vaccination_form.dart';

const _stepCount = 3;

/// What a new user sees first: their first name, their first pet, then its last
/// vaccine, so that the app has something to say from the start. All can be skipped.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _step = 0;
  late final _firstName = TextEditingController(
    text: ref.read(accountRepositoryProvider).googleFirstName,
  );
  final _petName = TextEditingController();
  final _breed = TextEditingController();
  String _species = 'dog';
  Birth? _birth;
  String? _photoUrl;

  /// Once it is created: there is no going back to the previous steps then.
  Pet? _pet;

  /// Whether its last vaccine was added.
  bool _vaccinated = false;

  /// How many pets were added before the one at hand.
  int _others = 0;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _firstName.dispose();
    _petName.dispose();
    _breed.dispose();
    super.dispose();
  }

  void _goTo(int step) {
    FocusScope.of(context).unfocus();
    setState(() {
      _step = step;
      _error = null;
    });
  }

  /// Runs [task] without waiting for it, nor bothering the user if it fails:
  /// neither a first name nor having seen these pages is worth blocking anyone.
  Future<void> _tryTo(Future<void> Function() task) async {
    try {
      await task();
    } catch (error) {
      debugPrint('Could not save the welcome pages: $error');
    }
  }

  void _saveFirstName() {
    final firstName = _firstName.text.trim();
    final account = ref.read(accountRepositoryProvider);
    if (firstName.isNotEmpty) _tryTo(() => account.setFirstName(firstName));
    _goTo(1);
  }

  void _markSeen() {
    final account = ref.read(accountRepositoryProvider);
    ref.read(onboardingSeenProvider.notifier).markSeen(ref.read(currentUserIdProvider).value);
    _tryTo(account.finishOnboarding);
  }

  void _skipPet() {
    _markSeen();
    _finish();
  }

  void _finish() => context.go('/');

  Future<void> _addVaccine(Pet pet) async {
    if (await showFormSheet(context, VaccinationForm(petId: pet.id)) && mounted) {
      setState(() => _vaccinated = true);
    }
  }

  /// Back to an empty form, for the next one.
  void _addAnother() {
    _petName.clear();
    _breed.clear();
    _birth = null;
    _photoUrl = null;
    _vaccinated = false;
    _pet = null;
    _others++;
    _goTo(1);
  }

  Future<void> _createPet() async {
    final name = _petName.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Indique le nom de ton animal.');
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      final breed = _breed.text.trim();
      final pet = await ref
          .read(petsRepositoryProvider)
          .create(
            Pet(
              id: '',
              ownerId: '',
              name: name,
              species: _species,
              breed: breed.isEmpty ? null : breed,
              birthDate: _birth?.date,
              birthDateApproximate: _birth?.approximate ?? false,
              photoUrl: _photoUrl,
            ),
          );
      ref.invalidate(petsProvider);
      if (!mounted) return;
      // From now on: coming back here after closing the app would add it twice.
      _markSeen();
      _pet = pet;
      _goTo(2);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _step == 0,
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) return;
      _pet == null && _others == 0 ? _goTo(_step - 1) : _finish();
    },
    child: Scaffold(
      // The color of sheets, where every other form is: fields stand out on it.
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              children: [
                _Progress(
                  step: _step,
                  onBack: _step == 1 && _others == 0 ? () => _goTo(0) : null,
                ),
                Expanded(
                  child: SingleChildScrollView(
                    // Each step starts from its top.
                    key: ValueKey((_step, _others)),
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                    child: switch ((_step, _pet)) {
                      (0, _) => _buildNameStep(context),
                      (_, null) => _buildPetStep(context),
                      (_, final pet?) => _buildVaccineStep(context, pet),
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _buildNameStep(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Align(alignment: Alignment.centerLeft, child: BrandLogo(size: 88)),
      const SizedBox(height: 24),
      const _StepTitle(
        title: 'Bienvenue sur Pawfolio',
        message: 'Vaccins, traitements, poids, rendez-vous : tout ce qui compte pour sa santé, '
            'au même endroit.',
      ),
      const SizedBox(height: 28),
      LabeledField(
        label: "Comment tu t'appelles ?",
        isOptional: true,
        child: TextField(
          controller: _firstName,
          decoration: const InputDecoration(hintText: 'Ton prénom'),
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.givenName],
          onSubmitted: (_) => _saveFirstName(),
        ),
      ),
      const SizedBox(height: 24),
      FilledButton(onPressed: _saveFirstName, child: const Text('Continuer')),
    ],
  );

  Widget _buildPetStep(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _StepTitle(
        title: _others == 0 ? 'Ton premier animal' : 'Un autre animal',
        message: 'Tu pourras compléter sa fiche plus tard.',
      ),
      const SizedBox(height: 24),
      PetPhotoField(
        species: _species,
        photoUrl: _photoUrl,
        radius: 64,
        onChanged: (url) => setState(() => _photoUrl = url),
      ),
      const SizedBox(height: 18),
      LabeledField(
        label: 'Nom',
        child: TextField(
          controller: _petName,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
        ),
      ),
      const SizedBox(height: 18),
      SpeciesPicker(
        value: _species,
        onChanged: (value) => setState(() => _species = value),
      ),
      const SizedBox(height: 18),
      BreedField(controller: _breed, species: _species),
      const SizedBox(height: 18),
      BirthField(birth: _birth, onChanged: (birth) => setState(() => _birth = birth)),
      if (_error != null) InlineError(_error!),
      const SizedBox(height: 24),
      SubmitButton(label: 'Ajouter', busy: _busy, onPressed: _createPet),
      TextButton(
        onPressed: _busy ? null : (_others == 0 ? _skipPet : _finish),
        child: const Text('Plus tard'),
      ),
    ],
  );

  Widget _buildVaccineStep(BuildContext context, Pet pet) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Align(
        alignment: Alignment.centerLeft,
        child: PetAvatar(species: pet.species, radius: 44, photoUrl: pet.photoUrl),
      ),
      const SizedBox(height: 24),
      if (_vaccinated) ...[
        _StepTitle(
          title: 'Le carnet de ${pet.name} est ouvert',
          message: 'Ses autres vaccins, ses traitements et son poids s\'ajoutent depuis sa fiche.',
        ),
        const SizedBox(height: 28),
        FilledButton(onPressed: _finish, child: const Text('Terminer')),
      ] else ...[
        _StepTitle(
          title: 'Le dernier vaccin de ${pet.name}',
          message: 'Regarde dans son carnet de santé : Pawfolio te préviendra pour le prochain.',
        ),
        const SizedBox(height: 28),
        FilledButton(
          onPressed: () => _addVaccine(pet),
          child: const Text('Ajouter un vaccin'),
        ),
        TextButton(onPressed: _finish, child: const Text('Plus tard')),
      ],
      const SizedBox(height: 12),
      TextButton.icon(
        onPressed: _addAnother,
        icon: const Icon(Icons.add, size: 20),
        label: const Text('Ajouter un autre animal'),
      ),
    ],
  );
}

class _StepTitle extends StatelessWidget {
  const _StepTitle({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(title, style: theme.textTheme.headlineMedium)),
        const SizedBox(height: 6),
        Text(message, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

/// How many steps there are, and how many are behind.
class _Progress extends StatelessWidget {
  const _Progress({required this.step, required this.onBack});

  final int step;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          if (onBack != null)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Étape précédente',
                onPressed: onBack,
              ),
            )
          else
            const SizedBox(width: 20),
          Expanded(
            child: Semantics(
              label: 'Étape ${step + 1} sur $_stepCount',
              child: Row(
                spacing: 6,
                children: [
                  for (var i = 0; i < _stepCount; i++)
                    Expanded(
                      child: AnimatedContainer(
                        duration: AppMotion.durationOrInstant(
                          context,
                          AppMotion.transitionDuration,
                        ),
                        height: 6,
                        decoration: BoxDecoration(
                          color: i <= step ? colors.primary : colors.outlineVariant,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 20),
        ],
      ),
    );
  }
}
