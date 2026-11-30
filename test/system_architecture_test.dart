import 'package:flutter_test/flutter_test.dart';
import 'package:cricket_app/services/system_architecture.dart';

void main() {
  group('CricBeat System Architecture Runtime Primitives', () {
    test('InMemoryTTLCache stores, hits, and tracks hitRate', () {
      final cache = InMemoryTTLCache<String, String>(defaultTtl: const Duration(seconds: 10));
      expect(cache.get('missing'), isNull);
      cache.set('k1', 'v1');
      expect(cache.get('k1'), 'v1');
      expect(cache.hits, 1);
      expect(cache.misses, 1);
      expect(cache.hitRate, 0.5);
    });

    test('TokenBucketRateLimiter enforces capacity and throttles burst', () {
      final limiter = TokenBucketRateLimiter(capacity: 2, refillPerSecond: 0.0);
      expect(limiter.allowRequest('ip1'), isTrue);
      expect(limiter.allowRequest('ip1'), isTrue);
      expect(limiter.allowRequest('ip1'), isFalse);
    });

    test('CircuitBreaker trips OPEN after threshold failures and uses fallback', () async {
      final cb = CircuitBreaker(failureThreshold: 2, resetTimeout: const Duration(seconds: 30));
      expect(cb.state, CircuitState.closed);

      await cb.execute(() async => throw Exception('db down'), fallback: () => 'cached');
      expect(cb.state, CircuitState.closed);

      await cb.execute(() async => throw Exception('db down'), fallback: () => 'cached');
      expect(cb.state, CircuitState.open);

      final res = await cb.execute(() async => 'live', fallback: () => 'fallback-open');
      expect(res, 'fallback-open');
    });

    test('ConsistentHashRing routes keys deterministically across shards', () {
      final ring = ConsistentHashRing(nodes: ['shard-1', 'shard-2', 'shard-3']);
      final nodeA = ring.getNodeForKey('match_123');
      final nodeB = ring.getNodeForKey('match_123');
      expect(nodeA, isNotNull);
      expect(nodeA, nodeB);
      expect(ring.activeNodes.length, 3);
    });

    test('LoadBalancerRouter rotates healthy nodes and skips unhealthy ones', () {
      final lb = LoadBalancerRouter(['api-1', 'api-2', 'api-3']);
      lb.markUnhealthy('api-2');
      final first = lb.nextHealthyNode();
      final second = lb.nextHealthyNode();
      expect({first, second}, {'api-1', 'api-3'});
    });

    test('AsyncMessageQueue enqueues, broadcasts, and dequeues events', () async {
      final q = AsyncMessageQueue();
      final received = <String>[];
      final sub = q.stream.listen((e) => received.add(e.topic));

      q.enqueue(ArchitectureEvent(topic: 'BallRecorded', payload: '6 runs'));
      await Future<void>.delayed(Duration.zero);

      expect(q.depth, 1);
      expect(received, ['BallRecorded']);
      expect(q.dequeue()?.payload, '6 runs');
      expect(q.depth, 0);

      await sub.cancel();
      q.dispose();
    });
  });
}
