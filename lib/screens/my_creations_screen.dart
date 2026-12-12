import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/mock_database.dart';
import '../theme/neo_glass_theme.dart';
import '../widgets/auth_modal_dialog.dart';
import 'matches/create_direct_match_dialog.dart';
import 'matches/match_detail_screen.dart';
import 'scorer/scorer_screen.dart';
import 'tournaments/create_tournament_dialog.dart';
import 'tournaments/tournament_hub_screen.dart';

class MyCreationsScreen extends StatefulWidget {
  const MyCreationsScreen({super.key});

  @override
  State<MyCreationsScreen> createState() => _MyCreationsScreenState();
}

class _MyCreationsScreenState extends State<MyCreationsScreen> {
  String _filter = 'all'; // 'all', 'live', 'upcoming', 'completed', 'tournaments'

  @override
  Widget build(BuildContext context) {
    final db = context.watch<MockDatabase>();
    final user = db.currentUser;

    if (!db.isAuthenticated || user == null) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: GlassCard(
              margin: const EdgeInsets.all(24),
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: const Color(0xFF009270).withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.auto_awesome_rounded, size: 32, color: Color(0xFF009270)),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'My Creations',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: GlassTokens.inkPrimary),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Sign in to view all Quick Matches and Tournaments created by your profile, open Scorer Pad for live matches, and review completed results.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: GlassTokens.inkSecondary, height: 1.45),
                  ),
                  const SizedBox(height: 20),
                  GlassButton(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (_) => const AuthModalDialog(),
                      );
                    },
                    icon: Icons.login_rounded,
                    color: const Color(0xFF009270),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    borderRadius: 12,
                    child: const Text(
                      'Sign In to View My Creations',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final myTournaments = db.tournaments.where((t) => db.isTournamentCreator(t.id)).toList();
    final myMatches = db.matches
        .where((m) => db.isMatchCreator(m.id) || (!m.isStandalone && db.isTournamentCreator(m.tournamentId)))
        .toList();

    final liveMatches = myMatches.where((m) => m.status == MatchStatus.live).toList();
    final upcomingMatches = myMatches
        .where((m) => m.status == MatchStatus.scheduled || m.status == MatchStatus.toss)
        .toList();
    final completedMatches = myMatches.where((m) => m.status == MatchStatus.completed).toList();

    final isEmpty = myMatches.isEmpty && myTournaments.isEmpty;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF009270), Color(0xFF13B98A)],
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'My Creations',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: GlassTokens.inkPrimary,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              Text(
                                '${user.fullName} • ${liveMatches.length} Live • ${completedMatches.length} Completed • ${myTournaments.length} Tournaments',
                                style: const TextStyle(fontSize: 12.5, color: GlassTokens.inkSecondary, fontWeight: FontWeight.w600),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (_) => CreateDirectMatchDialog(db: db),
                            );
                          },
                          icon: const Icon(Icons.flash_on_rounded, size: 16),
                          label: const Text('New Quick Match', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF009270),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (_) => CreateTournamentDialog(db: db),
                            );
                          },
                          icon: const Icon(Icons.emoji_events_outlined, size: 16),
                          label: const Text('New Tournament', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: GlassTokens.inkPrimary,
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildFilterChip('all', 'All (${myMatches.length + myTournaments.length})'),
                          const SizedBox(width: 8),
                          _buildFilterChip('live', 'Live (${liveMatches.length})'),
                          const SizedBox(width: 8),
                          _buildFilterChip('upcoming', 'Upcoming (${upcomingMatches.length})'),
                          const SizedBox(width: 8),
                          _buildFilterChip('completed', 'Completed (${completedMatches.length})'),
                          const SizedBox(width: 8),
                          _buildFilterChip('tournaments', 'Tournaments (${myTournaments.length})'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.sports_cricket_outlined, size: 52, color: GlassTokens.inkMuted.withValues(alpha: 0.6)),
                        const SizedBox(height: 12),
                        const Text(
                          'No Creations Yet',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: GlassTokens.inkPrimary),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Create a Quick Match or Tournament to manage and score it right from here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: GlassTokens.inkSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    if ((_filter == 'all' || _filter == 'live') && liveMatches.isNotEmpty) ...[
                      _buildSectionTitle('LIVE MATCHES', Icons.radio_button_checked, const Color(0xFFDC2626)),
                      const SizedBox(height: 8),
                      ...liveMatches.map((m) => _buildMatchCard(context, db, m)),
                      const SizedBox(height: 16),
                    ],
                    if ((_filter == 'all' || _filter == 'upcoming') && upcomingMatches.isNotEmpty) ...[
                      _buildSectionTitle('UPCOMING MATCHES', Icons.schedule_rounded, const Color(0xFF2563EB)),
                      const SizedBox(height: 8),
                      ...upcomingMatches.map((m) => _buildMatchCard(context, db, m)),
                      const SizedBox(height: 16),
                    ],
                    if ((_filter == 'all' || _filter == 'tournaments') && myTournaments.isNotEmpty) ...[
                      _buildSectionTitle('MY TOURNAMENTS', Icons.emoji_events_rounded, const Color(0xFFD97706)),
                      const SizedBox(height: 8),
                      ...myTournaments.map((t) => _buildTournamentCard(context, db, t)),
                      const SizedBox(height: 16),
                    ],
                    if ((_filter == 'all' || _filter == 'completed') && completedMatches.isNotEmpty) ...[
                      _buildSectionTitle('COMPLETED MATCHES', Icons.check_circle_rounded, const Color(0xFF059669)),
                      const SizedBox(height: 8),
                      ...completedMatches.map((m) => _buildMatchCard(context, db, m)),
                    ],
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String key, String label) {
    final selected = _filter == key;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: selected ? Colors.white : GlassTokens.inkPrimary,
        ),
      ),
      selected: selected,
      selectedColor: const Color(0xFF009270),
      backgroundColor: Colors.white.withValues(alpha: 0.75),
      side: BorderSide(color: selected ? const Color(0xFF009270) : const Color(0xFFE2E8F0)),
      onSelected: (_) => setState(() => _filter = key),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon, Color color) {
    return Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Text(
          title,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.9,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildMatchCard(BuildContext context, MockDatabase db, MatchModel m) {
    final teamA = db.getTeam(m.teamAId) ?? MockDatabase.emptyTeam;
    final teamB = db.getTeam(m.teamBId) ?? MockDatabase.emptyTeam;
    final tourn = m.isStandalone ? null : db.getTournament(m.tournamentId);
    final matchInnings = db.inningsList.where((i) => i.matchId == m.id).toList()
      ..sort((a, b) => a.inningsNumber.compareTo(b.inningsNumber));
    final inn1 = matchInnings.where((i) => i.inningsNumber == 1).firstOrNull;
    final inn2 = matchInnings.where((i) => i.inningsNumber == 2).firstOrNull;

    final isLive = m.status == MatchStatus.live;
    final isCompleted = m.status == MatchStatus.completed;
    final isScheduled = m.status == MatchStatus.scheduled || m.status == MatchStatus.toss;

    Color statusBg = const Color(0xFFEFF6FF);
    Color statusFg = const Color(0xFF1D4ED8);
    String statusLabel = 'SCHEDULED';
    if (isLive) {
      statusBg = const Color(0xFFFEF2F2);
      statusFg = const Color(0xFFDC2626);
      statusLabel = 'LIVE';
    } else if (isCompleted) {
      statusBg = const Color(0xFFECFDF5);
      statusFg = const Color(0xFF047857);
      statusLabel = 'COMPLETED';
    }

    String scoreSummary(Innings? inn, String teamId) {
      if (inn == null) return '-';
      if (inn.battingTeamId != teamId) return '-';
      return '${inn.totalRuns}/${inn.wickets} (${inn.oversStr})';
    }

    String teamAScore = '-';
    String teamBScore = '-';
    if (inn1 != null) {
      if (inn1.battingTeamId == m.teamAId) teamAScore = scoreSummary(inn1, m.teamAId);
      if (inn1.battingTeamId == m.teamBId) teamBScore = scoreSummary(inn1, m.teamBId);
    }
    if (inn2 != null && (inn2.legalBalls > 0 || inn2.totalRuns > 0 || isCompleted || m.currentInningsNumber == 2)) {
      if (inn2.battingTeamId == m.teamAId) teamAScore = scoreSummary(inn2, m.teamAId);
      if (inn2.battingTeamId == m.teamBId) teamBScore = scoreSummary(inn2, m.teamBId);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isLive ? const Color(0xFF13B98A).withValues(alpha: 0.45) : const Color(0xFFE2E8F0),
          width: isLive ? 1.4 : 1.0,
        ),
        boxShadow: const [
          BoxShadow(color: Color(0x0A0F172A), blurRadius: 12, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tourn != null ? '${tourn.name} • ${m.stage}' : 'Quick Match • ${m.stage}',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF64748B)),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(6)),
                child: Text(
                  statusLabel,
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: statusFg),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  teamA.name,
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                teamAScore,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  teamB.name,
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                teamBScore,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            isCompleted
                ? '${db.getTeam(m.winnerId)?.name ?? "Match"} ${m.winMargin ?? "completed"}'
                : '${m.venue} • ${m.overs} Ov • ${DateFormat('d MMM, h:mm a').format(m.dateTime)}',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: isCompleted ? FontWeight.w700 : FontWeight.w500,
              color: isCompleted ? const Color(0xFF047857) : const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => MatchDetailScreen(matchId: m.id)),
                    );
                  },
                  icon: const Icon(Icons.visibility_outlined, size: 15),
                  label: Text(
                    isCompleted ? 'Full Scorecard' : 'Live Centre',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF334155),
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
              if (isLive || isScheduled) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => ScorerScreen(initialMatchId: m.id)),
                      );
                    },
                    icon: const Icon(Icons.sports_score, size: 16, color: Colors.white),
                    label: Text(
                      isLive ? 'Open Scorer Pad' : 'Conduct Toss & Score',
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF13B98A),
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTournamentCard(BuildContext context, MockDatabase db, Tournament t) {
    final tournMatches = db.matches.where((m) => m.tournamentId == t.id).toList();
    final liveCount = tournMatches.where((m) => m.status == MatchStatus.live).length;
    final completedCount = tournMatches.where((m) => m.status == MatchStatus.completed).length;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(color: Color(0x0A0F172A), blurRadius: 12, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  t.shortName,
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Color(0xFFB45309)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t.name,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (t.roomId.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Room: ${t.roomId}',
                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${t.location} • ${t.overs} Overs • ${t.totalTeams} Teams • $liveCount Live / $completedCount Completed',
            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const TournamentHubScreen()),
                );
              },
              icon: const Icon(Icons.emoji_events_rounded, size: 16, color: Colors.white),
              label: const Text(
                'Open Tournament Hub',
                style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF009270),
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
