import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/models.dart';
import '../../services/mock_database.dart';

/// Pre-match Playing XI confirmation & selector for tournament matches:
/// 1. If teams already have a Playing XI from an earlier match, asks the scorer
///    whether the same 11 are playing or if they want to make changes.
/// 2. In edit mode (or when a 15+ player squad needs 11 selected), lets the
///    scorer pick up to 11 players, add new players to the squad, and mark
///    Captain (C), Vice-Captain (VC), and Wicket Keeper (WK).
class TournamentPlayingXiDialog extends StatefulWidget {
  final MatchModel match;
  final MockDatabase db;
  final VoidCallback onStartMatch;

  const TournamentPlayingXiDialog({
    super.key,
    required this.match,
    required this.db,
    required this.onStartMatch,
  });

  static Future<void> show(
    BuildContext context, {
    required MatchModel match,
    required MockDatabase db,
    required VoidCallback onStartMatch,
  }) {
    return showDialog(
      context: context,
      builder: (ctx) => TournamentPlayingXiDialog(
        match: match,
        db: db,
        onStartMatch: onStartMatch,
      ),
    );
  }

  @override
  State<TournamentPlayingXiDialog> createState() =>
      _TournamentPlayingXiDialogState();
}

class _TournamentPlayingXiDialogState extends State<TournamentPlayingXiDialog>
    with SingleTickerProviderStateMixin {
  late bool _isEditingSquad;
  late TabController _tabController;

  late Set<String> _xiA;
  late Set<String> _xiB;
  String? _cA;
  String? _vcA;
  String? _wkA;
  String? _cB;
  String? _vcB;
  String? _wkB;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    final rec = widget.db.getRecommendedPlayingXIForMatch(widget.match);
    _xiA = (widget.match.playingXIA.isNotEmpty ? widget.match.playingXIA : rec.xiA)
        .toSet();
    _xiB = (widget.match.playingXIB.isNotEmpty ? widget.match.playingXIB : rec.xiB)
        .toSet();
    _cA = widget.match.captainAId ?? rec.cA;
    _vcA = widget.match.viceCaptainAId ?? rec.vcA;
    _wkA = widget.match.keeperAId ?? rec.wkA;
    _cB = widget.match.captainBId ?? rec.cB;
    _vcB = widget.match.viceCaptainBId ?? rec.vcB;
    _wkB = widget.match.keeperBId ?? rec.wkB;

    final hasPrev = widget.db.hasPreviousPlayingXIForMatch(widget.match);
    // If teams already played in an earlier match, show the fast "Same 11 or Change?" prompt first.
    // Otherwise open the Playing XI + C/VC/WK selector directly.
    _isEditingSquad = !hasPrev;
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _playerName(String? id) {
    if (id == null || id.isEmpty) return 'Not set';
    return widget.db.getPlayer(id)?.fullName ?? 'Not set';
  }

  @override
  Widget build(BuildContext context) {
    final teamA = widget.db.getTeam(widget.match.teamAId);
    final teamB = widget.db.getTeam(widget.match.teamBId);
    final nameA = teamA?.name ?? 'Team A';
    final nameB = teamB?.name ?? 'Team B';

    if (!_isEditingSquad) {
      return AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.groups_rounded, color: Color(0xFF009270), size: 22),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Same Playing XI or Changes?',
                style: TextStyle(
                  color: Color(0xFF0F172A),
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'These teams already played in this tournament. Do you want to start with the same Playing 11, or change players / Captain / VC / WK?',
                style: TextStyle(color: Color(0xFF475569), fontSize: 12.5, height: 1.4),
              ),
              const SizedBox(height: 12),
              _buildTeamSummaryTile(
                teamName: nameA,
                xiCount: _xiA.length,
                cName: _playerName(_cA),
                vcName: _playerName(_vcA),
                wkName: _playerName(_wkA),
              ),
              const SizedBox(height: 8),
              _buildTeamSummaryTile(
                teamName: nameB,
                xiCount: _xiB.length,
                cName: _playerName(_cB),
                vcName: _playerName(_vcB),
                wkName: _playerName(_wkB),
              ),
            ],
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        actions: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => setState(() => _isEditingSquad = true),
                  icon: const Icon(Icons.edit_rounded, size: 15),
                  label: const Text('Change XI / Squad', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF0F172A),
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    widget.db.applySamePlayingXIFromPrevious(widget.match);
                    Navigator.pop(context);
                    widget.onStartMatch();
                  },
                  icon: const Icon(Icons.play_arrow_rounded, size: 17),
                  label: const Text('Same XI • Start', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF009270),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    }

    final squadA = widget.db.getTeamPlayers(widget.match.teamAId);
    final squadB = widget.db.getTeamPlayers(widget.match.teamBId);

    return Dialog(
      backgroundColor: const Color(0xFFF8FAFC),
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 10, 8),
              child: Row(
                children: [
                  const Icon(Icons.fact_check_rounded, color: Color(0xFF009270), size: 22),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Select Playing 11 (C, VC, WK)',
                          style: TextStyle(color: Color(0xFF0F172A), fontSize: 15, fontWeight: FontWeight.w900),
                        ),
                        Text(
                          'Pick up to 11 players from squad and mark C, VC & WK',
                          style: TextStyle(color: Color(0xFF64748B), fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Color(0xFF475569)),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Team Tabs
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: TabBar(
                  controller: _tabController,
                  indicator: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  labelColor: const Color(0xFF0F172A),
                  unselectedLabelColor: const Color(0xFF64748B),
                  labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  tabs: [
                    Tab(text: '$nameA (${_xiA.length}/11)'),
                    Tab(text: '$nameB (${_xiB.length}/11)'),
                  ],
                ),
              ),
            ),

            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(color: Color(0xFFDC2626), fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ),

            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildTeamXiEditor(
                    teamId: widget.match.teamAId,
                    teamName: nameA,
                    squad: squadA,
                    selectedSet: _xiA,
                    captainId: _cA,
                    vcId: _vcA,
                    wkId: _wkA,
                    onCaptain: (id) => setState(() => _cA = id),
                    onVc: (id) => setState(() => _vcA = id),
                    onWk: (id) => setState(() => _wkA = id),
                  ),
                  _buildTeamXiEditor(
                    teamId: widget.match.teamBId,
                    teamName: nameB,
                    squad: squadB,
                    selectedSet: _xiB,
                    captainId: _cB,
                    vcId: _vcB,
                    wkId: _wkB,
                    onCaptain: (id) => setState(() => _cB = id),
                    onVc: (id) => setState(() => _vcB = id),
                    onWk: (id) => setState(() => _wkB = id),
                  ),
                ],
              ),
            ),

            // Confirm Footer
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _saveAndStart,
                  icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                  label: const Text(
                    'Save Playing 11 & Start Match',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF009270),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTeamSummaryTile({
    required String teamName,
    required int xiCount,
    required String cName,
    required String vcName,
    required String wkName,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  teamName,
                  style: const TextStyle(color: Color(0xFF0F172A), fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '$xiCount Players',
                  style: const TextStyle(color: Color(0xFF047857), fontSize: 10.5, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'C: $cName • VC: $vcName • WK: $wkName',
            style: const TextStyle(color: Color(0xFF64748B), fontSize: 11),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildTeamXiEditor({
    required String teamId,
    required String teamName,
    required List<Player> squad,
    required Set<String> selectedSet,
    required String? captainId,
    required String? vcId,
    required String? wkId,
    required ValueChanged<String?> onCaptain,
    required ValueChanged<String?> onVc,
    required ValueChanged<String?> onWk,
  }) {
    final targetMax = squad.length >= 11 ? 11 : squad.length;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: Row(
            children: [
              Text(
                'Squad (${squad.length}) • Selected: ${selectedSet.length}/$targetMax',
                style: const TextStyle(color: Color(0xFF334155), fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => _showAddPlayerDialog(
                  teamId: teamId,
                  teamName: teamName,
                  selectedSet: selectedSet,
                ),
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 15, color: Color(0xFF009270)),
                label: const Text(
                  '+ Add Player',
                  style: TextStyle(color: Color(0xFF009270), fontSize: 12, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            itemCount: squad.length,
            itemBuilder: (ctx, i) {
              final p = squad[i];
              final isSelected = selectedSet.contains(p.id);
              final isC = captainId == p.id;
              final isVC = vcId == p.id;
              final isWK = wkId == p.id;

              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: isSelected ? Colors.white : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? const Color(0xFF10B981).withValues(alpha: 0.45) : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Row(
                  children: [
                    Checkbox(
                      value: isSelected,
                      activeColor: const Color(0xFF009270),
                      onChanged: (checked) {
                        setState(() {
                          _errorMessage = null;
                          if (checked == true) {
                            if (selectedSet.length >= 11) {
                              _errorMessage = '$teamName already has 11 players selected.';
                              return;
                            }
                            selectedSet.add(p.id);
                          } else {
                            selectedSet.remove(p.id);
                            if (isC) onCaptain(selectedSet.isNotEmpty ? selectedSet.first : null);
                            if (isVC) onVc(null);
                            if (isWK) onWk(selectedSet.isNotEmpty ? selectedSet.first : null);
                          }
                        });
                      },
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.fullName,
                            style: TextStyle(
                              color: isSelected ? const Color(0xFF0F172A) : const Color(0xFF64748B),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            p.roleString,
                            style: const TextStyle(color: Color(0xFF64748B), fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                    if (isSelected) ...[
                      _roleBadge('C', isC, const Color(0xFFD97706), () => onCaptain(p.id)),
                      const SizedBox(width: 4),
                      _roleBadge('VC', isVC, const Color(0xFF2563EB), () => onVc(isVC ? null : p.id)),
                      const SizedBox(width: 4),
                      _roleBadge('WK', isWK, const Color(0xFF7C3AED), () => onWk(p.id)),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _roleBadge(String label, bool active, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: active ? color : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: active ? color : const Color(0xFFCBD5E1)),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : const Color(0xFF475569),
            fontSize: 10,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }

  void _showAddPlayerDialog({
    required String teamId,
    required String teamName,
    required Set<String> selectedSet,
  }) {
    final nameCtrl = TextEditingController();
    final mobileCtrl = TextEditingController();
    PlayerRole role = PlayerRole.batsman;
    String? err;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Add Player to $teamName', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Player Name *', isDense: true),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: mobileCtrl,
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Mobile Number *', isDense: true),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<PlayerRole>(
                value: role,
                decoration: const InputDecoration(labelText: 'Role', isDense: true),
                items: const [
                  DropdownMenuItem(value: PlayerRole.batsman, child: Text('Batter')),
                  DropdownMenuItem(value: PlayerRole.bowler, child: Text('Bowler')),
                  DropdownMenuItem(value: PlayerRole.allRounder, child: Text('All-Rounder')),
                  DropdownMenuItem(value: PlayerRole.wicketKeeper, child: Text('Wicket Keeper')),
                ],
                onChanged: (v) {
                  if (v != null) setDlg(() => role = v);
                },
              ),
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(err!, style: const TextStyle(color: Colors.red, fontSize: 11.5)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                final name = nameCtrl.text.trim();
                final mobile = mobileCtrl.text.trim();
                if (name.isEmpty || mobile.isEmpty) {
                  setDlg(() => err = 'Name and mobile number are required.');
                  return;
                }
                final added = widget.db.addPlayerToTeam(
                  teamId: teamId,
                  fullName: name,
                  mobileNumber: mobile,
                  role: role,
                );
                setState(() {
                  if (selectedSet.length < 11) {
                    selectedSet.add(added.id);
                  }
                });
                Navigator.pop(ctx);
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF009270), foregroundColor: Colors.white),
              child: const Text('Add Player'),
            ),
          ],
        ),
      ),
    );
  }

  void _saveAndStart() {
    if (_xiA.length < 2) {
      setState(() {
        _errorMessage = 'Please select at least 2 players for Team 1.';
        _tabController.animateTo(0);
      });
      return;
    }
    if (_xiB.length < 2) {
      setState(() {
        _errorMessage = 'Please select at least 2 players for Team 2.';
        _tabController.animateTo(1);
      });
      return;
    }

    final xiAList = _xiA.take(11).toList();
    final xiBList = _xiB.take(11).toList();
    widget.db.setupMatchPlayingXI(
      matchId: widget.match.id,
      playingXIA: xiAList,
      playingXIB: xiBList,
      captainAId: (_cA != null && xiAList.contains(_cA)) ? _cA : xiAList.first,
      captainBId: (_cB != null && xiBList.contains(_cB)) ? _cB : xiBList.first,
      viceCaptainAId: (_vcA != null && xiAList.contains(_vcA)) ? _vcA : null,
      viceCaptainBId: (_vcB != null && xiBList.contains(_vcB)) ? _vcB : null,
      keeperAId: (_wkA != null && xiAList.contains(_wkA)) ? _wkA : xiAList.first,
      keeperBId: (_wkB != null && xiBList.contains(_wkB)) ? _wkB : xiBList.first,
    );

    Navigator.pop(context);
    widget.onStartMatch();
  }
}
