import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/models.dart';
import '../../services/mock_database.dart';
import '../../theme/neo_glass_theme.dart';
import '../scorer/scorer_screen.dart';

/// 4-step Manual Match Creation wizard for tournaments.
/// Allows organizers to create and start any match between registered teams
/// without requiring pre-generated fixtures.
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
    final tournTeams = db.teams.where((t) => t.tournamentId == tournament.id).toList();
    if (tournTeams.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFFDC2626),
          content: Text('Add at least 2 teams to this tournament before creating a match.'),
        ),
      );
      return Future.value(null);
    }
    return showDialog<MatchModel>(
      context: context,
      barrierDismissible: false,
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
  int _step = 0; // 0: Teams, 1: Config, 2: Playing XI, 3: Confirm
  late List<Team> _teams;
  String? _teamAId;
  String? _teamBId;

  String _format = 'T20';
  late TextEditingController _stageCtrl;
  late TextEditingController _oversCtrl;
  late TextEditingController _maxBowlerOversCtrl;
  late TextEditingController _playersPerTeamCtrl;
  late TextEditingController _venueCtrl;
  DateTime _dateTime = DateTime.now();

  String _tossWinnerId = ''; // '' means decide at toss/later
  String _tossDecision = 'bat';

  int _xiTab = 0; // 0 = Team A, 1 = Team B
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

    final matchCount =
        widget.db.matches.where((m) => m.tournamentId == widget.tournament.id).length + 1;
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

  void _applyFormatPreset(String fmt) {
    setState(() {
      _format = fmt;
      int? overs;
      switch (fmt) {
        case 'T10':
          overs = 10;
          break;
        case 'T12':
          overs = 12;
          break;
        case 'T15':
          overs = 15;
          break;
        case 'T20':
          overs = 20;
          break;
        case 'ODI':
          overs = 50;
          break;
      }
      if (overs != null) {
        _oversCtrl.text = '$overs';
        _maxBowlerOversCtrl.text = '${(overs / 5).ceil().clamp(1, overs)}';
      }
    });
  }

  void _syncDefaultPlayingXI() {
    final limit = int.tryParse(_playersPerTeamCtrl.text) ?? 11;
    if (_teamAId != null) {
      final squadA = widget.db.players.where((p) => p.teamId == _teamAId).toList();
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
      final squadB = widget.db.players.where((p) => p.teamId == _teamBId).toList();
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

  Future<void> _submit({required bool startImmediately}) async {
    if (_teamAId == null || _teamBId == null || _teamAId == _teamBId || _saving) {
      return;
    }
    setState(() => _saving = true);
    final overs = (int.tryParse(_oversCtrl.text) ?? widget.tournament.overs).clamp(1, 90);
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
        MaterialPageRoute(builder: (_) => ScorerScreen(initialMatchId: match.id)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final steps = const ['Teams', 'Config', 'Playing XI', 'Confirm'];
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580, maxHeight: 720),
        child: GlassCard(
          padding: EdgeInsets.zero,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.fromLTRB(18, 14, 10, 12),
                decoration: const BoxDecoration(
                  gradient: NeoGlassTheme.neonGradient,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.sports_cricket, color: Colors.white, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Create Manual Match • ${widget.tournament.shortName}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: List.generate(steps.length, (i) {
                        final active = i == _step;
                        final done = i < _step;
                        return Expanded(
                          child: GestureDetector(
                            onTap: i < _step ? () => setState(() => _step = i) : null,
                            child: Container(
                              margin: EdgeInsets.only(right: i < 3 ? 6 : 0),
                              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                              decoration: BoxDecoration(
                                color: active
                                    ? Colors.white
                                    : done
                                        ? Colors.white.withValues(alpha: 0.28)
                                        : Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${i + 1}. ${steps[i]}',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: active ? const Color(0xFF065F46) : Colors.white,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                ),
              ),

              // Body
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: _buildStepBody(),
                ),
              ),

              // Footer
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.7),
                  border: Border(
                    top: BorderSide(color: Colors.black.withValues(alpha: 0.06)),
                  ),
                ),
                child: Row(
                  children: [
                    if (_step > 0)
                      OutlinedButton.icon(
                        onPressed: _saving ? null : () => setState(() => _step--),
                        icon: const Icon(Icons.arrow_back, size: 16),
                        label: const Text('Back'),
                      )
                    else
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancel'),
                      ),
                    const Spacer(),
                    if (_step < 3)
                      ElevatedButton.icon(
                        onPressed: (_teamAId != null &&
                                _teamBId != null &&
                                _teamAId != _teamBId)
                            ? () => setState(() => _step++)
                            : null,
                        icon: const Icon(Icons.arrow_forward, size: 16),
                        label: const Text('Next'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: NeoGlassTheme.neonEmerald,
                          foregroundColor: Colors.white,
                        ),
                      )
                    else ...[
                      OutlinedButton(
                        onPressed: _saving ? null : () => _submit(startImmediately: false),
                        child: const Text('Save as Upcoming'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: _saving ? null : () => _submit(startImmediately: true),
                        icon: _saving
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.play_arrow_rounded, size: 18),
                        label: const Text('Start Live Scoring'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: NeoGlassTheme.neonEmerald,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepBody() {
    switch (_step) {
      case 0:
        return _buildStepTeams();
      case 1:
        return _buildStepConfig();
      case 2:
        return _buildStepPlayingXI();
      case 3:
        return _buildStepConfirm();
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildStepTeams() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Select Team A & Team B',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: GlassTokens.inkPrimary),
        ),
        const SizedBox(height: 4),
        const Text(
          'Pick any two registered teams from this tournament. Fixtures are not required.',
          style: TextStyle(fontSize: 12, color: GlassTokens.inkSecondary),
        ),
        const SizedBox(height: 14),
        _buildTeamSelector(
          label: 'Team A',
          selectedId: _teamAId,
          excludedId: _teamBId,
          onSelect: (id) {
            setState(() {
              _teamAId = id;
              _tossWinnerId = '';
              _syncDefaultPlayingXI();
            });
          },
        ),
        const SizedBox(height: 14),
        _buildTeamSelector(
          label: 'Team B',
          selectedId: _teamBId,
          excludedId: _teamAId,
          onSelect: (id) {
            setState(() {
              _teamBId = id;
              _tossWinnerId = '';
              _syncDefaultPlayingXI();
            });
          },
        ),
      ],
    );
  }

  Widget _buildTeamSelector({
    required String label,
    required String? selectedId,
    required String? excludedId,
    required ValueChanged<String> onSelect,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: GlassTokens.inkSecondary)),
        const SizedBox(height: 8),
        ..._teams.map((t) {
          final isSelected = t.id == selectedId;
          final isDisabled = t.id == excludedId;
          final pCount = widget.db.players.where((p) => p.teamId == t.id).length;
          return GestureDetector(
            onTap: isDisabled ? null : () => onSelect(t.id),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isSelected
                    ? NeoGlassTheme.neonEmerald.withValues(alpha: 0.10)
                    : isDisabled
                        ? Colors.black.withValues(alpha: 0.03)
                        : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? NeoGlassTheme.neonEmerald
                      : Colors.black.withValues(alpha: 0.08),
                  width: isSelected ? 1.6 : 1,
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: t.primaryColor.withValues(alpha: 0.18),
                    child: Text(
                      t.shortName,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: t.primaryColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.name,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: isDisabled
                                ? GlassTokens.inkMuted
                                : GlassTokens.inkPrimary,
                          ),
                        ),
                        Text(
                          '$pCount registered players${isDisabled ? ' • Selected as opponent' : ''}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: GlassTokens.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isSelected)
                    const Icon(Icons.check_circle,
                        color: NeoGlassTheme.neonEmerald, size: 20),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildStepConfig() {
    final teamA = _getTeam(_teamAId);
    final teamB = _getTeam(_teamBId);
    final formats = const ['T10', 'T12', 'T15', 'T20', 'ODI', 'Custom'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _stageCtrl,
          decoration: const InputDecoration(
            labelText: 'Match Title / Stage',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 12),
        const Text('Match Format',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: GlassTokens.inkSecondary)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: formats.map((f) {
            final sel = _format == f;
            return ChoiceChip(
              label: Text(f),
              selected: sel,
              selectedColor: NeoGlassTheme.neonEmerald.withValues(alpha: 0.18),
              onSelected: (_) => _applyFormatPreset(f),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _oversCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Overs',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (_) => setState(() => _format = 'Custom'),
              ),
            ),
            const SizedBox(width: 10),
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
        const SizedBox(height: 12),
        TextField(
          controller: _venueCtrl,
          decoration: const InputDecoration(
            labelText: 'Ground / Venue (Optional)',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 12),
        ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          leading: const Icon(Icons.calendar_today, size: 18),
          title: const Text('Match Date & Time'),
          subtitle: Text(DateFormat('EEE, dd MMM yyyy • hh:mm a').format(_dateTime)),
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
        const Divider(),
        const Text('Toss (Optional — or decide at match start)',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: GlassTokens.inkSecondary)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Decide Later'),
              selected: _tossWinnerId.isEmpty,
              onSelected: (_) => setState(() => _tossWinnerId = ''),
            ),
            if (teamA != null)
              ChoiceChip(
                label: Text('${teamA.shortName} won toss'),
                selected: _tossWinnerId == teamA.id,
                onSelected: (_) => setState(() => _tossWinnerId = teamA.id),
              ),
            if (teamB != null)
              ChoiceChip(
                label: Text('${teamB.shortName} won toss'),
                selected: _tossWinnerId == teamB.id,
                onSelected: (_) => setState(() => _tossWinnerId = teamB.id),
              ),
          ],
        ),
        if (_tossWinnerId.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              const Text('Decision: ',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Bat First'),
                selected: _tossDecision == 'bat',
                onSelected: (_) => setState(() => _tossDecision = 'bat'),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Bowl First'),
                selected: _tossDecision == 'bowl',
                onSelected: (_) => setState(() => _tossDecision = 'bowl'),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildStepPlayingXI() {
    final teamA = _getTeam(_teamAId);
    final teamB = _getTeam(_teamBId);
    final activeTeam = _xiTab == 0 ? teamA : teamB;
    final activeSet = _xiTab == 0 ? _xiA : _xiB;
    final squad = activeTeam == null
        ? <Player>[]
        : widget.db.players.where((p) => p.teamId == activeTeam.id).toList();
    final limit = int.tryParse(_playersPerTeamCtrl.text) ?? 11;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: ChoiceChip(
                label: Text('${teamA?.shortName ?? "Team A"} (${_xiA.length}/$limit)'),
                selected: _xiTab == 0,
                onSelected: (_) => setState(() => _xiTab = 0),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ChoiceChip(
                label: Text('${teamB?.shortName ?? "Team B"} (${_xiB.length}/$limit)'),
                selected: _xiTab == 1,
                onSelected: (_) => setState(() => _xiTab = 1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (squad.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text(
              'No players registered in this team yet. You can still save/start and add players during match setup.',
              style: TextStyle(fontSize: 12, color: GlassTokens.inkSecondary),
            ),
          )
        else ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${activeTeam?.name} Playing XI (${activeSet.length} selected)',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
              ),
              TextButton(
                onPressed: () {
                  setState(() {
                    if (activeSet.length == squad.length || activeSet.length >= limit) {
                      activeSet.clear();
                    } else {
                      activeSet
                        ..clear()
                        ..addAll(squad.take(limit).map((p) => p.id));
                    }
                  });
                },
                child: Text(activeSet.isEmpty ? 'Auto Select' : 'Clear'),
              ),
            ],
          ),
          ...squad.map((p) {
            final selected = activeSet.contains(p.id);
            final isCap = (_xiTab == 0 ? _captainAId : _captainBId) == p.id;
            final isWk = (_xiTab == 0 ? _keeperAId : _keeperBId) == p.id;
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: selected
                    ? NeoGlassTheme.neonEmerald.withValues(alpha: 0.08)
                    : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.black.withValues(alpha: 0.07)),
              ),
              child: Row(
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
                    child: Text(
                      p.fullName,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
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
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _buildStepConfirm() {
    final teamA = _getTeam(_teamAId);
    final teamB = _getTeam(_teamBId);
    final tossTeam = _getTeam(_tossWinnerId);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Text(
              '${teamA?.name ?? "Team A"}  vs  ${teamB?.name ?? "Team B"}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 12),
          _confirmRow('Stage', _stageCtrl.text),
          _confirmRow('Format', '$_format (${_oversCtrl.text} overs)'),
          _confirmRow('Max Overs / Bowler', '${_maxBowlerOversCtrl.text} overs'),
          _confirmRow('Players / Team', _playersPerTeamCtrl.text),
          _confirmRow('Venue', _venueCtrl.text.isEmpty ? 'Tournament Ground' : _venueCtrl.text),
          _confirmRow('Date & Time', DateFormat('dd MMM yyyy, hh:mm a').format(_dateTime)),
          _confirmRow(
            'Toss',
            tossTeam == null
                ? 'Decide before scoring'
                : '${tossTeam.shortName} won & elected to $_tossDecision',
          ),
          _confirmRow('Playing XI', '${teamA?.shortName}: ${_xiA.length} • ${teamB?.shortName}: ${_xiB.length}'),
        ],
      ),
    );
  }

  Widget _confirmRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 12, color: GlassTokens.inkSecondary)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
