import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../services/mock_database.dart';
import '../../utils/image_provider_helper.dart';
import '../../widgets/app_animations.dart';
import 'match_detail_screen.dart';

/// Dedicated "All Live Matches" page showing every live match with search
/// by match name, team name, or tournament name, sorted by view count.
class AllLiveMatchesScreen extends StatefulWidget {
  const AllLiveMatchesScreen({super.key});

  @override
  State<AllLiveMatchesScreen> createState() => _AllLiveMatchesScreenState();
}

class _AllLiveMatchesScreenState extends State<AllLiveMatchesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = context.watch<MockDatabase>();
    final q = _searchCtrl.text.trim().toLowerCase();

    final allLive = db.matches.where((m) {
      if (m.status != MatchStatus.live) return false;
      if (q.isEmpty) return true;
      final tourn = db.getTournament(m.tournamentId);
      final teamA = db.getTeam(m.teamAId);
      final teamB = db.getTeam(m.teamBId);
      return m.stage.toLowerCase().contains(q) ||
          m.venue.toLowerCase().contains(q) ||
          (tourn?.name.toLowerCase().contains(q) ?? false) ||
          (tourn?.shortName.toLowerCase().contains(q) ?? false) ||
          (teamA?.name.toLowerCase().contains(q) ?? false) ||
          (teamA?.shortName.toLowerCase().contains(q) ?? false) ||
          (teamB?.name.toLowerCase().contains(q) ?? false) ||
          (teamB?.shortName.toLowerCase().contains(q) ?? false);
    }).toList()
      ..sort((a, b) => b.viewCount.compareTo(a.viewCount));

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 0,
        title: Row(
          children: [
            const PulsingLiveDot(color: Color(0xFFEF4444), size: 8),
            const SizedBox(width: 8),
            Text(
              'All Live Matches (${allLive.length})',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search live match by match name, team, or tournament...',
                hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                prefixIcon: const Icon(Icons.search_rounded, size: 20, color: Color(0xFF059669)),
                suffixIcon: q.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
              ),
            ),
          ),
          Expanded(
            child: allLive.isEmpty
                ? Center(
                    child: Text(
                      q.isNotEmpty
                          ? 'No live matches found for "$q"'
                          : 'No live matches right now.',
                      style: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(14),
                    itemCount: allLive.length,
                    itemBuilder: (ctx, idx) {
                      final m = allLive[idx];
                      final teamA = db.getTeam(m.teamAId) ?? MockDatabase.emptyTeam;
                      final teamB = db.getTeam(m.teamBId) ?? MockDatabase.emptyTeam;
                      final tourn = db.getTournament(m.tournamentId);
                      final inn1 = db.inningsList
                          .where((i) => i.matchId == m.id && i.inningsNumber == 1)
                          .firstOrNull;
                      final inn2 = db.inningsList
                          .where((i) => i.matchId == m.id && i.inningsNumber == 2)
                          .firstOrNull;
                      final activeInn = inn2 ?? inn1;

                      Innings? innFor(String id) {
                        if (inn2 != null && inn2.battingTeamId == id) return inn2;
                        if (inn1 != null && inn1.battingTeamId == id) return inn1;
                        return null;
                      }

                      final aInn = innFor(teamA.id);
                      final bInn = innFor(teamB.id);

                      String statusLine = 'Match in progress';
                      if (inn2 != null && inn1 != null) {
                        final target = inn1.totalRuns + 1;
                        final need = (target - inn2.totalRuns).clamp(0, 9999);
                        final ballsLeft = ((m.overs * 6) - inn2.legalBalls).clamp(0, m.overs * 6);
                        final chaseName = inn2.battingTeamId == teamA.id ? teamA.name : teamB.name;
                        statusLine = need <= 0
                            ? '$chaseName reached target ($target)'
                            : '$chaseName need $need runs in $ballsLeft balls • Target $target';
                      } else if (activeInn != null) {
                        final batName = activeInn.battingTeamId == teamA.id ? teamA.name : teamB.name;
                        statusLine = '$batName batting • CRR ${activeInn.runRate.toStringAsFixed(2)}';
                      }

                      Widget teamCol(Team t, Innings? ti) {
                        final img = safeImageProvider(t.logoUrl);
                        return Column(
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: t.primaryColor.withValues(alpha: 0.14),
                              backgroundImage: img,
                              child: img == null
                                  ? Text(
                                      t.shortName,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w900,
                                        color: t.primaryColor,
                                      ),
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 5),
                            Text(
                              t.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                            ),
                            Text(
                              ti != null ? '${ti.totalRuns}/${ti.wickets} (${ti.oversStr})' : 'Yet to bat',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: ti != null ? const Color(0xFF059669) : const Color(0xFF94A3B8),
                              ),
                            ),
                          ],
                        );
                      }

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => MatchDetailScreen(matchId: m.id),
                              ),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        tourn != null ? '${tourn.shortName} • ${m.stage}' : m.stage,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF64748B),
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        const Icon(Icons.visibility_outlined, size: 13, color: Color(0xFF64748B)),
                                        const SizedBox(width: 3),
                                        Text(
                                          '${m.viewCount}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        const PulsingLiveBadge(label: 'LIVE', color: Color(0xFF10B981)),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(child: teamCol(teamA, aInn)),
                                    const Padding(
                                      padding: EdgeInsets.symmetric(horizontal: 8),
                                      child: Text('VS', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Color(0xFF94A3B8))),
                                    ),
                                    Expanded(child: teamCol(teamB, bInn)),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFD1FAE5).withValues(alpha: 0.65),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    statusLine,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Color(0xFF065F46),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
