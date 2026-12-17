import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../services/mock_database.dart';
import '../../theme/neo_glass_theme.dart';
import '../../widgets/account_auth_pill.dart';
import '../../widgets/app_animations.dart';
import '../../widgets/cricbeat_logo.dart';
import '../../widgets/ad_banner_widget.dart';
import 'scorer/scorer_screen.dart';
import 'scorer/full_scorecard_dialog.dart';
import 'tournaments/create_tournament_dialog.dart';
import 'tournaments/tournament_hub_screen.dart';
import 'auction/auction_screen.dart';
import 'matches/match_detail_screen.dart';
import 'matches/all_live_matches_screen.dart';
import 'matches/create_direct_match_dialog.dart';
import '../../widgets/activity_audit_dialog.dart';
import '../../widgets/organize_hub_modal.dart';
import '../../widgets/auth_modal_dialog.dart';
import '../utils/image_provider_helper.dart';

class HomeScreen extends StatefulWidget {
  final Function(int) onTabChange;

  const HomeScreen({super.key, required this.onTabChange});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String selectedFilter = 'featured'; // 'featured', 'live', 'upcoming', 'recent', 'auctions'
  String _tournamentStageTab = 'ongoing'; // 'ongoing', 'upcoming', 'completed'
  final TextEditingController _tournamentSearchController = TextEditingController();
  String _selectedTournamentId = 'all';

  final currencyFormat = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

  @override
  void dispose() {
    _tournamentSearchController.dispose();
    super.dispose();
  }

  String _getFilterTitle(MockDatabase db) {
    if (_selectedTournamentId != 'all') {
      final t = db.getTournament(_selectedTournamentId);
      if (t != null) return t.name;
    }
    final q = _tournamentSearchController.text.trim();
    if (q.isNotEmpty) {
      return 'Tournament "$q"';
    }
    return 'All Tournaments';
  }

