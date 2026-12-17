import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../services/mock_database.dart';
import '../scorer/full_scorecard_dialog.dart';
import '../../widgets/ad_banner_widget.dart';

class CompletedMatchesScreen extends StatefulWidget {
  const CompletedMatchesScreen({super.key});

  @override
  State<CompletedMatchesScreen> createState() => _CompletedMatchesScreenState();
}

class _CompletedMatchesScreenState extends State<CompletedMatchesScreen> {
  final _searchController = TextEditingController();
  String _selectedTournamentId = 'all';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = context.watch<MockDatabase>();
    final completed = db.completedMatches;
    final query = _searchController.text.trim().toLowerCase();

    final tournamentIdsWithCompleted = completed.map((m) => m.tournamentId).toSet();
    final completedTournaments = db.tournaments.where((t) => tournamentIdsWithCompleted.contains(t.id)).toList();

    final filtered = completed.where((m) {
      if (_selectedTournamentId == 'quick') {
        if (!m.isStandalone) return false;
      } else if (_selectedTournamentId != 'all' &&
          m.tournamentId != _selectedTournamentId) {
        return false;
      }
      if (query.isNotEmpty) {
        final teamA = db.getTeam(m.teamAId)?.name.toLowerCase() ?? '';
        final teamB = db.getTeam(m.teamBId)?.name.toLowerCase() ?? '';
        final stage = m.stage.toLowerCase();
        final venue = m.venue.toLowerCase();
        final tourn = db.getTournament(m.tournamentId);
        final tournName = tourn?.name.toLowerCase() ?? '';
        final tournShort = tourn?.shortName.toLowerCase() ?? '';

        return teamA.contains(query) ||
            teamB.contains(query) ||
            stage.contains(query) ||
            venue.contains(query) ||
            tournName.contains(query) ||
            tournShort.contains(query);
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        shape: const Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
        title: const Text(
          'Completed Matches',
          style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
              ),
              child: Text(
                '${completed.length} Finished',
                style: const TextStyle(color: Color(0xFF047857), fontSize: 12, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Clean Light Search & Filter Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _searchController,
                  style: const TextStyle(color: Color(0xFF0F172A), fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: 'Search results by match name, team, tournament, or ground...',
                    hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                    prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF009270), size: 20),
                    suffixIcon: (_searchController.text.isNotEmpty || _selectedTournamentId != 'all')
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, color: Color(0xFF64748B), size: 18),
                            onPressed: () => setState(() {
                              _searchController.clear();
                              _selectedTournamentId = 'all';
                            }),
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFF1F5F9),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF009270), width: 1.4),
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                if (completedTournaments.isNotEmpty || completed.any((m) => m.isStandalone)) ...[
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildTournChip(
                          label: 'All Results (${completed.length})',
                          isSelected: _selectedTournamentId == 'all' && query.isEmpty,
                          onTap: () {
                            setState(() {
                              _selectedTournamentId = 'all';
                              _searchController.clear();
                            });
                          },
                        ),
                        if (completed.any((m) => m.isStandalone))
                          _buildTournChip(
                            label: 'Quick Matches (${completed.where((m) => m.isStandalone).length})',
                            isSelected: _selectedTournamentId == 'quick',
                            onTap: () {
                              setState(() {
                                _selectedTournamentId =
                                    _selectedTournamentId == 'quick' ? 'all' : 'quick';
                                _searchController.clear();
                              });
                            },
                          ),
                        ...completedTournaments.map((tourn) {
                          final count = completed.where((m) => m.tournamentId == tourn.id).length;
                          final isSelected = _selectedTournamentId == tourn.id;
                          return _buildTournChip(
                            label: '${tourn.shortName.isNotEmpty ? tourn.shortName : tourn.name} ($count)',
                            isSelected: isSelected,
                            onTap: () {
                              setState(() {
                                _selectedTournamentId = isSelected ? 'all' : tourn.id;
                                _searchController.clear();
                              });
                            },
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Matches List
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          (query.isNotEmpty || _selectedTournamentId != 'all')
                              ? Icons.search_off_rounded
                              : Icons.sports_cricket_outlined,
                          color: const Color(0xFF94A3B8),
                          size: 52,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          (query.isNotEmpty || _selectedTournamentId != 'all')
                              ? 'No results found for this filter'
                              : 'No completed matches yet',
                          style: const TextStyle(color: Color(0xFF0F172A), fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32),
                          child: Text(
                            (query.isNotEmpty || _selectedTournamentId != 'all')
                                ? 'Try searching for another tournament, team, or reset filters.'
                                : 'Matches will permanently appear here with full ball-by-ball scorecards and career statistics once finalized.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
                          ),
                        ),
                        if (query.isNotEmpty || _selectedTournamentId != 'all') ...[
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: () {
                              setState(() {
                                _searchController.clear();
                                _selectedTournamentId = 'all';
                              });
                            },
                            icon: const Icon(Icons.refresh_rounded, size: 16),
                            label: const Text('Reset Search Filter'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF009270),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
                    itemCount: filtered.length + 1,
                    itemBuilder: (context, index) {
                      if (index == filtered.length) {
                        return const AdBannerWidget(
                          padding: EdgeInsets.only(top: 12, bottom: 4),
                        );
                      }
                      return _buildMatchCard(context, db, filtered[index]);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildMatchCard(BuildContext context, MockDatabase db, MatchModel m) {
    final teamA = db.getTeam(m.teamAId);
    final teamB = db.getTeam(m.teamBId);
    final inn1 = db.inningsList.where((i) => i.matchId == m.id && i.inningsNumber == 1).firstOrNull;
    final inn2 = db.inningsList.where((i) => i.matchId == m.id && i.inningsNumber == 2).firstOrNull;
    final tourn = m.isStandalone ? null : db.getTournament(m.tournamentId);

    String scoreForTeam(String teamId) {
      if (inn1 != null && inn1.battingTeamId == teamId) {
        return '${inn1.totalRuns}/${inn1.wickets} (${inn1.oversStr} ov)';
      }
      if (inn2 != null && inn2.battingTeamId == teamId) {
        return '${inn2.totalRuns}/${inn2.wickets} (${inn2.oversStr} ov)';
      }
      return '-';
    }

    final teamAScore = scoreForTeam(m.teamAId);
    final teamBScore = scoreForTeam(m.teamBId);
    final isTeamAWinner = m.winnerId == m.teamAId;
    final isTeamBWinner = m.winnerId == m.teamBId;
    final winnerName = db.getTeam(m.winnerId)?.name;
    final marginText = (m.winMargin ?? '').trim();
    final resultText = (winnerName != null && marginText.isNotEmpty)
        ? '$winnerName won by $marginText'
        : (marginText.isNotEmpty ? marginText : 'Match Completed');

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(color: Color(0x0A0F172A), blurRadius: 14, offset: Offset(0, 4)),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          showDialog(
            context: context,
            builder: (ctx) => FullScorecardDialog(match: m, db: db),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header: Tournament / Direct badge & Permanent Record pill
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: m.isStandalone ? const Color(0xFFFEF3C7) : const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      m.isStandalone ? 'Direct 2-Team Match' : (tourn?.name ?? 'Tournament'),
                      style: TextStyle(
                        color: m.isStandalone ? const Color(0xFFB45309) : const Color(0xFF047857),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${m.stage} • ${m.overs} Ov',
                      style: const TextStyle(color: Color(0xFF64748B), fontSize: 12, fontWeight: FontWeight.w600),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Icon(Icons.verified_rounded, color: Color(0xFF059669), size: 15),
                  const SizedBox(width: 4),
                  const Text(
                    'Permanent Record',
                    style: TextStyle(color: Color(0xFF059669), fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Team A Row
              _buildTeamScoreRow(
                teamName: teamA?.name ?? 'Team A',
                shortName: teamA?.shortName ?? 'A',
                color: teamA?.primaryColor ?? const Color(0xFF0284C7),
                scoreText: teamAScore,
                isWinner: isTeamAWinner,
              ),
              const SizedBox(height: 10),

              // Team B Row
              _buildTeamScoreRow(
                teamName: teamB?.name ?? 'Team B',
                shortName: teamB?.shortName ?? 'B',
                color: teamB?.primaryColor ?? const Color(0xFF009270),
                scoreText: teamBScore,
                isWinner: isTeamBWinner,
              ),

              const SizedBox(height: 14),
              const Divider(color: Color(0xFFF1F5F9), height: 1),
              const SizedBox(height: 12),

              // Footer: Result, MOTM, Venue & Scorecard CTA
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          resultText,
                          style: const TextStyle(
                            color: Color(0xFF047857),
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                        if ((m.playerOfTheMatchName ?? '').isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            '🏆 Man of the Match: ${m.playerOfTheMatchName}',
                            style: const TextStyle(
                              color: Color(0xFFB45309),
                              fontWeight: FontWeight.w700,
                              fontSize: 11.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        const SizedBox(height: 3),
                        Text(
                          '📍 ${m.venue} • ${DateFormat('d MMM y').format(m.dateTime)}',
                          style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5, fontWeight: FontWeight.w500),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (ctx) => FullScorecardDialog(match: m, db: db),
                      );
                    },
                    icon: const Icon(Icons.menu_book_rounded, size: 15),
                    label: const Text('Scorecard', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF0FDF4),
                      foregroundColor: const Color(0xFF047857),
                      elevation: 0,
                      side: BorderSide(color: const Color(0xFF10B981).withValues(alpha: 0.45)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTeamScoreRow({
    required String teamName,
    required String shortName,
    required Color color,
    required String scoreText,
    required bool isWinner,
  }) {
    final initial = shortName.trim().isNotEmpty ? shortName.trim()[0].toUpperCase() : 'T';
    return Row(
      children: [
        CircleAvatar(
          radius: 15,
          backgroundColor: color,
          child: Text(
            initial,
            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  teamName,
                  style: TextStyle(
                    color: const Color(0xFF0F172A),
                    fontSize: 15,
                    fontWeight: isWinner ? FontWeight.w800 : FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isWinner) ...[
                const SizedBox(width: 6),
                const Icon(Icons.emoji_events_rounded, color: Color(0xFFF59E0B), size: 15),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          scoreText,
          style: TextStyle(
            color: isWinner ? const Color(0xFF047857) : const Color(0xFF334155),
            fontSize: 14.5,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildTournChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF009270) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? const Color(0xFF009270) : const Color(0xFFE2E8F0),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : const Color(0xFF475569),
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
