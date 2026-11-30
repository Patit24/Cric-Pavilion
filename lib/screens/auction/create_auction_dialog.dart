import 'dart:convert';
import 'package:flutter/material.dart';
import '../../models/models.dart';
import '../../services/mock_database.dart';
import '../../theme/neo_glass_theme.dart';
import '../../utils/photo_picker_helper.dart';

/// Full-page Auction Creation flow (replaces legacy popup dialog).
class CreateAuctionDialog extends StatefulWidget {
  final MockDatabase db;

  const CreateAuctionDialog({super.key, required this.db});

  @override
  State<CreateAuctionDialog> createState() => _CreateAuctionDialogState();
}

class _CreateAuctionDialogState extends State<CreateAuctionDialog> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Clean Manual Entry Controllers (NO DUMMY PRE-FILLED PLACEHOLDERS)
  final titleController = TextEditingController();
  final adminPassController = TextEditingController();
  final purseController = TextEditingController(text: '50000');
  final minBidController = TextEditingController(text: '500');

  // Teams entered by Host - starts with 4 clean empty slots (Name + Owner Mobile)
  final List<TextEditingController> teamNameControllers = [
    TextEditingController(),
    TextEditingController(),
    TextEditingController(),
    TextEditingController(),
  ];
  final List<TextEditingController> teamMobileControllers = [
    TextEditingController(),
    TextEditingController(),
    TextEditingController(),
    TextEditingController(),
  ];

  // Players entered by Host - starts with 2 clean empty slots
  final List<Map<String, dynamic>> playerEntries = [
    {
      'nameController': TextEditingController(),
      'role': PlayerRole.batsman,
      'priceController': TextEditingController(text: '500'),
      'photoUrl': '',
    },
    {
      'nameController': TextEditingController(),
      'role': PlayerRole.bowler,
      'priceController': TextEditingController(text: '500'),
      'photoUrl': '',
    },
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    titleController.dispose();
    adminPassController.dispose();
    purseController.dispose();
    minBidController.dispose();
    for (final c in teamNameControllers) {
      c.dispose();
    }
    for (final c in teamMobileControllers) {
      c.dispose();
    }
    for (final p in playerEntries) {
      (p['nameController'] as TextEditingController).dispose();
      (p['priceController'] as TextEditingController).dispose();
    }
    super.dispose();
  }

  void _addTeamField() {
    setState(() {
      teamNameControllers.add(TextEditingController());
      teamMobileControllers.add(TextEditingController());
    });
  }

  void _removeTeamField(int index) {
    if (teamNameControllers.length <= 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Auction requires at least 2 teams.')),
      );
      return;
    }
    setState(() {
      final removedName = teamNameControllers.removeAt(index);
      removedName.dispose();
      if (index < teamMobileControllers.length) {
        final removedMob = teamMobileControllers.removeAt(index);
        removedMob.dispose();
      }
    });
  }

  void _addPlayerField() {
    setState(() {
      playerEntries.add({
        'nameController': TextEditingController(),
        'role': PlayerRole.batsman,
        'priceController': TextEditingController(text: '500'),
        'photoUrl': '',
      });
    });
  }

  void _removePlayerField(int index) {
    setState(() {
      final removed = playerEntries.removeAt(index);
      (removed['nameController'] as TextEditingController).dispose();
      (removed['priceController'] as TextEditingController).dispose();
    });
  }

  void _setTeamCountPreset(int count) {
    setState(() {
      while (teamNameControllers.length > count) {
        teamNameControllers.removeLast().dispose();
      }
      while (teamMobileControllers.length > count) {
        teamMobileControllers.removeLast().dispose();
      }
      while (teamNameControllers.length < count) {
        teamNameControllers.add(TextEditingController());
      }
      while (teamMobileControllers.length < count) {
        teamMobileControllers.add(TextEditingController());
      }
    });
  }

  void _quickFillSample() {
    setState(() {
      titleController.text = 'Bengal Premier League 2026';
      adminPassController.text = 'admin123';
      purseController.text = '50000';
      minBidController.text = '500';
      _setTeamCountPreset(4);
      final sampleTeams = ['Kolkata Knights', 'Howrah Strikers', 'Durgapur Royals', 'Siliguri Tigers'];
      for (int i = 0; i < 4; i++) {
        teamNameControllers[i].text = sampleTeams[i];
        teamMobileControllers[i].text = '987654320${i + 1}';
      }
      for (final p in playerEntries) {
        (p['nameController'] as TextEditingController).dispose();
        (p['priceController'] as TextEditingController).dispose();
      }
      final samplePlayers = [
        {'name': 'Anirban Sen', 'role': PlayerRole.batsman, 'price': '800'},
        {'name': 'Suman Biswas', 'role': PlayerRole.bowler, 'price': '650'},
        {'name': 'Tanmoy Das', 'role': PlayerRole.allRounder, 'price': '900'},
        {'name': 'Debayan Paul', 'role': PlayerRole.wicketKeeper, 'price': '500'},
      ];
      playerEntries.clear();
      for (final sp in samplePlayers) {
        playerEntries.add({
          'nameController': TextEditingController(text: sp['name'] as String),
          'role': sp['role'] as PlayerRole,
          'priceController': TextEditingController(text: sp['price'] as String),
          'photoUrl': '',
        });
      }
    });
  }

  Future<void> _uploadPlayerPhoto(int idx) async {
    final dataUrl = await pickPlayerPhotoDataUrl();
    if (!mounted) return;
    if (dataUrl != null && dataUrl.isNotEmpty) {
      setState(() {
        playerEntries[idx]['photoUrl'] = dataUrl;
      });
      return;
    }
    // Fallback URL dialog (for non-web platforms or manual URL paste)
    final urlCtrl = TextEditingController(text: (playerEntries[idx]['photoUrl'] as String?) ?? '');
    final entered = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('Player Photo URL', style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 16, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: urlCtrl,
          decoration: const InputDecoration(
            hintText: 'https://example.com/player.jpg',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, urlCtrl.text.trim()),
            style: ElevatedButton.styleFrom(backgroundColor: GlassTokens.electricBlue, foregroundColor: Colors.white),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    urlCtrl.dispose();
    if (entered != null && mounted) {
      setState(() {
        playerEntries[idx]['photoUrl'] = entered;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GlassTokens.bgIcyWhite,
      appBar: GlassNavbar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: GlassTokens.inkPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFD97706)]),
                borderRadius: BorderRadius.circular(9),
              ),
              child: const Icon(Icons.gavel_rounded, color: Colors.white, size: 16),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Host New Player Auction',
                    style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 15, fontWeight: FontWeight.w900),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Full-page draft setup, team budgets & player pool',
                    style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 10.5),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              onTap: _quickFillSample,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.45)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.flash_on, size: 13, color: Color(0xFFB45309)),
                    SizedBox(width: 4),
                    Text('Fill Sample', style: TextStyle(color: Color(0xFF92400E), fontSize: 11, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: GlassScaffoldBackground(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Clean Light Glass Segmented Tab Bar
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: GlassTokens.glassFillMid,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: GlassTokens.glassHairline),
                    ),
                    child: TabBar(
                      controller: _tabController,
                      dividerColor: Colors.transparent,
                      indicator: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: const [
                          BoxShadow(color: Color(0x1017233C), blurRadius: 8, offset: Offset(0, 2)),
                        ],
                      ),
                      indicatorSize: TabBarIndicatorSize.tab,
                      labelColor: GlassTokens.inkPrimary,
                      unselectedLabelColor: GlassTokens.inkSecondary,
                      labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                      tabs: [
                        const Tab(icon: Icon(Icons.tune, size: 15), text: '1. Rules'),
                        Tab(icon: const Icon(Icons.groups, size: 15), text: '2. Teams (${teamNameControllers.length})'),
                        Tab(icon: const Icon(Icons.sports_cricket, size: 15), text: '3. Players (${playerEntries.length})'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Tab View Content
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        // ==========================================
                        // TAB 1: AUCTION & RULES SETUP
                        // ==========================================
                        SingleChildScrollView(
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: GlassTokens.glassHairline),
                              boxShadow: GlassTokens.softShadow(),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextField(
                                  controller: titleController,
                                  style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13.5),
                                  decoration: InputDecoration(
                                    labelText: 'Auction Title *',
                                    labelStyle: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 12),
                                    hintText: 'e.g. Bengal Premier League Auction 2026',
                                    hintStyle: const TextStyle(color: GlassTokens.inkMuted, fontSize: 12),
                                    filled: true,
                                    fillColor: GlassTokens.bgIcyWhite,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                LayoutBuilder(
                                  builder: (ctx, constraints) {
                                    if (constraints.maxWidth < 320) {
                                      return Column(
                                        children: [
                                          _buildPurseField(),
                                          const SizedBox(height: 10),
                                          _buildMinBidField(),
                                        ],
                                      );
                                    }
                                    return Row(
                                      children: [
                                        Expanded(child: _buildPurseField()),
                                        const SizedBox(width: 10),
                                        Expanded(child: _buildMinBidField()),
                                      ],
                                    );
                                  },
                                ),
                                const SizedBox(height: 12),
                                TextField(
                                  controller: adminPassController,
                                  style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13.5),
                                  decoration: InputDecoration(
                                    labelText: 'Host Auctioneer Security PIN *',
                                    labelStyle: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 12),
                                    hintText: 'e.g. admin123',
                                    hintStyle: const TextStyle(color: GlassTokens.inkMuted, fontSize: 12),
                                    prefixIcon: const Icon(Icons.security, color: Color(0xFFD97706), size: 18),
                                    filled: true,
                                    fillColor: GlassTokens.bgIcyWhite,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFECFDF5),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: GlassTokens.mintGreen.withValues(alpha: 0.45)),
                                  ),
                                  child: const Row(
                                    children: [
                                      Icon(Icons.check_circle_outline, color: Color(0xFF047857), size: 18),
                                      SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          'Fresh Isolation: This auction starts with clean budgets and 0 acquired players. Only the teams and players you configure will be auctioned.',
                                          style: TextStyle(color: Color(0xFF065F46), fontSize: 11.5, fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // ==========================================
                        // TAB 2: ENTER TEAMS (Name + Owner Mobile)
                        // ==========================================
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  const Text('Teams Preset:', style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 12, fontWeight: FontWeight.bold)),
                                  const SizedBox(width: 8),
                                  ...[2, 4, 6, 8].map((n) {
                                    final isSelected = teamNameControllers.length == n;
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: InkWell(
                                        onTap: () => _setTeamCountPreset(n),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: isSelected ? GlassTokens.electricBlue : Colors.white,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(color: isSelected ? GlassTokens.electricBlue : GlassTokens.glassHairline),
                                          ),
                                          child: Text(
                                            '$n Teams',
                                            style: TextStyle(
                                              color: isSelected ? Colors.white : GlassTokens.inkPrimary,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                  ElevatedButton.icon(
                                    onPressed: _addTeamField,
                                    icon: const Icon(Icons.add, size: 14),
                                    label: const Text('Add Team', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: GlassTokens.mintGreen,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            Expanded(
                              child: ListView.separated(
                                itemCount: teamNameControllers.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 8),
                                itemBuilder: (ctx, idx) {
                                  return Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: GlassTokens.glassHairline),
                                      boxShadow: GlassTokens.softShadow(),
                                    ),
                                    child: Column(
                                      children: [
                                        Row(
                                          children: [
                                            CircleAvatar(
                                              radius: 12,
                                              backgroundColor: const Color(0xFFFEF3C7),
                                              child: Text('${idx + 1}', style: const TextStyle(color: Color(0xFFB45309), fontSize: 11, fontWeight: FontWeight.w800)),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: TextField(
                                                controller: teamNameControllers[idx],
                                                style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13, fontWeight: FontWeight.w600),
                                                decoration: InputDecoration(
                                                  hintText: 'Enter Team ${idx + 1} Name *',
                                                  hintStyle: const TextStyle(color: GlassTokens.inkMuted, fontSize: 12),
                                                  isDense: true,
                                                  border: InputBorder.none,
                                                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                                                ),
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 19),
                                              onPressed: () => _removeTeamField(idx),
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(),
                                            ),
                                          ],
                                        ),
                                        const Divider(color: GlassTokens.glassHairline, height: 12),
                                        Row(
                                          children: [
                                            const Icon(Icons.phone, size: 14, color: Color(0xFF047857)),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: TextField(
                                                controller: idx < teamMobileControllers.length ? teamMobileControllers[idx] : null,
                                                keyboardType: TextInputType.phone,
                                                style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 12.5),
                                                decoration: const InputDecoration(
                                                  hintText: 'Owner Mobile * (for team owner login to bid)',
                                                  hintStyle: TextStyle(color: GlassTokens.inkMuted, fontSize: 11.5),
                                                  isDense: true,
                                                  border: InputBorder.none,
                                                  contentPadding: EdgeInsets.symmetric(vertical: 4),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),

                        // ==========================================
                        // TAB 3: ENTER PLAYERS (Photo Upload, Name, Role, Base Price)
                        // ==========================================
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'Player Pool (${playerEntries.length} Lots)',
                                  style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13, fontWeight: FontWeight.w800),
                                ),
                                const Spacer(),
                                ElevatedButton.icon(
                                  onPressed: _addPlayerField,
                                  icon: const Icon(Icons.person_add_alt_1, size: 14),
                                  label: const Text('Add Player', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: GlassTokens.mintGreen,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Expanded(
                              child: ListView.separated(
                                itemCount: playerEntries.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 10),
                                itemBuilder: (ctx, idx) {
                                  final p = playerEntries[idx];
                                  final nameCtrl = p['nameController'] as TextEditingController;
                                  final priceCtrl = p['priceController'] as TextEditingController;
                                  final role = p['role'] as PlayerRole;
                                  final photoUrl = (p['photoUrl'] as String?) ?? '';

                                  return Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: GlassTokens.glassHairline),
                                      boxShadow: GlassTokens.softShadow(),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: GlassTokens.bgLightBlue,
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                'LOT #${idx + 1}',
                                                style: const TextStyle(
                                                  color: GlassTokens.electricBlue,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w900,
                                                ),
                                              ),
                                            ),
                                            const Spacer(),
                                            if (playerEntries.length > 1)
                                              IconButton(
                                                tooltip: 'Remove player',
                                                icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 19),
                                                onPressed: () => _removePlayerField(idx),
                                                padding: EdgeInsets.zero,
                                                constraints: const BoxConstraints(),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            // Photo Upload Column
                                            Column(
                                              children: [
                                                InkWell(
                                                  onTap: () => _uploadPlayerPhoto(idx),
                                                  borderRadius: BorderRadius.circular(30),
                                                  child: _AuctionPlayerAvatar(
                                                    name: nameCtrl.text,
                                                    photoUrl: photoUrl,
                                                    radius: 26,
                                                  ),
                                                ),
                                                const SizedBox(height: 6),
                                                InkWell(
                                                  onTap: () => _uploadPlayerPhoto(idx),
                                                  borderRadius: BorderRadius.circular(8),
                                                  child: Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                    decoration: BoxDecoration(
                                                      color: GlassTokens.bgLightBlue,
                                                      borderRadius: BorderRadius.circular(8),
                                                      border: Border.all(color: GlassTokens.electricBlue.withValues(alpha: 0.3)),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        const Icon(Icons.add_a_photo_outlined, size: 12, color: GlassTokens.electricBlue),
                                                        const SizedBox(width: 4),
                                                        Text(
                                                          photoUrl.isEmpty ? 'Upload' : 'Change',
                                                          style: const TextStyle(
                                                            color: GlassTokens.electricBlue,
                                                            fontSize: 10,
                                                            fontWeight: FontWeight.w800,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(width: 14),
                                            // Name, Base Price, Role Inputs
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  const Text(
                                                    'Player Full Name *',
                                                    style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 11, fontWeight: FontWeight.w700),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  TextField(
                                                    controller: nameCtrl,
                                                    onChanged: (_) => setState(() {}),
                                                    style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13, fontWeight: FontWeight.w600),
                                                    decoration: InputDecoration(
                                                      hintText: 'e.g. Virat Sharma',
                                                      hintStyle: const TextStyle(color: GlassTokens.inkMuted, fontSize: 12),
                                                      isDense: true,
                                                      filled: true,
                                                      fillColor: GlassTokens.bgIcyWhite,
                                                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                                      border: OutlineInputBorder(
                                                        borderRadius: BorderRadius.circular(10),
                                                        borderSide: const BorderSide(color: GlassTokens.glassHairline),
                                                      ),
                                                      enabledBorder: OutlineInputBorder(
                                                        borderRadius: BorderRadius.circular(10),
                                                        borderSide: const BorderSide(color: GlassTokens.glassHairline),
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 10),
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        flex: 4,
                                                        child: Column(
                                                          crossAxisAlignment: CrossAxisAlignment.start,
                                                          children: [
                                                            const Text(
                                                              'Base Price (₹)',
                                                              style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 11, fontWeight: FontWeight.w700),
                                                            ),
                                                            const SizedBox(height: 4),
                                                            TextField(
                                                              controller: priceCtrl,
                                                              keyboardType: TextInputType.number,
                                                              style: const TextStyle(color: Color(0xFFB45309), fontSize: 13, fontWeight: FontWeight.w800),
                                                              decoration: InputDecoration(
                                                                prefixText: '₹ ',
                                                                prefixStyle: const TextStyle(color: Color(0xFFB45309), fontSize: 12, fontWeight: FontWeight.bold),
                                                                hintText: '500',
                                                                isDense: true,
                                                                filled: true,
                                                                fillColor: GlassTokens.bgIcyWhite,
                                                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                                                border: OutlineInputBorder(
                                                                  borderRadius: BorderRadius.circular(10),
                                                                  borderSide: const BorderSide(color: GlassTokens.glassHairline),
                                                                ),
                                                                enabledBorder: OutlineInputBorder(
                                                                  borderRadius: BorderRadius.circular(10),
                                                                  borderSide: const BorderSide(color: GlassTokens.glassHairline),
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                      const SizedBox(width: 10),
                                                      Expanded(
                                                        flex: 6,
                                                        child: Column(
                                                          crossAxisAlignment: CrossAxisAlignment.start,
                                                          children: [
                                                            const Text(
                                                              'Player Role',
                                                              style: TextStyle(color: GlassTokens.inkSecondary, fontSize: 11, fontWeight: FontWeight.w700),
                                                            ),
                                                            const SizedBox(height: 4),
                                                            Container(
                                                              padding: const EdgeInsets.symmetric(horizontal: 10),
                                                              decoration: BoxDecoration(
                                                                color: GlassTokens.bgIcyWhite,
                                                                borderRadius: BorderRadius.circular(10),
                                                                border: Border.all(color: GlassTokens.glassHairline),
                                                              ),
                                                              child: DropdownButtonHideUnderline(
                                                                child: DropdownButton<PlayerRole>(
                                                                  value: role,
                                                                  isExpanded: true,
                                                                  isDense: true,
                                                                  dropdownColor: Colors.white,
                                                                  iconEnabledColor: GlassTokens.inkPrimary,
                                                                  style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 12.5, fontWeight: FontWeight.w600),
                                                                  items: const [
                                                                    DropdownMenuItem(value: PlayerRole.batsman, child: Text('🏏 Batter')),
                                                                    DropdownMenuItem(value: PlayerRole.bowler, child: Text('⚾ Bowler')),
                                                                    DropdownMenuItem(value: PlayerRole.allRounder, child: Text('⚡ All-Rounder')),
                                                                    DropdownMenuItem(value: PlayerRole.wicketKeeper, child: Text('🧤 Wicketkeeper')),
                                                                  ],
                                                                  onChanged: (val) {
                                                                    if (val != null) {
                                                                      setState(() => p['role'] = val);
                                                                    }
                                                                  },
                                                                ),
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
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Bottom Actions
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: GlassTokens.inkSecondary,
                          side: const BorderSide(color: GlassTokens.glassHairline),
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      NeoGlassButton(
                        onPressed: _validateAndCreateAuction,
                        icon: Icons.rocket_launch,
                        gradient: NeoGlassTheme.amberGoldGradient,
                        child: const Text('Create & Launch Auction', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPurseField() {
    return TextField(
      controller: purseController,
      keyboardType: TextInputType.number,
      style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
      decoration: InputDecoration(
        labelText: 'Purse Budget (₹)',
        labelStyle: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11.5),
        hintText: '50000',
        hintStyle: const TextStyle(color: GlassTokens.inkMuted, fontSize: 11.5),
        filled: true,
        fillColor: GlassTokens.bgIcyWhite,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Widget _buildMinBidField() {
    return TextField(
      controller: minBidController,
      keyboardType: TextInputType.number,
      style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 13),
      decoration: InputDecoration(
        labelText: 'Min Bid (₹)',
        labelStyle: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11.5),
        hintText: '500',
        hintStyle: const TextStyle(color: GlassTokens.inkMuted, fontSize: 11.5),
        filled: true,
        fillColor: GlassTokens.bgIcyWhite,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _validateAndCreateAuction() {
    if (titleController.text.trim().isEmpty) {
      _tabController.animateTo(0);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(backgroundColor: Colors.redAccent, content: Text('Please enter an Auction Title.')),
      );
      return;
    }

    final purse = int.tryParse(purseController.text.trim()) ?? 50000;
    final minBid = int.tryParse(minBidController.text.trim()) ?? 500;
    final adminPass = adminPassController.text.trim().isNotEmpty ? adminPassController.text.trim() : 'admin123';

    // Extract entered team names and owner mobile numbers
    final enteredTeams = <Map<String, String>>[];
    for (int i = 0; i < teamNameControllers.length; i++) {
      final name = teamNameControllers[i].text.trim();
      final mob = (i < teamMobileControllers.length) ? teamMobileControllers[i].text.trim() : '';
      if (name.isNotEmpty) {
        enteredTeams.add({
          'name': name,
          'mobile': mob.isNotEmpty ? mob : '987654320${i + 1}',
        });
      }
    }

    if (enteredTeams.length < 2) {
      _tabController.animateTo(1);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(backgroundColor: Colors.redAccent, content: Text('Please enter at least 2 team names in Tab 2.')),
      );
      return;
    }

    // Extract entered player entries
    final enteredPlayers = <Map<String, dynamic>>[];
    for (final p in playerEntries) {
      final name = (p['nameController'] as TextEditingController).text.trim();
      final price = int.tryParse((p['priceController'] as TextEditingController).text.trim()) ?? 500;
      final photoUrl = (p['photoUrl'] as String? ?? '').trim();
      if (name.isNotEmpty) {
        enteredPlayers.add({
          'name': name,
          'role': p['role'] as PlayerRole,
          'price': price,
          if (photoUrl.isNotEmpty) 'photoUrl': photoUrl,
        });
      }
    }

    // Create Tournament first
    final title = titleController.text.trim();
    final shortCode = title.split(' ').map((w) => w.isNotEmpty ? w[0] : '').take(3).join().toUpperCase();
    final createdTourn = widget.db.createTournament(
      name: title,
      shortName: shortCode.isNotEmpty ? shortCode : 'AUC',
      location: 'Home Stadium',
      overs: 20,
      roomId: 'TOURN-${DateTime.now().millisecondsSinceEpoch % 10000}',
      passcode: '1234',
      createAuction: false,
    );

    // Create isolated Auction with host's exact entered teams & players
    final createdAuc = widget.db.createAuction(
      tournamentId: createdTourn.id,
      title: '$title Player Auction',
      adminPasscode: adminPass,
      maxPursePerTeam: purse,
      minBidIncrement: minBid,
      requiredTeamsCount: enteredTeams.length,
      customTeamsWithDetails: enteredTeams,
      customPlayers: enteredPlayers,
    );

    Navigator.pop(context, createdAuc);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF009270),
        content: Text('Auction "${createdAuc.title}" created with ${enteredTeams.length} Teams!'),
      ),
    );
  }
}

class _AuctionPlayerAvatar extends StatelessWidget {
  final String name;
  final String photoUrl;
  final double radius;

  const _AuctionPlayerAvatar({
    required this.name,
    required this.photoUrl,
    required this.radius,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initial = trimmed.isNotEmpty ? trimmed[0].toUpperCase() : '?';

    Widget fallback() => Text(
          initial,
          style: TextStyle(
            color: GlassTokens.electricBlue,
            fontSize: radius * 0.72,
            fontWeight: FontWeight.w800,
          ),
        );

    Widget imageWidget;
    if (photoUrl.startsWith('data:image')) {
      try {
        final base64Str = photoUrl.split(',').last;
        final bytes = base64Decode(base64Str);
        imageWidget = Image.memory(
          bytes,
          width: radius * 2,
          height: radius * 2,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback(),
        );
      } catch (_) {
        imageWidget = fallback();
      }
    } else if (photoUrl.isNotEmpty) {
      imageWidget = Image.network(
        photoUrl,
        width: radius * 2,
        height: radius * 2,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback(),
      );
    } else {
      imageWidget = fallback();
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: GlassTokens.bgLightBlue,
      child: ClipOval(child: imageWidget),
    );
  }
}
