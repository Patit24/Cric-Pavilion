import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../services/mock_database.dart';
import '../../widgets/auth_modal_dialog.dart';
import 'player_profile_screen.dart';

class PlayerDirectoryScreen extends StatefulWidget {
  const PlayerDirectoryScreen({super.key});

  @override
  State<PlayerDirectoryScreen> createState() => _PlayerDirectoryScreenState();
}

class _PlayerDirectoryScreenState extends State<PlayerDirectoryScreen> {
  final _searchController = TextEditingController();
  PlayerRole? _selectedRoleFilter;
  bool _showSearch = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = context.watch<MockDatabase>();

    // 1. If user is logged in and not searching, show personal Player Profile & Stats
    if (db.isAuthenticated && !_showSearch) {
      final myPlayer = db.currentPlayer;
      if (myPlayer != null) {
        return PlayerProfileScreen(
          playerId: myPlayer.id,
          isMyProfile: true,
          onSearchTap: () => setState(() => _showSearch = true),
        );
      }
    }

    // 2. Otherwise (or when user activates search), show searchable player directory
    final query = _searchController.text.trim().toLowerCase();

    final filteredPlayers = db.players.where((p) {
      if (_selectedRoleFilter != null && p.role != _selectedRoleFilter) {
        return false;
      }
      if (query.isNotEmpty) {
        final matchesName = p.fullName.toLowerCase().contains(query);
        final matchesCode = p.permanentPlayerCode.toLowerCase().contains(query);
        final matchesMobile = p.mobileNumber.contains(query);
        return matchesName || matchesCode || matchesMobile;
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        shape: const Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
        leading: db.isAuthenticated
            ? IconButton(
                icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
                tooltip: 'Back to My Profile',
                onPressed: () => setState(() => _showSearch = false),
              )
            : null,
        title: Text(
          db.isAuthenticated ? 'Search Players' : 'Player Directory',
          style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          if (db.isAuthenticated)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton.icon(
                onPressed: () => setState(() => _showSearch = false),
                icon: const Icon(Icons.person_rounded, color: Color(0xFF009270), size: 17),
                label: const Text(
                  'My Profile',
                  style: TextStyle(color: Color(0xFF009270), fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
              ),
            )
          else
            Center(
              child: Container(
                margin: const EdgeInsets.only(right: 16),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
                ),
                child: Text(
                  '${filteredPlayers.length} Registered',
                  style: const TextStyle(color: Color(0xFF047857), fontSize: 12, fontWeight: FontWeight.w800),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          // Public Sign-in Banner (Only when not logged in)
          if (!db.isAuthenticated)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFBBF7D0)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.account_circle_outlined, color: Color(0xFF009270), size: 20),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Log in to view your verified Player Profile & career stats.',
                      style: TextStyle(color: Color(0xFF065F46), fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () {
                      showDialog(context: context, builder: (_) => const AuthModalDialog());
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF009270),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Login', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),

          // Search & Filter Bar
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: Color(0xFFE2E8F0)),
                bottom: BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _searchController,
                  autofocus: db.isAuthenticated && _showSearch,
                  style: const TextStyle(color: Color(0xFF0F172A), fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: 'Search player name, ID (e.g. PLY-2026), or mobile...',
                    hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                    prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF009270), size: 20),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, color: Color(0xFF64748B), size: 18),
                            onPressed: () => setState(() => _searchController.clear()),
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFF1F5F9),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFF009270), width: 1.4),
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildRoleFilterChip(null, 'All Roles'),
                      const SizedBox(width: 8),
                      _buildRoleFilterChip(PlayerRole.batsman, 'Batters'),
                      const SizedBox(width: 8),
                      _buildRoleFilterChip(PlayerRole.bowler, 'Bowlers'),
                      const SizedBox(width: 8),
                      _buildRoleFilterChip(PlayerRole.allRounder, 'All-Rounders'),
                      const SizedBox(width: 8),
                      _buildRoleFilterChip(PlayerRole.wicketKeeper, 'Wicketkeepers'),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Player List
          Expanded(
            child: filteredPlayers.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.person_search_rounded, color: Color(0xFF94A3B8), size: 52),
                        const SizedBox(height: 12),
                        const Text(
                          'No registered players match your search',
                          style: TextStyle(color: Color(0xFF0F172A), fontSize: 15, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          query.isNotEmpty ? 'Try searching another name or ID' : 'Players will appear once registered',
                          style: const TextStyle(color: Color(0xFF64748B), fontSize: 12.5),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                    itemCount: filteredPlayers.length,
                    itemBuilder: (context, index) {
                      final p = filteredPlayers[index];
                      final team = p.teamId != null ? db.getTeam(p.teamId!) : null;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          boxShadow: const [
                            BoxShadow(color: Color(0x080F172A), blurRadius: 10, offset: Offset(0, 3)),
                          ],
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          leading: _buildPlayerAvatar(p),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  p.fullName,
                                  style: const TextStyle(
                                    color: Color(0xFF0F172A),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFECFDF5),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFFA7F3D0)),
                                ),
                                child: Text(
                                  p.permanentPlayerCode,
                                  style: const TextStyle(
                                    color: Color(0xFF047857),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 3),
                              Text(
                                '${p.roleString} • ${p.battingStyle}',
                                style: const TextStyle(color: Color(0xFF475569), fontSize: 12, fontWeight: FontWeight.w500),
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Text(
                                    team?.name ?? 'Free Agent',
                                    style: const TextStyle(
                                      color: Color(0xFFB45309),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (p.runs > 0 || p.wickets > 0) ...[
                                    const Text(' • ', style: TextStyle(color: Color(0xFF94A3B8))),
                                    Text(
                                      '${p.runs} runs, ${p.wickets} wkts (${p.matches} mat)',
                                      style: const TextStyle(color: Color(0xFF64748B), fontSize: 11),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8), size: 22),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => PlayerProfileScreen(playerId: p.id),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerAvatar(Player p) {
    final initial = p.fullName.trim().isNotEmpty ? p.fullName.trim()[0].toUpperCase() : 'P';
    Widget fallback() => Center(
          child: Text(
            initial,
            style: const TextStyle(color: Color(0xFF009270), fontSize: 17, fontWeight: FontWeight.w800),
          ),
        );

    final photo = p.photoUrl.trim();
    Widget imageWidget;
    if (photo.startsWith('data:image')) {
      try {
        final bytes = base64Decode(photo.split(',').last);
        imageWidget = Image.memory(bytes, width: 46, height: 46, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback());
      } catch (_) {
        imageWidget = fallback();
      }
    } else if (photo.isNotEmpty) {
      imageWidget = Image.network(photo, width: 46, height: 46, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback());
    } else {
      imageWidget = fallback();
    }

    return Stack(
      children: [
        ClipOval(
          child: Container(
            width: 46,
            height: 46,
            color: const Color(0xFFF1F5F9),
            child: imageWidget,
          ),
        ),
        if (p.isMobileVerified)
          const Positioned(
            bottom: 0,
            right: 0,
            child: CircleAvatar(
              radius: 8,
              backgroundColor: Colors.white,
              child: Icon(Icons.verified, color: Color(0xFF047857), size: 13),
            ),
          ),
      ],
    );
  }

  Widget _buildRoleFilterChip(PlayerRole? role, String label) {
    final isSelected = _selectedRoleFilter == role;
    return InkWell(
      onTap: () => setState(() => _selectedRoleFilter = role),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF009270) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? const Color(0xFF009270) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : const Color(0xFF475569),
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
