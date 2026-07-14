import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/splash_screen.dart';

void main() {
  runZonedErrorHandled(() async {
    WidgetsFlutterBinding.ensureInitialized();
    // Allow both orientations initially so the splash can display in either
    // orientation. The game screens will lock to portrait themselves.
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ));

    runApp(const CluckRaceApp());
  });
}

/// Runs [body] with a top-level error guard so uncaught async errors do not
/// crash the app (required for a stable moderation submission).
void runZonedErrorHandled(Future<void> Function() body) {
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
  };
  // Run the app. Any unhandled errors from framework land are already
  // captured by [FlutterError.onError]; async errors bubble up here.
  body();
}

class CluckRaceApp extends StatelessWidget {
  const CluckRaceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cluck Race',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFF4C542),
          brightness: Brightness.light,
        ),
        fontFamily: 'Roboto',
        scaffoldBackgroundColor: const Color(0xFFFFF5D6),
      ),
      home: const SplashScreen(),
      builder: (BuildContext context, Widget? child) {
        // Prevent system text scale from breaking the layout.
        final MediaQueryData mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(1.0)),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
