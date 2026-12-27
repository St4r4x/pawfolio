import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/account_provider.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/labeled_field.dart';

class FirstNameForm extends StatefulWidget {
  const FirstNameForm({required this.firstName, super.key});

  final String? firstName;

  @override
  State<FirstNameForm> createState() => _FirstNameFormState();
}

class _FirstNameFormState extends State<FirstNameForm> {
  late final _firstName = TextEditingController(text: widget.firstName);

  @override
  void dispose() {
    _firstName.dispose();
    super.dispose();
  }

  Future<void> _save(ProviderContainer container) =>
      container.read(accountRepositoryProvider).setFirstName(_firstName.text);

  @override
  Widget build(BuildContext context) => AppFormSheet(
    title: 'Ton prénom',
    validate: () => null,
    onSave: _save,
    fields: [
      LabeledField(
        label: 'Prénom',
        isOptional: true,
        child: TextField(
          controller: _firstName,
          textCapitalization: TextCapitalization.words,
          autofillHints: const [AutofillHints.givenName],
        ),
      ),
    ],
  );
}
