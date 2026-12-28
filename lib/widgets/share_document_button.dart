import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../error_message.dart';
import '../models/pet_document.dart';
import '../providers/documents_provider.dart';

/// Hands [document] to another app, from the top of its page.
class ShareDocumentButton extends ConsumerStatefulWidget {
  const ShareDocumentButton(this.document, {super.key});

  final PetDocument document;

  @override
  ConsumerState<ShareDocumentButton> createState() => _ShareDocumentButtonState();
}

class _ShareDocumentButtonState extends ConsumerState<ShareDocumentButton> {
  bool _sharing = false;

  Future<void> _share() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sharing = true);
    try {
      await ref.read(documentSharerProvider)(widget.document);
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    icon: _sharing
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.share_outlined),
    tooltip: 'Partager',
    onPressed: _sharing ? null : _share,
  );
}
