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
    const double cardWidth = 240;
    const double cardHeight = 128;
    const double colGap = 42;
    const double baseGap = 16;

    final maxMatchesInAnyRound = rounds.fold<int>(
        1, (prev, r) => r.length > prev ? r.length : prev);
    final totalHeight =
        (maxMatchesInAnyRound * (cardHeight + baseGap)) + 64;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.isHost) _buildBuilderToolbar(cfg),
          _buildValidationBanner(validationErrors),
          const SizedBox(height: 14),
          if (rounds.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: rounds.length * (cardWidth + colGap) + 20,
                height: totalHeight,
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
                            for (final slot in rounds[r])
                              Padding(
                                padding: const EdgeInsets.only(
                                    bottom: baseGap, right: colGap),
                                child: SizedBox(
                                  width: cardWidth,
                                  height: cardHeight,
                                  child: _buildSlotCard(slot),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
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
              hintText: 'e.g. Winner of M1, Loser of SF1, Group A #1',
            ),
          ),
          if (otherSlots.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(
                spacing: 4,
                runSpacing: 4,
                children: otherSlots.expand((s) {
                  return [
                    ActionChip(
                      label: Text('Winner ${s.id}',
                          style: const TextStyle(fontSize: 9.5)),
                      onPressed: () => srcCtrl.text = 'Winner of ${s.id}',
                    ),
                    ActionChip(
                      label: Text('Loser ${s.id}',
                          style: const TextStyle(fontSize: 9.5)),
                      onPressed: () => srcCtrl.text = 'Loser of ${s.id}',
                    ),
                  ];
                }).toList(),
              ),
            ),
        ],
      ],
    );
  }
}
