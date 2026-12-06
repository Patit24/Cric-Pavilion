import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/mock_database.dart';
import '../theme/neo_glass_theme.dart';
import '../screens/matches/match_detail_screen.dart';

class RoadToFinalBracket extends StatefulWidget {
  final MockDatabase db;
  final Tournament tournament;
  final bool isHost;

  const RoadToFinalBracket({
    super.key,
    required this.db,
    required this.tournament,
    required this.isHost,
  });

  @override
  State<RoadToFinalBracket> createState() => _RoadToFinalBracketState();
}

class _RoadToFinalBracketState extends State<RoadToFinalBracket> {
  int _selectedMobileRound = 0;

  @override
  Widget build(BuildContext context) {
    final cfg = widget.tournament.structureConfig;
    if (cfg == null || cfg.bracketSlots.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: GlassCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.account_tree_outlined,
                    size: 40, color: NeoGlassTheme.neonEmerald),
                const SizedBox(height: 10),
                Text(
                  cfg?.format == TournamentCompetitionFormat.singleGroupLeague
                      ? 'Single Group League Format'
                      : 'No Knockout Bracket Configured',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: GlassTokens.inkPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  cfg?.format == TournamentCompetitionFormat.singleGroupLeague
                      ? 'Winner is decided directly by the league Points Table.'
                      : 'Configure groups & knockout format in the Groups tab to generate the Road to Final.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 12, color: GlassTokens.inkSecondary),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final mainSlots = cfg.bracketSlots.where((s) => !s.isThirdPlace).toList();
    final thirdPlaceSlot =
        cfg.bracketSlots.where((s) => s.isThirdPlace).firstOrNull;

    final maxRound = mainSlots.fold<int>(
        0, (prev, s) => s.roundIndex > prev ? s.roundIndex : prev);
    final rounds = List.generate(
      maxRound + 1,
      (r) => mainSlots.where((s) => s.roundIndex == r).toList()
        ..sort((a, b) => a.matchIndex.compareTo(b.matchIndex)),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 720;
        if (isDesktop) {
          return _buildDesktopBracket(rounds, thirdPlaceSlot, cfg);
        }
        return _buildMobileBracket(rounds, thirdPlaceSlot, cfg);
      },
    );
  }

