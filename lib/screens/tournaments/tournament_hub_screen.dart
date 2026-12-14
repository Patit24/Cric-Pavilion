import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../services/firestore_database_service.dart';
import '../../services/google_auth_service.dart';
import '../../services/mock_database.dart';
import '../../services/qualification_engine.dart';
import '../../theme/neo_glass_theme.dart';
import '../../utils/photo_picker_helper.dart';
import '../../utils/image_provider_helper.dart';
import '../../widgets/role_switcher_chip.dart';
import '../../widgets/app_animations.dart';
import '../../widgets/road_to_final_bracket.dart';
import '../../widgets/match_progression_builder.dart';
import '../../widgets/tournament_player_profile_sheet.dart';
import '../scorer/scorer_screen.dart';
import '../scorer/fill_team_squad_dialog.dart';
import '../scorer/tournament_playing_xi_sheet.dart';
import '../matches/match_detail_screen.dart';
import 'create_tournament_dialog.dart';
import 'create_tournament_match_sheet.dart';

class TournamentHubScreen extends StatefulWidget {
  final String? initialTournamentId;
  final bool publicBrowse;

  const TournamentHubScreen({
    super.key,
    this.initialTournamentId,
    this.publicBrowse = false,
  });

  @override
  State<TournamentHubScreen> createState() => _TournamentHubScreenState();
}

