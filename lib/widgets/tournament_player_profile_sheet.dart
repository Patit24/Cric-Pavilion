import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/mock_database.dart';
import '../theme/neo_glass_theme.dart';
import '../utils/image_provider_helper.dart';

class TournamentPlayerProfileSheet extends StatelessWidget {
  final TournamentPlayerProfile profile;
  final String tournamentName;

  const TournamentPlayerProfileSheet({
    super.key,
    required this.profile,
    required this.tournamentName,
  });

  static void show(
    BuildContext context,
    MockDatabase db,
    String tournamentId,
    String playerId,
  ) {
    final profile = db.getTournamentPlayerProfile(tournamentId, playerId);
    if (profile == null) return;
    final tourn = db.getTournament(tournamentId);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => TournamentPlayerProfileSheet(
        profile: profile,
        tournamentName: tourn?.name ?? 'Tournament',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 64),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              // Hero header
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: NeoGlassTheme.neonGradient,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: Colors.white.withValues(alpha: 0.25),
                      backgroundImage: safeImageProvider(profile.photoUrl),
                      child: safeImageProvider(profile.photoUrl) == null
                          ? Text(
                              profile.playerName.isNotEmpty
                                  ? profile.playerName[0].toUpperCase()
                                  : 'P',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.playerName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${profile.teamName} • ${profile.roleLabel}',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            tournamentName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        children: [
                          Text(
                            profile.mvpPoints.toStringAsFixed(0),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const Text(
                            'MVP PTS',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _sectionTitle('Batting Performance'),
              const SizedBox(height: 8),
              _statsGrid([
                _StatTile('Matches', '${profile.matches}'),
                _StatTile('Innings', '${profile.innings}'),
                _StatTile('Runs', '${profile.runs}'),
                _StatTile('Highest', '${profile.highestScore}'),
                _StatTile('Average', profile.battingAverage.toStringAsFixed(1)),
                _StatTile('Strike Rate', profile.strikeRate.toStringAsFixed(1)),
                _StatTile('4s / 6s', '${profile.fours} / ${profile.sixes}'),
                _StatTile('50s / 100s', '${profile.fifties} / ${profile.hundreds}'),
              ]),
              const SizedBox(height: 16),
              _sectionTitle('Bowling Performance'),
              const SizedBox(height: 8),
              _statsGrid([
                _StatTile('Overs', profile.oversBowled),
                _StatTile('Wickets', '${profile.wickets}'),
                _StatTile('Runs Conc.', '${profile.runsConceded}'),
                _StatTile('Economy', profile.economy.toStringAsFixed(2)),
                _StatTile('Best Bowling', profile.bestBowling),
                _StatTile('Maidens', '${profile.maidens}'),
              ]),
              const SizedBox(height: 16),
              _sectionTitle('Fielding & Awards'),
              const SizedBox(height: 8),
              _statsGrid([
                _StatTile('Catches', '${profile.catches}'),
                _StatTile('Run Outs', '${profile.runOuts}'),
                _StatTile('Stumpings', '${profile.stumpings}'),
                _StatTile('POTM Awards', '${profile.potmAwards}'),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) => Text(
        title,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w900,
          color: Color(0xFF0F172A),
        ),
      );

  Widget _statsGrid(List<_StatTile> items) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.45,
      ),
      itemBuilder: (_, i) {
        final item = items[i];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                item.value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF0F172A),
                ),
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                item.label,
                style: const TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF64748B),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatTile {
  final String label;
  final String value;
  _StatTile(this.label, this.value);
}
