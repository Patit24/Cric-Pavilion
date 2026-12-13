import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../services/firestore_database_service.dart';
import '../../services/mock_database.dart';
import '../../theme/neo_glass_theme.dart';
import '../../utils/image_provider_helper.dart';
import '../../widgets/auth_modal_dialog.dart';
import '../players/player_profile_screen.dart';

/// Public shareable screen for `?teamJoin=<teamId>&tournId=<tournId>` links.
/// Captains and players can view tournament & team details, add themselves
/// individually by mobile number (auto-filling registered players or creating
/// new permanent player + user accounts), and view their match records after login.
class TeamSelfRegisterScreen extends StatefulWidget {
  final String teamId;
  final String? tournamentId;

  const TeamSelfRegisterScreen({
    super.key,
    required this.teamId,
    this.tournamentId,
  });

  @override
  State<TeamSelfRegisterScreen> createState() => _TeamSelfRegisterScreenState();
}

class _TeamSelfRegisterScreenState extends State<TeamSelfRegisterScreen> {
  final _mobileCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  String _role = 'batter';
  bool _autoMatched = false;
  bool _isLookingUp = false;
  String? _errorMsg;

  @override
  void dispose() {
    _mobileCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _onMobileChanged(MockDatabase db, String val) async {
    final norm = MockDatabase.normalizeMobile(val);
    if (norm.length < 10) {
      if (_autoMatched || _isLookingUp) {
        setState(() {
          _autoMatched = false;
          _isLookingUp = false;
        });
      }
      return;
    }

    final localMatch = db.lookupRegisteredIdentityByMobile(val);
    if (localMatch != null) {
      setState(() {
        if (_nameCtrl.text.trim().isEmpty || _autoMatched) {
          _nameCtrl.text = localMatch.name;
        }
        _role = localMatch.role;
        _autoMatched = true;
        _isLookingUp = false;
      });
      return;
    }

    setState(() => _isLookingUp = true);
    final cloudPlayer = await FirestoreDatabaseService.lookupPlayerByMobileInCloud(norm);
    if (!mounted) return;
    if (MockDatabase.normalizeMobile(_mobileCtrl.text) != norm) return;

    if (cloudPlayer != null) {
      if (!db.players.any((p) => p.id == cloudPlayer.id)) {
        db.players.add(cloudPlayer);
      }
      final info = db.lookupRegisteredIdentityByMobile(norm);
      if (info != null) {
        setState(() {
          if (_nameCtrl.text.trim().isEmpty || _autoMatched) {
            _nameCtrl.text = info.name;
          }
          _role = info.role;
          _autoMatched = true;
          _isLookingUp = false;
        });
        return;
      }
    }

    setState(() {
      _autoMatched = false;
      _isLookingUp = false;
    });
  }

  PlayerRole _parseRole(String r) {
    switch (r) {
      case 'bowler':
        return PlayerRole.bowler;
      case 'allrounder':
        return PlayerRole.allRounder;
      case 'wicketkeeper':
        return PlayerRole.wicketKeeper;
      default:
        return PlayerRole.batsman;
    }
  }

  void _submitPlayer(MockDatabase db, Team team) {
    final norm = MockDatabase.normalizeMobile(_mobileCtrl.text);
    final name = _nameCtrl.text.trim();
    if (norm.length < 10) {
      setState(() => _errorMsg = 'Please enter a valid 10-digit mobile number.');
      return;
    }
    if (name.isEmpty) {
      setState(() => _errorMsg = 'Please enter your full name.');
      return;
    }

    final player = db.addOrLinkPlayerToTeam(
      teamId: team.id,
      fullName: name,
      mobileNumber: norm,
      role: _parseRole(_role),
    );

    setState(() {
      _errorMsg = null;
      _mobileCtrl.clear();
      _nameCtrl.clear();
      _role = 'batter';
      _autoMatched = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF009270),
        content: Text('${player.fullName} added to ${team.name} & registered (${player.permanentPlayerCode})!'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final db = context.watch<MockDatabase>();
    final team = db.getTeam(widget.teamId);
    final tournId = widget.tournamentId ?? team?.tournamentId ?? '';
    final tourn = tournId.isNotEmpty ? db.getTournament(tournId) : null;
    final joinUrl = 'https://cricpavilion-750c5.web.app/?teamJoin=${widget.teamId}'
        '${tournId.isNotEmpty ? '&tournId=$tournId' : ''}';

    return GlassScaffoldBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.white.withValues(alpha: 0.9),
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.home_rounded, color: GlassTokens.inkPrimary),
            onPressed: () => Navigator.of(context).pushReplacementNamed('/'),
          ),
          title: const Text(
            'Team Squad & Player Join',
            style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 16, fontWeight: FontWeight.w800),
          ),
          actions: [
            IconButton(
              tooltip: 'Copy Join Link',
              icon: const Icon(Icons.share_rounded, color: Color(0xFF009270)),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: joinUrl));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    backgroundColor: Color(0xFF009270),
                    content: Text('Team join link copied! Share with players.'),
                  ),
                );
              },
            ),
          ],
        ),
        body: team == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!FirestoreDatabaseService.isInitialized ||
                          FirestoreDatabaseService.isSyncingInitial) ...[
                        const CircularProgressIndicator(color: Color(0xFF009270)),
                        const SizedBox(height: 14),
                        const Text(
                          'Loading tournament & team details...',
                          style: TextStyle(color: GlassTokens.inkSecondary, fontWeight: FontWeight.w600),
                        ),
                      ] else ...[
                        const Icon(Icons.groups_outlined, size: 48, color: GlassTokens.inkMuted),
                        const SizedBox(height: 12),
                        const Text(
                          'Team link not found or expired.',
                          style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: () => Navigator.of(context).pushReplacementNamed('/'),
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF009270), foregroundColor: Colors.white),
                          child: const Text('Go to CricBeat Home'),
                        ),
                      ],
                    ],
                  ),
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Tournament + Team header card
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                                blurRadius: 14,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (tourn != null) ...[
                                Row(
                                  children: [
                                    const Icon(Icons.emoji_events_rounded, size: 16, color: Color(0xFF059669)),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        '${tourn.name} • ${tourn.overs} Overs • ${tourn.location}',
                                        style: const TextStyle(
                                          color: Color(0xFF065F46),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(height: 18),
                              ],
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 26,
                                    backgroundColor: const Color(0xFFECFDF5),
                                    backgroundImage: safeImageProvider(team.logoUrl),
                                    child: safeImageProvider(team.logoUrl) == null
                                        ? Text(
                                            team.shortName,
                                            style: const TextStyle(
                                              color: Color(0xFF047857),
                                              fontWeight: FontWeight.w900,
                                            ),
                                          )
                                        : null,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          team.name,
                                          style: const TextStyle(
                                            color: GlassTokens.inkPrimary,
                                            fontSize: 18,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                        if (team.ownerName.isNotEmpty || team.ownerMobileNumber.isNotEmpty)
                                          Text(
                                            'Captain: ${team.ownerName.isNotEmpty ? team.ownerName : "TBD"}'
                                            '${team.ownerMobileNumber.isNotEmpty ? " • ${team.ownerMobileNumber}" : ""}',
                                            style: const TextStyle(
                                              color: GlassTokens.inkSecondary,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Individual Player Registration Form
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Add Player / Join This Team',
                                style: TextStyle(
                                  color: GlassTokens.inkPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Enter a 10-digit mobile number. Registered players auto-fill; new players get an automatic CricBeat account.',
                                style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 11.5),
                              ),
                              const SizedBox(height: 14),
                              TextField(
                                controller: _mobileCtrl,
                                keyboardType: TextInputType.phone,
                                onChanged: (val) => _onMobileChanged(db, val),
                                decoration: InputDecoration(
                                  labelText: '10-digit Mobile Number *',
                                  prefixIcon: const Icon(Icons.phone_android_rounded, color: Color(0xFF059669)),
                                  suffixIcon: _isLookingUp
                                      ? const Padding(
                                          padding: EdgeInsets.all(12),
                                          child: SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(strokeWidth: 2),
                                          ),
                                        )
                                      : (_autoMatched
                                          ? Container(
                                              margin: const EdgeInsets.all(8),
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFD1FAE5),
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: const Text(
                                                'Registered',
                                                style: TextStyle(
                                                  color: Color(0xFF065F46),
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            )
                                          : null),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    flex: 2,
                                    child: TextField(
                                      controller: _nameCtrl,
                                      decoration: InputDecoration(
                                        labelText: 'Player Full Name *',
                                        prefixIcon: const Icon(Icons.person_outline_rounded),
                                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: DropdownButtonFormField<String>(
                                      value: _role,
                                      decoration: InputDecoration(
                                        labelText: 'Role',
                                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                      ),
                                      items: const [
                                        DropdownMenuItem(value: 'batter', child: Text('Bat')),
                                        DropdownMenuItem(value: 'bowler', child: Text('Bowl')),
                                        DropdownMenuItem(value: 'allrounder', child: Text('All-R')),
                                        DropdownMenuItem(value: 'wicketkeeper', child: Text('WK')),
                                      ],
                                      onChanged: (v) {
                                        if (v != null) setState(() => _role = v);
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              if (_errorMsg != null) ...[
                                const SizedBox(height: 10),
                                Text(_errorMsg!, style: const TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.w600)),
                              ],
                              const SizedBox(height: 14),
                              ElevatedButton.icon(
                                onPressed: () => _submitPlayer(db, team),
                                icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                                label: const Text('Add Player to Team', style: TextStyle(fontWeight: FontWeight.w800)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF009270),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                onPressed: () {
                                  final cp = db.currentPlayer;
                                  if (db.currentUser != null && cp != null) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => PlayerProfileScreen(playerId: cp.id, isMyProfile: true),
                                      ),
                                    );
                                  } else {
                                    showDialog(
                                      context: context,
                                      builder: (_) => AuthModalDialog(
                                        initialActionPrompt: 'Login with your mobile number to see your match results & career records.',
                                        onAuthSuccess: () => setState(() {}),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.analytics_outlined, size: 16),
                                label: Text(
                                  db.currentUser != null
                                      ? 'View My Match Results & Records'
                                      : 'Login with Mobile to View My Stats',
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF047857),
                                  side: const BorderSide(color: Color(0xFF10B981)),
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Current Squad List
                        Builder(
                          builder: (context) {
                            final squad = db.getTeamPlayers(team.id);
                            return Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Registered Squad (${squad.length})',
                                    style: const TextStyle(
                                      color: GlassTokens.inkPrimary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  if (squad.isEmpty)
                                    const Text(
                                      'No players added yet. Be the first to join above!',
                                      style: TextStyle(color: GlassTokens.inkMuted, fontSize: 12),
                                    )
                                  else
                                    ...squad.asMap().entries.map((entry) {
                                      final i = entry.key;
                                      final p = entry.value;
                                      return ListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        leading: CircleAvatar(
                                          radius: 16,
                                          backgroundColor: const Color(0xFFECFDF5),
                                          child: Text(
                                            '${i + 1}',
                                            style: const TextStyle(
                                              color: Color(0xFF047857),
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        title: Text(
                                          p.fullName,
                                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                        ),
                                        subtitle: Text(
                                          '${p.role.name} • ${p.mobileNumber.isNotEmpty ? p.mobileNumber : p.permanentPlayerCode}',
                                          style: const TextStyle(fontSize: 11, color: GlassTokens.inkSecondary),
                                        ),
                                        trailing: TextButton(
                                          onPressed: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) => PlayerProfileScreen(playerId: p.id),
                                              ),
                                            );
                                          },
                                          child: const Text('Stats', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                                        ),
                                      );
                                    }),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
