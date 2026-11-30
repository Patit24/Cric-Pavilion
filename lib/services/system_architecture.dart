import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'package:crypto/crypto.dart';

/// 1. Caching: In-memory TTL cache with hit/miss telemetry.
class InMemoryTTLCache<K, V> {
  final Duration defaultTtl;
  final int maxEntries;
  final Map<K, _CacheEntry<V>> _store = {};
  int hits = 0;
  int misses = 0;

  InMemoryTTLCache({
    this.defaultTtl = const Duration(seconds: 30),
    this.maxEntries = 256,
  });

  V? get(K key) {
    final entry = _store[key];
    if (entry == null) {
      misses++;
      return null;
    }
    if (DateTime.now().isAfter(entry.expiresAt)) {
      _store.remove(key);
      misses++;
      return null;
    }
    hits++;
    return entry.value;
  }

  void set(K key, V value, {Duration? ttl}) {
    if (_store.length >= maxEntries && !_store.containsKey(key)) {
      _store.remove(_store.keys.first);
    }
    _store[key] = _CacheEntry(value, DateTime.now().add(ttl ?? defaultTtl));
  }

  void invalidate(K key) => _store.remove(key);
  void clear() => _store.clear();
  int get length => _store.length;
  double get hitRate => (hits + misses) == 0 ? 0.0 : hits / (hits + misses);
}

class _CacheEntry<V> {
  final V value;
  final DateTime expiresAt;
  _CacheEntry(this.value, this.expiresAt);
}

/// 2. Rate Limiting: Token Bucket rate limiter per key (API Gateway / client guard).
class TokenBucketRateLimiter {
  final int capacity;
  final double refillPerSecond;
  final Map<String, _Bucket> _buckets = {};

  TokenBucketRateLimiter({
    this.capacity = 20,
    this.refillPerSecond = 5.0,
  });

  bool allowRequest(String key) {
    final now = DateTime.now();
    final bucket = _buckets.putIfAbsent(
      key,
      () => _Bucket(capacity.toDouble(), now),
    );
    final elapsedSeconds = now.difference(bucket.lastRefill).inMilliseconds / 1000.0;
    bucket.tokens = (bucket.tokens + elapsedSeconds * refillPerSecond).clamp(0.0, capacity.toDouble());
    bucket.lastRefill = now;

    if (bucket.tokens >= 1.0) {
      bucket.tokens -= 1.0;
      return true;
    }
    return false;
  }

  double remainingTokens(String key) => _buckets[key]?.tokens ?? capacity.toDouble();
}

class _Bucket {
  double tokens;
  DateTime lastRefill;
  _Bucket(this.tokens, this.lastRefill);
}

/// 3. Circuit Breaker & Fault Tolerance: Closed -> Open -> Half-Open state machine.
enum CircuitState { closed, open, halfOpen }

class CircuitBreaker {
  final int failureThreshold;
  final Duration resetTimeout;
  CircuitState state = CircuitState.closed;
  int consecutiveFailures = 0;
  DateTime? openedAt;

  CircuitBreaker({
    this.failureThreshold = 3,
    this.resetTimeout = const Duration(seconds: 15),
  });

  Future<T> execute<T>(Future<T> Function() action, {T Function()? fallback}) async {
    if (state == CircuitState.open) {
      if (openedAt != null && DateTime.now().difference(openedAt!) >= resetTimeout) {
        state = CircuitState.halfOpen;
      } else {
        if (fallback != null) return fallback();
        throw StateError('CircuitBreaker is OPEN');
      }
    }

    try {
      final result = await action();
      recordSuccess();
      return result;
    } catch (e) {
      recordFailure();
      if (fallback != null) return fallback();
      rethrow;
    }
  }

  void recordSuccess() {
    consecutiveFailures = 0;
    state = CircuitState.closed;
    openedAt = null;
  }

  void recordFailure() {
    consecutiveFailures++;
    if (consecutiveFailures >= failureThreshold) {
      state = CircuitState.open;
      openedAt = DateTime.now();
    }
  }
}

