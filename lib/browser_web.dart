import 'package:web/web.dart';

/// Whether the page was opened from its icon on the home screen.
bool get isOnHomeScreen => window.matchMedia('(display-mode: standalone)').matches;
