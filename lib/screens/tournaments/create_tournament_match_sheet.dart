import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/models.dart';
import '../../services/mock_database.dart';
import '../scorer/scorer_screen.dart';

/// Fast, beginner-friendly Manual Match Creation dialog for tournaments.
/// Pick 2 teams, choose overs, and tap "Start Match Now" (or "Save for Later")
/// on one clean screen — with optional Playing XI & advanced settings.
class CreateTournamentMatchSheet extends StatefulWidget {
  final MockDatabase db;
  final Tournament tournament;
  final String initialGroupId;

  const CreateTournamentMatchSheet({
    super.key,
    required this.db,
    required this.tournament,
    this.initialGroupId = '',
  });

  static Future<MatchModel?> show(
    BuildContext context,
    MockDatabase db,
    Tournament tournament, {
    String initialGroupId = '',
  }) {
    final tournTeams =
        db.teams.where((t) => t.tournamentId == tournament.id).toList();
    if (tournTeams.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFFDC2626),
          content: Text(
              'Add at least 2 teams to this tournament before creating a match.'),
        ),
      );
      return Future.value(null);
    }
    return showDialog<MatchModel>(
      context: context,
      barrierDismissible: true,
      builder: (_) => CreateTournamentMatchSheet(
        db: db,
        tournament: tournament,
        initialGroupId: initialGroupId,
      ),
    );
  }

  @override
  State<CreateTournamentMatchSheet> createState() =>
      _CreateTournamentMatchSheetState();
}

