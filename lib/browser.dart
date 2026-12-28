import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'browser_stub.dart' if (dart.library.js_interop) 'browser_web.dart' as page;

/// The browser Pawfolio runs in, for the phones that have no app of their own.
class Browser {
  const Browser({
    required this.address,
    this.isApple = false,
    this.isOnHomeScreen = false,
  });

  factory Browser.current() => Browser(
    address: Uri(
      scheme: Uri.base.scheme,
      host: Uri.base.host,
      port: Uri.base.hasPort ? Uri.base.port : null,
      path: Uri.base.path,
    ),
    // Flutter tells the phone behind the browser.
    isApple: defaultTargetPlatform == TargetPlatform.iOS,
    isOnHomeScreen: page.isOnHomeScreen,
  );

  /// Where the app is, without the page that is open.
  final Uri address;

  /// An iPhone or an iPad.
  final bool isApple;

  /// Opened from its icon, as an app, rather than in a tab.
  final bool isOnHomeScreen;
}

/// Where the web version is, for the links that the Android app sends.
final webVersion = Uri.parse('https://st4r4x.github.io/pawfolio/');

/// Null in the Android app.
final browserProvider = Provider<Browser?>((ref) => kIsWeb ? Browser.current() : null);
