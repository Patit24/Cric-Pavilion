import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../services/mock_database.dart';
import '../../utils/photo_picker_helper.dart';
import '../scorer/full_scorecard_dialog.dart';
import '../../theme/neo_glass_theme.dart';

class PlayerProfileScreen extends StatefulWidget {
  final String playerId;
  final bool isMyProfile;
  final VoidCallback? onSearchTap;

  const PlayerProfileScreen({
    super.key,
    required this.playerId,
    this.isMyProfile = false,
    this.onSearchTap,
  });

  @override
  State<PlayerProfileScreen> createState() => _PlayerProfileScreenState();
}

class _PlayerProfileScreenState extends State<PlayerProfileScreen> {
  String _selectedFilter = 'all'; // 'all', '2026', '2025'

  @override
  Widget build(BuildContext context) {
    final db = context.watch<MockDatabase>();
    final player = db.players.where((p) => p.id == widget.playerId).firstOrNull;

    if (player == null) {
      return Scaffold(
        backgroundColor: GlassTokens.bgIcyWhite,
        appBar: const GlassNavbar(
          title: Text('Player Profile', style: TextStyle(color: GlassTokens.inkPrimary, fontWeight: FontWeight.bold)),
        ),
        body: const Center(
          child: Text('Player not found', style: TextStyle(color: GlassTokens.inkSecondary)),
        ),
      );
    }

    final currentTeam = player.teamId != null ? db.getTeam(player.teamId!) : null;
    final isOwnProfile = widget.isMyProfile || (db.currentPlayer?.id == player.id);
    int? yearFilter;
    if (_selectedFilter == '2026') yearFilter = 2026;
    if (_selectedFilter == '2025') yearFilter = 2025;

    final stats = db.getPlayerCareerStats(player.id, year: yearFilter);
    final matchLogs = db.getPlayerMatchLogs(player.id);

    return Scaffold(
      backgroundColor: GlassTokens.bgIcyWhite,
      appBar: GlassNavbar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                widget.isMyProfile ? 'My Profile & Stats' : player.fullName,
                style: const TextStyle(color: GlassTokens.inkPrimary, fontWeight: FontWeight.w900, fontSize: 16),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (widget.isMyProfile) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: GlassTokens.mintGreen.withValues(alpha: 0.4)),
                ),
                child: const Text('YOU', style: TextStyle(color: Color(0xFF047857), fontSize: 9.5, fontWeight: FontWeight.w900)),
              ),
            ],
          ],
        ),
        actions: [
          if (widget.onSearchTap != null)
            IconButton(
              icon: const Icon(Icons.search_rounded, color: GlassTokens.electricBlue, size: 21),
              tooltip: 'Search Players Directory',
              onPressed: widget.onSearchTap,
            ),
          Container(
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: GlassTokens.mintGreen.withValues(alpha: 0.6), width: 1.0),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.badge_outlined, color: Color(0xFF047857), size: 14),
                const SizedBox(width: 4),
                Text(
                  player.permanentPlayerCode,
                  style: const TextStyle(color: Color(0xFF047857), fontWeight: FontWeight.w800, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
      body: GlassScaffoldBackground(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.onSearchTap != null) ...[
                    InkWell(
                      onTap: widget.onSearchTap,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: GlassTokens.glassHairline),
                          boxShadow: GlassTokens.softShadow(),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.search_rounded, color: GlassTokens.electricBlue, size: 19),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Search player directory (Name, ID e.g. PLY-2026, or mobile)...',
                                style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 12.5),
                              ),
                            ),
                            Icon(Icons.arrow_forward_ios, color: GlassTokens.inkMuted, size: 13),
                          ],
                        ),
                      ),
                    ),
                  ],

                  // 1. Hero Player Card
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xF5FFFFFF), Color(0xE8EAF2FF)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white, width: 1.3),
                      boxShadow: GlassTokens.softShadow(),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            _buildProfileAvatar(context, db, player, isOwnProfile),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    player.fullName,
                                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 19, fontWeight: FontWeight.w900),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${player.roleString} • ${player.battingStyle}',
                                    style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 12.5, fontWeight: FontWeight.w600),
                                  ),
                                  Text(
                                    player.bowlingStyle,
                                    style: const TextStyle(color: GlassTokens.inkMuted, fontSize: 11.5),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      if (currentTeam != null)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFEF3C7),
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
                                          ),
                                          child: Text(
                                            currentTeam.name,
                                            style: const TextStyle(color: Color(0xFF92400E), fontSize: 11, fontWeight: FontWeight.w800),
                                          ),
                                        ),
                                      if (player.mobileNumber.isNotEmpty)
                                        Text(
                                          '📱 •••• ${player.mobileNumber.length >= 4 ? player.mobileNumber.substring(player.mobileNumber.length - 4) : player.mobileNumber}',
                                          style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11.5, fontWeight: FontWeight.w600),
                                        ),
                                      if (isOwnProfile)
                                        InkWell(
                                          onTap: () => _handleChangePhoto(context, db, player),
                                          borderRadius: BorderRadius.circular(8),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFECFDF5),
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.45)),
                                            ),
                                            child: const Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.camera_alt_rounded, size: 12, color: Color(0xFF047857)),
                                                SizedBox(width: 4),
                                                Text(
                                                  'Change Photo',
                                                  style: TextStyle(color: Color(0xFF047857), fontSize: 11, fontWeight: FontWeight.w700),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (player.teamHistory.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          const Divider(color: GlassTokens.glassHairline),
                          const SizedBox(height: 6),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Career Teams: ',
                                style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                              Expanded(
                                child: Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: player.teamHistory.map((th) {
                                    return Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: GlassTokens.bgLightBlue,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        '${th.teamName} (${th.year})',
                                        style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 10, fontWeight: FontWeight.w600),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 2. Timeline Filter Pills
                  Row(
                    children: [
                      _buildFilterChip('all', 'All-Time Career'),
                      const SizedBox(width: 8),
                      _buildFilterChip('2026', 'Season 2026'),
                      const SizedBox(width: 8),
                      _buildFilterChip('2025', 'Season 2025'),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 3. Batting Statistics Card
                  _buildStatSection(
                    title: 'Batting Career Record',
                    icon: Icons.sports_cricket,
                    iconColor: const Color(0xFF047857),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            _buildStatTile('Matches', '${stats.matches}'),
                            _buildStatTile('Innings', '${stats.innings}'),
                            _buildStatTile('Runs', '${stats.runs}', isHighlight: true),
                            _buildStatTile('High Score', '${stats.highestScore}${stats.isHighestScoreNotOut ? "*" : ""}'),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            _buildStatTile('Average', stats.battingAverage.toStringAsFixed(1)),
                            _buildStatTile('Strike Rate', stats.battingStrikeRate.toStringAsFixed(1)),
                            _buildStatTile('50s / 100s', '${stats.fifties} / ${stats.hundreds}'),
                            _buildStatTile('4s / 6s', '${stats.fours} / ${stats.sixes}'),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 4. Bowling Statistics Card
                  _buildStatSection(
                    title: 'Bowling Career Record',
                    icon: Icons.sports_baseball,
                    iconColor: GlassTokens.electricBlue,
                    child: Column(
                      children: [
                        Row(
                          children: [
                            _buildStatTile('Overs', stats.oversFormatted),
                            _buildStatTile('Maidens', '${stats.maidens}'),
                            _buildStatTile('Runs', '${stats.runsConceded}'),
                            _buildStatTile('Wickets', '${stats.wickets}', isHighlight: true, highlightColor: GlassTokens.electricBlue),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            _buildStatTile('Economy', stats.economyRate.toStringAsFixed(2)),
                            _buildStatTile('Average', stats.bowlingAverage.toStringAsFixed(1)),
                            _buildStatTile('Strike Rate', stats.bowlingStrikeRate.toStringAsFixed(1)),
                            _buildStatTile('Best Figures', stats.bestBowlingInnings),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 5. Fielding Card
                  _buildStatSection(
                    title: 'Fielding Record',
                    icon: Icons.pan_tool_alt_rounded,
                    iconColor: const Color(0xFFB45309),
                    child: Row(
                      children: [
                        _buildStatTile('Catches', '${stats.catches}'),
                        _buildStatTile('Run Outs', '${stats.runOuts}'),
                        _buildStatTile('Stumpings', '${stats.stumpings}'),
                        _buildStatTile('Total Dismissals', '${stats.catches + stats.runOuts + stats.stumpings}', isHighlight: true, highlightColor: const Color(0xFFB45309)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 6. Match-by-Match History
                  Row(
                    children: [
                      const Icon(Icons.history_rounded, color: GlassTokens.inkSecondary, size: 18),
                      const SizedBox(width: 8),
                      const Text(
                        'Match Performance Log',
                        style: TextStyle(color: GlassTokens.inkPrimary, fontWeight: FontWeight.w800, fontSize: 15),
                      ),
                      const Spacer(),
                      Text(
                        '${matchLogs.length} Match(es)',
                        style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  if (matchLogs.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: GlassTokens.glassHairline),
                      ),
                      child: const Center(
                        child: Text(
                          'No completed match performances recorded yet.',
                          style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 12.5),
                        ),
                      ),
                    )
                  else
                    ...matchLogs.map((log) => _buildMatchLogCard(context, db, log)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String value, String label) {
    final isSelected = _selectedFilter == value;
    return InkWell(
      onTap: () => setState(() => _selectedFilter = value),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? GlassTokens.electricBlue : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? GlassTokens.electricBlue : GlassTokens.glassHairline),
          boxShadow: isSelected ? GlassTokens.softShadow(glow: GlassTokens.electricBlue) : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : GlassTokens.inkSecondary,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildStatSection({
    required String title,
    required IconData icon,
    required Color iconColor,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: GlassTokens.glassHairline),
        boxShadow: GlassTokens.softShadow(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: iconColor, size: 16),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(color: GlassTokens.inkPrimary, fontWeight: FontWeight.w800, fontSize: 13.5),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _buildStatTile(
    String label,
    String value, {
    bool isHighlight = false,
    Color highlightColor = const Color(0xFF047857),
  }) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: GlassTokens.bgIcyWhite,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: GlassTokens.glassHairline),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                color: isHighlight ? highlightColor : GlassTokens.inkPrimary,
                fontWeight: FontWeight.w900,
                fontSize: 16,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 10.5, fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMatchLogCard(BuildContext context, MockDatabase db, PlayerMatchLog log) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: GlassTokens.glassHairline),
        boxShadow: GlassTokens.softShadow(),
      ),
      child: InkWell(
        onTap: () {
          final match = db.matches.where((m) => m.id == log.matchId).firstOrNull;
          if (match != null) {
            showDialog(
              context: context,
              builder: (ctx) => FullScorecardDialog(match: match, db: db),
            );
          }
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '${log.date.day}/${log.date.month}/${log.date.year}',
                  style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    log.matchName,
                    style: const TextStyle(color: GlassTokens.inkPrimary, fontWeight: FontWeight.bold, fontSize: 12.5),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: log.isWin ? const Color(0xFFECFDF5) : GlassTokens.bgIcyWhite,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    log.matchResult,
                    style: TextStyle(
                      color: log.isWin ? const Color(0xFF047857) : GlassTokens.inkSecondary,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'vs ${log.opponentTeamName}',
              style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 12),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                if (log.runsScored > 0 || log.ballsFaced > 0)
                  Text(
                    '🏏 ${log.runsScored} (${log.ballsFaced}b) • ${log.dismissalInfo}',
                    style: const TextStyle(color: Color(0xFF047857), fontSize: 11.5, fontWeight: FontWeight.bold),
                  ),
                if (log.oversBowled != '0.0')
                  Text(
                    '⚾ ${log.wicketsTaken}/${log.runsConceded} (${log.oversBowled} ov)',
                    style: const TextStyle(color: GlassTokens.electricBlue, fontSize: 11.5, fontWeight: FontWeight.bold),
                  ),
                if (log.catches > 0)
                  Text(
                    '🧤 ${log.catches} catch',
                    style: const TextStyle(color: Color(0xFFB45309), fontSize: 11.5, fontWeight: FontWeight.bold),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileAvatar(BuildContext context, MockDatabase db, Player player, bool isOwnProfile) {
    final initial = player.fullName.trim().isNotEmpty ? player.fullName.trim()[0].toUpperCase() : 'P';
    Widget fallback() => Center(
          child: Text(
            initial,
            style: const TextStyle(color: GlassTokens.electricBlue, fontSize: 26, fontWeight: FontWeight.w800),
          ),
        );

    Widget imageWidget;
    final photo = player.photoUrl.trim();
    if (photo.startsWith('data:image')) {
      try {
        final bytes = base64Decode(photo.split(',').last);
        imageWidget = Image.memory(bytes, width: 72, height: 72, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback());
      } catch (_) {
        imageWidget = fallback();
      }
    } else if (photo.isNotEmpty) {
      imageWidget = Image.network(photo, width: 72, height: 72, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback());
    } else {
      imageWidget = fallback();
    }

    final avatar = Stack(
      children: [
        Container(
          padding: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: GlassTokens.electricBlue.withValues(alpha: 0.35), width: 2),
          ),
          child: ClipOval(
            child: Container(
              width: 72,
              height: 72,
              color: GlassTokens.bgLightBlue,
              child: imageWidget,
            ),
          ),
        ),
        if (isOwnProfile)
          Positioned(
            bottom: 0,
            right: 0,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: const Color(0xFF009270),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 12),
            ),
          )
        else if (player.isMobileVerified)
          const Positioned(
            bottom: 0,
            right: 0,
            child: CircleAvatar(
              radius: 11,
              backgroundColor: Colors.white,
              child: Icon(Icons.verified, color: Color(0xFF047857), size: 17),
            ),
          ),
      ],
    );

    if (!isOwnProfile) return avatar;
    return Tooltip(
      message: 'Change Profile Picture',
      child: InkWell(
        onTap: () => _handleChangePhoto(context, db, player),
        borderRadius: BorderRadius.circular(42),
        child: avatar,
      ),
    );
  }

  Future<void> _handleChangePhoto(BuildContext context, MockDatabase db, Player player) async {
    final picked = await pickPlayerPhotoDataUrl();
    if (!context.mounted) return;
    if (picked != null && picked.isNotEmpty) {
      db.updatePlayerPhoto(player.id, picked);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFF009270),
          content: Text('Profile picture updated!'),
        ),
      );
    }
  }
}