class _TournamentHubScreenState extends State<TournamentHubScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String? _selectedTournamentId;

  // Match sub-filter: 'all', 'live', 'upcoming', 'past'
  String _matchFilter = 'all';
  String _groupFilter = 'all';
  String _dateFilter = 'all';

  // Leaderboard category: 'runs', 'wickets', 'catches', 'boundaries', 'mvp'
  String _leaderboardFilter = 'runs';

  final currencyFormat = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
  final dateFormat = DateFormat('EEE, dd MMM yyyy • hh:mm a');

  @override
  void initState() {
    super.initState();
    _selectedTournamentId = widget.initialTournamentId;
    _tabController = TabController(length: 6, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final db = context.read<MockDatabase>();
      final id = _selectedTournamentId ?? db.tournaments.firstOrNull?.id;
      if (id != null && id.isNotEmpty) {
        db.resolveGroupFixtureReferences(id);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = context.watch<MockDatabase>();

    // In Tournament Hub tab, only show tournaments created by the logged-in user.
    // When opened via Home Page (publicBrowse: true), show the selected tournament.
    final tournaments = widget.publicBrowse && widget.initialTournamentId != null
        ? db.tournaments.where((t) => t.id == widget.initialTournamentId).toList()
        : (db.isAuthenticated
            ? db.tournaments.where((t) => db.isTournamentCreator(t.id)).toList()
            : <Tournament>[]);

    if (tournaments.isEmpty) {
      return Scaffold(
        backgroundColor: NeoGlassTheme.bgCanvas,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          shape: const Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
          title: const Text('My Tournament Hub', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: GlassTokens.inkPrimary)),
          actions: const [
            RoleSwitcherChip(compact: true),
            SizedBox(width: 8),
          ],
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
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
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF12B98A).withValues(alpha: 0.14),
                    ),
                    child: const Icon(Icons.emoji_events_rounded, size: 30, color: Color(0xFF059669)),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    db.isAuthenticated
                        ? 'No Tournaments Created by You'
                        : 'Sign In to Manage Your Tournaments',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF0F172A), fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    db.isAuthenticated
                        ? 'Create your own tournament to add teams, schedule fixtures, and manage scoring. Browse other tournaments on the Home tab.'
                        : 'Log in to create and manage your own tournaments. You can browse all Ongoing, Upcoming, and Completed tournaments on the Home tab.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF64748B), fontSize: 12.5, height: 1.4),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (ctx) => CreateTournamentDialog(db: db),
                      );
                    },
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text('Organize Tournament Now', style: TextStyle(fontWeight: FontWeight.bold)),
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
        ),
      );
    }

    final activeTourn = tournaments.where((t) => t.id == _selectedTournamentId).firstOrNull ??
        tournaments.first;

    final isCreator = db.isTournamentCreator(activeTourn.id);
    final isUnlocked = db.authenticatedTournamentIds.contains(activeTourn.id);
    final canScore = isCreator || isUnlocked;

    return Scaffold(
      backgroundColor: NeoGlassTheme.bgCanvas,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        shape: const Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              activeTourn.name,
              style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.w800, fontSize: 17),
              overflow: TextOverflow.ellipsis,
            ),
            Row(
              children: [
                const Icon(Icons.location_on_outlined, size: 11.5, color: Color(0xFF64748B)),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    '${activeTourn.location} • ${activeTourn.overs} Overs',
                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          const RoleSwitcherChip(compact: true),
          const SizedBox(width: 8),
          if (canScore) ...[
            Tooltip(
              message: 'Edit Format & Tournament',
              child: InkWell(
                onTap: () => _showEditTournamentDialog(context, db, activeTourn),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: const Icon(Icons.tune_rounded, color: Color(0xFFD97706), size: 18),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Tooltip(
            message: 'Organize New Tournament',
            child: InkWell(
              onTap: () {
                showDialog(
                  context: context,
                  builder: (ctx) => CreateTournamentDialog(db: db),
                );
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF009270), Color(0xFF059669)],
                  ),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF009270).withValues(alpha: 0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(Icons.add_rounded, color: Colors.white, size: 20),
              ),
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1160),
          child: NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) {
              return [
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Horizontal Tournament Switcher
                      if (!widget.publicBrowse)
                        _buildTournamentSwitcher(db, activeTourn, tournaments),

                      // 2. Tournament Branding Banner & Stats Card
                      _buildTournamentBanner(context, db, activeTourn, isCreator, isUnlocked, canScore),

                      // 3. Modern Segmented Sub-Tabs Bar
                      Container(
                        margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                              blurRadius: 12,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: TabBar(
                          controller: _tabController,
                          isScrollable: true,
                          tabAlignment: TabAlignment.start,
                          indicator: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF12B98A), Color(0xFF059669)],
                            ),
                            borderRadius: BorderRadius.circular(11),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF12B98A).withValues(alpha: 0.28),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          indicatorSize: TabBarIndicatorSize.tab,
                          dividerColor: Colors.transparent,
                          labelColor: Colors.white,
                          unselectedLabelColor: const Color(0xFF475569),
                          labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                          unselectedLabelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          tabs: const [
                            Tab(height: 38, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.sports_cricket, size: 15), SizedBox(width: 6), Text('Matches')])),
                            Tab(height: 38, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.view_module_outlined, size: 15), SizedBox(width: 6), Text('Groups')])),
                            Tab(height: 38, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.table_chart, size: 15), SizedBox(width: 6), Text('Points Table')])),
                            Tab(height: 38, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.account_tree_outlined, size: 15), SizedBox(width: 6), Text('Road to Final')])),
                            Tab(height: 38, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.leaderboard, size: 15), SizedBox(width: 6), Text('Leaderboard')])),
                            Tab(height: 38, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.groups, size: 15), SizedBox(width: 6), Text('Teams')])),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ];
            },
            body: TabBarView(
              controller: _tabController,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                // TAB 1: Matches (Live, Upcoming, Past)
                _buildMatchesTab(context, db, activeTourn, canScore),

                // TAB 2: Groups & Organizer Control Panel
                _buildGroupsTab(context, db, activeTourn, canScore),

                // TAB 3: Points Table (Group-wise or Overall ICC NRR)
                _buildPointsTableTab(context, db, activeTourn),

                // TAB 4: Road to Final Knockout Bracket
                RoadToFinalBracket(
                  db: db,
                  tournament: activeTourn,
                  isHost: canScore,
                ),

                // TAB 5: Leaderboard (Runs, Wickets, Catches, 4s & 6s, MVP)
                _buildLeaderboardTab(context, db, activeTourn),

                // TAB 6: Teams & Squads
                _buildTeamsTab(context, db, activeTourn),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: canScore
          ? Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).size.width >= 900 ? 0 : 72,
              ),
              child: FloatingActionButton.extended(
                backgroundColor: const Color(0xFF12B98A),
                foregroundColor: Colors.white,
                elevation: 4,
                icon: const Icon(Icons.add_rounded, size: 19),
                label: const Text('Create Match', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                onPressed: () => CreateTournamentMatchSheet.show(context, db, activeTourn),
              ),
            )
          : null,
    );
  }

  // =========================================================================
  // 1. TOURNAMENT SWITCHER
  // =========================================================================
  Widget _buildTournamentLogoContent(Tournament tourn) {
    Widget fallback() => Center(
          child: Text(
            tourn.shortName.length > 3 ? tourn.shortName.substring(0, 3) : tourn.shortName,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14),
          ),
        );

    final logo = tourn.logoUrl.trim();
    if (logo.startsWith('data:image')) {
      final bytes = _decodeCachedBase64(logo);
      if (bytes != null) {
        return Image.memory(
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
        );
      }
      return fallback();
    }
    if (logo.isNotEmpty) {
      return Image.network(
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
      );
    }
    return fallback();
  }

  Widget _buildTournamentSwitcher(MockDatabase db, Tournament activeTourn, List<Tournament> tournaments) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            ...tournaments.map((t) {
              final isSelected = t.id == activeTourn.id;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  selected: isSelected,
                  label: Text('${t.shortName} (${t.overs} Ov)'),
                  selectedColor: const Color(0xFF009270),
                  backgroundColor: GlassTokens.bgIcyWhite,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : GlassTokens.inkSecondary,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                  onSelected: (val) {
                    if (val) setState(() => _selectedTournamentId = t.id);
                  },
                ),
              );
            }),
            ActionChip(
              avatar: const Icon(Icons.add_rounded, size: 15, color: Color(0xFF047857)),
              label: const Text(
                'New Tournament',
                style: TextStyle(fontSize: 11.5, color: Color(0xFF047857), fontWeight: FontWeight.w800),
              ),
              backgroundColor: const Color(0xFFECFDF5),
              side: BorderSide(color: const Color(0xFF10B981).withValues(alpha: 0.5)),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (ctx) => CreateTournamentDialog(db: db),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================================
  // 2. TOURNAMENT BRANDING BANNER
  // =========================================================================
  Widget _buildTournamentBanner(
    BuildContext context,
    MockDatabase db,
    Tournament activeTourn,
    bool isCreator,
    bool isUnlocked,
    bool canScore,
  ) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(color: Color(0x0A0F172A), blurRadius: 14, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Banner Image & Title Area
          Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(17)),
                child: Image.network(
                  activeTourn.bannerUrl,
                  height: 124,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 124,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFF0F172A), Color(0xFF065F46)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: const Center(child: Icon(Icons.emoji_events, size: 40, color: Color(0xFF34D399))),
                  ),
                ),
              ),
              Container(
                height: 124,
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(17)),
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF0F172A).withValues(alpha: 0.72),
                      const Color(0xFF064E3B).withValues(alpha: 0.58),
                      const Color(0xFF0F172A).withValues(alpha: 0.90),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
              Positioned(
                left: 16,
                bottom: 14,
                right: 16,
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF009270), Color(0xFF10B981)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 1.6),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: _buildTournamentLogoContent(activeTourn),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            activeTourn.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.3,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${activeTourn.location} • ${activeTourn.overs} Overs • ${activeTourn.totalTeams} Teams',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: activeTourn.status.toLowerCase() == 'upcoming'
                                      ? const Color(0xFF2563EB)
                                      : const Color(0xFF059669),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  activeTourn.status.toUpperCase(),
                                  style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  '${activeTourn.startDate} to ${activeTourn.endDate}',
                                  style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 10.5, fontWeight: FontWeight.w500),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          if (activeTourn.description.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              activeTourn.description.trim(),
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.78), fontSize: 10.5),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.82),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF34D399).withValues(alpha: 0.6)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.vpn_key_rounded, size: 11, color: Color(0xFF34D399)),
                      const SizedBox(width: 5),
                      Text(
                        'Room: ${activeTourn.roomId.isNotEmpty ? activeTourn.roomId : "TOURN-${activeTourn.shortName}"}',
                        style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Control Strip & Organizer Permission Status
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: canScore ? const Color(0xFFECFDF5) : GlassTokens.bgIcyWhite,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: canScore ? const Color(0xFF12B98A).withValues(alpha: 0.45) : GlassTokens.glassHairline,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            canScore ? Icons.verified_user_rounded : Icons.visibility_rounded,
                            size: 13,
                            color: canScore ? const Color(0xFF047857) : GlassTokens.inkSecondary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isCreator
                                ? 'Organized by You'
                                : canScore
                                    ? 'Scorer Access'
                                    : 'Public View',
                            style: TextStyle(
                              color: canScore ? const Color(0xFF047857) : GlassTokens.inkSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!canScore)
                      ElevatedButton.icon(
                        onPressed: () => _showUnlockDialog(context, db, activeTourn),
                        icon: const Icon(Icons.vpn_key_rounded, size: 13),
                        label: const Text('Unlock Scorer Mode', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFEF3C7),
                          foregroundColor: const Color(0xFF92400E),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      )
                    else ...[
                      OutlinedButton.icon(
                        onPressed: () => _showEditTournamentDialog(context, db, activeTourn),
                        icon: const Icon(Icons.tune_rounded, size: 13, color: Color(0xFFB45309)),
                        label: const Text('Edit Format', style: TextStyle(color: Color(0xFFB45309), fontSize: 11, fontWeight: FontWeight.w700)),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: const Color(0xFFFFFBEB),
                          side: const BorderSide(color: Color(0xFFFDE68A)),
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _showScheduleMatchDialog(context, db, activeTourn),
                        icon: const Icon(Icons.calendar_today_rounded, size: 12, color: Color(0xFF047857)),
                        label: const Text('+ Match', style: TextStyle(color: Color(0xFF047857), fontSize: 11, fontWeight: FontWeight.w700)),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: const Color(0xFFECFDF5),
                          side: const BorderSide(color: Color(0xFFA7F3D0)),
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _showAddTeamDialog(context, db, activeTourn),
                        icon: const Icon(Icons.group_add_rounded, size: 13, color: Color(0xFF334155)),
                        label: const Text('+ Team', style: TextStyle(color: Color(0xFF334155), fontSize: 11, fontWeight: FontWeight.w700)),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: const Color(0xFFF8FAFC),
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                      if (isCreator)
                        db.canCreatorDeleteTournament(activeTourn.id)
                            ? OutlinedButton.icon(
                                onPressed: () => _confirmDeleteTournamentByCreator(context, db, activeTourn),
                                icon: const Icon(Icons.delete_outline_rounded, size: 13, color: Color(0xFFDC2626)),
                                label: const Text('Delete', style: TextStyle(color: Color(0xFFDC2626), fontSize: 11, fontWeight: FontWeight.w700)),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: const Color(0xFFFEF2F2),
                                  side: const BorderSide(color: Color(0xFFFECACA)),
                                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              )
                            : Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.lock_outline_rounded, size: 12, color: Color(0xFF64748B)),
                                    SizedBox(width: 4),
                                    Text(
                                      'Match Started',
                                      style: TextStyle(color: Color(0xFF64748B), fontSize: 10.5, fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // TAB 1: MATCHES (Live, Upcoming, Past)
  // =========================================================================
  Widget _buildMatchesSummaryStrip(
    BuildContext context,
    MockDatabase db,
    Tournament tourn,
    List<MatchModel> allTournMatches,
    bool canScore,
  ) {
    final total = allTournMatches.length;
    final liveCount = allTournMatches.where((m) => m.status == MatchStatus.live).length;
    final upcomingCount = allTournMatches
        .where((m) => m.status == MatchStatus.scheduled || m.status == MatchStatus.toss)
        .length;
    final completedCount = allTournMatches.where((m) => m.status == MatchStatus.completed).length;
    final tournTeamIds = db.teams.where((t) => t.tournamentId == tourn.id).map((t) => t.id).toSet();
    final playerCount = db.players.where((p) => tournTeamIds.contains(p.teamId)).length;

    Widget statChip(String label, String val, Color color) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.22)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(val, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: color)),
              const SizedBox(width: 4),
              Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
            ],
          ),
        );

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    statChip('Matches', '$total', const Color(0xFF0F172A)),
                    statChip('Live', '$liveCount', const Color(0xFFEF4444)),
                    statChip('Upcoming', '$upcomingCount', const Color(0xFF2563EB)),
                    statChip('Completed', '$completedCount', const Color(0xFF16A34A)),
                    statChip('Teams', '${tournTeamIds.length}', const Color(0xFF7C3AED)),
                    statChip('Players', '$playerCount', const Color(0xFFD97706)),
                  ],
                ),
              ),
              if (canScore) ...[
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: () => CreateTournamentMatchSheet.show(context, db, tourn),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('+ Create Match', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF12B98A),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMatchesTab(BuildContext context, MockDatabase db, Tournament tourn, bool canScore) {
    final cfg = tourn.structureConfig;
    final allTournMatches = db.matches.where((m) {
      if (m.tournamentId != tourn.id) return false;
      if (m.status == MatchStatus.scheduled &&
          m.sourceA.isEmpty &&
          m.sourceB.isEmpty &&
          (db.getTeam(m.teamAId) == null || db.getTeam(m.teamBId) == null)) {
        return false;
      }
      return db.isMatchVisibleToPublic(m);
    }).toList();

    if (cfg != null && !cfg.fixturesPublished && !canScore) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: GlassCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.schedule_outlined, size: 40, color: NeoGlassTheme.neonEmerald),
                SizedBox(height: 10),
                Text('Fixtures Coming Soon', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: GlassTokens.inkPrimary)),
                SizedBox(height: 6),
                Text(
                  'The tournament organizer is finalizing the schedule. Check back once fixtures are published.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: GlassTokens.inkSecondary),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final availableDates = allTournMatches
        .map((m) => DateFormat('yyyy-MM-dd').format(m.dateTime))
        .toSet()
        .toList()
      ..sort();

    bool isKnockoutMatch(MatchModel m) {
      if (m.bracketSlotId.isNotEmpty && !m.bracketSlotId.contains('::')) {
        return true;
      }
      if (m.groupId.isEmpty &&
          (m.sourceA.isNotEmpty ||
              m.sourceB.isNotEmpty ||
              RegExp(
                r'final|semi|quarter|knockout|eliminator|qualifier|3rd\s*place',
                caseSensitive: false,
              ).hasMatch(m.stage))) {
        return true;
      }
      return false;
    }

    final filtered = allTournMatches.where((m) {
      if (_matchFilter == 'live' && m.status != MatchStatus.live) return false;
      if (_matchFilter == 'upcoming' &&
          m.status != MatchStatus.scheduled &&
          m.status != MatchStatus.toss) {
        return false;
      }
      if (_matchFilter == 'past' && m.status != MatchStatus.completed) return false;
      if (_groupFilter == 'knockout' && !isKnockoutMatch(m)) return false;
      if (_groupFilter != 'all' &&
          _groupFilter != 'knockout' &&
          m.groupId != _groupFilter) {
        return false;
      }
      if (_dateFilter != 'all' &&
          DateFormat('yyyy-MM-dd').format(m.dateTime) != _dateFilter) {
        return false;
      }
      return true;
    }).toList();

    // Pending Road-to-Final knockout slots that don't yet have a scheduled MatchModel
    // still appear in the Knockouts stage with qualifying teams or "Winner of ..." placeholders.
    final pendingKnockoutSlots = <TournamentBracketSlot>[];
    if (_groupFilter == 'knockout' &&
        (_matchFilter == 'all' || _matchFilter == 'upcoming') &&
        _dateFilter == 'all' &&
        cfg != null) {
      final scheduledSlotIds = allTournMatches
          .where((m) => m.bracketSlotId.isNotEmpty)
          .map((m) => m.bracketSlotId)
          .toSet();
      final scheduledMatchIds = allTournMatches.map((m) => m.id).toSet();
      for (final slot in cfg.bracketSlots) {
        if (slot.isBye) continue;
        final hasMatch = scheduledSlotIds.contains(slot.id) ||
            (slot.matchId != null && scheduledMatchIds.contains(slot.matchId));
        if (!hasMatch) {
          pendingKnockoutSlots.add(slot);
        }
      }
    }

    return Column(
      children: [
        if (cfg != null && !cfg.fixturesPublished && canScore)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                const Icon(Icons.visibility_off_outlined, size: 16, color: Color(0xFFB45309)),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Draft Mode: Fixtures are hidden from public viewers until you publish.',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF92400E)),
                  ),
                ),
                TextButton(
                  onPressed: () => db.publishTournamentFixtures(tourn.id, true),
                  child: const Text('Publish Now', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        // Tournament Matches Overview Summary Strip + "+ Create Match"
        _buildMatchesSummaryStrip(context, db, tourn, allTournMatches, canScore),
        // Unified Segmented Control for Match Status
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildFilterPill('All (${allTournMatches.length})', 'all'),
                  const SizedBox(width: 4),
                  _buildFilterPill('Live (${allTournMatches.where((m) => m.status == MatchStatus.live).length})', 'live'),
                  const SizedBox(width: 4),
                  _buildFilterPill('Upcoming (${allTournMatches.where((m) => m.status == MatchStatus.scheduled || m.status == MatchStatus.toss).length})', 'upcoming'),
                  const SizedBox(width: 4),
                  _buildFilterPill('Past (${allTournMatches.where((m) => m.status == MatchStatus.completed).length})', 'past'),
                ],
              ),
            ),
          ),
        ),
        if ((cfg != null && cfg.groups.isNotEmpty) || availableDates.length > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (cfg != null && cfg.groups.isNotEmpty) ...[
                    _buildSecondaryChip(
                      label: 'All Stages',
                      selected: _groupFilter == 'all',
                      onTap: () => setState(() => _groupFilter = 'all'),
                    ),
                    ...cfg.groups.map((g) => _buildSecondaryChip(
                          label: g.name,
                          selected: _groupFilter == g.id,
                          onTap: () => setState(() => _groupFilter = g.id),
                        )),
                    _buildSecondaryChip(
                      label: 'Knockouts',
                      selected: _groupFilter == 'knockout',
                      onTap: () => setState(() => _groupFilter = 'knockout'),
                    ),
                  ],
                  if (availableDates.length > 1) ...[
                    const SizedBox(width: 8),
                    DropdownButton<String>(
                      value: availableDates.contains(_dateFilter) ? _dateFilter : 'all',
                      isDense: true,
                      underline: const SizedBox(),
                      style: const TextStyle(fontSize: 11, color: GlassTokens.inkPrimary, fontWeight: FontWeight.w600),
                      items: [
                        const DropdownMenuItem(value: 'all', child: Text('All Dates')),
                        ...availableDates.map((d) => DropdownMenuItem(value: d, child: Text(d))),
                      ],
                      onChanged: (v) => setState(() => _dateFilter = v ?? 'all'),
                    ),
                  ],
                ],
              ),
            ),
          ),

        // Responsive 2-column grid on desktop, 1-column list on mobile
        Expanded(
          child: filtered.isEmpty && pendingKnockoutSlots.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 420),
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF0F172A).withValues(alpha: 0.05),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 62,
                            height: 62,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [
                                  const Color(0xFF12B98A).withValues(alpha: 0.18),
                                  const Color(0xFF059669).withValues(alpha: 0.08),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              border: Border.all(color: const Color(0xFF12B98A).withValues(alpha: 0.35)),
                            ),
                            child: const Icon(Icons.sports_cricket_rounded, size: 30, color: Color(0xFF059669)),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            _matchFilter == 'live'
                                ? 'No Live Matches Right Now'
                                : _matchFilter == 'past'
                                    ? 'No Completed Matches Yet'
                                    : 'Ready to Start ${tourn.shortName}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFF0F172A),
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Add your tournament teams & captains first, then schedule your fixtures.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Color(0xFF64748B), fontSize: 12.5, height: 1.4),
                          ),
                          if (canScore) ...[
                            const SizedBox(height: 18),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              alignment: WrapAlignment.center,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () => _showAddTeamDialog(context, db, tourn),
                                  icon: const Icon(Icons.group_add_rounded, size: 16),
                                  label: const Text('Add Team', style: TextStyle(fontWeight: FontWeight.w800)),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFF0F172A),
                                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                ),
                                ElevatedButton.icon(
                                  onPressed: () => CreateTournamentMatchSheet.show(context, db, tourn),
                                  icon: const Icon(Icons.add_rounded, size: 17),
                                  label: const Text('+ Create Match', style: TextStyle(fontWeight: FontWeight.w800)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF12B98A),
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final isTwoCol = constraints.maxWidth >= 740;
                    final cards = <Widget>[
                      ...filtered.map((m) => _buildMatchCard(context, db, m, canScore)),
                      ...pendingKnockoutSlots.map(
                        (s) => _buildKnockoutSlotCard(context, db, tourn, s, canScore),
                      ),
                    ];
                    if (!isTwoCol) {
                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                        itemCount: cards.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (ctx, index) => cards[index],
                      );
                    }
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                      child: Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: cards.map((card) {
                          return SizedBox(
                            width: (constraints.maxWidth - 32 - 14) / 2,
                            child: card,
                          );
                        }).toList(),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildKnockoutSlotCard(
    BuildContext context,
    MockDatabase db,
    Tournament tourn,
    TournamentBracketSlot slot,
    bool canScore,
  ) {
    final teamA = (slot.teamAId != null && slot.teamAId!.isNotEmpty)
        ? db.getTeam(slot.teamAId!)
        : null;
    final teamB = (slot.teamBId != null && slot.teamBId!.isNotEmpty)
        ? db.getTeam(slot.teamBId!)
        : null;
    final labelA = teamA?.name ??
        db.formatMatchSourceLabel(
          (slot.sourceA != null && slot.sourceA!.trim().isNotEmpty)
              ? slot.sourceA!
              : 'TBD',
        );
    final labelB = teamB?.name ??
        db.formatMatchSourceLabel(
          (slot.sourceB != null && slot.sourceB!.trim().isNotEmpty)
              ? slot.sourceB!
              : 'TBD',
        );
    final bothReady = teamA != null && teamB != null;

    Widget buildSlotTeamRow(Team? team, String label, String? rawSource) {
      final displayTeam = team ??
          db.resolveTeamOrSource(
            '',
            (rawSource != null && rawSource.trim().isNotEmpty) ? rawSource : label,
          );
      return Row(
        children: [
          _buildMatchTeamAvatar(displayTeam),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: team != null ? const Color(0xFF0F172A) : const Color(0xFF475569),
                fontSize: 13.5,
                fontWeight: team != null ? FontWeight.w800 : FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (team != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFD1FAE5),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'QUALIFIED',
                style: TextStyle(
                  color: Color(0xFF065F46),
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: bothReady ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
          width: bothReady ? 1.4 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.035),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${slot.roundName} (${slot.id}) • ${tourn.overs} Ov',
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: bothReady ? const Color(0xFFD1FAE5) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  bothReady ? 'READY TO SCHEDULE' : 'AWAITING RESULT',
                  style: TextStyle(
                    color: bothReady ? const Color(0xFF065F46) : const Color(0xFF475569),
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          buildSlotTeamRow(teamA, labelA, slot.sourceA),
          const SizedBox(height: 8),
          buildSlotTeamRow(teamB, labelB, slot.sourceB),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                Icon(
                  bothReady ? Icons.check_circle_outline : Icons.schedule,
                  size: 14,
                  color: bothReady ? const Color(0xFF059669) : const Color(0xFF64748B),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    bothReady
                        ? 'Both qualifying teams locked in'
                        : 'Teams fill automatically when source matches complete',
                    style: const TextStyle(
                      color: Color(0xFF475569),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (canScore && bothReady)
                  TextButton(
                    onPressed: () {
                      final m = db.scheduleMatchForTournament(
                        tournamentId: tourn.id,
                        teamAId: teamA.id,
                        teamBId: teamB.id,
                        venue: tourn.location,
                        dateTime: DateTime.now().add(const Duration(hours: 2)),
                        overs: tourn.overs,
                        stage: '${slot.roundName} (${slot.id})',
                        bracketSlotId: slot.id,
                      );
                      slot.matchId = m.id;
                      db.persistState();
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF059669),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Schedule Match',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterPill(String label, String value) {
    final isSelected = _matchFilter == value;
    return GestureDetector(
      onTap: () => setState(() => _matchFilter = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: const Cubic(0.23, 1, 0.32, 1),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF0F172A) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.12),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : const Color(0xFF475569),
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }

  String _friendlyMatchSource(MockDatabase db, String src) =>
      db.formatMatchSourceLabel(src);

  Widget _buildMatchTeamAvatar(Team team) {
    final img = safeImageProvider(team.logoUrl);
    if (img != null) {
      return Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFE2E8F0)),
          image: DecorationImage(
            image: img,
            fit: BoxFit.cover,
          ),
        ),
      );
    }
    final upper = team.name.toUpperCase();
    final String mono = upper.startsWith('WINNER')
        ? 'W'
        : (upper.startsWith('LOSER') ? 'L' : team.shortName.characters.take(2).toString());
    final bool isWin = upper.startsWith('WINNER');
    final Color tint = isWin
        ? const Color(0xFF059669)
        : (upper.startsWith('LOSER') ? const Color(0xFFD97706) : const Color(0xFF475569));
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: tint.withValues(alpha: 0.10),
        border: Border.all(color: tint.withValues(alpha: 0.28)),
      ),
      alignment: Alignment.center,
      child: Text(
        mono,
        style: TextStyle(
          color: tint,
          fontSize: 11,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _buildMatchCard(BuildContext context, MockDatabase db, MatchModel m, bool canScore) {
    final teamA = db.resolveTeamOrSource(m.teamAId, m.sourceA);
    final teamB = db.resolveTeamOrSource(m.teamBId, m.sourceB);
    final bool teamsResolved =
        db.getTeam(m.teamAId) != null && db.getTeam(m.teamBId) != null;
    final inn1 = db.inningsList.where((i) => i.matchId == m.id && i.inningsNumber == 1).firstOrNull;
    final inn2 = db.inningsList.where((i) => i.matchId == m.id && i.inningsNumber == 2).firstOrNull;

    final isLive = m.status == MatchStatus.live;
    final isCompleted = m.status == MatchStatus.completed;
    final bool showInn1Score = inn1 != null &&
        (isLive || isCompleted || inn1.totalRuns > 0 || inn1.legalBalls > 0);
    final bool showInn2Score = inn2 != null &&
        (isLive || isCompleted || inn2.totalRuns > 0 || inn2.legalBalls > 0);

    final String statusText;
    final String timingText = dateFormat.format(m.dateTime);
    if (isCompleted) {
      if (m.winnerId == 'tie' || m.winnerId == 'super_over') {
        statusText = m.winMargin ?? 'Match Tied';
      } else if (m.winMargin != null) {
        statusText = m.winMargin!.toLowerCase().contains('won')
            ? m.winMargin!
            : '${db.getTeam(m.winnerId ?? "")?.name ?? "Winner"} won by ${m.winMargin}';
      } else {
        statusText = 'Match Completed';
      }
    } else if (isLive) {
      statusText = 'Live ball-by-ball scoring • Started $timingText';
    } else {
      statusText = 'Scheduled: $timingText';
    }

    return _TactilePressCard(
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isLive ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
            width: isLive ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: isLive
                  ? const Color(0xFF10B981).withValues(alpha: 0.10)
                  : const Color(0xFF0F172A).withValues(alpha: 0.035),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            // Stage & Status row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '${m.stage} • ${m.overs} Ov',
                    style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5, fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                if (isLive)
                  const PulsingLiveBadge(label: 'LIVE', color: Color(0xFFEF4444))
                else ...[
                  if ((db.isTournamentCreator(m.tournamentId) || db.isMatchCreator(m.id)) &&
                      (m.status == MatchStatus.scheduled || m.status == MatchStatus.toss)) ...[
                    IconButton(
                      onPressed: () {
                        final tourn = db.getTournament(m.tournamentId) ?? db.tournament;
                        _showScheduleMatchDialog(context, db, tourn, existingMatch: m);
                      },
                      icon: const Icon(Icons.edit_outlined, size: 16, color: Color(0xFFD97706)),
                      tooltip: 'Edit Match',
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.all(4),
                    ),
                    const SizedBox(width: 4),
                      IconButton(
                        onPressed: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Cancel / Abandon Match?'),
                              content: const Text(
                                'This match will be marked as Abandoned and excluded from tournament player statistics.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: const Text('Keep'),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('Abandon', style: TextStyle(color: Color(0xFFDC2626))),
                                ),
                              ],
                            ),
                          );
                          if (ok == true) {
                            await db.abandonTournamentMatch(m.id);
                          }
                        },
                        icon: const Icon(Icons.block_rounded, size: 16, color: Color(0xFFDC2626)),
                        tooltip: 'Cancel / Abandon Match',
                        constraints: const BoxConstraints(),
                        padding: const EdgeInsets.all(4),
                      ),
                      const SizedBox(width: 4),
                      Material(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(6),
                      child: InkWell(
                        onTap: () => _confirmDeleteScheduledMatch(context, db, m),
                        borderRadius: BorderRadius.circular(6),
                        child: const Padding(
                          padding: EdgeInsets.all(5),
                          child: Icon(Icons.delete_outline, size: 16, color: Color(0xFFEF4444)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: isCompleted ? const Color(0xFFF1F5F9) : const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      isCompleted ? 'RESULT' : 'UPCOMING',
                      style: TextStyle(
                        color: isCompleted ? const Color(0xFF475569) : const Color(0xFF1D4ED8),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),

            // Team A Row
            Row(
              children: [
                _buildMatchTeamAvatar(teamA),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    teamA.name,
                    style: TextStyle(
                      color: teamsResolved ? GlassTokens.inkPrimary : const Color(0xFF334155),
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (showInn1Score)
                  Text(
                    '${inn1.totalRuns}/${inn1.wickets} (${inn1.oversStr})',
                    style: const TextStyle(
                      color: GlassTokens.inkPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),

            // Team B Row
            Row(
              children: [
                _buildMatchTeamAvatar(teamB),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    teamB.name,
                    style: TextStyle(
                      color: teamsResolved ? GlassTokens.inkPrimary : const Color(0xFF334155),
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (showInn2Score)
                  Text(
                    '${inn2.totalRuns}/${inn2.wickets} (${inn2.oversStr})',
                    style: const TextStyle(
                      color: GlassTokens.inkPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            // Match Result / Timing strip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: isCompleted
                    ? const Color(0xFFFFFBEB)
                    : (isLive ? const Color(0xFFECFDF5) : const Color(0xFFF8FAFC)),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                statusText,
                style: TextStyle(
                  color: isCompleted
                      ? const Color(0xFFB45309)
                      : (isLive ? const Color(0xFF047857) : const Color(0xFF64748B)),
                  fontSize: 11.5,
                  fontWeight: isCompleted || isLive ? FontWeight.w700 : FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 12),

            // Buttons
            Row(
              children: [
                if (isCompleted) ...[
                  Expanded(
                    child: Tooltip(
                      message: (m.playerOfTheMatchName ?? '').trim().isNotEmpty
                          ? 'Man of the Match: ${m.playerOfTheMatchName}'
                          : 'Match Completed',
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                        decoration: BoxDecoration(
                          color: (m.playerOfTheMatchName ?? '').trim().isNotEmpty
                              ? const Color(0xFFFEF3C7)
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: (m.playerOfTheMatchName ?? '').trim().isNotEmpty
                                ? const Color(0xFFF59E0B).withValues(alpha: 0.45)
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              (m.playerOfTheMatchName ?? '').trim().isNotEmpty
                                  ? Icons.emoji_events_rounded
                                  : Icons.check_circle_outline_rounded,
                              size: 14,
                              color: (m.playerOfTheMatchName ?? '').trim().isNotEmpty
                                  ? const Color(0xFFD97706)
                                  : const Color(0xFF475569),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                (m.playerOfTheMatchName ?? '').trim().isNotEmpty
                                    ? 'MOM: ${m.playerOfTheMatchName}'
                                    : 'Match Completed',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: (m.playerOfTheMatchName ?? '').trim().isNotEmpty
                                      ? const Color(0xFF92400E)
                                      : const Color(0xFF475569),
                                ),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ] else if (canScore) ...[
                  Expanded(
                    child: !teamsResolved
                        ? Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.hourglass_empty_rounded,
                                    size: 13, color: Color(0xFF64748B)),
                                SizedBox(width: 6),
                                Text(
                                  'Awaiting Source Match',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ElevatedButton.icon(
                            onPressed: () {
                              if (!db.areTeamsReadyForScoring(m.teamAId, m.teamBId)) {
                                showDialog(
                                  context: context,
                                  builder: (ctx) => FillTeamSquadDialog(
                                    match: m,
                                    db: db,
                                    onSquadsSaved: () => setState(() {}),
                                  ),
                                );
                              } else if (!isLive &&
                                  !m.isStandalone &&
                                  (m.playingXIA.isEmpty || m.playingXIB.isEmpty)) {
                                TournamentPlayingXiDialog.show(
                                  context,
                                  match: m,
                                  db: db,
                                  onStartMatch: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (ctx) => ScorerScreen(initialMatchId: m.id),
                                      ),
                                    );
                                  },
                                );
                              } else {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (ctx) => ScorerScreen(initialMatchId: m.id),
                                  ),
                                );
                              }
                            },
                            icon: Icon(
                              !db.areTeamsReadyForScoring(m.teamAId, m.teamBId)
                                  ? Icons.phonelink_lock
                                  : Icons.radio_button_checked,
                              size: 14,
                            ),
                            label: Text(
                              !db.areTeamsReadyForScoring(m.teamAId, m.teamBId)
                                  ? 'Fill Players to Score'
                                  : (isLive ? 'Live Scorer Console' : 'Coin Toss & Start'),
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                            style: ElevatedButton.styleFrom(
                              elevation: 0,
                              backgroundColor: !db.areTeamsReadyForScoring(m.teamAId, m.teamBId)
                                  ? const Color(0xFFD97706)
                                  : const Color(0xFF009270),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                  ),
                  const SizedBox(width: 8),
                ] else if (teamsResolved) ...[
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        final tourn = db.getTournament(m.tournamentId) ?? db.tournament;
                        _showUnlockDialog(context, db, tourn, targetMatch: m);
                      },
                      icon: const Icon(Icons.vpn_key_rounded, size: 14),
                      label: const Text(
                        'Join Scoring',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF009270),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],

                // Public Scorecard / Spectator Viewer
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (ctx) => MatchDetailScreen(matchId: m.id),
                        ),
                      );
                    },
                    icon: const Icon(Icons.scoreboard_outlined, size: 14),
                    label: const Text('View Scorecard', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: GlassTokens.inkPrimary,
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: GlassTokens.glassHairline),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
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

  // =========================================================================
  // TAB 2: LEADERBOARD (Orange Cap, Purple Cap, Catches, 4s & 6s, MVP)
  // =========================================================================
  Widget _buildLeaderboardTab(BuildContext context, MockDatabase db, Tournament tourn) {
    return Column(
      children: [
        // Category Filter Chips (CricHeroes Style)
        Container(
          color: GlassTokens.bgLightBlue,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildLeaderboardChip('🏏 Orange Cap (Runs)', 'runs'),
                const SizedBox(width: 6),
                _buildLeaderboardChip('🎯 Purple Cap (Wickets)', 'wickets'),
                const SizedBox(width: 6),
                _buildLeaderboardChip('💥 Most Sixes', 'sixes'),
                const SizedBox(width: 6),
                _buildLeaderboardChip('⚡ Most Fours', 'fours'),
                const SizedBox(width: 6),
                _buildLeaderboardChip('🚀 Best Strike Rate', 'sr'),
                const SizedBox(width: 6),
                _buildLeaderboardChip('🛡️ Best Economy', 'economy'),
                const SizedBox(width: 6),
                _buildLeaderboardChip('🧤 Most Catches', 'catches'),
                const SizedBox(width: 6),
                _buildLeaderboardChip('🏃 Most Run Outs', 'runouts'),
                const SizedBox(width: 6),
                _buildLeaderboardChip('🔥 Best Batting', 'best_bat'),
                const SizedBox(width: 6),
                _buildLeaderboardChip('🎳 Best Bowling', 'best_bowl'),
                const SizedBox(width: 6),
                _buildLeaderboardChip('⭐ Tournament MVP', 'mvp'),
              ],
            ),
          ),
        ),

        // Leaderboard Content
        Expanded(
          child: Builder(
            builder: (ctx) {
              switch (_leaderboardFilter) {
                case 'runs':
                  return _buildBattersLeaderboard(db, tourn);
                case 'wickets':
                  return _buildBowlersLeaderboard(db, tourn);
                case 'sixes':
                  return _buildBoundariesFilteredLeaderboard(db, tourn, sixesOnly: true);
                case 'fours':
                  return _buildBoundariesFilteredLeaderboard(db, tourn, sixesOnly: false);
                case 'sr':
                  return _buildBestStrikeRateLeaderboard(db, tourn);
                case 'economy':
                  return _buildBestEconomyLeaderboard(db, tourn);
                case 'catches':
                  return _buildFieldersLeaderboard(db, tourn);
                case 'runouts':
                  return _buildRunOutsLeaderboard(db, tourn);
                case 'best_bat':
                  return _buildBestPerformanceLeaderboard(db, tourn, isBatting: true);
                case 'best_bowl':
                  return _buildBestPerformanceLeaderboard(db, tourn, isBatting: false);
                case 'mvp':
                  return _buildMVPLeaderboard(db, tourn);
                default:
                  return _buildBattersLeaderboard(db, tourn);
              }
            },
          ),
        ),
      ],
    );
  }

  Widget _buildLeaderboardChip(String label, String value) {
    final isSelected = _leaderboardFilter == value;
    return GestureDetector(
      onTap: () => setState(() => _leaderboardFilter = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF009270) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isSelected ? const Color(0xFF34D399) : GlassTokens.glassHairline),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : GlassTokens.inkSecondary,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  // --- TOP BATTERS (ORANGE CAP) ---
  Widget _buildBattersLeaderboard(MockDatabase db, Tournament tourn) {
    final list = db.getTournamentTopBatters(tourn.id);
    if (list.isEmpty) {
      return _buildEmptyLeaderboardState('No batting statistics recorded yet for this tournament. Start ball-by-ball scoring to populate Orange Cap leaderboards!');
    }

    final leader = list.first;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // #1 Orange Cap Hero Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFEA580C), Color(0xFF9A3412)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFFDBA74)),
          ),
          child: Row(
            children: [
              Stack(
                children: [
                  CircleAvatar(radius: 28, backgroundImage: safeImageProvider(leader.photoUrl)),
                  const Positioned(
                    bottom: 0,
                    right: 0,
                    child: CircleAvatar(
                      radius: 10,
                      backgroundColor: Colors.white,
                      child: Text('🧢', style: TextStyle(fontSize: 11)),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(4)),
                          child: const Text('ORANGE CAP LEADER', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900)),
                        ),
                        const SizedBox(width: 6),
                        Text(leader.teamShortName, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 10, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(leader.playerName, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 3),
                    Text(
                      'SR: ${leader.strikeRate.toStringAsFixed(1)} • 4s: ${leader.fours} • 6s: ${leader.sixes} • HS: ${leader.highScore}',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${leader.runs}', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                  Text('RUNS', style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 10, fontWeight: FontWeight.bold)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Table Header
        _buildTableHeader(['Rank & Player', 'M/Inn', 'Runs', 'SR', '4s/6s']),

        // Leaderboard List
        ...list.asMap().entries.map((entry) {
          final rank = entry.key + 1;
          final b = entry.value;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: rank % 2 == 0 ? GlassTokens.bgLightBlue : Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            margin: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 22,
                  child: Text('$rank', style: const TextStyle(color: GlassTokens.inkMuted, fontSize: 11, fontWeight: FontWeight.bold)),
                ),
                CircleAvatar(radius: 12, backgroundImage: safeImageProvider(b.photoUrl)),
                const SizedBox(width: 8),
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.playerName, style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 12, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                      Text(b.teamShortName, style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 10)),
                    ],
                  ),
                ),
                Expanded(flex: 2, child: Text('${b.matches}/${b.innings}', textAlign: TextAlign.center, style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11))),
                Expanded(flex: 2, child: Text('${b.runs}', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF34D399), fontSize: 12, fontWeight: FontWeight.bold))),
                Expanded(flex: 2, child: Text(b.strikeRate.toStringAsFixed(1), textAlign: TextAlign.center, style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11))),
                Expanded(flex: 2, child: Text('${b.fours}/${b.sixes}', textAlign: TextAlign.right, style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11))),
              ],
            ),
          );
        }),
      ],
    );
  }

  // --- TOP BOWLERS (PURPLE CAP) ---
  Widget _buildBowlersLeaderboard(MockDatabase db, Tournament tourn) {
    final list = db.getTournamentTopBowlers(tourn.id);
    if (list.isEmpty) {
      return _buildEmptyLeaderboardState('No bowling statistics recorded yet for this tournament. Start ball-by-ball scoring to populate Purple Cap leaderboards!');
    }

    final leader = list.first;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // #1 Purple Cap Hero Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF7C3AED), Color(0xFF4C1D95)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFC084FC)),
          ),
          child: Row(
            children: [
              Stack(
                children: [
                  CircleAvatar(radius: 28, backgroundImage: safeImageProvider(leader.photoUrl)),
                  const Positioned(
                    bottom: 0,
                    right: 0,
                    child: CircleAvatar(
                      radius: 10,
                      backgroundColor: Colors.white,
                      child: Text('🧢', style: TextStyle(fontSize: 11)),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(4)),
                          child: const Text('PURPLE CAP LEADER', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900)),
                        ),
                        const SizedBox(width: 6),
                        Text(leader.teamShortName, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 10, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(leader.playerName, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 3),
                    Text(
                      'Overs: ${leader.oversStr} • Econ: ${leader.economy.toStringAsFixed(1)} • BBI: ${leader.bestBowling}',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${leader.wickets}', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                  Text('WICKETS', style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 10, fontWeight: FontWeight.bold)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Table Header
        _buildTableHeader(['Rank & Player', 'Overs', 'Wkts', 'Econ', 'Best']),

        // Leaderboard List
        ...list.asMap().entries.map((entry) {
          final rank = entry.key + 1;
          final bo = entry.value;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: rank % 2 == 0 ? GlassTokens.bgLightBlue : Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            margin: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 22,
                  child: Text('$rank', style: const TextStyle(color: GlassTokens.inkMuted, fontSize: 11, fontWeight: FontWeight.bold)),
                ),
                CircleAvatar(radius: 12, backgroundImage: safeImageProvider(bo.photoUrl)),
                const SizedBox(width: 8),
                Expanded(
                  flex: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(bo.playerName, style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 12, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                      Text(bo.teamShortName, style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 10)),
                    ],
                  ),
                ),
                Expanded(flex: 2, child: Text(bo.oversStr, textAlign: TextAlign.center, style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11))),
                Expanded(flex: 2, child: Text('${bo.wickets}', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFC084FC), fontSize: 12, fontWeight: FontWeight.bold))),
                Expanded(flex: 2, child: Text(bo.economy.toStringAsFixed(1), textAlign: TextAlign.center, style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11))),
                Expanded(flex: 2, child: Text(bo.bestBowling, textAlign: TextAlign.right, style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11))),
              ],
            ),
          );
        }),
      ],
    );
  }

  // --- TOP FIELDERS (MOST CATCHES) ---
  Widget _buildFieldersLeaderboard(MockDatabase db, Tournament tourn) {
    final list = db.getTournamentTopFielders(tourn.id);
    if (list.isEmpty) {
      return _buildEmptyLeaderboardState('No fielding dismissals recorded yet. When a batsman is caught or stumped during scoring, fielding stats update here!');
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _buildTableHeader(['Rank & Fielder', 'Team', 'Catches', 'Stumpings', 'Total']),
        ...list.asMap().entries.map((entry) {
          final rank = entry.key + 1;
          final f = entry.value;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: rank % 2 == 0 ? GlassTokens.bgLightBlue : Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            margin: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                SizedBox(width: 22, child: Text('$rank', style: const TextStyle(color: GlassTokens.inkMuted, fontSize: 11, fontWeight: FontWeight.bold))),
                CircleAvatar(radius: 12, backgroundImage: safeImageProvider(f.photoUrl)),
                const SizedBox(width: 8),
                Expanded(
                  flex: 4,
                  child: Text(f.playerName, style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 12, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                ),
                Expanded(flex: 2, child: Text(f.teamShortName, textAlign: TextAlign.center, style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11))),
                Expanded(flex: 2, child: Text('${f.catches}', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF34D399), fontSize: 11, fontWeight: FontWeight.bold))),
                Expanded(flex: 2, child: Text('${f.stumpings}', textAlign: TextAlign.center, style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11))),
                Expanded(flex: 2, child: Text('${f.totalDismissals}', textAlign: TextAlign.right, style: const TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.bold))),
              ],
            ),
          );
        }),
      ],
    );
  }

  // --- TOURNAMENT MVP ---
  Widget _buildMVPLeaderboard(MockDatabase db, Tournament tourn) {
    final list = db.getTournamentMVPList(tourn.id, limit: 25);
    if (list.isEmpty) {
      return _buildEmptyLeaderboardState('No player statistics available to compute MVP points.');
    }

    final isCreator = db.isTournamentCreator(tourn.id);

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: Row(
            children: [
              const Icon(Icons.auto_awesome, color: Color(0xFFD97706), size: 18),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'MVP Formula: Runs + 4s + 6s(x2) + Wickets(x20) + Maidens(x10) + Catches(x10) + Run-outs/Stumpings(x12) + SR/Econ Bonus + POTM(x25) + Win(x5)',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Color(0xFF92400E)),
                ),
              ),
              if (isCreator && tourn.manualMvpPlayerId != null)
                TextButton(
                  onPressed: () => db.setTournamentManualMvp(tourn.id, null),
                  child: const Text('Reset Auto', style: TextStyle(fontSize: 11)),
                ),
            ],
          ),
        ),
        _buildTableHeader(['Rank & Player', 'Bat/Bowl', 'Field/POTM', 'Pts', isCreator ? 'Pick' : 'Rank']),
        ...list.asMap().entries.map((entry) {
          final rank = entry.key + 1;
          final m = entry.value;
          return InkWell(
            onTap: () => TournamentPlayerProfileSheet.show(context, db, tourn.id, m.playerId),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: m.isManualOverride
                    ? const Color(0xFFFEF3C7)
                    : (rank % 2 == 0 ? GlassTokens.bgLightBlue : Colors.white),
                borderRadius: BorderRadius.circular(8),
                border: m.isManualOverride ? Border.all(color: const Color(0xFFF59E0B)) : null,
              ),
              margin: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  SizedBox(width: 22, child: Text('$rank', style: const TextStyle(color: GlassTokens.inkMuted, fontSize: 11, fontWeight: FontWeight.bold))),
                  CircleAvatar(radius: 12, backgroundImage: safeImageProvider(m.photoUrl)),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 4,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(m.playerName, style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 12, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                            ),
                            if (m.isManualOverride) ...[
                              const SizedBox(width: 4),
                              const Icon(Icons.verified, size: 13, color: Color(0xFFD97706)),
                            ],
                          ],
                        ),
                        Text('${m.teamShortName} • ${m.runs}r ${m.wickets}w ${m.catches}c', style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 10)),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      '${m.battingPoints.toStringAsFixed(0)}/${m.bowlingPoints.toStringAsFixed(0)}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 10.5),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      '${m.fieldingPoints.toStringAsFixed(0)}/${m.potmCount}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 10.5),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      m.points.toStringAsFixed(1),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFFD97706), fontSize: 12, fontWeight: FontWeight.w900),
                    ),
                  ),
                  if (isCreator)
                    Expanded(
                      flex: 2,
                      child: IconButton(
                        icon: Icon(
                          m.isManualOverride ? Icons.star_rounded : Icons.star_border_rounded,
                          color: m.isManualOverride ? const Color(0xFFD97706) : GlassTokens.inkMuted,
                          size: 18,
                        ),
                        tooltip: 'Set as Official Tournament MVP',
                        onPressed: () => db.setTournamentManualMvp(
                          tourn.id,
                          m.isManualOverride ? null : m.playerId,
                        ),
                        constraints: const BoxConstraints(),
                        padding: EdgeInsets.zero,
                      ),
                    )
                  else
                    Expanded(
                      flex: 2,
                      child: Text(
                        rank == 1 ? 'MVP' : '#$rank',
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildBoundariesFilteredLeaderboard(
    MockDatabase db,
    Tournament tourn, {
    required bool sixesOnly,
  }) {
    final list = db.getTournamentBoundaryLeaders(tourn.id, limit: 25)
      ..sort((a, b) => sixesOnly ? b.sixes.compareTo(a.sixes) : b.fours.compareTo(a.fours));
    final filtered = list.where((b) => sixesOnly ? b.sixes > 0 : b.fours > 0).toList();
    if (filtered.isEmpty) {
      return _buildEmptyLeaderboardState(
        sixesOnly ? 'No sixes recorded yet.' : 'No fours recorded yet.',
      );
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _buildTableHeader(['Rank & Batter', 'Team', '4s', '6s', sixesOnly ? 'Sixes' : 'Fours']),
        ...filtered.asMap().entries.map((entry) {
          final rank = entry.key + 1;
          final b = entry.value;
          return InkWell(
            onTap: () => TournamentPlayerProfileSheet.show(context, db, tourn.id, b.playerId),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              margin: const EdgeInsets.only(bottom: 4),
              decoration: BoxDecoration(
                color: rank % 2 == 0 ? GlassTokens.bgLightBlue : Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  SizedBox(width: 22, child: Text('$rank', style: const TextStyle(color: GlassTokens.inkMuted, fontSize: 11, fontWeight: FontWeight.bold))),
                  CircleAvatar(radius: 12, backgroundImage: safeImageProvider(b.photoUrl)),
                  const SizedBox(width: 8),
                  Expanded(flex: 4, child: Text(b.playerName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis)),
                  Expanded(flex: 2, child: Text(b.teamShortName, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11))),
                  Expanded(flex: 2, child: Text('${b.fours}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11))),
                  Expanded(flex: 2, child: Text('${b.sixes}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11))),
                  Expanded(flex: 2, child: Text('${sixesOnly ? b.sixes : b.fours}', textAlign: TextAlign.right, style: const TextStyle(color: Color(0xFFF59E0B), fontSize: 12.5, fontWeight: FontWeight.w900))),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildBestStrikeRateLeaderboard(MockDatabase db, Tournament tourn) {
    final list = db
        .getTournamentTopBatters(tourn.id, limit: 50)
        .where((b) => b.balls >= 10)
        .toList()
      ..sort((a, b) => b.strikeRate.compareTo(a.strikeRate));
    if (list.isEmpty) {
      return _buildEmptyLeaderboardState('Minimum 10 balls faced required for Best Strike Rate leaderboard.');
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _buildTableHeader(['Rank & Batter', 'Team', 'Runs', 'Balls', 'SR']),
        ...list.asMap().entries.map((entry) {
          final rank = entry.key + 1;
          final b = entry.value;
          return InkWell(
            onTap: () => TournamentPlayerProfileSheet.show(context, db, tourn.id, b.playerId),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              margin: const EdgeInsets.only(bottom: 4),
              decoration: BoxDecoration(
                color: rank % 2 == 0 ? GlassTokens.bgLightBlue : Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  SizedBox(width: 22, child: Text('$rank', style: const TextStyle(color: GlassTokens.inkMuted, fontSize: 11, fontWeight: FontWeight.bold))),
                  CircleAvatar(radius: 12, backgroundImage: safeImageProvider(b.photoUrl)),
                  const SizedBox(width: 8),
                  Expanded(flex: 4, child: Text(b.playerName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis)),
                  Expanded(flex: 2, child: Text(b.teamShortName, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11))),
                  Expanded(flex: 2, child: Text('${b.runs}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11))),
                  Expanded(flex: 2, child: Text('${b.balls}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11))),
                  Expanded(flex: 2, child: Text(b.strikeRate.toStringAsFixed(1), textAlign: TextAlign.right, style: const TextStyle(color: Color(0xFF10B981), fontSize: 12, fontWeight: FontWeight.w900))),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildBestEconomyLeaderboard(MockDatabase db, Tournament tourn) {
    final list = db
        .getTournamentTopBowlers(tourn.id, limit: 50, includeZeroWickets: true)
        .where((bw) => bw.legalBalls >= 12)
        .toList()
      ..sort((a, b) => a.economy.compareTo(b.economy));
    if (list.isEmpty) {
      return _buildEmptyLeaderboardState('Minimum 2 overs bowled required for Best Economy leaderboard.');
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _buildTableHeader(['Rank & Bowler', 'Team', 'Overs', 'Wkts', 'Econ']),
        ...list.asMap().entries.map((entry) {
          final rank = entry.key + 1;
          final bw = entry.value;
          return InkWell(
            onTap: () => TournamentPlayerProfileSheet.show(context, db, tourn.id, bw.playerId),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              margin: const EdgeInsets.only(bottom: 4),
              decoration: BoxDecoration(
                color: rank % 2 == 0 ? GlassTokens.bgLightBlue : Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  SizedBox(width: 22, child: Text('$rank', style: const TextStyle(color: GlassTokens.inkMuted, fontSize: 11, fontWeight: FontWeight.bold))),
                  CircleAvatar(radius: 12, backgroundImage: safeImageProvider(bw.photoUrl)),
                  const SizedBox(width: 8),
                  Expanded(flex: 4, child: Text(bw.playerName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis)),
                  Expanded(flex: 2, child: Text(bw.teamShortName, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11))),
                  Expanded(flex: 2, child: Text(bw.oversStr, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11))),
                  Expanded(flex: 2, child: Text('${bw.wickets}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11))),
                  Expanded(flex: 2, child: Text(bw.economy.toStringAsFixed(2), textAlign: TextAlign.right, style: const TextStyle(color: Color(0xFF2563EB), fontSize: 12, fontWeight: FontWeight.w900))),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildRunOutsLeaderboard(MockDatabase db, Tournament tourn) {
    final list = db
        .getTournamentTopFielders(tourn.id, limit: 50)
        .where((f) => f.runOuts > 0)
        .toList()
      ..sort((a, b) => b.runOuts.compareTo(a.runOuts));
    if (list.isEmpty) {
      return _buildEmptyLeaderboardState('No run-outs recorded yet.');
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _buildTableHeader(['Rank & Fielder', 'Team', 'Catches', 'Stump', 'Run Outs']),
        ...list.asMap().entries.map((entry) {
          final rank = entry.key + 1;
          final f = entry.value;
          return InkWell(
            onTap: () => TournamentPlayerProfileSheet.show(context, db, tourn.id, f.playerId),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              margin: const EdgeInsets.only(bottom: 4),
              decoration: BoxDecoration(
                color: rank % 2 == 0 ? GlassTokens.bgLightBlue : Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  SizedBox(width: 22, child: Text('$rank', style: const TextStyle(color: GlassTokens.inkMuted, fontSize: 11, fontWeight: FontWeight.bold))),
                  CircleAvatar(radius: 12, backgroundImage: safeImageProvider(f.photoUrl)),
                  const SizedBox(width: 8),
                  Expanded(flex: 4, child: Text(f.playerName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis)),
                  Expanded(flex: 2, child: Text(f.teamShortName, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11))),
                  Expanded(flex: 2, child: Text('${f.catches}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11))),
                  Expanded(flex: 2, child: Text('${f.stumpings}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11))),
                  Expanded(flex: 2, child: Text('${f.runOuts}', textAlign: TextAlign.right, style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12, fontWeight: FontWeight.w900))),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildBestPerformanceLeaderboard(
    MockDatabase db,
    Tournament tourn, {
    required bool isBatting,
  }) {
    final list = isBatting
        ? db.getTournamentBestBattingPerformances(tourn.id, limit: 20)
        : db.getTournamentBestBowlingPerformances(tourn.id, limit: 20);
    if (list.isEmpty) {
      return _buildEmptyLeaderboardState(
        isBatting
            ? 'No batting innings recorded yet.'
            : 'No bowling spells recorded yet.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: list.length,
      itemBuilder: (ctx, idx) {
        final item = list[idx];
        return InkWell(
          onTap: () => TournamentPlayerProfileSheet.show(context, db, tourn.id, item.playerId),
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 24,
                  child: Text('#${idx + 1}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                ),
                CircleAvatar(radius: 16, backgroundImage: safeImageProvider(item.photoUrl)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.playerName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                      Text('${item.teamShortName} • ${item.matchLabel}', style: const TextStyle(fontSize: 10.5, color: GlassTokens.inkSecondary)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      item.headline,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: isBatting ? const Color(0xFFF59E0B) : const Color(0xFF7C3AED),
                      ),
                    ),
                    Text(item.subline, style: const TextStyle(fontSize: 10, color: GlassTokens.inkSecondary)),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTableHeader(List<String> titles) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: const BoxDecoration(
        color: GlassTokens.inkPrimary,
        borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
      ),
      child: Row(
        children: [
          const SizedBox(width: 22),
          const SizedBox(width: 32),
          Expanded(flex: 4, child: Text(titles[0], style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 10, fontWeight: FontWeight.bold))),
          Expanded(flex: 2, child: Text(titles[1], textAlign: TextAlign.center, style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 10, fontWeight: FontWeight.bold))),
          Expanded(flex: 2, child: Text(titles[2], textAlign: TextAlign.center, style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 10, fontWeight: FontWeight.bold))),
          Expanded(flex: 2, child: Text(titles[3], textAlign: TextAlign.center, style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 10, fontWeight: FontWeight.bold))),
          Expanded(flex: 2, child: Text(titles[4], textAlign: TextAlign.right, style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 10, fontWeight: FontWeight.bold))),
        ],
      ),
    );
  }

  Widget _buildEmptyLeaderboardState(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.analytics_outlined, size: 48, color: GlassTokens.inkMuted),
            const SizedBox(height: 12),
            Text(
              message,
              style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSecondaryChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF009270).withValues(alpha: 0.14) : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? const Color(0xFF009270) : const Color(0xFFE2E8F0),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: selected ? FontWeight.bold : FontWeight.w500,
              color: selected ? const Color(0xFF009270) : GlassTokens.inkSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGroupsTab(
      BuildContext context, MockDatabase db, Tournament tourn, bool canScore) {
    final cfg = tourn.structureConfig;
    final tournTeams = db.teams.where((t) => t.tournamentId == tourn.id).toList();

    if (cfg == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: GlassCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.view_module_outlined,
                    size: 40, color: NeoGlassTheme.neonEmerald),
                const SizedBox(height: 10),
                const Text(
                  'No Group Structure Configured',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: GlassTokens.inkPrimary),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Enable Group Stage + Knockout to organize teams into groups, generate round-robin fixtures, and track Road to Final.',
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(fontSize: 12, color: GlassTokens.inkSecondary),
                ),
                if (canScore) ...[
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: () {
                      final count = tournTeams.length >= 2
                          ? tournTeams.length
                          : tourn.totalTeams;
                      final groups = count >= 12 ? 4 : (count >= 6 ? 2 : 1);
                      db.configureTournamentStructure(
                        tourn.id,
                        TournamentStructureConfig(
                          format: TournamentCompetitionFormat.groupStageKnockout,
                          totalTeams: count,
                          numberOfGroups: groups,
                          teamsPerGroup: (count / groups).ceil(),
                          qualifyingPerGroup: groups > 1 ? 2 : 2,
                        ),
                      );
                    },
                    icon: const Icon(Icons.auto_fix_high, size: 16),
                    label: const Text('Initialize Group Stage & Bracket'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: NeoGlassTheme.neonEmerald,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    final validationErr = db.validateGroupAssignments(tourn.id);
    final assignedTeamIds = cfg.groups.expand((g) => g.teamIds).toSet();
    final unassignedTeams =
        tournTeams.where((t) => !assignedTeamIds.contains(t.id)).toList();
    final groupMatches = db.matches
        .where((m) =>
            m.tournamentId == tourn.id &&
            m.groupId.isNotEmpty &&
            m.bracketSlotId.isEmpty)
        .toList();
    final completedGroupMatches =
        groupMatches.where((m) => m.status == MatchStatus.completed).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 90),
      children: [
        GlassCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_awesome, color: NeoGlassTheme.neonEmerald, size: 18),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'MANUAL GROUP & FIXTURE MANAGER',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: GlassTokens.inkPrimary),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: (cfg.fixturesPublished
                              ? NeoGlassTheme.neonEmerald
                              : const Color(0xFFD97706))
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      cfg.fixturesPublished ? 'PUBLIC' : 'DRAFT',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: cfg.fixturesPublished
                            ? NeoGlassTheme.neonEmerald
                            : const Color(0xFFB45309),
                      ),
                    ),
                  ),
                ],
              ),
              if (canScore) ...[
                const SizedBox(height: 12),
                // STEP 1: MANUAL GROUPS & TEAMS
                _buildGuidedStepRow(
                  stepNumber: '1',
                  title: 'Manual Groups & Teams (${assignedTeamIds.length}/${tournTeams.length} Assigned)',
                  subtitle: cfg.groups.isEmpty
                      ? 'Create groups manually and add teams to each group'
                      : (unassignedTeams.isEmpty
                          ? '${cfg.groups.length} group(s) configured'
                          : '${unassignedTeams.length} team(s) unassigned — add them to any group below'),
                  isDone: cfg.groups.isNotEmpty && validationErr == null,
                  actions: [
                    ElevatedButton.icon(
                      onPressed: cfg.tournamentLocked
                          ? null
                          : () => _showCreateOrEditGroupDialog(context, db, tourn, null),
                      icon: const Icon(Icons.add, size: 15),
                      label: const Text('Create Group', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: NeoGlassTheme.neonEmerald,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 18),
                // STEP 2: MANUAL GROUP FIXTURES
                _buildGuidedStepRow(
                  stepNumber: '2',
                  title: 'Manual Fixtures (${groupMatches.length} Scheduled)',
                  subtitle: groupMatches.isEmpty
                      ? 'Use "+ Add Fixture" inside any group below to schedule matches manually'
                      : '$completedGroupMatches/${groupMatches.length} group matches completed',
                  isDone: groupMatches.isNotEmpty,
                  actions: [
                    OutlinedButton.icon(
                      onPressed: tournTeams.length < 2
                          ? null
                          : () => _showScheduleMatchDialog(context, db, tourn),
                      icon: const Icon(Icons.calendar_month, size: 15),
                      label: const Text('Schedule Match',
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        db.publishTournamentFixtures(tourn.id, !cfg.fixturesPublished);
                      },
                      icon: Icon(
                        cfg.fixturesPublished ? Icons.visibility_off_outlined : Icons.public,
                        size: 15,
                      ),
                      label: Text(
                        cfg.fixturesPublished ? 'Hide from Public' : 'Publish Fixtures',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final ok = await FirestoreDatabaseService.syncTournamentNow(
                          db,
                          tourn.id,
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor:
                                ok ? NeoGlassTheme.neonEmerald : Colors.redAccent,
                            content: Text(
                              ok
                                  ? 'Synced tournament groups, fixtures & Road to Final to Cloud!'
                                  : 'Cloud sync failed — please sign in and try again.',
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.cloud_upload_outlined, size: 15),
                      label: const Text('Sync Cloud', style: TextStyle(fontSize: 11.5)),
                    ),
                  ],
                ),
                const Divider(height: 18),
                // STEP 3: MANUAL ROAD TO FINAL BUILDER
                _buildGuidedStepRow(
                  stepNumber: '3',
                  title: 'Road to Final Builder (${cfg.bracketSlots.length} Knockout Slots)',
                  subtitle: cfg.bracketPublished
                      ? 'Bracket published! Results auto-resolve downstream matches.'
                      : 'Build rounds, Winner/Loser paths, and Final manually.',
                  isDone: cfg.bracketPublished && cfg.bracketSlots.isNotEmpty,
                  actions: [
                    ElevatedButton.icon(
                      onPressed: () => _tabController.animateTo(3),
                      icon: const Icon(Icons.emoji_events_outlined, size: 15),
                      label: const Text(
                        'Open Road to Final Builder',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0284C7),
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final group in cfg.groups) ...[
          GlassCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            group.name.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: NeoGlassTheme.neonEmerald,
                            ),
                          ),
                          Text(
                            '${_formatGroupQualLabel(group.qualificationFormat)} • Top ${group.qualifyingCount} Qualify • ${group.teamIds.length}/${group.maxTeams} Teams',
                            style: const TextStyle(
                                fontSize: 10.5, color: GlassTokens.inkSecondary),
                          ),
                        ],
                      ),
                    ),
                    if (canScore && !cfg.tournamentLocked) ...[
                      if (unassignedTeams.isNotEmpty)
                        PopupMenuButton<String>(
                          tooltip: 'Add team to ${group.name}',
                          icon: const Icon(Icons.person_add_alt_1_outlined,
                              size: 18, color: NeoGlassTheme.neonEmerald),
                          onSelected: (teamId) {
                            db.assignTeamToGroup(
                              tournamentId: tourn.id,
                              teamId: teamId,
                              groupId: group.id,
                            );
                          },
                          itemBuilder: (_) => unassignedTeams
                              .map((ut) => PopupMenuItem(
                                    value: ut.id,
                                    child: Text('Add ${ut.name}'),
                                  ))
                              .toList(),
                        ),
                      IconButton(
                        tooltip: 'Edit Group',
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        onPressed: () =>
                            _showCreateOrEditGroupDialog(context, db, tourn, group),
                      ),
                      IconButton(
                        tooltip: 'Delete Group',
                        icon: const Icon(Icons.delete_outline,
                            size: 18, color: Colors.redAccent),
                        onPressed: () => db.deleteManualGroup(
                          tournamentId: tourn.id,
                          groupId: group.id,
                        ),
                      ),
                    ],
                  ],
                ),
                const Divider(height: 16),
                if (group.teamIds.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'No teams assigned to this group yet.',
                      style: TextStyle(
                          fontSize: 12, color: GlassTokens.inkSecondary),
                    ),
                  )
                else
                  ...group.teamIds.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final tid = entry.value;
                    final team =
                        tournTeams.where((t) => t.id == tid).firstOrNull;
                    if (team == null) return const SizedBox.shrink();
                    final groupStatuses =
                        db.getGroupQualificationStatuses(tourn.id, group.id);
                    final qStatus = groupStatuses[tid]?.status;
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: _buildTeamLogoBadge(team, size: 28),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              team.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          ),
                          if (qStatus != null) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: _statusColor(qStatus)
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                qStatus.shortLabel,
                                style: TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w900,
                                  color: _statusColor(qStatus),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      trailing: canScore && !cfg.tournamentLocked
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (idx > 0)
                                  IconButton(
                                    icon: const Icon(Icons.arrow_upward, size: 15),
                                    onPressed: () => db.reorderTeamInGroup(
                                      tournamentId: tourn.id,
                                      groupId: group.id,
                                      oldIndex: idx,
                                      newIndex: idx - 1,
                                    ),
                                  ),
                                if (idx < group.teamIds.length - 1)
                                  IconButton(
                                    icon: const Icon(Icons.arrow_downward, size: 15),
                                    onPressed: () => db.reorderTeamInGroup(
                                      tournamentId: tourn.id,
                                      groupId: group.id,
                                      oldIndex: idx,
                                      newIndex: idx + 1,
                                    ),
                                  ),
                                if (cfg.groups.length > 1)
                                  PopupMenuButton<String>(
                                    tooltip: 'Move to another group',
                                    icon: const Icon(Icons.swap_horiz, size: 18),
                                    onSelected: (targetId) {
                                      final moved = db.moveTeamBetweenGroups(
                                        tournamentId: tourn.id,
                                        teamId: tid,
                                        targetGroupId: targetId,
                                      );
                                      if (!moved && context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                              content: Text(
                                                  'Target group is at full capacity.')),
                                        );
                                      }
                                    },
                                    itemBuilder: (_) => cfg.groups
                                        .where((other) => other.id != group.id)
                                        .map((other) => PopupMenuItem(
                                              value: other.id,
                                              child: Text('Move to ${other.name}'),
                                            ))
                                        .toList(),
                                  ),
                              ],
                            )
                          : null,
                    );
                  }),
                const Divider(height: 18),
                Row(
                  children: [
                    const Text(
                      'GROUP FIXTURES',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: GlassTokens.inkSecondary,
                      ),
                    ),
                    const Spacer(),
                    if (canScore)
                      TextButton.icon(
                        onPressed: group.teamIds.length < 2 && tournTeams.length < 2
                            ? null
                            : () => _showScheduleMatchDialog(
                                  context,
                                  db,
                                  tourn,
                                  group: group,
                                ),
                        icon: const Icon(Icons.add_circle_outline, size: 15),
                        label: const Text('Add Fixture', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                        style: TextButton.styleFrom(
                          foregroundColor: NeoGlassTheme.neonEmerald,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        ),
                      ),
                  ],
                ),
                Builder(
                  builder: (_) {
                    final thisGroupMatches = groupMatches
                        .where((m) => m.groupId == group.id)
                        .toList();
                    if (thisGroupMatches.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          'No fixtures scheduled in this group yet.',
                          style: TextStyle(fontSize: 11.5, color: GlassTokens.inkSecondary),
                        ),
                      );
                    }
                    return Column(
                      children: thisGroupMatches.asMap().entries.map((entry) {
                        final mIdx = entry.key;
                        final m = entry.value;
                        final tA = tournTeams.where((t) => t.id == m.teamAId).firstOrNull;
                        final tB = tournTeams.where((t) => t.id == m.teamBId).firstOrNull;
                        final labelA = tA?.name ??
                            (m.sourceA.isNotEmpty
                                ? _friendlyMatchSource(db, m.sourceA)
                                : 'TBD');
                        final labelB = tB?.name ??
                            (m.sourceB.isNotEmpty
                                ? _friendlyMatchSource(db, m.sourceB)
                                : 'TBD');
                        final isDone = m.status == MatchStatus.completed;
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            radius: 13,
                            backgroundColor: (isDone
                                    ? NeoGlassTheme.neonEmerald
                                    : const Color(0xFF0284C7))
                                .withValues(alpha: 0.14),
                            child: Text(
                              'M${mIdx + 1}',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                color: isDone
                                    ? NeoGlassTheme.neonEmerald
                                    : const Color(0xFF0284C7),
                              ),
                            ),
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '$labelA vs $labelB',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                                ),
                              ),
                              if (m.winnerQualifiesForKnockout) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: NeoGlassTheme.neonEmerald.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'Q-MATCH',
                                    style: TextStyle(
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w900,
                                      color: NeoGlassTheme.neonEmerald,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          subtitle: Text(
                            '${m.stage.isNotEmpty ? m.stage : group.name} • ${DateFormat('dd MMM, h:mm a').format(m.dateTime)} • ${m.status.name.toUpperCase()}',
                            style: const TextStyle(fontSize: 10.5, color: GlassTokens.inkSecondary),
                          ),
                          trailing: canScore
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'Edit Fixture',
                                      icon: const Icon(Icons.edit_outlined, size: 16),
                                      onPressed: () => _showScheduleMatchDialog(
                                        context,
                                        db,
                                        tourn,
                                        existingMatch: m,
                                        group: group,
                                      ),
                                    ),
                                    if (!isDone)
                                      IconButton(
                                        tooltip: 'Delete Fixture',
                                        icon: const Icon(Icons.delete_outline, size: 16, color: Colors.redAccent),
                                        onPressed: () => db.deleteTournamentMatch(m.id),
                                      ),
                                  ],
                                )
                              : null,
                        );
                      }).toList(),
                    );
                  },
                ),
                if (group.qualificationFormat !=
                    GroupQualificationFormat.traditionalPoints) ...[
                  const Divider(height: 20),
                  const Text(
                    'MATCH PROGRESSION BUILDER',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: GlassTokens.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  MatchProgressionBuilder(
                    db: db,
                    tournament: tourn,
                    group: group,
                    isHost: canScore,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildGuidedStepRow({
    required String stepNumber,
    required String title,
    required String subtitle,
    required bool isDone,
    required List<Widget> actions,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 12,
              backgroundColor: isDone
                  ? NeoGlassTheme.neonEmerald
                  : const Color(0xFFE2E8F0),
              child: isDone
                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                  : Text(
                      stepNumber,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF334155),
                      ),
                    ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: GlassTokens.inkPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: GlassTokens.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: actions,
        ),
      ],
    );
  }

  String _formatGroupQualLabel(GroupQualificationFormat fmt) {
    switch (fmt) {
      case GroupQualificationFormat.traditionalPoints:
        return 'Points Table';
      case GroupQualificationFormat.directKnockout:
        return 'Direct Knockout';
      case GroupQualificationFormat.modifiedKnockout:
        return 'Modified Knockout';
      case GroupQualificationFormat.customProgression:
        return 'Custom Progression';
    }
  }

  void _showCreateOrEditGroupDialog(
    BuildContext context,
    MockDatabase db,
    Tournament tourn,
    TournamentGroupConfig? existing,
  ) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    int maxTeams = existing?.maxTeams ?? 4;
    int qualCount = existing?.qualifyingCount ?? 2;
    GroupQualificationFormat fmt =
        existing?.qualificationFormat ?? GroupQualificationFormat.traditionalPoints;
    final rawTournTeams = db.teams.where((t) => t.tournamentId == tourn.id).toList();
    final seenIds = <String>{};
    final tournTeams = <Team>[];
    for (final t in rawTournTeams) {
      if (seenIds.add(t.id)) {
        tournTeams.add(t);
      }
    }
    final selectedTeamIds = Set<String>.from(existing?.teamIds ?? []);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Create Manual Group' : 'Edit ${existing.name}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Group Name',
                    hintText: 'e.g. Group Alpha, Pool 1, Super Group',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<GroupQualificationFormat>(
                  value: fmt,
                  decoration: const InputDecoration(labelText: 'Qualification Format'),
                  items: const [
                    DropdownMenuItem(
                      value: GroupQualificationFormat.traditionalPoints,
                      child: Text('Format A: Traditional Points Table'),
                    ),
                    DropdownMenuItem(
                      value: GroupQualificationFormat.directKnockout,
                      child: Text('Format B: Direct Knockout'),
                    ),
                    DropdownMenuItem(
                      value: GroupQualificationFormat.modifiedKnockout,
                      child: Text('Format C: Modified Knockout (4-Team)'),
                    ),
                    DropdownMenuItem(
                      value: GroupQualificationFormat.customProgression,
                      child: Text('Format D: Custom Winner/Loser Progression'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setDlg(() => fmt = v);
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        value: maxTeams,
                        decoration: const InputDecoration(labelText: 'Max Teams'),
                        items: [2, 3, 4, 5, 6, 8, 10, 12, 16]
                            .map((v) => DropdownMenuItem(value: v, child: Text('$v')))
                            .toList(),
                        onChanged: (v) => setDlg(() => maxTeams = v ?? 4),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        value: qualCount,
                        decoration: const InputDecoration(labelText: 'Qualifiers'),
                        items: [1, 2, 3, 4, 6, 8]
                            .map((v) => DropdownMenuItem(value: v, child: Text('$v')))
                            .toList(),
                        onChanged: (v) => setDlg(() => qualCount = v ?? 2),
                      ),
                    ),
                  ],
                ),
                if (existing == null && tournTeams.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Assign Teams', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                  ...tournTeams.map((t) => CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        secondary: _buildTeamLogoBadge(t, size: 24),
                        title: Text(t.name, style: const TextStyle(fontSize: 12)),
                        value: selectedTeamIds.contains(t.id),
                        onChanged: (checked) {
                          setDlg(() {
                            if (checked == true) {
                              selectedTeamIds.add(t.id);
                            } else {
                              selectedTeamIds.remove(t.id);
                            }
                          });
                        },
                      )),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (existing == null) {
                  db.createManualGroup(
                    tournamentId: tourn.id,
                    name: nameCtrl.text.trim(),
                    maxTeams: maxTeams,
                    qualificationFormat: fmt,
                    qualifyingCount: qualCount,
                    initialTeamIds: selectedTeamIds.toList(),
                  );
                } else {
                  db.updateManualGroup(
                    tournamentId: tourn.id,
                    groupId: existing.id,
                    name: nameCtrl.text.trim(),
                    maxTeams: maxTeams,
                    qualificationFormat: fmt,
                    qualifyingCount: qualCount,
                  );
                }
                Navigator.pop(ctx);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: NeoGlassTheme.neonEmerald,
                foregroundColor: Colors.white,
              ),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================================
  // TAB 3: ICC POINTS TABLE
  // =========================================================================
  Widget _buildPointsTableTab(BuildContext context, MockDatabase db, Tournament tourn) {
    final cfg = tourn.structureConfig;
    if (cfg != null && cfg.groups.isNotEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
        children: [
          for (final group in cfg.groups) ...[
            if (group.qualificationFormat ==
                GroupQualificationFormat.traditionalPoints)
              _buildGroupPointsCard(
                title: '${group.name.toUpperCase()} POINTS TABLE',
                standings: db.getGroupStandings(tourn.id, group.id),
                qualifyCount: group.qualifyingCount,
                qualStatuses: db.getGroupQualificationStatuses(tourn.id, group.id),
              )
            else
              GlassCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${group.name.toUpperCase()} • ${_formatGroupQualLabel(group.qualificationFormat).toUpperCase()}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: NeoGlassTheme.neonEmerald,
                      ),
                    ),
                    const SizedBox(height: 10),
                    MatchProgressionBuilder(
                      db: db,
                      tournament: tourn,
                      group: group,
                      isHost: false,
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 14),
          ],
        ],
      );
    }

    final standings = db.getTournamentStandings(tourn.id);

    if (standings.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: GlassTokens.bgLightBlue,
                  shape: BoxShape.circle,
                  border: Border.all(color: GlassTokens.glassHairline),
                ),
                child: const Icon(Icons.leaderboard_outlined, size: 28, color: GlassTokens.inkMuted),
              ),
              const SizedBox(height: 14),
              const Text('No Standings Yet', style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text(
                'Add teams in the Teams tab and schedule matches to compute tournament standings and Net Run Rate (NRR).',
                textAlign: TextAlign.center,
                style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 12),
              ),
            ],
          ),
        ),
      );
    }

    final int defaultQualify = standings.length <= 5 ? 2 : 4;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
      children: [
        // Standings Card Table
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Column(
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: const BoxDecoration(
                    color: Color(0xFFF8FAFC),
                    border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
                  ),
                  child: const Row(
                    children: [
                      Expanded(flex: 5, child: Text('TEAM', style: TextStyle(color: Color(0xFF64748B), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.5))),
                      Expanded(flex: 1, child: Text('P', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF64748B), fontSize: 11, fontWeight: FontWeight.w800))),
                      Expanded(flex: 1, child: Text('W', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF64748B), fontSize: 11, fontWeight: FontWeight.w800))),
                      Expanded(flex: 1, child: Text('L', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF64748B), fontSize: 11, fontWeight: FontWeight.w800))),
                      Expanded(flex: 2, child: Text('PTS', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF64748B), fontSize: 11, fontWeight: FontWeight.w800))),
                      Expanded(flex: 2, child: Text('NRR', textAlign: TextAlign.right, style: TextStyle(color: Color(0xFF64748B), fontSize: 11, fontWeight: FontWeight.w800))),
                    ],
                  ),
                ),

                // Team Rows
                ...standings.asMap().entries.map((entry) {
                  final rank = entry.key + 1;
                  final s = entry.value;
                  final isQualifying = rank <= defaultQualify;
                  final isLast = entry.key == standings.length - 1;

                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                    decoration: BoxDecoration(
                      color: isQualifying ? const Color(0xFFF0FDF4).withValues(alpha: 0.55) : Colors.white,
                      border: isLast ? null : const Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 5,
                          child: Row(
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: isQualifying ? const Color(0xFF009270) : const Color(0xFFE2E8F0),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Center(
                                  child: Text(
                                    '$rank',
                                    style: TextStyle(
                                      color: isQualifying ? Colors.white : const Color(0xFF475569),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              CircleAvatar(radius: 13, backgroundImage: safeImageProvider(s.teamLogoUrl)),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  s.teamName,
                                  style: const TextStyle(color: Color(0xFF0F172A), fontSize: 13.5, fontWeight: FontWeight.w800),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 1,
                          child: Text(
                            '${s.matchesPlayed}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Color(0xFF475569), fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                        Expanded(
                          flex: 1,
                          child: Text(
                            '${s.won}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Color(0xFF059669), fontSize: 12.5, fontWeight: FontWeight.w800),
                          ),
                        ),
                        Expanded(
                          flex: 1,
                          child: Text(
                            '${s.lost}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Color(0xFFEF4444), fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: isQualifying ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${s.points}',
                                style: TextStyle(
                                  color: isQualifying ? const Color(0xFF166534) : const Color(0xFF0F172A),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            s.netRunRate > 0
                                ? '+${s.netRunRate.toStringAsFixed(3)}'
                                : s.netRunRate.toStringAsFixed(3),
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              color: s.netRunRate > 0
                                  ? const Color(0xFF047857)
                                  : (s.netRunRate < 0 ? const Color(0xFFDC2626) : const Color(0xFF64748B)),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        _QualificationScenariosSection(db: db, tournament: tourn),
        const SizedBox(height: 16),

        // ICC Points Table Legend Box
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'POINTS SYSTEM & QUALIFICATION RULES',
                style: TextStyle(color: Color(0xFF047857), fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 0.4),
              ),
              const SizedBox(height: 6),
              const Text('• Win: 2 points  • Tie / Draw: 1 point each  • Loss: 0 points', style: TextStyle(color: Color(0xFF475569), fontSize: 11.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              const Text('• ICC NRR = (Runs Scored / Overs Faced) − (Runs Conceded / Overs Bowled)', style: TextStyle(color: Color(0xFF64748B), fontSize: 11)),
              const SizedBox(height: 4),
              Text(
                '• Top $defaultQualify teams qualify based on Points, then Net Run Rate (NRR)',
                style: const TextStyle(color: Color(0xFFB45309), fontSize: 11, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGroupPointsCard({
    required String title,
    required List<TournamentStanding> standings,
    required int qualifyCount,
    Map<String, TeamQualificationResult> qualStatuses = const {},
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              decoration: const BoxDecoration(
                color: Color(0xFF0F172A),
              ),
              child: Row(
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const Spacer(),
                  if (qualifyCount > 0)
                    Text(
                      'Top $qualifyCount Qualify',
                      style: const TextStyle(
                        color: Color(0xFF34D399),
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: const BoxDecoration(
                color: Color(0xFFF8FAFC),
                border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
              ),
              child: const Row(
                children: [
                  Expanded(flex: 5, child: Text('TEAM', style: TextStyle(color: Color(0xFF64748B), fontSize: 10.5, fontWeight: FontWeight.w800))),
                  Expanded(flex: 1, child: Text('P', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF64748B), fontSize: 10.5, fontWeight: FontWeight.w800))),
                  Expanded(flex: 1, child: Text('W', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF64748B), fontSize: 10.5, fontWeight: FontWeight.w800))),
                  Expanded(flex: 1, child: Text('L', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF64748B), fontSize: 10.5, fontWeight: FontWeight.w800))),
                  Expanded(flex: 1, child: Text('T', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF64748B), fontSize: 10.5, fontWeight: FontWeight.w800))),
                  Expanded(flex: 1, child: Text('NR', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF64748B), fontSize: 10.5, fontWeight: FontWeight.w800))),
                  Expanded(flex: 2, child: Text('PTS', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF64748B), fontSize: 10.5, fontWeight: FontWeight.w800))),
                  Expanded(flex: 2, child: Text('NRR', textAlign: TextAlign.right, style: TextStyle(color: Color(0xFF64748B), fontSize: 10.5, fontWeight: FontWeight.w800))),
                ],
              ),
            ),
            if (standings.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No teams assigned to this group yet.', style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 12)),
              )
            else
              ...standings.asMap().entries.map((entry) {
                final rank = entry.key + 1;
                final s = entry.value;
                final qualResult = qualStatuses[s.teamId];
                final status = qualResult?.status ?? DynamicQualificationStatus.inContention;
                final isQualified = status == DynamicQualificationStatus.qualified;
                final isEliminated = status == DynamicQualificationStatus.eliminated;
                final statusColor = _statusColor(status);
                final isLast = entry.key == standings.length - 1;
                final nrrText = s.netRunRate >= 0
                    ? '+${s.netRunRate.toStringAsFixed(3)}'
                    : s.netRunRate.toStringAsFixed(3);
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    color: isQualified
                        ? const Color(0xFFF0FDF4).withValues(alpha: 0.65)
                        : (isEliminated
                            ? const Color(0xFFFEF2F2).withValues(alpha: 0.45)
                            : Colors.white),
                    border: isLast ? null : const Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: Row(
                          children: [
                            Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                color: isQualified ? const Color(0xFF009270) : const Color(0xFFE2E8F0),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Center(
                                child: Text(
                                  '$rank',
                                  style: TextStyle(
                                    color: isQualified ? Colors.white : const Color(0xFF475569),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                s.teamName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Tooltip(
                              message: status.explanation,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  status.shortLabel,
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w900,
                                    color: statusColor,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(flex: 1, child: Text('${s.matchesPlayed}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: Color(0xFF475569)))),
                      Expanded(flex: 1, child: Text('${s.won}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: Color(0xFF047857), fontWeight: FontWeight.w700))),
                      Expanded(flex: 1, child: Text('${s.lost}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)))),
                      Expanded(flex: 1, child: Text('${s.tied}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)))),
                      Expanded(flex: 1, child: Text('${s.noResult}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)))),
                      Expanded(flex: 2, child: Text('${s.points}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: Color(0xFF0F172A)))),
                      Expanded(
                        flex: 2,
                        child: Text(
                          nrrText,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: s.netRunRate >= 0 ? const Color(0xFF047857) : const Color(0xFFDC2626),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: const BoxDecoration(
                color: Color(0xFFF8FAFC),
                border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
              ),
              child: const Text(
                '• QUALIFIED: Qualification secured  • CHANCE: Can still qualify  • ELIMINATED: No remaining path',
                style: TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _statusColor(DynamicQualificationStatus status) {
    switch (status) {
      case DynamicQualificationStatus.qualified:
        return const Color(0xFF009270);
      case DynamicQualificationStatus.qualificationChance:
        return const Color(0xFF0284C7);
      case DynamicQualificationStatus.inContention:
        return const Color(0xFF64748B);
      case DynamicQualificationStatus.eliminated:
        return const Color(0xFFDC2626);
    }
  }

  // =========================================================================
  // TAB 4: TEAMS & SQUADS
  // =========================================================================
  Widget _buildTeamsTab(BuildContext context, MockDatabase db, Tournament tourn) {
    final tournTeams = db.teams.where((t) => t.tournamentId == tourn.id).toList();
    final canScore = db.hasTournamentScorerAccess(tourn.id);

    if (tournTeams.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.group_off, size: 48, color: GlassTokens.inkMuted),
              const SizedBox(height: 12),
              const Text('No teams added to this tournament yet.', style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 13, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              if (canScore)
                ElevatedButton.icon(
                  onPressed: () => _showAddTeamDialog(context, db, tourn),
                  icon: const Icon(Icons.add, size: 14),
                  label: const Text('Add First Team', style: TextStyle(fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF009270), foregroundColor: Colors.white),
                ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        // Teams Header Strip with Join (OTP) & Add Team Action
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Tournament Teams (${tournTeams.length})',
                  style: const TextStyle(color: Color(0xFF0F172A), fontSize: 14, fontWeight: FontWeight.w900),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _showJoinTeamWithOtpDialog(context, db, tourn),
                icon: const Icon(Icons.mark_email_read_outlined, size: 14, color: Color(0xFF047857)),
                label: const Text('Join Team (OTP)', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF047857))),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFA7F3D0)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              if (canScore) ...[
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: () => _showAddTeamDialog(context, db, tourn),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Add Team', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF009270),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ],
          ),
        ),

        // Responsive Natural-Height Team Cards (3 cols desktop, 2 cols tablet, 1 col mobile)
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final double w = constraints.maxWidth;
              final int cols = w >= 980 ? 3 : (w >= 640 ? 2 : 1);
              const double gap = 14;
              final double cardW = (w - 32 - gap * (cols - 1)) / cols;

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                child: Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: tournTeams.map((t) {
                    final squad = db.players.where((p) => p.teamId == t.id).toList();
                    final isReady = squad.length >= 2 &&
                        !squad.any((p) => p.fullName.trim().isEmpty || p.mobileNumber.trim().isEmpty);

                    return SizedBox(
                      width: cardW,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => _showTeamSquadSheet(context, db, t, squad),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Top Row: Team Logo, Name, Short Name, Edit/Delete
                                Row(
                                  children: [
                                    _buildTeamLogoBadge(t, size: 42),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            t.name,
                                            style: const TextStyle(
                                              color: Color(0xFF0F172A),
                                              fontSize: 15,
                                              fontWeight: FontWeight.w900,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 2),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF1F5F9),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              t.shortName,
                                              style: const TextStyle(
                                                color: Color(0xFF475569),
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (canScore) ...[
                                      Material(
                                        color: const Color(0xFFFFFBEB),
                                        borderRadius: BorderRadius.circular(8),
                                        child: InkWell(
                                          onTap: () => _showEditTeamDialog(context, db, t),
                                          borderRadius: BorderRadius.circular(8),
                                          child: const Padding(
                                            padding: EdgeInsets.all(7),
                                            child: Icon(Icons.edit_outlined, size: 17, color: Color(0xFFD97706)),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Material(
                                        color: const Color(0xFFFEF2F2),
                                        borderRadius: BorderRadius.circular(8),
                                        child: InkWell(
                                          onTap: () => _confirmDeleteTeam(context, db, t),
                                          borderRadius: BorderRadius.circular(8),
                                          child: const Padding(
                                            padding: EdgeInsets.all(7),
                                            child: Icon(Icons.delete_outline, size: 17, color: Color(0xFFEF4444)),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 12),

                                // Squad Preview Chips
                                if (squad.isEmpty)
                                  const Text(
                                    'No players in squad yet',
                                    style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12, fontWeight: FontWeight.w600),
                                  )
                                else
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      ...squad.take(4).map((p) => Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF8FAFC),
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(color: const Color(0xFFE2E8F0)),
                                            ),
                                            child: Text(
                                              p.fullName,
                                              style: const TextStyle(color: Color(0xFF334155), fontSize: 11, fontWeight: FontWeight.w700),
                                            ),
                                          )),
                                      if (squad.length > 4)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFEFF6FF),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            '+${squad.length - 4} more',
                                            style: const TextStyle(color: Color(0xFF1D4ED8), fontSize: 11, fontWeight: FontWeight.w800),
                                          ),
                                        ),
                                    ],
                                  ),
                                const SizedBox(height: 14),

                                // Bottom Row: Squad Status + View Squad CTA
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: isReady ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        isReady ? '${squad.length} Players Ready' : '${squad.length} Players (Need Phone)',
                                        style: TextStyle(
                                          color: isReady ? const Color(0xFF166534) : const Color(0xFFB45309),
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    IconButton(
                                      tooltip: 'Share Team Join Link',
                                      icon: const Icon(Icons.share_rounded, size: 17, color: Color(0xFF009270)),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      onPressed: () {
                                        final link =
                                            'https://cricpavilion-750c5.web.app/?teamJoin=${t.id}&tournId=${tourn.id}';
                                        Clipboard.setData(ClipboardData(text: link));
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            backgroundColor: const Color(0xFF009270),
                                            content: Text(
                                              'Join link copied for ${t.name}! Share with captain/players to add squad.',
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                    const SizedBox(width: 10),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          canScore ? 'Manage Squad' : 'View Squad',
                                          style: const TextStyle(
                                            color: Color(0xFF009270),
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(width: 3),
                                        const Icon(Icons.arrow_forward_rounded, size: 14, color: Color(0xFF009270)),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // =========================================================================
  // DIALOGS & BOTTOM SHEETS
  // =========================================================================

  void _showTeamSquadSheet(BuildContext context, MockDatabase db, Team team, List<Player> squad) {
    final canScore = db.hasTournamentScorerAccess(team.tournamentId);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: GlassTokens.bgLightBlue,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final currentSquad = db.players.where((p) => p.teamId == team.id).toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Team Header
                  Row(
                    children: [
                      _buildTeamLogoBadge(team, size: 38),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(team.name, style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 15, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                            Text('Public Squad Roster (${currentSquad.length} Players)', style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11)),
                          ],
                        ),
                      ),
                      if (canScore) ...[
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _showSendTeamInviteDialog(context, db, team);
                          },
                          icon: const Icon(Icons.send_to_mobile_rounded, size: 12, color: Color(0xFF047857)),
                          label: const Text('Invite', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF047857))),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: const Color(0xFFECFDF5),
                            side: const BorderSide(color: Color(0xFFA7F3D0)),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          ),
                        ),
                        const SizedBox(width: 6),
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _showAddPlayerDialog(context, db, team);
                          },
                          icon: const Icon(Icons.person_add, size: 12),
                          label: const Text('+ Player', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF009270),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          ),
                        ),
                      ],
                      IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close, color: GlassTokens.inkSecondary)),
                    ],
                  ),
                  const Divider(color: GlassTokens.glassHairline),

                  // Player List
                  Expanded(
                    child: currentSquad.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.person_off, size: 40, color: GlassTokens.inkMuted),
                                const SizedBox(height: 8),
                                const Text(
                                  'No players added to this squad yet.',
                                  style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 12),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Each team needs at least 2 players with full name & mobile number before scoring.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: GlassTokens.inkMuted, fontSize: 11),
                                ),
                                if (canScore) ...[
                                  const SizedBox(height: 12),
                                  ElevatedButton.icon(
                                    onPressed: () {
                                      Navigator.pop(ctx);
                                      _showAddPlayerDialog(context, db, team);
                                    },
                                    icon: const Icon(Icons.add, size: 14),
                                    label: const Text('Add First Player', style: TextStyle(fontWeight: FontWeight.bold)),
                                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF009270), foregroundColor: Colors.white),
                                  ),
                                ],
                              ],
                            ),
                          )
                        : ListView.separated(
                            itemCount: currentSquad.length,
                            separatorBuilder: (_, __) => const Divider(color: GlassTokens.glassHairline),
                            itemBuilder: (c, idx) {
                              final p = currentSquad[idx];
                              final hasPhone = p.mobileNumber.trim().isNotEmpty;

                              return ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: _buildPlayerPhotoAvatar(p, size: 38),
                                title: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        p.fullName,
                                        style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13, fontWeight: FontWeight.bold),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (p.isMobileVerified) ...[
                                      const SizedBox(width: 4),
                                      const Icon(Icons.verified, size: 13, color: Color(0xFF047857)),
                                    ],
                                  ],
                                ),
                                subtitle: Row(
                                  children: [
                                    Text(
                                      '${p.roleString} • ${p.permanentPlayerCode}',
                                      style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 10.5),
                                    ),
                                    if (canScore) ...[
                                      const SizedBox(width: 6),
                                      Icon(
                                        Icons.phone,
                                        size: 10,
                                        color: hasPhone ? const Color(0xFF047857) : const Color(0xFFD97706),
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        hasPhone ? p.mobileNumber : 'Missing Phone *',
                                        style: TextStyle(
                                          color: hasPhone ? const Color(0xFF047857) : const Color(0xFFD97706),
                                          fontSize: 10,
                                          fontWeight: hasPhone ? FontWeight.normal : FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                trailing: canScore
                                    ? Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            icon: const Icon(Icons.edit, size: 15, color: Color(0xFFD97706)),
                                            onPressed: () {
                                              Navigator.pop(ctx);
                                              _showEditPlayerDialog(context, db, p);
                                            },
                                          ),
                                          IconButton(
                                            icon: const Icon(Icons.delete_outline, size: 15, color: Colors.redAccent),
                                            onPressed: () {
                                              db.deletePlayer(p.id);
                                              setSheetState(() {});
                                            },
                                          ),
                                        ],
                                      )
                                    : null,
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showEditTournamentDialog(BuildContext context, MockDatabase db, Tournament tourn) {
    final nameCtrl = TextEditingController(text: tourn.name);
    final shortCtrl = TextEditingController(text: tourn.shortName);
    final locCtrl = TextEditingController(text: tourn.location);
    final oversCtrl = TextEditingController(text: '${tourn.overs}');
    final roomCtrl = TextEditingController(text: tourn.roomId);
    final pinCtrl = TextEditingController(text: tourn.passcode);
    int selectedOvers = tourn.overs;
    final presetOvers = [6, 10, 15, 20, 30, 50];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlg) {
          return AlertDialog(
            backgroundColor: GlassTokens.bgLightBlue,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: const [
                Icon(Icons.tune, color: Color(0xFFD97706), size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Edit Tournament Format',
                    style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 15, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                    decoration: const InputDecoration(
                      labelText: 'Tournament Full Name',
                      labelStyle: TextStyle(color: GlassTokens.inkSecondary),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: shortCtrl,
                          style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                          decoration: const InputDecoration(
                            labelText: 'Short Code (e.g. BPL)',
                            labelStyle: TextStyle(color: GlassTokens.inkSecondary),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: locCtrl,
                          style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                          decoration: const InputDecoration(
                            labelText: 'Ground / City',
                            labelStyle: TextStyle(color: GlassTokens.inkSecondary),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text('MATCH FORMAT (OVERS)', style: TextStyle(color: Color(0xFFD97706), fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.8)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: presetOvers.map((ov) {
                      final isSel = selectedOvers == ov;
                      return ChoiceChip(
                        label: Text(ov == 50 ? 'ODI (50)' : 'T$ov ($ov Ov)', style: TextStyle(color: isSel ? Colors.black : GlassTokens.inkSecondary, fontSize: 11, fontWeight: FontWeight.bold)),
                        selected: isSel,
                        selectedColor: Color(0xFFD97706),
                        backgroundColor: Colors.white,
                        onSelected: (_) {
                          setDlg(() {
                            selectedOvers = ov;
                            oversCtrl.text = '$ov';
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: oversCtrl,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                    decoration: const InputDecoration(
                      labelText: 'Custom Match Overs (type any number)',
                      labelStyle: TextStyle(color: GlassTokens.inkSecondary),
                      prefixIcon: Icon(Icons.timer, size: 16, color: Color(0xFFD97706)),
                    ),
                    onChanged: (val) {
                      final parsed = int.tryParse(val.trim());
                      if (parsed != null && parsed > 0) {
                        setDlg(() => selectedOvers = parsed);
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  const Text('SCORER ACCESS CREDENTIALS', style: TextStyle(color: Color(0xFF34D399), fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.8)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: roomCtrl,
                          style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                          decoration: const InputDecoration(
                            labelText: 'Room ID',
                            labelStyle: TextStyle(color: GlassTokens.inkSecondary),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: pinCtrl,
                          style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                          decoration: const InputDecoration(
                            labelText: 'Host PIN',
                            labelStyle: TextStyle(color: GlassTokens.inkSecondary),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: GlassTokens.inkSecondary))),
              ElevatedButton(
                onPressed: () {
                  final finalOvers = int.tryParse(oversCtrl.text.trim()) ?? selectedOvers;
                  if (finalOvers <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(backgroundColor: Colors.redAccent, content: Text('Please enter valid match overs (min 1)')),
                    );
                    return;
                  }

                  db.updateTournament(
                    tournamentId: tourn.id,
                    name: nameCtrl.text.trim(),
                    shortName: shortCtrl.text.trim(),
                    location: locCtrl.text.trim(),
                    overs: finalOvers,
                    roomId: roomCtrl.text.trim(),
                    passcode: pinCtrl.text.trim(),
                  );

                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: const Color(0xFF009270),
                      content: Text('Tournament format updated to $finalOvers Overs!'),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(backgroundColor: Color(0xFFD97706), foregroundColor: Colors.black),
                child: const Text('Save Changes', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showEditTeamDialog(BuildContext context, MockDatabase db, Team team) {
    final nameCtrl = TextEditingController(text: team.name);
    final shortCtrl = TextEditingController(text: team.shortName);
    final captainMobileCtrl = TextEditingController(text: team.ownerMobileNumber);
    final captainNameCtrl = TextEditingController(text: team.ownerName);
    bool captainMatched = team.ownerMobileNumber.length >= 10 && team.ownerName.isNotEmpty;
    Color selectedColor = team.primaryColor;

    final palette = [
      const Color(0xFF009270),
      const Color(0xFF059669),
      const Color(0xFF2563EB),
      const Color(0xFF7C3AED),
      const Color(0xFFD97706),
      const Color(0xFFDC2626),
      const Color(0xFF0D9488),
      const Color(0xFF9333EA),
      const Color(0xFFEA580C),
      const Color(0xFF10B981),
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlg) {
          return AlertDialog(
            backgroundColor: GlassTokens.bgLightBlue,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: selectedColor,
                  child: Text(
                    shortCtrl.text.isNotEmpty ? shortCtrl.text.substring(0, 1) : 'T',
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 8),
                const Text('Edit Team Details', style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 15, fontWeight: FontWeight.bold)),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                    decoration: const InputDecoration(labelText: 'Team Name', labelStyle: TextStyle(color: GlassTokens.inkSecondary)),
                    onChanged: (val) {
                      if (val.trim().isNotEmpty && shortCtrl.text.isEmpty) {
                        final parts = val.trim().split(' ');
                        final autoShort = parts.length > 1
                            ? '${parts.first[0]}${parts.last[0]}'.toUpperCase()
                            : (val.length >= 3 ? val.substring(0, 3).toUpperCase() : val.toUpperCase());
                        setDlg(() => shortCtrl.text = autoShort);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: shortCtrl,
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                    decoration: const InputDecoration(labelText: 'Short Code (e.g. KKR)', labelStyle: TextStyle(color: GlassTokens.inkSecondary)),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: captainMobileCtrl,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                    decoration: InputDecoration(
                      labelText: 'Captain Mobile Number (10-digit)',
                      labelStyle: const TextStyle(color: GlassTokens.inkSecondary),
                      suffixIcon: captainMatched
                          ? Container(
                              margin: const EdgeInsets.all(8),
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFD1FAE5),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'Registered',
                                style: TextStyle(color: Color(0xFF065F46), fontSize: 9.5, fontWeight: FontWeight.w800),
                              ),
                            )
                          : null,
                    ),
                    onChanged: (val) {
                      final norm = MockDatabase.normalizeMobile(val);
                      if (norm.length >= 10) {
                        final info = db.lookupRegisteredIdentityByMobile(val);
                        if (info != null) {
                          setDlg(() {
                            if (captainNameCtrl.text.trim().isEmpty || captainMatched) {
                              captainNameCtrl.text = info.name;
                            }
                            captainMatched = true;
                          });
                          return;
                        }
                        FirestoreDatabaseService.lookupPlayerByMobileInCloud(norm).then((cloudP) {
                          if (!context.mounted || cloudP == null) return;
                          if (MockDatabase.normalizeMobile(captainMobileCtrl.text) != norm) return;
                          if (!db.players.any((p) => p.id == cloudP.id)) {
                            db.players.add(cloudP);
                          }
                          final info2 = db.lookupRegisteredIdentityByMobile(norm);
                          if (info2 != null) {
                            setDlg(() {
                              if (captainNameCtrl.text.trim().isEmpty || captainMatched) {
                                captainNameCtrl.text = info2.name;
                              }
                              captainMatched = true;
                            });
                          }
                        });
                      } else if (captainMatched) {
                        setDlg(() => captainMatched = false);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: captainNameCtrl,
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                    decoration: const InputDecoration(
                      labelText: 'Captain Name (auto-fills if registered)',
                      labelStyle: TextStyle(color: GlassTokens.inkSecondary),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text('TEAM PRIMARY COLOR', style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 11, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: palette.map((c) {
                      final isSelected = selectedColor.toARGB32() == c.toARGB32();
                      return GestureDetector(
                        onTap: () => setDlg(() => selectedColor = c),
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected ? Colors.white : Colors.transparent,
                              width: 2.5,
                            ),
                            boxShadow: isSelected
                                ? [BoxShadow(color: c.withValues(alpha: 0.6), blurRadius: 8, spreadRadius: 1)]
                                : null,
                          ),
                          child: isSelected ? const Icon(Icons.check, size: 16, color: GlassTokens.inkPrimary) : null,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _confirmDeleteTeam(context, db, team);
                },
                child: const Text('Delete Team', style: TextStyle(color: Colors.redAccent)),
              ),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: GlassTokens.inkSecondary))),
              ElevatedButton(
                onPressed: () {
                  if (nameCtrl.text.trim().isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(backgroundColor: Colors.redAccent, content: Text('Team name cannot be empty!')),
                    );
                    return;
                  }

                  db.updateTeam(
                    teamId: team.id,
                    name: nameCtrl.text.trim(),
                    shortName: shortCtrl.text.trim().isNotEmpty ? shortCtrl.text.trim() : 'TEAM',
                    primaryColor: selectedColor,
                    ownerName: captainNameCtrl.text.trim(),
                    ownerMobileNumber: captainMobileCtrl.text.trim(),
                  );

                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: const Color(0xFF009270),
                      content: Text('Team "${nameCtrl.text.trim()}" updated successfully!'),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF34D399), foregroundColor: Colors.black),
                child: const Text('Save Team', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          );
        },
      ),
    );
  }

  void _confirmDeleteTournamentByCreator(
    BuildContext context,
    MockDatabase db,
    Tournament tourn,
  ) {
    if (!db.canCreatorDeleteTournament(tourn.id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.redAccent,
          content: Text('Tournament cannot be deleted once a match has started.'),
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.delete_forever_rounded, color: Color(0xFFDC2626), size: 22),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Delete Tournament?',
                style: TextStyle(color: Color(0xFF0F172A), fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Text(
          'Are you sure you want to permanently delete "${tourn.name}"? All its teams and scheduled fixtures will be removed.',
          style: const TextStyle(color: Color(0xFF475569), fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            onPressed: () {
              final ok = db.deleteTournamentByCreator(tourn.id);
              Navigator.pop(ctx);
              if (ok) {
                setState(() => _selectedTournamentId = null);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: const Color(0xFF009270),
                    content: Text('Tournament "${tourn.name}" deleted.'),
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete Tournament', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteTeam(BuildContext context, MockDatabase db, Team team) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: GlassTokens.bgLightBlue,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 22),
            SizedBox(width: 8),
            Text('Delete Team?', style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          'Are you sure you want to delete "${team.name}"? All associated squad players will also be removed.',
          style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 12),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: GlassTokens.inkSecondary))),
          ElevatedButton(
            onPressed: () {
              db.deleteTeam(team.id);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: Colors.redAccent,
                  content: Text('Team "${team.name}" deleted.'),
                ),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
            child: const Text('Delete', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showAddPlayerDialog(BuildContext context, MockDatabase db, Team team) {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    PlayerRole selectedRole = PlayerRole.batsman;
    String photoUrl = '';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlg) {
          return AlertDialog(
            backgroundColor: GlassTokens.bgLightBlue,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.person_add, color: Color(0xFF009270), size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Add Player to ${team.shortName}',
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 15, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ClipOval(
                        child: Container(
                          width: 48,
                          height: 48,
                          color: Colors.white,
                          child: photoUrl.startsWith('data:image')
                              ? Image.memory(base64Decode(photoUrl.split(',').last), width: 48, height: 48, fit: BoxFit.cover)
                              : const Icon(Icons.person_outline, color: Color(0xFF009270), size: 24),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await pickPlayerPhotoDataUrl();
                            if (picked != null && picked.isNotEmpty) {
                              setDlg(() => photoUrl = picked);
                            }
                          },
                          icon: const Icon(Icons.camera_alt_rounded, size: 15, color: Color(0xFF047857)),
                          label: Text(
                            photoUrl.isEmpty ? 'Upload Player Photo' : 'Change Photo',
                            style: const TextStyle(color: Color(0xFF047857), fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: const Color(0xFFECFDF5),
                            side: const BorderSide(color: Color(0xFFA7F3D0)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                    decoration: const InputDecoration(
                      labelText: 'Player Full Name *',
                      labelStyle: TextStyle(color: GlassTokens.inkSecondary),
                      hintText: 'e.g. Sourav Roy',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                    decoration: const InputDecoration(
                      labelText: 'Mobile Number * (Mandatory for Scoring)',
                      labelStyle: TextStyle(color: GlassTokens.inkSecondary),
                      hintText: 'e.g. 9876543210',
                      prefixIcon: Icon(Icons.phone, size: 16, color: Color(0xFF34D399)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('PLAYER ROLE', style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 11, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: [
                      PlayerRole.batsman,
                      PlayerRole.bowler,
                      PlayerRole.allRounder,
                      PlayerRole.wicketKeeper,
                    ].map((r) {
                      final isSel = selectedRole == r;
                      String label = 'Batter';
                      if (r == PlayerRole.bowler) label = 'Bowler';
                      if (r == PlayerRole.allRounder) label = 'All-Rounder';
                      if (r == PlayerRole.wicketKeeper) label = 'Wicketkeeper';

                      return ChoiceChip(
                        label: Text(label, style: TextStyle(color: isSel ? Colors.black : GlassTokens.inkSecondary, fontSize: 11, fontWeight: FontWeight.bold)),
                        selected: isSel,
                        selectedColor: const Color(0xFF34D399),
                        backgroundColor: Colors.white,
                        onSelected: (_) => setDlg(() => selectedRole = r),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: GlassTokens.inkSecondary))),
              ElevatedButton(
                onPressed: () {
                  final name = nameCtrl.text.trim();
                  final mobile = phoneCtrl.text.trim();
                  if (name.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(backgroundColor: Colors.redAccent, content: Text('Player name cannot be empty!')),
                    );
                    return;
                  }
                  if (mobile.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(backgroundColor: Colors.redAccent, content: Text('Mobile number is required for all squad players!')),
                    );
                    return;
                  }

                  db.addPlayerToTeam(
                    teamId: team.id,
                    fullName: name,
                    mobileNumber: mobile,
                    role: selectedRole,
                    photoUrl: photoUrl,
                  );

                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: const Color(0xFF009270),
                      content: Text('Player "$name" added to ${team.name}!'),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF34D399), foregroundColor: Colors.black),
                child: const Text('Add Player', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showEditPlayerDialog(BuildContext context, MockDatabase db, Player player) {
    final nameCtrl = TextEditingController(text: player.fullName);
    final phoneCtrl = TextEditingController(text: player.mobileNumber);
    PlayerRole selectedRole = player.role;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlg) {
          return AlertDialog(
            backgroundColor: GlassTokens.bgLightBlue,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: const [
                Icon(Icons.edit, color: Color(0xFFD97706), size: 20),
                SizedBox(width: 8),
                Text('Edit Player Details', style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 15, fontWeight: FontWeight.bold)),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                    decoration: const InputDecoration(
                      labelText: 'Player Full Name *',
                      labelStyle: TextStyle(color: GlassTokens.inkSecondary),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                    decoration: const InputDecoration(
                      labelText: 'Mobile Number *',
                      labelStyle: TextStyle(color: GlassTokens.inkSecondary),
                      prefixIcon: Icon(Icons.phone, size: 16, color: Color(0xFF34D399)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('PLAYER ROLE', style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 11, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: [
                      PlayerRole.batsman,
                      PlayerRole.bowler,
                      PlayerRole.allRounder,
                      PlayerRole.wicketKeeper,
                    ].map((r) {
                      final isSel = selectedRole == r;
                      String label = 'Batter';
                      if (r == PlayerRole.bowler) label = 'Bowler';
                      if (r == PlayerRole.allRounder) label = 'All-Rounder';
                      if (r == PlayerRole.wicketKeeper) label = 'Wicketkeeper';

                      return ChoiceChip(
                        label: Text(label, style: TextStyle(color: isSel ? Colors.black : GlassTokens.inkSecondary, fontSize: 11, fontWeight: FontWeight.bold)),
                        selected: isSel,
                        selectedColor: Color(0xFFD97706),
                        backgroundColor: Colors.white,
                        onSelected: (_) => setDlg(() => selectedRole = r),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  db.deletePlayer(player.id);
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: Colors.redAccent,
                      content: Text('Player "${player.fullName}" removed.'),
                    ),
                  );
                },
                child: const Text('Remove Player', style: TextStyle(color: Colors.redAccent)),
              ),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: GlassTokens.inkSecondary))),
              ElevatedButton(
                onPressed: () {
                  final name = nameCtrl.text.trim();
                  final mobile = phoneCtrl.text.trim();
                  if (name.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(backgroundColor: Colors.redAccent, content: Text('Player name cannot be empty!')),
                    );
                    return;
                  }

                  db.updatePlayer(
                    playerId: player.id,
                    fullName: name,
                    mobileNumber: mobile,
                    role: selectedRole,
                  );

                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: const Color(0xFF009270),
                      content: Text('Player "$name" updated successfully!'),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF34D399), foregroundColor: Colors.black),
                child: const Text('Save Player', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          );
        },
      ),
    );
  }

  void _confirmDeleteScheduledMatch(BuildContext context, MockDatabase db, MatchModel match) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Scheduled Match?', style: TextStyle(color: Color(0xFF0F172A), fontSize: 16, fontWeight: FontWeight.w900)),
        content: Text(
          'Remove "${match.stage}" from the tournament fixtures? This cannot be undone.',
          style: const TextStyle(color: Color(0xFF475569), fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final ok = db.deleteTournamentMatch(match.id);
              Navigator.pop(ctx);
              if (ok) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Scheduled match deleted.')),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
            child: const Text('Delete', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  void _showScheduleMatchDialog(
    BuildContext context,
    MockDatabase db,
    Tournament tourn, {
    MatchModel? existingMatch,
    TournamentGroupConfig? group,
  }) {
    final tournTeams = db.teams.where((t) => t.tournamentId == tourn.id).toList();
    if (tournTeams.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFFDC2626),
          content: Text('At least 2 teams are needed in the tournament to schedule a match.'),
        ),
      );
      return;
    }

    final groupTeamIds = group?.teamIds ?? const <String>[];
    final preferredTeams = groupTeamIds.length >= 2
        ? tournTeams.where((t) => groupTeamIds.contains(t.id)).toList()
        : tournTeams;
    final defaultPool = preferredTeams.length >= 2 ? preferredTeams : tournTeams;

    final thisGroupOnly = group != null
        ? db.matches
            .where((m) =>
                m.tournamentId == tourn.id &&
                m.id != existingMatch?.id &&
                m.groupId == group.id)
            .toList()
        : <MatchModel>[];
    final existingPoolMatches = thisGroupOnly.isNotEmpty
        ? thisGroupOnly
        : db.matches
            .where((m) =>
                m.tournamentId == tourn.id &&
                m.id != existingMatch?.id &&
                (group == null || m.groupId == group.id || m.groupId.isEmpty))
            .toList();

    final int nextNum = (group != null
            ? db.matches
                .where((m) => m.tournamentId == tourn.id && m.groupId == group.id)
                .length
            : db.matches.where((m) => m.tournamentId == tourn.id).length) +
        1;

    String modeA = (existingMatch != null &&
            existingMatch.teamAId.isEmpty &&
            existingMatch.sourceA.isNotEmpty)
        ? 'ref'
        : 'team';
    String modeB = (existingMatch != null &&
            existingMatch.teamBId.isEmpty &&
            existingMatch.sourceB.isNotEmpty)
        ? 'ref'
        : 'team';

    String teamAId = existingMatch != null && tournTeams.any((t) => t.id == existingMatch.teamAId)
        ? existingMatch.teamAId
        : defaultPool[0].id;
    String teamBId = existingMatch != null && tournTeams.any((t) => t.id == existingMatch.teamBId)
        ? existingMatch.teamBId
        : defaultPool[1].id;
    String sourceA = existingMatch?.sourceA ?? '';
    String sourceB = existingMatch?.sourceB ?? '';
    final hasValidRefA = existingPoolMatches.any(
      (m) => 'Winner of ${m.id}' == sourceA || 'Loser of ${m.id}' == sourceA,
    );
    if ((sourceA.isEmpty || (modeA == 'ref' && !hasValidRefA)) &&
        existingPoolMatches.isNotEmpty) {
      final prefixA = sourceA.startsWith('Loser of ') ? 'Loser' : 'Winner';
      sourceA = '$prefixA of ${existingPoolMatches.first.id}';
    }
    final hasValidRefB = existingPoolMatches.any(
      (m) => 'Winner of ${m.id}' == sourceB || 'Loser of ${m.id}' == sourceB,
    );
    if ((sourceB.isEmpty || (modeB == 'ref' && !hasValidRefB)) &&
        existingPoolMatches.isNotEmpty) {
      final fallbackMatch = existingPoolMatches.length >= 2
          ? existingPoolMatches[1]
          : existingPoolMatches.first;
      final prefixB = sourceB.startsWith('Winner of ')
          ? 'Winner'
          : (sourceB.startsWith('Loser of ')
              ? 'Loser'
              : (existingPoolMatches.length >= 2 ? 'Winner' : 'Loser'));
      sourceB = '$prefixB of ${fallbackMatch.id}';
    }

    final stageController = TextEditingController(
      text: existingMatch?.stage ??
          (group != null ? '${group.name} Match $nextNum' : '${tourn.shortName} Match $nextNum'),
    );
    final venueController = TextEditingController(
      text: existingMatch?.venue ?? tourn.location,
    );
    int matchOvers = existingMatch?.overs ?? tourn.overs;
    final oversController = TextEditingController(text: '$matchOvers');
    final presetOvers = [6, 10, 15, 20, 30, 50];
    DateTime scheduledDateTime = existingMatch?.dateTime ?? DateTime.now().add(const Duration(hours: 2));
    bool winnerQualifiesForKnockout = existingMatch?.winnerQualifiesForKnockout ?? false;
    bool loserEliminatedInGroup = existingMatch?.loserEliminatedInGroup ?? false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlg) {
          return AlertDialog(
            backgroundColor: GlassTokens.bgLightBlue,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.calendar_month, color: Color(0xFF34D399), size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    existingMatch != null ? 'Edit Scheduled Match' : 'Schedule Tournament Match',
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 15, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (existingPoolMatches.isNotEmpty) ...[
                    Row(
                      children: [
                        ChoiceChip(
                          label: const Text('Fixed Team A', style: TextStyle(fontSize: 10.5)),
                          selected: modeA == 'team',
                          onSelected: (_) => setDlg(() => modeA = 'team'),
                        ),
                        const SizedBox(width: 6),
                        ChoiceChip(
                          label: const Text('Winner / Loser of Match', style: TextStyle(fontSize: 10.5)),
                          selected: modeA == 'ref',
                          onSelected: (_) => setDlg(() => modeA = 'ref'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                  ],
                  if (modeA == 'team')
                    DropdownButtonFormField<String>(
                      value: teamAId,
                      isExpanded: true,
                      isDense: true,
                      dropdownColor: Colors.white,
                      style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                      decoration: const InputDecoration(labelText: 'Team A', labelStyle: TextStyle(color: GlassTokens.inkSecondary)),
                      items: tournTeams.map((t) => DropdownMenuItem(value: t.id, child: Text(t.name, overflow: TextOverflow.ellipsis))).toList(),
                      onChanged: (val) => setDlg(() => teamAId = val!),
                    )
                  else
                    DropdownButtonFormField<String>(
                      value: existingPoolMatches.any((m) =>
                              'Winner of ${m.id}' == sourceA ||
                              'Loser of ${m.id}' == sourceA)
                          ? sourceA
                          : 'Winner of ${existingPoolMatches.first.id}',
                      isExpanded: true,
                      isDense: true,
                      dropdownColor: Colors.white,
                      style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 12.5),
                      decoration: const InputDecoration(labelText: 'Team 1 (Winner / Loser of Match)', labelStyle: TextStyle(color: GlassTokens.inkSecondary)),
                      items: existingPoolMatches.asMap().entries.expand((e) {
                        final idx = e.key + 1;
                        final pm = e.value;
                        final pA = db.getTeam(pm.teamAId)?.shortName ?? 'TBD';
                        final pB = db.getTeam(pm.teamBId)?.shortName ?? 'TBD';
                        return [
                          DropdownMenuItem(
                            value: 'Winner of ${pm.id}',
                            child: Text('Winner of M$idx ($pA vs $pB)', overflow: TextOverflow.ellipsis),
                          ),
                          DropdownMenuItem(
                            value: 'Loser of ${pm.id}',
                            child: Text('Loser of M$idx ($pA vs $pB)', overflow: TextOverflow.ellipsis),
                          ),
                        ];
                      }).toList(),
                      onChanged: (val) => setDlg(() => sourceA = val ?? ''),
                    ),
                  const SizedBox(height: 10),
                  if (existingPoolMatches.isNotEmpty) ...[
                    Row(
                      children: [
                        ChoiceChip(
                          label: const Text('Fixed Team B', style: TextStyle(fontSize: 10.5)),
                          selected: modeB == 'team',
                          onSelected: (_) => setDlg(() => modeB = 'team'),
                        ),
                        const SizedBox(width: 6),
                        ChoiceChip(
                          label: const Text('Winner / Loser of Match', style: TextStyle(fontSize: 10.5)),
                          selected: modeB == 'ref',
                          onSelected: (_) => setDlg(() => modeB = 'ref'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                  ],
                  if (modeB == 'team')
                    DropdownButtonFormField<String>(
                      value: teamBId,
                      isExpanded: true,
                      isDense: true,
                      dropdownColor: Colors.white,
                      style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                      decoration: const InputDecoration(labelText: 'Team B', labelStyle: TextStyle(color: GlassTokens.inkSecondary)),
                      items: tournTeams.map((t) => DropdownMenuItem(value: t.id, child: Text(t.name, overflow: TextOverflow.ellipsis))).toList(),
                      onChanged: (val) => setDlg(() => teamBId = val!),
                    )
                  else
                    DropdownButtonFormField<String>(
                      value: existingPoolMatches.any((m) =>
                              'Winner of ${m.id}' == sourceB ||
                              'Loser of ${m.id}' == sourceB)
                          ? sourceB
                          : 'Winner of ${existingPoolMatches.first.id}',
                      isExpanded: true,
                      isDense: true,
                      dropdownColor: Colors.white,
                      style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 12.5),
                      decoration: const InputDecoration(labelText: 'Team 2 (Winner / Loser of Match)', labelStyle: TextStyle(color: GlassTokens.inkSecondary)),
                      items: existingPoolMatches.asMap().entries.expand((e) {
                        final idx = e.key + 1;
                        final pm = e.value;
                        final pA = db.getTeam(pm.teamAId)?.shortName ?? 'TBD';
                        final pB = db.getTeam(pm.teamBId)?.shortName ?? 'TBD';
                        return [
                          DropdownMenuItem(
                            value: 'Winner of ${pm.id}',
                            child: Text('Winner of M$idx ($pA vs $pB)', overflow: TextOverflow.ellipsis),
                          ),
                          DropdownMenuItem(
                            value: 'Loser of ${pm.id}',
                            child: Text('Loser of M$idx ($pA vs $pB)', overflow: TextOverflow.ellipsis),
                          ),
                        ];
                      }).toList(),
                      onChanged: (val) => setDlg(() => sourceB = val ?? ''),
                    ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: stageController,
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                    decoration: const InputDecoration(labelText: 'Match Stage / Number', labelStyle: TextStyle(color: GlassTokens.inkSecondary)),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: venueController,
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                    decoration: const InputDecoration(labelText: 'Ground / Venue', labelStyle: TextStyle(color: GlassTokens.inkSecondary)),
                  ),
                  const SizedBox(height: 12),
                  const Text('MATCH DATE & TIMING', style: TextStyle(color: Color(0xFF009270), fontSize: 11, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: scheduledDateTime,
                              firstDate: DateTime(2024),
                              lastDate: DateTime(2030),
                            );
                            if (picked != null) {
                              setDlg(() {
                                scheduledDateTime = DateTime(
                                  picked.year,
                                  picked.month,
                                  picked.day,
                                  scheduledDateTime.hour,
                                  scheduledDateTime.minute,
                                );
                              });
                            }
                          },
                          icon: const Icon(Icons.calendar_today, size: 14),
                          label: Text(
                            DateFormat('d MMM yyyy').format(scheduledDateTime),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: GlassTokens.inkPrimary,
                            backgroundColor: Colors.white,
                            side: const BorderSide(color: GlassTokens.glassHairline),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showTimePicker(
                              context: context,
                              initialTime: TimeOfDay.fromDateTime(scheduledDateTime),
                            );
                            if (picked != null) {
                              setDlg(() {
                                scheduledDateTime = DateTime(
                                  scheduledDateTime.year,
                                  scheduledDateTime.month,
                                  scheduledDateTime.day,
                                  picked.hour,
                                  picked.minute,
                                );
                              });
                            }
                          },
                          icon: const Icon(Icons.access_time, size: 14),
                          label: Text(
                            DateFormat('h:mm a').format(scheduledDateTime),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: GlassTokens.inkPrimary,
                            backgroundColor: Colors.white,
                            side: const BorderSide(color: GlassTokens.glassHairline),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('MATCH OVERS', style: TextStyle(color: Color(0xFFD97706), fontSize: 11, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: presetOvers.map((ov) {
                      final isSel = matchOvers == ov;
                      return ChoiceChip(
                        label: Text(ov == 50 ? 'ODI (50)' : 'T$ov ($ov Ov)', style: TextStyle(color: isSel ? Colors.black : GlassTokens.inkSecondary, fontSize: 10, fontWeight: FontWeight.bold)),
                        selected: isSel,
                        selectedColor: Color(0xFFD97706),
                        backgroundColor: Colors.white,
                        onSelected: (_) {
                          setDlg(() {
                            matchOvers = ov;
                            oversController.text = '$ov';
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: oversController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                    decoration: const InputDecoration(
                      labelText: 'Custom Overs',
                      labelStyle: TextStyle(color: GlassTokens.inkSecondary),
                      prefixIcon: Icon(Icons.timer, size: 16, color: Color(0xFFD97706)),
                    ),
                    onChanged: (val) {
                      final parsed = int.tryParse(val.trim());
                      if (parsed != null && parsed > 0) {
                        setDlg(() => matchOvers = parsed);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeColor: const Color(0xFF059669),
                    title: const Text(
                      'Winner qualifies for Knockout Stage',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: GlassTokens.inkPrimary),
                    ),
                    subtitle: const Text(
                      'Automatically marks match winner QUALIFIED on completion',
                      style: TextStyle(fontSize: 10, color: GlassTokens.inkSecondary),
                    ),
                    value: winnerQualifiesForKnockout,
                    onChanged: (v) => setDlg(() => winnerQualifiesForKnockout = v ?? false),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeColor: Colors.redAccent,
                    title: const Text(
                      'Loser is Eliminated',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: GlassTokens.inkPrimary),
                    ),
                    subtitle: const Text(
                      'Automatically marks match loser ELIMINATED on completion',
                      style: TextStyle(fontSize: 10, color: GlassTokens.inkSecondary),
                    ),
                    value: loserEliminatedInGroup,
                    onChanged: (v) => setDlg(() => loserEliminatedInGroup = v ?? false),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: GlassTokens.inkSecondary))),
              ElevatedButton(
                onPressed: () {
                  final String finalTeamA = modeA == 'team' ? teamAId : '';
                  final String finalTeamB = modeB == 'team' ? teamBId : '';
                  final String finalSrcA = modeA == 'ref' ? sourceA : '';
                  final String finalSrcB = modeB == 'ref' ? sourceB : '';

                  if (modeA == 'team' && modeB == 'team' && finalTeamA == finalTeamB) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(backgroundColor: Colors.redAccent, content: Text('Team A and Team B cannot be identical!')),
                    );
                    return;
                  }
                  if (modeA == 'ref' && modeB == 'ref' && finalSrcA == finalSrcB) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(backgroundColor: Colors.redAccent, content: Text('Participant A and Participant B cannot be identical!')),
                    );
                    return;
                  }

                  final finalOvers = int.tryParse(oversController.text.trim()) ?? matchOvers;

                  if (existingMatch != null) {
                    db.updateTournamentMatch(
                      matchId: existingMatch.id,
                      teamAId: finalTeamA,
                      teamBId: finalTeamB,
                      stage: stageController.text,
                      venue: venueController.text,
                      dateTime: scheduledDateTime,
                      overs: finalOvers,
                      winnerQualifiesForKnockout: winnerQualifiesForKnockout,
                      loserEliminatedInGroup: loserEliminatedInGroup,
                      sourceA: finalSrcA,
                      sourceB: finalSrcB,
                    );
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        backgroundColor: Color(0xFF009270),
                        content: Text('Scheduled match updated!'),
                      ),
                    );
                  } else {
                    db.scheduleMatchForTournament(
                      tournamentId: tourn.id,
                      teamAId: finalTeamA,
                      teamBId: finalTeamB,
                      venue: venueController.text,
                      dateTime: scheduledDateTime,
                      overs: finalOvers,
                      stage: stageController.text,
                      groupId: group?.id ?? '',
                      winnerQualifiesForKnockout: winnerQualifiesForKnockout,
                      loserEliminatedInGroup: loserEliminatedInGroup,
                      sourceA: finalSrcA,
                      sourceB: finalSrcB,
                    );

                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: const Color(0xFF009270),
                        content: Text('Match scheduled ($finalOvers Ov)! Scorer Room PIN: ${tourn.passcode}'),
                      ),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF34D399), foregroundColor: Colors.black),
                child: Text(existingMatch != null ? 'Save Changes' : 'Schedule Match', style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showAddTeamDialog(BuildContext context, MockDatabase db, Tournament tourn) {
    final nameCtrl = TextEditingController();
    final shortCtrl = TextEditingController();
    final captainMobileCtrl = TextEditingController();
    final captainNameCtrl = TextEditingController();
    String teamLogoUrl = '';
    bool captainMatched = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dlgCtx, setDlg) => AlertDialog(
          backgroundColor: GlassTokens.bgLightBlue,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Add Team to Tournament', style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 15, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 46,
                        height: 46,
                        color: Colors.white,
                        child: teamLogoUrl.startsWith('data:image')
                            ? Image.memory(base64Decode(teamLogoUrl.split(',').last), width: 46, height: 46, fit: BoxFit.cover)
                            : const Icon(Icons.shield_outlined, color: Color(0xFF009270), size: 22),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await pickPlayerPhotoDataUrl();
                          if (picked != null && picked.isNotEmpty) {
                            setDlg(() => teamLogoUrl = picked);
                          }
                        },
                        icon: const Icon(Icons.upload_rounded, size: 15, color: Color(0xFF047857)),
                        label: Text(
                          teamLogoUrl.isEmpty ? 'Upload Team Logo' : 'Change Logo',
                          style: const TextStyle(color: Color(0xFF047857), fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                  decoration: const InputDecoration(labelText: 'Team Full Name (e.g. Siliguri Strikers)', labelStyle: TextStyle(color: GlassTokens.inkSecondary)),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: shortCtrl,
                  style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                  decoration: const InputDecoration(labelText: 'Short Code (e.g. SS)', labelStyle: TextStyle(color: GlassTokens.inkSecondary)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: captainMobileCtrl,
                  keyboardType: TextInputType.phone,
                  style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: 'Captain Mobile Number (10-digit)',
                    labelStyle: const TextStyle(color: GlassTokens.inkSecondary),
                    suffixIcon: captainMatched
                        ? Container(
                            margin: const EdgeInsets.all(8),
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD1FAE5),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Registered',
                              style: TextStyle(color: Color(0xFF065F46), fontSize: 9.5, fontWeight: FontWeight.w800),
                            ),
                          )
                        : null,
                  ),
                  onChanged: (val) {
                    final norm = MockDatabase.normalizeMobile(val);
                    if (norm.length >= 10) {
                      final info = db.lookupRegisteredIdentityByMobile(val);
                      if (info != null) {
                        setDlg(() {
                          if (captainNameCtrl.text.trim().isEmpty || captainMatched) {
                            captainNameCtrl.text = info.name;
                          }
                          captainMatched = true;
                        });
                        return;
                      }
                      FirestoreDatabaseService.lookupPlayerByMobileInCloud(norm).then((cloudP) {
                        if (!dlgCtx.mounted || cloudP == null) return;
                        if (MockDatabase.normalizeMobile(captainMobileCtrl.text) != norm) return;
                        if (!db.players.any((p) => p.id == cloudP.id)) {
                          db.players.add(cloudP);
                        }
                        final info2 = db.lookupRegisteredIdentityByMobile(norm);
                        if (info2 != null) {
                          setDlg(() {
                            if (captainNameCtrl.text.trim().isEmpty || captainMatched) {
                              captainNameCtrl.text = info2.name;
                            }
                            captainMatched = true;
                          });
                        }
                      });
                    } else if (captainMatched) {
                      setDlg(() => captainMatched = false);
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: captainNameCtrl,
                  style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                  decoration: const InputDecoration(
                    labelText: 'Captain Name (auto-fills if registered)',
                    labelStyle: TextStyle(color: GlassTokens.inkSecondary),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: GlassTokens.inkSecondary))),
            ElevatedButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) return;
                final added = db.addTeamToTournament(
                  tournamentId: tourn.id,
                  name: nameCtrl.text.trim(),
                  shortName: shortCtrl.text.trim().isNotEmpty ? shortCtrl.text.trim() : 'TEAM',
                  logoUrl: teamLogoUrl,
                  captainName: captainNameCtrl.text.trim(),
                  captainMobile: captainMobileCtrl.text.trim(),
                );
                final joinLink =
                    'https://cricpavilion-750c5.web.app/?teamJoin=${added.id}&tournId=${tourn.id}';
                Clipboard.setData(ClipboardData(text: joinLink));
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: const Color(0xFF009270),
                    duration: const Duration(seconds: 5),
                    content: Text(
                      'Team "${added.name}" added! Team & Player Join Link copied to clipboard.',
                    ),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF009270), foregroundColor: Colors.white),
              child: const Text('Add Team', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _showUnlockDialog(BuildContext context, MockDatabase db, Tournament tourn, {MatchModel? targetMatch}) {
    final roomController = TextEditingController(text: tourn.roomId.isNotEmpty ? tourn.roomId : tourn.id);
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
                Text('Unlock Tournament Scorer Mode', style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 15, fontWeight: FontWeight.bold)),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Enter the Tournament ID/Room ID and Passcode PIN set by the tournament organizer to unlock full ball-by-ball scoring control for all matches in ${tourn.name}.',
                  style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: roomController,
                  style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: 'Tournament / Room ID',
                    labelStyle: const TextStyle(color: GlassTokens.inkSecondary),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: passController,
                  obscureText: true,
                  style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: 'Host Passcode / PIN',
                    labelStyle: const TextStyle(color: GlassTokens.inkSecondary),
                    hintText: 'Enter Host PIN',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                if (errorMessage != null) ...[
                  const SizedBox(height: 8),
                  Text(errorMessage!, style: const TextStyle(color: Colors.redAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                ],
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: GlassTokens.inkSecondary))),
              ElevatedButton(
                onPressed: () {
                  final ok = db.unlockTournamentScoring(
                    tournamentIdOrRoomId: roomController.text,
                    passcode: passController.text,
                  );
                  if (ok) {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: const Color(0xFF009270),
                        content: Text('Scoring access unlocked for ${tourn.name}!'),
                      ),
                    );
                    if (targetMatch != null && db.areTeamsReadyForScoring(targetMatch.teamAId, targetMatch.teamBId)) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ScorerScreen(initialMatchId: targetMatch.id),
                        ),
                      );
                    }
                  } else {
                    setDialogState(() => errorMessage = 'Invalid Tournament ID or Passcode PIN.');
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF34D399), foregroundColor: Colors.black),
                child: const Text('Unlock Scoring', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          );
        },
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

  Widget _buildTeamLogoBadge(Team team, {double size = 36}) {
    final short = team.shortName.isNotEmpty ? team.shortName.substring(0, min(2, team.shortName.length)) : 'T';
    Widget fallback() => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: team.primaryColor, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Text(
            short,
            style: TextStyle(color: Colors.white, fontSize: size * 0.34, fontWeight: FontWeight.w900),
          ),
        );

    final logo = team.logoUrl.trim();
    if (logo.startsWith('data:image')) {
      final bytes = _decodeCachedBase64(logo);
      if (bytes != null) {
        return ClipOval(
          child: Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => fallback(),
          ),
        );
      }
      return fallback();
    }
    if (logo.isNotEmpty && !logo.contains('unsplash.com/photo-1589487391730')) {
      return ClipOval(
        child: Image.network(
          logo,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => fallback(),
        ),
      );
    }
    return fallback();
  }

  Widget _buildPlayerPhotoAvatar(Player p, {double size = 36}) {
    final initial = p.fullName.trim().isNotEmpty ? p.fullName.trim()[0].toUpperCase() : 'P';
    Widget fallback() => CircleAvatar(
          radius: size / 2,
          backgroundColor: const Color(0xFFECFDF5),
          child: Text(
            initial,
            style: TextStyle(color: const Color(0xFF047857), fontSize: size * 0.4, fontWeight: FontWeight.w800),
          ),
        );

    final photo = p.photoUrl.trim();
    if (photo.startsWith('data:image')) {
      final bytes = _decodeCachedBase64(photo);
      if (bytes != null) {
        return ClipOval(
          child: Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => fallback(),
          ),
        );
      }
      return fallback();
    }
    if (photo.isNotEmpty) {
      return ClipOval(
        child: Image.network(photo, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback()),
      );
    }
    return fallback();
  }

  void _showSendTeamInviteDialog(BuildContext context, MockDatabase db, Team team) {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    PlayerRole selectedRole = PlayerRole.allRounder;
    String? errorMsg;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dlgCtx, setDlg) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Row(
            children: [
              const Icon(Icons.send_to_mobile_rounded, color: Color(0xFF009270), size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Invite Player to ${team.shortName}',
                  style: const TextStyle(color: Color(0xFF0F172A), fontSize: 16, fontWeight: FontWeight.w800),
                  overflow: TextOverflow.ellipsis,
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
                  'Send an invitation to a player’s mobile number. They will verify their number via OTP to join this team’s public squad.',
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Player Full Name *',
                    hintText: 'e.g. Virat Das',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: '10-Digit Mobile Number *',
                    hintText: 'e.g. 9876543210',
                    prefixIcon: Icon(Icons.phone, size: 16, color: Color(0xFF009270)),
                  ),
                ),
                const SizedBox(height: 12),
                const Text('PLAYER ROLE', style: TextStyle(color: Color(0xFF64748B), fontSize: 11, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    PlayerRole.batsman,
                    PlayerRole.bowler,
                    PlayerRole.allRounder,
                    PlayerRole.wicketKeeper,
                  ].map((r) {
                    final isSel = selectedRole == r;
                    final label = r == PlayerRole.bowler
                        ? 'Bowler'
                        : (r == PlayerRole.allRounder
                            ? 'All-Rounder'
                            : (r == PlayerRole.wicketKeeper ? 'Wicketkeeper' : 'Batter'));
                    return ChoiceChip(
                      label: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: isSel ? Colors.white : const Color(0xFF0F172A))),
                      selected: isSel,
                      selectedColor: const Color(0xFF009270),
                      backgroundColor: const Color(0xFFF1F5F9),
                      onSelected: (_) => setDlg(() => selectedRole = r),
                    );
                  }).toList(),
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 8),
                  Text(errorMsg!, style: const TextStyle(color: Colors.redAccent, fontSize: 11.5, fontWeight: FontWeight.w700)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton.icon(
              onPressed: () {
                final norm = MockDatabase.normalizeMobile(phoneCtrl.text.trim());
                if (nameCtrl.text.trim().isEmpty || norm.length != 10) {
                  setDlg(() => errorMsg = 'Enter player name and a valid 10-digit mobile number.');
                  return;
                }
                final invite = db.sendTeamInvitation(
                  tournamentId: team.tournamentId,
                  teamId: team.id,
                  invitedMobile: norm,
                  invitedPlayerName: nameCtrl.text.trim(),
                  role: selectedRole,
                );
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: const Color(0xFF009270),
                    content: Text('Invite ${invite.inviteCode} sent to ${invite.invitedPlayerName} (+91 $norm)!'),
                  ),
                );
              },
              icon: const Icon(Icons.send_rounded, size: 15),
              label: const Text('Send Invite', style: TextStyle(fontWeight: FontWeight.w800)),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF009270), foregroundColor: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  void _showJoinTeamWithOtpDialog(BuildContext context, MockDatabase db, Tournament tourn) {
    final phoneCtrl = TextEditingController();
    final otpCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    TeamInvitation? matchedInvite;
    bool otpSent = false;
    bool isBusy = false;
    String photoUrl = '';
    String? errorMsg;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dlgCtx, setDlg) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Row(
            children: [
              Icon(Icons.verified_user_rounded, color: Color(0xFF009270), size: 22),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Join Team via Mobile OTP',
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
                Text(
                  'Enter the 10-digit mobile number invited to a team in ${tourn.name} and verify with OTP to join the squad.',
                  style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  enabled: !otpSent,
                  decoration: const InputDecoration(
                    labelText: 'Invited 10-Digit Mobile Number *',
                    hintText: 'e.g. 9876543210',
                    prefixIcon: Icon(Icons.phone, size: 16, color: Color(0xFF009270)),
                  ),
                ),
                if (matchedInvite != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFA7F3D0)),
                    ),
                    child: Text(
                      'Invite Found: ${matchedInvite!.teamName} (${matchedInvite!.inviteCode}) • ${matchedInvite!.invitedPlayerName}',
                      style: const TextStyle(color: Color(0xFF047857), fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
                if (otpSent) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Your Full Name',
                      hintText: 'Confirm your name',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: otpCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: const InputDecoration(
                      labelText: '6-Digit Verification OTP *',
                      hintText: 'Enter OTP',
                      prefixIcon: Icon(Icons.lock_outline, size: 16, color: Color(0xFF009270)),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await pickPlayerPhotoDataUrl();
                      if (picked != null && picked.isNotEmpty) {
                        setDlg(() => photoUrl = picked);
                      }
                    },
                    icon: const Icon(Icons.camera_alt_rounded, size: 15, color: Color(0xFF047857)),
                    label: Text(
                      photoUrl.isEmpty ? 'Upload Your Photo (Optional)' : 'Photo Ready ✓',
                      style: const TextStyle(color: Color(0xFF047857), fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
                if (errorMsg != null) ...[
                  const SizedBox(height: 8),
                  Text(errorMsg!, style: const TextStyle(color: Colors.redAccent, fontSize: 11.5, fontWeight: FontWeight.w700)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            if (!otpSent)
              ElevatedButton(
                onPressed: isBusy
                    ? null
                    : () async {
                        final norm = MockDatabase.normalizeMobile(phoneCtrl.text.trim());
                        if (norm.length != 10) {
                          setDlg(() => errorMsg = 'Please enter a valid 10-digit mobile number.');
                          return;
                        }
                        final inv = db.teamInvitations
                            .where((i) =>
                                i.tournamentId == tourn.id &&
                                i.status == TeamInviteStatus.pending &&
                                MockDatabase.normalizeMobile(i.invitedMobile) == norm)
                            .firstOrNull;
                        if (inv == null) {
                          setDlg(() => errorMsg = 'No pending team invitation found for +91 $norm in this tournament.');
                          return;
                        }
                        setDlg(() {
                          isBusy = true;
                          errorMsg = null;
                          matchedInvite = inv;
                          nameCtrl.text = inv.invitedPlayerName;
                        });
                        db.sendMobileOtp(norm);
                        await GoogleAuthService.sendPhoneVerificationOtp(norm);
                        setDlg(() {
                          isBusy = false;
                          otpSent = true;
                        });
                      },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF009270), foregroundColor: Colors.white),
                child: Text(isBusy ? 'Sending OTP...' : 'Find Invite & Send OTP', style: const TextStyle(fontWeight: FontWeight.w800)),
              )
            else
              ElevatedButton(
                onPressed: () {
                  if (matchedInvite == null) return;
                  final ok = db.acceptTeamInvitationWithOtp(
                    invitationId: matchedInvite!.id,
                    mobileNumber: phoneCtrl.text.trim(),
                    otp: otpCtrl.text.trim(),
                    playerName: nameCtrl.text.trim(),
                    photoUrl: photoUrl,
                  );
                  if (!ok) {
                    setDlg(() => errorMsg = 'Invalid OTP. Please check and try again.');
                    return;
                  }
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: const Color(0xFF009270),
                      content: Text('Mobile verified! Joined ${matchedInvite!.teamName} squad.'),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF009270), foregroundColor: Colors.white),
                child: const Text('Verify OTP & Join Team', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
          ],
        ),
      ),
    );
  }
}

class _QualificationScenariosSection extends StatefulWidget {
  final MockDatabase db;
  final Tournament tournament;

  const _QualificationScenariosSection({
    required this.db,
    required this.tournament,
  });

  @override
  State<_QualificationScenariosSection> createState() => _QualificationScenariosSectionState();
}

class _QualificationScenariosSectionState extends State<_QualificationScenariosSection> {
  String? _selectedTeamId;
  String? _targetTeamId;
  late final TextEditingController _oversCtrl;
  late final TextEditingController _runsCtrl;
  bool _showCalculator = true;

  @override
  void initState() {
    super.initState();
    final ov = widget.tournament.overs > 0 ? widget.tournament.overs : 10;
    _oversCtrl = TextEditingController(text: '$ov');
    final defaultRuns = (ov * 10).clamp(20, 180);
    _runsCtrl = TextEditingController(text: '$defaultRuns');
  }

  @override
  void dispose() {
    _oversCtrl.dispose();
    _runsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tournTeamsCount = widget.db.teams.where((t) => t.tournamentId == widget.tournament.id).length;
    final activeSpots = tournTeamsCount <= 5 ? 2 : 4;
    final scenarios = widget.db.getTournamentQualificationScenarios(
      widget.tournament.id,
      qualifySpots: activeSpots,
    );
    if (scenarios.isEmpty) return const SizedBox.shrink();

    // Default selected team to the 3rd/4th/highest-ranked non-qualified team
    _selectedTeamId ??= scenarios
        .where((s) => s.status == QualificationStatus.inContention)
        .lastOrNull
        ?.teamId ??
        scenarios.last.teamId;
    if (!scenarios.any((s) => s.teamId == _selectedTeamId)) {
      _selectedTeamId = scenarios.last.teamId;
    }
    final cutoffIdx = (activeSpots - 1).clamp(0, scenarios.length - 1);
    _targetTeamId ??= scenarios[cutoffIdx].teamId;
    if (!scenarios.any((s) => s.teamId == _targetTeamId)) {
      _targetTeamId = scenarios[cutoffIdx].teamId;
    }

    final selectedTeam = scenarios.firstWhere((s) => s.teamId == _selectedTeamId);
    final targetTeam = scenarios.firstWhere((s) => s.teamId == _targetTeamId);
    final matchOvers = int.tryParse(_oversCtrl.text.trim()) ?? (widget.tournament.overs > 0 ? widget.tournament.overs : 10);
    final baseRuns = int.tryParse(_runsCtrl.text.trim()) ?? 150;

    final chaseRes = widget.db.maxOversToChaseAndBeatNrr(
      runsFor: selectedTeam.runsFor,
      oversFor: selectedTeam.oversFor,
      runsAgainst: selectedTeam.runsAgainst,
      oversAgainst: selectedTeam.oversAgainst,
      targetRuns: baseRuns + 1,
      matchOvers: matchOvers,
      targetNrr: targetTeam.currentNrr,
    );

    final defendRes = widget.db.minMarginToBeatNrr(
      runsFor: selectedTeam.runsFor,
      oversFor: selectedTeam.oversFor,
      runsAgainst: selectedTeam.runsAgainst,
      oversAgainst: selectedTeam.oversAgainst,
      teamRuns: baseRuns,
      matchOvers: matchOvers,
      targetNrr: targetTeam.currentNrr,
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.analytics_outlined, color: Color(0xFF1D4ED8), size: 18),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'QUALIFICATION & NRR SCENARIOS',
                    style: TextStyle(
                      color: Color(0xFF0F172A),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                InkWell(
                  onTap: () => setState(() => _showCalculator = !_showCalculator),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFF93C5FD)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _showCalculator ? Icons.keyboard_arrow_up_rounded : Icons.calculate_outlined,
                          size: 15,
                          color: const Color(0xFF1D4ED8),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _showCalculator ? 'Hide NRR Calculator' : 'NRR Calculator',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF1D4ED8)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...scenarios.map((sc) {
              final Color badgeBg;
              final Color badgeFg;
              final String badgeText;
              switch (sc.status) {
                case QualificationStatus.qualified:
                  badgeBg = const Color(0xFFDCFCE7);
                  badgeFg = const Color(0xFF15803D);
                  badgeText = 'QUALIFIED';
                  break;
                case QualificationStatus.eliminated:
                  badgeBg = const Color(0xFFFEE2E2);
                  badgeFg = const Color(0xFFB91C1C);
                  badgeText = 'OUT OF COMPETITION';
                  break;
                case QualificationStatus.inContention:
                  badgeBg = const Color(0xFFFEF3C7);
                  badgeFg = const Color(0xFFB45309);
                  badgeText = 'IN CONTENTION';
                  break;
              }

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: sc.hasOngoingMatch
                        ? GlassTokens.electricBlue.withValues(alpha: 0.45)
                        : GlassTokens.glassHairline,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '#${sc.rank} ${sc.teamName} (${sc.currentPoints} pts • NRR ${sc.currentNrr >= 0 ? '+' : ''}${sc.currentNrr.toStringAsFixed(3)})',
                            style: const TextStyle(
                              color: GlassTokens.inkPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            badgeText,
                            style: TextStyle(color: badgeFg, fontSize: 9.5, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      sc.headline,
                      style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                    if (sc.ongoingMatchSummary != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '⚡ ${sc.ongoingMatchSummary}',
                        style: const TextStyle(color: GlassTokens.electricBlue, fontSize: 11, fontWeight: FontWeight.w800),
                      ),
                    ],
                    if (sc.chaseCriteria != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        '🏏 ${sc.chaseCriteria}',
                        style: const TextStyle(color: Color(0xFF047857), fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                    ],
                    if (sc.defendCriteria != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        '🎯 ${sc.defendCriteria}',
                        style: const TextStyle(color: Color(0xFF1D4ED8), fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ],
                ),
              );
            }),

            if (_showCalculator) ...[
              const Divider(height: 18),
              const Text(
                'CUSTOM MATCH QUALIFICATION CALCULATOR',
                style: TextStyle(
                  color: GlassTokens.electricBlue,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _selectedTeamId,
                      decoration: const InputDecoration(
                        labelText: 'Team',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: scenarios
                          .map((s) => DropdownMenuItem(value: s.teamId, child: Text(s.teamShortName, style: const TextStyle(fontSize: 12))))
                          .toList(),
                      onChanged: (v) => setState(() => _selectedTeamId = v),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _targetTeamId,
                      decoration: const InputDecoration(
                        labelText: 'Beat NRR of',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: scenarios
                          .map((s) => DropdownMenuItem(
                                value: s.teamId,
                                child: Text('${s.teamShortName} (${s.currentNrr.toStringAsFixed(2)})', style: const TextStyle(fontSize: 12)),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _targetTeamId = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _oversCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Match Overs',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _runsCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: '1st Inn Score',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFA7F3D0)),
                      ),
                      child: Text(
                        '🏏 Chasing ${baseRuns + 1}: ${chaseRes == null ? "Cannot overtake ${targetTeam.teamShortName} NRR" : (chaseRes == "Any win" ? "Any win overtakes ${targetTeam.teamShortName}" : "Win within $chaseRes to pass ${targetTeam.teamShortName}")}',
                        style: const TextStyle(color: Color(0xFF065F46), fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Text(
                        '🎯 Defending $baseRuns: ${defendRes == null ? "Cannot overtake ${targetTeam.teamShortName} NRR" : (defendRes == 1 ? "Any win overtakes ${targetTeam.teamShortName}" : "Win by at least $defendRes runs to pass ${targetTeam.teamShortName}")}',
                        style: const TextStyle(color: Color(0xFF1E40AF), fontSize: 12, fontWeight: FontWeight.w800),
                      ),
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
}

/// Tactile press wrapper following Emil Kowalski's 160ms ease-out scale feedback.
class _TactilePressCard extends StatefulWidget {
  final Widget child;
  const _TactilePressCard({required this.child});

  @override
  State<_TactilePressCard> createState() => _TactilePressCardState();
}

class _TactilePressCardState extends State<_TactilePressCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 160),
        curve: const Cubic(0.23, 1, 0.32, 1),
        child: widget.child,
      ),
    );
  }
}