  Widget _buildDesktopBracket(
    List<List<TournamentBracketSlot>> rounds,
    TournamentBracketSlot? thirdPlaceSlot,
    TournamentStructureConfig cfg,
  ) {
    const double cardWidth = 230;
    const double cardHeight = 114;
    const double colGap = 46;
    const double baseGap = 18;

    final firstRoundCount = rounds.isNotEmpty ? rounds.first.length : 1;
    final totalHeight =
        (firstRoundCount * (cardHeight + baseGap)) + 64;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildBracketHeaderBanner(cfg),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: rounds.length * (cardWidth + colGap) + 20,
              height: totalHeight,
              child: CustomPaint(
                painter: _BracketConnectorPainter(
                  rounds: rounds,
                  cardWidth: cardWidth,
                  cardHeight: cardHeight,
                  colGap: colGap,
                  baseGap: baseGap,
                  topOffset: 36,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (int r = 0; r < rounds.length; r++)
                      SizedBox(
                        width: cardWidth + colGap,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              height: 28,
                              child: Text(
                                rounds[r].isNotEmpty
                                    ? rounds[r].first.roundName.toUpperCase()
                                    : '',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                  color: NeoGlassTheme.neonEmerald,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            for (int m = 0; m < rounds[r].length; m++)
                              _buildDesktopSlotWrapper(
                                slot: rounds[r][m],
                                roundIndex: r,
                                cardWidth: cardWidth,
                                cardHeight: cardHeight,
                                baseGap: baseGap,
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (thirdPlaceSlot != null) ...[
            const SizedBox(height: 12),
            const Text(
              'THIRD-PLACE PLAYOFF',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
                color: GlassTokens.inkSecondary,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: 260,
              child: _buildSlotCard(thirdPlaceSlot),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDesktopSlotWrapper({
    required TournamentBracketSlot slot,
    required int roundIndex,
    required double cardWidth,
    required double cardHeight,
    required double baseGap,
  }) {
    final unit = cardHeight + baseGap;
    final multiplier = 1 << roundIndex;
    final slotSpan = unit * multiplier;
    final topPad = (slotSpan - cardHeight) / 2;
    return SizedBox(
      height: slotSpan,
      child: Padding(
        padding: EdgeInsets.only(top: topPad, bottom: topPad, right: 46),
        child: SizedBox(
          width: cardWidth,
          height: cardHeight,
          child: _buildSlotCard(slot),
        ),
      ),
    );
  }

  Widget _buildMobileBracket(
    List<List<TournamentBracketSlot>> rounds,
    TournamentBracketSlot? thirdPlaceSlot,
    TournamentStructureConfig cfg,
  ) {
    if (_selectedMobileRound >= rounds.length) {
      _selectedMobileRound = 0;
    }
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        _buildBracketHeaderBanner(cfg),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (int r = 0; r < rounds.length; r++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      rounds[r].isNotEmpty ? rounds[r].first.roundName : 'R${r + 1}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: _selectedMobileRound == r
                            ? Colors.white
                            : GlassTokens.inkPrimary,
                      ),
                    ),
                    selected: _selectedMobileRound == r,
                    selectedColor: NeoGlassTheme.neonEmerald,
                    onSelected: (_) => setState(() => _selectedMobileRound = r),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (rounds.isNotEmpty)
          for (final slot in rounds[_selectedMobileRound]) ...[
            _buildSlotCard(slot),
            const SizedBox(height: 10),
          ],
        if (thirdPlaceSlot != null &&
            _selectedMobileRound == rounds.length - 1) ...[
          const SizedBox(height: 6),
          const Text(
            '3RD PLACE PLAYOFF',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: GlassTokens.inkSecondary,
            ),
          ),
          const SizedBox(height: 6),
          _buildSlotCard(thirdPlaceSlot),
        ],
      ],
    );
  }

  Widget _buildBracketHeaderBanner(TournamentStructureConfig cfg) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.emoji_events_outlined,
              color: NeoGlassTheme.neonEmerald, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              cfg.qualificationConfirmed
                  ? 'Knockout Stage Active • Qualified teams locked in'
                  : 'Planned Road to Final • Placeholders fill after group stage',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: GlassTokens.inkPrimary,
              ),
            ),
          ),
          if (widget.isHost)
            const Text(
              'Tap card to customize/open',
              style: TextStyle(fontSize: 10, color: GlassTokens.inkMuted),
            ),
        ],
      ),
    );
  }

  Widget _buildSlotCard(TournamentBracketSlot slot) {
    final match = slot.matchId != null
        ? widget.db.matches.where((m) => m.id == slot.matchId).firstOrNull
        : null;
    final teamA = slot.teamAId != null
        ? widget.db.teams.where((t) => t.id == slot.teamAId).firstOrNull
        : null;
    final teamB = slot.teamBId != null
        ? widget.db.teams.where((t) => t.id == slot.teamBId).firstOrNull
        : null;

    final isLive = match?.status == MatchStatus.live ||
        match?.status == MatchStatus.inningsBreak;
    final isDone = match?.status == MatchStatus.completed ||
        (slot.winnerId != null && slot.winnerId!.isNotEmpty);

    String scoreFor(String? teamId) {
      if (match == null || teamId == null) return '';
      final inn = widget.db.inningsList
          .where((i) => i.matchId == match.id && i.battingTeamId == teamId)
          .firstOrNull;
      if (inn == null || (inn.totalRuns == 0 && inn.legalBalls == 0 && !inn.isCompleted)) {
        return '';
      }
      return '${inn.totalRuns}/${inn.wickets} (${inn.oversStr})';
    }

    return InkWell(
      onTap: () {
        if (match != null) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => MatchDetailScreen(matchId: match.id),
            ),
          );
        } else if (widget.isHost && !slot.isBye) {
          _showCustomizeSlotDialog(slot);
        }
      },
      onLongPress: widget.isHost && !isDone && !slot.isBye
          ? () => _showCustomizeSlotDialog(slot)
          : null,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isLive
                ? const Color(0xFFE11D48)
                : (isDone
                    ? NeoGlassTheme.neonEmerald.withValues(alpha: 0.7)
                    : GlassTokens.glassHairline),
            width: isLive ? 1.5 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  slot.id,
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: GlassTokens.inkMuted,
                  ),
                ),
                const Spacer(),
                _buildStatusBadge(slot, match),
              ],
            ),
            const SizedBox(height: 5),
            _buildTeamRow(
              team: teamA,
              placeholder: slot.sourceA ?? 'TBD',
              score: scoreFor(slot.teamAId),
              isWinner: slot.winnerId != null && slot.winnerId == slot.teamAId,
              isBye: slot.sourceA == 'BYE',
            ),
            const Divider(height: 8, thickness: 0.6),
            _buildTeamRow(
              team: teamB,
              placeholder: slot.sourceB ?? 'TBD',
              score: scoreFor(slot.teamBId),
              isWinner: slot.winnerId != null && slot.winnerId == slot.teamBId,
              isBye: slot.sourceB == 'BYE',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(TournamentBracketSlot slot, MatchModel? match) {
    String label = 'PLANNED';
    Color color = GlassTokens.inkMuted;
    if (slot.isBye) {
      label = 'BYE';
      color = const Color(0xFFD97706);
    } else if (match?.status == MatchStatus.live ||
        match?.status == MatchStatus.inningsBreak) {
      label = 'LIVE';
      color = const Color(0xFFE11D48);
    } else if (match?.status == MatchStatus.completed ||
        (slot.winnerId != null && slot.winnerId!.isNotEmpty)) {
      label = 'FINALIZED';
      color = NeoGlassTheme.neonEmerald;
    } else if (match != null) {
      label = 'SCHEDULED';
      color = const Color(0xFF0284C7);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 8.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }

  Widget _buildTeamRow({
    required Team? team,
    required String placeholder,
    required String score,
    required bool isWinner,
    required bool isBye,
  }) {
    final label = team?.name ?? placeholder;
    return Row(
      children: [
        if (team != null)
          CircleAvatar(
            radius: 9,
            backgroundColor: team.primaryColor.withValues(alpha: 0.18),
            child: Text(
              team.shortName.isNotEmpty ? team.shortName[0] : 'T',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.bold,
                color: team.primaryColor,
              ),
            ),
          )
        else
          Icon(
            isBye ? Icons.fast_forward_rounded : Icons.shield_outlined,
            size: 14,
            color: isBye ? const Color(0xFFD97706) : GlassTokens.inkMuted,
          ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: isWinner ? FontWeight.w800 : FontWeight.w600,
              color: isWinner
                  ? NeoGlassTheme.neonEmerald
                  : (team == null
                      ? GlassTokens.inkSecondary
                      : GlassTokens.inkPrimary),
            ),
          ),
        ),
        if (score.isNotEmpty)
          Text(
            score,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: isWinner
                  ? NeoGlassTheme.neonEmerald
                  : GlassTokens.inkPrimary,
            ),
          )
        else if (isWinner)
          const Icon(Icons.check_circle,
              size: 13, color: NeoGlassTheme.neonEmerald),
      ],
    );
  }

  void _showCustomizeSlotDialog(TournamentBracketSlot slot) {
    final srcACtrl = TextEditingController(text: slot.sourceA ?? '');
    final srcBCtrl = TextEditingController(text: slot.sourceB ?? '');
    String? teamAId = slot.teamAId;
    String? teamBId = slot.teamBId;
    final tournTeams = widget.db.teams
        .where((t) => t.tournamentId == widget.tournament.id)
        .toList();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Customize ${slot.roundName} (${slot.id})',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: srcACtrl,
                  decoration: const InputDecoration(
                    labelText: 'Slot A Label (e.g. Group A #1)',
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  value: teamAId,
                  decoration: const InputDecoration(labelText: 'Override Team A'),
                  items: [
                    const DropdownMenuItem<String?>(
                        value: null, child: Text('Use Placeholder')),
                    ...tournTeams.map((t) => DropdownMenuItem<String?>(
                        value: t.id, child: Text(t.name))),
                  ],
                  onChanged: (v) => setDialogState(() => teamAId = v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: srcBCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Slot B Label (e.g. Group B #2)',
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  value: teamBId,
                  decoration: const InputDecoration(labelText: 'Override Team B'),
                  items: [
                    const DropdownMenuItem<String?>(
                        value: null, child: Text('Use Placeholder')),
                    ...tournTeams.map((t) => DropdownMenuItem<String?>(
                        value: t.id, child: Text(t.name))),
                  ],
                  onChanged: (v) => setDialogState(() => teamBId = v),
                ),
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
                widget.db.customizeBracketSlotMatchup(
                  tournamentId: widget.tournament.id,
                  slotId: slot.id,
                  sourceA: srcACtrl.text.trim(),
                  sourceB: srcBCtrl.text.trim(),
                  teamAId: teamAId ?? '',
                  teamBId: teamBId ?? '',
                );
                Navigator.pop(ctx);
                setState(() {});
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
}

class _BracketConnectorPainter extends CustomPainter {
  final List<List<TournamentBracketSlot>> rounds;
  final double cardWidth;
  final double cardHeight;
  final double colGap;
  final double baseGap;
  final double topOffset;

  _BracketConnectorPainter({
    required this.rounds,
    required this.cardWidth,
    required this.cardHeight,
    required this.colGap,
    required this.baseGap,
    required this.topOffset,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = NeoGlassTheme.neonEmerald.withValues(alpha: 0.45)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;

    final unit = cardHeight + baseGap;
    for (int r = 0; r < rounds.length - 1; r++) {
      final colX = r * (cardWidth + colGap);
      final rightEdgeX = colX + cardWidth;
      final nextLeftEdgeX = (r + 1) * (cardWidth + colGap);
      final midX = (rightEdgeX + nextLeftEdgeX) / 2;

      final span = unit * (1 << r);
      final nextSpan = unit * (1 << (r + 1));

      for (int m = 0; m < rounds[r].length; m += 2) {
        if (m + 1 >= rounds[r].length) break;
        final y1 = topOffset + (m * span) + (span / 2);
        final y2 = topOffset + ((m + 1) * span) + (span / 2);
        final targetY = topOffset + ((m ~/ 2) * nextSpan) + (nextSpan / 2);

        final path = Path()
          ..moveTo(rightEdgeX, y1)
          ..lineTo(midX, y1)
          ..lineTo(midX, y2)
          ..lineTo(rightEdgeX, y2)
          ..moveTo(midX, (y1 + y2) / 2)
          ..lineTo(nextLeftEdgeX, targetY);
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BracketConnectorPainter oldDelegate) => true;
}
