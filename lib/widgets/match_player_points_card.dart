import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/mock_database.dart';
import '../theme/glass_components.dart';

/// Displays total match points for every player across both teams once a match is completed.
/// Visible to both public spectators and logged-in users/scorers.
class MatchPlayerPointsCard extends StatelessWidget {
  final MatchModel match;
  final MockDatabase db;

  const MatchPlayerPointsCard({
    super.key,
    required this.match,
    required this.db,
  });

  @override
  Widget build(BuildContext context) {
    final entries = db.getMatchPlayerPoints(match.id);
    if (entries.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xEBFFFFFF), Color(0xDCF5F8FC)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: GlassTokens.glassHairline),
        boxShadow: GlassTokens.softShadow(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: GlassTokens.electricBlue.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.leaderboard_rounded, size: 15, color: GlassTokens.electricBlue),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MATCH PLAYER POINTS',
                      style: TextStyle(
                        color: GlassTokens.inkPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                    Text(
                      'Top-order wkts (25 pts) > Middle (20) > Lower (15)',
                      style: TextStyle(
                        color: GlassTokens.inkSecondary,
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: GlassTokens.bgLightBlue,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: GlassTokens.glassHairline),
                ),
                child: Text(
                  '${entries.length} Players',
                  style: const TextStyle(
                    color: GlassTokens.inkSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...List.generate(entries.length, (index) {
            final e = entries[index];
            final isMotm = (match.playerOfTheMatchId != null && e.playerId == match.playerOfTheMatchId) ||
                ((match.playerOfTheMatchName ?? '').isNotEmpty && e.playerName == match.playerOfTheMatchName);

            final statParts = <String>[];
            if (e.runs > 0 || e.balls > 0) {
              statParts.add('${e.runs}(${e.balls})');
            }
            if (e.wickets > 0) {
              final orderBits = <String>[];
              if (e.topOrderWickets > 0) orderBits.add('${e.topOrderWickets} Top');
              if (e.middleOrderWickets > 0) orderBits.add('${e.middleOrderWickets} Mid');
              if (e.lowerOrderWickets > 0) orderBits.add('${e.lowerOrderWickets} Low');
              statParts.add(
                orderBits.isNotEmpty
                    ? '${e.wickets}W (${orderBits.join(", ")})'
                    : '${e.wickets}W',
              );
            }
            if (e.catches > 0) {
              statParts.add('${e.catches}C');
            }
            final statSummary = statParts.isEmpty ? 'Played' : statParts.join(' • ');

            return Container(
              margin: EdgeInsets.only(bottom: index == entries.length - 1 ? 0 : 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: isMotm ? const Color(0xFFFEF3C7).withValues(alpha: 0.7) : Colors.white.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: isMotm
                      ? const Color(0xFFF59E0B).withValues(alpha: 0.5)
                      : GlassTokens.glassHairline,
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    child: Text(
                      '#${index + 1}',
                      style: TextStyle(
                        color: index == 0 ? const Color(0xFFB45309) : GlassTokens.inkSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                e.playerName,
                                style: const TextStyle(
                                  color: GlassTokens.inkPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: e.isWinningTeam
                                    ? const Color(0xFFECFDF5)
                                    : GlassTokens.bgLightBlue,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                e.teamShortName,
                                style: TextStyle(
                                  color: e.isWinningTeam ? const Color(0xFF047857) : GlassTokens.inkSecondary,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (isMotm) ...[
                              const SizedBox(width: 5),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFDE68A),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  '🏆 MOTM',
                                  style: TextStyle(
                                    color: Color(0xFF92400E),
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          statSummary,
                          style: const TextStyle(
                            color: GlassTokens.inkSecondary,
                            fontSize: 10.5,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: GlassTokens.electricBlue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${e.totalPoints.toStringAsFixed(1)} pts',
                      style: const TextStyle(
                        color: GlassTokens.electricBlue,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
