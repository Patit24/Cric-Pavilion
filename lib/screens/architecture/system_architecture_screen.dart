import 'package:flutter/material.dart';
import '../../services/system_architecture.dart';
import '../../theme/glass_components.dart';

class SystemArchitectureScreen extends StatefulWidget {
  const SystemArchitectureScreen({super.key});

  @override
  State<SystemArchitectureScreen> createState() => _SystemArchitectureScreenState();
}

class _SystemArchitectureScreenState extends State<SystemArchitectureScreen> {
  String _selectedCategory = 'all';
  String _lastProbeOutput = 'Tap any live probe button below to exercise CricBeat runtime primitives.';
  final _keyController = TextEditingController(text: 'match_live_101');

  static const List<_ArchPillar> _pillars = [
    _ArchPillar(
      title: 'Load Balancing',
      category: 'edge',
      badge: 'L4 / L7',
      icon: Icons.alt_route_rounded,
      color: GlassTokens.electricBlue,
      summary: 'Distributes live match traffic across healthy edge API replicas using health-aware round-robin routing.',
      inCricBeat: 'LoadBalancerRouter cycles healthy edge-api nodes and skips degraded replicas automatically.',
    ),
    _ArchPillar(
      title: 'Caching',
      category: 'edge',
      badge: 'TTL / LRU',
      icon: Icons.bolt_rounded,
      color: GlassTokens.mintGreen,
      summary: 'Stores hot scorecards, leaderboards, and points tables in fast memory with TTL expiration.',
      inCricBeat: 'InMemoryTTLCache serves repeated viewer reads in <1ms and tracks hit/miss ratios.',
    ),
    _ArchPillar(
      title: 'CDN',
      category: 'edge',
      badge: 'Edge PoP',
      icon: Icons.public_rounded,
      color: GlassTokens.indigo,
      summary: 'Content Delivery Network caches static Flutter Web bundles, player avatars, and logos close to users.',
      inCricBeat: 'Firebase Hosting global CDN serves build/web assets and tournament banners from nearest PoP.',
    ),
    _ArchPillar(
      title: 'API Gateway',
      category: 'edge',
      badge: 'Ingress',
      icon: Icons.security_rounded,
      color: Color(0xFF0284C7),
      summary: 'Single entry point handling auth validation, request routing, rate limiting, and response shaping.',
      inCricBeat: 'Routes scoring mutations, public spectator reads, and auth tokens cleanly.',
    ),
    _ArchPillar(
      title: 'Rate Limiting',
      category: 'edge',
      badge: 'Token Bucket',
      icon: Icons.speed_rounded,
      color: Color(0xFFD97706),
      summary: 'Protects scoring and auth endpoints from spikes or abuse using burst + refill token buckets.',
      inCricBeat: 'TokenBucketRateLimiter enforces per-route request budgets with smooth token refill.',
    ),
    _ArchPillar(
      title: 'Microservices',
      category: 'compute',
      badge: 'Decoupled',
      icon: Icons.hub_rounded,
      color: GlassTokens.electricBlue,
      summary: 'Splits Scoring Engine, Tournament Standings, Player Identity, and Auction into independent services.',
      inCricBeat: 'Isolated service modules allow live scoring to stay responsive during heavy tournament queries.',
    ),
    _ArchPillar(
      title: 'Monolithic Architecture',
      category: 'compute',
      badge: 'Baseline',
      icon: Icons.view_in_ar_rounded,
      color: GlassTokens.inkSecondary,
      summary: 'Single deployable codebase where UI, business rules, and data access live in one process.',
      inCricBeat: 'Ideal for rapid v1 launch and local offline scoring; modularized here for clean service extraction.',
    ),
    _ArchPillar(
      title: 'Message Queue',
      category: 'compute',
      badge: 'Async FIFO',
      icon: Icons.queue_rounded,
      color: GlassTokens.indigo,
      summary: 'Decouples producers from consumers so ball-by-ball writes and notifications never block the UI.',
      inCricBeat: 'AsyncMessageQueue buffers delivery events and audit logs for asynchronous cloud sync.',
    ),
    _ArchPillar(
      title: 'Event-Driven Architecture',
      category: 'compute',
      badge: 'Pub / Sub',
      icon: Icons.podcasts_rounded,
      color: GlassTokens.mintGreen,
      summary: 'Components react to domain events (BallRecorded, WicketFell, MatchCompleted) via broadcast streams.',
      inCricBeat: 'Live Match Centre, NRR Points Table, and MOTM calculation update automatically on events.',
    ),
    _ArchPillar(
      title: 'Database Sharding',
      category: 'data',
      badge: 'Horizontal DB',
      icon: Icons.storage_rounded,
      color: GlassTokens.electricBlue,
      summary: 'Splits large match & delivery datasets across independent database shards by tournament or match ID.',
      inCricBeat: 'ConsistentHashRing maps each matchId to its owning shard node deterministically.',
    ),
    _ArchPillar(
      title: 'Replication',
      category: 'data',
      badge: 'Primary / Replica',
      icon: Icons.copy_all_rounded,
      color: GlassTokens.mintGreen,
      summary: 'Copies writes from primary database to read replicas for high spectator read throughput & failover.',
      inCricBeat: 'Cloud Firestore multi-region replication + local SharedPreferences replica for instant startup.',
    ),
    _ArchPillar(
      title: 'Partitioning',
      category: 'data',
      badge: 'Range / Hash',
      icon: Icons.view_column_rounded,
      color: GlassTokens.indigo,
      summary: 'Divides collections/tables into smaller partitions (by matchId or season) for fast indexed scans.',
      inCricBeat: 'Deliveries and scorecards are partitioned by matchId and inningsId.',
    ),
    _ArchPillar(
      title: 'Consistent Hashing',
      category: 'data',
      badge: 'Virtual Nodes',
      icon: Icons.donut_large_rounded,
      color: Color(0xFF7C3AED),
      summary: 'Minimizes key remapping when shards or cache nodes are added or removed from the ring.',
      inCricBeat: 'ConsistentHashRing uses SHA-256 virtual nodes to route keys with minimal churn.',
    ),
    _ArchPillar(
      title: 'Horizontal Scaling',
      category: 'data',
      badge: 'Scale Out',
      icon: Icons.unfold_more_double_rounded,
      color: GlassTokens.electricBlue,
      summary: 'Adds more stateless server instances or DB shards as concurrent match spectators grow.',
      inCricBeat: 'Stateless API nodes + sharded match streams scale out linearly for big tournaments.',
    ),
    _ArchPillar(
      title: 'Vertical Scaling',
      category: 'data',
      badge: 'Scale Up',
      icon: Icons.arrow_upward_rounded,
      color: GlassTokens.inkSecondary,
      summary: 'Increases CPU/RAM on a single node — simple to apply but bounded by hardware limits.',
      inCricBeat: 'Used for single-node aggregation workers; paired with horizontal scaling for web traffic.',
    ),
    _ArchPillar(
      title: 'CAP Theorem',
      category: 'resilience',
      badge: 'C / A / P',
      icon: Icons.balance_rounded,
      color: Color(0xFFB45309),
      summary: 'Under network partitions (P), distributed systems trade off strong Consistency (C) vs Availability (A).',
      inCricBeat: 'Scorer writes prioritize AP locally (never block a ball!) and converge via Firestore sync.',
    ),
    _ArchPillar(
      title: 'Fault Tolerance',
      category: 'resilience',
      badge: 'Self-Healing',
      icon: Icons.shield_rounded,
      color: Color(0xFF047857),
      summary: 'System continues operating cleanly when remote sync, network, or downstream nodes fail.',
      inCricBeat: 'Local SharedPreferences persistence + non-blocking startup keep scoring working offline.',
    ),
    _ArchPillar(
      title: 'Circuit Breaker',
      category: 'resilience',
      badge: 'Closed/Open',
      icon: Icons.electrical_services_rounded,
      color: Color(0xFFDC2626),
      summary: 'Trips OPEN after repeated failures to stop cascading timeouts, then probes recovery in HALF-OPEN.',
      inCricBeat: 'CircuitBreaker guards remote sync calls and falls back to local state immediately.',
    ),
  ];

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rt = CricBeatArchitectureRuntime.instance;
    final filtered = _selectedCategory == 'all'
        ? _pillars
        : _pillars.where((p) => p.category == _selectedCategory).toList();