  @override
  Widget build(BuildContext context) {
    final db = context.watch<MockDatabase>();

    final searchQuery = _tournamentSearchController.text.trim().toLowerCase();

    // 1. Gather all tournaments that have matches or are upcoming
    final tournamentIdsWithMatches = db.matches.map((m) => m.tournamentId).toSet();
    final activeTournaments = db.tournaments
        .where((t) => tournamentIdsWithMatches.contains(t.id) || t.status.toLowerCase() == 'upcoming')
        .toList();

    // 2. Filter matches based on tournament search query & selected tournament chip
    final filteredMatches = db.matches.where((m) {
      if (_selectedTournamentId != 'all' && m.tournamentId != _selectedTournamentId) {
        return false;
      }
      if (searchQuery.isNotEmpty) {
        final tourn = db.getTournament(m.tournamentId);
        final tournName = tourn?.name.toLowerCase() ?? '';
        final tournShort = tourn?.shortName.toLowerCase() ?? '';
        final teamAObj = db.getTeam(m.teamAId);
        final teamBObj = db.getTeam(m.teamBId);
        final teamA = teamAObj?.name.toLowerCase() ?? '';
        final teamB = teamBObj?.name.toLowerCase() ?? '';
        final teamAShort = teamAObj?.shortName.toLowerCase() ?? '';
        final teamBShort = teamBObj?.shortName.toLowerCase() ?? '';
        final venue = m.venue.toLowerCase();
        final stage = m.stage.toLowerCase();

        final matchesTourn = tournName.contains(searchQuery) || tournShort.contains(searchQuery);
        final matchesTeam = teamA.contains(searchQuery) ||
            teamB.contains(searchQuery) ||
            teamAShort.contains(searchQuery) ||
            teamBShort.contains(searchQuery);
        final matchesOther = venue.contains(searchQuery) || stage.contains(searchQuery);

        return matchesTourn || matchesTeam || matchesOther;
      }
      return true;
    }).toList();

    final liveMatches = filteredMatches
        .where((m) => m.status == MatchStatus.live)
        .toList()
      ..sort((a, b) {
        final cmp = b.viewCount.compareTo(a.viewCount);
        if (cmp != 0) return cmp;
        return b.dateTime.compareTo(a.dateTime);
      });
    final pastMatches = filteredMatches.where((m) => m.status == MatchStatus.completed).toList();
    final upcomingMatches = filteredMatches.where((m) => m.status == MatchStatus.scheduled || m.status == MatchStatus.toss).toList();

    // Active Auction
    final liveAuction = db.auctions.where((a) => a.status == AuctionStatus.live).firstOrNull ??
        (db.auctions.isNotEmpty ? db.auctions.first : null);
    final currentLot = liveAuction != null ? db.getLot(liveAuction.currentLotId) : null;
    final lotPlayer = currentLot != null ? db.getPlayer(currentLot.playerId) : null;
    final highBidder = liveAuction != null ? db.getTeam(liveAuction.highBidderTeamId) : null;
    final isAuctionHost = liveAuction != null && db.canManageAuctionFloor(liveAuction.id);
    final isTeamOwner = db.currentAuthenticatedTeam != null;
    final filterTitle = _getFilterTitle(db);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: GlassNavbar(
        title: const CricBeatLogo(height: 30),
        actions: [
          // 1. Notification Bell Icon with badge
          Tooltip(
            message: 'Notifications & Activity',
            child: InkWell(
              onTap: () {
                showDialog(
                  context: context,
                  builder: (ctx) => ActivityAuditDialog(db: db),
                );
              },
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x100F172A),
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.notifications_rounded,
                        color: Color(0xFF475569),
                        size: 19,
                      ),
                    ),
                  ),
                  if (db.auditLogs.isNotEmpty)
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE11D48),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white, width: 1.2),
                        ),
                        child: Text(
                          '${db.auditLogs.length > 9 ? "9+" : db.auditLogs.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          // 2. Profile Avatar + Dropdown
          const AccountAuthPill(avatarOnly: true),
          const SizedBox(width: 10),
          // 3. Quick Match Pill Button
          InkWell(
            onTap: () => _openQuickMatch(context, db),
            borderRadius: BorderRadius.circular(22),
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF009270), Color(0xFF059669)],
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF009270).withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _HeaderVectorIcon(
                      kind: _HeaderIconKind.bolt,
                      color: Colors.white,
                      size: 15),
                  SizedBox(width: 5),
                  Text(
                    'Quick Match',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 30),
        children: [
          // ==========================================
          // 1. TOURNAMENT SEARCH & FILTER BAR
          // ==========================================
          _buildTournamentSearchBar(context, db, activeTournaments),

          // ==========================================
          // QUICK MATCH BANNER
          // ==========================================
          _buildQuickMatchBanner(context, db),

          // ==========================================
          // 2. CRICBUZZ HORIZONTAL MATCHES CAROUSEL
          // ==========================================
          _buildFeaturedMatchesCarousel(context, db, filteredMatches),

          // ==========================================
          // 3. CRICBUZZ SUB-NAVIGATION TABS
          // ==========================================
          _buildCricbuzzSubTabs(liveMatches.length, upcomingMatches.length, pastMatches.length, db.auctions.length),

          const SizedBox(height: 12),

          // ==========================================
          // 4. TAB CONTENT FEED
          // ==========================================
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: _buildFeedBody(
              context: context,
              db: db,
              liveMatches: liveMatches,
              liveAuction: liveAuction,
              currentLot: currentLot,
              lotPlayer: lotPlayer,
              highBidder: highBidder,
              isAuctionHost: isAuctionHost,
              isTeamOwner: isTeamOwner,
              pastMatches: pastMatches,
              upcomingMatches: upcomingMatches,
              searchQuery: searchQuery,
              filterTitle: filterTitle,
            ),
          ),

          const SizedBox(height: 18),

          // ==========================================
          // 5. TOURNAMENTS SECTION (ONGOING / UPCOMING / COMPLETED)
          // ==========================================
          _buildTournamentsDirectorySection(context, db),
          const AdBannerWidget(padding: EdgeInsets.fromLTRB(14, 12, 14, 4)),
        ],
      ),
    );
  }

  String _classifyTournamentStatus(MockDatabase db, Tournament t) {
    final s = t.status.trim().toLowerCase();
    final tMatches = db.matches.where((m) => m.tournamentId == t.id).toList();
    final slots = t.structureConfig?.bracketSlots.where((b) => !b.isBye).toList() ?? [];
    final allSlotsDone = slots.isEmpty ||
        slots.every((b) => b.winnerId != null && b.winnerId!.isNotEmpty);

    if (s == 'completed' ||
        (tMatches.isNotEmpty &&
            tMatches.every((m) => m.status == MatchStatus.completed) &&
            allSlotsDone)) {
      return 'completed';
    }
    if (s == 'ongoing' ||
        s == 'live' ||
        tMatches.any((m) =>
            m.status == MatchStatus.live ||
            m.status == MatchStatus.toss ||
            m.status == MatchStatus.completed)) {
      return 'ongoing';
    }
    return 'upcoming';
  }

  Widget _buildTournamentsDirectorySection(BuildContext context, MockDatabase db) {
    final q = _tournamentSearchController.text.trim().toLowerCase();
    final allTourns = db.tournaments.where((t) {
      if (q.isEmpty) return true;
      return t.name.toLowerCase().contains(q) ||
          t.shortName.toLowerCase().contains(q) ||
          t.location.toLowerCase().contains(q);
    }).toList();

    final ongoing = <Tournament>[];
    final upcoming = <Tournament>[];
    final completed = <Tournament>[];
    for (final t in allTourns) {
      switch (_classifyTournamentStatus(db, t)) {
        case 'completed':
          completed.add(t);
          break;
        case 'ongoing':
          ongoing.add(t);
          break;
        default:
          upcoming.add(t);
      }
    }

    final list = _tournamentStageTab == 'ongoing'
        ? ongoing
        : (_tournamentStageTab == 'upcoming' ? upcoming : completed);

    Widget buildTabPill(String key, String label, int count, Color activeColor) {
      final isSel = _tournamentStageTab == key;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _tournamentStageTab = key),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            decoration: BoxDecoration(
              color: isSel ? activeColor : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                '$label ($count)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isSel ? Colors.white : const Color(0xFF475569),
                  fontSize: 11.5,
                  fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: const Color(0xFF12B98A).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.emoji_events_rounded, size: 17, color: Color(0xFF059669)),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Tournaments',
                  style: TextStyle(
                    color: GlassTokens.inkPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '${allTourns.length} Total',
                style: const TextStyle(
                  color: GlassTokens.inkSecondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                buildTabPill('ongoing', 'Ongoing', ongoing.length, const Color(0xFF12B98A)),
                buildTabPill('upcoming', 'Upcoming', upcoming.length, const Color(0xFF2563EB)),
                buildTabPill('completed', 'Completed', completed.length, const Color(0xFF334155)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (list.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Text(
                'No $_tournamentStageTab tournaments right now.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF64748B), fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            )
          else
            ...list.map((t) {
              final teamCount = db.teams.where((tm) => tm.tournamentId == t.id).length;
              final matchCount = db.matches.where((m) => m.tournamentId == t.id).length;
              final statusKey = _classifyTournamentStatus(db, t);
              final statusColor = statusKey == 'ongoing'
                  ? const Color(0xFF059669)
                  : (statusKey == 'upcoming' ? const Color(0xFF2563EB) : const Color(0xFF475569));
              final statusBg = statusKey == 'ongoing'
                  ? const Color(0xFFD1FAE5)
                  : (statusKey == 'upcoming' ? const Color(0xFFDBEAFE) : const Color(0xFFF1F5F9));
              final logoImg = safeImageProvider(t.logoUrl);

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.035),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TournamentHubScreen(
                          initialTournamentId: t.id,
                          publicBrowse: true,
                        ),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            gradient: const LinearGradient(
                              colors: [Color(0xFF12B98A), Color(0xFF059669)],
                            ),
                            image: logoImg != null
                                ? DecorationImage(image: logoImg, fit: BoxFit.cover)
                                : null,
                          ),
                          child: logoImg == null
                              ? Center(
                                  child: Text(
                                    t.shortName.length > 3 ? t.shortName.substring(0, 3) : t.shortName,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13),
                                  ),
                                )
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.name,
                                style: const TextStyle(
                                  color: Color(0xFF0F172A),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${t.location} • ${t.overs} Ov • $teamCount Teams • $matchCount Matches',
                                style: const TextStyle(
                                  color: Color(0xFF64748B),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            statusKey.toUpperCase(),
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  // =========================================================================
  // QUICK MATCH BANNER
  // =========================================================================
  Widget _buildQuickMatchBanner(BuildContext context, MockDatabase db) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
      child: GlassCard(
        padding: const EdgeInsets.all(16),
        borderRadius: 20,
        glowColor: const Color(0xFF13B98A),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: const Color(0xFF13B98A).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF13B98A).withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.flash_on, color: Color(0xFF13B98A), size: 22),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Start a Quick Match',
                    style: TextStyle(color: Color(0xFF18243A), fontSize: 14.5, fontWeight: FontWeight.w800),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Friendly 2-team match with custom overs & live scoring.',
                    style: TextStyle(color: Color(0xFF74829A), fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            GlassButton(
              onPressed: () => _openQuickMatch(context, db),
              color: const Color(0xFF13B98A),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              borderRadius: 12,
              child: const Text('Play Now', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }

  void _openFullScorecard(BuildContext context, MockDatabase db, MatchModel match) {
    if (!db.isAuthenticated) {
      showDialog(
        context: context,
        builder: (ctx) => AuthModalDialog(
          initialActionPrompt: 'Login Required: Please sign in to view the full scoreboard.',
          onAuthSuccess: () {
            if (!context.mounted) return;
            showDialog(
              context: context,
              builder: (ctx2) => FullScorecardDialog(match: match, db: db),
            );
          },
        ),
      );
      return;
    }
    showDialog(
      context: context,
      builder: (ctx) => FullScorecardDialog(match: match, db: db),
    );
  }

  void _openQuickMatch(BuildContext context, MockDatabase db) {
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
      return;
    }
    showDialog(
      context: context,
      builder: (ctx) => CreateDirectMatchDialog(db: db),
    );
  }

  // =========================================================================
  // CRICBUZZ HORIZONTAL MATCHES CAROUSEL
  // =========================================================================
  Widget _buildFeaturedMatchesCarousel(BuildContext context, MockDatabase db, List<MatchModel> allMatches) {
    if (allMatches.isEmpty) {
      return Container(
        height: 135,
        margin: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF1F2937),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF374151)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.sports_cricket, size: 28, color: Color(0xFF009270)),
            const SizedBox(height: 6),
            const Text(
              'No matches scheduled yet',
              style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            const Text(
              'Organize a tournament to schedule fixtures, conduct toss, and broadcast live scoring.',
              style: TextStyle(color: Colors.white60, fontSize: 11),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return Container(
      height: 152,
      margin: const EdgeInsets.only(top: 8, bottom: 4),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        itemCount: allMatches.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final m = allMatches[index];
          final teamA = db.getTeam(m.teamAId) ?? MockDatabase.emptyTeam;
          final teamB = db.getTeam(m.teamBId) ?? MockDatabase.emptyTeam;
          final inn1 = db.inningsList.where((i) => i.matchId == m.id && i.inningsNumber == 1).firstOrNull;
          final inn2 = db.inningsList.where((i) => i.matchId == m.id && i.inningsNumber == 2).firstOrNull;
          final tourn = db.getTournament(m.tournamentId);

          final isLive = m.status == MatchStatus.live;
          final isCompleted = m.status == MatchStatus.completed;

          final activeInn = inn2 ?? inn1;
          final matchDeliveries = activeInn != null
              ? db.deliveries.where((d) => d.matchId == m.id && d.inningsId == activeInn.id && !d.isUndone).toList()
              : <Delivery>[];
          final recentBalls = matchDeliveries.reversed.take(4).toList().reversed.toList();

          String statusText;
          Color statusColor;

          if (isLive) {
            if (inn2 != null && inn1 != null) {
              final target = inn1.totalRuns + 1;
              final need = (target - inn2.totalRuns).clamp(0, 9999);
              final ballsLeft = ((m.overs * 6) - inn2.legalBalls).clamp(0, m.overs * 6);
              final chaseTeam = inn2.battingTeamId == teamA.id ? teamA.shortName : teamB.shortName;
              statusText = need <= 0
                  ? '$chaseTeam reached target ($target)'
                  : '$chaseTeam need $need runs in $ballsLeft balls • Target $target';
            } else {
              statusText = activeInn != null
                  ? 'CRR: ${activeInn.runRate.toStringAsFixed(1)} • ${activeInn.oversStr} ov'
                  : 'Match in progress';
            }
            statusColor = const Color(0xFF10B981);
          } else if (isCompleted) {
            statusText = m.winnerId != null
                ? '${db.getTeam(m.winnerId)?.shortName ?? "Winner"} won by ${m.winMargin ?? "runs"}'
                : 'Match Completed';
            statusColor = const Color(0xFF059669);
          } else {
            statusText = '${m.venue} • Starts soon';
            statusColor = const Color(0xFF64748B);
          }

          return SizedBox(
            width: 304,
            child: GlassCard(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (ctx) => MatchDetailScreen(matchId: m.id)),
                );
              },
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              borderRadius: 20,
              borderColor: isLive ? const Color(0x66FF5662) : Colors.white,
              glowColor: isLive ? const Color(0xFFFF5662) : const Color(0xFF426BFA),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Top Row: Series & State Pill
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          '${tourn?.shortName ?? "CRICKET"} • ${m.stage.toUpperCase()}',
                          style: const TextStyle(color: Color(0xFF74829A), fontSize: 10, fontWeight: FontWeight.w700),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isLive)
                        const PulsingLiveBadge(label: 'LIVE', color: Color(0xFFFF5662))
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: isCompleted ? const Color(0xFF13B98A).withValues(alpha: 0.14) : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: isCompleted ? const Color(0xFF13B98A).withValues(alpha: 0.4) : const Color(0xFFCBD5E1),
                            ),
                          ),
                          child: Text(
                            isCompleted ? 'RESULT' : 'UPCOMING',
                            style: TextStyle(
                              color: isCompleted ? const Color(0xFF0F766E) : const Color(0xFF74829A),
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),

                  // Team A Score Row
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: teamA.primaryColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          teamA.name,
                          style: const TextStyle(color: Color(0xFF18243A), fontSize: 13, fontWeight: FontWeight.w700),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        inn1 != null ? '${inn1.totalRuns}/${inn1.wickets} (${inn1.oversStr})' : '--',
                        style: const TextStyle(
                          color: Color(0xFF18243A),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),

                  // Team B Score Row
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: teamB.primaryColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          teamB.name,
                          style: const TextStyle(color: Color(0xFF74829A), fontSize: 13, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        inn2 != null ? '${inn2.totalRuns}/${inn2.wickets} (${inn2.oversStr})' : '--',
                        style: const TextStyle(
                          color: Color(0xFF74829A),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),

                  // Result / Target Status String & Recent Balls
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          statusText,
                          style: TextStyle(color: statusColor, fontSize: 10.5, fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (recentBalls.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: recentBalls.map((d) {
                            final label = _getDeliveryLabel(d);
                            final isW = d.isWicket;
                            final isBdry = d.runsBatter == 4 || d.runsBatter == 6;
                            return Container(
                              margin: const EdgeInsets.only(left: 3),
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: isW
                                    ? const Color(0xFFDC2626)
                                    : (isBdry
                                        ? (d.runsBatter == 6 ? const Color(0xFF7C3AED) : const Color(0xFF0284C7))
                                        : const Color(0xFF374151)),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                label,
                                style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // =========================================================================
  // CRICBUZZ SUB-TABS (FLOATING GLASS SEGMENTED NAVIGATION)
  // =========================================================================
  Widget _buildCricbuzzSubTabs(int liveCount, int upcomingCount, int recentCount, int auctionCount) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        borderRadius: 16,
        child: SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _buildPillTab('featured', 'Featured'),
              _buildPillTab('live', 'Live ($liveCount)'),
              _buildPillTab('upcoming', 'Upcoming ($upcomingCount)'),
              _buildPillTab('recent', 'Recent ($recentCount)'),
              _buildPillTab('auctions', 'Auctions (Soon)'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPillTab(String id, String label) {
    final isSelected = selectedFilter == id;
    return InkWell(
      onTap: () => setState(() => selectedFilter = id),
      borderRadius: BorderRadius.circular(11),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        margin: const EdgeInsets.only(right: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF426BFA).withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: isSelected ? const Color(0xFF426BFA).withValues(alpha: 0.25) : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? const Color(0xFF426BFA) : const Color(0xFF74829A),
            fontSize: 12.5,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    );
  }

  // =========================================================================
  // TOURNAMENT SEARCH & FILTER BAR
  // =========================================================================
  Widget _buildTournamentSearchBar(BuildContext context, MockDatabase db, List<Tournament> activeTournaments) {
    final query = _tournamentSearchController.text.trim();
    final hasFilter = query.isNotEmpty || _selectedTournamentId != 'all';

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 12, 14, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Search Input (Floating Glass)
          GlassCard(
            padding: EdgeInsets.zero,
            borderRadius: 16,
            borderColor: hasFilter ? const Color(0xFF426BFA).withValues(alpha: 0.45) : Colors.white,
            glowColor: hasFilter ? const Color(0xFF426BFA) : null,
            child: TextField(
              controller: _tournamentSearchController,
              style: const TextStyle(color: Color(0xFF18243A), fontSize: 13.5, fontWeight: FontWeight.w500),
              decoration: InputDecoration(
                hintText: 'Search matches by match name, team, or tournament...',
                hintStyle: const TextStyle(color: Color(0xFFA0AABD), fontSize: 12.5),
                prefixIcon: const Icon(Icons.search, color: Color(0xFF426BFA), size: 19),
                suffixIcon: hasFilter
                    ? IconButton(
                        icon: const Icon(Icons.clear, color: Color(0xFF64748B), size: 16),
                        tooltip: 'Clear filter',
                        onPressed: () {
                          setState(() {
                            _tournamentSearchController.clear();
                            _selectedTournamentId = 'all';
                          });
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),

          // Horizontal Tournament Filter Chips
          if (activeTournaments.isNotEmpty) ...[
            const SizedBox(height: 8),
            Builder(
              builder: (context) {
                final sortedTournaments = List.of(activeTournaments)
                  ..sort((a, b) {
                    final aHasLive = db.matches.any(
                      (m) => m.tournamentId == a.id && m.status == MatchStatus.live,
                    );
                    final bHasLive = db.matches.any(
                      (m) => m.tournamentId == b.id && m.status == MatchStatus.live,
                    );
                    if (aHasLive != bHasLive) return aHasLive ? -1 : 1;
                    final aViews = db.getTournamentTotalViews(a.id);
                    final bViews = db.getTournamentTotalViews(b.id);
                    if (aViews != bViews) return bViews.compareTo(aViews);
                    final aMatches =
                        db.matches.where((m) => m.tournamentId == a.id).length;
                    final bMatches =
                        db.matches.where((m) => m.tournamentId == b.id).length;
                    return bMatches.compareTo(aMatches);
                  });
                final topTournaments = sortedTournaments.take(5).toList();
                if (_selectedTournamentId != 'all' &&
                    !topTournaments.any((t) => t.id == _selectedTournamentId)) {
                  final selectedIdx = sortedTournaments
                      .indexWhere((t) => t.id == _selectedTournamentId);
                  if (selectedIdx != -1) {
                    topTournaments.add(sortedTournaments[selectedIdx]);
                  }
                }
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildTournamentChip(
                        id: 'all',
                        name: 'All Tournaments',
                        matchCount: db.matches.length,
                        hasLive:
                            db.matches.any((m) => m.status == MatchStatus.live),
                        isSelected:
                            _selectedTournamentId == 'all' && query.isEmpty,
                        onTap: () {
                          setState(() {
                            _selectedTournamentId = 'all';
                            _tournamentSearchController.clear();
                          });
                        },
                      ),
                      ...topTournaments.map((tourn) {
                    final tourMatches = db.matches.where((m) => m.tournamentId == tourn.id).toList();
                    final hasLive = tourMatches.any((m) => m.status == MatchStatus.live);
                    final isSelected = _selectedTournamentId == tourn.id;

                    return _buildTournamentChip(
                      id: tourn.id,
                      name: tourn.shortName.isNotEmpty ? tourn.shortName : tourn.name,
                      fullName: tourn.name,
                      matchCount: tourMatches.length,
                      hasLive: hasLive,
                      isSelected: isSelected,
                      onTap: () {
                        setState(() {
                          _selectedTournamentId = isSelected ? 'all' : tourn.id;
                          _tournamentSearchController.clear();
                        });
                      },
                    );
                  }),
                ],
              ),
            );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTournamentChip({
    required String id,
    required String name,
    String? fullName,
    required int matchCount,
    required bool hasLive,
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
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF009270) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF009270)
                  : (hasLive ? const Color(0xFFFCA5A5) : const Color(0xFFE2E8F0)),
              width: hasLive || isSelected ? 1.2 : 1,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: const Color(0xFF009270).withValues(alpha: 0.2),
                      blurRadius: 6,
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (hasLive) ...[
                const PulsingLiveDot(color: Color(0xFFDC2626), size: 6.5),
                const SizedBox(width: 5),
              ],
              Text(
                name,
                style: TextStyle(
                  color: isSelected ? Colors.white : const Color(0xFF0F172A),
                  fontSize: 11.5,
                  fontWeight: isSelected || hasLive ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.white.withValues(alpha: 0.2)
                      : (hasLive ? const Color(0xFFFEF2F2) : const Color(0xFFF1F5F9)),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  hasLive ? 'LIVE' : '$matchCount',
                  style: TextStyle(
                    color: isSelected ? Colors.white : (hasLive ? const Color(0xFFDC2626) : const Color(0xFF64748B)),
                    fontSize: 8.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================================
  // TAB BODY CONTENT
  // =========================================================================
  Widget _buildFeedBody({
    required BuildContext context,
    required MockDatabase db,
    required List<MatchModel> liveMatches,
    required Auction? liveAuction,
    required AuctionLot? currentLot,
    required Player? lotPlayer,
    required Team? highBidder,
    required bool isAuctionHost,
    required bool isTeamOwner,
    required List<MatchModel> pastMatches,
    required List<MatchModel> upcomingMatches,
    required String searchQuery,
    required String filterTitle,
  }) {
    final hasSearchFilter = searchQuery.isNotEmpty || _selectedTournamentId != 'all';
    final upcomingTournaments = db.tournaments.where((t) {
      if (t.status.toLowerCase() != 'upcoming') return false;
      if (_selectedTournamentId != 'all' && t.id != _selectedTournamentId) return false;
      if (searchQuery.isNotEmpty) {
        final q = searchQuery.toLowerCase();
        return t.name.toLowerCase().contains(q) ||
            t.shortName.toLowerCase().contains(q) ||
            t.location.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    if (selectedFilter == 'featured' || selectedFilter == 'live') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Live Matches Section (Top 4 by views on Home + View All Live page)
          if (liveMatches.isNotEmpty) ...[
            Builder(builder: (context) {
              final displayedLive = liveMatches.take(4).toList();
              final hasMoreLive = liveMatches.length > 4;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (liveMatches.length > 1 || hasSearchFilter)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const PulsingLiveDot(color: Color(0xFFEF4444), size: 7.5),
                              const SizedBox(width: 6),
                              Text(
                                hasSearchFilter
                                    ? '${liveMatches.length} LIVE IN $filterTitle'.toUpperCase()
                                    : (hasMoreLive
                                        ? 'TOP ${displayedLive.length} LIVE (${liveMatches.length} TOTAL)'
                                        : '${liveMatches.length} MATCHES LIVE NOW'),
                                style: const TextStyle(
                                  color: Color(0xFF0F172A),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (hasSearchFilter)
                                Padding(
                                  padding: const EdgeInsets.only(right: 10),
                                  child: InkWell(
                                    onTap: () {
                                      setState(() {
                                        _tournamentSearchController.clear();
                                        _selectedTournamentId = 'all';
                                      });
                                    },
                                    child: const Text(
                                      'Clear Filter',
                                      style: TextStyle(color: Color(0xFF64748B), fontSize: 11, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ),
                              InkWell(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => const AllLiveMatchesScreen()),
                                  );
                                },
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'All Live (${liveMatches.length})',
                                      style: const TextStyle(
                                        color: Color(0xFF009270),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const Icon(Icons.chevron_right, size: 15, color: Color(0xFF009270)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ...displayedLive.map((lm) {
                    final inn1 = db.inningsList.where((i) => i.matchId == lm.id && i.inningsNumber == 1).firstOrNull;
                    final inn2 = db.inningsList.where((i) => i.matchId == lm.id && i.inningsNumber == 2).firstOrNull;
                    final activeInn = inn2 ?? inn1;
                    final teamA = db.getTeam(lm.teamAId) ?? MockDatabase.emptyTeam;
                    final teamB = db.getTeam(lm.teamBId) ?? MockDatabase.emptyTeam;
                    final striker = activeInn != null ? db.getPlayer(activeInn.currentStrikerId) : null;
                    final nonStriker = activeInn != null ? db.getPlayer(activeInn.currentNonStrikerId) : null;
                    final bowler = activeInn != null ? db.getPlayer(activeInn.currentBowlerId) : null;

                    final strikerCard = db.battingScorecards
                        .where((b) => b.inningsId == activeInn?.id && b.playerId == striker?.id)
                        .firstOrNull;
                    final nonStrikerCard = db.battingScorecards
                        .where((b) => b.inningsId == activeInn?.id && b.playerId == nonStriker?.id)
                        .firstOrNull;
                    final bowlerCard = db.bowlingScorecards
                        .where((b) => b.inningsId == activeInn?.id && b.playerId == bowler?.id)
                        .firstOrNull;

                    if (activeInn == null) return const SizedBox.shrink();

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _buildCricbuzzLiveScorecard(
                        context,
                        db,
                        lm,
                        activeInn,
                        teamA,
                        teamB,
                        striker,
                        nonStriker,
                        bowler,
                        strikerCard,
                        nonStrikerCard,
                        bowlerCard,
                      ),
                    );
                  }),
                  if (hasMoreLive)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const AllLiveMatchesScreen()),
                          );
                        },
                        icon: const Icon(Icons.live_tv_rounded, size: 17),
                        label: Text(
                          'View All ${liveMatches.length} Live Matches (${liveMatches.length - 4} more)',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF009270),
                          side: const BorderSide(color: Color(0xFF10B981)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                ],
              );
            }),
          ] else if (selectedFilter == 'live') ...[
            _buildEmptyStateCard(
              title: hasSearchFilter ? 'No Live Matches for "$filterTitle"' : 'No Live Matches',
              subtitle: hasSearchFilter
                  ? 'There are currently no matches in progress for this tournament. Try clearing your search.'
                  : 'Start scoring an upcoming fixture with Room ID & PIN to broadcast live.',
              actionLabel: hasSearchFilter ? 'Show All Matches' : '+ Conduct Toss & Score',
              onAction: () {
                if (hasSearchFilter) {
                  setState(() {
                    _tournamentSearchController.clear();
                    _selectedTournamentId = 'all';
                  });
                } else {
                  widget.onTabChange(1);
                }
              },
            ),
            const SizedBox(height: 14),
          ],

          // Live Auction Spotlight
          if (liveAuction != null && !hasSearchFilter) ...[
            _buildCricbuzzAuctionSpotlight(
              context,
              db,
              liveAuction,
              currentLot,
              lotPlayer,
              highBidder,
              isAuctionHost,
              isTeamOwner,
            ),
            const SizedBox(height: 14),
          ],

          // Featured public feed: Show Match Results & Upcoming Fixtures
          if (selectedFilter == 'featured') ...[
            if (pastMatches.isNotEmpty) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      hasSearchFilter
                          ? 'MATCH RESULTS • ${filterTitle.toUpperCase()}'
                          : 'MATCH RESULTS',
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  InkWell(
                    onTap: () => widget.onTabChange(2),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'View All Results',
                          style: TextStyle(color: Color(0xFF009270), fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                        SizedBox(width: 2),
                        Icon(Icons.chevron_right, size: 14, color: Color(0xFF009270)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ...pastMatches.take(5).map((pm) => _buildPastMatchCard(context, db, pm)),
              const SizedBox(height: 12),
            ] else if (hasSearchFilter && liveMatches.isNotEmpty) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1F2937),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'No completed matches yet for $filterTitle. See live match in progress above.',
                  style: const TextStyle(color: Colors.white60, fontSize: 11.5),
                ),
              ),
            ],

            if (upcomingMatches.isNotEmpty) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      hasSearchFilter
                          ? 'UPCOMING FIXTURES • ${filterTitle.toUpperCase()}'
                          : 'UPCOMING FIXTURES',
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  InkWell(
                    onTap: () {
                      setState(() => selectedFilter = 'upcoming');
                    },
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'View All',
                          style: TextStyle(color: Color(0xFF00F5A0), fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                        SizedBox(width: 2),
                        Icon(Icons.chevron_right, size: 14, color: Color(0xFF00F5A0)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ...upcomingMatches.take(2).map((um) => _buildUpcomingFixtureCard(context, db, um)),
            ],

            if (upcomingTournaments.isNotEmpty) ...[
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'UPCOMING TOURNAMENTS',
                    style: TextStyle(
                      color: Color(0xFF0F172A),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.6,
                    ),
                  ),
                  InkWell(
                    onTap: () => setState(() => selectedFilter = 'upcoming'),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('View All', style: TextStyle(color: Color(0xFF009270), fontSize: 11, fontWeight: FontWeight.bold)),
                        SizedBox(width: 2),
                        Icon(Icons.chevron_right, size: 14, color: Color(0xFF009270)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ...upcomingTournaments.map((ut) => _buildUpcomingTournamentCard(context, db, ut)),
            ],

            if (liveMatches.isEmpty && pastMatches.isEmpty && upcomingMatches.isEmpty && upcomingTournaments.isEmpty) ...[
              if (hasSearchFilter)
                _buildEmptySearchResultsCard(context, searchQuery)
              else if (liveAuction == null)
                _buildEmptyStateCard(
                  title: 'Welcome to Score Io',
                  subtitle: 'No live matches or auctions at this moment. Match results and active auctions will appear here automatically.',
                  actionLabel: 'Organize Match / Tournament',
                  onAction: () => OrganizeHubModal.show(context),
                ),
            ],
          ],
        ],
      );
    }

    if (selectedFilter == 'upcoming') {
      if (upcomingMatches.isEmpty && upcomingTournaments.isEmpty) {
        return _buildEmptyStateCard(
          title: hasSearchFilter ? 'No Upcoming Fixtures for "$filterTitle"' : 'No Upcoming Fixtures',
          subtitle: hasSearchFilter
              ? 'No upcoming matches match your tournament filter.'
              : 'Create a tournament to automatically generate match schedules and fixtures.',
          actionLabel: hasSearchFilter ? 'Clear Filter' : '+ Create Tournament',
          onAction: () {
            if (hasSearchFilter) {
              setState(() {
                _tournamentSearchController.clear();
                _selectedTournamentId = 'all';
              });
            } else {
              showDialog(
                context: context,
                builder: (ctx) => CreateTournamentDialog(db: db),
              );
            }
          },
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (upcomingTournaments.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'UPCOMING TOURNAMENTS',
                style: TextStyle(
                  color: Color(0xFF0F172A),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            ...upcomingTournaments.map((ut) => _buildUpcomingTournamentCard(context, db, ut)),
            if (upcomingMatches.isNotEmpty) const SizedBox(height: 12),
          ],
          if (upcomingMatches.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'UPCOMING FIXTURES',
                style: TextStyle(
                  color: Color(0xFF0F172A),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            ...upcomingMatches.map((um) => _buildUpcomingFixtureCard(context, db, um)),
          ],
        ],
      );
    }

    if (selectedFilter == 'recent') {
      if (pastMatches.isEmpty) {
        return _buildEmptyStateCard(
          title: hasSearchFilter ? 'No Match Results for "$filterTitle"' : 'No Recent Matches',
          subtitle: hasSearchFilter
              ? 'No completed match results found for this tournament search.'
              : 'Matches that finish live scoring will display their official certified scorecards here.',
          actionLabel: hasSearchFilter ? 'Show All Results' : 'Go to Scorer',
          onAction: () {
            if (hasSearchFilter) {
              setState(() {
                _tournamentSearchController.clear();
                _selectedTournamentId = 'all';
              });
            } else {
              widget.onTabChange(1);
            }
          },
        );
      }
      return Column(
        children: pastMatches.map((pm) => _buildPastMatchCard(context, db, pm)).toList(),
      );
    }

    if (selectedFilter == 'auctions') {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xF5FFFFFF), Color(0xE8EAF2FF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white, width: 1.2),
          boxShadow: const [
            BoxShadow(color: Color(0x1017233C), blurRadius: 16, offset: Offset(0, 6)),
          ],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.45)),
              ),
              child: const Icon(Icons.gavel_rounded, size: 32, color: Color(0xFFB45309)),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
              ),
              child: const Text(
                'COMING SOON',
                style: TextStyle(
                  color: Color(0xFF92400E),
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.0,
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Live Player Auctions',
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Franchise bidding rooms, team purse tracking, and automated auctioneer controls are currently being finalized and will launch soon.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF64748B),
                fontSize: 12.5,
                height: 1.45,
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildEmptySearchResultsCard(BuildContext context, String query) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 20),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(color: Color(0x080F172A), blurRadius: 10, offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        children: [
          const Icon(Icons.search_off, size: 44, color: Color(0xFFD97706)),
          const SizedBox(height: 12),
          Text(
            query.isNotEmpty ? 'No matches found for "$query"' : 'No matches found for selected tournament',
            style: const TextStyle(color: Color(0xFF0F172A), fontSize: 15, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          const Text(
            'Try searching for another tournament name like "BPL" or "IPL", or select "All Tournaments".',
            style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () {
              setState(() {
                _tournamentSearchController.clear();
                _selectedTournamentId = 'all';
              });
            },
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Show All Tournaments & Matches'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF009270),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // CRICBUZZ LIVE SCORECARD WIDGET
  // =========================================================================
  Widget _buildCricbuzzLiveScorecard(
    BuildContext context,
    MockDatabase db,
    MatchModel match,
    Innings innings,
    Team teamA,
    Team teamB,
    Player? striker,
    Player? nonStriker,
    Player? bowler,
    BattingScorecard? strikerCard,
    BattingScorecard? nonStrikerCard,
    BowlingScorecard? bowlerCard,
  ) {
    final canScore = db.isScoringUnlockedForMatch(match.id);
    final tourn = db.getTournament(match.tournamentId);
    final recentDeliveries = db.deliveries
        .where((d) => d.matchId == match.id && d.inningsId == innings.id && !d.isUndone)
        .toList();
    final recent6 = recentDeliveries.reversed.take(6).toList().reversed.toList();

    final inn1 = db.inningsList
        .where((i) => i.matchId == match.id && i.inningsNumber == 1)
        .firstOrNull;
    final inn2 = db.inningsList
        .where((i) => i.matchId == match.id && i.inningsNumber == 2)
        .firstOrNull;

    Innings? inningsForTeam(String teamId) {
      if (inn2 != null && inn2.battingTeamId == teamId) return inn2;
      if (inn1 != null && inn1.battingTeamId == teamId) return inn1;
      return null;
    }

    final teamAInn = inningsForTeam(teamA.id);
    final teamBInn = inningsForTeam(teamB.id);

    final bool isSecondInnings = inn2 != null && inn1 != null;
    final String battingTeamName =
        innings.battingTeamId == teamA.id ? teamA.name : teamB.name;
    String statusLine;
    if (isSecondInnings) {
      final target = inn1.totalRuns + 1;
      final runsNeeded = (target - inn2.totalRuns).clamp(0, 9999);
      final totalBalls = match.overs * 6;
      final ballsRemaining = (totalBalls - inn2.legalBalls).clamp(0, totalBalls);
      statusLine = runsNeeded <= 0
          ? '$battingTeamName reached target ($target)'
          : '$battingTeamName need $runsNeeded runs in $ballsRemaining balls • Target $target';
    } else {
      statusLine =
          '$battingTeamName batting • CRR ${innings.runRate.toStringAsFixed(2)}';
    }

    Widget buildTeamColumn(Team t, Innings? tInn, bool isBattingNow) {
      final img = safeImageProvider(t.logoUrl);
      return Column(
        children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: isBattingNow
                    ? const Color(0xFF10B981)
                    : const Color(0xFFE2E8F0),
                width: isBattingNow ? 2 : 1.2,
              ),
            ),
            child: CircleAvatar(
              radius: 22,
              backgroundColor: t.primaryColor.withValues(alpha: 0.14),
              backgroundImage: img,
              child: img == null
                  ? Text(
                      t.shortName,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: t.primaryColor,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            t.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          if (tInn != null) ...[
            ScoreNumberTicker(
              text: '${tInn.totalRuns}/${tInn.wickets}',
              style: TextStyle(
                color: isBattingNow
                    ? const Color(0xFF059669)
                    : const Color(0xFF0F172A),
                fontSize: 20,
                fontWeight: FontWeight.w900,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              '(${tInn.oversStr})',
              style: const TextStyle(
                color: Color(0xFF64748B),
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ] else
            const Text(
              'Yet to bat',
              style: TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      );
    }

    return GlassCard(
      padding: EdgeInsets.zero,
      borderRadius: 22,
      borderColor: const Color(0x3310B981),
      glowColor: const Color(0xFF10B981),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Header: ★ LIVE pill + Format / Overs
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: const BoxDecoration(
              color: Color(0x88F4F7FC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              border: Border(bottom: BorderSide(color: Color(0x1418243A))),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.star_rounded,
                              color: Colors.white, size: 12),
                          SizedBox(width: 4),
                          Text(
                            'LIVE',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (tourn != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF13B98A).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          tourn.shortName.isNotEmpty
                              ? tourn.shortName.toUpperCase()
                              : tourn.name.toUpperCase(),
                          style: const TextStyle(
                              color: Color(0xFF0F766E),
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ],
                ),
                Flexible(
                  child: Text(
                    '${match.matchFormat ?? "${match.overs} Ov"} • ${innings.oversStr} Ov',
                    style: const TextStyle(
                      color: Color(0xFF475569),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 3-Column Team Matchup with Logos
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: buildTeamColumn(
                        teamA,
                        teamAInn,
                        innings.battingTeamId == teamA.id,
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      padding: const EdgeInsets.all(9),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF1F5F9),
                        shape: BoxShape.circle,
                      ),
                      child: const Text(
                        'VS',
                        style: TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Expanded(
                      child: buildTeamColumn(
                        teamB,
                        teamBInn,
                        innings.battingTeamId == teamB.id,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Mint-Emerald Status Pill (1st Inn: Runs/CRR | 2nd Inn: Target & Runs in Balls)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD1FAE5).withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.bolt_rounded,
                          size: 15, color: Color(0xFF059669)),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          statusLine,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFF065F46),
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),

                const Divider(color: Color(0x1418243A), height: 20),

                // CRICBUZZ RECENT BALLS STRIP
                Row(
                  children: [
                    const Text('Recent: ', style: TextStyle(color: Color(0xFF74829A), fontSize: 11.5, fontWeight: FontWeight.w700)),
                    const SizedBox(width: 6),
                    if (recent6.isEmpty)
                      const Text('First over in progress...', style: TextStyle(color: Color(0xFFA0AABD), fontSize: 11.5))
                    else
                      Expanded(
                        child: Wrap(
                          spacing: 5,
                          runSpacing: 4,
                          children: recent6.map((d) => _buildBallBadge(_getDeliveryLabel(d))).toList(),
                        ),
                      ),
                  ],
                ),

                const SizedBox(height: 12),

                // CRICBUZZ BATTERS & BOWLER GLASS PANEL
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0x88F4F7FC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0x1418243A)),
                  ),
                  child: Column(
                    children: [
                      // Table Header
                      Row(
                        children: const [
                          Expanded(flex: 4, child: Text('Batter', style: TextStyle(color: Color(0xFF74829A), fontSize: 10.5, fontWeight: FontWeight.w700))),
                          Expanded(flex: 1, child: Text('R', textAlign: TextAlign.right, style: TextStyle(color: Color(0xFF74829A), fontSize: 10.5, fontWeight: FontWeight.w700))),
                          Expanded(flex: 1, child: Text('B', textAlign: TextAlign.right, style: TextStyle(color: Color(0xFF74829A), fontSize: 10.5, fontWeight: FontWeight.w700))),
                          Expanded(flex: 1, child: Text('4s', textAlign: TextAlign.right, style: TextStyle(color: Color(0xFF74829A), fontSize: 10.5, fontWeight: FontWeight.w700))),
                          Expanded(flex: 1, child: Text('6s', textAlign: TextAlign.right, style: TextStyle(color: Color(0xFF74829A), fontSize: 10.5, fontWeight: FontWeight.w700))),
                          Expanded(flex: 2, child: Text('SR', textAlign: TextAlign.right, style: TextStyle(color: Color(0xFF74829A), fontSize: 10.5, fontWeight: FontWeight.w700))),
                        ],
                      ),
                      const Divider(color: Color(0x1418243A), height: 10),
                      // Striker
                      Row(
                        children: [
                          Expanded(
                            flex: 4,
                            child: Text(
                              '${striker?.fullName ?? "Striker"} *',
                              style: const TextStyle(color: Color(0xFF0F766E), fontSize: 12, fontWeight: FontWeight.w800),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Expanded(flex: 1, child: Text('${strikerCard?.runs ?? 0}', textAlign: TextAlign.right, style: const TextStyle(color: Color(0xFF18243A), fontSize: 12, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()]))),
                          Expanded(flex: 1, child: Text('${strikerCard?.balls ?? 0}', textAlign: TextAlign.right, style: const TextStyle(color: Color(0xFF74829A), fontSize: 12, fontFeatures: [FontFeature.tabularFigures()]))),
                          Expanded(flex: 1, child: Text('${strikerCard?.fours ?? 0}', textAlign: TextAlign.right, style: const TextStyle(color: Color(0xFF74829A), fontSize: 12, fontFeatures: [FontFeature.tabularFigures()]))),
                          Expanded(flex: 1, child: Text('${strikerCard?.sixes ?? 0}', textAlign: TextAlign.right, style: const TextStyle(color: Color(0xFF74829A), fontSize: 12, fontFeatures: [FontFeature.tabularFigures()]))),
                          Expanded(flex: 2, child: Text((strikerCard?.strikeRate ?? 0).toStringAsFixed(1), textAlign: TextAlign.right, style: const TextStyle(color: Color(0xFF74829A), fontSize: 12, fontFeatures: [FontFeature.tabularFigures()]))),
                        ],
                      ),
                      const SizedBox(height: 5),
                      // Non-Striker
                      Row(
                        children: [
                          Expanded(
                            flex: 4,
                            child: Text(
                              nonStriker?.fullName ?? "Non-Striker",
                              style: const TextStyle(color: Color(0xFF74829A), fontSize: 12, fontWeight: FontWeight.w600),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Expanded(flex: 1, child: Text('${nonStrikerCard?.runs ?? 0}', textAlign: TextAlign.right, style: const TextStyle(color: Color(0xFF18243A), fontSize: 12, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()]))),
                          Expanded(flex: 1, child: Text('${nonStrikerCard?.balls ?? 0}', textAlign: TextAlign.right, style: const TextStyle(color: Color(0xFF74829A), fontSize: 12, fontFeatures: [FontFeature.tabularFigures()]))),
                          Expanded(flex: 1, child: Text('${nonStrikerCard?.fours ?? 0}', textAlign: TextAlign.right, style: const TextStyle(color: Color(0xFF74829A), fontSize: 12, fontFeatures: [FontFeature.tabularFigures()]))),
                          Expanded(flex: 1, child: Text('${nonStrikerCard?.sixes ?? 0}', textAlign: TextAlign.right, style: const TextStyle(color: Color(0xFF74829A), fontSize: 12, fontFeatures: [FontFeature.tabularFigures()]))),
                          Expanded(flex: 2, child: Text((nonStrikerCard?.strikeRate ?? 0).toStringAsFixed(1), textAlign: TextAlign.right, style: const TextStyle(color: Color(0xFF74829A), fontSize: 12, fontFeatures: [FontFeature.tabularFigures()]))),
                        ],
                      ),

                      const Divider(color: Color(0x1418243A), height: 12),

                      // Bowler Row
                      Row(
                        children: [
                          Expanded(
                            flex: 4,
                            child: Text(
                              'Bowler: ${bowler?.fullName ?? "Active Bowler"}',
                              style: const TextStyle(color: Color(0xFF13B98A), fontSize: 11.5, fontWeight: FontWeight.w700),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Expanded(
                            flex: 6,
                            child: Text(
                              '${bowlerCard?.oversStr ?? "0.0"}-${bowlerCard?.maidens ?? 0}-${bowlerCard?.runsConceded ?? 0}-${bowlerCard?.wickets ?? 0} (Eco: ${(bowlerCard?.economy ?? 0).toStringAsFixed(2)})',
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                color: Color(0xFF74829A),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Scorer Console vs Scorecard Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: GlassButton(
                        isSecondary: true,
                        onPressed: () => _openFullScorecard(context, db, match),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        borderRadius: 12,
                        child: const Text('Full Scorecard', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GlassButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (ctx) => canScore
                                  ? ScorerScreen(initialMatchId: match.id)
                                  : MatchDetailScreen(matchId: match.id),
                            ),
                          );
                        },
                        icon: canScore ? Icons.sports_score : Icons.visibility,
                        color: canScore ? const Color(0xFF13B98A) : const Color(0xFF426BFA),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        borderRadius: 12,
                        child: Text(
                          canScore ? 'Scorer Pad' : 'Live Centre',
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800),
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

  // Circular Ball Badge helper
  Widget _buildBallBadge(String label) {
    Color bg = const Color(0xFF374151);
    Color fg = Colors.white;

    if (label == '4') {
      bg = const Color(0xFF2563EB); // boundary blue
    } else if (label == '6') {
      bg = const Color(0xFF7C3AED); // six purple
    } else if (label.contains('W') || label == 'OUT') {
      bg = const Color(0xFFDC2626); // wicket red
    } else if (label.contains('Wd') || label.contains('Nb')) {
      bg = const Color(0xFFD97706); // extra amber
    }

    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text(
        label,
        style: TextStyle(color: fg, fontSize: 9.5, fontWeight: FontWeight.bold),
      ),
    );
  }

  // =========================================================================
  // CRICBUZZ AUCTION SPOTLIGHT WIDGET
  // =========================================================================
  Widget _buildCricbuzzAuctionSpotlight(
    BuildContext context,
    MockDatabase db,
    Auction auction,
    AuctionLot? currentLot,
    Player? player,
    Team? highBidder,
    bool isHost,
    bool isOwner,
  ) {
    final isLive = auction.status == AuctionStatus.live;
    final activePrice = currentLot?.currentBid ?? currentLot?.startingPrice ?? currentLot?.basePrice ?? 500000;
    final formattedPrice = currencyFormat.format(activePrice);
    final totalLots = auction.totalLots;
    final registeredTeams = auction.joinedTeamIds.length;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1F2937),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isLive ? Colors.amber.shade700 : const Color(0xFF374151),
          width: isLive ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: const BoxDecoration(
              color: Color(0xFF111827),
              borderRadius: BorderRadius.vertical(top: Radius.circular(10)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.gavel,
                      size: 14,
                      color: isLive ? Colors.amberAccent : const Color(0xFF00F5A0),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      auction.title.toUpperCase(),
                      style: TextStyle(
                        color: isLive ? Colors.amberAccent : Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: isLive
                        ? Colors.amber.withValues(alpha: 0.2)
                        : const Color(0xFF00F5A0).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    isLive ? 'LIVE AUCTION' : 'UPCOMING AUCTION',
                    style: TextStyle(
                      color: isLive ? Colors.amberAccent : const Color(0xFF00F5A0),
                      fontSize: 8.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                if (isLive && player != null)
                  CircleAvatar(
                    radius: 26,
                    backgroundImage: safeImageProvider(
                      player.photoUrl.isNotEmpty
                          ? player.photoUrl
                          : 'https://images.unsplash.com/photo-1517841905240-472988babdf9?w=256',
                    ),
                  )
                else
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: const Color(0xFF111827),
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
                    ),
                    child: const Icon(Icons.gavel_rounded, color: Colors.amberAccent, size: 24),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isLive
                            ? (player?.fullName ?? 'Player Lot on Stage')
                            : 'Franchise Player Auction',
                        style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isLive
                            ? '${player?.roleString ?? "Player"} • Base: ${currencyFormat.format(currentLot?.basePrice ?? 500000)}'
                            : '$registeredTeams Teams • $totalLots Player Lots • Purse: ${currencyFormat.format(auction.maxPursePerTeam)}',
                        style: const TextStyle(color: Colors.white60, fontSize: 11),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isLive
                            ? (highBidder != null
                                ? 'High Bid: $formattedPrice (${highBidder.name})'
                                : 'Opening Price: $formattedPrice • No bids yet')
                            : 'Room PIN Protected • Floor ready to host',
                        style: TextStyle(
                          color: isLive ? Colors.amberAccent : const Color(0xFF00F5A0),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AuctionScreen()),
                    );
                  },
                  icon: Icon(
                    isHost ? Icons.gavel : (isOwner ? Icons.vpn_key : Icons.visibility),
                    size: 13,
                    color: Colors.black,
                  ),
                  label: Text(
                    isHost ? 'Host Floor' : (isOwner ? 'Bid' : (isLive ? 'Watch Live' : 'Open Arena')),
                    style: const TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amberAccent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }



  // =========================================================================
  // UPCOMING FIXTURE CARD
  // =========================================================================
  Widget _buildUpcomingFixtureCard(BuildContext context, MockDatabase db, MatchModel m) {
    final teamA = db.resolveTeamOrSource(m.teamAId, m.sourceA);
    final teamB = db.resolveTeamOrSource(m.teamBId, m.sourceB);
    final tourn = db.tournaments.where((t) => t.id == m.tournamentId).firstOrNull;
    final dateStr = DateFormat('EEE, d MMM y • h:mm a').format(m.dateTime);
    final imgA = safeImageProvider(teamA.logoUrl);
    final imgB = safeImageProvider(teamB.logoUrl);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(color: Color(0x080F172A), blurRadius: 10, offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    if (tourn != null) ...[
                      const Icon(Icons.emoji_events_outlined, size: 13, color: Color(0xFF047857)),
                      const SizedBox(width: 5),
                    ],
                    Expanded(
                      child: Text(
                        tourn != null ? '${tourn.name} • ${m.stage}' : m.stage,
                        style: const TextStyle(color: Color(0xFF334155), fontSize: 11.5, fontWeight: FontWeight.w700),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: const Text('SCHEDULED', style: TextStyle(color: Color(0xFF1D4ED8), fontSize: 8.5, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: const Color(0xFFECFDF5),
                backgroundImage: imgA,
                child: imgA == null
                    ? Text(
                        teamA.shortName.isNotEmpty ? teamA.shortName[0] : 'A',
                        style: const TextStyle(color: Color(0xFF047857), fontSize: 11, fontWeight: FontWeight.w800),
                      )
                    : null,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  teamA.name,
                  style: const TextStyle(color: Color(0xFF0F172A), fontSize: 14, fontWeight: FontWeight.w800),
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
                  style: const TextStyle(color: Color(0xFF0F172A), fontSize: 14, fontWeight: FontWeight.w800),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              CircleAvatar(
                radius: 14,
                backgroundColor: const Color(0xFFEFF6FF),
                backgroundImage: imgB,
                child: imgB == null
                    ? Text(
                        teamB.shortName.isNotEmpty ? teamB.shortName[0] : 'B',
                        style: const TextStyle(color: Color(0xFF1D4ED8), fontSize: 11, fontWeight: FontWeight.w800),
                      )
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.location_on_outlined, size: 12.5, color: Color(0xFF64748B)),
                  const SizedBox(width: 4),
                  Text(
                    tourn != null && tourn.location.isNotEmpty && tourn.location != m.venue
                        ? '${m.venue} (${tourn.location})'
                        : m.venue,
                    style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.sports_cricket_outlined, size: 12.5, color: Color(0xFF64748B)),
                  const SizedBox(width: 4),
                  Text('${m.overs} Overs Format', style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5, fontWeight: FontWeight.w600)),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.schedule, size: 12.5, color: Color(0xFF64748B)),
                  const SizedBox(width: 4),
                  Text(dateStr, style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (tourn != null) ...[
                TextButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (ctx) => TournamentHubScreen(
                          initialTournamentId: tourn.id,
                          publicBrowse: true,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.emoji_events_outlined, size: 14, color: Color(0xFF059669)),
                  label: const Text('Tournament', style: TextStyle(color: Color(0xFF059669), fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 6),
              ],
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (ctx) => MatchDetailScreen(matchId: m.id)),
                  );
                  },
                  icon: const Icon(Icons.visibility, size: 14, color: Color(0xFF009270)),
                  label: const Text('Match Centre', style: TextStyle(color: Color(0xFF009270), fontSize: 11.5, fontWeight: FontWeight.w700)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF009270)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // PAST MATCH RESULT CARD
  // =========================================================================
  Widget _buildPastMatchCard(BuildContext context, MockDatabase db, MatchModel pm) {
    final teamA = db.getTeam(pm.teamAId) ?? MockDatabase.emptyTeam;
    final teamB = db.getTeam(pm.teamBId) ?? MockDatabase.emptyTeam;
    final inn1 = db.inningsList.where((i) => i.matchId == pm.id && i.inningsNumber == 1).firstOrNull;
    final inn2 = db.inningsList.where((i) => i.matchId == pm.id && i.inningsNumber == 2).firstOrNull;
    final winner = db.getTeam(pm.winnerId);
    final tourn = db.getTournament(pm.tournamentId);

    final lastInn = inn2 ?? inn1;
    final pastDeliveries = lastInn != null
        ? db.deliveries.where((d) => d.matchId == pm.id && d.inningsId == lastInn.id && !d.isUndone).toList()
        : <Delivery>[];
    final closingBalls = pastDeliveries.reversed.take(6).toList().reversed.toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(color: Color(0x080F172A), blurRadius: 10, offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (tourn != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: const Color(0xFFA7F3D0), width: 0.8),
                      ),
                      child: Text(
                        tourn.shortName.isNotEmpty ? tourn.shortName.toUpperCase() : tourn.name.toUpperCase(),
                        style: const TextStyle(color: Color(0xFF065F46), fontSize: 9.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                  Text('${pm.stage} • RESULT', style: const TextStyle(color: Color(0xFF009270), fontSize: 11, fontWeight: FontWeight.w800)),
                ],
              ),
              Flexible(
                child: Text(
                  tourn != null ? '${tourn.name} • ${pm.venue}' : pm.venue,
                  style: const TextStyle(color: Color(0xFF64748B), fontSize: 11),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            winner != null ? '${winner.name} won by ${pm.winMargin ?? "runs"}' : 'Match Completed',
            style: const TextStyle(color: Color(0xFF065F46), fontSize: 13.5, fontWeight: FontWeight.w800),
          ),
          if ((pm.playerOfTheMatchName ?? '').isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.emoji_events, color: Color(0xFFD97706), size: 13),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      'Man of the Match: ${pm.playerOfTheMatchName}',
                      style: const TextStyle(
                        color: Color(0xFF92400E),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(teamA.name, style: const TextStyle(color: Color(0xFF0F172A), fontSize: 12, fontWeight: FontWeight.w600)),
                    Text('${inn1?.totalRuns ?? 0}/${inn1?.wickets ?? 0} (${inn1?.oversStr ?? "0.0"} ov)', style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.w800, fontSize: 12)),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(teamB.name, style: const TextStyle(color: Color(0xFF475569), fontSize: 12, fontWeight: FontWeight.w600)),
                    Text('${inn2?.totalRuns ?? 0}/${inn2?.wickets ?? 0} (${inn2?.oversStr ?? "0.0"} ov)', style: const TextStyle(color: Color(0xFF475569), fontWeight: FontWeight.w800, fontSize: 12)),
                  ],
                ),
              ],
            ),
          ),
          if (closingBalls.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Text('Recent Balls: ', style: TextStyle(color: Colors.white54, fontSize: 10.5, fontWeight: FontWeight.bold)),
                const SizedBox(width: 4),
                Wrap(
                  spacing: 4,
                  children: closingBalls.map((d) => _buildBallBadge(_getDeliveryLabel(d))).toList(),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _openFullScorecard(context, db, pm),
              icon: const Icon(Icons.table_chart, size: 14, color: Color(0xFF009270)),
              label: const Text('View Full Scorecard →', style: TextStyle(color: Color(0xFF009270), fontSize: 11.5, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // EMPTY STATE HELPER
  // =========================================================================
  Widget _buildEmptyStateCard({
    required String title,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: const Color(0xFF1F2937),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF374151)),
      ),
      child: Column(
        children: [
          const Icon(Icons.sports_cricket, size: 36, color: Color(0xFF009270)),
          const SizedBox(height: 8),
          Text(title, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(color: Colors.white60, fontSize: 11.5), textAlign: TextAlign.center),
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: onAction,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF009270),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(actionLabel, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  static final Map<String, Uint8List> _base64ImageCache = {};

  Uint8List? _decodeCachedBase64(String dataUrl) {
    final cached = _base64ImageCache[dataUrl];
    if (cached != null) return cached;
    try {
      final bytes = base64Decode(dataUrl.split(',').last);
      if (_base64ImageCache.length > 120) {
        _base64ImageCache.clear();
      }
      _base64ImageCache[dataUrl] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  Widget _buildUpcomingTournamentCard(BuildContext context, MockDatabase db, Tournament tourn) {
    final registeredTeams = db.teams.where((t) => t.tournamentId == tourn.id).toList();
    final fixturesCount = db.matches.where((m) => m.tournamentId == tourn.id).length;
    final logo = tourn.logoUrl.trim();

    Widget logoWidget() {
      Widget fallback() => Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1D4ED8)]),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                tourn.shortName.isNotEmpty ? tourn.shortName : 'T',
                style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900),
              ),
            ),
          );
      if (logo.startsWith('data:image')) {
        final bytes = _decodeCachedBase64(logo);
        if (bytes != null) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              bytes,
              width: 48,
              height: 48,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                if (wasSynchronouslyLoaded || frame != null) return child;
                return fallback();
              },
              errorBuilder: (_, __, ___) => fallback(),
            ),
          );
        }
        return fallback();
      }
      if (logo.isNotEmpty) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.network(
            logo,
            width: 48,
            height: 48,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded || frame != null) return child;
              return fallback();
            },
            errorBuilder: (_, __, ___) => fallback(),
          ),
        );
      }
      return fallback();
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFBFDBFE)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1D4ED8).withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              logoWidget(),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            tourn.name,
                            style: const TextStyle(color: Color(0xFF0F172A), fontSize: 15, fontWeight: FontWeight.w900),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDBEAFE),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'UPCOMING',
                            style: TextStyle(color: Color(0xFF1D4ED8), fontSize: 10, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${tourn.location} • ${tourn.overs} Overs • ${tourn.startDate} to ${tourn.endDate}',
                      style: const TextStyle(color: Color(0xFF475569), fontSize: 11.5, fontWeight: FontWeight.w600),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (tourn.description.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              tourn.description.trim(),
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${registeredTeams.length}/${tourn.totalTeams} Teams • $fixturesCount Fixtures',
                  style: const TextStyle(color: Color(0xFF334155), fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
              const Spacer(),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TournamentHubScreen(initialTournamentId: tourn.id),
                    ),
                  );
                },
                icon: const Icon(Icons.emoji_events_outlined, size: 14),
                label: const Text('View Details & Squads', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1D4ED8),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _getDeliveryLabel(Delivery d) {
    if (d.isWicket) return 'W';
    if (d.extrasType == ExtrasType.wide) return '${d.totalRuns}Wd';
    if (d.extrasType == ExtrasType.noBall) {
      return d.runsBatter > 0 ? 'Nb+${d.runsBatter}' : '${d.totalRuns}Nb';
    }
    if (d.extrasType == ExtrasType.bye) return '${d.totalRuns}B';
    if (d.extrasType == ExtrasType.legBye) return '${d.totalRuns}Lb';
    return '${d.runsBatter}';
  }
}

enum _HeaderIconKind { sync, bolt, audit }

class _HeaderVectorIcon extends StatelessWidget {
  final _HeaderIconKind kind;
  final Color color;
  final double size;

  const _HeaderVectorIcon({
    required this.kind,
    required this.color,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _HeaderIconPainter(kind: kind, color: color),
      ),
    );
  }
}

class _HeaderIconPainter extends CustomPainter {
  final _HeaderIconKind kind;
  final Color color;

  const _HeaderIconPainter({required this.kind, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    switch (kind) {
      case _HeaderIconKind.sync:
        final stroke = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.1
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        // Cloud outline with sync arc
        final rect = Rect.fromLTWH(w * 0.14, h * 0.22, w * 0.72, h * 0.56);
        canvas.drawArc(rect, -2.7, 2.3, false, stroke);
        canvas.drawArc(rect, 0.44, 2.3, false, stroke);
        // Top-right arrowhead
        final p1 = Path()
          ..moveTo(w * 0.68, h * 0.16)
          ..lineTo(w * 0.84, h * 0.30)
          ..lineTo(w * 0.66, h * 0.36);
        canvas.drawPath(p1, stroke);
        // Bottom-left arrowhead
        final p2 = Path()
          ..moveTo(w * 0.32, h * 0.84)
          ..lineTo(w * 0.16, h * 0.70)
          ..lineTo(w * 0.34, h * 0.64);
        canvas.drawPath(p2, stroke);
        break;

      case _HeaderIconKind.bolt:
        final fill = Paint()
          ..color = color
          ..style = PaintingStyle.fill;
        final bolt = Path()
          ..moveTo(w * 0.56, h * 0.08)
          ..lineTo(w * 0.22, h * 0.54)
          ..lineTo(w * 0.48, h * 0.54)
          ..lineTo(w * 0.40, h * 0.92)
          ..lineTo(w * 0.78, h * 0.44)
          ..lineTo(w * 0.52, h * 0.44)
          ..close();
        canvas.drawPath(bolt, fill);
        break;

      case _HeaderIconKind.audit:
        final stroke = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.095
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        final doc = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.20, h * 0.12, w * 0.60, h * 0.76),
          Radius.circular(w * 0.12),
        );
        canvas.drawRRect(doc, stroke);
        canvas.drawLine(Offset(w * 0.34, h * 0.35), Offset(w * 0.66, h * 0.35), stroke);
        canvas.drawLine(Offset(w * 0.34, h * 0.52), Offset(w * 0.66, h * 0.52), stroke);
        canvas.drawLine(Offset(w * 0.34, h * 0.69), Offset(w * 0.54, h * 0.69), stroke);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _HeaderIconPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.color != color;
}

