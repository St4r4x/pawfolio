import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../care_sheet.dart';
import '../export/care_sheet_pdf.dart';
import '../export/share_file.dart';
import 'clock_provider.dart';

/// Draws the sheet and hands it to whichever app the user picks.
typedef CareSheetSender = Future<void> Function(CareSheet sheet);

final careSheetSenderProvider = Provider<CareSheetSender>((ref) {
  final now = ref.watch(clockProvider);
  return (sheet) async => shareFile(
    await buildCareSheetPdf(sheet, now: now()),
    'application/pdf',
    '${sheet.pet.name}, fiche de garde.pdf',
  );
});
