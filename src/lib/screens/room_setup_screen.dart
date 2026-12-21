import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../models/cold_room.dart';
import '../providers/auth_provider.dart';
import '../providers/facility_provider.dart';

/// UI-02: Cold Room & Threshold Setup Screen (FR-02, FR-03, NFR-SUS-01).
class RoomSetupScreen extends StatefulWidget {
  const RoomSetupScreen({super.key});

  @override
  State<RoomSetupScreen> createState() => _RoomSetupScreenState();
}

class _RoomSetupScreenState extends State<RoomSetupScreen> {
  final _minTempCtrl = TextEditingController();
  final _maxTempCtrl = TextEditingController();
  final _minHumCtrl = TextEditingController();
  final _maxHumCtrl = TextEditingController();
  final _maxEthyleneCtrl = TextEditingController();
  final _maxAmmoniaCtrl = TextEditingController();
  final _dutyCycleCtrl = TextEditingController();

  String? _loadedRoomId;

  @override
  void dispose() {
    _minTempCtrl.dispose();
    _maxTempCtrl.dispose();
    _minHumCtrl.dispose();
    _maxHumCtrl.dispose();
    _maxEthyleneCtrl.dispose();
    _maxAmmoniaCtrl.dispose();
    _dutyCycleCtrl.dispose();
    super.dispose();
  }

  void _populateFields(ColdRoom room) {
    if (_loadedRoomId == room.roomId) return;
    _loadedRoomId = room.roomId;
    _minTempCtrl.text = room.minTempCelsius.toString();
    _maxTempCtrl.text = room.maxTempCelsius.toString();
    _minHumCtrl.text = room.minHumidityRh.toString();
    _maxHumCtrl.text = room.maxHumidityRh.toString();
    _maxEthyleneCtrl.text = room.maxEthylenePpm.toString();
    _maxAmmoniaCtrl.text = room.maxAmmoniaPpm.toString();
    _dutyCycleCtrl.text = room.expectedDutyCyclePct.toString();
  }

  Future<void> _showNewRoomDialog() async {
    final nameCtrl = TextEditingController();
    final produceCtrl = TextEditingController();
    String? dialogError;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('New Cold Room'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    key: const Key('new_room_name_field'),
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Room Name'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('new_room_produce_field'),
                    controller: produceCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Target Produce Type',
                    ),
                  ),
                  if (dialogError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      dialogError!,
                      style: const TextStyle(color: AppTheme.statusCritical),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  key: const Key('save_new_room_button'),
                  onPressed: () async {
                    final facility = context.read<FacilityProvider>();
                    final user = context.read<AuthProvider>().currentUser;
                    final saved = await facility.saveRoom(
                      ColdRoom(
                        roomId: '',
                        roomName: nameCtrl.text.trim(),
                        targetStorageType: produceCtrl.text.trim(),
                        updatedBy: user?.userId,
                      ),
                    );
                    if (!ctx.mounted) return;
                    if (saved) {
                      Navigator.pop(ctx);
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Cold Room saved successfully'),
                        ),
                      );
                    } else {
                      setDialogState(() => dialogError = facility.errorMessage);
                    }
                  },
                  child: const Text('Save Room'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _handleUpdateThresholds(ColdRoom current) async {
    final minT = double.tryParse(_minTempCtrl.text);
    final maxT = double.tryParse(_maxTempCtrl.text);
    final minH = double.tryParse(_minHumCtrl.text);
    final maxH = double.tryParse(_maxHumCtrl.text);
    final maxE = double.tryParse(_maxEthyleneCtrl.text);
    final maxA = double.tryParse(_maxAmmoniaCtrl.text);
    final duty = double.tryParse(_dutyCycleCtrl.text);

    if (minT == null ||
        maxT == null ||
        minH == null ||
        maxH == null ||
        maxE == null ||
        maxA == null ||
        duty == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter valid numeric values.')),
      );
      return;
    }

    final facility = context.read<FacilityProvider>();
    final user = context.read<AuthProvider>().currentUser;
    final ok = await facility.validateAndUpdateThresholds(
      ColdRoom(
        roomId: current.roomId,
        roomName: current.roomName,
        targetStorageType: current.targetStorageType,
        minTempCelsius: minT,
        maxTempCelsius: maxT,
        minHumidityRh: minH,
        maxHumidityRh: maxH,
        maxEthylenePpm: maxE,
        maxAmmoniaPpm: maxA,
        expectedDutyCyclePct: duty,
        updatedBy: user?.userId,
      ),
    );

    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Safety thresholds updated')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final facility = context.watch<FacilityProvider>();
    final canEdit = auth.canEditThresholds;
    final selected = facility.selectedRoom;

    if (selected != null) {
      _populateFields(selected);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cold Room Setup'),
        actions: [
          if (canEdit)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton.icon(
                key: const Key('add_room_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.accentTeal,
                ),
                onPressed: _showNewRoomDialog,
                icon: const Icon(Icons.add),
                label: const Text('New Room'),
              ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!canEdit)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.statusWarning),
                ),
                child: const Text(
                  'View-only mode. Only Facility Managers can edit cold rooms or safety thresholds.',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            if (facility.rooms.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Text(
                  'No cold rooms configured yet.',
                  textAlign: TextAlign.center,
                ),
              )
            else if (selected != null) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: DropdownButtonFormField<String>(
                    initialValue: selected.roomId,
                    decoration: const InputDecoration(
                      labelText: 'Active Storage Zone',
                    ),
                    items: facility.rooms
                        .map(
                          (room) => DropdownMenuItem(
                            value: room.roomId,
                            child: Text(
                              '${room.roomName} (${room.targetStorageType})',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (roomId) {
                      if (roomId == null) return;
                      final chosen = facility.rooms.firstWhere(
                        (r) => r.roomId == roomId,
                      );
                      _loadedRoomId = null;
                      facility.selectRoom(chosen);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'CLIMATE THRESHOLDS',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: const Key('min_temp_field'),
                              controller: _minTempCtrl,
                              enabled: canEdit,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Min Temp (°C)',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              key: const Key('max_temp_field'),
                              controller: _maxTempCtrl,
                              enabled: canEdit,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Max Temp (°C)',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _minHumCtrl,
                              enabled: canEdit,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Min Humidity (%RH)',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: _maxHumCtrl,
                              enabled: canEdit,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Max Humidity (%RH)',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'GAS & SPOILAGE LIMITS',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _maxEthyleneCtrl,
                              enabled: canEdit,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Max Ethylene (ppm)',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: _maxAmmoniaCtrl,
                              enabled: canEdit,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Max Ammonia (ppm)',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'COMPRESSOR EFFICIENCY',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Chip(label: Text('SDG 7.3')),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _dutyCycleCtrl,
                        enabled: canEdit,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Expected Duty Cycle (%)',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (facility.errorMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  facility.errorMessage!,
                  key: const Key('room_error_text'),
                  style: const TextStyle(
                    color: AppTheme.statusCritical,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              if (canEdit)
                FilledButton(
                  key: const Key('update_thresholds_button'),
                  onPressed: facility.isLoading
                      ? null
                      : () => _handleUpdateThresholds(selected),
                  child: const Text('UPDATE THRESHOLDS'),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
