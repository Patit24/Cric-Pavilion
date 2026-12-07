import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/mock_database.dart';
import '../services/tournament_bracket_engine.dart';
import '../theme/neo_glass_theme.dart';
import '../screens/matches/match_detail_screen.dart';

class MatchProgressionBuilder extends StatefulWidget {
  final MockDatabase db;
  final Tournament tournament;
  final TournamentGroupConfig group;
  final bool isHost;

  const MatchProgressionBuilder({
    super.key,
    required this.db,
    required this.tournament,
    required this.group,
    required this.isHost,
  });

  @override
  State<MatchProgressionBuilder> createState() =>
      _MatchProgressionBuilderState();
}

class _MatchProgressionBuilderState extends State<MatchProgressionBuilder> {
  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    final nodes = group.progressionNodes;
    final tournTeams = widget.db.teams
        .where((t) => t.tournamentId == widget.tournament.id)
        .toList();
    final teamNames = {for (final t in tournTeams) t.id: t.name};
    final nodeLabels = {for (final n in nodes) n.id: n.title};

    final validationErrors = nodes.isEmpty
        ? <String>[]
        : TournamentBracketEngine.validateProgressionGraph(nodes);

    final maxRound = nodes.fold<int>(
        0, (prev, n) => n.roundIndex > prev ? n.roundIndex : prev);
    final rounds = nodes.isEmpty
        ? <List<CustomProgressionNode>>[]
        : List.generate(
            maxRound + 1,
            (r) => nodes.where((n) => n.roundIndex == r).toList()
              ..sort((a, b) => a.matchNumber.compareTo(b.matchNumber)),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.isHost) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (group.teamIds.length >= 4)
                OutlinedButton.icon(
                  onPressed: () {
                    final preset = TournamentBracketEngine
                        .buildModifiedKnockout4TeamPreset(group.teamIds);
                    widget.db.setGroupProgressionNodes(
                      tournamentId: widget.tournament.id,
                      groupId: group.id,
                      nodes: preset,
                    );
                    setState(() {});
                  },
                  icon: const Icon(Icons.auto_awesome, size: 14),
                  label: const Text('4-Team Modified KO Preset',
                      style: TextStyle(fontSize: 11)),
                ),
              if (group.teamIds.length >= 2)
                OutlinedButton.icon(
                  onPressed: () {
                    final preset = TournamentBracketEngine
                        .buildDirectKnockoutGroupPreset(group.teamIds);
                    widget.db.setGroupProgressionNodes(
                      tournamentId: widget.tournament.id,
                      groupId: group.id,
                      nodes: preset,
                    );
                    setState(() {});
                  },
                  icon: const Icon(Icons.account_tree, size: 14),
                  label: const Text('Direct KO Preset',
                      style: TextStyle(fontSize: 11)),
                ),
              OutlinedButton.icon(
                onPressed: () => _showAddOrEditNodeDialog(context, null),
                icon: const Icon(Icons.add, size: 14),
                label: const Text('Add Match', style: TextStyle(fontSize: 11)),
              ),
              if (nodes.isNotEmpty && validationErrors.isEmpty)
                ElevatedButton.icon(
                  onPressed: () {
                    final created = widget.db.generateGroupProgressionFixtures(
                      tournamentId: widget.tournament.id,
                      groupId: group.id,
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: NeoGlassTheme.neonEmerald,
                        content: Text(
                            'Synced ${created.length} ready match(es) for ${group.name}.'),
                      ),
                    );
                    setState(() {});
                  },
                  icon: const Icon(Icons.play_circle_outline, size: 14),
                  label: const Text('Generate Ready Fixtures',
                      style: TextStyle(fontSize: 11)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: NeoGlassTheme.neonEmerald,
                    foregroundColor: Colors.white,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        if (validationErrors.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFCA5A5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: validationErrors
                  .map((e) => Text('• $e',
                      style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFFB91C1C),
                          fontWeight: FontWeight.w600)))
                  .toList(),
            ),
          ),
        if (nodes.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No progression matches defined yet. Add matches or apply a preset above.',
              style: TextStyle(fontSize: 12, color: GlassTokens.inkSecondary),
            ),
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int r = 0; r < rounds.length; r++)
                  Container(
                    width: 245,
                    margin: const EdgeInsets.only(right: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rounds[r].isNotEmpty
                              ? rounds[r].first.roundName.toUpperCase()
                              : 'ROUND ${r + 1}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                            color: NeoGlassTheme.neonEmerald,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...rounds[r].map(
                          (node) => _buildNodeCard(
                            context,
                            node,
                            teamNames,
                            nodeLabels,
                          ),
                        ),
                      ],
                    ),
                  ),
                // Qualified & Eliminated summary column
                SizedBox(
                  width: 210,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'OUTCOME',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: Color(0xFF0284C7),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildOutcomeCard(
                        title: 'QUALIFIED (${group.qualifiedTeamIds.length}/${group.qualifyingCount})',
                        color: NeoGlassTheme.neonEmerald,
                        teamIds: group.qualifiedTeamIds,
                        teamNames: teamNames,
                        emptyText: 'Awaiting qualifiers',
                      ),
                      const SizedBox(height: 10),
                      _buildOutcomeCard(
                        title: 'ELIMINATED (${group.eliminatedTeamIds.length})',
                        color: const Color(0xFFDC2626),
                        teamIds: group.eliminatedTeamIds,
                        teamNames: teamNames,
                        emptyText: 'None eliminated yet',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildNodeCard(
    BuildContext context,
    CustomProgressionNode node,
    Map<String, String> teamNames,
    Map<String, String> nodeLabels,
  ) {
    final linkedMatch = node.matchId != null
        ? widget.db.matches.where((m) => m.id == node.matchId).firstOrNull
        : null;
    final labelA = node.resolvedTeamAId != null
        ? (teamNames[node.resolvedTeamAId] ?? node.resolvedTeamAId!)
        : node.participantA.displayLabel(teamNames, nodeLabels);
    final labelB = node.resolvedTeamBId != null
        ? (teamNames[node.resolvedTeamBId] ?? node.resolvedTeamBId!)
        : node.participantB.displayLabel(teamNames, nodeLabels);

    final isLive = linkedMatch?.status == MatchStatus.live ||
        linkedMatch?.status == MatchStatus.inningsBreak;
    final isDone = node.isCompleted || linkedMatch?.status == MatchStatus.completed;
    final statusLabel = isDone
        ? 'COMPLETED'
        : (isLive
            ? 'LIVE'
            : (node.isResolved ? 'READY' : 'AWAITING TEAMS'));
    final statusColor = isDone
        ? NeoGlassTheme.neonEmerald
        : (isLive
            ? const Color(0xFFE11D48)
            : (node.isResolved ? const Color(0xFF0284C7) : GlassTokens.inkMuted));

    return InkWell(
      onTap: () {
        if (linkedMatch != null) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => MatchDetailScreen(matchId: linkedMatch.id),
            ),
          );
        } else if (widget.isHost) {
          _showAddOrEditNodeDialog(context, node);
        }
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isLive
                ? const Color(0xFFE11D48)
                : (isDone
                    ? NeoGlassTheme.neonEmerald.withValues(alpha: 0.6)
                    : GlassTokens.glassHairline),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${node.id} • ${node.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: GlassTokens.inkPrimary,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w800,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            _teamLine(
              label: labelA,
              isWinner: node.winnerId != null &&
                  node.winnerId == node.resolvedTeamAId,
              isResolved: node.resolvedTeamAId != null,
            ),
            const Divider(height: 8, thickness: 0.6),
            _teamLine(
              label: labelB,
              isWinner: node.winnerId != null &&
                  node.winnerId == node.resolvedTeamBId,
              isResolved: node.resolvedTeamBId != null,
            ),
            if (node.winnerQualifies || node.loserEliminated) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 4,
                children: [
                  if (node.winnerQualifies)
                    _rulePill(
                      'Winner Qualifies${node.qualificationSlot != null ? ' #${node.qualificationSlot}' : ''}',
                      NeoGlassTheme.neonEmerald,
                    ),
                  if (node.loserEliminated)
                    _rulePill('Loser Eliminated', const Color(0xFFDC2626)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _teamLine({
    required String label,
    required bool isWinner,
    required bool isResolved,
  }) {
    return Row(
      children: [
        Icon(
          isResolved ? Icons.shield : Icons.hourglass_empty,
          size: 13,
          color: isWinner
              ? NeoGlassTheme.neonEmerald
              : (isResolved ? GlassTokens.inkSecondary : GlassTokens.inkMuted),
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
                  : (isResolved
                      ? GlassTokens.inkPrimary
                      : GlassTokens.inkSecondary),
            ),
          ),
        ),
        if (isWinner)
          const Icon(Icons.check_circle,
              size: 13, color: NeoGlassTheme.neonEmerald),
      ],
    );
  }

  Widget _rulePill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        text,
        style: TextStyle(
            fontSize: 9, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }

  Widget _buildOutcomeCard({
    required String title,
    required Color color,
    required List<String> teamIds,
    required Map<String, String> teamNames,
    required String emptyText,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
                fontSize: 10, fontWeight: FontWeight.w800, color: color),
          ),
          const SizedBox(height: 6),
          if (teamIds.isEmpty)
            Text(emptyText,
                style:
                    const TextStyle(fontSize: 11, color: GlassTokens.inkMuted))
          else
            ...teamIds.asMap().entries.map((e) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '${e.key + 1}. ${teamNames[e.value] ?? e.value}',
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: GlassTokens.inkPrimary),
                  ),
                )),
        ],
      ),
    );
  }

  void _showAddOrEditNodeDialog(
      BuildContext context, CustomProgressionNode? existing) {
    final nodes = List<CustomProgressionNode>.from(widget.group.progressionNodes);
    final nextNum = existing?.matchNumber ?? (nodes.length + 1);
    final id = existing?.id ?? 'M$nextNum';
    final titleCtrl = TextEditingController(text: existing?.title ?? 'Match $nextNum');
    final roundCtrl = TextEditingController(text: existing?.roundName ?? 'Round ${(existing?.roundIndex ?? 0) + 1}');
    int roundIdx = existing?.roundIndex ?? 0;

    ProgressionParticipantType typeA =
        existing?.participantA.type ?? ProgressionParticipantType.team;
    String? teamA = existing?.participantA.teamId;
    String? srcA = existing?.participantA.sourceNodeId;

    ProgressionParticipantType typeB =
        existing?.participantB.type ?? ProgressionParticipantType.team;
    String? teamB = existing?.participantB.teamId;
    String? srcB = existing?.participantB.sourceNodeId;

    bool winnerQualifies = existing?.winnerQualifies ?? false;
    bool loserEliminated = existing?.loserEliminated ?? false;
    int? qualSlot = existing?.qualificationSlot;

    final groupTeams = widget.db.teams
        .where((t) => widget.group.teamIds.contains(t.id))
        .toList();
    final otherNodes = nodes.where((n) => n.id != id).toList();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Add Progression Match ($id)' : 'Edit $id'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Match Title'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: roundCtrl,
                        decoration: const InputDecoration(labelText: 'Round Name'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    DropdownButton<int>(
                      value: roundIdx,
                      items: List.generate(
                        5,
                        (i) => DropdownMenuItem(value: i, child: Text('R${i + 1}')),
                      ),
                      onChanged: (v) => setDlg(() => roundIdx = v ?? 0),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _participantPicker(
                  label: 'Participant A',
                  type: typeA,
                  teamId: teamA,
                  sourceId: srcA,
                  teams: groupTeams,
                  otherNodes: otherNodes,
                  onChanged: (t, tid, sid) => setDlg(() {
                    typeA = t;
                    teamA = tid;
                    srcA = sid;
                  }),
                ),
                const SizedBox(height: 8),
                _participantPicker(
                  label: 'Participant B',
                  type: typeB,
                  teamId: teamB,
                  sourceId: srcB,
                  teams: groupTeams,
                  otherNodes: otherNodes,
                  onChanged: (t, tid, sid) => setDlg(() {
                    typeB = t;
                    teamB = tid;
                    srcB = sid;
                  }),
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Winner Qualifies'),
                  value: winnerQualifies,
                  onChanged: (v) => setDlg(() {
                    winnerQualifies = v ?? false;
                    if (winnerQualifies && qualSlot == null) qualSlot = 1;
                    if (!winnerQualifies) qualSlot = null;
                  }),
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Loser Eliminated'),
                  value: loserEliminated,
                  onChanged: (v) => setDlg(() => loserEliminated = v ?? false),
                ),
              ],
            ),
          ),
          actions: [
            if (existing != null)
              TextButton(
                onPressed: () {
                  nodes.removeWhere((n) => n.id == existing.id);
                  widget.db.setGroupProgressionNodes(
                    tournamentId: widget.tournament.id,
                    groupId: widget.group.id,
                    nodes: nodes,
                  );
                  Navigator.pop(ctx);
                  setState(() {});
                },
                child: const Text('Delete', style: TextStyle(color: Colors.red)),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final newNode = CustomProgressionNode(
                  id: id,
                  title: titleCtrl.text.trim(),
                  roundName: roundCtrl.text.trim(),
                  roundIndex: roundIdx,
                  matchNumber: nextNum,
                  participantA: ProgressionParticipantRef(
                    type: typeA,
                    teamId: teamA,
                    sourceNodeId: srcA,
                  ),
                  participantB: ProgressionParticipantRef(
                    type: typeB,
                    teamId: teamB,
                    sourceNodeId: srcB,
                  ),
                  winnerQualifies: winnerQualifies,
                  loserEliminated: loserEliminated,
                  qualificationSlot: qualSlot,
                );
                if (existing != null) {
                  final idx = nodes.indexWhere((n) => n.id == existing.id);
                  if (idx != -1) nodes[idx] = newNode;
                } else {
                  nodes.add(newNode);
                }
                final errs = widget.db.setGroupProgressionNodes(
                  tournamentId: widget.tournament.id,
                  groupId: widget.group.id,
                  nodes: nodes,
                );
                if (errs.isNotEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: Colors.redAccent,
                      content: Text(errs.first),
                    ),
                  );
                  return;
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

  Widget _participantPicker({
    required String label,
    required ProgressionParticipantType type,
    required String? teamId,
    required String? sourceId,
    required List<Team> teams,
    required List<CustomProgressionNode> otherNodes,
    required void Function(ProgressionParticipantType, String?, String?) onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        DropdownButtonFormField<ProgressionParticipantType>(
          value: type,
          isDense: true,
          items: const [
            DropdownMenuItem(value: ProgressionParticipantType.team, child: Text('Team')),
            DropdownMenuItem(value: ProgressionParticipantType.winnerOfMatch, child: Text('Winner of Match')),
            DropdownMenuItem(value: ProgressionParticipantType.loserOfMatch, child: Text('Loser of Match')),
          ],
          onChanged: (t) {
            if (t != null) onChanged(t, teamId, sourceId);
          },
        ),
        const SizedBox(height: 4),
        if (type == ProgressionParticipantType.team)
          DropdownButtonFormField<String?>(
            value: teams.any((t) => t.id == teamId) ? teamId : null,
            isDense: true,
            hint: const Text('Select Team'),
            items: teams
                .map((t) => DropdownMenuItem<String?>(value: t.id, child: Text(t.name)))
                .toList(),
            onChanged: (v) => onChanged(type, v, null),
          )
        else
          DropdownButtonFormField<String?>(
            value: otherNodes.any((n) => n.id == sourceId) ? sourceId : null,
            isDense: true,
            hint: const Text('Select Source Match'),
            items: otherNodes
                .map((n) => DropdownMenuItem<String?>(value: n.id, child: Text('${n.id} (${n.title})')))
                .toList(),
            onChanged: (v) => onChanged(type, null, v),
          ),
      ],
    );
  }
}