class _CreateTournamentMatchSheetState
    extends State<CreateTournamentMatchSheet> {
  late List<Team> _teams;
  String? _teamAId;
  String? _teamBId;
  int _pickingSlot = 0; // 0 = picking Team A, 1 = picking Team B

  String _format = 'T20';
  late TextEditingController _stageCtrl;
  late TextEditingController _oversCtrl;
  late TextEditingController _maxBowlerOversCtrl;
  late TextEditingController _playersPerTeamCtrl;
  late TextEditingController _venueCtrl;
  DateTime _dateTime = DateTime.now();

  String _tossWinnerId = '';
  String _tossDecision = 'bat';

  bool _showMoreOptions = false;
  bool _showPlayingXI = false;
  int _xiTab = 0;
  final Set<String> _xiA = {};
  final Set<String> _xiB = {};
  String? _captainAId;
  String? _captainBId;
  String? _keeperAId;
  String? _keeperBId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _teams = widget.db.teams
        .where((t) => t.tournamentId == widget.tournament.id)
        .toList();
    _teamAId = _teams.isNotEmpty ? _teams[0].id : null;
    _teamBId = _teams.length > 1 ? _teams[1].id : null;

    final matchCount = widget.db.matches
            .where((m) => m.tournamentId == widget.tournament.id)
            .length +
        1;
    final defaultOvers = widget.tournament.overs;
    _format = _detectFormat(defaultOvers);
    _stageCtrl = TextEditingController(
      text: '${widget.tournament.shortName} Match $matchCount',
    );
    _oversCtrl = TextEditingController(text: '$defaultOvers');
    _maxBowlerOversCtrl = TextEditingController(
      text: '${(defaultOvers / 5).ceil().clamp(1, defaultOvers)}',
    );
    _playersPerTeamCtrl = TextEditingController(text: '11');
    _venueCtrl = TextEditingController(text: widget.tournament.location);
    _syncDefaultPlayingXI();
  }

  String _detectFormat(int overs) {
    switch (overs) {
      case 10:
        return 'T10';
      case 12:
        return 'T12';
      case 15:
        return 'T15';
      case 20:
        return 'T20';
      case 50:
        return 'ODI';
      default:
        return 'Custom';
    }
  }

  void _applyOversPreset(int overs) {
    setState(() {
      _oversCtrl.text = '$overs';
      _format = _detectFormat(overs);
      _maxBowlerOversCtrl.text = '${(overs / 5).ceil().clamp(1, overs)}';
    });
  }

  void _syncDefaultPlayingXI() {
    final limit = int.tryParse(_playersPerTeamCtrl.text) ?? 11;
    if (_teamAId != null) {
      final squadA =
          widget.db.players.where((p) => p.teamId == _teamAId).toList();
      _xiA
        ..clear()
        ..addAll(squadA.take(limit).map((p) => p.id));
      _captainAId = squadA.isNotEmpty ? squadA.first.id : null;
      _keeperAId = squadA
              .where((p) => p.role == PlayerRole.wicketKeeper)
              .firstOrNull
              ?.id ??
          (squadA.length > 1 ? squadA[1].id : squadA.firstOrNull?.id);
    }
    if (_teamBId != null) {
      final squadB =
          widget.db.players.where((p) => p.teamId == _teamBId).toList();
      _xiB
        ..clear()
        ..addAll(squadB.take(limit).map((p) => p.id));
      _captainBId = squadB.isNotEmpty ? squadB.first.id : null;
      _keeperBId = squadB
              .where((p) => p.role == PlayerRole.wicketKeeper)
              .firstOrNull
              ?.id ??
          (squadB.length > 1 ? squadB[1].id : squadB.firstOrNull?.id);
    }
  }

  @override
  void dispose() {
    _stageCtrl.dispose();
    _oversCtrl.dispose();
    _maxBowlerOversCtrl.dispose();
    _playersPerTeamCtrl.dispose();
    _venueCtrl.dispose();
    super.dispose();
  }

  Team? _getTeam(String? id) =>
      id == null ? null : _teams.where((t) => t.id == id).firstOrNull;

  void _onTeamChipTapped(Team t) {
    setState(() {
      if (_pickingSlot == 0) {
        if (t.id == _teamBId) {
          // Swap cleanly
          _teamBId = _teamAId;
        }
        _teamAId = t.id;
        _pickingSlot = 1; // Auto-advance to Team B for effortless 2-tap flow
      } else {
        if (t.id == _teamAId) {
          _teamAId = _teamBId;
        }
        _teamBId = t.id;
      }
      _tossWinnerId = '';
      _syncDefaultPlayingXI();
    });
  }

  Future<void> _submit({required bool startImmediately}) async {
    if (_teamAId == null ||
        _teamBId == null ||
        _teamAId == _teamBId ||
        _saving) {
      return;
    }
    setState(() => _saving = true);
    final overs =
        (int.tryParse(_oversCtrl.text) ?? widget.tournament.overs).clamp(1, 90);
    final maxBowler = (int.tryParse(_maxBowlerOversCtrl.text) ??
            (overs / 5).ceil().clamp(1, overs))
        .clamp(1, overs);
    final playersLimit =
        (int.tryParse(_playersPerTeamCtrl.text) ?? 11).clamp(2, 15);

    final match = await widget.db.createManualTournamentMatch(
      tournamentId: widget.tournament.id,
      teamAId: _teamAId!,
      teamBId: _teamBId!,
      stage: _stageCtrl.text,
      overs: overs,
      maxOversPerBowler: maxBowler,
      playersPerTeam: playersLimit,
      matchFormat: _format,
      venue: _venueCtrl.text,
      dateTime: _dateTime,
      playingXIA: _xiA.toList(),
      playingXIB: _xiB.toList(),
      captainAId: _captainAId,
      captainBId: _captainBId,
      keeperAId: _keeperAId,
      keeperBId: _keeperBId,
      tossWonBy: _tossWinnerId.isEmpty ? null : _tossWinnerId,
      tossDecision: _tossWinnerId.isEmpty ? null : _tossDecision,
      groupId: widget.initialGroupId,
      startImmediately: startImmediately,
    );

    if (!mounted) return;
    Navigator.of(context).pop(match);
    if (startImmediately) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ScorerScreen(initialMatchId: match.id),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final teamA = _getTeam(_teamAId);
    final teamB = _getTeam(_teamBId);
    final currentOvers = int.tryParse(_oversCtrl.text) ?? widget.tournament.overs;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540, maxHeight: 740),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [
              BoxShadow(
                color: Color(0x280F172A),
                blurRadius: 28,
                offset: Offset(0, 12),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Clean Emerald Header
              Container(
                padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF059669), Color(0xFF0F766E)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.sports_cricket,
                          color: Colors.white, size: 18),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'New Match',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            '${widget.tournament.name} • No fixtures needed',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),

              // Main Content
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Live VS Matchup Banner (tap left or right to choose slot)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _buildSlotBox(
                                slotIndex: 0,
                                label: 'TEAM 1',
                                team: teamA,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: () {
                                  setState(() {
                                    final tmp = _teamAId;
                                    _teamAId = _teamBId;
                                    _teamBId = tmp;
                                    _syncDefaultPlayingXI();
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFF1F5F9),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Text(
                                    'VS',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: _buildSlotBox(
                                slotIndex: 1,
                                label: 'TEAM 2',
                                team: teamB,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // 2. Quick 2-tap Team Grid
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _pickingSlot == 0
                                ? 'Tap to pick Team 1'
                                : 'Tap to pick Team 2',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            '${_teams.length} teams',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _teams.map((t) {
                          final isA = t.id == _teamAId;
                          final isB = t.id == _teamBId;
                          final pCount = widget.db.players
                              .where((p) => p.teamId == t.id)
                              .length;
                          final borderColor = isA
                              ? const Color(0xFF059669)
                              : isB
                                  ? const Color(0xFF2563EB)
                                  : const Color(0xFFE2E8F0);
                          final fillColor = isA
                              ? const Color(0xFFECFDF5)
                              : isB
                                  ? const Color(0xFFEFF6FF)
                                  : Colors.white;
                          return InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => _onTeamChipTapped(t),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 8),
                              decoration: BoxDecoration(
                                color: fillColor,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: borderColor,
                                  width: (isA || isB) ? 1.6 : 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircleAvatar(
                                    radius: 12,
                                    backgroundColor:
                                        t.primaryColor.withValues(alpha: 0.16),
                                    child: Text(
                                      t.shortName,
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w900,
                                        color: t.primaryColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        t.name,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                      Text(
                                        '$pCount players',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (isA || isB) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 5, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: isA
                                            ? const Color(0xFF059669)
                                            : const Color(0xFF2563EB),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        isA ? 'T1' : 'T2',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),

                      // 3. Overs Quick Pick
                      const Text(
                        'How many overs?',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [6, 10, 12, 15, 20, 50].map((ov) {
                                final sel = currentOvers == ov;
                                return ChoiceChip(
                                  label: Text('$ov Ov'),
                                  selected: sel,
                                  selectedColor: const Color(0xFFD1FAE5),
                                  onSelected: (_) => _applyOversPreset(ov),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 78,
                            child: TextField(
                              controller: _oversCtrl,
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.center,
                              decoration: const InputDecoration(
                                labelText: 'Custom',
                                filled: true,
                                fillColor: Colors.white,
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              onChanged: (v) {
                                final n = int.tryParse(v);
                                if (n != null && n > 0) {
                                  setState(() {
                                    _format = _detectFormat(n);
                                    _maxBowlerOversCtrl.text =
                                        '${(n / 5).ceil().clamp(1, n)}';
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // 4. Optional Playing XI & More Options toggles
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ActionChip(
                            avatar: Icon(
                              _showPlayingXI
                                  ? Icons.expand_less
                                  : Icons.groups_outlined,
                              size: 16,
                              color: const Color(0xFF059669),
                            ),
                            label: Text(
                              'Playing XI (${_xiA.length} vs ${_xiB.length})',
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                            backgroundColor: Colors.white,
                            onPressed: () =>
                                setState(() => _showPlayingXI = !_showPlayingXI),
                          ),
                          ActionChip(
                            avatar: Icon(
                              _showMoreOptions
                                  ? Icons.expand_less
                                  : Icons.tune_rounded,
                              size: 16,
                              color: const Color(0xFF475569),
                            ),
                            label: const Text(
                              'Toss, Ground & Rules',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                            backgroundColor: Colors.white,
                            onPressed: () => setState(
                                () => _showMoreOptions = !_showMoreOptions),
                          ),
                        ],
                      ),

                      if (_showPlayingXI) ...[
                        const SizedBox(height: 12),
                        _buildPlayingXISection(teamA, teamB),
                      ],
                      if (_showMoreOptions) ...[
                        const SizedBox(height: 12),
                        _buildMoreOptionsSection(teamA, teamB),
                      ],
                    ],
                  ),
                ),
              ),

              // Bottom Action Bar
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                ),
                child: Row(
                  children: [
                    OutlinedButton(
                      onPressed: _saving ||
                              _teamAId == null ||
                              _teamBId == null ||
                              _teamAId == _teamBId
                          ? null
                          : () => _submit(startImmediately: false),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                      ),
                      child: const Text('Save for Later'),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _saving ||
                                _teamAId == null ||
                                _teamBId == null ||
                                _teamAId == _teamBId
                            ? null
                            : () => _submit(startImmediately: true),
                        icon: _saving
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.play_arrow_rounded, size: 20),
                        label: const Text(
                          'Start Match Now',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSlotBox({
    required int slotIndex,
    required String label,
    required Team? team,
  }) {
    final isPicking = _pickingSlot == slotIndex;
    final accent =
        slotIndex == 0 ? const Color(0xFF059669) : const Color(0xFF2563EB);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => _pickingSlot = slotIndex),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: isPicking ? accent.withValues(alpha: 0.08) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isPicking ? accent : const Color(0xFFE2E8F0),
            width: isPicking ? 1.6 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(
              isPicking ? '$label (Tap below)' : label,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                color: isPicking ? accent : const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              team?.name ?? 'Select Team',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: Color(0xFF0F172A),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMoreOptionsSection(Team? teamA, Team? teamB) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _stageCtrl,
            decoration: const InputDecoration(
              labelText: 'Match Name (e.g. Match 1, Semifinal)',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _maxBowlerOversCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Max Ov / Bowler',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _playersPerTeamCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Players / Team',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (_) => _syncDefaultPlayingXI(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _venueCtrl,
            decoration: const InputDecoration(
              labelText: 'Ground / Venue (Optional)',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: const Icon(Icons.calendar_today, size: 17),
            title: const Text('Match Date & Time', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            subtitle: Text(DateFormat('EEE, dd MMM • hh:mm a').format(_dateTime), style: const TextStyle(fontSize: 11.5)),
            trailing: TextButton(
              onPressed: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _dateTime,
                  firstDate: DateTime(2024),
                  lastDate: DateTime(2030),
                );
                if (d == null || !mounted) return;
                final t = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay.fromDateTime(_dateTime),
                );
                setState(() {
                  _dateTime = DateTime(
                    d.year,
                    d.month,
                    d.day,
                    t?.hour ?? _dateTime.hour,
                    t?.minute ?? _dateTime.minute,
                  );
                });
              },
              child: const Text('Change'),
            ),
          ),
          const Divider(height: 12),
          const Text('Toss (Optional)',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            children: [
              ChoiceChip(
                label: const Text('Decide at Toss'),
                selected: _tossWinnerId.isEmpty,
                onSelected: (_) => setState(() => _tossWinnerId = ''),
              ),
              if (teamA != null)
                ChoiceChip(
                  label: Text('${teamA.shortName} won'),
                  selected: _tossWinnerId == teamA.id,
                  onSelected: (_) => setState(() => _tossWinnerId = teamA.id),
                ),
              if (teamB != null)
                ChoiceChip(
                  label: Text('${teamB.shortName} won'),
                  selected: _tossWinnerId == teamB.id,
                  onSelected: (_) => setState(() => _tossWinnerId = teamB.id),
                ),
            ],
          ),
          if (_tossWinnerId.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Text('Choice: ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ChoiceChip(
                  label: const Text('Bat'),
                  selected: _tossDecision == 'bat',
                  onSelected: (_) => setState(() => _tossDecision = 'bat'),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: const Text('Bowl'),
                  selected: _tossDecision == 'bowl',
                  onSelected: (_) => setState(() => _tossDecision = 'bowl'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPlayingXISection(Team? teamA, Team? teamB) {
    final activeTeam = _xiTab == 0 ? teamA : teamB;
    final activeSet = _xiTab == 0 ? _xiA : _xiB;
    final squad = activeTeam == null
        ? <Player>[]
        : widget.db.players.where((p) => p.teamId == activeTeam.id).toList();
    final limit = int.tryParse(_playersPerTeamCtrl.text) ?? 11;

    return Container(
      padding: const EdgeInsets.all(12),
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
                child: ChoiceChip(
                  label: Text('${teamA?.shortName ?? "T1"} (${_xiA.length}/$limit)'),
                  selected: _xiTab == 0,
                  onSelected: (_) => setState(() => _xiTab = 0),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  label: Text('${teamB?.shortName ?? "T2"} (${_xiB.length}/$limit)'),
                  selected: _xiTab == 1,
                  onSelected: (_) => setState(() => _xiTab = 1),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (squad.isEmpty)
            const Text(
              'No players added to this team yet. You can still start and add players before scoring.',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            )
          else
            ...squad.map((p) {
              final selected = activeSet.contains(p.id);
              final isCap = (_xiTab == 0 ? _captainAId : _captainBId) == p.id;
              final isWk = (_xiTab == 0 ? _keeperAId : _keeperBId) == p.id;
              return Row(
                children: [
                  Checkbox(
                    value: selected,
                    onChanged: (val) {
                      setState(() {
                        if (val == true) {
                          activeSet.add(p.id);
                        } else {
                          activeSet.remove(p.id);
                        }
                      });
                    },
                  ),
                  Expanded(
                    child: Text(p.fullName,
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ),
                  ChoiceChip(
                    label: const Text('C', style: TextStyle(fontSize: 10)),
                    selected: isCap,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) {
                      setState(() {
                        if (_xiTab == 0) {
                          _captainAId = p.id;
                        } else {
                          _captainBId = p.id;
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 4),
                  ChoiceChip(
                    label: const Text('WK', style: TextStyle(fontSize: 10)),
                    selected: isWk,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) {
                      setState(() {
                        if (_xiTab == 0) {
                          _keeperAId = p.id;
                        } else {
                          _keeperBId = p.id;
                        }
                      });
                    },
                  ),
                ],
              );
            }),
        ],
      ),
    );
  }
}
