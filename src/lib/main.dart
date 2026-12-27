import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'providers/diagnostic_provider.dart';
import 'providers/facility_provider.dart';
import 'providers/fefo_provider.dart';
import 'providers/incident_provider.dart';
import 'providers/telemetry_provider.dart';
import 'repositories/auth_repository.dart';
import 'repositories/batch_repository.dart';
import 'repositories/incident_repository.dart';
import 'repositories/room_repository.dart';
import 'repositories/telemetry_repository.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell_screen.dart';
import 'screens/room_setup_screen.dart';
import 'services/notification_service.dart';

final NotificationService notificationService = NotificationService();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await notificationService.init();
  runApp(const FreshGuardApp());
}

/// Root Material Design 3 application for FreshGuard (FG-ICSD).
class FreshGuardApp extends StatelessWidget {
  final IAuthRepository? authRepository;
  final IRoomRepository? roomRepository;
  final IBatchRepository? batchRepository;
  final ITelemetryRepository? telemetryRepository;

  const FreshGuardApp({
    super.key,
    this.authRepository,
    this.roomRepository,
    this.batchRepository,
    this.telemetryRepository,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) =>
              AuthProvider(authRepository ?? FirebaseAuthRepository()),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              FacilityProvider(roomRepository ?? FirestoreRoomRepository())
                ..startListening(),
        ),
        ChangeNotifierProxyProvider<AuthProvider, FefoProvider>(
          create: (context) {
            final auth = context.read<AuthProvider>();
            return FefoProvider(
              repo: batchRepository ?? FirestoreBatchRepository(),
              getCurrentUserId: () => auth.currentUser?.userId ?? 'staff-001',
              getCurrentUserRole: () => auth.currentUser?.role ?? 'manager',
            )..startListening();
          },
          update: (_, auth, previous) =>
              previous ??
              (FefoProvider(
                repo: batchRepository ?? FirestoreBatchRepository(),
                getCurrentUserId: () => auth.currentUser?.userId ?? 'staff-001',
                getCurrentUserRole: () => auth.currentUser?.role ?? 'manager',
              )..startListening()),
        ),
        ChangeNotifierProxyProvider2<
          AuthProvider,
          FefoProvider,
          IncidentProvider
        >(
          create: (_) => IncidentProvider(
            repository: FirestoreIncidentRepository(),
            notificationService: notificationService,
          ),
          update: (_, auth, fefo, incidents) {
            final provider = incidents!;
            provider.onBreachDurationUpdated = fefo.applyStressPenalty;
            if (auth.currentUser != null) provider.startListening();
            return provider;
          },
        ),
        ChangeNotifierProxyProvider<IncidentProvider, TelemetryProvider>(
          create: (_) => TelemetryProvider(
            telemetryRepository ?? FirestoreTelemetryRepository(),
          ),
          update: (_, incidents, telemetry) {
            final provider =
                telemetry ??
                TelemetryProvider(
                  telemetryRepository ?? FirestoreTelemetryRepository(),
                );
            provider.onReadingEvaluated = incidents.evaluateBreach;
            return provider;
          },
        ),
        ChangeNotifierProvider(create: (_) => DiagnosticProvider()),
      ],
      child: MaterialApp(
        title: 'FreshGuard: Intelligent Cold Storage Diagnostics',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        initialRoute: AppRoutes.login,
        routes: {
          AppRoutes.login: (context) => const LoginScreen(),
          AppRoutes.mainShell: (context) => const MainShellScreen(),
          AppRoutes.roomSetup: (context) => const RoomSetupScreen(),
        },
      ),
    );
  }
}
