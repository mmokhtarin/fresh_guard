import 'package:flutter/material.dart';
import '../core/constants/app_routes.dart';

/// UI-01: Facility Sign In & RBAC Role Gate (FR-01).
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: FilledButton(
          onPressed: () {
            Navigator.pushReplacementNamed(context, AppRoutes.mainShell);
          },
          child: const Text('Enter FreshGuard (UI-01 Placeholder)'),
        ),
      ),
    );
  }
}