    return Scaffold(
      backgroundColor: GlassTokens.bgIcyWhite,
      appBar: GlassNavbar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: GlassTokens.inkPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Row(
          children: [
            Icon(Icons.architecture_rounded, color: GlassTokens.electricBlue, size: 20),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'CricBeat System Architecture',
                style: TextStyle(color: GlassTokens.inkPrimary, fontSize: 16, fontWeight: FontWeight.w900),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      body: GlassScaffoldBackground(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Live Runtime Telemetry & Interactive Probe
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xF5FFFFFF), Color(0xE8EAF2FF)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white, width: 1.2),
                      boxShadow: GlassTokens.softShadow(),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.memory_rounded, size: 18, color: GlassTokens.electricBlue),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'LIVE ARCHITECTURE RUNTIME PROBE',
                                style: TextStyle(
                                  color: GlassTokens.inkPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Circuit: ${rt.circuitBreaker.state.name.toUpperCase()}',
                                style: const TextStyle(color: Color(0xFF047857), fontSize: 10, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _keyController,
                                style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 12.5),
                                decoration: InputDecoration(
                                  labelText: 'Match / Shard Key',
                                  isDense: true,
                                  filled: true,
                                  fillColor: Colors.white,
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton(
                              onPressed: () {
                                final key = _keyController.text.trim().isEmpty ? 'match_1' : _keyController.text.trim();
                                final allowed = rt.rateLimiter.allowRequest('probe');
                                final node = rt.loadBalancer.nextHealthyNode();
                                final shard = rt.shardRing.getNodeForKey(key);
                                final cached = rt.cache.get(key);
                                if (cached == null) {
                                  rt.cache.set(key, 'cached@$shard');
                                }
                                rt.eventQueue.enqueue(ArchitectureEvent(topic: 'Probe', payload: '$key -> $shard'));
                                setState(() {
                                  _lastProbeOutput =
                                      'RateLimit=${allowed ? "ALLOW" : "THROTTLED"} • LB=$node • Shard=$shard • Cache=${cached != null ? "HIT" : "MISS->STORED"} (hitRate ${(rt.cache.hitRate * 100).toStringAsFixed(0)}%) • QueueDepth=${rt.eventQueue.depth}';
                                });
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: GlassTokens.electricBlue,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: const Text('Run Probe', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: GlassTokens.bgIcyWhite,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: GlassTokens.glassHairline),
                          ),
                          child: Text(
                            _lastProbeOutput,
                            style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 11.5, fontFamily: 'monospace'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Category Filter Chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _catChip('all', 'All (${_pillars.length})'),
                        _catChip('edge', 'Edge & Gateway'),
                        _catChip('compute', 'Compute & Events'),
                        _catChip('data', 'Data & Scaling'),
                        _catChip('resilience', 'Resilience & CAP'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Architecture Pillar Cards
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: filtered.map((p) {
                      return SizedBox(
                        width: MediaQuery.of(context).size.width > 700 ? 454 : double.infinity,
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.92),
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
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: p.color.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(p.icon, size: 18, color: p.color),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      p.title,
                                      style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 14, fontWeight: FontWeight.w900),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: GlassTokens.bgLightBlue,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      p.badge,
                                      style: TextStyle(color: p.color, fontSize: 9.5, fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                p.summary,
                                style: const TextStyle(color: GlassTokens.inkSecondary, fontSize: 11.5, height: 1.4),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(
                                  color: GlassTokens.bgIcyWhite,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'CricBeat: ${p.inCricBeat}',
                                  style: const TextStyle(color: GlassTokens.inkPrimary, fontSize: 10.5, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _catChip(String id, String label) {
    final selected = _selectedCategory == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _selectedCategory = id),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? GlassTokens.electricBlue : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: selected ? GlassTokens.electricBlue : GlassTokens.glassHairline),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : GlassTokens.inkPrimary,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _ArchPillar {
  final String title;
  final String category;
  final String badge;
  final IconData icon;
  final Color color;
  final String summary;
  final String inCricBeat;

  const _ArchPillar({
    required this.title,
    required this.category,
    required this.badge,
    required this.icon,
    required this.color,
    required this.summary,
    required this.inCricBeat,
  });
}
