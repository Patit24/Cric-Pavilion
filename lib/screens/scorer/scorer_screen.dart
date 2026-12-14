import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../services/mock_database.dart';
import '../../services/firestore_database_service.dart';
import '../../services/cricket_rules_engine.dart';
import '../../theme/neo_glass_theme.dart';
import 'crease_hud_widget.dart';
import 'over_complete_dialog.dart';
import 'wicket_dialog.dart';
import 'toss_wizard_sheet.dart';
import 'full_scorecard_dialog.dart';
import '../tournaments/create_tournament_dialog.dart';
import '../tournaments/tournament_hub_screen.dart';
import 'fill_team_squad_dialog.dart';
import '../matches/create_direct_match_dialog.dart';
import '../../widgets/auth_modal_dialog.dart';
import '../../widgets/cloud_sync_dialog.dart';
import 'extras_scoring_sheet.dart';
import 'start_innings2_dialog.dart';
import 'retire_batter_dialog.dart';
import '../../widgets/match_player_points_card.dart';
import '../../utils/image_provider_helper.dart';

class ScorerScreen extends StatefulWidget {
  final String? initialMatchId;

  const ScorerScreen({super.key, this.initialMatchId});

  @override
  State<ScorerScreen> createState() => _ScorerScreenState();
}

class _ScorerScreenState extends State<ScorerScreen> {
  late String selectedMatchId;
  int selectedInningsNum = 1;
  int _scorerTab = 0; // 0 = Live Console, 1 = Creator's Upcoming Fixtures
  bool _isAwaitingBowlerSelection = false;
  DateTime? _lastDeliveryTapAt;

