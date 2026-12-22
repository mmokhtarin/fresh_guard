import 'package:flutter/material.dart';

import '../core/constants/app_routes.dart';

/// UI-03: Live Telemetry Dashboard & Simulator (FR-04 to FR-06, NFR-SUS-01).
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Telemetry Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Cold Room Setup',
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.pushNamed(context, AppRoutes.roomSetup);
            },
          ),
        ],
      ),
      body: const Center(
        child: Text('UI-03: Live Telemetry Dashboard (FR-04 to FR-06)'),
      ),
    );
  }
}