/// 4. Consistent Hashing: Virtual-node hash ring for Database Sharding & Partitioning.
class ConsistentHashRing {
  final int virtualNodes;
  final SplayTreeMap<int, String> _ring = SplayTreeMap<int, String>();

  ConsistentHashRing({this.virtualNodes = 32, List<String> nodes = const []}) {
    for (final n in nodes) {
      addNode(n);
    }
  }

  int _hash(String key) {
    final digest = sha256.convert(utf8.encode(key)).bytes;
    return (digest[0] << 24) | (digest[1] << 16) | (digest[2] << 8) | digest[3];
  }

  void addNode(String nodeId) {
    for (int i = 0; i < virtualNodes; i++) {
      _ring[_hash('$nodeId#$i')] = nodeId;
    }
  }

  void removeNode(String nodeId) {
    for (int i = 0; i < virtualNodes; i++) {
      _ring.remove(_hash('$nodeId#$i'));
    }
  }

  String? getNodeForKey(String key) {
    if (_ring.isEmpty) return null;
    final h = _hash(key);
    final tailKey = _ring.firstKeyAfter(h);
    return _ring[tailKey ?? _ring.firstKey()!];
  }

  List<String> get activeNodes => _ring.values.toSet().toList();
}

/// 5. Load Balancing: Health-aware Round-Robin router across service replicas.
class LoadBalancerRouter {
  final List<String> _nodes;
  final Set<String> _unhealthy = {};
  int _cursor = 0;

  LoadBalancerRouter(List<String> nodes) : _nodes = List<String>.from(nodes);

  void markUnhealthy(String node) => _unhealthy.add(node);
  void markHealthy(String node) => _unhealthy.remove(node);

  String? nextHealthyNode() {
    final healthy = _nodes.where((n) => !_unhealthy.contains(n)).toList();
    if (healthy.isEmpty) return null;
    final node = healthy[_cursor % healthy.length];
    _cursor++;
    return node;
  }
}

/// 6. Message Queue & Event-Driven Architecture: Buffered async queue + Pub/Sub bus.
class ArchitectureEvent {
  final String topic;
  final String payload;
  final DateTime timestamp;

  ArchitectureEvent({
    required this.topic,
    required this.payload,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

class AsyncMessageQueue {
  final Queue<ArchitectureEvent> _queue = Queue<ArchitectureEvent>();
  final StreamController<ArchitectureEvent> _bus = StreamController<ArchitectureEvent>.broadcast();

  Stream<ArchitectureEvent> get stream => _bus.stream;
  int get depth => _queue.length;

  void enqueue(ArchitectureEvent event) {
    _queue.addLast(event);
    _bus.add(event);
  }

  ArchitectureEvent? dequeue() => _queue.isEmpty ? null : _queue.removeFirst();

  void dispose() => _bus.close();
}

/// Shared singleton providing live architecture telemetry for CricBeat.
class CricBeatArchitectureRuntime {
  static final CricBeatArchitectureRuntime instance = CricBeatArchitectureRuntime._();

  CricBeatArchitectureRuntime._();

  final InMemoryTTLCache<String, String> cache = InMemoryTTLCache(defaultTtl: const Duration(seconds: 60));
  final TokenBucketRateLimiter rateLimiter = TokenBucketRateLimiter(capacity: 15, refillPerSecond: 3.0);
  final CircuitBreaker circuitBreaker = CircuitBreaker(failureThreshold: 3);
  final ConsistentHashRing shardRing = ConsistentHashRing(
    nodes: ['shard-ap-south-1', 'shard-ap-south-2', 'shard-eu-west-1'],
  );
  final LoadBalancerRouter loadBalancer = LoadBalancerRouter([
    'edge-api-01',
    'edge-api-02',
    'edge-api-03',
  ]);
  final AsyncMessageQueue eventQueue = AsyncMessageQueue();
}
