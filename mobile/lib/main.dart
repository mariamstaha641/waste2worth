import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'l10n.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;

import 'config.dart';
import 'data/repo.dart';
import 'theme.dart';
import 'settings.dart';
import 'widgets/app_frame.dart';
import 'screens/auth/splash_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/set_new_password_screen.dart';
import 'screens/provider/provider_shell.dart';
import 'screens/charity/charity_shell.dart';
import 'screens/driver/driver_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadLanguage();
  await loadSettings();
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabaseKey,
    // implicit flow: the link in the email carries the session itself, so it works on any device or browser
    authOptions: FlutterAuthClientOptions(
      authFlowType: AuthFlowType.implicit,
      // own key for the app's login: the admin dashboard on the same site keeps a separate one,
      // so signing in there never replaces the account signed in here (and the reverse)
      localStorage: SharedPreferencesLocalStorage(persistSessionKey: 'w2w-app-auth'),
    ),
  );
  runApp(const Waste2WorthApp());
}

class Waste2WorthApp extends StatefulWidget {
  const Waste2WorthApp({super.key});

  @override
  State<Waste2WorthApp> createState() => _Waste2WorthAppState();
}

class _Waste2WorthAppState extends State<Waste2WorthApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The phone switched between light and dark: follow it when the user chose "system".
  @override
  void didChangePlatformBrightness() {
    if (appThemeMode.value == ThemeMode.system) {
      setState(() {});
      rebuildAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([appLang, appThemeMode]),
      builder: (context, _) {
        final dark = effectiveDark;
        return MaterialApp(
          title: 'Waste2Worth',
          debugShowCheckedModeBanner: false,
          // only one theme is built (the colors are global tokens), so it always matches W2W.dark
          theme: buildTheme(arabic: appLang.value == 'ar', dark: dark),
          themeMode: ThemeMode.light,
          locale: Locale(appLang.value),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          // text size chosen in Profile → Appearance, offline banner on top of every screen
          builder: (context, child) => ValueListenableBuilder<double>(
            valueListenable: appTextScale,
            builder: (context, scale, _) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
              child: AppFrame(child: child!),
            ),
          ),
          home: const AuthGate(),
        );
      },
    );
  }
}

/// Shows the splash, then the login screen or the home screen for the user's role.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _splashDone = false;
  bool _recovering = false;
  late final StreamSubscription<AuthState> _sub;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _splashDone = true);
    });
    // opened from the "reset password" email → ask for the new password before anything else
    _recovering = Uri.base.fragment.contains('type=recovery') || Uri.base.query.contains('type=recovery');
    _sub = db.auth.onAuthStateChange.listen((s) {
      if (s.event == AuthChangeEvent.passwordRecovery) _recovering = true;
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  // The profile is loaded once per signed-in user. Rebuilding (language / theme switch) must not reload it,
  // otherwise the home screen would restart and lose the open tab.
  String? _profileUser;
  Future<Json?>? _profile;
  Future<Json?> _profileFor(String? uid) {
    if (_profile == null || _profileUser != uid) {
      _profileUser = uid;
      _profile = Repo.myProfile();
    }
    return _profile!;
  }

  @override
  Widget build(BuildContext context) {
    if (!_splashDone) return const SplashScreen();
    if (db.auth.currentSession == null) return const LoginScreen();
    if (_recovering) return SetNewPasswordScreen(onDone: () => setState(() => _recovering = false));
    return FutureBuilder<Json?>(
      key: ValueKey(db.auth.currentUser?.id),
      future: _profileFor(db.auth.currentUser?.id),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const SplashScreen();
        final profile = snap.data;
        if (profile == null) {
          return Scaffold(
            body: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('Your profile is not ready yet.'),
                TextButton(onPressed: Repo.signOut, child: const Text('Sign out')),
              ]),
            ),
          );
        }
        return switch (Repo.roleOf(profile)) {
          'charity' => CharityShell(profile: profile),
          'driver' => DriverShell(profile: profile),
          _ => ProviderShell(profile: profile),
        };
      },
    );
  }
}
