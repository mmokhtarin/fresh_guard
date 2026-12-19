// Requirements: FR-SUS-01 (SDG 12.3), NFR-SUS-02 (WCAG 2.2 AA)
// Displays total crates saved against the 20%–30% annual spoilage baseline on UI-06.

import 'package:flutter/material.dart';

/// Green sustainability summary banner displayed at the top of UI-06.
///
/// Shows [totalCratesSaved] against FreshGuard IoT's documented 20%–30% annual
/// perishable loss baseline, paired with an `SDG 12.3` chip. Uses [Wrap] and
/// flexible text so the layout holds cleanly at 200% text scaling.
class CratesSavedBanner extends StatelessWidget {
  /// Total crates rescued from breach spoilage (FR-SUS-01).
  final int totalCratesSaved;

  /// Creates a [CratesSavedBanner].
  const CratesSavedBanner({
    super.key,
    required this.totalCratesSaved,
  });

  @override
  Widget build(BuildContext context) {
    const Color bgGreen = Color(0xFFE6F4EA);
    const Color borderGreen = Color(0xFFB7DFC4);
    const Color darkGreen = Color(0xFF0F5132);
    const Color badgeTeal = Color(0xFF0D9488);

    return Semantics(
      container: true,
      label:
          '$totalCratesSaved crates saved. Dispatched before spoilage versus 20 to 30 percent annual loss baseline. SDG 12.3.',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bgGreen,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderGreen, width: 1.2),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: badgeTeal,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.verified_outlined,
                color: Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '$totalCratesSaved Crates Saved',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: darkGreen,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: borderGreen),
                        ),
                        child: const Text(
                          'SDG 12.3',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: darkGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Dispatched before spoilage (vs 20%–30% loss)',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF1E5E3E),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}