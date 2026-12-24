import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'core/api_client.dart';
import 'core/theme.dart';
import 'providers/auth_provider.dart';
import 'providers/data_provider.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';
import 'screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => DataProvider()),
      ],
      child: const AptivaApp(),
    ),
  );
}

class AptivaApp extends StatefulWidget {
  const AptivaApp({super.key});

  @override
  State<AptivaApp> createState() => _AptivaAppState();
}

class _AptivaAppState extends State<AptivaApp> {
  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    final data = context.read<DataProvider>();

    // ini buat klo token ditolak server (kedaluwarsa / akun dinonaktifkan) -> kembali ke login.
    ApiClient.instance.onUnauthorized = () {
      data.clear();
      auth.forceLogout();
    };

    auth.restore();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'APTIVA',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('id', 'ID'),
      supportedLocales: const [Locale('id', 'ID'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Consumer<AuthProvider>(
        builder: (_, auth, __) {
          if (auth.initializing) return const SplashScreen();
          return auth.isLoggedIn ? const MainShell() : const LoginScreen();
        },
      ),
    );
  }
}
