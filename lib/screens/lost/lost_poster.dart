import 'package:flutter/material.dart';

import '../../lost_pet.dart';
import '../../theme.dart';
import '../../vets/vet_clinic.dart';

/// A sheet of paper to share as a picture, or to print. It looks the same whatever the
/// phone's settings: it is for others to read.
class LostPoster extends StatelessWidget {
  const LostPoster({required this.notice, required this.photo, required this.now, super.key});

  /// A4, in points.
  static const size = Size(595, 842);

  final LostNotice notice;

  /// Null leaves its place to the text: a drawing would show another animal.
  final ImageProvider? photo;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final colors = pawfolioTheme.colorScheme;
    final base = pawfolioTheme.textTheme.bodyMedium!.copyWith(color: colors.onSurface, height: 1.25);
    TextStyle style(double size, [FontWeight weight = FontWeight.w600]) =>
        base.copyWith(fontSize: size, fontWeight: weight);
    // Seen from the other side of the street.
    Widget line(String text, TextStyle style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, style: style, maxLines: 1),
    );
    final photo = this.photo;
    final large = photo == null ? 1.4 : 1.0;
    final about = Padding(
      padding: const EdgeInsets.fromLTRB(28, 14, 28, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          line(notice.pet.name, style(50 * large, FontWeight.w800).copyWith(height: 1.15)),
          Text(
            notice.description(now: now),
            style: style(21 * large),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (notice.signs case final signs?)
            Padding(
              padding: EdgeInsets.only(top: 6 * large),
              child: Text(
                signs,
                style: style(21 * large, FontWeight.w800),
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          Padding(
            padding: EdgeInsets.only(top: 6 * large),
            child: Text(
              notice.lastSeen,
              style: style(21 * large),
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (notice.pet.microchip != null)
            Text(
              'Identifié${notice.pet.sex == 'female' ? 'e' : ''} par une puce, qu\'un vétérinaire '
              'peut lire',
              style: style(16 * large).copyWith(color: colors.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
        ],
      ),
    );
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: size.width,
        height: size.height,
        color: Colors.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: colors.primary,
              padding: const EdgeInsets.fromLTRB(28, 10, 28, 12),
              child: line(
                notice.headline,
                style(88, FontWeight.w800).copyWith(
                  color: colors.onPrimary,
                  height: 1.1,
                  letterSpacing: 6,
                ),
              ),
            ),
            if (photo == null)
              Expanded(child: Center(child: SingleChildScrollView(child: about)))
            else ...[
              Expanded(
                child: Image(
                  image: photo,
                  fit: BoxFit.cover,
                  // Faces are rarely at the bottom.
                  alignment: const Alignment(0, -0.4),
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
              about,
            ],
            Container(
              color: colors.onSurface,
              padding: const EdgeInsets.fromLTRB(28, 12, 28, 18),
              child: Column(
                children: [
                  Text(notice.question, style: style(22).copyWith(color: Colors.white)),
                  line(
                    notice.phone.isEmpty ? '…' : phoneLabel(notice.phone),
                    style(62, FontWeight.w800).copyWith(color: Colors.white, height: 1.15),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
