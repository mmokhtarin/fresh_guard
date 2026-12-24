// Requirements: FR-10, FR-11, FR-12, FR-SUS-01, NFR-SUS-02 | Business Rules: BR-01, BR-03, BR-04
// Screen UI-06: FEFO Inventory Queue & Sustainability Reporting.
// Zero Cloud Firestore code lives in this screen; all state flows via FefoProvider.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/inventory_batch.dart';
import '../providers/fefo_provider.dart';
import '../widgets/crates_saved_banner.dart';

/// UI-06: Dynamic FEFO Inventory Queue & Dispatch Screen matching Hi-Fi Figma.
///
/// Sits inside `MainShellScreen` (4-tab bottom navigation bar). While testing
/// standalone before the shell merges, wrap this widget in a `MaterialApp`.
class FefoQueueScreen extends StatefulWidget {
  /// Optional room ID -> display name map (e.g. `{'room-a': 'Room A'}`).
  final Map<String, String> roomNames;

  /// Staff ID passed into `dispatchBatch` when dispatching stock.
  final String currentStaffId;

  /// Whether to show the subtle cached-data offline banner.
  final bool isOffline;

  /// Creates a [FefoQueueScreen].
  const FefoQueueScreen({
    super.key,
    this.roomNames = const {
      'room-a': 'Room A',
      'room-b': 'Room B',
      'room-c': 'Room C',
      'freezer-1': 'Freezer 1',
    },
    this.currentStaffId = 'staff-001',
    this.isOffline = false,
  });

  @override
  State<FefoQueueScreen> createState() => _FefoQueueScreenState();
}

class _FefoQueueScreenState extends State<FefoQueueScreen> {
  static const Color _headerNavy = Color(0xFF0F172A);
  static const Color _accentTeal = Color(0xFF0D9488);
  static const Color _surfaceSlate = Color(0xFFF8FAFC);

  int _selectedTab = 0; // 0 = Active Queue, 1 = Dispatched History

