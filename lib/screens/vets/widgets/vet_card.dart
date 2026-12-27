import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../error_message.dart';
import '../../../formatting.dart';
import '../../../models/favorite_vet.dart';
import '../../../providers/clock_provider.dart';
import '../../../providers/favorite_vets_provider.dart';
import '../../../providers/link_opener_provider.dart';
import '../../../providers/text_sharer_provider.dart';
import '../../../providers/vaccinations_provider.dart';
import '../../../providers/vet_visits_provider.dart';
import '../../../vets/opening_hours.dart';
import '../../../vets/vet_clinic.dart';
import '../../../widgets/app_form_sheet.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/peek.dart';
import '../../../widgets/quick_action.dart';
import 'favorite_vet_form.dart';
import 'vet_actions.dart';

/// Takes [vet] out of the favorites, once the user has confirmed. Returns
/// whether it is gone.
Future<bool> removeFavoriteVet(BuildContext context, FavoriteVet vet) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final confirmed = await confirm(
    context,
    title: 'Retirer ce vétérinaire ?',
    message:
        '« ${vet.clinic.name} » ne sera plus dans tes favoris. Les rendez-vous et les vaccins '
        'liés restent, mais sans le nom du vétérinaire.',
    action: 'Retirer',
  );
  if (!confirmed) return false;
  await container.read(favoriteVetsRepositoryProvider).remove(vet);
  container.invalidate(favoriteVetsProvider);
  container.invalidate(vetVisitsProvider);
  container.invalidate(vaccinationsProvider);
  return true;
}

/// A clinic, from a search or from the favorites.
class VetCard extends ConsumerStatefulWidget {
  const VetCard({
    required this.clinic,
    this.favorite,
    this.found,
    this.distance,
    this.selected = false,
    this.onTap,
    super.key,
  });

  final VetClinic clinic;

  /// Set when this clinic is one of the user's favorites.
  final FavoriteVet? favorite;

  /// What the search says about it, whose opening hours are the latest.
  final VetClinic? found;
  final String? distance;

  /// The one shown on the map.
  final bool selected;
  final VoidCallback? onTap;

  @override
  ConsumerState<VetCard> createState() => _VetCardState();
}

class _VetCardState extends ConsumerState<VetCard> {
  bool _busy = false;

  Future<void> _toggleFavorite() async {
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      if (widget.favorite case final favorite?) {
        await removeFavoriteVet(context, favorite);
      } else {
        await container.read(favoriteVetsRepositoryProvider).add(widget.clinic);
        container.invalidate(favoriteVetsProvider);
      }
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Its numbers, which the card only has buttons for, and what to do with them.
  Peek _peek() {
    final VetCard(:clinic, :favorite) = widget;
    final phone = clinic.phone;
    final onCall = clinic.onCallPhone;
    return Peek(
      title: clinic.name,
      insights: Future.value([
        if (phone != null) (label: 'Téléphone', value: phoneLabel(phone)),
        if (onCall != null) (label: 'Numéro de garde', value: phoneLabel(onCall)),
        if (clinic.website case final website?) (label: 'Site', value: websiteLabel(website)),
      ]),
      actions: [
        if (clinic.callLink case final link?)
          QuickAction(Icons.call_outlined, 'Appeler', () => _open(link)),
        if (phone != null)
          QuickAction(Icons.copy, 'Copier le numéro', () => _copy(phoneLabel(phone))),
        if (onCall != null)
          QuickAction(
            Icons.bedtime_outlined,
            'Appeler le numéro de garde',
            () => _open(phoneLink(onCall)),
          ),
        if (clinic.directionsLink case final link?)
          QuickAction(Icons.directions_outlined, 'Itinéraire', () => _open(link)),
        if (clinic.website case final website?)
          QuickAction(Icons.language, 'Ouvrir son site', () => _open(Uri.parse(website))),
        QuickAction(Icons.ios_share, 'Partager', () => _share(clinic)),
        if (favorite != null)
          QuickAction(
            Icons.edit_outlined,
            'Modifier',
            () => showFormSheet(context, FavoriteVetForm(vet: favorite)),
          ),
        favorite == null
            ? QuickAction(Icons.favorite_border, 'Ajouter aux favoris', _toggleFavorite)
            : QuickAction(
                Icons.heart_broken_outlined,
                'Retirer des favoris',
                _toggleFavorite,
                destructive: true,
              ),
      ],
    );
  }

  void _say(String message) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _open(Uri link) async {
    try {
      await ref.read(linkOpenerProvider)(link);
    } catch (error) {
      debugPrint('$error');
      if (mounted) _say("Aucune application ne sait l'ouvrir sur cet appareil.");
    }
  }

  Future<void> _copy(String phone) async {
    await Clipboard.setData(ClipboardData(text: phone));
    if (mounted) _say('$phone est copié.');
  }

  Future<void> _share(VetClinic clinic) async {
    final numbers = [
      if (clinic.phone case final phone?) phoneLabel(phone),
      if (clinic.onCallPhone case final phone?) 'De garde : ${phoneLabel(phone)}',
    ];
    try {
      await ref.read(textSharerProvider)([clinic.name, ?clinic.address, ...numbers, ?clinic.website].join('\n'));
    } catch (error) {
      if (mounted) _say(errorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) => Peekable(
    options: 'Options de ${widget.clinic.name}',
    peek: _peek,
    child: _card(context),
  );

  Widget _card(BuildContext context) {
    final VetCard(:clinic, :favorite, :found, :distance, :selected, :onTap) = widget;
    final colors = Theme.of(context).colorScheme;
    final details = [
      if (favorite?.isMain ?? false) 'Vétérinaire principal',
      ?clinic.address,
      ?distance,
    ].join(' · ');
    // Those a favorite keeps are only as good as the last search that found it.
    final isFresh = found != null && found.saysWhen;
    final source = isFresh ? found : clinic;
    final opening = openingAt(source.hours, ref.watch(clockProvider)());
    final lines = [
      ...?openingHoursLines(source.hours),
      if (source.takesEmergencies) 'Prend les urgences',
    ];
    final hours = [
      ...lines,
      if (!isFresh && lines.isNotEmpty)
        if (favorite?.hoursSeenOn case final day?) 'Vu sur OpenStreetMap le ${shortDate(day)}',
    ];
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: selected ? BorderSide(color: colors.primary, width: 2) : BorderSide.none,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            contentPadding: const EdgeInsets.only(left: 16, right: 4),
            title: Text(clinic.name),
            subtitle: details.isEmpty ? null : Text(details),
            trailing: IconButton(
              icon: Icon(
                favorite == null ? Icons.favorite_border : Icons.favorite,
                color: favorite == null ? colors.onSurfaceVariant : colors.primary,
              ),
              tooltip: favorite == null ? 'Ajouter aux favoris' : 'Retirer des favoris',
              onPressed: _busy ? null : _toggleFavorite,
            ),
            onTap: onTap,
          ),
          if (hours.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Icon(
                    Icons.schedule,
                    size: 18,
                    color: colors.onSurfaceVariant,
                    semanticLabel: 'Horaires',
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          if (opening != null)
                            TextSpan(
                              text: '${opening.label}\n',
                              style: TextStyle(color: colors.onSurface, fontWeight: FontWeight.w700),
                            ),
                          TextSpan(text: hours.join('\n')),
                        ],
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 4, 4),
            child: VetActions(
              clinic,
              onAddPhone: favorite == null
                  ? null
                  : () => showFormSheet(context, FavoriteVetForm(vet: favorite)),
            ),
          ),
        ],
      ),
    );
  }
}
