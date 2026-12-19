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
                style: TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 12.5,
                ),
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
                      onPressed: () => _showRegisterBatchSheet(context, provider),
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
            child: _buildTabButton(
              index: 1,
              label: 'Dispatched History',
            ),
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
}