import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'core/constants/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'firebase_options.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell_screen.dart';
import 'screens/room_setup_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const FreshGuardApp());
}

/// Root Material Design 3 application for FreshGuard (FG-ICSD).
class FreshGuardApp extends StatelessWidget {
  const FreshGuardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FreshGuard: Intelligent Cold Storage Diagnostics',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      initialRoute: AppRoutes.login,
      routes: {
        AppRoutes.login: (context) => const LoginScreen(),
        AppRoutes.mainShell: (context) => const MainShellScreen(),
        AppRoutes.roomSetup: (context) => const RoomSetupScreen(),
      },
    );
  }
}