  String _roomLabel(String roomId) => widget.roomNames[roomId] ?? roomId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _surfaceSlate,
      body: SafeArea(
        child: Consumer<FefoProvider>(
          builder: (context, provider, _) {
            final activeQueue = provider.sortedActiveQueue;
            final history = provider.dispatchedHistory;
            final topBatch = activeQueue.isNotEmpty ? activeQueue.first : null;

            return Column(
              children: [
                _buildHeader(context, provider),
                if (widget.isOffline) _buildOfflineBanner(),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        CratesSavedBanner(
                          totalCratesSaved: provider.totalCratesSaved,
                        ),
                        const SizedBox(height: 14),
                        _buildSegmentedTabs(activeQueue.length),
                        const SizedBox(height: 16),
                        if (provider.isLoading)
                          _buildLoadingSkeleton()
                        else if (provider.errorMessage != null)
                          _buildErrorState(provider)
                        else if (_selectedTab == 0)
                          _buildActiveList(context, provider, activeQueue)
                        else
                          _buildHistoryList(history),
                      ],
                    ),
                  ),
                ),
                if (_selectedTab == 0 && topBatch != null)
                  _buildBottomDispatchBar(context, provider, topBatch),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, FefoProvider provider) {
    return Container(
      width: double.infinity,
      color: _headerNavy,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 10,
        children: [
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'FEFO Inventory Queue',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Sorted by Dynamic Effective Expiry',
                style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12.5),
              ),
            ],
          ),
          if (provider.canModify)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (kDebugMode)
                  Semantics(
                    button: true,
                    label: 'Debug trigger 15 minute breach penalty on Room A',
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFFDE68A),
                          side: const BorderSide(color: Color(0xFFFDE68A)),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        onPressed: () =>
                            provider.applyStressPenalty('room-a', 15),
                        child: const Text('Debug -6h'),
                      ),
                    ),
                  ),
                Semantics(
                  button: true,
                  label: 'Register new perishable stock batch',
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _accentTeal,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      onPressed: () =>
                          _showRegisterBatchSheet(context, provider),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Register'),
                    ),
                  ),
                ),
              ],
            )
          else
            Semantics(
              label: 'Read-only auditor access. Register button disabled.',
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF334155),
                    foregroundColor: const Color(0xFF94A3B8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  onPressed: null,
                  icon: const Icon(Icons.lock_outline, size: 16),
                  label: const Text('Register'),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildOfflineBanner() {
    return Semantics(
      label: 'Offline mode. Showing cached data.',
      child: Container(
        width: double.infinity,
        color: const Color(0xFFFEF3C7),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: const Row(
          children: [
            Icon(Icons.cloud_off_outlined, size: 18, color: Color(0xFF92400E)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Showing cached data',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF92400E),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSegmentedTabs(int activeCount) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildTabButton(
              index: 0,
              label: 'Active Queue ($activeCount)',
            ),
          ),
          Expanded(
            child: _buildTabButton(index: 1, label: 'Dispatched History'),
          ),
        ],
      ),
    );
  }

  Widget _buildTabButton({required int index, required String label}) {
    final isSelected = _selectedTab == index;
    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: () => setState(() => _selectedTab = index),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? _headerNavy : const Color(0xFF475569),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingSkeleton() {
    return Column(
      children: List.generate(
        3,
        (_) => Container(
          height: 112,
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFE2E8F0),
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState(FefoProvider provider) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Column(
        children: [
          const Icon(Icons.error_outline, color: Color(0xFF991B1B), size: 32),
          const SizedBox(height: 8),
          Text(
            provider.errorMessage ?? 'Unable to load FEFO queue.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF991B1B), fontSize: 14),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: FilledButton.icon(
              onPressed: provider.startListening,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveList(
    BuildContext context,
    FefoProvider provider,
    List<InventoryBatch> queue,
  ) {
    if (queue.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(28),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: const Column(
          children: [
            Icon(
              Icons.inventory_2_outlined,
              size: 40,
              color: Color(0xFF64748B),
            ),
            SizedBox(height: 10),
            Text(
              'No active batches',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Color(0xFF334155),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: List.generate(
        queue.length,
        (index) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildBatchCard(
            batch: queue[index],
            rank: index + 1,
            isExpired: provider.isCriticalExpired(queue[index]),
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryList(List<InventoryBatch> history) {
    if (history.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(28),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: const Text(
          'No dispatched batches in the last 90 days',
          textAlign: TextAlign.center,
          style: TextStyle(color: Color(0xFF475569), fontSize: 14),
        ),
      );
    }

    return Column(
      children: history
          .map(
            (batch) => Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        '${batch.batchCode} ${batch.produceName}',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: _headerNavy,
                        ),
                      ),
                      if (batch.savedFromBreach)
                        const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle,
                              size: 16,
                              color: Color(0xFF0F5132),
                            ),
                            SizedBox(width: 4),
                            Text(
                              'SAVED (SDG 12.3)',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F5132),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${batch.quantityCrates} Crates • ${_roomLabel(batch.roomId)} • Dispatched',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF475569),
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildBatchCard({
    required InventoryBatch batch,
    required int rank,
    required bool isExpired,
  }) {
    final isTop = rank == 1;
    final remaining = batch.effectiveExpiryDate.difference(DateTime.now());
    final timeLabel = _formatRemaining(remaining, isExpired);

    final Color borderColor = isExpired
        ? const Color(0xFFDC2626)
        : isTop
        ? const Color(0xFFF59E0B)
        : const Color(0xFFE2E8F0);

    final String rankText = isTop
        ? 'PRIORITY #1 - DISPATCH NEXT'
        : 'QUEUE #$rank';

    return Semantics(
      container: true,
      label:
          '$rankText, ${batch.batchCode} ${batch.produceName}, ${_roomLabel(batch.roomId)}, $timeLabel, ${batch.quantityCrates} crates'
          '${batch.isStressed ? ", stress penalty minus ${batch.stressPenaltyHours} hours" : ""}'
          '${isExpired ? ", critical inspect immediately" : ""}',
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: borderColor,
            width: isTop || isExpired ? 1.6 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isExpired
                        ? const Color(0xFFFEE2E2)
                        : isTop
                        ? const Color(0xFFFEF3C7)
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isExpired
                            ? Icons.warning_amber_rounded
                            : isTop
                            ? Icons.priority_high_rounded
                            : Icons.schedule_outlined,
                        size: 14,
                        color: isExpired
                            ? const Color(0xFF991B1B)
                            : isTop
                            ? const Color(0xFF92400E)
                            : const Color(0xFF475569),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          rankText,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: isExpired
                                ? const Color(0xFF991B1B)
                                : isTop
                                ? const Color(0xFF92400E)
                                : const Color(0xFF475569),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  _roomLabel(batch.roomId),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  '${batch.batchCode} ${batch.produceName}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _headerNavy,
                  ),
                ),
                Text(
                  timeLabel,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: isExpired || batch.isStressed
                        ? const Color(0xFFB91C1C)
                        : const Color(0xFF0F766E),
                  ),
                ),
              ],
            ),
            if (isExpired) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFFFCA5A5)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 14,
                      color: Color(0xFF991B1B),
                    ),
                    SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'CRITICAL - INSPECT IMMEDIATELY',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF991B1B),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (batch.isStressed) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.local_fire_department_outlined,
                      size: 14,
                      color: Color(0xFFDC2626),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'STRESS PENALTY: -${batch.stressPenaltyHours}h (BR-03)',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFB91C1C),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              '${batch.quantityCrates} Crates',
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
            ),
          ],
        ),
      ),
    );
  }

  String _formatRemaining(Duration remaining, bool isExpired) {
    if (isExpired) return '0 hrs left';
    final hours = remaining.inHours;
    if (hours < 48) return '$hours hrs left';
    final days = (hours / 24).round();
    return '$days days left';
  }

  Widget _buildBottomDispatchBar(
    BuildContext context,
    FefoProvider provider,
    InventoryBatch topBatch,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Semantics(
        button: true,
        enabled: provider.canModify,
        label: provider.canModify
            ? 'Dispatch ${topBatch.batchCode} batch'
            : 'Read-only auditor role. Dispatch button disabled.',
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _headerNavy,
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFFCBD5E1),
              disabledForegroundColor: const Color(0xFF475569),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: provider.canModify
                ? () async {
                    try {
                      await provider.dispatchBatch(
                        topBatch.batchId,
                        widget.currentStaffId,
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Dispatched ${topBatch.batchCode} (${topBatch.produceName})',
                            ),
                          ),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(SnackBar(content: Text(e.toString())));
                      }
                    }
                  }
                : null,
            child: Text(
              'DISPATCH ${topBatch.batchCode} BATCH →',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showRegisterBatchSheet(
    BuildContext context,
    FefoProvider provider,
  ) async {
    final codeCtrl = TextEditingController();
    final produceCtrl = TextEditingController();
    final cratesCtrl = TextEditingController();
    String selectedRoomId = widget.roomNames.keys.first;
    DateTime? selectedExpiry = DateTime.now().add(const Duration(days: 5));
    String? inlineError;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(sheetContext).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Register New Batch',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: _headerNavy,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: codeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Batch Code (e.g. #B-104)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: produceCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Produce Name (e.g. Spinach)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: cratesCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Quantity (Crates)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedRoomId,
                      decoration: const InputDecoration(
                        labelText: 'Cold Room',
                        border: OutlineInputBorder(),
                      ),
                      items: widget.roomNames.entries
                          .map(
                            (e) => DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setSheetState(() => selectedRoomId = value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        alignment: Alignment.centerLeft,
                      ),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: sheetContext,
                          initialDate:
                              selectedExpiry ??
                              DateTime.now().add(const Duration(days: 5)),
                          firstDate: DateTime.now().subtract(
                            const Duration(days: 30),
                          ),
                          lastDate: DateTime.now().add(
                            const Duration(days: 365),
                          ),
                        );
                        if (picked != null) {
                          setSheetState(() => selectedExpiry = picked);
                        }
                      },
                      icon: const Icon(Icons.calendar_today_outlined, size: 18),
                      label: Text(
                        selectedExpiry == null
                            ? 'Select Initial Expiry Date'
                            : 'Expiry: ${selectedExpiry!.toLocal().toString().split(' ').first}',
                      ),
                    ),
                    if (inlineError != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        inlineError!,
                        style: const TextStyle(
                          color: Color(0xFFB91C1C),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _accentTeal,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () async {
                          final crates =
                              int.tryParse(cratesCtrl.text.trim()) ?? 0;
                          final now = DateTime.now();
                          final batch = InventoryBatch(
                            batchId: 'batch-${now.millisecondsSinceEpoch}',
                            batchCode: codeCtrl.text.trim(),
                            produceName: produceCtrl.text.trim(),
                            quantityCrates: crates,
                            roomId: selectedRoomId,
                            arrivalDate: now,
                            initialExpiryDate: selectedExpiry ?? now,
                            effectiveExpiryDate: selectedExpiry ?? now,
                          );

                          try {
                            await provider.registerBatch(batch);
                            if (sheetContext.mounted) {
                              Navigator.of(sheetContext).pop();
                            }
                          } catch (e) {
                            setSheetState(() {
                              inlineError = e is ValidationException
                                  ? e.message
                                  : e.toString();
                            });
                          }
                        },
                        child: const Text('Save Batch'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    codeCtrl.dispose();
    produceCtrl.dispose();
    cratesCtrl.dispose();
  }
}
