import 'package:flutter/widgets.dart';

/// Whether text is enlarged enough in the phone's settings that what sits side
/// by side should go one under the other.
bool usesLargeText(BuildContext context) => MediaQuery.textScalerOf(context).scale(1) > 1.3;
