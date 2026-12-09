import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../services/firestore_database_service.dart';
import '../../services/mock_database.dart';
import '../../theme/neo_glass_theme.dart';
import '../matches/match_detail_screen.dart';

/// Web-only Admin Portal accessible via `/admin` or `/?admin=1`.
/// Never shown in mobile/desktop navigation drawers or native app builds.
class WebAdminPortalScreen extends StatefulWidget {
  const WebAdminPortalScreen({super.key});

  @override
  State<WebAdminPortalScreen> createState() => _WebAdminPortalScreenState();
}

class _WebAdminPortalScreenState extends State<WebAdminPortalScreen>
    with SingleTickerProviderStateMixin {
  static const String _adminPin = 'CRICADMIN2026';

  late final TabController _tabController;
  final TextEditingController _emailCtrl =
      TextEditingController(text: 'admin@cricbeat.app');
  final TextEditingController _pinCtrl = TextEditingController();
  final TextEditingController _searchCtrl = TextEditingController();

  bool _isAuthenticated = false;
  bool _isBusy = false;
  String? _authError;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _emailCtrl.dispose();
    _pinCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _unlockAdmin(MockDatabase db) async {
    final pin = _pinCtrl.text.trim();
    final email = _emailCtrl.text.trim().toLowerCase();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _authError = 'Enter a valid admin email.');
      return;
    }
    if (pin != _adminPin) {
      setState(() => _authError = 'Invalid Admin Passcode.');
      return;
    }

    setState(() {
      _isBusy = true;
      _authError = null;
    });

    if (db.currentUser == null) {
      final adminUser = UserAccount(
        id: 'admin_web_portal',
        fullName: 'CricBeat Web Admin',
        email: email,
        mobileNumber: '',
        passwordHash: 'CricAdmin!2026',
        createdAt: DateTime.now(),
      );
      db.currentUser = adminUser;
      await FirestoreDatabaseService.ensureFirebaseAuthForUser(adminUser);
    } else {
      await FirestoreDatabaseService.ensureFirebaseAuthForUser(db.currentUser);
    }

    if (!mounted) return;
    setState(() {
      _isBusy = false;
      _isAuthenticated = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final db = context.watch<MockDatabase>();
    if (!_isAuthenticated) {
      return _buildLoginGate(db);
    }

    final q = _searchQuery.trim().toLowerCase();
    final filteredTourns = db.tournaments.where((t) {
      if (q.isEmpty) return true;
      return t.name.toLowerCase().contains(q) ||
          t.shortName.toLowerCase().contains(q) ||
          t.location.toLowerCase().contains(q) ||
          t.id.toLowerCase().contains(q) ||
          t.createdByEmail.toLowerCase().contains(q);
    }).toList();

    final filteredMatches = db.matches.where((m) {
      if (q.isEmpty) return true;
      final tA = db.resolveTeamOrSource(m.teamAId, m.sourceA).name.toLowerCase();
      final tB = db.resolveTeamOrSource(m.teamBId, m.sourceB).name.toLowerCase();
      return m.stage.toLowerCase().contains(q) ||
          m.id.toLowerCase().contains(q) ||
          m.venue.toLowerCase().contains(q) ||
          tA.contains(q) ||
          tB.contains(q) ||
          m.createdByEmail.toLowerCase().contains(q);
    }).toList();

    final filteredAuctions = db.auctions.where((a) {
      if (q.isEmpty) return true;
      return a.title.toLowerCase().contains(q) ||
          a.id.toLowerCase().contains(q) ||
          a.tournamentId.toLowerCase().contains(q);
    }).toList();

    final liveCount =
        db.matches.where((m) => m.status == MatchStatus.live).length;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        title: Row(
          children: [
            const Icon(Icons.admin_panel_settings,
                color: Color(0xFF34D399), size: 22),
            const SizedBox(width: 10),
            const Text(
              'CricBeat Web Admin Portal',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFF34D399).withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'WEB ONLY',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF34D399),
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh from Cloud Firestore',
            icon: _isBusy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.refresh),
            onPressed: _isBusy
                ? null
                : () async {
                    setState(() => _isBusy = true);
                    await FirestoreDatabaseService.reconnect(db);
                    if (mounted) setState(() => _isBusy = false);
                  },
          ),
          TextButton.icon(
            onPressed: () => Navigator.of(context).pushReplacementNamed('/'),
            icon: const Icon(Icons.open_in_new, size: 16, color: Colors.white70),
            label: const Text('Public App',
                style: TextStyle(color: Colors.white70, fontSize: 12)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // KPI Summary Strip
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                _kpiChip('Tournaments', '${db.tournaments.length}',
                    const Color(0xFF0284C7)),
                _kpiChip('Matches', '${db.matches.length} ($liveCount Live)',
                    const Color(0xFF059669)),
                _kpiChip('Auctions', '${db.auctions.length}',
                    const Color(0xFFD97706)),
                _kpiChip(
                    'Teams', '${db.teams.length}', const Color(0xFF7C3AED)),
                _kpiChip('Players', '${db.players.length}',
                    const Color(0xFF475569)),
                _kpiChip(
                  'Total Views',
                  '${db.matches.fold<int>(0, (sum, m) => sum + m.viewCount)}',
                  const Color(0xFF0EA5E9),
                ),
              ],
            ),
          ),
          // Search & Tabs
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText:
                        'Search tournaments, matches, teams, venues, or creator emails...',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 16),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TabBar(
                  controller: _tabController,
                  labelColor: const Color(0xFF059669),
                  unselectedLabelColor: const Color(0xFF64748B),
                  indicatorColor: const Color(0xFF059669),
                  tabs: [
                    Tab(text: 'Tournaments (${filteredTourns.length})'),
                    Tab(text: 'Matches (${filteredMatches.length})'),
                    Tab(text: 'Auctions (${filteredAuctions.length})'),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildTournamentsList(db, filteredTourns),
                _buildMatchesList(db, filteredMatches),
                _buildAuctionsList(db, filteredAuctions),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginGate(MockDatabase db) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Card(
            margin: const EdgeInsets.all(20),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.admin_panel_settings,
                          color: NeoGlassTheme.neonEmerald, size: 28),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'CricBeat Web Admin',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Restricted web portal for managing tournaments, matches, and auctions.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _emailCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Admin Email',
                      prefixIcon: Icon(Icons.email_outlined, size: 18),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _pinCtrl,
                    obscureText: true,
                    onSubmitted: (_) => _unlockAdmin(db),
                    decoration: const InputDecoration(
                      labelText: 'Admin Passcode',
                      prefixIcon: Icon(Icons.lock_outline, size: 18),
                    ),
                  ),
                  if (_authError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _authError!,
                      style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    onPressed: _isBusy ? null : () => _unlockAdmin(db),
                    icon: const Icon(Icons.login, size: 16),
                    label: Text(_isBusy ? 'Authenticating...' : 'Open Admin Portal'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: NeoGlassTheme.neonEmerald,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _kpiChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ',
            style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF475569)),
          ),
          Text(
            value,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w900, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildTournamentsList(MockDatabase db, List<Tournament> list) {
    if (list.isEmpty) {
      return const Center(child: Text('No tournaments found.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      itemBuilder: (ctx, i) {
        final t = list[i];
        final tTeams = db.teams.where((tm) => tm.tournamentId == t.id).toList();
        final tMatches =
            db.matches.where((m) => m.tournamentId == t.id).toList();
        final groups = t.structureConfig?.groups ?? [];

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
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
                            '${t.name} (${t.shortName})',
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'ID: ${t.id} • ${t.location} • ${t.overs} Ov • Status: ${t.status.toUpperCase()}',
                            style: const TextStyle(
                                fontSize: 11.5, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _confirmDelete(
                        title: 'Delete Tournament?',
                        body:
                            'Delete "${t.name}" along with all ${tTeams.length} teams and ${tMatches.length} matches from Cloud Firestore?',
                        onConfirm: () => db.adminDeleteTournament(t.id),
                      ),
                      icon: const Icon(Icons.delete_forever, size: 16),
                      label: const Text('Delete', style: TextStyle(fontSize: 12)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 16),
                Wrap(
                  spacing: 16,
                  runSpacing: 6,
                  children: [
                    Text('Room ID: ${t.roomId}',
                        style: const TextStyle(fontSize: 11.5)),
                    Text('PIN: ${t.passcode}',
                        style: const TextStyle(fontSize: 11.5)),
                    Text(
                        'Creator: ${t.createdByEmail.isNotEmpty ? t.createdByEmail : t.createdBy}',
                        style: const TextStyle(fontSize: 11.5)),
                    Text('Teams: ${tTeams.length}/${t.totalTeams}',
                        style: const TextStyle(fontSize: 11.5)),
                    Text('Groups: ${groups.length}',
                        style: const TextStyle(fontSize: 11.5)),
                    Text(
                        'Matches: ${tMatches.length} • Total Views: ${db.getTournamentTotalViews(t.id)}',
                        style: const TextStyle(fontSize: 11.5)),
                    Text(
                        'Published: Fixtures=${t.structureConfig?.fixturesPublished ?? true}, Bracket=${t.structureConfig?.bracketPublished ?? true}',
                        style: const TextStyle(fontSize: 11.5)),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMatchesList(MockDatabase db, List<MatchModel> list) {
    if (list.isEmpty) {
      return const Center(child: Text('No matches found.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      itemBuilder: (ctx, i) {
        final m = list[i];
        final tA = db.resolveTeamOrSource(m.teamAId, m.sourceA);
        final tB = db.resolveTeamOrSource(m.teamBId, m.sourceB);
        final tourn =
            db.tournaments.where((t) => t.id == m.tournamentId).firstOrNull;
        final inn1 = db.inningsList
            .where((inn) => inn.matchId == m.id && inn.inningsNumber == 1)
            .firstOrNull;
        final inn2 = db.inningsList
            .where((inn) => inn.matchId == m.id && inn.inningsNumber == 2)
            .firstOrNull;

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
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
                            '${tA.name} vs ${tB.name}',
                            style: const TextStyle(
                                fontSize: 14.5, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${tourn?.name ?? 'Standalone'} • ${m.stage} • ${m.overs} Ov • ${m.status.name.toUpperCase()}',
                            style: const TextStyle(
                                fontSize: 11.5, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => MatchDetailScreen(matchId: m.id),
                          ),
                        );
                      },
                      icon: const Icon(Icons.visibility_outlined, size: 15),
                      label:
                          const Text('Details', style: TextStyle(fontSize: 12)),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: () => _confirmDelete(
                        title: 'Delete Match?',
                        body:
                            'Delete "${tA.name} vs ${tB.name}" (${m.id}) permanently from Cloud Firestore?',
                        onConfirm: () => db.adminDeleteMatch(m.id),
                      ),
                      icon: const Icon(Icons.delete_outline, size: 16),
                      label:
                          const Text('Delete', style: TextStyle(fontSize: 12)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 14),
                Wrap(
                  spacing: 16,
                  runSpacing: 6,
                  children: [
                    Text('Match ID: ${m.id} • Views: ${m.viewCount}',
                        style: const TextStyle(fontSize: 11)),
                    Text('Venue: ${m.venue}',
                        style: const TextStyle(fontSize: 11)),
                    Text(
                        'Date: ${DateFormat('dd MMM yyyy, h:mm a').format(m.dateTime)}',
                        style: const TextStyle(fontSize: 11)),
                    if (inn1 != null)
                      Text(
                          'Inn 1: ${inn1.totalRuns}/${inn1.wickets} (${inn1.oversStr})',
                          style: const TextStyle(fontSize: 11)),
                    if (inn2 != null &&
                        (inn2.totalRuns > 0 || inn2.legalBalls > 0))
                      Text(
                          'Inn 2: ${inn2.totalRuns}/${inn2.wickets} (${inn2.oversStr})',
                          style: const TextStyle(fontSize: 11)),
                    if (m.winnerId != null && m.winnerId!.isNotEmpty)
                      Text(
                          'Winner: ${db.getTeam(m.winnerId)?.name ?? m.winnerId}',
                          style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: NeoGlassTheme.neonEmerald)),
                    if (m.createdByEmail.isNotEmpty)
                      Text('Creator: ${m.createdByEmail}',
                          style: const TextStyle(fontSize: 11)),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAuctionsList(MockDatabase db, List<Auction> list) {
    if (list.isEmpty) {
      return const Center(child: Text('No auctions found.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      itemBuilder: (ctx, i) {
        final a = list[i];
        final tourn =
            db.tournaments.where((t) => t.id == a.tournamentId).firstOrNull;
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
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
                            a.title,
                            style: const TextStyle(
                                fontSize: 14.5, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'ID: ${a.id} • Tournament: ${tourn?.name ?? a.tournamentId} • Status: ${a.status.name.toUpperCase()}',
                            style: const TextStyle(
                                fontSize: 11.5, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _confirmDelete(
                        title: 'Delete Auction?',
                        body: 'Delete auction "${a.title}" (${a.id})?',
                        onConfirm: () => db.adminDeleteAuction(a.id),
                      ),
                      icon: const Icon(Icons.delete_outline, size: 16),
                      label:
                          const Text('Delete', style: TextStyle(fontSize: 12)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 14),
                Wrap(
                  spacing: 16,
                  runSpacing: 6,
                  children: [
                    Text('Lots: ${a.completedLots}/${a.totalLots}',
                        style: const TextStyle(fontSize: 11)),
                    Text('Teams Joined: ${a.joinedTeamIds.length}/${a.requiredTeamsCount}',
                        style: const TextStyle(fontSize: 11)),
                    Text('Min Bid Inc: ${a.minBidIncrement}',
                        style: const TextStyle(fontSize: 11)),
                    Text('Max Purse: ${a.maxPursePerTeam}',
                        style: const TextStyle(fontSize: 11)),
                    Text('Admin PIN: ${a.adminPasscode}',
                        style: const TextStyle(fontSize: 11)),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _confirmDelete({
    required String title,
    required String body,
    required VoidCallback onConfirm,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              onConfirm();
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}
