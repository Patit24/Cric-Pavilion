import 'package:flutter/material.dart';
import '../../models/models.dart';
import '../../services/cricket_rules_engine.dart';
import '../../theme/neo_glass_theme.dart';

class WicketDialog extends StatefulWidget {
  final Player striker;
  final Player nonStriker;
  final List<Player> battingTeamPlayers;
  final List<Player> bowlingTeamPlayers;
  final List<Delivery> deliveries;
  final String inningsId;
  final int currentWickets;
  final Function({
    required DismissalType dismissalType,
    required String dismissedPlayerId,
    String? fielderId,
    String? nextBatterId,
  }) onConfirmWicket;

  const WicketDialog({
    super.key,
    required this.striker,
    required this.nonStriker,
    required this.battingTeamPlayers,
    required this.bowlingTeamPlayers,
    required this.deliveries,
    required this.inningsId,
    required this.currentWickets,
    required this.onConfirmWicket,
  });

  @override
  State<WicketDialog> createState() => _WicketDialogState();
}

class _WicketDialogState extends State<WicketDialog> {
  DismissalType selectedType = DismissalType.caught;
  late String dismissedBatterId;
  String? selectedFielderId;

  @override
  void initState() {
    super.initState();
    dismissedBatterId = widget.striker.id;
    if (widget.bowlingTeamPlayers.isNotEmpty) {
      selectedFielderId = widget.bowlingTeamPlayers.first.id;
    }
  }

  String _playerName(Player p) {
    final fn = p.fullName.trim();
    if (fn.isNotEmpty) return fn;
    final dn = p.displayName.trim();
    if (dn.isNotEmpty) return dn;
    return 'Batter';
  }

  @override
  Widget build(BuildContext context) {
    final availableDugout = CricketRulesEngine.getAvailableIncomingBatsmen(
      teamPlayers: widget.battingTeamPlayers,
      deliveries: widget.deliveries,
      inningsId: widget.inningsId,
      currentStrikerId: widget.striker.id,
      currentNonStrikerId: widget.nonStriker.id,
      dismissedPlayerId: dismissedBatterId,
    );

    final isAllOutAfterThis = widget.currentWickets + 1 >= 10 || availableDugout.isEmpty;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: NeoGlassDialog(
          glowColor: NeoGlassTheme.neonRose,
          padding: const EdgeInsets.all(20),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: NeoGlassTheme.neonRose.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: NeoGlassTheme.neonRose.withValues(alpha: 0.5)),
                  ),
                  child: const Icon(Icons.sports_cricket, color: NeoGlassTheme.neonRose, size: 20),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'WICKET DISMISSAL',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: NeoGlassTheme.neonRose,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const Text(
                      'Select Dismissal Type & Out Batter',
                      style: TextStyle(fontSize: 11, color: GlassTokens.inkSecondary),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Out Player Choice
              const Text('Dismissed Batter:', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: GlassTokens.inkSecondary)),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: Text(
                        '★ ${_playerName(widget.striker)} (Striker)',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: dismissedBatterId == widget.striker.id ? Colors.white : GlassTokens.inkPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      selected: dismissedBatterId == widget.striker.id,
                      selectedColor: GlassTokens.mintGreen,
                      checkmarkColor: Colors.white,
                      backgroundColor: Colors.white,
                      side: BorderSide(
                        color: dismissedBatterId == widget.striker.id
                            ? GlassTokens.mintGreen
                            : GlassTokens.glassHairline,
                      ),
                      onSelected: (val) {
                        setState(() => dismissedBatterId = widget.striker.id);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: Text(
                        '• ${_playerName(widget.nonStriker)} (Non-Striker)',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: dismissedBatterId == widget.nonStriker.id ? Colors.white : GlassTokens.inkPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      selected: dismissedBatterId == widget.nonStriker.id,
                      selectedColor: GlassTokens.mintGreen,
                      checkmarkColor: Colors.white,
                      backgroundColor: Colors.white,
                      side: BorderSide(
                        color: dismissedBatterId == widget.nonStriker.id
                            ? GlassTokens.mintGreen
                            : GlassTokens.glassHairline,
                      ),
                      onSelected: (val) {
                        setState(() => dismissedBatterId = widget.nonStriker.id);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Dismissal Mode
              const Text('Dismissal Type:', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: GlassTokens.inkSecondary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: DismissalType.values.map((type) {
                  final isSelected = selectedType == type;
                  return ChoiceChip(
                    label: Text(
                      type.name.toUpperCase(),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: isSelected ? Colors.white : GlassTokens.inkSecondary,
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: NeoGlassTheme.neonRose,
                    backgroundColor: Colors.white,
                    onSelected: (val) {
                      setState(() => selectedType = type);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),

              // Fielder dropdown for caught/run-out/stumped
              if (selectedType == DismissalType.caught || selectedType == DismissalType.runOut || selectedType == DismissalType.stumped) ...[
                const Text('Fielder Involved:', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: GlassTokens.inkSecondary)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: selectedFielderId,
                  isExpanded: true,
                  dropdownColor: Colors.white,
                  style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 12),
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: GlassTokens.glassHairline)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: GlassTokens.glassHairline)),
                  ),
                  items: widget.bowlingTeamPlayers.map((p) {
                    final name = p.fullName.isNotEmpty ? p.fullName : p.displayName;
                    return DropdownMenuItem(value: p.id, child: Text(name, overflow: TextOverflow.ellipsis));
                  }).toList(),
                  onChanged: (val) => setState(() => selectedFielderId = val),
                ),
                const SizedBox(height: 12),
              ],

              // Confirm Wicket Button (next batter is chosen in a separate popup afterwards)
              NeoGlassButton(
                onPressed: () {
                  Navigator.pop(context);
                  widget.onConfirmWicket(
                    dismissalType: selectedType,
                    dismissedPlayerId: dismissedBatterId,
                    fielderId: selectedFielderId,
                    nextBatterId: null,
                  );
                },
                gradient: const LinearGradient(
                  colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
                ),
                child: Text(
                  isAllOutAfterThis ? 'Confirm Wicket (All Out)' : 'Confirm Wicket (Out)',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
                ),
              ),
          ],
        ),
        ),
      ),
    );
  }
}