  @override
  void initState() {
    super.initState();
    selectedMatchId = widget.initialMatchId ?? 'match_1';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      FirestoreDatabaseService.subscribeToMatchDeliveries(
        context.read<MockDatabase>(),
        selectedMatchId,
      );
    });
  }

  @override
  void dispose() {
    FirestoreDatabaseService.unsubscribeFromMatchDeliveries();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = context.watch<MockDatabase>();

    if (db.matches.isEmpty) {
      return Scaffold(
        backgroundColor: NeoGlassTheme.bgCanvas,
        appBar: AppBar(
          backgroundColor: NeoGlassTheme.bgSurface,
          elevation: 0,
          shape: const Border(bottom: BorderSide(color: Color(0x18FFFFFF))),
          title: const Text('Live Scorer Console', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: GlassTokens.inkPrimary)),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.sports_cricket, size: 54, color: Color(0xFF009270)),
                const SizedBox(height: 16),
                const Text('No Matches Scheduled', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                const Text(
                  'Organize a tournament to schedule matches, conduct toss, and score live ball-by-ball.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 12),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (ctx) => CreateTournamentDialog(db: db),
                    );
                  },
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Create Tournament'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF009270),
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final match = db.matches.where((m) => m.id == selectedMatchId).firstOrNull ?? db.matches.first;

    final isScorer = db.isAuthenticated && db.isScoringUnlockedForMatch(match.id);
    final currentRoom = db.getScoringRoomForMatch(match.id);

    final teamA = db.getTeam(match.teamAId) ?? MockDatabase.emptyTeam;
    final teamB = db.getTeam(match.teamBId) ?? MockDatabase.emptyTeam;

    final matchInnings = db.inningsList.where((i) => i.matchId == match.id).toList();
    final inn1 = matchInnings.where((i) => i.inningsNumber == 1).firstOrNull;
    final inn2 = matchInnings.where((i) => i.inningsNumber == 2).firstOrNull;

    // Auto-advance selectedInningsNum if Innings 1 is completed and Innings 2 is active
    if (match.currentInningsNumber == 2 && inn2 != null && !inn2.isCompleted && selectedInningsNum == 1 && (inn1?.isCompleted ?? false)) {
      selectedInningsNum = 2;
    }

    // Track active innings
    final currentInnings = (selectedInningsNum == 2 && inn2 != null) ? inn2 : (inn1 ?? matchInnings.firstOrNull);

    final isPreMatch = match.status == MatchStatus.scheduled || match.status == MatchStatus.toss || inn1 == null;
    final isMatchCompleted = match.status == MatchStatus.completed;

    // Roster players safely
    final teamAPlayers = db.players.where((p) => match.playingXIA.contains(p.id) || p.teamId == teamA.id).toList();
    final teamBPlayers = db.players.where((p) => match.playingXIB.contains(p.id) || p.teamId == teamB.id).toList();
    final safeTeamAPlayers = teamAPlayers;
    final safeTeamBPlayers = teamBPlayers;

    // Batting & Bowling Teams for active innings
    final battingTeamId = currentInnings?.battingTeamId ?? match.battingFirstId ?? teamA.id;
    final battingTeamPlayers = battingTeamId == teamA.id ? safeTeamAPlayers : safeTeamBPlayers;
    final bowlingTeamPlayers = battingTeamId == teamA.id ? safeTeamBPlayers : safeTeamAPlayers;

    // Crease Players (do NOT auto-fill bowler between overs or batter after a wicket)
    final isAwaitingNewBowler = currentInnings != null &&
        currentInnings.legalBalls > 0 &&
        currentInnings.legalBalls % 6 == 0 &&
        currentInnings.currentBowlerId == null;
    final isAwaitingNewBatter = currentInnings != null &&
        currentInnings.wickets > 0 &&
        (currentInnings.currentStrikerId == null || currentInnings.currentNonStrikerId == null);

    final striker = db.players.where((p) => p.id == currentInnings?.currentStrikerId).firstOrNull ??
        (isAwaitingNewBatter ? null : battingTeamPlayers.firstOrNull);
    final nonStriker = db.players.where((p) => p.id == currentInnings?.currentNonStrikerId).firstOrNull ??
        (isAwaitingNewBatter ? null : (battingTeamPlayers.length > 1 ? battingTeamPlayers[1] : null));
    final bowler = isAwaitingNewBowler
        ? null
        : (db.players.where((p) => p.id == currentInnings?.currentBowlerId).firstOrNull ??
            bowlingTeamPlayers.where((p) => p.role == PlayerRole.bowler).firstOrNull ??
            bowlingTeamPlayers.firstOrNull);

    if (currentInnings != null) {
      if (currentInnings.currentStrikerId == null && striker != null && !isAwaitingNewBatter) {
        currentInnings.currentStrikerId = striker.id;
      }
      if (currentInnings.currentNonStrikerId == null && nonStriker != null && !isAwaitingNewBatter) {
        currentInnings.currentNonStrikerId = nonStriker.id;
      }
      if (currentInnings.currentBowlerId == null && bowler != null && !isAwaitingNewBowler) {
        currentInnings.currentBowlerId = bowler.id;
      }
    }

    // Crease Scorecards
    final strikerCard = db.battingScorecards.where((b) => b.inningsId == currentInnings?.id && b.playerId == striker?.id).firstOrNull ??
        BattingScorecard(id: 'temp_str', inningsId: currentInnings?.id ?? '', matchId: match.id, playerId: striker?.id ?? '', playerName: striker?.fullName ?? '');

    final nonStrikerCard = db.battingScorecards.where((b) => b.inningsId == currentInnings?.id && b.playerId == nonStriker?.id).firstOrNull ??
        BattingScorecard(id: 'temp_non', inningsId: currentInnings?.id ?? '', matchId: match.id, playerId: nonStriker?.id ?? '', playerName: nonStriker?.fullName ?? '');

    final bowlerCard = db.bowlingScorecards.where((b) => b.inningsId == currentInnings?.id && b.playerId == bowler?.id).firstOrNull ??
        BowlingScorecard(id: 'temp_bowl', inningsId: currentInnings?.id ?? '', matchId: match.id, playerId: bowler?.id ?? '', playerName: bowler?.fullName ?? '');

    final bool isStandaloneMatch = match.tournamentId == 'standalone' || match.isStandalone;
    final bool areTeamsReady = isStandaloneMatch
        ? (safeTeamAPlayers.isNotEmpty && safeTeamBPlayers.isNotEmpty)
        : db.areTeamsReadyForScoring(match.teamAId, match.teamBId, match: match);

    return Scaffold(
      backgroundColor: GlassTokens.bgIcyWhite,
      appBar: AppBar(
        backgroundColor: GlassTokens.glassFillHigh,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: GlassTokens.inkPrimary),
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: GlassTokens.glassHairline),
        ),
        titleSpacing: 8,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.42),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: selectedMatchId,
                  isExpanded: false,
                  isDense: true,
                  dropdownColor: Colors.white,
                  icon: const Icon(Icons.keyboard_arrow_down, color: GlassTokens.mintGreen, size: 18),
                  style: const TextStyle(color: GlassTokens.inkPrimary, fontWeight: FontWeight.bold, fontSize: 13),
                  items: db.matches.map((m) {
                    return DropdownMenuItem<String>(
                      value: m.id,
                      child: Text(
                        '${m.stage} (${m.status.name.toUpperCase()})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        selectedMatchId = val;
                        final newMatch = db.matches.where((m) => m.id == val).firstOrNull;
                        if (newMatch != null) {
                          selectedInningsNum = newMatch.currentInningsNumber;
                        }
                      });
                    }
                  },
                ),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isScorer ? Icons.check_circle : Icons.lock_outline,
                  size: 11,
                  color: isScorer ? GlassTokens.mintGreen : const Color(0xFFB45309),
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    isScorer
                        ? 'Scorer: ${currentRoom?.id ?? "ROOM-01"}'
                        : 'Spectator Mode',
                    style: TextStyle(
                      color: isScorer ? GlassTokens.mintGreen : const Color(0xFFB45309),
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          // Multi-Device Cloud Sync
          IconButton(
            tooltip: 'Sync with Mobile / Central Server',
            icon: const Icon(Icons.cloud_sync, color: GlassTokens.electricBlue, size: 20),
            padding: const EdgeInsets.all(6),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: () => CloudSyncDialog.show(context),
          ),
          IconButton(
            tooltip: 'Team Squads & Mobile Numbers',
            icon: const Icon(Icons.people_alt, color: GlassTokens.inkSecondary, size: 18),
            padding: const EdgeInsets.all(6),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: () {
              showDialog(
                context: context,
                builder: (ctx) => FillTeamSquadDialog(
                  match: match,
                  db: db,
                  onSquadsSaved: () => setState(() {}),
                ),
              );
            },
          ),
          // Overflow-proof Secondary Actions Popup Menu
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: GlassTokens.inkPrimary, size: 20),
            tooltip: 'Match Options',
            color: GlassTokens.bgLightBlue,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            onSelected: (value) {
              switch (value) {
                case 'cloud_sync':
                  CloudSyncDialog.show(context);
                  break;
                case 'scorecard':
                  showDialog(
                    context: context,
                    builder: (ctx) => FullScorecardDialog(match: match, db: db),
                  );
                  break;
                case 'tournament':
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (ctx) => TournamentHubScreen(initialTournamentId: match.tournamentId),
                    ),
                  );
                  break;
                case 'enter_scorer':
                  if (!db.isAuthenticated) {
                    showDialog(
                      context: context,
                      builder: (ctx) => AuthModalDialog(
                        initialActionPrompt: 'Login Required: Please sign in or register to enter scoring room.',
                        onAuthSuccess: () => setState(() {}),
                      ),
                    );
                    break;
                  }
                  _showEnterRoomDialog(context, db, match);
                  break;
                case 'exit_scorer':
                  db.lockScoringRoom(match.id);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Locked scoring console. Returned to Spectator Mode.')),
                  );
                  break;
                case 'end_inn1_early':
                  _confirmEndInnings1Early(context, db, match, inn1, safeTeamAPlayers, safeTeamBPlayers);
                  break;
                case 'retire_batter':
                  if (currentInnings != null) {
                    _showRetireBatterDialog(
                      context: context,
                      db: db,
                      inn: currentInnings,
                      striker: striker,
                      nonStriker: nonStriker,
                      battingTeamPlayers: battingTeamPlayers,
                    );
                  }
                  break;
                case 'impact_sub':
                  _showImpactPlayerSwapDialog(context, db, match, currentInnings);
                  break;
                case 'reset_match':
                  _confirmResetMatch(context, db, match);
                  break;
                case 'create_quick_match':
                  if (!db.isAuthenticated) {
                    showDialog(
                      context: context,
                      builder: (ctx) => AuthModalDialog(
                        initialActionPrompt: 'Login Required: Please sign in or register to score friendly matches.',
                        onAuthSuccess: () {
                          showDialog(
                            context: context,
                            builder: (ctx) => CreateDirectMatchDialog(db: db),
                          );
                        },
                      ),
                    );
                    break;
                  }
                  showDialog(
                    context: context,
                    builder: (ctx) => CreateDirectMatchDialog(db: db),
                  );
                  break;
              }
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: 'create_quick_match',
                child: Row(
                  children: [
                    Icon(Icons.flash_on, color: Color(0xFF00F5A0), size: 17),
                    SizedBox(width: 10),
                    Text('Create Another Quick Match', style: TextStyle(color: Color(0xFF00F5A0), fontSize: 13, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'scorecard',
                child: Row(
                  children: [
                    Icon(Icons.table_chart, color: GlassTokens.inkSecondary, size: 17),
                    SizedBox(width: 10),
                    Text('Full Scorecard', style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 13)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'tournament',
                child: Row(
                  children: [
                    Icon(Icons.emoji_events, color: Color(0xFFD97706), size: 17),
                    SizedBox(width: 10),
                    Text('Tournament Hub', style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 13)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'cloud_sync',
                child: Row(
                  children: [
                    Icon(Icons.cloud_sync, color: Color(0xFF00F5A0), size: 17),
                    SizedBox(width: 10),
                    Text('Cloud Sync (Mobile & Desktop)', style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 13)),
                  ],
                ),
              ),
              const PopupMenuDivider(height: 8),
              if (!isScorer)
                const PopupMenuItem(
                  value: 'enter_scorer',
                  child: Row(
                    children: [
                      Icon(Icons.vpn_key, color: Color(0xFF34D399), size: 17),
                      SizedBox(width: 10),
                      Text('Enter Scorer Mode', style: TextStyle(color: Color(0xFF34D399), fontSize: 13, fontWeight: FontWeight.bold)),
                    ],
                  ),
                )
              else ...[
                if (inn2 == null && currentInnings?.inningsNumber == 1)
                  const PopupMenuItem(
                    value: 'end_inn1_early',
                    child: Row(
                      children: [
                        Icon(Icons.flag_circle, color: Color(0xFF34D399), size: 17),
                        SizedBox(width: 10),
                        Text('End Innings 1 & Start Chase', style: TextStyle(color: Color(0xFF34D399), fontSize: 13, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                if (currentInnings != null && !currentInnings.isCompleted)
                  const PopupMenuItem(
                    value: 'retire_batter',
                    child: Row(
                      children: [
                        Icon(Icons.medical_services_outlined, color: Colors.orangeAccent, size: 17),
                        SizedBox(width: 10),
                        Text('Retire Batter (Hurt / Out)', style: TextStyle(color: Colors.orangeAccent, fontSize: 13, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                if (match.status == MatchStatus.live)
                  const PopupMenuItem(
                    value: 'impact_sub',
                    child: Row(
                      children: [
                        Icon(Icons.swap_calls_rounded, color: Color(0xFF4F46E5), size: 17),
                        SizedBox(width: 10),
                        Text('Impact Player / Swap Squad', style: TextStyle(color: Color(0xFF4F46E5), fontSize: 13, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                const PopupMenuItem(
                  value: 'reset_match',
                  child: Row(
                    children: [
                      Icon(Icons.refresh, color: Color(0xFFD97706), size: 17),
                      SizedBox(width: 10),
                      Text('Reset Match', style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 13)),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'exit_scorer',
                  child: Row(
                    children: [
                      Icon(Icons.lock, color: Colors.redAccent, size: 17),
                      SizedBox(width: 10),
                      Text('Exit Scorer Mode', style: TextStyle(color: Colors.redAccent, fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          _buildScorerTopTabs(db),
          Expanded(
            child: _scorerTab == 1
                ? _buildMyUpcomingFixturesTab(context, db)
                : (!areTeamsReady
                    ? _buildMissingSquadScreen(context, db, match, teamA, teamB)
                    : isPreMatch
                        ? _buildPreMatchTossView(context, db, match, teamA, teamB, safeTeamAPlayers, safeTeamBPlayers, isScorer, currentRoom)
                        : isMatchCompleted
                            ? _buildCompletedMatchView(context, db, match, inn1, inn2, isScorer)
                            : _buildLiveScoringView(
                                context,
                                db,
                                match,
                                currentInnings!,
                                inn1,
                                inn2,
                                striker,
                                nonStriker,
                                bowler,
                                strikerCard,
                                nonStrikerCard,
                                bowlerCard,
                                battingTeamPlayers,
                                bowlingTeamPlayers,
                                isScorer,
                                currentRoom,
                                safeTeamAPlayers,
                                safeTeamBPlayers,
                              )),
          ),
        ],
      ),
    );
  }

  List<MatchModel> _getCreatorUpcomingFixtures(MockDatabase db) {
    if (!db.isAuthenticated) return [];
    return db.matches.where((m) {
      final isScheduled = m.status == MatchStatus.scheduled || m.status == MatchStatus.toss;
      if (!isScheduled) return false;
      if (!db.isTournamentCreator(m.tournamentId) && !db.isMatchCreator(m.id)) {
        return false;
      }
      // Hide orphaned placeholder matches whose teams were deleted & have no sourceA/sourceB
      if (m.sourceA.isEmpty &&
          m.sourceB.isEmpty &&
          (db.getTeam(m.teamAId) == null || db.getTeam(m.teamBId) == null)) {
        return false;
      }
      return true;
    }).toList();
  }

  Widget _buildScorerTopTabs(MockDatabase db) {
    final myUpcomingCount = _getCreatorUpcomingFixtures(db).length;

    Widget buildTab(int idx, String label, IconData icon) {
      final isSel = _scorerTab == idx;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _scorerTab = idx),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
            decoration: BoxDecoration(
              color: isSel ? const Color(0xFF12B98A) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 15, color: isSel ? Colors.white : const Color(0xFF475569)),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isSel ? Colors.white : const Color(0xFF475569),
                      fontSize: 12,
                      fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          buildTab(0, 'Live Console', Icons.sports_cricket_rounded),
          const SizedBox(width: 4),
          buildTab(1, 'Upcoming Fixtures ($myUpcomingCount)', Icons.event_note_rounded),
        ],
      ),
    );
  }

  Widget _buildMyUpcomingFixturesTab(BuildContext context, MockDatabase db) {
    final myUpcoming = _getCreatorUpcomingFixtures(db);

    if (!db.isAuthenticated || myUpcoming.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 420),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF12B98A).withValues(alpha: 0.14),
                  ),
                  child: const Icon(Icons.emoji_events_rounded, size: 28, color: Color(0xFF059669)),
                ),
                const SizedBox(height: 14),
                Text(
                  db.isAuthenticated
                      ? 'No Upcoming Fixtures in Your Tournaments'
                      : 'Sign In & Create a Tournament',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFF0F172A), fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  db.isAuthenticated
                      ? 'Only fixtures from tournaments you created appear here. Create a tournament to add teams and schedule matches.'
                      : 'Log in and create your own tournament to manage your upcoming fixtures and live scoring.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFF64748B), fontSize: 12.5, height: 1.4),
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (ctx) => CreateTournamentDialog(db: db),
                    );
                  },
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('Create Tournament', style: TextStyle(fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF12B98A),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 96),
      itemCount: myUpcoming.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (ctx, i) {
        final m = myUpcoming[i];
        final tourn = db.getTournament(m.tournamentId);
        final teamA = db.resolveTeamOrSource(m.teamAId, m.sourceA);
        final teamB = db.resolveTeamOrSource(m.teamBId, m.sourceB);
        final imgA = safeImageProvider(teamA.logoUrl);
        final imgB = safeImageProvider(teamB.logoUrl);
        final dateStr = DateFormat('EEE, d MMM y • h:mm a').format(m.dateTime);

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: const [
              BoxShadow(color: Color(0x080F172A), blurRadius: 12, offset: Offset(0, 4)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (tourn != null) ...[
                    const Icon(Icons.emoji_events_outlined, size: 14, color: Color(0xFF059669)),
                    const SizedBox(width: 5),
                  ],
                  Expanded(
                    child: Text(
                      tourn != null ? '${tourn.name} • ${m.stage}' : m.stage,
                      style: const TextStyle(color: Color(0xFF334155), fontSize: 12, fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFBFDBFE)),
                    ),
                    child: Text(
                      m.status == MatchStatus.toss ? 'TOSS' : 'SCHEDULED',
                      style: const TextStyle(color: Color(0xFF1D4ED8), fontSize: 9.5, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: const Color(0xFFECFDF5),
                    backgroundImage: imgA,
                    child: imgA == null
                        ? Text(teamA.shortName.isNotEmpty ? teamA.shortName[0] : 'A', style: const TextStyle(color: Color(0xFF047857), fontWeight: FontWeight.w800))
                        : null,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      teamA.name,
                      style: const TextStyle(color: Color(0xFF0F172A), fontSize: 14.5, fontWeight: FontWeight.w800),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('VS', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11, fontWeight: FontWeight.w900)),
                  ),
                  Expanded(
                    child: Text(
                      teamB.name,
                      textAlign: TextAlign.right,
                      style: const TextStyle(color: Color(0xFF0F172A), fontSize: 14.5, fontWeight: FontWeight.w800),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: const Color(0xFFEFF6FF),
                    backgroundImage: imgB,
                    child: imgB == null
                        ? Text(teamB.shortName.isNotEmpty ? teamB.shortName[0] : 'B', style: const TextStyle(color: Color(0xFF1D4ED8), fontWeight: FontWeight.w800))
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.location_on_outlined, size: 13, color: Color(0xFF64748B)),
                      const SizedBox(width: 4),
                      Text(m.venue, style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5)),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.sports_cricket_outlined, size: 13, color: Color(0xFF64748B)),
                      const SizedBox(width: 4),
                      Text('${m.overs} Overs', style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5, fontWeight: FontWeight.w600)),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.schedule, size: 13, color: Color(0xFF64748B)),
                      const SizedBox(width: 4),
                      Text(dateStr, style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: (db.getTeam(m.teamAId) != null && db.getTeam(m.teamBId) != null)
                    ? ElevatedButton.icon(
                        onPressed: () {
                          setState(() {
                            selectedMatchId = m.id;
                            selectedInningsNum = 1;
                            _scorerTab = 0;
                          });
                          FirestoreDatabaseService.subscribeToMatchDeliveries(db, m.id);
                        },
                        icon: const Icon(Icons.sports_score, size: 15),
                        label: const Text('Conduct Toss & Score', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF12B98A),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      )
                    : Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Awaiting Source Match',
                          style: TextStyle(color: Color(0xFF64748B), fontSize: 11.5, fontWeight: FontWeight.w700),
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ==========================================
  // REQUIRED SQUAD & MOBILE NUMBERS BARRIER
  // ==========================================
  Widget _buildMissingSquadScreen(
    BuildContext context,
    MockDatabase db,
    MatchModel match,
    Team teamA,
    Team teamB,
  ) {
    final playersA = db.players.where((p) => match.playingXIA.contains(p.id) || p.teamId == teamA.id).toList();
    final playersB = db.players.where((p) => match.playingXIB.contains(p.id) || p.teamId == teamB.id).toList();
    final playersAWithMobile = playersA.where((p) => p.mobileNumber.trim().isNotEmpty && p.fullName.trim().isNotEmpty).toList();
    final playersBWithMobile = playersB.where((p) => p.mobileNumber.trim().isNotEmpty && p.fullName.trim().isNotEmpty).toList();

    final isAReady = playersA.length >= 2 && playersAWithMobile.length == playersA.length;
    final isBReady = playersB.length >= 2 && playersBWithMobile.length == playersB.length;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [GlassTokens.bgLightBlue, Colors.white],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.amber.withValues(alpha: 0.6)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.4),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Alert Badge
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.amber),
                      ),
                      child: Row(
                        children: const [
                          Icon(Icons.phonelink_lock, size: 14, color: Colors.amber),
                          SizedBox(width: 6),
                          Text(
                            'SQUAD REGISTRATION REQUIRED',
                            style: TextStyle(color: Colors.amber, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.8),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Fill Players with Mobile Numbers to Start Scoring',
                  style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 16, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                const Text(
                  'Tournament rules require both teams to enter all playing squad names along with their contact mobile numbers before ball-by-ball scoring can begin.',
                  style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 11.5),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),

                // Team A Status Card
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: GlassTokens.bgLightBlue,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: isAReady ? const Color(0xFF059669) : Colors.redAccent.withValues(alpha: 0.5)),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(radius: 14, backgroundImage: safeImageProvider(teamA.logoUrl)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(teamA.name, style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13, fontWeight: FontWeight.bold)),
                            Text(
                              '${playersA.length} Players (${playersAWithMobile.length} with mobile)',
                              style: TextStyle(color: isAReady ? const Color(0xFF34D399) : GlassTokens.inkSecondary, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isAReady ? const Color(0xFF059669).withValues(alpha: 0.2) : Colors.redAccent.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: isAReady ? const Color(0xFF34D399) : Colors.redAccent),
                        ),
                        child: Text(
                          isAReady ? '✓ Ready' : 'Incomplete',
                          style: TextStyle(
                            color: isAReady ? const Color(0xFF34D399) : Colors.redAccent,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Team B Status Card
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: GlassTokens.bgLightBlue,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: isBReady ? const Color(0xFF059669) : Colors.redAccent.withValues(alpha: 0.5)),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(radius: 14, backgroundImage: safeImageProvider(teamB.logoUrl)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(teamB.name, style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13, fontWeight: FontWeight.bold)),
                            Text(
                              '${playersB.length} Players (${playersBWithMobile.length} with mobile)',
                              style: TextStyle(color: isBReady ? const Color(0xFF34D399) : GlassTokens.inkSecondary, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isBReady ? const Color(0xFF059669).withValues(alpha: 0.2) : Colors.redAccent.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: isBReady ? const Color(0xFF34D399) : Colors.redAccent),
                        ),
                        child: Text(
                          isBReady ? '✓ Ready' : 'Incomplete',
                          style: TextStyle(
                            color: isBReady ? const Color(0xFF34D399) : Colors.redAccent,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Primary Action Button: Fill Players Now
                ElevatedButton.icon(
                  onPressed: () {
                    if (!db.isAuthenticated) {
                      showDialog(
                        context: context,
                        builder: (ctx) => AuthModalDialog(
                          initialActionPrompt: 'Login Required: Please sign in or register to manage squads and score matches.',
                          onAuthSuccess: () => setState(() {}),
                        ),
                      );
                      return;
                    }
                    showDialog(
                      context: context,
                      builder: (ctx) => FillTeamSquadDialog(
                        match: match,
                        db: db,
                        onSquadsSaved: () => setState(() {}),
                      ),
                    );
                  },
                  icon: const Icon(Icons.edit_note, size: 18),
                  label: const Text('Fill Players & Mobile Numbers', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF009270),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // PRE-MATCH TOSS VIEW
  // ==========================================
  Widget _buildPreMatchTossView(
    BuildContext context,
    MockDatabase db,
    MatchModel match,
    Team teamA,
    Team teamB,
    List<Player> teamAPlayers,
    List<Player> teamBPlayers,
    bool isScorer,
    ScoringRoom? currentRoom,
  ) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF064E3B),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF34D399), width: 2),
              ),
              child: const Icon(Icons.sports_cricket, size: 48, color: Colors.white),
            ),
            const SizedBox(height: 20),
            Text(
              match.stage,
              style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            Text(
              '${teamA.name} vs ${teamB.name}',
              style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 14, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              '${match.venue} • ${match.overs} Overs • ${DateFormat('EEE, d MMM • h:mm a').format(match.dateTime)}',
              style: const TextStyle(color: GlassTokens.inkMuted, fontSize: 12),
            ),
            const SizedBox(height: 28),

            if (isScorer) ...[
              // OFFICIAL SCORER UNLOCKED BUTTON
              ElevatedButton.icon(
                onPressed: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (ctx) => TossWizardSheet(
                      match: match,
                      teamA: teamA,
                      teamB: teamB,
                      teamAPlayers: teamAPlayers,
                      teamBPlayers: teamBPlayers,
                      onStartMatch: ({
                        required tossWonBy,
                        required tossDecision,
                        required strikerId,
                        required nonStrikerId,
                        required bowlerId,
                        overs,
                      }) {
                        db.startMatchWithToss(
                          matchId: match.id,
                          tossWonBy: tossWonBy,
                          tossDecision: tossDecision,
                          strikerId: strikerId,
                          nonStrikerId: nonStrikerId,
                          bowlerId: bowlerId,
                          overs: overs,
                        );
                        setState(() => selectedInningsNum = 1);
                      },
                    ),
                  );
                },
                icon: const Icon(Icons.monetization_on, color: Colors.black),
                label: const Text('CONDUCT COIN TOSS & START MATCH', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF34D399),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ] else if (!db.isAuthenticated) ...[
              // LOGIN REQUIRED TO SCORE BANNER
              _buildLoginRequiredToScoreBanner(context, db),
            ] else ...[
              // SPECTATOR LOCKED BANNER
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: GlassTokens.bgLightBlue,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(Icons.lock, color: Colors.amber, size: 16),
                        SizedBox(width: 8),
                        Text(
                          'Scoring Room Protected',
                          style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Toss and lineup setup require official room credentials. Normal spectators can follow live ball-by-ball once the match commences.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 11),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _showEnterRoomDialog(context, db, match),
                            icon: const Icon(Icons.vpn_key, size: 14),
                            label: const Text('Enter Scoring Room', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF34D399),
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _showCreateRoomDialog(context, db, match),
                            icon: const Icon(Icons.add_circle_outline, size: 14),
                            label: const Text('Create Room', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: GlassTokens.inkMuted),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildLoginRequiredToScoreBanner(BuildContext context, MockDatabase db) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: GlassTokens.bgLightBlue,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF00F5A0).withValues(alpha: 0.6), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00F5A0).withValues(alpha: 0.08),
            blurRadius: 16,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF00F5A0).withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.lock_outline, color: Color(0xFF00F5A0), size: 28),
          ),
          const SizedBox(height: 12),
          const Text(
            'Login Required to Score Matches',
            style: TextStyle(color: GlassTokens.inkPrimary, fontWeight: FontWeight.w900, fontSize: 16),
          ),
          const SizedBox(height: 8),
          const Text(
            'Match scoring, coin toss, and official ball-by-ball records require an authenticated user account. Please log in or register to begin live scoring.',
            textAlign: TextAlign.center,
            style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            onPressed: () {
              showDialog(
                context: context,
                builder: (ctx) => AuthModalDialog(
                  initialActionPrompt: 'Login Required: Please sign in or register to score matches.',
                  onAuthSuccess: () => setState(() {}),
                ),
              );
            },
            icon: const Icon(Icons.login, color: Colors.black, size: 18),
            label: const Text('Log In / Register to Score', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 13)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00F5A0),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // COMPLETED MATCH VIEW
  // ==========================================
  Widget _buildCompletedMatchView(
    BuildContext context,
    MockDatabase db,
    MatchModel match,
    Innings? inn1,
    Innings? inn2,
    bool isScorer,
  ) {
    final winner = db.teams.where((t) => t.id == match.winnerId).firstOrNull;
    final isTournamentMatch = !match.isStandalone;
    final tourn = isTournamentMatch
        ? db.tournaments.where((t) => t.id == match.tournamentId).firstOrNull
        : null;
    final nextTournamentMatch = isTournamentMatch
        ? db.matches
            .where((m) =>
                m.tournamentId == match.tournamentId &&
                m.id != match.id &&
                m.status != MatchStatus.completed)
            .firstOrNull
        : null;
    final nextTeamA = nextTournamentMatch != null
        ? db.getTeam(nextTournamentMatch.teamAId)
        : null;
    final nextTeamB = nextTournamentMatch != null
        ? db.getTeam(nextTournamentMatch.teamBId)
        : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isTournamentMatch) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: GlassTokens.bgLightBlue,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: GlassTokens.electricBlue.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.emoji_events_outlined, size: 14, color: GlassTokens.electricBlue),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          tourn != null ? '${tourn.name} • ${match.stage}' : match.stage,
                          style: const TextStyle(
                            color: GlassTokens.electricBlue,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ] else ...[
                const Icon(Icons.emoji_events, size: 52, color: Color(0xFFF59E0B)),
                const SizedBox(height: 10),
              ],
              Text(
                match.winnerId == 'tie'
                    ? 'MATCH TIED (SCORES LEVEL)'
                    : (isTournamentMatch ? 'TOURNAMENT MATCH CONCLUDED' : 'MATCH CONCLUDED'),
                style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 1.2),
              ),
              const SizedBox(height: 6),
              Text(
                match.winnerId == 'tie'
                    ? (match.winMargin ?? 'Match Tied (Scores Level)')
                    : (match.winnerId == 'super_over'
                        ? (match.winMargin ?? 'Match Tied → Super Over')
                        : '${winner?.name ?? "Winner"} won by ${match.winMargin ?? "runs"}'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 20, fontWeight: FontWeight.w900),
              ),
              if (match.winnerId == 'tie' && !(match.winMargin?.contains('Points Divided') ?? false)) ...[
                const SizedBox(height: 14),
                if (db.isMatchCreator(match.id))
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFF59E0B), width: 1.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.balance_rounded, color: Color(0xFFB45309), size: 18),
                            SizedBox(width: 8),
                            Text(
                              'TIE BREAKER • CREATOR DECISION',
                              style: TextStyle(
                                color: Color(0xFFB45309),
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Both innings finished on equal runs. Choose whether to play a 1-over Super Over or divide points (1 pt each).',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Color(0xFF78350F), fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  final so = db.startSuperOverForMatch(match.id);
                                  if (so != null) {
                                    setState(() => selectedMatchId = so.id);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('⚡ Super Over (1 Over) started!'),
                                        backgroundColor: Color(0xFF2563EB),
                                      ),
                                    );
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF2563EB),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                icon: const Icon(Icons.bolt_rounded, size: 18),
                                label: const Text('Play Super Over', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  final ok = db.acceptMatchDrawPointsDivided(match.id);
                                  if (ok) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('🤝 Match drawn — 1 point awarded to each team.'),
                                        backgroundColor: Color(0xFF059669),
                                      ),
                                    );
                                  }
                                },
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF92400E),
                                  side: const BorderSide(color: Color(0xFFF59E0B), width: 1.5),
                                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                icon: const Icon(Icons.handshake_outlined, size: 18),
                                label: const Text('Divide Points (1-1)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFCD34D)),
                    ),
                    child: const Text(
                      'Match Tied — Only the match or tournament creator can start a Super Over or divide points (1-1).',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF92400E), fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
              if ((match.playerOfTheMatchName ?? '').isNotEmpty && match.winnerId != 'tie') ...[
                const SizedBox(height: 14),
                ManOfTheMatchSpotlightCard(match: match, db: db),
              ],
              if (isScorer) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    final targetInn = inn2 ?? inn1;
                    if (targetInn != null) {
                      db.undoLastDelivery(targetInn.id);
                    }
                  },
                  icon: const Icon(Icons.undo_rounded, size: 16),
                  label: const Text('Undo Last Ball (Restore Live Match)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFB45309),
                    side: const BorderSide(color: Color(0xFFF59E0B)),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
              const SizedBox(height: 16),

              // Innings Summaries
              if (inn1 != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(color: GlassTokens.bgLightBlue, borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(db.getTeam(inn1.battingTeamId)?.name ?? "Team", style: const TextStyle(color: GlassTokens.inkPrimary, fontWeight: FontWeight.bold)),
                      Text('${inn1.totalRuns}/${inn1.wickets} (${inn1.oversStr} ov)', style: const TextStyle(color: GlassTokens.inkPrimary, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              if (inn2 != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(color: GlassTokens.bgLightBlue, borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(db.getTeam(inn2.battingTeamId)?.name ?? "Team", style: const TextStyle(color: GlassTokens.inkPrimary, fontWeight: FontWeight.bold)),
                      Text('${inn2.totalRuns}/${inn2.wickets} (${inn2.oversStr} ov)', style: const TextStyle(color: GlassTokens.inkPrimary, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),

              // All Players Match Points (visible to both spectators & users)
              MatchPlayerPointsCard(match: match, db: db),
              const SizedBox(height: 18),

              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (ctx) => FullScorecardDialog(match: match, db: db),
                      );
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669)),
                    child: const Text('View Full Scorecard', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                  if (isScorer) ...[
                    const SizedBox(width: 12),
                    OutlinedButton(
                      onPressed: () => _confirmResetMatch(context, db, match),
                      style: OutlinedButton.styleFrom(foregroundColor: GlassTokens.inkSecondary),
                      child: const Text('Reset Match'),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 18),

              if (isTournamentMatch) ...[
                // Dedicated Tournament Post-Match Next Fixture Card (never shows Quick Match)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xF5FFFFFF), Color(0xE8EAF2FF)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: GlassTokens.electricBlue.withValues(alpha: 0.3)),
                    boxShadow: GlassTokens.softShadow(),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            nextTournamentMatch != null ? Icons.upcoming_rounded : Icons.emoji_events_rounded,
                            size: 16,
                            color: GlassTokens.electricBlue,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            nextTournamentMatch != null
                                ? 'NEXT TOURNAMENT MATCH'
                                : 'TOURNAMENT FIXTURES',
                            style: const TextStyle(
                              color: GlassTokens.electricBlue,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (nextTournamentMatch != null) ...[
                        Text(
                          '${nextTeamA?.name ?? "Team A"} vs ${nextTeamB?.name ?? "Team B"}',
                          style: const TextStyle(
                            color: GlassTokens.inkPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${nextTournamentMatch.stage} • ${nextTournamentMatch.venue} • ${nextTournamentMatch.overs} Overs',
                          style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11.5),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () {
                            setState(() {
                              selectedMatchId = nextTournamentMatch.id;
                              selectedInningsNum = 1;
                            });
                          },
                          icon: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 18),
                          label: const Text(
                            'START NEXT MATCH',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: GlassTokens.electricBlue,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ] else ...[
                        const Text(
                          'All scheduled matches in this tournament are completed. Open the Tournament Hub to view standings or schedule a new match.',
                          style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 11.5),
                        ),
                        const SizedBox(height: 12),
                      ],
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (ctx) => TournamentHubScreen(initialTournamentId: match.tournamentId),
                            ),
                          );
                        },
                        icon: const Icon(Icons.emoji_events_outlined, size: 15, color: GlassTokens.inkPrimary),
                        label: const Text(
                          'Open Tournament Hub',
                          style: TextStyle(color: GlassTokens.inkPrimary, fontWeight: FontWeight.w700, fontSize: 12),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: GlassTokens.glassHairline),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                ElevatedButton.icon(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (ctx) => CreateDirectMatchDialog(db: db),
                    );
                  },
                  icon: const Icon(Icons.flash_on, color: Colors.black, size: 18),
                  label: const Text('CREATE ANOTHER QUICK MATCH', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: 13)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00F5A0),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // LIVE SCORING VIEW
  // ==========================================
  Widget _buildLiveScoringView(
    BuildContext context,
    MockDatabase db,
    MatchModel match,
    Innings currentInnings,
    Innings? inn1,
    Innings? inn2,
    Player? striker,
    Player? nonStriker,
    Player? bowler,
    BattingScorecard strikerCard,
    BattingScorecard nonStrikerCard,
    BowlingScorecard bowlerCard,
    List<Player> battingTeamPlayers,
    List<Player> bowlingTeamPlayers,
    bool isScorer,
    ScoringRoom? currentRoom,
    List<Player> safeTeamAPlayers,
    List<Player> safeTeamBPlayers,
  ) {
    final runsRemaining = (currentInnings.targetRuns != null) ? (currentInnings.targetRuns! - currentInnings.totalRuns) : null;
    final ballsRemaining = (match.overs * 6) - currentInnings.legalBalls;
    final rrr = (runsRemaining != null && ballsRemaining > 0) ? ((runsRemaining / ballsRemaining) * 6.0).toStringAsFixed(2) : null;

    final prevBowlerId = CricketRulesEngine.getPreviousOverBowlerId(
      deliveries: db.deliveries,
      inningsId: currentInnings.id,
      legalBalls: currentInnings.legalBalls,
    );

    return Column(
      children: [
        // Innings Selector Tabs
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: GlassTokens.glassFillMid,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: GlassTokens.glassHairline),
          ),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => setState(() => selectedInningsNum = 1),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: selectedInningsNum == 1 ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: selectedInningsNum == 1
                          ? Border.all(color: GlassTokens.glassHairline)
                          : null,
                      boxShadow: selectedInningsNum == 1
                          ? [
                              BoxShadow(
                                color: Color(0x1017233C),
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'Innings 1 ${inn1 != null ? "(${inn1.totalRuns}/${inn1.wickets})" : ""}',
                      style: TextStyle(
                        color: selectedInningsNum == 1 ? GlassTokens.inkPrimary : GlassTokens.inkSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    if (inn2 != null) {
                      setState(() => selectedInningsNum = 2);
                    } else {
                      _showStartInnings2Modal(context, db, match, inn1, safeTeamAPlayers, safeTeamBPlayers);
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: selectedInningsNum == 2 ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: selectedInningsNum == 2
                          ? Border.all(color: GlassTokens.glassHairline)
                          : null,
                      boxShadow: selectedInningsNum == 2
                          ? [
                              BoxShadow(
                                color: Color(0x1017233C),
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'Innings 2 ${inn2 != null ? "(${inn2.totalRuns}/${inn2.wickets})" : "(Start Chase)"}',
                      style: TextStyle(
                        color: selectedInningsNum == 2
                            ? GlassTokens.inkPrimary
                            : (inn2 != null ? GlassTokens.inkSecondary : GlassTokens.electricBlue),
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Scrollable Upper Crease & Scoreboard
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // MAIN SCORE BANNER (CricBeat Glass Hero Card)
                Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFFFFFFFF),
                        Color(0xFFEAF2FF),
                        Color(0xFFF0FDF4),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white, width: 1.5),
                    boxShadow: const [
                      BoxShadow(color: Color(0x121E3A8A), blurRadius: 18, offset: Offset(0, 6)),
                    ],
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        right: 90,
                        top: 12,
                        bottom: 12,
                        child: Icon(
                          Icons.sports_cricket_rounded,
                          size: 76,
                          color: const Color(0xFF93C5FD).withValues(alpha: 0.18),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 7,
                                      height: 7,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF10B981),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '${match.stage} • Innings ${currentInnings.inningsNumber}',
                                      style: const TextStyle(color: Color(0xFF047857), fontSize: 12, fontWeight: FontWeight.w800),
                                    ),
                                  ],
                                ),
                                Text(
                                  'Max ${match.overs} Ov',
                                  style: const TextStyle(color: Color(0xFF475569), fontSize: 11.5, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.baseline,
                                      textBaseline: TextBaseline.alphabetic,
                                      children: [
                                        Text(
                                          '${currentInnings.totalRuns}',
                                          style: const TextStyle(
                                            color: Color(0xFF0F172A),
                                            fontSize: 48,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: -1.2,
                                            height: 1.0,
                                            fontFeatures: [FontFeature.tabularFigures()],
                                          ),
                                        ),
                                        Text(
                                          '/${currentInnings.wickets}',
                                          style: const TextStyle(
                                            color: Color(0xFF009270),
                                            fontSize: 36,
                                            fontWeight: FontWeight.w900,
                                            height: 1.0,
                                            fontFeatures: [FontFeature.tabularFigures()],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Overs: ${currentInnings.oversStr} (${currentInnings.legalBalls} balls)',
                                      style: const TextStyle(
                                        color: Color(0xFF334155),
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: [FontFeature.tabularFigures()],
                                      ),
                                    ),
                                  ],
                                ),
                                const Spacer(),
                                Container(
                                  width: 1,
                                  height: 54,
                                  color: const Color(0xFFCBD5E1).withValues(alpha: 0.7),
                                  margin: const EdgeInsets.symmetric(horizontal: 14),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEFF6FF),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: const Color(0xFFBFDBFE)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.trending_up_rounded, size: 14, color: Color(0xFF1D4ED8)),
                                          const SizedBox(width: 4),
                                          Text(
                                            'CRR: ${currentInnings.runRate.toStringAsFixed(2)}',
                                            style: const TextStyle(
                                              color: Color(0xFF1D4ED8),
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              fontFeatures: [FontFeature.tabularFigures()],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Extras: ${currentInnings.totalExtras}',
                                      style: const TextStyle(
                                        color: Color(0xFF334155),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: [FontFeature.tabularFigures()],
                                      ),
                                    ),
                                    if (currentInnings.targetRuns != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        runsRemaining != null && runsRemaining <= 0
                                            ? 'Target Reached!'
                                            : 'Need $runsRemaining in $ballsRemaining b (RRR: $rrr)',
                                        style: TextStyle(
                                          color: runsRemaining != null && runsRemaining <= 0
                                              ? const Color(0xFF047857)
                                              : const Color(0xFFB45309),
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                if (currentInnings.legalBalls == 0) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: const Color(0xCCEAF2FF),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: currentInnings.inningsNumber == 1
                            ? GlassTokens.mintGreen.withValues(alpha: 0.45)
                            : GlassTokens.electricBlue.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          currentInnings.inningsNumber == 1 ? Icons.sports_cricket : Icons.flag_circle,
                          color: currentInnings.inningsNumber == 1 ? const Color(0xFF047857) : GlassTokens.electricBlue,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                currentInnings.inningsNumber == 1
                                    ? 'Innings 1 Opening Crease Lineup'
                                    : 'Innings 2 Chase Target: ${currentInnings.targetRuns ?? ((inn1?.totalRuns ?? 0) + 1)} runs in ${match.overs} ov',
                                style: TextStyle(
                                  color: currentInnings.inningsNumber == 1 ? const Color(0xFF047857) : GlassTokens.electricBlue,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                'Striker: ${_formatPlayerName(striker, "Select")} • Non-Striker: ${_formatPlayerName(nonStriker, "Select")} • Bowler: ${_formatPlayerName(bowler, "Select")}',
                                style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 10),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        if (isScorer)
                          InkWell(
                            onTap: () => _showOpeningCreaseDialog(
                              context,
                              db,
                              currentInnings,
                              battingTeamPlayers,
                              bowlingTeamPlayers,
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: currentInnings.inningsNumber == 1 ? const Color(0xFF009270) : const Color(0xFF059669),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text('Change Crease', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 12),

                // CREASE HUD (BATTERS & BOWLER TABLES)
                CreaseHudWidget(
                  innings: currentInnings,
                  striker: striker,
                  nonStriker: nonStriker,
                  bowler: bowler,
                  strikerCard: strikerCard,
                  nonStrikerCard: nonStrikerCard,
                  bowlerCard: bowlerCard,
                  onSwapEnds: isScorer ? () => db.swapEnds(currentInnings.id) : null,
                  onChangeBowler: isScorer
                      ? () {
                          _showBowlerSelectDialog(context, db, currentInnings, bowlingTeamPlayers, prevBowlerId);
                        }
                      : null,
                  onChangeStriker: isScorer && currentInnings.legalBalls == 0
                      ? () => _showBatterSelectDialog(
                            context,
                            db,
                            currentInnings,
                            battingTeamPlayers,
                            isStriker: true,
                            otherBatterId: currentInnings.currentNonStrikerId,
                          )
                      : null,
                  onChangeNonStriker: isScorer && currentInnings.legalBalls == 0
                      ? () => _showBatterSelectDialog(
                            context,
                            db,
                            currentInnings,
                            battingTeamPlayers,
                            isStriker: false,
                            otherBatterId: currentInnings.currentStrikerId,
                          )
                      : null,
                  onChangeOpeningCrease: isScorer && currentInnings.legalBalls == 0
                      ? () => _showOpeningCreaseDialog(
                            context,
                            db,
                            currentInnings,
                            battingTeamPlayers,
                            bowlingTeamPlayers,
                          )
                      : null,
                ),
              ],
            ),
          ),
        ),

        // BOTTOM CONSOLE: Either Official Scorer Keypad OR Spectator Mode Console
        if (isScorer)
          _buildOfficialScorerKeypad(
            context,
            db,
            match,
            currentInnings,
            striker,
            nonStriker,
            bowler,
            battingTeamPlayers,
            bowlingTeamPlayers,
            prevBowlerId,
          )
        else
          _buildSpectatorBottomConsole(
            context,
            db,
            match,
            currentInnings,
            currentRoom,
          ),
      ],
    );
  }

  // ==========================================
  // SPECTATOR BOTTOM CONSOLE (READ-ONLY)
  // ==========================================
  Widget _buildSpectatorBottomConsole(
    BuildContext context,
    MockDatabase db,
    MatchModel match,
    Innings currentInnings,
    ScoringRoom? currentRoom,
  ) {
    final recentDeliveries = db.deliveries
        .where((d) => d.inningsId == currentInnings.id && !d.isUndone)
        .toList();
    final currentOverNumber = currentInnings.legalBalls ~/ 6;
    final lastBalls = recentDeliveries
        .where((d) => d.overNumber == currentOverNumber)
        .toList();
    final latestDelivery = recentDeliveries.isNotEmpty ? recentDeliveries.last : null;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: const BoxDecoration(
        color: GlassTokens.bgIcyWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Live Over Deliveries Strip
          Row(
            children: [
              const Text(
                'THIS OVER: ',
                style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 10, fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 6),
              if (lastBalls.isEmpty)
                const Text('Over in progress...', style: TextStyle(color: GlassTokens.inkMuted, fontSize: 11))
              else
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: lastBalls.map((d) {
                        final isWicket = d.isWicket;
                        final isBoundary = d.runsBatter == 4 || d.runsBatter == 6;
                        final label = isWicket
                            ? 'W'
                            : (d.extrasType != ExtrasType.none
                                ? (d.extrasType == ExtrasType.wide
                                    ? '${d.totalRuns}wd'
                                    : (d.extrasType == ExtrasType.noBall ? '${d.totalRuns}nb' : '${d.totalRuns}b'))
                                : '${d.runsBatter}');
                        return Container(
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: isWicket
                                ? Colors.red
                                : (isBoundary
                                    ? (d.runsBatter == 4 ? Colors.blue.shade700 : Colors.purple.shade700)
                                    : GlassTokens.bgLightBlue),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: GlassTokens.glassHairline),
                          ),
                          child: Text(
                            label,
                            style: const TextStyle(color: GlassTokens.inkPrimary, fontWeight: FontWeight.bold, fontSize: 11),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
            ],
          ),

          if (latestDelivery != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: GlassTokens.bgLightBlue.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.comment, size: 12, color: Color(0xFF34D399)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Ball ${latestDelivery.overNumber}.${latestDelivery.ballInOver}: ${latestDelivery.commentaryText}',
                      style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),

          // Spectator Mode Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xEBFFFFFF), Color(0xD9F5F8FC)],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.35)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1017233C),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.visibility, size: 14, color: Color(0xFFB45309)),
                    const SizedBox(width: 6),
                    const Text(
                      'LIVE SPECTATOR BROADCAST',
                      style: TextStyle(color: Color(0xFFB45309), fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 0.8),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: GlassTokens.bgLightBlue,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: GlassTokens.glassHairline),
                      ),
                      child: const Text('Read Only', style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 9, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (!db.isAuthenticated) ...[
                  const Text(
                    'Scoring is restricted to authenticated users. Log in or create an account to start scoring matches.',
                    style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 11.5),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (ctx) => AuthModalDialog(
                          initialActionPrompt: 'Login Required: Please sign in or register to score matches.',
                          onAuthSuccess: () => setState(() {}),
                        ),
                      );
                    },
                    icon: const Icon(Icons.login, size: 15, color: Colors.white),
                    label: const Text('LOG IN TO BEGIN SCORING', style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: GlassTokens.electricBlue,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ] else ...[
                  const Text(
                    'Scoring controls are locked. Official scorers can enter the Scoring Room with the Room ID and Passcode PIN to record deliveries.',
                    style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 10.5),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _showEnterRoomDialog(context, db, match),
                          icon: const Icon(Icons.vpn_key, size: 14),
                          label: const Text('ENTER SCORING ROOM', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: GlassTokens.mintGreen,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _showCreateRoomDialog(context, db, match),
                          icon: const Icon(Icons.add_circle_outline, size: 14),
                          label: const Text('CREATE ROOM', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: GlassTokens.inkPrimary,
                            side: const BorderSide(color: GlassTokens.glassHairline),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // OFFICIAL SCORER KEYPAD (UNLOCKED)
  // ==========================================
  Widget _buildOfficialScorerKeypad(
    BuildContext context,
    MockDatabase db,
    MatchModel match,
    Innings currentInnings,
    Player? striker,
    Player? nonStriker,
    Player? bowler,
    List<Player> battingTeamPlayers,
    List<Player> bowlingTeamPlayers,
    String? prevBowlerId,
  ) {
    // If innings or match is completed, show intuitive transition/result console instead of locked run keys
    if (currentInnings.isCompleted || match.status == MatchStatus.completed) {
      final isInn1 = currentInnings.inningsNumber == 1;
      final inn2 = db.inningsList.where((i) => i.matchId == match.id && i.inningsNumber == 2).firstOrNull;
      final inn1 = db.inningsList.where((i) => i.matchId == match.id && i.inningsNumber == 1).firstOrNull;
      final chasingTeam = db.getTeam(isInn1 ? (inn1?.bowlingTeamId ?? match.teamBId) : currentInnings.battingTeamId) ?? MockDatabase.emptyTeam;
      final target = (inn1?.totalRuns ?? 0) + 1;

      return Container(
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(
          color: GlassTokens.bgIcyWhite,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isInn1) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF064E3B).withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF059669)),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.check_circle, color: Color(0xFF34D399), size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'INNINGS 1 CONCLUDED (${inn1?.totalRuns ?? 0}/${inn1?.wickets ?? 0})',
                            style: const TextStyle(color: GlassTokens.inkPrimary, fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Target for ${chasingTeam.name}: $target runs in ${match.overs} overs.',
                      style: const TextStyle(color: Color(0xFF34D399), fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () {
                  if (inn2 != null) {
                    setState(() => selectedInningsNum = 2);
                  } else {
                    _showStartInnings2Modal(context, db, match, inn1, battingTeamPlayers, bowlingTeamPlayers);
                  }
                },
                icon: const Icon(Icons.play_arrow, size: 18),
                label: Text(
                  inn2 != null ? 'Switch to Live Innings 2 Chase →' : 'Start Innings 2 Run Chase →',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF009270),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ] else ...[
              // Match Finished / Innings 2 Completed
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: GlassTokens.bgLightBlue,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Color(0xFFD97706).withValues(alpha: 0.5)),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.emoji_events, color: Colors.amber, size: 28),
                    const SizedBox(height: 6),
                    Text(
                      match.winMargin != null && match.winnerId != null
                          ? '${db.getTeam(match.winnerId)?.name ?? "Winner"} won by ${match.winMargin}'
                          : 'MATCH COMPLETED',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: GlassTokens.inkPrimary, fontWeight: FontWeight.w900, fontSize: 15),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Final Score: ${currentInnings.totalRuns}/${currentInnings.wickets} in ${currentInnings.oversStr} ov',
                      style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _confirmResetMatch(context, db, match),
                      icon: const Icon(Icons.refresh, size: 16, color: Colors.amber),
                      label: const Text('Reset', style: TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.amber),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (ctx) => FullScorecardDialog(match: match, db: db),
                        );
                      },
                      icon: const Icon(Icons.receipt_long, size: 16),
                      label: const Text('Full Scorecard', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF009270),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: const BoxDecoration(
        color: GlassTokens.bgIcyWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top control strip: Undo, Swap Ends, Retire, Bowler (Centered Pills)
          Center(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildPadControlPill(
                    icon: Icons.undo_rounded,
                    label: 'Undo',
                    bg: const Color(0xFFF8FAFC),
                    border: const Color(0xFFE2E8F0),
                    fg: const Color(0xFF475569),
                    onTap: () => db.undoLastDelivery(currentInnings.id),
                  ),
                  const SizedBox(width: 8),
                  _buildPadControlPill(
                    icon: Icons.swap_horiz_rounded,
                    label: 'Swap Strike',
                    bg: const Color(0xFFFFFBEB),
                    border: const Color(0xFFFDE68A),
                    fg: const Color(0xFFB45309),
                    onTap: () => db.swapEnds(currentInnings.id),
                  ),
                  const SizedBox(width: 8),
                  _buildPadControlPill(
                    icon: Icons.medical_services_outlined,
                    label: 'Retire',
                    bg: const Color(0xFFFFF7ED),
                    border: const Color(0xFFFED7AA),
                    fg: const Color(0xFFC2410C),
                    onTap: () {
                      _showRetireBatterDialog(
                        context: context,
                        db: db,
                        inn: currentInnings,
                        striker: striker,
                        nonStriker: nonStriker,
                        battingTeamPlayers: battingTeamPlayers,
                      );
                    },
                  ),
                  const SizedBox(width: 8),
                  _buildPadControlPill(
                    icon: Icons.swap_calls_rounded,
                    label: 'Impact Sub',
                    bg: const Color(0xFFEEF2FF),
                    border: const Color(0xFFC7D2FE),
                    fg: const Color(0xFF4338CA),
                    onTap: () {
                      _showImpactPlayerSwapDialog(context, db, match, currentInnings);
                    },
                  ),
                  const SizedBox(width: 8),
                  _buildPadControlPill(
                    icon: Icons.person_rounded,
                    label: _formatPlayerName(bowler, 'Pick Bowler'),
                    bg: const Color(0xFFECFDF5),
                    border: const Color(0xFFA7F3D0),
                    fg: const Color(0xFF047857),
                    onTap: () {
                      _showBowlerSelectDialog(context, db, currentInnings, bowlingTeamPlayers, prevBowlerId);
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Unified White Scorer Pad Container
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: const [
                BoxShadow(color: Color(0x0A0F172A), blurRadius: 12, offset: Offset(0, 4)),
              ],
            ),
            child: Column(
              children: [

          // THIS OVER BALL-BY-BALL STRIP
          Builder(builder: (context) {
            final currentOverNumber = currentInnings.legalBalls ~/ 6;
            final currentOverBalls = db.deliveries
                .where((d) =>
                    d.inningsId == currentInnings.id &&
                    !d.isUndone &&
                    d.overNumber == currentOverNumber)
                .toList();

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: const [
                  BoxShadow(color: Color(0x060F172A), blurRadius: 8, offset: Offset(0, 2)),
                ],
              ),
              child: Row(
                children: [
                  Text(
                    'THIS OVER (${currentInnings.legalBalls ~/ 6 + 1}):',
                    style: const TextStyle(color: Color(0xFF475569), fontSize: 10.5, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(width: 8),
                  if (currentOverBalls.isEmpty)
                    const Text('Ready for first ball...', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11))
                  else
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: currentOverBalls.map((d) {
                            final isWicket = d.isWicket;
                            final isFour = d.runsBatter == 4;
                            final isSix = d.runsBatter == 6;
                            final isDot = d.runsBatter == 0 && d.extrasRuns == 0 && !isWicket;
                            final isWide = d.extrasType == ExtrasType.wide;
                            final isNb = d.extrasType == ExtrasType.noBall;
                            final isBye = d.extrasType == ExtrasType.bye || d.extrasType == ExtrasType.legBye;

                            String ballText;
                            Color badgeColor;
                            Color borderColor;
                            Color textColor;

                            if (isWicket) {
                              ballText = isWide ? 'Wd+W' : (isNb ? 'Nb+W' : 'W');
                              badgeColor = const Color(0xFFDC2626);
                              borderColor = const Color(0xFFDC2626);
                              textColor = Colors.white;
                            } else if (isNb) {
                              ballText = d.runsBatter > 0 ? 'Nb+${d.runsBatter}' : '${d.totalRuns}Nb';
                              badgeColor = const Color(0xFFFFF7ED);
                              borderColor = const Color(0xFFFDBA74);
                              textColor = const Color(0xFFC2410C);
                            } else if (isWide) {
                              ballText = '${d.totalRuns}Wd';
                              badgeColor = const Color(0xFFFFFBEB);
                              borderColor = const Color(0xFFFDE68A);
                              textColor = const Color(0xFFB45309);
                            } else if (isBye) {
                              ballText = '${d.totalRuns}B';
                              badgeColor = const Color(0xFFF0FDFA);
                              borderColor = const Color(0xFF99F6E4);
                              textColor = const Color(0xFF0F766E);
                            } else if (isSix) {
                              ballText = '6';
                              badgeColor = const Color(0xFF7C3AED);
                              borderColor = const Color(0xFF7C3AED);
                              textColor = Colors.white;
                            } else if (isFour) {
                              ballText = '4';
                              badgeColor = const Color(0xFF2563EB);
                              borderColor = const Color(0xFF2563EB);
                              textColor = Colors.white;
                            } else if (isDot) {
                              ballText = '•';
                              badgeColor = const Color(0xFFF1F5F9);
                              borderColor = const Color(0xFFE2E8F0);
                              textColor = const Color(0xFF64748B);
                            } else {
                              ballText = '${d.runsBatter}';
                              badgeColor = const Color(0xFFECFDF5);
                              borderColor = const Color(0xFFA7F3D0);
                              textColor = const Color(0xFF047857);
                            }

                            return Container(
                              margin: const EdgeInsets.only(right: 6),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                              decoration: BoxDecoration(
                                color: badgeColor,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: borderColor),
                              ),
                              child: Text(
                                ballText,
                                style: TextStyle(
                                  color: textColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                ],
              ),
            );
          }),

          // Runs Keypad (0, 1, 2, 3, 4, 6) - Clean Tactile CricBeat Keypad
          Row(
            children: [0, 1, 2, 3, 4, 6].map((run) {
              final isFour = run == 4;
              final isSix = run == 6;
              final isDot = run == 0;

              LinearGradient? buttonGradient;
              Color buttonColor = Colors.white;
              Color textColor = const Color(0xFF0F172A);
              Color borderColor = const Color(0xFFE2E8F0);
              Color shadowColor = const Color(0x0A0F172A);

              if (isFour) {
                buttonGradient = const LinearGradient(
                  colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                );
                textColor = Colors.white;
                borderColor = Colors.transparent;
                shadowColor = const Color(0x332563EB);
              } else if (isSix) {
                buttonGradient = const LinearGradient(
                  colors: [Color(0xFF7C3AED), Color(0xFF6D28D9)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                );
                textColor = Colors.white;
                borderColor = Colors.transparent;
                shadowColor = const Color(0x337C3AED);
              } else if (isDot) {
                buttonColor = const Color(0xFFF8FAFC);
                textColor = const Color(0xFF475569);
                borderColor = const Color(0xFFCBD5E1);
              }

              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: InkWell(
                    onTap: (striker == null || nonStriker == null)
                        ? () {
                            _showOpeningCreaseDialog(context, db, currentInnings, battingTeamPlayers, bowlingTeamPlayers);
                          }
                        : bowler == null
                            ? () {
                                _showBowlerSelectDialog(context, db, currentInnings, bowlingTeamPlayers, prevBowlerId);
                              }
                            : () {
                                _executeDelivery(
                                  context: context,
                                  db: db,
                                  inn: currentInnings,
                                  bowlingPlayers: bowlingTeamPlayers,
                                  runsBatter: run,
                                );
                              },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: buttonGradient == null ? buttonColor : null,
                        gradient: buttonGradient,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor, width: 1.1),
                        boxShadow: [
                          BoxShadow(color: shadowColor, blurRadius: 8, offset: const Offset(0, 3)),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '$run',
                        style: TextStyle(
                          color: textColor,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 10),

          // Action Row: EXTRAS, OVERTHROW & WICKET
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: (striker == null || nonStriker == null)
                      ? () => _showOpeningCreaseDialog(context, db, currentInnings, battingTeamPlayers, bowlingTeamPlayers)
                      : bowler == null
                          ? () => _showBowlerSelectDialog(context, db, currentInnings, bowlingTeamPlayers, prevBowlerId)
                          : () => _showExtrasDialog(
                              context,
                              db,
                              currentInnings,
                              bowlingTeamPlayers,
                              striker: striker,
                              nonStriker: nonStriker,
                              bowler: bowler,
                            ),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFCD34D), width: 1.2),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'EXTRAS (Wd/Nb/B)',
                      style: TextStyle(
                        color: Color(0xFFB45309),
                        fontWeight: FontWeight.w800,
                        fontSize: 11.5,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  onTap: (striker == null || nonStriker == null)
                      ? () => _showOpeningCreaseDialog(context, db, currentInnings, battingTeamPlayers, bowlingTeamPlayers)
                      : bowler == null
                          ? () => _showBowlerSelectDialog(context, db, currentInnings, bowlingTeamPlayers, prevBowlerId)
                          : () => _showOverthrowDialog(
                              context,
                              db,
                              currentInnings,
                              bowlingTeamPlayers,
                            ),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF2FF),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFC7D2FE), width: 1.2),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'OVERTHROW (+OT)',
                      style: TextStyle(
                        color: Color(0xFF4338CA),
                        fontWeight: FontWeight.w800,
                        fontSize: 11.5,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  onTap: (striker == null || nonStriker == null)
                      ? () => _showOpeningCreaseDialog(context, db, currentInnings, battingTeamPlayers, bowlingTeamPlayers)
                      : bowler == null
                          ? () => _showBowlerSelectDialog(context, db, currentInnings, bowlingTeamPlayers, prevBowlerId)
                          : () {
                              showDialog(
                                context: context,
                                builder: (ctx) => WicketDialog(
                                  striker: striker,
                                  nonStriker: nonStriker,
                                  battingTeamPlayers: battingTeamPlayers,
                                  bowlingTeamPlayers: bowlingTeamPlayers,
                                  deliveries: db.deliveries,
                                  inningsId: currentInnings.id,
                                  currentWickets: currentInnings.wickets,
                                  onConfirmWicket: ({
                                    required dismissalType,
                                    required dismissedPlayerId,
                                    fielderId,
                                    nextBatterId,
                                  }) {
                                    _executeDelivery(
                                      context: context,
                                      db: db,
                                      inn: currentInnings,
                                      bowlingPlayers: bowlingTeamPlayers,
                                      runsBatter: 0,
                                      isWicket: true,
                                      dismissalType: dismissalType,
                                      dismissedPlayerId: dismissedPlayerId,
                                      fielderId: fielderId,
                                      nextBatterId: nextBatterId,
                                    );
                                    final updatedInn = db.inningsList.firstWhere((i) => i.id == currentInnings.id);
                                    if (!updatedInn.isCompleted &&
                                        (updatedInn.currentStrikerId == null ||
                                            updatedInn.currentNonStrikerId == null)) {
                                      WidgetsBinding.instance.addPostFrameCallback((_) {
                                        if (mounted) {
                                          _showNextBatterSelectDialog(
                                            context,
                                            db,
                                            updatedInn,
                                            battingTeamPlayers,
                                          );
                                        }
                                      });
                                    }
                                  },
                                ),
                              );
                            },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: const [
                        BoxShadow(color: Color(0x33DC2626), blurRadius: 8, offset: Offset(0, 3)),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'WICKET (OUT!)',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // ROOM MODALS
  // ==========================================

  void _showEnterRoomDialog(BuildContext context, MockDatabase db, MatchModel match) {
    if (!db.isAuthenticated) {
      showDialog(
        context: context,
        builder: (ctx) => AuthModalDialog(
          initialActionPrompt: 'Login Required: Please sign in or register to enter scoring room.',
          onAuthSuccess: () => setState(() {}),
        ),
      );
      return;
    }

    final existingRoom = db.getScoringRoomForMatch(match.id);
    final roomController = TextEditingController(text: existingRoom?.id ?? 'ROOM-BPL-01');
    final passController = TextEditingController();
    String? errorMessage;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: GlassTokens.bgLightBlue,
            title: Row(
              children: const [
                Icon(Icons.vpn_key, color: Color(0xFF34D399), size: 20),
                SizedBox(width: 8),
                Text('Enter Scoring Room', style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Unlock official ball-by-ball scoring for ${match.stage}.',
                    style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 12),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: roomController,
                    style: const TextStyle(color: GlassTokens.inkPrimary),
                    decoration: InputDecoration(
                      labelText: 'Scoring Room ID',
                      labelStyle: const TextStyle(color: GlassTokens.inkSecondary),
                      hintText: 'e.g. ROOM-BPL-01',
                      hintStyle: const TextStyle(color: GlassTokens.inkMuted),
                      prefixIcon: const Icon(Icons.meeting_room, color: GlassTokens.inkSecondary),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passController,
                    obscureText: true,
                    style: const TextStyle(color: GlassTokens.inkPrimary),
                    decoration: InputDecoration(
                      labelText: 'Passcode PIN',
                      labelStyle: const TextStyle(color: GlassTokens.inkSecondary),
                      hintText: 'e.g. 1234',
                      hintStyle: const TextStyle(color: GlassTokens.inkMuted),
                      prefixIcon: const Icon(Icons.password, color: GlassTokens.inkSecondary),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (errorMessage != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorMessage!,
                      style: const TextStyle(color: Colors.redAccent, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel', style: TextStyle(color: GlassTokens.inkSecondary)),
              ),
              ElevatedButton(
                onPressed: () {
                  final success = db.unlockScoringRoom(
                    matchId: match.id,
                    roomId: roomController.text,
                    passcode: passController.text,
                  ) || db.unlockTournamentScoring(
                    tournamentIdOrRoomId: roomController.text,
                    passcode: passController.text,
                  );
                  if (success) {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: const Color(0xFF059669),
                        content: Text('Scoring console unlocked for ${match.stage}!'),
                      ),
                    );
                  } else {
                    setDialogState(() {
                      errorMessage = 'Invalid Tournament ID, Room ID, or Passcode.';
                    });
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF34D399),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Unlock Console', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showCreateRoomDialog(BuildContext context, MockDatabase db, MatchModel match) {
    if (!db.isAuthenticated) {
      showDialog(
        context: context,
        builder: (ctx) => AuthModalDialog(
          initialActionPrompt: 'Login Required: Please sign in or register to create scoring room.',
          onAuthSuccess: () => setState(() {}),
        ),
      );
      return;
    }

    final generatedRoomId = 'ROOM-BPL-0${match.id.replaceAll(RegExp(r'[^0-9]'), '')}';
    final roomController = TextEditingController(text: generatedRoomId);
    final passController = TextEditingController(text: '1234');
    final nameController = TextEditingController(text: 'Host Scorer');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: GlassTokens.bgLightBlue,
        title: Row(
          children: const [
            Icon(Icons.add_circle, color: Color(0xFF34D399), size: 20),
            SizedBox(width: 8),
            Text('Create Scoring Room', style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Create a private room for ${match.stage}. Only individuals who receive the Room ID & PIN will be able to change or conduct scores.',
                style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 12),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: roomController,
                style: const TextStyle(color: GlassTokens.inkPrimary),
                decoration: InputDecoration(
                  labelText: 'Room ID',
                  labelStyle: const TextStyle(color: GlassTokens.inkSecondary),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: passController,
                style: const TextStyle(color: GlassTokens.inkPrimary),
                decoration: InputDecoration(
                  labelText: 'Secret Passcode PIN',
                  labelStyle: const TextStyle(color: GlassTokens.inkSecondary),
                  hintText: 'e.g. 1234',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameController,
                style: const TextStyle(color: GlassTokens.inkPrimary),
                decoration: InputDecoration(
                  labelText: 'Created By (Your Name / Role)',
                  labelStyle: const TextStyle(color: GlassTokens.inkSecondary),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: GlassTokens.inkSecondary)),
          ),
          ElevatedButton(
            onPressed: () {
              if (roomController.text.trim().isEmpty || passController.text.trim().isEmpty) return;
              final newRoom = db.createScoringRoom(
                matchId: match.id,
                roomId: roomController.text,
                passcode: passController.text,
                createdBy: nameController.text,
              );
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: const Color(0xFF059669),
                  content: Text('Room "${newRoom.id}" created! Official scorer mode activated.'),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF34D399),
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Create & Start Scoring', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // HELPER DIALOGS
  // ==========================================

  String _formatPlayerName(Player? p, String fallback) {
    if (p == null) return fallback;
    final fn = p.fullName.trim();
    if (fn.isNotEmpty) return fn;
    final dn = p.displayName.trim();
    if (dn.isNotEmpty) return dn;
    return fallback;
  }

  void _showNextBatterSelectDialog(
    BuildContext context,
    MockDatabase db,
    Innings inn,
    List<Player> batters,
  ) {
    final available = CricketRulesEngine.getAvailableIncomingBatsmen(
      teamPlayers: batters,
      deliveries: db.deliveries,
      inningsId: inn.id,
      currentStrikerId: inn.currentStrikerId,
      currentNonStrikerId: inn.currentNonStrikerId,
    );
    if (available.isEmpty) return;

    final needStriker = inn.currentStrikerId == null;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.person_add_alt_1_rounded, color: Color(0xFF009270), size: 22),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Select Next Batter',
                style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 16, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  needStriker
                      ? 'Choose the incoming batter to take strike:'
                      : 'Choose the incoming batter for the non-striker end:',
                  style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                ...available.map((p) {
                  final pName = _formatPlayerName(p, 'Batter');
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        radius: 16,
                        backgroundColor: const Color(0xFFECFDF5),
                        child: const Icon(Icons.sports_cricket, color: Color(0xFF009270), size: 16),
                      ),
                      title: Text(
                        pName,
                        style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13.5, fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        '${p.roleString} • ${p.battingStyle}',
                        style: const TextStyle(color: GlassTokens.inkMuted, fontSize: 11),
                      ),
                      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Color(0xFF009270)),
                      onTap: () {
                        Navigator.pop(ctx);
                        if (needStriker) {
                          db.setStriker(inn.id, p.id);
                        } else {
                          db.setNonStriker(inn.id, p.id);
                        }
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showBatterSelectDialog(
    BuildContext context,
    MockDatabase db,
    Innings inn,
    List<Player> batters, {
    required bool isStriker,
    String? otherBatterId,
  }) {
    final available = batters.where((p) => p.id != otherBatterId).toList();
    showModalBottomSheet(
      context: context,
      backgroundColor: GlassTokens.bgLightBlue,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isStriker ? 'SELECT OPENING STRIKER (Facing 0.1)' : 'SELECT OPENING NON-STRIKER',
                textAlign: TextAlign.center,
                style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              ...available.map((p) {
                final pName = p.fullName.isNotEmpty ? p.fullName : p.displayName;
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isStriker ? Colors.amber.withValues(alpha: 0.2) : const Color(0xFF009270).withValues(alpha: 0.2),
                    child: Icon(isStriker ? Icons.sports_cricket : Icons.directions_run, color: isStriker ? Colors.amber : const Color(0xFF34D399), size: 18),
                  ),
                  title: Text(pName, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                  subtitle: Text(p.battingStyle, style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11)),
                  onTap: () {
                    Navigator.pop(ctx);
                    if (isStriker) {
                      db.setStriker(inn.id, p.id);
                    } else {
                      db.setNonStriker(inn.id, p.id);
                    }
                  },
                );
              }),
            ],
          ),
        );
      },
    );
  }

  void _executeDelivery({
    required BuildContext context,
    required MockDatabase db,
    required Innings inn,
    required List<Player> bowlingPlayers,
    required int runsBatter,
    int extrasRuns = 0,
    ExtrasType extrasType = ExtrasType.none,
    bool isWicket = false,
    DismissalType? dismissalType,
    String? dismissedPlayerId,
    String? fielderId,
    String? nextBatterId,
  }) {
    if (!db.isAuthenticated) {
      showDialog(
        context: context,
        builder: (ctx) => AuthModalDialog(
          initialActionPrompt: 'Login Required: Please sign in or register to record deliveries.',
          onAuthSuccess: () => setState(() {}),
        ),
      );
      return;
    }

    // Prevent double-tap / rapid-tap duplicate deliveries (especially on over's last ball)
    final liveInn = db.inningsList.where((i) => i.id == inn.id).firstOrNull;
    if (liveInn == null || liveInn.isCompleted) return;
    if (liveInn.wickets > 0 &&
        (liveInn.currentStrikerId == null ||
            liveInn.currentNonStrikerId == null)) {
      final batters = db.players
          .where((p) =>
              p.teamId == liveInn.battingTeamId ||
              (liveInn.inningsNumber == 1
                  ? db.matches.firstWhere((m) => m.id == liveInn.matchId).playingXIA.contains(p.id)
                  : db.matches.firstWhere((m) => m.id == liveInn.matchId).playingXIB.contains(p.id)))
          .toList();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _showNextBatterSelectDialog(context, db, liveInn, batters);
        }
      });
      return;
    }
    final prevOverBowlerId = CricketRulesEngine.getPreviousOverBowlerId(
      deliveries: db.deliveries,
      inningsId: liveInn.id,
      legalBalls: liveInn.legalBalls,
    );
    final needsNewBowler = liveInn.currentBowlerId == null ||
        (liveInn.legalBalls > 0 &&
            liveInn.legalBalls % 6 == 0 &&
            prevOverBowlerId != null &&
            prevOverBowlerId == liveInn.currentBowlerId &&
            bowlingPlayers.length > 1);
    if (_isAwaitingBowlerSelection || needsNewBowler) {
      if (!_isAwaitingBowlerSelection) {
        _isAwaitingBowlerSelection = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _showBowlerSelectDialog(
              context,
              db,
              liveInn,
              bowlingPlayers,
              prevOverBowlerId,
            );
          }
        });
      }
      return;
    }

    final isTestBinding = WidgetsBinding.instance.runtimeType.toString().contains('Test');
    final now = DateTime.now();
    if (!isTestBinding && _lastDeliveryTapAt != null && now.difference(_lastDeliveryTapAt!) < const Duration(milliseconds: 220)) {
      return;
    }
    _lastDeliveryTapAt = now;

    final activeBowlerBeforeBall = liveInn.currentBowlerId;
    db.recordDelivery(
      inningsId: liveInn.id,
      runsBatter: runsBatter,
      extrasRuns: extrasRuns,
      extrasType: extrasType,
      isWicket: isWicket,
      dismissalType: dismissalType,
      dismissedPlayerId: dismissedPlayerId,
      fielderId: fielderId,
      nextBatterId: nextBatterId,
    );

    final updated = db.inningsList.firstWhere((i) => i.id == liveInn.id);
    final match = db.matches.firstWhere((m) => m.id == liveInn.matchId);

    if (updated.inningsNumber == 1 && updated.isCompleted) {
      setState(() {});
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final teamAPlayers = db.players.where((p) => match.playingXIA.contains(p.id) || p.teamId == match.teamAId).toList();
          final teamBPlayers = db.players.where((p) => match.playingXIB.contains(p.id) || p.teamId == match.teamBId).toList();
          _showStartInnings2Modal(context, db, match, updated, teamAPlayers, teamBPlayers);
        }
      });
      return;
    }

    if (updated.currentBowlerId == null && !updated.isCompleted) {
      _isAwaitingBowlerSelection = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _showBowlerSelectDialog(context, db, updated, bowlingPlayers, activeBowlerBeforeBall);
        }
      });
    }
  }

  void _showOpeningCreaseDialog(
    BuildContext context,
    MockDatabase db,
    Innings inn,
    List<Player> battingPlayers,
    List<Player> bowlingPlayers,
  ) {
    String? curStrikerId = inn.currentStrikerId ?? battingPlayers.firstOrNull?.id;
    String? curNonStrikerId = inn.currentNonStrikerId ?? (battingPlayers.length > 1 ? battingPlayers[1].id : battingPlayers.firstOrNull?.id);
    String? curBowlerId = inn.currentBowlerId ?? bowlingPlayers.where((p) => p.role == PlayerRole.bowler).firstOrNull?.id ??
        (bowlingPlayers.isNotEmpty ? bowlingPlayers.first.id : (battingPlayers.isNotEmpty ? battingPlayers.first.id : null));

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: GlassTokens.bgLightBlue,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        return StatefulBuilder(builder: (sheetCtx, setSheetState) {
          final isSameBatter = curStrikerId != null && curNonStrikerId != null && curStrikerId == curNonStrikerId && battingPlayers.length > 1;
          return Padding(
            padding: EdgeInsets.only(
              top: 20,
              left: 20,
              right: 20,
              bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'SELECT OPENING CREASE LINEUP (INNINGS ${inn.inningsNumber})',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13.5, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 14),

                  // Striker
                  const Text('Opening Striker (* facing ball 0.1):', style: TextStyle(color: Colors.amber, fontSize: 11, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  DropdownButtonFormField<String>(
                    value: curStrikerId,
                    isExpanded: true,
                    dropdownColor: Colors.white,
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 12),
                    decoration: InputDecoration(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    items: battingPlayers.map((p) {
                      final pName = p.fullName.isNotEmpty ? p.fullName : p.displayName;
                      return DropdownMenuItem(value: p.id, child: Text(pName, overflow: TextOverflow.ellipsis));
                    }).toList(),
                    onChanged: (val) => setSheetState(() => curStrikerId = val),
                  ),
                  const SizedBox(height: 10),

                  // Non-Striker
                  const Text('Opening Non-Striker (runner):', style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 11, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  DropdownButtonFormField<String>(
                    value: curNonStrikerId,
                    isExpanded: true,
                    dropdownColor: Colors.white,
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 12),
                    decoration: InputDecoration(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    items: battingPlayers.map((p) {
                      final pName = p.fullName.isNotEmpty ? p.fullName : p.displayName;
                      return DropdownMenuItem(value: p.id, child: Text(pName, overflow: TextOverflow.ellipsis));
                    }).toList(),
                    onChanged: (val) => setSheetState(() => curNonStrikerId = val),
                  ),
                  const SizedBox(height: 10),

                  if (isSameBatter) ...[
                    const Text('⚠️ Striker & Non-Striker must be different players.', style: TextStyle(color: Colors.redAccent, fontSize: 11)),
                    const SizedBox(height: 10),
                  ],

                  // Bowler
                  const Text('Opening Bowler (Over 1):', style: TextStyle(color: Color(0xFF34D399), fontSize: 11, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  DropdownButtonFormField<String>(
                    value: curBowlerId,
                    isExpanded: true,
                    dropdownColor: Colors.white,
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 12),
                    decoration: InputDecoration(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    items: bowlingPlayers.map((p) {
                      final pName = p.fullName.isNotEmpty ? p.fullName : p.displayName;
                      return DropdownMenuItem(value: p.id, child: Text(pName, overflow: TextOverflow.ellipsis));
                    }).toList(),
                    onChanged: (val) => setSheetState(() => curBowlerId = val),
                  ),
                  const SizedBox(height: 18),

                  ElevatedButton(
                    onPressed: (!isSameBatter && curStrikerId != null && curNonStrikerId != null && curBowlerId != null)
                        ? () {
                            Navigator.pop(ctx);
                            db.setOpeningCrease(
                              inningsId: inn.id,
                              strikerId: curStrikerId!,
                              nonStrikerId: curNonStrikerId!,
                              bowlerId: curBowlerId!,
                            );
                          }
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF009270),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Save Crease Lineup', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          );
        });
      },
    );
  }

  void _showBowlerSelectDialog(BuildContext context, MockDatabase db, Innings inn, List<Player> bowlers, String? prevBowlerId) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => OverCompleteDialog(
        completedOverNumber: (inn.legalBalls ~/ 6),
        bowlingTeamPlayers: bowlers,
        deliveries: db.deliveries,
        inningsId: inn.id,
        previousOverBowlerId: prevBowlerId,
        maxOversPerBowler: (() {
          final m = db.getMatch(inn.matchId);
          if (m == null) return 4;
          return m.maxOversPerBowler ?? (m.overs / 5).ceil().clamp(1, m.overs);
        })(),
        onSelectBowler: (bowlerId) {
          _isAwaitingBowlerSelection = false;
          db.setBowler(inn.id, bowlerId);
        },
      ),
    ).whenComplete(() {
      if (mounted) {
        setState(() => _isAwaitingBowlerSelection = false);
      } else {
        _isAwaitingBowlerSelection = false;
      }
    });
  }

  void _showImpactPlayerSwapDialog(
    BuildContext context,
    MockDatabase db,
    MatchModel match,
    Innings? currentInnings,
  ) {
    final teamA = db.getTeam(match.teamAId) ?? MockDatabase.emptyTeam;
    final teamB = db.getTeam(match.teamBId) ?? MockDatabase.emptyTeam;
    String selectedTeamId = currentInnings?.battingTeamId ?? teamA.id;
    String? outPlayerId;
    String? inPlayerId;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dlgCtx, setDlg) {
          final isTeamA = selectedTeamId == teamA.id;
          final xiIds = isTeamA ? match.playingXIA : match.playingXIB;
          final allTeamSquad = db.players
              .where((p) => p.teamId == selectedTeamId || xiIds.contains(p.id))
              .toList();
          final playingXI = xiIds.isNotEmpty
              ? allTeamSquad.where((p) => xiIds.contains(p.id)).toList()
              : allTeamSquad;
          final benchPlayers = allTeamSquad.where((p) => !xiIds.contains(p.id)).toList();
          final incomingPool = benchPlayers.isNotEmpty
              ? benchPlayers
              : allTeamSquad.where((p) => p.id != outPlayerId).toList();

          outPlayerId ??= playingXI.firstOrNull?.id;
          if (outPlayerId != null && !playingXI.any((p) => p.id == outPlayerId)) {
            outPlayerId = playingXI.firstOrNull?.id;
          }
          if (inPlayerId == null || !incomingPool.any((p) => p.id == inPlayerId)) {
            inPlayerId = incomingPool.firstOrNull?.id;
          }

          return AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Row(
              children: [
                Icon(Icons.swap_calls_rounded, color: Color(0xFF4F46E5), size: 22),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Impact Player / Squad Swap',
                    style: TextStyle(color: Color(0xFF0F172A), fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Swap a player from the Playing XI with an Impact Player from the team squad. Prior stats of the outgoing player are preserved.',
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 11.5),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: Center(child: Text(teamA.shortName, style: TextStyle(fontWeight: FontWeight.w800, color: isTeamA ? Colors.white : const Color(0xFF0F172A)))),
                          selected: isTeamA,
                          selectedColor: const Color(0xFF009270),
                          backgroundColor: const Color(0xFFF1F5F9),
                          onSelected: (_) => setDlg(() {
                            selectedTeamId = teamA.id;
                            outPlayerId = null;
                            inPlayerId = null;
                          }),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: Center(child: Text(teamB.shortName, style: TextStyle(fontWeight: FontWeight.w800, color: !isTeamA ? Colors.white : const Color(0xFF0F172A)))),
                          selected: !isTeamA,
                          selectedColor: const Color(0xFF009270),
                          backgroundColor: const Color(0xFFF1F5F9),
                          onSelected: (_) => setDlg(() {
                            selectedTeamId = teamB.id;
                            outPlayerId = null;
                            inPlayerId = null;
                          }),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('Outgoing Player (Playing XI)', style: TextStyle(color: Color(0xFF0F172A), fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: outPlayerId,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: playingXI
                        .map((p) => DropdownMenuItem(value: p.id, child: Text('${p.fullName} (${p.roleString})')))
                        .toList(),
                    onChanged: (val) => setDlg(() => outPlayerId = val),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Incoming Impact Player (Squad)', style: TextStyle(color: Color(0xFF0F172A), fontSize: 12, fontWeight: FontWeight.w700)),
                      TextButton.icon(
                        onPressed: () {
                          final nameCtrl = TextEditingController();
                          final phoneCtrl = TextEditingController();
                          showDialog(
                            context: context,
                            builder: (addCtx) => AlertDialog(
                              title: const Text('Add Squad Player'),
                              content: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Player Full Name *')),
                                  TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Mobile Number')),
                                ],
                              ),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(addCtx), child: const Text('Cancel')),
                                ElevatedButton(
                                  onPressed: () {
                                    if (nameCtrl.text.trim().isEmpty) return;
                                    final added = db.addPlayerToTeam(
                                      teamId: selectedTeamId,
                                      fullName: nameCtrl.text.trim(),
                                      mobileNumber: phoneCtrl.text.trim(),
                                    );
                                    Navigator.pop(addCtx);
                                    setDlg(() => inPlayerId = added.id);
                                  },
                                  child: const Text('Add'),
                                ),
                              ],
                            ),
                          );
                        },
                        icon: const Icon(Icons.person_add_alt_1_rounded, size: 14, color: Color(0xFF009270)),
                        label: const Text('+ Add Sub', style: TextStyle(color: Color(0xFF009270), fontSize: 11, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                  if (incomingPool.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'No bench players available. Tap "+ Add Sub" above to add an Impact Player to this team’s squad.',
                        style: TextStyle(color: Color(0xFFB45309), fontSize: 11.5),
                      ),
                    )
                  else
                    DropdownButtonFormField<String>(
                      value: inPlayerId,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: const Color(0xFFECFDF5),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      items: incomingPool
                          .map((p) => DropdownMenuItem(value: p.id, child: Text('${p.fullName} (${p.roleString})')))
                          .toList(),
                      onChanged: (val) => setDlg(() => inPlayerId = val),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: (outPlayerId == null || inPlayerId == null || outPlayerId == inPlayerId)
                    ? null
                    : () {
                        final ok = db.swapImpactPlayer(
                          matchId: match.id,
                          teamId: selectedTeamId,
                          outPlayerId: outPlayerId!,
                          inPlayerId: inPlayerId!,
                        );
                        Navigator.pop(ctx);
                        if (ok) {
                          final inP = db.getPlayer(inPlayerId!);
                          final outP = db.getPlayer(outPlayerId!);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: const Color(0xFF4F46E5),
                              content: Text('Impact Swap: ${inP?.fullName ?? "Sub"} replaced ${outP?.fullName ?? "Player"}!'),
                            ),
                          );
                        }
                      },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4F46E5), foregroundColor: Colors.white),
                child: const Text('Confirm Impact Swap', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPadControlPill({
    required IconData icon,
    required String label,
    required Color bg,
    required Color border,
    required Color fg,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(color: fg, fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  void _showOverthrowDialog(
    BuildContext context,
    MockDatabase db,
    Innings inn,
    List<Player> bowlingTeamPlayers,
  ) {
    int runsRan = 1;
    int overthrowRuns = 4;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          final totalRuns = runsRan + overthrowRuns;
          return AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Row(
              children: [
                Icon(Icons.sync_alt_rounded, color: Color(0xFF4F46E5), size: 22),
                SizedBox(width: 8),
                Text(
                  'Overthrow Runs',
                  style: TextStyle(color: Color(0xFF0F172A), fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Select runs completed by the batters plus overthrow runs conceded by the fielding side:',
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                ),
                const SizedBox(height: 14),
                const Text('Runs Ran by Batter', style: TextStyle(color: Color(0xFF0F172A), fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Row(
                  children: [0, 1, 2, 3].map((r) {
                    final sel = runsRan == r;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: ChoiceChip(
                          label: Center(child: Text('$r', style: TextStyle(fontWeight: FontWeight.w800, color: sel ? Colors.white : const Color(0xFF0F172A)))),
                          selected: sel,
                          selectedColor: const Color(0xFF009270),
                          backgroundColor: const Color(0xFFF1F5F9),
                          onSelected: (_) => setDialogState(() => runsRan = r),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                const Text('Overthrow Runs (+)', style: TextStyle(color: Color(0xFF0F172A), fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Row(
                  children: [1, 2, 3, 4].map((ot) {
                    final sel = overthrowRuns == ot;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: ChoiceChip(
                          label: Center(child: Text('+$ot', style: TextStyle(fontWeight: FontWeight.w800, color: sel ? Colors.white : const Color(0xFF0F172A)))),
                          selected: sel,
                          selectedColor: const Color(0xFF4F46E5),
                          backgroundColor: const Color(0xFFF1F5F9),
                          onSelected: (_) => setDialogState(() => overthrowRuns = ot),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                  ),
                  child: Text(
                    'Total: $totalRuns Runs ($runsRan ran + $overthrowRuns overthrow)',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF047857), fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B))),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _executeDelivery(
                    context: context,
                    db: db,
                    inn: inn,
                    bowlingPlayers: bowlingTeamPlayers,
                    runsBatter: totalRuns,
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF009270),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: Text('Record $totalRuns Runs', style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showExtrasDialog(
    BuildContext context,
    MockDatabase db,
    Innings inn,
    List<Player> bowlingTeamPlayers, {
    Player? striker,
    Player? nonStriker,
    Player? bowler,
  }) {
    ExtrasScoringSheet.show(
      context,
      innings: inn,
      striker: striker,
      nonStriker: nonStriker,
      bowler: bowler,
      onConfirmExtras: ({
        required ExtrasType extrasType,
        required int extrasRuns,
        required int runsBatter,
      }) {
        _executeDelivery(
          context: context,
          db: db,
          inn: inn,
          bowlingPlayers: bowlingTeamPlayers,
          runsBatter: runsBatter,
          extrasRuns: extrasRuns,
          extrasType: extrasType,
        );
      },
    );
  }

  void _showRetireBatterDialog({
    required BuildContext context,
    required MockDatabase db,
    required Innings inn,
    required Player? striker,
    required Player? nonStriker,
    required List<Player> battingTeamPlayers,
  }) {
    if (striker == null || nonStriker == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Both striker and non-striker must be selected before retiring a player.')),
      );
      return;
    }

    final availableDugout = CricketRulesEngine.getAvailableIncomingBatsmen(
      teamPlayers: battingTeamPlayers,
      deliveries: db.deliveries,
      inningsId: inn.id,
      currentStrikerId: striker.id,
      currentNonStrikerId: nonStriker.id,
    );

    if (availableDugout.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No remaining players available in the squad dugout!'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    RetireBatterDialog.show(
      context,
      striker: striker,
      nonStriker: nonStriker,
      availableDugout: availableDugout,
      onConfirmRetire: ({
        required String retiringPlayerId,
        required bool isHurt,
        required String replacementPlayerId,
      }) {
        db.retireBatter(
          inningsId: inn.id,
          retiringPlayerId: retiringPlayerId,
          isHurt: isHurt,
          replacementPlayerId: replacementPlayerId,
        );
        setState(() {});
      },
    );
  }

  void _confirmResetMatch(BuildContext context, MockDatabase db, MatchModel match) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Match Scoring?'),
        content: Text('Are you sure you want to reset "${match.stage}"? Deliveries and scorecards will be cleared so you can re-conduct the toss.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              db.resetMatch(match.id);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Reset', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _confirmEndInnings1Early(
    BuildContext context,
    MockDatabase db,
    MatchModel match,
    Innings? inn1,
    List<Player> teamAPlayers,
    List<Player> teamBPlayers,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => NeoGlassDialog(
        glowColor: NeoGlassTheme.neonEmerald,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'End Innings 1 Early & Start Chase?',
              style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Text(
              'Innings 1 is currently ${inn1?.totalRuns ?? 0}/${inn1?.wickets ?? 0} in ${(inn1?.legalBalls ?? 0) ~/ 6}.${(inn1?.legalBalls ?? 0) % 6} overs.\n\nDo you want to declare/conclude Innings 1 and start Innings 2 with a target of ${(inn1?.totalRuns ?? 0) + 1} runs?',
              style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 12),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel', style: TextStyle(color: GlassTokens.inkSecondary)),
                ),
                const SizedBox(width: 8),
                NeoGlassButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _showStartInnings2Modal(context, db, match, inn1, teamAPlayers, teamBPlayers);
                  },
                  gradient: NeoGlassTheme.neonGradient,
                  child: const Text('Yes, Start Innings 2', style: TextStyle(fontWeight: FontWeight.w900)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showStartInnings2Modal(
    BuildContext context,
    MockDatabase db,
    MatchModel match,
    Innings? inn1,
    List<Player> teamAPlayers,
    List<Player> teamBPlayers,
  ) {
    if (inn1 == null) return;
    final chasingTeamId = (inn1.battingTeamId == match.teamAId) ? match.teamBId : match.teamAId;
    final defendingTeamId = (chasingTeamId == match.teamAId) ? match.teamBId : match.teamAId;

    final chasingTeam = db.getTeam(chasingTeamId) ?? MockDatabase.emptyTeam;
    final defendingTeam = db.getTeam(defendingTeamId) ?? MockDatabase.emptyTeam;

    final chasingPlayers = chasingTeamId == match.teamAId ? teamAPlayers : teamBPlayers;
    final defendingPlayers = defendingTeamId == match.teamAId ? teamAPlayers : teamBPlayers;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StartInnings2Dialog(
        match: match,
        inn1: inn1,
        chasingTeam: chasingTeam,
        defendingTeam: defendingTeam,
        chasingPlayers: chasingPlayers,
        defendingPlayers: defendingPlayers,
        onConfirmLineup: ({
          required String strikerId,
          required String nonStrikerId,
          required String bowlerId,
        }) {
          db.startInnings2(
            matchId: match.id,
            strikerId: strikerId,
            nonStrikerId: nonStrikerId,
            bowlerId: bowlerId,
          );
          setState(() => selectedInningsNum = 2);
        },
      ),
    );
  }
}
