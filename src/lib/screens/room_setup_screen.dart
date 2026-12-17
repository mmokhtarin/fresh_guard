import 'package:flutter/material.dart';

/// UI-02: Cold Room & Threshold Setup (FR-02, FR-03).
class RoomSetupScreen extends StatelessWidget {
  const RoomSetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cold Room Setup')),
      body: const Center(
        child: Text('UI-02: Cold Room & Threshold Setup (FR-02, FR-03)'),
      ),
    );
  }
}
