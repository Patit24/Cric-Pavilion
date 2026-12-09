import 'package:flutter/material.dart';
import '../../models/models.dart';

/// Interactive modal sheet allowing the scorer to record No-Balls with batsman runs,
/// Wide balls with additional runs, Byes, and Leg-Byes with exact run attribution.
class ExtrasScoringSheet extends StatefulWidget {
  final Innings innings;
  final Player? striker;
  final Player? nonStriker;
  final Player? bowler;
  final Function({
    required ExtrasType extrasType,
    required int extrasRuns,
    required int runsBatter,
  }) onConfirmExtras;

  const ExtrasScoringSheet({
    super.key,
    required this.innings,
    this.striker,
    this.nonStriker,
    this.bowler,
    required this.onConfirmExtras,
  });

  static void show(
    BuildContext context, {
    required Innings innings,
    Player? striker,
    Player? nonStriker,
    Player? bowler,
    required Function({
      required ExtrasType extrasType,
      required int extrasRuns,
      required int runsBatter,
    }) onConfirmExtras,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ExtrasScoringSheet(
        innings: innings,
        striker: striker,
        nonStriker: nonStriker,
        bowler: bowler,
        onConfirmExtras: onConfirmExtras,
      ),
    );
  }

  @override
  State<ExtrasScoringSheet> createState() => _ExtrasScoringSheetState();
}

class _ExtrasScoringSheetState extends State<ExtrasScoringSheet> {
  ExtrasType _selectedType = ExtrasType.noBall;
  int _batRuns = 0; // Runs off the bat for No-Ball
  int _additionalRanRuns = 0; // Extra runs ran for Wide (0, 1, 2, 3, 4)
  int _byeRuns = 1; // 1, 2, 3, 4 for Bye / Leg-Bye

