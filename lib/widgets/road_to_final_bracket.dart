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
    final slots = cfg?.bracketSlots ?? [];
    final isPublished = cfg?.bracketPublished ?? true;

    if (!widget.isHost && (slots.isEmpty || !isPublished)) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: GlassCard(
            padding: const EdgeInsets.all(20),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.account_tree_outlined,
                    size: 40, color: NeoGlassTheme.neonEmerald),
                SizedBox(height: 10),
                Text(
                  'Road to Final Coming Soon',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: GlassTokens.inkPrimary,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'The tournament organizer has not published the Road to Final bracket yet.',
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(fontSize: 12, color: GlassTokens.inkSecondary),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (slots.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.isHost) _buildBuilderToolbar(cfg),
          const SizedBox(height: 16),
          GlassCard(
            padding: const EdgeInsets.all(24),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.account_tree_outlined,
                    size: 42, color: NeoGlassTheme.neonEmerald),
                SizedBox(height: 10),
                Text(
                  'Manual Road to Final Builder',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: GlassTokens.inkPrimary,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Build your tournament knockout rounds manually.\nTap "+ Add Round" or "+ Add Match" above to create Semifinals, Qualifiers, 3rd Place, or Final matches with fixed teams or Winner/Loser references.',
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(fontSize: 12, color: GlassTokens.inkSecondary),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final validationErrors =
        widget.db.validateRoadToFinalBracket(widget.tournament.id);
    final mainSlots = slots.where((s) => !s.isThirdPlace).toList();
    final thirdPlaceSlot = slots.where((s) => s.isThirdPlace).firstOrNull;

    final maxRound = mainSlots.fold<int>(
        0, (prev, s) => s.roundIndex > prev ? s.roundIndex : prev);
    final rounds = mainSlots.isEmpty
        ? <List<TournamentBracketSlot>>[]
        : List.generate(
            maxRound + 1,
            (r) => mainSlots.where((s) => s.roundIndex == r).toList()
              ..sort((a, b) => a.matchIndex.compareTo(b.matchIndex)),
          );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 720;
        if (isDesktop) {
          return _buildDesktopBracket(
              rounds, thirdPlaceSlot, cfg, validationErrors);
        }
        return _buildMobileBracket(
            rounds, thirdPlaceSlot, cfg, validationErrors);
      },
    );
  }

  Widget _buildBuilderToolbar(TournamentStructureConfig? cfg) {
    final isPublished = cfg?.bracketPublished ?? false;
    final roundNames = cfg?.manualRoundNames ?? [];
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.design_services_outlined,
                  color: NeoGlassTheme.neonEmerald, size: 18),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'ROAD TO FINAL BUILDER (MANUAL)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: GlassTokens.inkPrimary,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (isPublished
                          ? NeoGlassTheme.neonEmerald
                          : const Color(0xFFD97706))
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isPublished ? 'PUBLISHED' : 'DRAFT',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: isPublished
                        ? NeoGlassTheme.neonEmerald
                        : const Color(0xFFB45309),
                  ),
                ),
              ),
            ],
          ),
          if (roundNames.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: roundNames.asMap().entries.map((e) {
                return InkWell(
                  onTap: () => _showRenameRoundDialog(e.key, e.value),
                  child: Chip(
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    label: Text('${e.key + 1}. ${e.value}',
                        style: const TextStyle(fontSize: 10.5)),
                    deleteIcon: const Icon(Icons.edit, size: 12),
                    onDeleted: () => _showRenameRoundDialog(e.key, e.value),
                  ),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _showAddRoundDialog,
                icon: const Icon(Icons.add_box_outlined, size: 15),
                label:
                    const Text('Add Round', style: TextStyle(fontSize: 11.5)),
              ),
              ElevatedButton.icon(
                onPressed: () => _showAddOrEditMatchDialog(null),
                icon: const Icon(Icons.add, size: 15),
                label:
                    const Text('Add Match', style: TextStyle(fontSize: 11.5)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: NeoGlassTheme.neonEmerald,
                  foregroundColor: Colors.white,
                ),
              ),
              OutlinedButton.icon(
                onPressed: _showDrawTemplatePicker,
                icon: const Icon(Icons.account_tree_outlined, size: 15),
                label: const Text('Draw Formats',
                    style: TextStyle(fontSize: 11.5)),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  widget.db.publishRoadToFinalBracket(
                    widget.tournament.id,
                    !isPublished,
                  );
                  setState(() {});
                },
                icon: Icon(
                  isPublished ? Icons.visibility_off_outlined : Icons.public,
                  size: 15,
                ),
                label: Text(
                  isPublished ? 'Unpublish Bracket' : 'Publish Bracket',
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildValidationBanner(List<String> errors) {
    if (errors.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: errors
            .map((e) => Text('• $e',
                style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFFB91C1C),
                    fontWeight: FontWeight.w600)))
            .toList(),
      ),
    );
  }

  Widget _buildDesktopBracket(
    List<List<TournamentBracketSlot>> rounds,
    TournamentBracketSlot? thirdPlaceSlot,
    TournamentStructureConfig? cfg,
    List<String> validationErrors,
  ) {
    const double cardWidth = 236;
    const double cardHeight = 128;
    const double colGap = 44;
    const double baseGap = 16;
    const double outerPad = 24;
    const double headerOffset = 40;
    const double trophySectionHeight = 112;

    // Build symmetric mirrored columns:
    // Left half of earlier rounds -> Center (Final + Trophy) -> Right half of earlier rounds
    final List<_BracketColumnData> displayColumns = [];
    if (rounds.length <= 1) {
      displayColumns.add(_BracketColumnData(
        title: rounds.isNotEmpty && rounds.first.isNotEmpty
            ? rounds.first.first.roundName.toUpperCase()
            : 'FINAL',
        slots: rounds.isNotEmpty ? rounds.first : const [],
        isCenter: true,
      ));
    } else {
      final centerSlots = rounds.last;
      final List<_BracketColumnData> leftCols = [];
      final List<_BracketColumnData> rightCols = [];

      for (int r = 0; r < rounds.length - 1; r++) {
        final rSlots = rounds[r];
        if (rSlots.isEmpty) continue;
        final title = rSlots.first.roundName.toUpperCase();
        final half = (rSlots.length / 2).ceil();
        leftCols.add(_BracketColumnData(
          title: title,
          slots: rSlots.take(half).toList(),
          isCenter: false,
        ));
        final rightSlice = rSlots.skip(half).toList();
        if (rightSlice.isNotEmpty) {
          rightCols.insert(
            0,
            _BracketColumnData(
              title: title,
              slots: rightSlice,
              isCenter: false,
            ),
          );
        }
      }

      displayColumns.addAll(leftCols);
      displayColumns.add(_BracketColumnData(
        title: centerSlots.isNotEmpty
            ? centerSlots.first.roundName.toUpperCase()
            : 'FINAL',
        slots: centerSlots,
        isCenter: true,
      ));
      displayColumns.addAll(rightCols);
    }

    final maxSlotsInCol = displayColumns.fold<int>(
        1, (prev, c) => c.slots.length > prev ? c.slots.length : prev);
    final centerCol = displayColumns.firstWhere(
      (c) => c.isCenter,
      orElse: () => displayColumns.first,
    );
    final double nonCenterMaxH =
        maxSlotsInCol * cardHeight + (maxSlotsInCol - 1).clamp(0, 99) * baseGap;
    final double centerCardsH = centerCol.slots.isEmpty
        ? 0
        : centerCol.slots.length * cardHeight +
            (centerCol.slots.length - 1).clamp(0, 99) * baseGap;
    final double thirdPlaceExtra = thirdPlaceSlot != null ? cardHeight + 36 : 0;

    final double bodyHeight = (nonCenterMaxH + 36).clamp(
        trophySectionHeight + centerCardsH + thirdPlaceExtra + 36, 1200.0);
    final double canvasHeight = headerOffset + bodyHeight + 24;
    final double canvasWidth =
        outerPad * 2 + displayColumns.length * cardWidth + (displayColumns.length - 1).clamp(0, 99) * colGap;

    // Precompute exact Rect for every slot so Positioned cards and CustomPaint lines align 100%
    final Map<String, Rect> slotRects = {};
    final List<TournamentBracketSlot> allPaintedSlots = [];
    double centerColX = outerPad;
    double centerFinalTop = headerOffset + trophySectionHeight;

    for (int c = 0; c < displayColumns.length; c++) {
      final col = displayColumns[c];
      final x = outerPad + c * (cardWidth + colGap);
      if (col.isCenter) {
        centerColX = x;
        final double cardsH = col.slots.isEmpty
            ? 0
            : col.slots.length * cardHeight +
                (col.slots.length - 1).clamp(0, 99) * baseGap;
        final double avail = bodyHeight - trophySectionHeight - thirdPlaceExtra;
        final double startY =
            headerOffset + trophySectionHeight + ((avail - cardsH) / 2).clamp(0.0, avail);
        centerFinalTop = startY;
        for (int i = 0; i < col.slots.length; i++) {
          final slot = col.slots[i];
          slotRects[slot.id] = Rect.fromLTWH(
            x,
            startY + i * (cardHeight + baseGap),
            cardWidth,
            cardHeight,
          );
          allPaintedSlots.add(slot);
        }
      } else {
        final double cardsH = col.slots.isEmpty
            ? 0
            : col.slots.length * cardHeight +
                (col.slots.length - 1).clamp(0, 99) * baseGap;
        // Align non-center columns symmetrically around the Final row's vertical center
        final double targetCenterY = col.slots.length == 1
            ? (centerFinalTop + cardHeight / 2)
            : (headerOffset + trophySectionHeight / 2 + bodyHeight / 2);
        double startY = targetCenterY - cardsH / 2;
        if (startY < headerOffset + 8) startY = headerOffset + 8;
        for (int i = 0; i < col.slots.length; i++) {
          final slot = col.slots[i];
          slotRects[slot.id] = Rect.fromLTWH(
            x,
            startY + i * (cardHeight + baseGap),
            cardWidth,
            cardHeight,
          );
          allPaintedSlots.add(slot);
        }
      }
    }

    final finalSlot = centerCol.slots.where((s) => s.isFinal).firstOrNull ??
        (centerCol.slots.isNotEmpty ? centerCol.slots.last : null);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.isHost) _buildBuilderToolbar(cfg),
          _buildValidationBanner(validationErrors),
          const SizedBox(height: 14),
          if (rounds.isNotEmpty)
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF071124),
                    Color(0xFF0E1D3D),
                    Color(0xFF0B253A),
                  ],
                ),
                border: Border.all(
                  color: const Color(0xFFFBBF24).withValues(alpha: 0.25),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF071124).withValues(alpha: 0.28),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: canvasWidth,
                    height: canvasHeight,
                    child: Stack(
                      children: [
                        // Subtle radial stadium glow behind Trophy
                        Positioned(
                          left: centerColX - 60,
                          top: 0,
                          width: cardWidth + 120,
                          height: 220,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  colors: [
                                    const Color(0xFFFBBF24).withValues(alpha: 0.16),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        // UCL-style Connector Lines
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _BracketConnectorPainter(
                              slotRects: slotRects,
                              slots: allPaintedSlots,
                            ),
                          ),
                        ),
                        // Column Headers
                        for (int c = 0; c < displayColumns.length; c++)
                          Positioned(
                            left: outerPad + c * (cardWidth + colGap),
                            top: 14,
                            width: cardWidth,
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 3),
                                decoration: BoxDecoration(
                                  color: displayColumns[c].isCenter
                                      ? const Color(0xFFFBBF24)
                                          .withValues(alpha: 0.18)
                                      : Colors.white.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: displayColumns[c].isCenter
                                        ? const Color(0xFFFBBF24)
                                            .withValues(alpha: 0.5)
                                        : Colors.white.withValues(alpha: 0.14),
                                  ),
                                ),
                                child: Text(
                                  displayColumns[c].title,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8,
                                    color: displayColumns[c].isCenter
                                        ? const Color(0xFFFDE68A)
                                        : const Color(0xFF6EE7B7),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        // Gold Trophy Centerpiece above Final
                        Positioned(
                          left: centerColX,
                          top: headerOffset + 4,
                          width: cardWidth,
                          height: trophySectionHeight - 10,
                          child: _buildTrophyCenterpiece(finalSlot),
                        ),
                        // Match Cards
                        for (final slot in allPaintedSlots)
                          if (slotRects[slot.id] != null)
                            Positioned(
                              left: slotRects[slot.id]!.left,
                              top: slotRects[slot.id]!.top,
                              width: slotRects[slot.id]!.width,
                              height: slotRects[slot.id]!.height,
                              child: _buildSlotCard(slot),
                            ),
                        // Optional 3rd Place below Final in center column
                        if (thirdPlaceSlot != null)
                          Positioned(
                            left: centerColX,
                            top: centerFinalTop + centerCardsH + 22,
                            width: cardWidth,
                            child: Column(
                              children: [
                                const Text(
                                  'THIRD-PLACE PLAYOFF',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.7,
                                    color: Color(0xFFFDE68A),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                SizedBox(
                                  width: cardWidth,
                                  height: cardHeight,
                                  child: _buildSlotCard(thirdPlaceSlot),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTrophyCenterpiece(TournamentBracketSlot? finalSlot) {
    final winnerId = finalSlot?.winnerId;
    final winnerTeam = (winnerId != null && winnerId.isNotEmpty)
        ? widget.db.teams.where((t) => t.id == winnerId).firstOrNull
        : null;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFDE68A), Color(0xFFF59E0B)],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFBBF24).withValues(alpha: 0.45),
                blurRadius: 18,
                spreadRadius: 2,
              ),
            ],
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.65),
              width: 1.5,
            ),
          ),
          child: const Icon(
            Icons.emoji_events,
            color: Color(0xFF451A03),
            size: 30,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2.5),
          decoration: BoxDecoration(
            color: const Color(0xFFFBBF24).withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFFFBBF24).withValues(alpha: 0.45),
            ),
          ),
          child: Text(
            winnerTeam != null
                ? 'CHAMPION: ${winnerTeam.name.toUpperCase()}'
                : 'ROAD TO THE FINAL',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
              color: Color(0xFFFDE68A),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileBracket(
    List<List<TournamentBracketSlot>> rounds,
    TournamentBracketSlot? thirdPlaceSlot,
    TournamentStructureConfig? cfg,
    List<String> validationErrors,
  ) {
    if (_selectedMobileRound >= rounds.length) {
      _selectedMobileRound = 0;
    }
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        if (widget.isHost) _buildBuilderToolbar(cfg),
        _buildValidationBanner(validationErrors),
        const SizedBox(height: 12),
        if (rounds.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (int r = 0; r < rounds.length; r++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        rounds[r].isNotEmpty
                            ? rounds[r].first.roundName
                            : 'Round ${r + 1}',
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
                      onSelected: (_) =>
                          setState(() => _selectedMobileRound = r),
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
            (rounds.isEmpty || _selectedMobileRound == rounds.length - 1)) ...[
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
      if (inn == null ||
          (inn.totalRuns == 0 && inn.legalBalls == 0 && !inn.isCompleted)) {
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
          _showAddOrEditMatchDialog(slot);
        }
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.94),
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
                const SizedBox(width: 6),
                if (slot.isFinal)
                  _tag('FINAL', const Color(0xFFD97706))
                else if (slot.winnerQualifiesToFinal)
                  _tag('WIN→FINAL', NeoGlassTheme.neonEmerald),
                const Spacer(),
                if (widget.isHost && !isDone) ...[
                  InkWell(
                    onTap: () => _showAddOrEditMatchDialog(slot),
                    child: const Icon(Icons.edit_outlined,
                        size: 14, color: Color(0xFFD97706)),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () {
                      widget.db.deleteManualBracketMatch(
                          widget.tournament.id, slot.id);
                      setState(() {});
                    },
                    child: const Icon(Icons.delete_outline,
                        size: 14, color: Color(0xFFEF4444)),
                  ),
                  const SizedBox(width: 6),
                ],
                _buildStatusBadge(slot, match),
              ],
            ),
            const SizedBox(height: 5),
            _buildTeamRow(
              team: teamA,
              placeholder: slot.sourceA ?? 'TBD',
              score: scoreFor(slot.teamAId),
              isWinner:
                  slot.winnerId != null && slot.winnerId == slot.teamAId,
              isBye: slot.sourceA == 'BYE',
            ),
            const Divider(height: 8, thickness: 0.6),
            _buildTeamRow(
              team: teamB,
              placeholder: slot.sourceB ?? 'TBD',
              score: scoreFor(slot.teamBId),
              isWinner:
                  slot.winnerId != null && slot.winnerId == slot.teamBId,
              isBye: slot.sourceB == 'BYE',
            ),
          ],
        ),
      ),
    );
  }

  Widget _tag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(
            fontSize: 8, fontWeight: FontWeight.w800, color: color),
      ),
    );
  }

  Widget _buildStatusBadge(TournamentBracketSlot slot, MatchModel? match) {
    String label = 'AWAITING TEAMS';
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
      label = 'COMPLETED';
      color = NeoGlassTheme.neonEmerald;
    } else if (match != null) {
      label = 'READY';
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

  void _showAddRoundDialog() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Round'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Round Name',
            hintText: 'e.g. Semifinals, Qualifier 1, Final',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) {
                widget.db.addManualBracketRound(
                    widget.tournament.id, ctrl.text.trim());
                Navigator.pop(ctx);
                setState(() {});
              }
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: NeoGlassTheme.neonEmerald,
                foregroundColor: Colors.white),
            child: const Text('Add Round'),
          ),
        ],
      ),
    );
  }

  void _showRenameRoundDialog(int roundIndex, String currentName) {
    final ctrl = TextEditingController(text: currentName);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Round'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Round Name'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) {
                widget.db.renameManualBracketRound(
                    widget.tournament.id, roundIndex, ctrl.text.trim());
                Navigator.pop(ctx);
                setState(() {});
              }
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: NeoGlassTheme.neonEmerald,
                foregroundColor: Colors.white),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showAddOrEditMatchDialog(TournamentBracketSlot? existing) {
    final cfg = widget.tournament.structureConfig;
    final roundNames = (cfg?.manualRoundNames.isNotEmpty == true)
        ? List<String>.from(cfg!.manualRoundNames)
        : ['Round 1', 'Semifinals', 'Final'];
    int roundIdx = existing?.roundIndex ?? 0;
    if (roundIdx >= roundNames.length) roundIdx = roundNames.length - 1;

    final slotIdCtrl = TextEditingController(text: existing?.id ?? '');
    String modeA = (existing?.teamAId != null && existing!.teamAId!.isNotEmpty)
        ? 'team'
        : 'ref';
    String modeB = (existing?.teamBId != null && existing!.teamBId!.isNotEmpty)
        ? 'team'
        : 'ref';
    String? teamAId = existing?.teamAId;
    String? teamBId = existing?.teamBId;
    final srcACtrl = TextEditingController(text: existing?.sourceA ?? '');
    final srcBCtrl = TextEditingController(text: existing?.sourceB ?? '');
    bool isFinal = existing?.isFinal ?? false;
    bool isThirdPlace = existing?.isThirdPlace ?? false;
    bool loserEliminated = existing?.loserEliminated ?? true;
    bool winnerToFinal = existing?.winnerQualifiesToFinal ?? false;

    final tournTeams = widget.db.teams
        .where((t) => t.tournamentId == widget.tournament.id)
        .toList();
    final otherSlots = (cfg?.bracketSlots ?? [])
        .where((s) => existing == null || s.id != existing.id)
        .toList();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(existing == null
              ? 'Add Road to Final Match'
              : 'Edit ${existing.id}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (existing == null) ...[
                  DropdownButtonFormField<int>(
                    value: roundIdx,
                    decoration: const InputDecoration(labelText: 'Round'),
                    items: roundNames
                        .asMap()
                        .entries
                        .map((e) => DropdownMenuItem(
                            value: e.key, child: Text(e.value)))
                        .toList(),
                    onChanged: (v) => setDlg(() => roundIdx = v ?? 0),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: slotIdCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Match ID / Name (optional)',
                      hintText: 'e.g. SF1, M1, FINAL',
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                _participantSelector(
                  title: 'Team / Participant 1',
                  mode: modeA,
                  teamId: teamAId,
                  srcCtrl: srcACtrl,
                  teams: tournTeams,
                  otherSlots: otherSlots,
                  onModeChanged: (m) => setDlg(() => modeA = m),
                  onTeamChanged: (t) => setDlg(() => teamAId = t),
                ),
                const SizedBox(height: 10),
                _participantSelector(
                  title: 'Team / Participant 2',
                  mode: modeB,
                  teamId: teamBId,
                  srcCtrl: srcBCtrl,
                  teams: tournTeams,
                  otherSlots: otherSlots,
                  onModeChanged: (m) => setDlg(() => modeB = m),
                  onTeamChanged: (t) => setDlg(() => teamBId = t),
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Winner Qualifies to Final'),
                  value: winnerToFinal,
                  onChanged: (v) => setDlg(() => winnerToFinal = v ?? false),
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Loser Eliminated'),
                  value: loserEliminated,
                  onChanged: (v) => setDlg(() => loserEliminated = v ?? true),
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mark as Final Match'),
                  value: isFinal,
                  onChanged: (v) => setDlg(() => isFinal = v ?? false),
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mark as 3rd-Place Match'),
                  value: isThirdPlace,
                  onChanged: (v) => setDlg(() => isThirdPlace = v ?? false),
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
                final tA = modeA == 'team' ? (teamAId ?? '') : '';
                final tB = modeB == 'team' ? (teamBId ?? '') : '';
                final sA = modeA == 'ref' ? srcACtrl.text.trim() : null;
                final sB = modeB == 'ref' ? srcBCtrl.text.trim() : null;
                if (existing == null) {
                  widget.db.addManualBracketMatch(
                    tournamentId: widget.tournament.id,
                    roundIndex: roundIdx,
                    roundName: roundNames[roundIdx],
                    slotId: slotIdCtrl.text.trim(),
                    sourceA: sA,
                    sourceB: sB,
                    teamAId: tA,
                    teamBId: tB,
                    isFinal: isFinal,
                    isThirdPlace: isThirdPlace,
                    loserEliminated: loserEliminated,
                    winnerQualifiesToFinal: winnerToFinal,
                  );
                } else {
                  widget.db.updateManualBracketMatch(
                    tournamentId: widget.tournament.id,
                    slotId: existing.id,
                    sourceA: sA,
                    sourceB: sB,
                    teamAId: tA,
                    teamBId: tB,
                    isFinal: isFinal,
                    isThirdPlace: isThirdPlace,
                    loserEliminated: loserEliminated,
                    winnerQualifiesToFinal: winnerToFinal,
                  );
                }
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

  Widget _participantSelector({
    required String title,
    required String mode,
    required String? teamId,
    required TextEditingController srcCtrl,
    required List<Team> teams,
    required List<TournamentBracketSlot> otherSlots,
    required ValueChanged<String> onModeChanged,
    required ValueChanged<String?> onTeamChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Row(
          children: [
            ChoiceChip(
              label: const Text('Fixed Team', style: TextStyle(fontSize: 10.5)),
              selected: mode == 'team',
              onSelected: (_) => onModeChanged('team'),
            ),
            const SizedBox(width: 6),
            ChoiceChip(
              label: const Text('Winner / Loser / Rank',
                  style: TextStyle(fontSize: 10.5)),
              selected: mode == 'ref',
              onSelected: (_) => onModeChanged('ref'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (mode == 'team')
          DropdownButtonFormField<String?>(
            value: teams.any((t) => t.id == teamId) ? teamId : null,
            hint: const Text('Select Team'),
            items: teams
                .map((t) =>
                    DropdownMenuItem<String?>(value: t.id, child: Text(t.name)))
                .toList(),
            onChanged: onTeamChanged,
          )
        else ...[
          TextField(
            controller: srcCtrl,
            decoration: const InputDecoration(
              hintText: 'e.g. Group 1 #1, Winner of SF1, Winner of Group A Match 1',
            ),
          ),
          const SizedBox(height: 6),
          Builder(
            builder: (_) {
              final groups =
                  widget.tournament.structureConfig?.groups ?? const [];
              final groupLabels = groups.isNotEmpty
                  ? groups.map((g) => g.name).toList()
                  : ['Group 1', 'Group 2'];
              final groupMatches = widget.db.matches
                  .where((m) =>
                      m.tournamentId == widget.tournament.id &&
                      m.bracketSlotId.isEmpty &&
                      m.stage.trim().isNotEmpty)
                  .toList();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'GROUP POSITIONS (WINNER / RUNNER-UP)',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: GlassTokens.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: groupLabels.expand((gName) {
                      return [
                        ActionChip(
                          label: Text('$gName #1 (Winner)',
                              style: const TextStyle(fontSize: 9.5)),
                          onPressed: () => srcCtrl.text = '$gName #1',
                        ),
                        ActionChip(
                          label: Text('$gName #2 (Runner-up)',
                              style: const TextStyle(fontSize: 9.5)),
                          onPressed: () => srcCtrl.text = '$gName #2',
                        ),
                      ];
                    }).toList(),
                  ),
                  if (groupMatches.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    const Text(
                      'GROUP MATCH WINNERS / LOSERS',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: GlassTokens.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: groupMatches.expand((m) {
                        return [
                          ActionChip(
                            label: Text('Winner: ${m.stage}',
                                style: const TextStyle(fontSize: 9.5)),
                            onPressed: () =>
                                srcCtrl.text = 'Winner of ${m.stage}',
                          ),
                          ActionChip(
                            label: Text('Loser: ${m.stage}',
                                style: const TextStyle(fontSize: 9.5)),
                            onPressed: () =>
                                srcCtrl.text = 'Loser of ${m.stage}',
                          ),
                        ];
                      }).toList(),
                    ),
                  ],
                  if (otherSlots.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    const Text(
                      'KNOCKOUT MATCH WINNERS / LOSERS',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: GlassTokens.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: otherSlots.expand((s) {
                        return [
                          ActionChip(
                            label: Text('Winner ${s.id}',
                                style: const TextStyle(fontSize: 9.5)),
                            onPressed: () =>
                                srcCtrl.text = 'Winner of ${s.id}',
                          ),
                          ActionChip(
                            label: Text('Loser ${s.id}',
                                style: const TextStyle(fontSize: 9.5)),
                            onPressed: () =>
                                srcCtrl.text = 'Loser of ${s.id}',
                          ),
                        ];
                      }).toList(),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  void _showDrawTemplatePicker() {
    final cfg = widget.tournament.structureConfig;
    final groups = cfg?.groups ?? [];
    final gNames = groups.isNotEmpty
        ? groups.map((g) => g.name).toList()
        : ['Group 1', 'Group 2'];
    final g1 = gNames[0];
    final g2 = gNames.length >= 2 ? gNames[1] : 'Group 2';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: GlassTokens.bgLightBlue,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Load Road to Final Format',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Optional starter draws. You can edit any match, round, or rule after loading.',
                style:
                    TextStyle(fontSize: 11.5, color: GlassTokens.inkSecondary),
              ),
              const SizedBox(height: 12),
              ListTile(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: const BorderSide(color: GlassTokens.glassHairline)),
                tileColor: Colors.white,
                leading: const Icon(Icons.call_split,
                    color: NeoGlassTheme.neonEmerald),
                title: const Text('Cross-Group Semifinals (2 Groups)',
                    style:
                        TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                subtitle: Text(
                  'SF1: $g1 #1 vs $g2 #2\nSF2: $g2 #1 vs $g1 #2\nFinal: Winner SF1 vs Winner SF2 (Losers Eliminated)',
                  style: const TextStyle(fontSize: 10.5),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _applyDrawTemplate('cross_sf', gNames);
                },
              ),
              const SizedBox(height: 8),
              ListTile(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: const BorderSide(color: GlassTokens.glassHairline)),
                tileColor: Colors.white,
                leading: const Icon(Icons.alt_route, color: Color(0xFF0284C7)),
                title: const Text('Qualifier & Eliminator (Page Playoff)',
                    style:
                        TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                subtitle: Text(
                  'M1: $g1 #1 vs $g2 #1 (W→Final, L→M3)\nM2: $g1 #2 vs $g2 #2 (W→M3, L→Elim)\nM3: Loser M1 vs Winner M2\nFinal: Winner M1 vs Winner M3',
                  style: const TextStyle(fontSize: 10.5),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _applyDrawTemplate('page_playoff', gNames);
                },
              ),
              const SizedBox(height: 8),
              ListTile(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: const BorderSide(color: GlassTokens.glassHairline)),
                tileColor: Colors.white,
                leading:
                    const Icon(Icons.grid_view, color: Color(0xFF7C3AED)),
                title: const Text('Round of 8 (Quarterfinals → SF → Final)',
                    style:
                        TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                subtitle: const Text(
                  'Best for 4+ Groups: QF1..QF4 (Group #1 vs #2) → SF1..SF2 → Final (Losers Eliminated)',
                  style: TextStyle(fontSize: 10.5),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _applyDrawTemplate('round_of_8', gNames);
                },
              ),
              const SizedBox(height: 8),
              ListTile(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: const BorderSide(color: GlassTokens.glassHairline)),
                tileColor: Colors.white,
                leading:
                    const Icon(Icons.account_tree, color: Color(0xFFD97706)),
                title: const Text('Round of 16 (R16 → QF → SF → Final)',
                    style:
                        TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                subtitle: const Text(
                  'Best for 6–8 Groups: 8 R16 matches → 4 QF → 2 SF → Final (Losers Eliminated)',
                  style: TextStyle(fontSize: 10.5),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _applyDrawTemplate('round_of_16', gNames);
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        ],
      ),
    );
  }

  void _applyDrawTemplate(String key, List<String> gNames) {
    final cfg = widget.tournament.structureConfig;
    if (cfg != null) {
      for (final s in List<TournamentBracketSlot>.from(cfg.bracketSlots)) {
        widget.db.deleteManualBracketMatch(widget.tournament.id, s.id);
      }
      cfg.manualRoundNames.clear();
    }

    String g(int idx) =>
        idx < gNames.length ? gNames[idx] : 'Group ${idx + 1}';

    if (key == 'cross_sf') {
      widget.db.addManualBracketRound(widget.tournament.id, 'Semifinals');
      widget.db.addManualBracketRound(widget.tournament.id, 'Final');
      widget.db.addManualBracketMatch(
        tournamentId: widget.tournament.id,
        roundIndex: 0,
        roundName: 'Semifinals',
        slotId: 'SF1',
        sourceA: '${g(0)} #1',
        sourceB: '${g(1)} #2',
        loserEliminated: true,
      );
      widget.db.addManualBracketMatch(
        tournamentId: widget.tournament.id,
        roundIndex: 0,
        roundName: 'Semifinals',
        slotId: 'SF2',
        sourceA: '${g(1)} #1',
        sourceB: '${g(0)} #2',
        loserEliminated: true,
      );
      widget.db.addManualBracketMatch(
        tournamentId: widget.tournament.id,
        roundIndex: 1,
        roundName: 'Final',
        slotId: 'FINAL',
        sourceA: 'Winner of SF1',
        sourceB: 'Winner of SF2',
        isFinal: true,
      );
    } else if (key == 'page_playoff') {
      widget.db.addManualBracketRound(widget.tournament.id, 'Playoffs');
      widget.db.addManualBracketRound(widget.tournament.id, 'Qualifier 2');
      widget.db.addManualBracketRound(widget.tournament.id, 'Grand Final');
      widget.db.addManualBracketMatch(
        tournamentId: widget.tournament.id,
        roundIndex: 0,
        roundName: 'Playoffs',
        slotId: 'M1',
        sourceA: '${g(0)} #1',
        sourceB: '${g(1)} #1',
        winnerQualifiesToFinal: true,
        loserEliminated: false,
      );
      widget.db.addManualBracketMatch(
        tournamentId: widget.tournament.id,
        roundIndex: 0,
        roundName: 'Playoffs',
        slotId: 'M2',
        sourceA: '${g(0)} #2',
        sourceB: '${g(1)} #2',
        loserEliminated: true,
      );
      widget.db.addManualBracketMatch(
        tournamentId: widget.tournament.id,
        roundIndex: 1,
        roundName: 'Qualifier 2',
        slotId: 'M3',
        sourceA: 'Loser of M1',
        sourceB: 'Winner of M2',
        loserEliminated: true,
      );
      widget.db.addManualBracketMatch(
        tournamentId: widget.tournament.id,
        roundIndex: 2,
        roundName: 'Grand Final',
        slotId: 'FINAL',
        sourceA: 'Winner of M1',
        sourceB: 'Winner of M3',
        isFinal: true,
      );
    } else if (key == 'round_of_8') {
      widget.db.addManualBracketRound(widget.tournament.id, 'Quarterfinals');
      widget.db.addManualBracketRound(widget.tournament.id, 'Semifinals');
      widget.db.addManualBracketRound(widget.tournament.id, 'Final');
      final qfPairs = [
        ('${g(0)} #1', '${g(1)} #2'),
        ('${g(1)} #1', '${g(0)} #2'),
        ('${g(2)} #1', '${g(3)} #2'),
        ('${g(3)} #1', '${g(2)} #2'),
      ];
      for (int i = 0; i < 4; i++) {
        widget.db.addManualBracketMatch(
          tournamentId: widget.tournament.id,
          roundIndex: 0,
          roundName: 'Quarterfinals',
          slotId: 'QF${i + 1}',
          sourceA: qfPairs[i].$1,
          sourceB: qfPairs[i].$2,
          loserEliminated: true,
        );
      }
      widget.db.addManualBracketMatch(
        tournamentId: widget.tournament.id,
        roundIndex: 1,
        roundName: 'Semifinals',
        slotId: 'SF1',
        sourceA: 'Winner of QF1',
        sourceB: 'Winner of QF3',
        loserEliminated: true,
      );
      widget.db.addManualBracketMatch(
        tournamentId: widget.tournament.id,
        roundIndex: 1,
        roundName: 'Semifinals',
        slotId: 'SF2',
        sourceA: 'Winner of QF2',
        sourceB: 'Winner of QF4',
        loserEliminated: true,
      );
      widget.db.addManualBracketMatch(
        tournamentId: widget.tournament.id,
        roundIndex: 2,
        roundName: 'Final',
        slotId: 'FINAL',
        sourceA: 'Winner of SF1',
        sourceB: 'Winner of SF2',
        isFinal: true,
      );
    } else if (key == 'round_of_16') {
      widget.db.addManualBracketRound(widget.tournament.id, 'Round of 16');
      widget.db.addManualBracketRound(widget.tournament.id, 'Quarterfinals');
      widget.db.addManualBracketRound(widget.tournament.id, 'Semifinals');
      widget.db.addManualBracketRound(widget.tournament.id, 'Final');
      for (int i = 0; i < 8; i++) {
        final pairBase = (i ~/ 2) * 2;
        final aGrp = i.isEven ? g(pairBase) : g(pairBase + 1);
        final bGrp = i.isEven ? g(pairBase + 1) : g(pairBase);
        widget.db.addManualBracketMatch(
          tournamentId: widget.tournament.id,
          roundIndex: 0,
          roundName: 'Round of 16',
          slotId: 'R16-${i + 1}',
          sourceA: '$aGrp #1',
          sourceB: '$bGrp #2',
          loserEliminated: true,
        );
      }
      for (int i = 0; i < 4; i++) {
        widget.db.addManualBracketMatch(
          tournamentId: widget.tournament.id,
          roundIndex: 1,
          roundName: 'Quarterfinals',
          slotId: 'QF${i + 1}',
          sourceA: 'Winner of R16-${i * 2 + 1}',
          sourceB: 'Winner of R16-${i * 2 + 2}',
          loserEliminated: true,
        );
      }
      widget.db.addManualBracketMatch(
        tournamentId: widget.tournament.id,
        roundIndex: 2,
        roundName: 'Semifinals',
        slotId: 'SF1',
        sourceA: 'Winner of QF1',
        sourceB: 'Winner of QF2',
        loserEliminated: true,
      );
      widget.db.addManualBracketMatch(
        tournamentId: widget.tournament.id,
        roundIndex: 2,
        roundName: 'Semifinals',
        slotId: 'SF2',
        sourceA: 'Winner of QF3',
        sourceB: 'Winner of QF4',
        loserEliminated: true,
      );
      widget.db.addManualBracketMatch(
        tournamentId: widget.tournament.id,
        roundIndex: 3,
        roundName: 'Final',
        slotId: 'FINAL',
        sourceA: 'Winner of SF1',
        sourceB: 'Winner of SF2',
        isFinal: true,
      );
    }
    setState(() {});
  }
}

class _BracketColumnData {
  final String title;
  final List<TournamentBracketSlot> slots;
  final bool isCenter;

  _BracketColumnData({
    required this.title,
    required this.slots,
    required this.isCenter,
  });
}

class _BracketConnectorPainter extends CustomPainter {
  final Map<String, Rect> slotRects;
  final List<TournamentBracketSlot> slots;

  _BracketConnectorPainter({
    required this.slotRects,
    required this.slots,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final winPaint = Paint()
      ..color = const Color(0xFF34D399).withValues(alpha: 0.78)
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke;

    final loserPaint = Paint()
      ..color = const Color(0xFFFBBF24).withValues(alpha: 0.80)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    for (final dst in slots) {
      final dstRect = slotRects[dst.id];
      if (dstRect == null) continue;

      final sources = [dst.sourceA, dst.sourceB];
      for (int sIdx = 0; sIdx < sources.length; sIdx++) {
        final src = sources[sIdx]?.trim() ?? '';
        if (src.isEmpty) continue;
        final isLoser = src.startsWith('Loser');
        String? refId;
        if (src.startsWith('Winner of ')) {
          refId = src.substring('Winner of '.length).trim();
        } else if (src.startsWith('Winner ')) {
          refId = src.substring('Winner '.length).trim();
        } else if (src.startsWith('Loser of ')) {
          refId = src.substring('Loser of '.length).trim();
        } else if (src.startsWith('Loser ')) {
          refId = src.substring('Loser '.length).trim();
        }
        if (refId == null) continue;
        final srcRect = slotRects[refId];
        if (srcRect == null) continue;

        final bool srcIsLeft = srcRect.center.dx <= dstRect.center.dx;
        final double startX = srcIsLeft ? srcRect.right : srcRect.left;
        final double startY = srcRect.center.dy;
        final double endX = srcIsLeft ? dstRect.left : dstRect.right;
        final double endY = dstRect.center.dy + (sIdx == 0 ? -16 : 16);
        final double midX = (startX + endX) / 2;

        final path = Path()
          ..moveTo(startX, startY)
          ..lineTo(midX, startY)
          ..lineTo(midX, endY)
          ..lineTo(endX, endY);

        canvas.drawPath(path, isLoser ? loserPaint : winPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BracketConnectorPainter oldDelegate) => true;
}
