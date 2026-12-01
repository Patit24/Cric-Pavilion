import 'package:flutter/material.dart';
import '../../models/models.dart';
import '../../theme/neo_glass_theme.dart';

class CreaseHudWidget extends StatelessWidget {
  final Innings innings;
  final Player? striker;
  final Player? nonStriker;
  final Player? bowler;
  final BattingScorecard strikerCard;
  final BattingScorecard nonStrikerCard;
  final BowlingScorecard bowlerCard;
  final VoidCallback? onSwapEnds;
  final VoidCallback? onChangeBowler;
  final VoidCallback? onChangeStriker;
  final VoidCallback? onChangeNonStriker;
  final VoidCallback? onChangeOpeningCrease;

  const CreaseHudWidget({
    super.key,
    required this.innings,
    required this.striker,
    required this.nonStriker,
    required this.bowler,
    required this.strikerCard,
    required this.nonStrikerCard,
    required this.bowlerCard,
    this.onSwapEnds,
    this.onChangeBowler,
    this.onChangeStriker,
    this.onChangeNonStriker,
    this.onChangeOpeningCrease,
  });

  String _playerName(Player? p, String fallback) {
    if (p == null) return fallback;
    final fn = p.fullName.trim();
    if (fn.isNotEmpty) return fn;
    final dn = p.displayName.trim();
    if (dn.isNotEmpty) return dn;
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // BATTERS TABLE CONTAINER
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: const [
              BoxShadow(color: Color(0x0A0F172A), blurRadius: 12, offset: Offset(0, 4)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.sports_cricket_rounded, size: 16, color: Color(0xFF047857)),
                      SizedBox(width: 6),
                      Text(
                        'BATTERS AT CREASE',
                        style: TextStyle(
                          color: Color(0xFF047857),
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.9,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (onChangeOpeningCrease != null)
                        InkWell(
                          onTap: onChangeOpeningCrease,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            margin: const EdgeInsets.only(right: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFA7F3D0)),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.edit, size: 11, color: Color(0xFF047857)),
                                SizedBox(width: 4),
                                Text(
                                  'Change Openers',
                                  style: TextStyle(color: Color(0xFF047857), fontSize: 10.5, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (onSwapEnds != null)
                        InkWell(
                          onTap: onSwapEnds,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFBEB),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFFDE68A)),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.swap_horiz_rounded, size: 14, color: Color(0xFFB45309)),
                                SizedBox(width: 4),
                                Text(
                                  'Swap Ends',
                                  style: TextStyle(
                                    color: Color(0xFFB45309),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Table Headers
              const Row(
                children: [
                  Expanded(flex: 8, child: Text('Batter', style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 10, fontWeight: FontWeight.bold))),
                  Expanded(flex: 2, child: Text('R (B)', textAlign: TextAlign.right, style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 10, fontWeight: FontWeight.bold))),
                  Expanded(flex: 1, child: Text('4s', textAlign: TextAlign.right, style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 10, fontWeight: FontWeight.bold))),
                  Expanded(flex: 1, child: Text('6s', textAlign: TextAlign.right, style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 10, fontWeight: FontWeight.bold))),
                  Expanded(flex: 2, child: Text('SR', textAlign: TextAlign.right, style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 10, fontWeight: FontWeight.bold))),
                ],
              ),
              const Divider(color: GlassTokens.glassHairline, height: 12),

              // STRIKER ROW
              Container(
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFA7F3D0)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 8,
                      child: Row(
                        children: [
                          Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.65)),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('★', style: TextStyle(color: Color(0xFFB45309), fontSize: 9, fontWeight: FontWeight.w900)),
                                SizedBox(width: 2),
                                Text('STRIKE', style: TextStyle(color: Color(0xFF92400E), fontSize: 8.5, fontWeight: FontWeight.w900, letterSpacing: 0.3)),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Text(
                              _playerName(striker, 'Striker'),
                              style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 12.5, fontWeight: FontWeight.bold),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: RichText(
                        textAlign: TextAlign.right,
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: '${strikerCard.runs} ',
                              style: const TextStyle(
                                color: GlassTokens.inkPrimary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            TextSpan(
                              text: '(${strikerCard.balls})',
                              style: const TextStyle(
                                color: GlassTokens.inkSecondary,
                                fontSize: 10,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(flex: 1, child: Text('${strikerCard.fours}', textAlign: TextAlign.right, style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 11, fontFeatures: [FontFeature.tabularFigures()]))),
                    Expanded(flex: 1, child: Text('${strikerCard.sixes}', textAlign: TextAlign.right, style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 11, fontFeatures: [FontFeature.tabularFigures()]))),
                    Expanded(flex: 2, child: Text(strikerCard.strikeRate.toStringAsFixed(1), textAlign: TextAlign.right, style: const TextStyle(color: Color(0xFF047857), fontSize: 11, fontWeight: FontWeight.bold, fontFeatures: [FontFeature.tabularFigures()]))),
                  ],
                ),
              ),
              const SizedBox(height: 4),

              // NON-STRIKER ROW
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                child: Row(
                  children: [
                    Expanded(
                      flex: 8,
                      child: Row(
                        children: [
                          const Text('• ', style: TextStyle(color: GlassTokens.inkMuted, fontSize: 13, fontWeight: FontWeight.bold)),
                          Expanded(
                            child: Text(
                              _playerName(nonStriker, 'Non-Striker'),
                              style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: RichText(
                        textAlign: TextAlign.right,
                        text: TextSpan(
                          children: [
                            TextSpan(text: '${nonStrikerCard.runs} ', style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 12, fontWeight: FontWeight.bold)),
                            TextSpan(text: '(${nonStrikerCard.balls})', style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 10)),
                          ],
                        ),
                      ),
                    ),
                    Expanded(flex: 1, child: Text('${nonStrikerCard.fours}', textAlign: TextAlign.right, style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11))),
                    Expanded(flex: 1, child: Text('${nonStrikerCard.sixes}', textAlign: TextAlign.right, style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11))),
                    Expanded(flex: 2, child: Text(nonStrikerCard.strikeRate.toStringAsFixed(1), textAlign: TextAlign.right, style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11))),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 10),

        // ACTIVE BOWLER CONTAINER
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: bowler == null ? Colors.amber.withValues(alpha: 0.6) : const Color(0xFFE2E8F0),
            ),
            boxShadow: const [
              BoxShadow(color: Color(0x0A0F172A), blurRadius: 12, offset: Offset(0, 4)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.sports_baseball_rounded, size: 15, color: Color(0xFF6D28D9)),
                      SizedBox(width: 6),
                      Text(
                        'ACTIVE BOWLER',
                        style: TextStyle(
                          color: Color(0xFF6D28D9),
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.9,
                        ),
                      ),
                    ],
                  ),
                  if (onChangeBowler != null)
                    InkWell(
                      onTap: onChangeBowler,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          gradient: bowler == null ? NeoGlassTheme.amberGoldGradient : null,
                          color: bowler == null ? null : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: bowler == null ? Colors.transparent : const Color(0xFFCBD5E1),
                          ),
                        ),
                        child: Row(
                          children: [
                            Text(
                              bowler == null ? 'Select Bowler' : 'Change',
                              style: TextStyle(
                                color: bowler == null ? Colors.black : const Color(0xFF0F172A),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 14,
                              color: bowler == null ? Colors.black : const Color(0xFF475569),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),

              if (bowler != null) ...[
                // Bowler Table Headers
                const Row(
                  children: [
                    Expanded(flex: 8, child: Text('Bowler', style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 10, fontWeight: FontWeight.bold))),
                    Expanded(flex: 2, child: Text('O', textAlign: TextAlign.right, style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 10, fontWeight: FontWeight.bold))),
                    Expanded(flex: 1, child: Text('M', textAlign: TextAlign.right, style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 10, fontWeight: FontWeight.bold))),
                    Expanded(flex: 1, child: Text('R', textAlign: TextAlign.right, style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 10, fontWeight: FontWeight.bold))),
                    Expanded(flex: 1, child: Text('W', textAlign: TextAlign.right, style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 10, fontWeight: FontWeight.bold))),
                    Expanded(flex: 2, child: Text('ECON', textAlign: TextAlign.right, style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 10, fontWeight: FontWeight.bold))),
                  ],
                ),
                const Divider(color: GlassTokens.glassHairline, height: 10),

                // Bowler Row
                Row(
                  children: [
                    Expanded(
                      flex: 8,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _playerName(bowler, 'Bowler'),
                            style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 12.5, fontWeight: FontWeight.bold),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            bowler!.bowlingStyle,
                            style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 9.5),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Expanded(flex: 2, child: Text(bowlerCard.oversStr, textAlign: TextAlign.right, style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 12, fontWeight: FontWeight.bold, fontFeatures: [FontFeature.tabularFigures()]))),
                    Expanded(flex: 1, child: Text('${bowlerCard.maidens}', textAlign: TextAlign.right, style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11, fontFeatures: [FontFeature.tabularFigures()]))),
                    Expanded(flex: 1, child: Text('${bowlerCard.runsConceded}', textAlign: TextAlign.right, style: const TextStyle(color: Color(0xFFB45309), fontSize: 12, fontWeight: FontWeight.bold, fontFeatures: [FontFeature.tabularFigures()]))),
                    Expanded(flex: 1, child: Text('${bowlerCard.wickets}', textAlign: TextAlign.right, style: const TextStyle(color: Color(0xFF047857), fontSize: 12, fontWeight: FontWeight.w900, fontFeatures: [FontFeature.tabularFigures()]))),
                    Expanded(flex: 2, child: Text(bowlerCard.economy.toStringAsFixed(2), textAlign: TextAlign.right, style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11, fontFeatures: [FontFeature.tabularFigures()]))),
                  ],
                ),
              ] else ...[
                InkWell(
                  onTap: onChangeBowler,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.touch_app, size: 16, color: Color(0xFFD97706)),
                        SizedBox(width: 8),
                        Text(
                          'Over Complete — Tap here to Select Next Bowler',
                          style: TextStyle(color: Color(0xFFD97706), fontSize: 11.5, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