  Color _accentFor(ExtrasType type) {
    switch (type) {
      case ExtrasType.noBall:
        return const Color(0xFFDC2626);
      case ExtrasType.wide:
        return const Color(0xFFD97706);
      case ExtrasType.bye:
        return const Color(0xFF2563EB);
      case ExtrasType.legBye:
        return const Color(0xFF009270);
      default:
        return const Color(0xFF009270);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strikerName = widget.striker?.fullName.isNotEmpty == true
        ? widget.striker!.fullName
        : 'Striker';
    final accent = _accentFor(_selectedType);

    int totalRuns = 0;
    int calculatedExtrasRuns = 0;
    int calculatedBatRuns = 0;
    String breakdownText = '';

    switch (_selectedType) {
      case ExtrasType.noBall:
        calculatedExtrasRuns = 1;
        calculatedBatRuns = _batRuns;
        totalRuns = 1 + _batRuns;
        breakdownText = _batRuns > 0
            ? '1 NB (Extra) + $_batRuns Off Bat ($strikerName) = $totalRuns Runs • Free Hit Awarded'
            : '1 NB (Extra) • Free Hit Awarded • 0 Runs off bat';
        break;
      case ExtrasType.wide:
        calculatedExtrasRuns = 1 + _additionalRanRuns;
        calculatedBatRuns = 0;
        totalRuns = calculatedExtrasRuns;
        breakdownText = _additionalRanRuns > 0
            ? '1 Wide Penalty + $_additionalRanRuns Additional = $totalRuns Wides Total'
            : '1 Wide Penalty (Not a legal delivery)';
        break;
      case ExtrasType.bye:
        calculatedExtrasRuns = _byeRuns;
        calculatedBatRuns = 0;
        totalRuns = _byeRuns;
        breakdownText =
            '$_byeRuns Bye(s) • Legal Delivery • Not charged to bowler';
        break;
      case ExtrasType.legBye:
        calculatedExtrasRuns = _byeRuns;
        calculatedBatRuns = 0;
        totalRuns = _byeRuns;
        breakdownText =
            '$_byeRuns Leg-Bye(s) • Legal Delivery • Not charged to bowler';
        break;
      case ExtrasType.penalty:
        calculatedExtrasRuns = 5;
        calculatedBatRuns = 0;
        totalRuns = 5;
        breakdownText = '5 Penalty Runs awarded to batting team';
        break;
      default:
        break;
    }

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Container(
          padding: EdgeInsets.only(
            top: 12,
            left: 18,
            right: 18,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          decoration: const BoxDecoration(
            color: Color(0xFFF8FAFC),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: Color(0xFF009270), width: 2)),
            boxShadow: [
              BoxShadow(
                color: Color(0x1F0F172A),
                blurRadius: 24,
                offset: Offset(0, -6),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Header
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: const Icon(
                        Icons.flash_on_rounded,
                        color: Color(0xFFD97706),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Record Extras & Runs',
                            style: TextStyle(
                              color: Color(0xFF0F172A),
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                              letterSpacing: -0.2,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Select extra type and any runs scored off the delivery',
                            style: TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          color: Color(0xFF475569),
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Segmented Extra Type Selector
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0).withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      _buildTypeTab(
                        ExtrasType.noBall,
                        'No-Ball (NB)',
                        const Color(0xFFDC2626),
                      ),
                      const SizedBox(width: 4),
                      _buildTypeTab(
                        ExtrasType.wide,
                        'Wide (WD)',
                        const Color(0xFFD97706),
                      ),
                      const SizedBox(width: 4),
                      _buildTypeTab(
                        ExtrasType.bye,
                        'Bye (B)',
                        const Color(0xFF2563EB),
                      ),
                      const SizedBox(width: 4),
                      _buildTypeTab(
                        ExtrasType.legBye,
                        'Leg-Bye (LB)',
                        const Color(0xFF009270),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Runs Selection Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: accent.withValues(alpha: 0.28)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x080F172A),
                        blurRadius: 10,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Icon(
                              _selectedType == ExtrasType.noBall
                                  ? Icons.sports_cricket_rounded
                                  : (_selectedType == ExtrasType.wide
                                      ? Icons.swap_horiz_rounded
                                      : Icons.directions_run_rounded),
                              color: accent,
                              size: 14,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _selectedType == ExtrasType.noBall
                                  ? 'Runs Scored off Bat by $strikerName'
                                  : (_selectedType == ExtrasType.wide
                                      ? 'Additional Runs Ran / Boundary'
                                      : '${_selectedType == ExtrasType.bye ? "Byes" : "Leg-Byes"} Runs Ran'),
                              style: const TextStyle(
                                color: Color(0xFF0F172A),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (_selectedType == ExtrasType.noBall)
                        Row(
                          children: [
                            _buildRunChip('0', 'No Run', _batRuns == 0,
                                () => setState(() => _batRuns = 0)),
                            const SizedBox(width: 6),
                            _buildRunChip('1', '1 Run', _batRuns == 1,
                                () => setState(() => _batRuns = 1)),
                            const SizedBox(width: 6),
                            _buildRunChip('2', '2 Runs', _batRuns == 2,
                                () => setState(() => _batRuns = 2)),
                            const SizedBox(width: 6),
                            _buildRunChip('3', '3 Runs', _batRuns == 3,
                                () => setState(() => _batRuns = 3)),
                            const SizedBox(width: 6),
                            _buildRunChip('4', 'Four', _batRuns == 4,
                                () => setState(() => _batRuns = 4),
                                highlightColor: const Color(0xFF2563EB)),
                            const SizedBox(width: 6),
                            _buildRunChip('6', 'Six', _batRuns == 6,
                                () => setState(() => _batRuns = 6),
                                highlightColor: const Color(0xFF7C3AED)),
                          ],
                        )
                      else if (_selectedType == ExtrasType.wide)
                        Row(
                          children: [
                            _buildRunChip('+0', '1 Wd', _additionalRanRuns == 0,
                                () => setState(() => _additionalRanRuns = 0)),
                            const SizedBox(width: 6),
                            _buildRunChip('+1', '2 Wd', _additionalRanRuns == 1,
                                () => setState(() => _additionalRanRuns = 1)),
                            const SizedBox(width: 6),
                            _buildRunChip('+2', '3 Wd', _additionalRanRuns == 2,
                                () => setState(() => _additionalRanRuns = 2)),
                            const SizedBox(width: 6),
                            _buildRunChip('+3', '4 Wd', _additionalRanRuns == 3,
                                () => setState(() => _additionalRanRuns = 3)),
                            const SizedBox(width: 6),
                            _buildRunChip('+4', '5 Wd', _additionalRanRuns == 4,
                                () => setState(() => _additionalRanRuns = 4),
                                highlightColor: const Color(0xFF2563EB)),
                          ],
                        )
                      else
                        Row(
                          children: [
                            _buildRunChip('1', '1 Run', _byeRuns == 1,
                                () => setState(() => _byeRuns = 1)),
                            const SizedBox(width: 8),
                            _buildRunChip('2', '2 Runs', _byeRuns == 2,
                                () => setState(() => _byeRuns = 2)),
                            const SizedBox(width: 8),
                            _buildRunChip('3', '3 Runs', _byeRuns == 3,
                                () => setState(() => _byeRuns = 3)),
                            const SizedBox(width: 8),
                            _buildRunChip('4', 'Four', _byeRuns == 4,
                                () => setState(() => _byeRuns = 4),
                                highlightColor: const Color(0xFF2563EB)),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Live Calculation Breakdown Banner
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'TOTAL BALL SCORE',
                              style: TextStyle(
                                color: Color(0xFF065F46),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              breakdownText,
                              style: const TextStyle(
                                color: Color(0xFF047857),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFF6EE7B7)),
                        ),
                        child: Text(
                          '+$totalRuns RUNS',
                          style: const TextStyle(
                            color: Color(0xFF009270),
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Confirm Button
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onConfirmExtras(
                      extrasType: _selectedType,
                      extrasRuns: calculatedExtrasRuns,
                      runsBatter: calculatedBatRuns,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF009270),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Record Extras Delivery (+$totalRuns Runs)',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      letterSpacing: 0.1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTypeTab(ExtrasType type, String label, Color color) {
    final isSelected = _selectedType == type;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedType = type),
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? color.withValues(alpha: 0.65) : Colors.transparent,
              width: 1.3,
            ),
            boxShadow: isSelected
                ? const [
                    BoxShadow(
                      color: Color(0x120F172A),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? color : const Color(0xFF475569),
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }

  Widget _buildRunChip(
    String primary,
    String subtitle,
    bool isSelected,
    VoidCallback onTap, {
    Color highlightColor = const Color(0xFF009270),
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: isSelected ? highlightColor : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? highlightColor : const Color(0xFFE2E8F0),
              width: isSelected ? 1.5 : 1,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: highlightColor.withValues(alpha: 0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                primary,
                style: TextStyle(
                  color: isSelected ? Colors.white : const Color(0xFF0F172A),
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  color: isSelected
                      ? Colors.white.withValues(alpha: 0.9)
                      : const Color(0xFF64748B),
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
