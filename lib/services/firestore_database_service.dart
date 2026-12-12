import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../models/models.dart';
import 'database_persistence_service.dart';
import 'mock_database.dart';

/// Cloud Firestore Realtime Database Synchronization Service for CricPavilion.
/// Enables seamless instant scoring updates and tournament synchronization
/// across Mobile phones, Desktop web browsers, and spectator devices worldwide.
class FirestoreDatabaseService {
  /// Checks whether Firebase has been initialized in the current environment
  static bool get isFirebaseAvailable {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static FirebaseFirestore? get _firestore => isFirebaseAvailable ? FirebaseFirestore.instance : null;
  static FirebaseAuth? get _auth => isFirebaseAvailable ? FirebaseAuth.instance : null;

  static bool isInitialized = false;
  static bool isSyncingInitial = false;
  static bool hasConnectionError = false;
  static bool isApplyingCloudUpdate = false;
  static DateTime? lastCloudSyncTime;
  static String lastSyncStatus = 'Not connected';
  static int cloudSyncCount = 0;

  static final List<StreamSubscription<dynamic>> _subscriptions = [];
  static Timer? _debouncePushTimer;
  static UserAccount? _lastActiveUser;
  static MockDatabase? _activeDb;

  // Collection names in Firestore
  static const String colMatches = 'matches';
  static const String colInnings = 'innings';
  static const String colDeliveries = 'deliveries';
  static const String colBattingScorecards = 'batting_scorecards';
  static const String colBowlingScorecards = 'bowling_scorecards';
  static const String colTournaments = 'tournaments';
  static const String colTeams = 'teams';
  static const String colPlayers = 'players';
  static const String colUsers = 'users';
  static const String colDeletedMatches = 'deleted_matches';
  static const String colDeletedTeams = 'deleted_teams';

  /// Tracks document IDs already present in Firestore to avoid redundant re-writes on app launch.
  static final Set<String> _cloudDocIds = {};

  /// Initializes real-time Firestore listeners and performs initial sync.
  static Future<void> init(MockDatabase db) async {
    _activeDb = db;
    if (!isFirebaseAvailable || isInitialized) return;

    try {
      isSyncingInitial = true;
      hasConnectionError = false;
      lastSyncStatus = 'Connecting to Cloud Firestore...';

      // 1. Ensure user authentication or restore logged-in user from Firebase Auth + Firestore
      if (db.currentUser != null) {
        await ensureFirebaseAuthForUser(db.currentUser);
      } else {
        // Try to restore a previously-logged-in user first
        await restoreUserFromFirebaseAuth(db);
        // If still no user (true guest), sign in anonymously so public
        // Firestore collections (matches, innings, deliveries) can stream
        // live scores without requiring the user to log in.
        if (_auth?.currentUser == null) {
          try {
            await _auth?.signInAnonymously();
            debugPrint('[FirestoreDatabaseService] Signed in anonymously for public live-score access');
          } catch (e) {
            debugPrint('[FirestoreDatabaseService] Anonymous sign-in notice: $e');
          }
        }
      }

      // 2. Perform initial parallel pull from Cloud Firestore to hydrate local state
      await _pullInitialCloudState(db);

      // 3. Start Real-time Stream Listeners on Firestore collections immediately
      _setupRealtimeListeners(db);

      // 4. Push any missing local records in background without blocking UI/listeners
      _pushMissingLocalRecords(db);

      isInitialized = true;
      isSyncingInitial = false;
      hasConnectionError = false;
      lastSyncStatus = 'Live connected (Firestore)';
      lastCloudSyncTime = DateTime.now();
      debugPrint('[FirestoreDatabaseService] Successfully connected to Cloud Firestore (cricpavilion-750c5)');
    } catch (e) {
      isSyncingInitial = false;
      hasConnectionError = true;
      lastSyncStatus = 'Connection error: $e';
      debugPrint('[FirestoreDatabaseService] Initialization notice: $e');
    }
  }

  /// Reconnects Firestore real-time streams and re-pulls latest cloud state
  static Future<void> reconnect(MockDatabase db) async {
    dispose();
    await init(db);
    db.notifyListeners();
  }

  /// Cancels all active Firestore listeners
  static void dispose() {
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();
    _debouncePushTimer?.cancel();
    isInitialized = false;
  }

  /// Ensures Firebase Auth has an active session for the logged in user
  static Future<bool> ensureFirebaseAuthForUser(UserAccount? user) async {
    if (!isFirebaseAvailable || _auth == null) return false;
    if (user != null) {
      _lastActiveUser = user;
    }

    // If we have an active non-anonymous session that already matches, reuse it
    final currentFbUser = _auth!.currentUser;
    if (currentFbUser != null && !currentFbUser.isAnonymous) {
      return true;
    }

    final target = user ?? _lastActiveUser;
    if (target == null) {
      if (currentFbUser != null) return true;
      try {
        await _auth!.signInAnonymously();
        return _auth!.currentUser != null;
      } catch (_) {
        return false;
      }
    }

    // Sign out any anonymous session before logging in as a real user
    if (currentFbUser != null && currentFbUser.isAnonymous) {
      try {
        await _auth!.signOut();
      } catch (_) {}
    }

    final safeId = target.id.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    final email = target.email.isNotEmpty
        ? target.email.trim().toLowerCase()
        : 'user_$safeId@cricpavilion.app';
    final password = target.passwordHash.isNotEmpty && target.passwordHash.length >= 6
        ? target.passwordHash
        : 'CricPavilion!2026';

    try {
      try {
        await _auth!.signInWithEmailAndPassword(email: email, password: password);
        return true;
      } on FirebaseAuthException catch (e) {
        if (e.code == 'user-not-found' || e.code == 'invalid-credential') {
          try {
            await _auth!.createUserWithEmailAndPassword(email: email, password: password);
            return true;
          } on FirebaseAuthException {
            // Fall through to deterministic sync bridge account below
          }
        }
      }
    } catch (e) {
      debugPrint('[FirestoreDatabaseService] primary FirebaseAuth bridge notice: $e');
    }

    // Fallback: deterministic sync bridge account (handles Mobile OTP / Google cross-login)
    try {
      final syncEmail = 'sync_$safeId@sync.cricpavilion.app';
      final syncPwd = 'CricSync!2026_$safeId';
      try {
        await _auth!.signInWithEmailAndPassword(email: syncEmail, password: syncPwd);
        return true;
      } on FirebaseAuthException catch (e) {
        if (e.code == 'user-not-found' || e.code == 'invalid-credential') {
          await _auth!.createUserWithEmailAndPassword(email: syncEmail, password: syncPwd);
          return true;
        }
      }
    } catch (e) {
      debugPrint('[FirestoreDatabaseService] sync bridge fallback notice: $e');
    }
    return _auth?.currentUser != null;
  }

  /// Sanitizes map payload so fields with null values are removed or conform to Firestore rules.
  static Map<String, dynamic> _sanitizePayload(Map<String, dynamic> map, {String? collection}) {
    final clean = Map<String, dynamic>.from(map);
    clean.removeWhere((key, value) => value == null);

    if (collection == colMatches) {
      if ((clean['venue'] as String? ?? '').trim().isEmpty) clean['venue'] = 'Ground';
      if ((clean['stage'] as String? ?? '').trim().isEmpty) clean['stage'] = 'Match';
      if ((clean['teamAId'] as String? ?? '').trim().isEmpty) clean['teamAId'] = 'team_a';
      if ((clean['teamBId'] as String? ?? '').trim().isEmpty) clean['teamBId'] = 'team_b';
    } else if (collection == colTournaments) {
      if ((clean['location'] as String? ?? '').trim().isEmpty) clean['location'] = 'Local Ground';
      final banner = clean['bannerUrl'] as String? ?? '';
      if (banner.length > 450000) clean['bannerUrl'] = '';
      final logo = clean['logoUrl'] as String? ?? '';
      if (logo.length > 450000) clean['logoUrl'] = '';
    } else if (collection == colTeams) {
      final logo = clean['logoUrl'] as String? ?? '';
      if (logo.length > 450000) clean['logoUrl'] = '';
    } else if (collection == colPlayers) {
      final photo = clean['photoUrl'] as String? ?? '';
      if (photo.length > 450000) clean['photoUrl'] = '';
    } else if (collection == colDeliveries) {
      if ((clean['strikerId'] as String? ?? '').trim().isEmpty) clean['strikerId'] = 'batter_1';
      if ((clean['nonStrikerId'] as String? ?? '').trim().isEmpty) clean['nonStrikerId'] = 'batter_2';
      if ((clean['bowlerId'] as String? ?? '').trim().isEmpty) clean['bowlerId'] = 'bowler_1';
      final bio = clean['ballInOver'];
      if (bio is int && bio < 1) clean['ballInOver'] = 1;
      if (bio is int && bio > 50) clean['ballInOver'] = 50;
    } else if (collection == colInnings) {
      if ((clean['oversStr'] as String? ?? '').trim().isEmpty) clean['oversStr'] = '0.0';
    }
    return clean;
  }

  // =========================================================================
  // REAL-TIME FIRESTORE LISTENERS
  // =========================================================================

  static void _setupRealtimeListeners(MockDatabase db) {
    if (!isFirebaseAvailable || _firestore == null) return;

    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();

    // 1. Matches Realtime Stream
    final matchSub = _firestore!.collection(colMatches).snapshots().listen((snapshot) {
      if (snapshot.docChanges.isEmpty || snapshot.metadata.hasPendingWrites) return;
      isApplyingCloudUpdate = true;
      try {
        bool changed = false;
        for (final change in snapshot.docChanges) {
          if (change.type == DocumentChangeType.removed) {
            final removedId = change.doc.id;
            db.matches.removeWhere((m) => m.id == removedId);
            changed = true;
            continue;
          }
          final data = change.doc.data();
          if (data == null) continue;
          final match = DatabasePersistenceService.matchFromMap(data);
          if (db.deletedMatchIds.contains(match.id)) continue;
          final idx = db.matches.indexWhere((m) => m.id == match.id);
          if (idx == -1) {
            db.matches.add(match);
            changed = true;
          } else {
            // Update existing match if cloud has updated status or score
            db.matches[idx] = match;
            changed = true;
          }
        }
        if (changed) {
          hasConnectionError = false;
          lastSyncStatus = 'Live connected (Firestore)';
          lastCloudSyncTime = DateTime.now();
          cloudSyncCount++;
          db.notifyListeners();
          DatabasePersistenceService.scheduleSaveDatabase(db);
        }
      } catch (e) {
        debugPrint('[FirestoreDatabaseService] matches listener error: $e');
      } finally {
        isApplyingCloudUpdate = false;
      }
    }, onError: (err) {
      hasConnectionError = true;
      lastSyncStatus = 'Live connection interrupted';
      db.notifyListeners();
      debugPrint('[FirestoreDatabaseService] matches stream error: $err');
    });
    _subscriptions.add(matchSub);

    // 2. Innings Realtime Stream
    final inningsSub = _firestore!.collection(colInnings).snapshots().listen((snapshot) {
      if (snapshot.docChanges.isEmpty || snapshot.metadata.hasPendingWrites) return;
      isApplyingCloudUpdate = true;
      try {
        bool changed = false;
        for (final change in snapshot.docChanges) {
          final data = change.doc.data();
          if (data == null) continue;
          final inn = DatabasePersistenceService.inningsFromMap(data);
          final idx = db.inningsList.indexWhere((i) => i.id == inn.id);
          if (idx == -1) {
            db.inningsList.add(inn);
            changed = true;
          } else {
            final localInn = db.inningsList[idx];
            final recent = _recentLocalInningsWrites[inn.id];
            final isRecentLocal = recent != null &&
                DateTime.now().difference(recent.pushedAt) <
                    const Duration(seconds: 8);
            if (isRecentLocal) {
              if (inn.legalBalls < localInn.legalBalls &&
                  inn.legalBalls != recent.legalBalls) {
                continue;
              }
              if (inn.legalBalls == localInn.legalBalls &&
                  inn.currentBowlerId != recent.bowlerId &&
                  localInn.currentBowlerId == recent.bowlerId) {
                continue;
              }
            }
            db.inningsList[idx] = inn;
            changed = true;
          }
        }
        if (changed) {
          lastCloudSyncTime = DateTime.now();
          db.notifyListeners();
          DatabasePersistenceService.scheduleSaveDatabase(db);
        }
      } catch (e) {
        debugPrint('[FirestoreDatabaseService] innings listener error: $e');
      } finally {
        isApplyingCloudUpdate = false;
      }
    }, onError: (err) {
      debugPrint('[FirestoreDatabaseService] innings stream error: $err');
    });
    _subscriptions.add(inningsSub);

    // 3. Deliveries are subscribed per-match on demand via
    // subscribeToMatchDeliveries(db, matchId) when ScorerScreen or
    // MatchDetailScreen opens, avoiding downloading all historical balls.

    // 4. Batting Scorecards Stream
    final batSub = _firestore!.collection(colBattingScorecards).snapshots().listen((snapshot) {
      if (snapshot.docChanges.isEmpty || snapshot.metadata.hasPendingWrites) return;
      isApplyingCloudUpdate = true;
      try {
        bool changed = false;
        for (final change in snapshot.docChanges) {
          final data = change.doc.data();
          if (data == null) continue;
          final b = DatabasePersistenceService.battingScorecardFromMap(data);
          final idx = db.battingScorecards.indexWhere((existing) => existing.id == b.id);
          if (idx == -1) {
            db.battingScorecards.add(b);
            changed = true;
          } else {
            final localB = db.battingScorecards[idx];
            final recent = _recentLocalInningsWrites[b.inningsId];
            if (recent != null &&
                DateTime.now().difference(recent.pushedAt) <
                    const Duration(seconds: 8) &&
                b.balls < localB.balls) {
              continue;
            }
            db.battingScorecards[idx] = b;
            changed = true;
          }
        }
        if (changed) {
          lastCloudSyncTime = DateTime.now();
          db.notifyListeners();
          DatabasePersistenceService.scheduleSaveDatabase(db);
        }
      } catch (e) {
        debugPrint('[FirestoreDatabaseService] batting scorecards listener error: $e');
      } finally {
        isApplyingCloudUpdate = false;
      }
    }, onError: (err) {
      debugPrint('[FirestoreDatabaseService] batting scorecards stream error: $err');
    });
    _subscriptions.add(batSub);

    // 5. Bowling Scorecards Stream
    final bowlSub = _firestore!.collection(colBowlingScorecards).snapshots().listen((snapshot) {
      if (snapshot.docChanges.isEmpty || snapshot.metadata.hasPendingWrites) return;
      isApplyingCloudUpdate = true;
      try {
        bool changed = false;
        for (final change in snapshot.docChanges) {
          final data = change.doc.data();
          if (data == null) continue;
          final bw = DatabasePersistenceService.bowlingScorecardFromMap(data);
          final idx = db.bowlingScorecards.indexWhere((existing) => existing.id == bw.id);
          if (idx == -1) {
            db.bowlingScorecards.add(bw);
            changed = true;
          } else {
            final localBw = db.bowlingScorecards[idx];
            final recent = _recentLocalInningsWrites[bw.inningsId];
            if (recent != null &&
                DateTime.now().difference(recent.pushedAt) <
                    const Duration(seconds: 8) &&
                bw.legalBalls < localBw.legalBalls) {
              continue;
            }
            db.bowlingScorecards[idx] = bw;
            changed = true;
          }
        }
        if (changed) {
          lastCloudSyncTime = DateTime.now();
          db.notifyListeners();
          DatabasePersistenceService.scheduleSaveDatabase(db);
        }
      } catch (e) {
        debugPrint('[FirestoreDatabaseService] bowling scorecards listener error: $e');
      } finally {
        isApplyingCloudUpdate = false;
      }
    }, onError: (err) {
      debugPrint('[FirestoreDatabaseService] bowling scorecards stream error: $err');
    });
    _subscriptions.add(bowlSub);

    // 6. Tournaments Stream
    final tournSub = _firestore!.collection(colTournaments).snapshots().listen((snapshot) {
      if (snapshot.docChanges.isEmpty) return;
      isApplyingCloudUpdate = true;
      try {
        bool changed = false;
        for (final change in snapshot.docChanges) {
          final data = change.doc.data();
          if (data == null) continue;
          final t = DatabasePersistenceService.tournamentFromMap(data);
          final idx = db.tournaments.indexWhere((existing) => existing.id == t.id);
          if (idx == -1) {
            db.tournaments.add(t);
            changed = true;
          } else {
            db.tournaments[idx] = t;
            changed = true;
          }
        }
        if (changed) {
          db.notifyListeners();
          DatabasePersistenceService.scheduleSaveDatabase(db);
        }
      } catch (e) {
        debugPrint('[FirestoreDatabaseService] tournaments listener error: $e');
      } finally {
        isApplyingCloudUpdate = false;
      }
    }, onError: (err) {
      debugPrint('[FirestoreDatabaseService] tournaments stream error: $err');
    });
    _subscriptions.add(tournSub);

    // 7. Teams Stream
    final teamSub = _firestore!.collection(colTeams).snapshots().listen((snapshot) {
      if (snapshot.docChanges.isEmpty) return;
      isApplyingCloudUpdate = true;
      try {
        bool changed = false;
        for (final change in snapshot.docChanges) {
          if (change.type == DocumentChangeType.removed) {
            final removedId = change.doc.id;
            db.teams.removeWhere((t) => t.id == removedId);
            changed = true;
            continue;
          }
          final data = change.doc.data();
          if (data == null) continue;
          final tm = DatabasePersistenceService.teamFromMap(data);
          if (db.deletedTeamIds.contains(tm.id)) continue;
          final idx = db.teams.indexWhere((existing) => existing.id == tm.id);
          if (idx == -1) {
            db.teams.add(tm);
            changed = true;
          } else {
            db.teams[idx] = tm;
            changed = true;
          }
        }
        if (changed) {
          db.notifyListeners();
          DatabasePersistenceService.scheduleSaveDatabase(db);
        }
      } catch (e) {
        debugPrint('[FirestoreDatabaseService] teams listener error: $e');
      } finally {
        isApplyingCloudUpdate = false;
      }
    }, onError: (err) {
      debugPrint('[FirestoreDatabaseService] teams stream error: $err');
    });
    _subscriptions.add(teamSub);

    // 8. Players Stream
    final playerSub = _firestore!.collection(colPlayers).snapshots().listen((snapshot) {
      if (snapshot.docChanges.isEmpty) return;
      isApplyingCloudUpdate = true;
      try {
        bool changed = false;
        for (final change in snapshot.docChanges) {
          final data = change.doc.data();
          if (data == null) continue;
          final p = DatabasePersistenceService.playerFromMap(data);
          final idx = db.players.indexWhere((existing) => existing.id == p.id);
          if (idx == -1) {
            db.players.add(p);
            changed = true;
          } else {
            db.players[idx] = p;
            changed = true;
          }
        }
        if (changed) {
          db.notifyListeners();
          DatabasePersistenceService.scheduleSaveDatabase(db);
        }
      } catch (e) {
        debugPrint('[FirestoreDatabaseService] players listener error: $e');
      } finally {
        isApplyingCloudUpdate = false;
      }
    }, onError: (err) {
      debugPrint('[FirestoreDatabaseService] players stream error: $err');
    });
    _subscriptions.add(playerSub);
  }

  // =========================================================================
  // INITIAL PULL & SEED
  // =========================================================================

  static Future<void> _pullInitialCloudState(MockDatabase db) async {
    if (!isFirebaseAvailable || _firestore == null) return;

    isApplyingCloudUpdate = true;
    try {
      bool changed = false;

      // Fetch only the 4 core collections on startup; players, deliveries, and
      // scorecards stream once via _setupRealtimeListeners to avoid 2x reads.
      final results = await Future.wait([
        _firestore!.collection(colTournaments).get(),
        _firestore!.collection(colTeams).get(),
        _firestore!.collection(colMatches).get(),
        _firestore!.collection(colInnings).get(),
      ]);

      final tournSnap = results[0];
      final cloudTournIds = <String>{};
      for (final doc in tournSnap.docs) {
        cloudTournIds.add(doc.id);
        _cloudDocIds.add('$colTournaments::${doc.id}');
        final t = DatabasePersistenceService.tournamentFromMap(doc.data());
        final idx = db.tournaments.indexWhere((existing) => existing.id == t.id);
        if (idx == -1) {
          db.tournaments.add(t);
          changed = true;
        } else {
          db.tournaments[idx] = t;
          changed = true;
        }
      }

      final teamSnap = results[1];
      final cloudTeamIds = <String>{};
      for (final doc in teamSnap.docs) {
        cloudTeamIds.add(doc.id);
        _cloudDocIds.add('$colTeams::${doc.id}');
        final tm = DatabasePersistenceService.teamFromMap(doc.data());
        if (db.currentUser != null && db.deletedTeamIds.contains(tm.id)) continue;
        final idx = db.teams.indexWhere((existing) => existing.id == tm.id);
        if (idx == -1) {
          db.teams.add(tm);
          changed = true;
        } else {
          db.teams[idx] = tm;
          changed = true;
        }
      }

      final matchSnap = results[2];
      final cloudMatchIds = <String>{};
      for (final doc in matchSnap.docs) {
        cloudMatchIds.add(doc.id);
        _cloudDocIds.add('$colMatches::${doc.id}');
        final m = DatabasePersistenceService.matchFromMap(doc.data());
        if (db.currentUser != null && db.deletedMatchIds.contains(m.id)) continue;
        final idx = db.matches.indexWhere((existing) => existing.id == m.id);
        if (idx == -1) {
          db.matches.add(m);
          changed = true;
        } else {
          db.matches[idx] = m;
          changed = true;
        }
      }

      // Cloud Firestore is the single source of truth across all devices:
      // prune any localStorage tournaments/teams/matches that no longer exist in
      // Firestore, unless they are explicitly queued in pendingOfflineSyncIds.
      final beforeT = db.tournaments.length;
      final beforeTm = db.teams.length;
      final beforeM = db.matches.length;
      db.tournaments.removeWhere(
        (t) =>
            !cloudTournIds.contains(t.id) &&
            !db.pendingOfflineSyncIds.contains('$colTournaments::${t.id}'),
      );
      db.teams.removeWhere(
        (tm) =>
            !cloudTeamIds.contains(tm.id) &&
            !db.pendingOfflineSyncIds.contains('$colTeams::${tm.id}'),
      );
      db.matches.removeWhere(
        (m) =>
            !cloudMatchIds.contains(m.id) &&
            !db.pendingOfflineSyncIds.contains('$colMatches::${m.id}'),
      );
      if (db.tournaments.length != beforeT ||
          db.teams.length != beforeTm ||
          db.matches.length != beforeM) {
        changed = true;
      }

      final inningsSnap = results[3];
      for (final doc in inningsSnap.docs) {
        _cloudDocIds.add('$colInnings::${doc.id}');
        final inn = DatabasePersistenceService.inningsFromMap(doc.data());
        final idx = db.inningsList.indexWhere((existing) => existing.id == inn.id);
        if (idx == -1) {
          db.inningsList.add(inn);
          changed = true;
        } else {
          db.inningsList[idx] = inn;
        }
      }

      if (changed) {
        db.notifyListeners();
        DatabasePersistenceService.saveDatabase(db);
      }
    } catch (e) {
      debugPrint('[FirestoreDatabaseService] pullInitialCloudState notice: $e');
    } finally {
      isApplyingCloudUpdate = false;
    }
  }

  /// Pushes any locally created tournaments, teams, players, or matches to Firestore
  /// so that if a match was created while offline or before connection, it becomes visible to all devices.
  /// Runs after a user logs in so any local creations or pending deletions
  /// made while signed out (or offline) are immediately synchronized to Firestore.
  static Future<void> syncPendingRecordsAfterLogin(MockDatabase db) async {
    await _pushMissingLocalRecords(db);
  }

  static Future<void> _pushMissingLocalRecords(MockDatabase db) async {
    if (!isFirebaseAvailable || _firestore == null) return;

    // Skip push for anonymous/guest sessions — only authenticated users can write
    if (db.currentUser == null) return;

    final isAuth = await ensureFirebaseAuthForUser(db.currentUser);
    if (!isAuth) return;

    try {
      // Push ONLY records explicitly queued while offline/unauthenticated.
      // Never resurrect arbitrary localStorage items that were deleted in Cloud Firestore.
      for (final t in db.tournaments) {
        if (db.pendingOfflineSyncIds.contains('$colTournaments::${t.id}')) {
          await pushTournament(t);
        }
      }
      for (final tm in db.teams) {
        if (db.pendingOfflineSyncIds.contains('$colTeams::${tm.id}')) {
          await pushTeam(tm);
        }
      }
      for (final m in db.matches) {
        if (db.pendingOfflineSyncIds.contains('$colMatches::${m.id}')) {
          await pushMatch(m);
        }
      }
      for (final inn in db.inningsList) {
        if (db.pendingOfflineSyncIds.contains('$colInnings::${inn.id}')) {
          await pushInnings(inn);
        }
      }
      // Sync pending local deletions to Cloud Firestore so other devices don't keep stale docs
      bool clearedDeletions = false;
      for (final delMatchId in db.deletedMatchIds.toList()) {
        final ok = await deleteMatchDoc(delMatchId, user: db.currentUser);
        if (ok) {
          _cloudDocIds.remove('$colMatches::$delMatchId');
          db.deletedMatchIds.remove(delMatchId);
          clearedDeletions = true;
        }
      }
      for (final delTeamId in db.deletedTeamIds.toList()) {
        final ok = await deleteTeamDoc(delTeamId, user: db.currentUser);
        if (ok) {
          _cloudDocIds.remove('$colTeams::$delTeamId');
          db.deletedTeamIds.remove(delTeamId);
          clearedDeletions = true;
        }
      }
      if (clearedDeletions) {
        db.persistState();
      }
      // Note: deliveries & scorecards are pushed atomically during live scoring;
      // avoid bulk-pushing deliveries on app init to prevent unnecessary write costs.
    } catch (e) {
      debugPrint('[FirestoreDatabaseService] pushMissingLocalRecords notice: $e');
    }
  }

  /// Force-syncs a single tournament's structure, teams, and matches to Firestore
  /// and removes any orphaned cloud matches/teams that were deleted locally.
  static Future<bool> syncTournamentNow(MockDatabase db, String tournamentId) async {
    if (!isFirebaseAvailable || _firestore == null) return false;
    if (db.currentUser == null) return false;
    final isAuth = await ensureFirebaseAuthForUser(db.currentUser);
    if (!isAuth) return false;

    try {
      final tourn = db.tournaments.where((t) => t.id == tournamentId).firstOrNull;
      if (tourn != null) {
        await pushTournament(tourn);
      }

      final localTeams = db.teams.where((t) => t.tournamentId == tournamentId).toList();
      final localTeamIds = localTeams.map((t) => t.id).toSet();
      for (final tm in localTeams) {
        await pushTeam(tm);
      }

      final localMatches = db.matches.where((m) => m.tournamentId == tournamentId).toList();
      final localMatchIds = localMatches.map((m) => m.id).toSet();
      for (final m in localMatches) {
        await pushMatch(m);
        for (final inn in db.inningsList.where((i) => i.matchId == m.id)) {
          await pushInnings(inn);
        }
      }

      // Remove stale cloud matches/teams for this tournament that no longer exist locally
      final cloudMatches = await _firestore!
          .collection(colMatches)
          .where('tournamentId', isEqualTo: tournamentId)
          .get();
      for (final doc in cloudMatches.docs) {
        if (!localMatchIds.contains(doc.id)) {
          await _firestore!.collection(colDeletedMatches).doc(doc.id).set({
            'id': doc.id,
            'deletedAt': FieldValue.serverTimestamp(),
            'deletedBy': db.currentUser?.id ?? 'organizer',
          });
          await doc.reference.delete();
          _cloudDocIds.remove('$colMatches::${doc.id}');
          db.deletedMatchIds.remove(doc.id);
        }
      }

      final cloudTeams = await _firestore!
          .collection(colTeams)
          .where('tournamentId', isEqualTo: tournamentId)
          .get();
      for (final doc in cloudTeams.docs) {
        if (!localTeamIds.contains(doc.id)) {
          await _firestore!.collection(colDeletedTeams).doc(doc.id).set({
            'id': doc.id,
            'deletedAt': FieldValue.serverTimestamp(),
            'deletedBy': db.currentUser?.id ?? 'organizer',
          });
          await doc.reference.delete();
          _cloudDocIds.remove('$colTeams::${doc.id}');
          db.deletedTeamIds.remove(doc.id);
        }
      }
      db.persistState();
      return true;
    } catch (e) {
      debugPrint('[FirestoreDatabaseService] syncTournamentNow error: $e');
      return false;
    }
  }

  // =========================================================================
  // DIRECT OUTBOUND WRITES (ATOMIC & REALTIME)
  // =========================================================================

  /// Pushes single Match to Firestore (queues locally only if offline/auth fails)
  static Future<void> pushMatch(MatchModel match) async {
    if (!isFirebaseAvailable || _firestore == null) return;
    final key = '$colMatches::${match.id}';
    try {
      final isAuth = await ensureFirebaseAuthForUser(null);
      if (!isAuth) {
        if (_activeDb?.pendingOfflineSyncIds.add(key) == true) {
          _activeDb?.persistState();
        }
        return;
      }
      final payload = _sanitizePayload(DatabasePersistenceService.matchToMap(match), collection: colMatches);
      await _firestore!.collection(colMatches).doc(match.id).set(payload, SetOptions(merge: true));
      if (_activeDb?.pendingOfflineSyncIds.remove(key) == true) {
        _activeDb?.persistState();
      }
    } catch (e) {
      if (_activeDb?.pendingOfflineSyncIds.add(key) == true) {
        _activeDb?.persistState();
      }
      debugPrint('[FirestoreDatabaseService] pushMatch error: $e');
    }
  }

  static final Map<String, ({int legalBalls, String? bowlerId, DateTime pushedAt})>
      _recentLocalInningsWrites = {};

  static void markLocalInningsWrite(Innings innings) {
    _recentLocalInningsWrites[innings.id] = (
      legalBalls: innings.legalBalls,
      bowlerId: innings.currentBowlerId,
      pushedAt: DateTime.now(),
    );
  }

  /// Pushes single Innings to Firestore
  static Future<void> pushInnings(Innings innings) {
    markLocalInningsWrite(innings);
    if (!isFirebaseAvailable || _firestore == null) return Future.value();
    final id = innings.id;
    final payload = _sanitizePayload(DatabasePersistenceService.inningsToMap(innings), collection: colInnings);
    return _enqueueWrite(() async {
      try {
        final isAuth = await ensureFirebaseAuthForUser(null);
        if (!isAuth) return;
        await _firestore!.collection(colInnings).doc(id).set(payload, SetOptions(merge: true));
      } catch (e) {
        debugPrint('[FirestoreDatabaseService] pushInnings error: $e');
      }
    });
  }

  /// Pushes single Delivery (ball-by-ball) to Firestore
  static Future<void> pushDelivery(Delivery delivery) {
    if (!isFirebaseAvailable || _firestore == null) return Future.value();
    final id = delivery.id;
    final payload = _sanitizePayload(DatabasePersistenceService.deliveryToMap(delivery), collection: colDeliveries);
    return _enqueueWrite(() async {
      try {
        final isAuth = await ensureFirebaseAuthForUser(null);
        if (!isAuth) return;
        await _firestore!.collection(colDeliveries).doc(id).set(payload, SetOptions(merge: true));
      } catch (e) {
        debugPrint('[FirestoreDatabaseService] pushDelivery error: $e');
      }
    });
  }

  /// Pushes single BattingScorecard to Firestore
  static Future<void> pushBattingScorecard(BattingScorecard card) {
    if (!isFirebaseAvailable || _firestore == null) return Future.value();
    final id = card.id;
    final payload = _sanitizePayload(DatabasePersistenceService.battingScorecardToMap(card));
    return _enqueueWrite(() async {
      try {
        final isAuth = await ensureFirebaseAuthForUser(null);
        if (!isAuth) return;
        await _firestore!.collection(colBattingScorecards).doc(id).set(payload, SetOptions(merge: true));
      } catch (e) {
        debugPrint('[FirestoreDatabaseService] pushBattingScorecard error: $e');
      }
    });
  }

  /// Pushes single BowlingScorecard to Firestore
  static Future<void> pushBowlingScorecard(BowlingScorecard card) {
    if (!isFirebaseAvailable || _firestore == null) return Future.value();
    final id = card.id;
    final payload = _sanitizePayload(DatabasePersistenceService.bowlingScorecardToMap(card));
    return _enqueueWrite(() async {
      try {
        final isAuth = await ensureFirebaseAuthForUser(null);
        if (!isAuth) return;
        await _firestore!.collection(colBowlingScorecards).doc(id).set(payload, SetOptions(merge: true));
      } catch (e) {
        debugPrint('[FirestoreDatabaseService] pushBowlingScorecard error: $e');
      }
    });
  }

  /// Pushes single Tournament to Firestore (queues locally only if offline/auth fails)
  static Future<void> pushTournament(Tournament tournament) async {
    if (!isFirebaseAvailable || _firestore == null) return;
    final key = '$colTournaments::${tournament.id}';
    try {
      final isAuth = await ensureFirebaseAuthForUser(null);
      if (!isAuth) {
        if (_activeDb?.pendingOfflineSyncIds.add(key) == true) {
          _activeDb?.persistState();
        }
        return;
      }
      final payload = _sanitizePayload(DatabasePersistenceService.tournamentToMap(tournament), collection: colTournaments);
      await _firestore!.collection(colTournaments).doc(tournament.id).set(payload, SetOptions(merge: true));
      if (_activeDb?.pendingOfflineSyncIds.remove(key) == true) {
        _activeDb?.persistState();
      }
    } catch (e) {
      if (_activeDb?.pendingOfflineSyncIds.add(key) == true) {
        _activeDb?.persistState();
      }
      debugPrint('[FirestoreDatabaseService] pushTournament error: $e');
    }
  }

  /// Pushes single Team to Firestore (queues locally only if offline/auth fails)
  static Future<void> pushTeam(Team team) async {
    if (!isFirebaseAvailable || _firestore == null) return;
    final key = '$colTeams::${team.id}';
    try {
      final isAuth = await ensureFirebaseAuthForUser(null);
      if (!isAuth) {
        if (_activeDb?.pendingOfflineSyncIds.add(key) == true) {
          _activeDb?.persistState();
        }
        return;
      }
      final payload = _sanitizePayload(DatabasePersistenceService.teamToMap(team), collection: colTeams);
      await _firestore!.collection(colTeams).doc(team.id).set(payload, SetOptions(merge: true));
      if (_activeDb?.pendingOfflineSyncIds.remove(key) == true) {
        _activeDb?.persistState();
      }
    } catch (e) {
      if (_activeDb?.pendingOfflineSyncIds.add(key) == true) {
        _activeDb?.persistState();
      }
      debugPrint('[FirestoreDatabaseService] pushTeam error: $e');
    }
  }

  /// Queries Cloud Firestore `/players` by normalized 10-digit mobile number
  /// so organizers can auto-resolve any registered player across devices.
  static Future<Player?> lookupPlayerByMobileInCloud(String normMobile) async {
    if (!isFirebaseAvailable || _firestore == null || normMobile.length < 10) {
      return null;
    }
    try {
      final snap = await _firestore!
          .collection(colPlayers)
          .where('mobileNumber', isEqualTo: normMobile)
          .limit(1)
          .get();
      if (snap.docs.isEmpty) return null;
      return DatabasePersistenceService.playerFromMap(snap.docs.first.data());
    } catch (e) {
      debugPrint('[FirestoreDatabaseService] lookupPlayerByMobileInCloud error: $e');
      return null;
    }
  }

  /// Pushes single Player to Firestore
  static Future<void> pushPlayer(Player player) async {
    if (!isFirebaseAvailable || _firestore == null) return;
    try {
      final isAuth = await ensureFirebaseAuthForUser(null);
      if (!isAuth) return;
      final payload = _sanitizePayload(DatabasePersistenceService.playerToMap(player), collection: colPlayers);
      await _firestore!.collection(colPlayers).doc(player.id).set(payload, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[FirestoreDatabaseService] pushPlayer error: $e');
    }
  }

  /// Pushes authenticated user's profile to Firestore `/users/{firebaseUid}`
  /// so mobile verification status and contact info sync across all devices.
  static Future<void> pushUserProfile(UserAccount user) async {
    if (!isFirebaseAvailable || _firestore == null) return;
    try {
      final isAuth = await ensureFirebaseAuthForUser(user);
      if (!isAuth || _auth?.currentUser == null) return;
      final uid = _auth!.currentUser!.uid;
      final cleanEmail = user.email.trim().toLowerCase();
      if (cleanEmail.isEmpty || !cleanEmail.contains('@') || !cleanEmail.contains('.')) {
        return; // Satisfy firestore.rules isValidEmail check
      }
      final payload = _sanitizePayload(DatabasePersistenceService.userAccountToMap(user));
      payload['id'] = uid;
      payload['email'] = cleanEmail;
      if ((payload['fullName'] as String? ?? '').trim().isEmpty) {
        payload['fullName'] = 'Cricketer';
      }
      await _firestore!.collection(colUsers).doc(uid).set(payload, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[FirestoreDatabaseService] pushUserProfile error: $e');
    }
  }

  /// Fetches the authenticated user's profile from Firestore `/users/{firebaseUid}`
  /// and merges verification status & mobile number into MockDatabase.
  static Future<bool> fetchAndMergeCurrentUser(MockDatabase db) async {
    if (!isFirebaseAvailable || _firestore == null || _auth?.currentUser == null) return false;
    try {
      final uid = _auth!.currentUser!.uid;
      final doc = await _firestore!.collection(colUsers).doc(uid).get();
      if (!doc.exists || doc.data() == null) return false;

      final data = doc.data()!;
      final cloudEmail = (data['email'] as String? ?? '').trim().toLowerCase();
      final cloudMobile = (data['mobileNumber'] as String? ?? '').trim();
      final cloudVerified = data['isMobileVerified'] as bool? ?? false;
      final cloudName = (data['fullName'] as String? ?? '').trim();
      final cloudLinkedPlayerId = data['linkedPlayerId'] as String?;

      bool merged = false;
      if (db.currentUser != null) {
        if (cloudMobile.isNotEmpty && db.currentUser!.mobileNumber.isEmpty) {
          db.currentUser!.mobileNumber = cloudMobile;
          merged = true;
        }
        if (cloudVerified && !db.currentUser!.isMobileVerified) {
          db.currentUser!.isMobileVerified = true;
          merged = true;
        }
        if (cloudEmail.isNotEmpty && db.currentUser!.email.isEmpty) {
          db.currentUser!.email = cloudEmail;
          merged = true;
        }
        if (cloudName.isNotEmpty && (db.currentUser!.fullName.isEmpty || db.currentUser!.fullName == 'Cricketer')) {
          db.currentUser!.fullName = cloudName;
          merged = true;
        }
        if (cloudLinkedPlayerId != null && db.currentUser!.linkedPlayerId == null) {
          db.currentUser!.linkedPlayerId = cloudLinkedPlayerId;
          merged = true;
        }
      }

      if (merged) {
        db.notifyListeners();
        DatabasePersistenceService.saveDatabase(db);
      }
      return cloudVerified && cloudMobile.isNotEmpty;
    } catch (e) {
      debugPrint('[FirestoreDatabaseService] fetchAndMergeCurrentUser error: $e');
      return false;
    }
  }

  /// Restores the logged-in user from FirebaseAuth + Firestore `/users/{uid}`
  /// if local storage was empty or cleared on page refresh.
  static Future<void> restoreUserFromFirebaseAuth(MockDatabase db) async {
    if (db.currentUser != null || !isFirebaseAvailable || _firestore == null || _auth == null) return;
    try {
      User? fbUser = _auth!.currentUser;
      fbUser ??= await _auth!
          .authStateChanges()
          .first
          .timeout(const Duration(seconds: 1), onTimeout: () => _auth!.currentUser);
      if (fbUser == null) return;

      final doc = await _firestore!.collection(colUsers).doc(fbUser.uid).get();
      if (doc.exists && doc.data() != null) {
        final restored = DatabasePersistenceService.userAccountFromMap(doc.data()!);
        if (!db.users.any((u) => u.id == restored.id || (restored.email.isNotEmpty && u.email.toLowerCase() == restored.email.toLowerCase()))) {
          db.users.add(restored);
        }
        db.currentUser = db.users.where((u) => u.id == restored.id || (restored.email.isNotEmpty && u.email.toLowerCase() == restored.email.toLowerCase())).firstOrNull ?? restored;
        _lastActiveUser = db.currentUser;
        await DatabasePersistenceService.saveCurrentUserSession(db);
        db.notifyListeners();
        return;
      }

      // Fallback if user has Google profile in FirebaseAuth without a /users doc yet
      final email = fbUser.email ?? '';
      if (email.isNotEmpty &&
          !email.endsWith('@sync.cricpavilion.app') &&
          fbUser.providerData.any((p) => p.providerId == 'google.com')) {
        db.signInWithGoogle(
          email: email,
          displayName: fbUser.displayName ?? email.split('@').first,
          photoUrl: fbUser.photoURL,
        );
      }
    } catch (e) {
      debugPrint('[FirestoreDatabaseService] restoreUserFromFirebaseAuth notice: $e');
    }
  }

  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _matchDeliverySub;
  static String? _subscribedDeliveryMatchId;

  /// Subscribes to ball-by-ball deliveries for a single [matchId].
  static void subscribeToMatchDeliveries(MockDatabase db, String matchId) {
    if (!isFirebaseAvailable || _firestore == null || matchId.isEmpty) return;
    if (_subscribedDeliveryMatchId == matchId && _matchDeliverySub != null) return;
    _matchDeliverySub?.cancel();
    _subscribedDeliveryMatchId = matchId;
    _matchDeliverySub = _firestore!
        .collection(colDeliveries)
        .where('matchId', isEqualTo: matchId)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.docChanges.isEmpty || snapshot.metadata.hasPendingWrites) return;
      isApplyingCloudUpdate = true;
      try {
        bool changed = false;
        final existingIds = db.deliveries.map((d) => d.id).toSet();
        for (final change in snapshot.docChanges) {
          final data = change.doc.data();
          if (data == null) continue;
          final del = DatabasePersistenceService.deliveryFromMap(data);
          if (!existingIds.contains(del.id)) {
            db.deliveries.add(del);
            existingIds.add(del.id);
            changed = true;
          } else {
            final idx = db.deliveries.indexWhere((d) => d.id == del.id);
            if (idx != -1 && db.deliveries[idx].isUndone != del.isUndone) {
              db.deliveries[idx] = del;
              changed = true;
            }
          }
        }
        if (changed) {
          db.deliveries.sort((a, b) => a.deliverySequence.compareTo(b.deliverySequence));
          lastCloudSyncTime = DateTime.now();
          db.notifyListeners();
          DatabasePersistenceService.scheduleSaveDatabase(db);
        }
      } catch (e) {
        debugPrint('[FirestoreDatabaseService] match deliveries listener error: $e');
      } finally {
        isApplyingCloudUpdate = false;
      }
    }, onError: (err) {
      debugPrint('[FirestoreDatabaseService] match deliveries stream error: $err');
    });
  }

  /// Unsubscribes from the active per-match deliveries stream.
  static void unsubscribeFromMatchDeliveries() {
    _matchDeliverySub?.cancel();
    _matchDeliverySub = null;
    _subscribedDeliveryMatchId = null;
  }

  static Future<void> _writeQueue = Future<void>.value();

  /// Serializes Firestore writes in strict FIFO order so rapid ball-by-ball
  /// scoring never commits out of order.
  static Future<void> _enqueueWrite(Future<void> Function() task) {
    final next = _writeQueue.then((_) => task(), onError: (_) => task());
    _writeQueue = next.catchError((_) {});
    return next;
  }

  /// Immediate push for ball recording (delivery, innings, scorecards, match)
  static Future<void> pushLiveScoringEvent({
    required MatchModel match,
    required Innings innings,
    required Delivery delivery,
    required List<BattingScorecard> batCards,
    required List<BowlingScorecard> bowlCards,
    UserAccount? activeUser,
  }) {
    markLocalInningsWrite(innings);
    if (!isFirebaseAvailable || _firestore == null) return Future.value();

    // Snapshot payloads synchronously at call time so rapid consecutive taps
    // cannot mutate the map before the batch commits.
    final deliveryId = delivery.id;
    final deliveryPayload = _sanitizePayload(
      DatabasePersistenceService.deliveryToMap(delivery),
      collection: colDeliveries,
    );
    final inningsId = innings.id;
    final inningsPayload = _sanitizePayload(
      DatabasePersistenceService.inningsToMap(innings),
      collection: colInnings,
    );
    final matchId = match.id;
    final matchPayload = _sanitizePayload(
      DatabasePersistenceService.matchToMap(match),
      collection: colMatches,
    );
    final batPayloads = [
      for (final b in batCards)
        (id: b.id, data: _sanitizePayload(DatabasePersistenceService.battingScorecardToMap(b))),
    ];
    final bowlPayloads = [
      for (final bw in bowlCards)
        (id: bw.id, data: _sanitizePayload(DatabasePersistenceService.bowlingScorecardToMap(bw))),
    ];

    return _enqueueWrite(() async {
      try {
        final isAuth = await ensureFirebaseAuthForUser(activeUser);
        if (!isAuth) return;

        final batch = _firestore!.batch();
        batch.set(
          _firestore!.collection(colDeliveries).doc(deliveryId),
          deliveryPayload,
          SetOptions(merge: true),
        );
        batch.set(
          _firestore!.collection(colInnings).doc(inningsId),
          inningsPayload,
          SetOptions(merge: true),
        );
        batch.set(
          _firestore!.collection(colMatches).doc(matchId),
          matchPayload,
          SetOptions(merge: true),
        );
        for (final b in batPayloads) {
          batch.set(
            _firestore!.collection(colBattingScorecards).doc(b.id),
            b.data,
            SetOptions(merge: true),
          );
        }
        for (final bw in bowlPayloads) {
          batch.set(
            _firestore!.collection(colBowlingScorecards).doc(bw.id),
            bw.data,
            SetOptions(merge: true),
          );
        }

        await batch.commit();
        lastCloudSyncTime = DateTime.now();
        cloudSyncCount++;
      } catch (e) {
        debugPrint('[FirestoreDatabaseService] pushLiveScoringEvent error: $e');
      }
    });
  }

  /// No-op: all mutations now push atomically to Firestore (`pushMatch`,
  /// `pushTournament`, `pushTeam`, `pushLiveScoringEvent`, `deleteMatchDoc`, etc.).
  /// Keeping a bulk dump on every `notifyListeners()` caused thousands of redundant
  /// Firestore writes per session.
  static void pushStateInBackground(MockDatabase db) {
    _activeDb = db;
    if (!isFirebaseAvailable || isApplyingCloudUpdate) return;
    if (db.currentUser != null) {
      _lastActiveUser = db.currentUser;
    }
  }

  static Future<bool> deleteTeamDoc(String teamId, {UserAccount? user}) async {
    if (!isFirebaseAvailable || _firestore == null) return false;
    try {
      final isAuth = await ensureFirebaseAuthForUser(user ?? _lastActiveUser);
      if (!isAuth) {
        debugPrint('[FirestoreDatabaseService] deleteTeamDoc skipped: not authenticated');
        return false;
      }
      await _firestore!.collection(colDeletedTeams).doc(teamId).set({
        'id': teamId,
        'deletedAt': FieldValue.serverTimestamp(),
        'deletedBy': (user ?? _lastActiveUser)?.id ?? 'organizer',
      });
      await _firestore!.collection(colTeams).doc(teamId).delete();
      final byField = await _firestore!
          .collection(colTeams)
          .where('id', isEqualTo: teamId)
          .get();
      for (final doc in byField.docs) {
        await doc.reference.delete();
      }
      return true;
    } catch (e) {
      debugPrint('[FirestoreDatabaseService] deleteTeamDoc error: $e');
      return false;
    }
  }

  static Future<bool> deleteMatchDoc(String matchId, {UserAccount? user}) async {
    if (!isFirebaseAvailable || _firestore == null) return false;
    try {
      final isAuth = await ensureFirebaseAuthForUser(user ?? _lastActiveUser);
      if (!isAuth) {
        debugPrint('[FirestoreDatabaseService] deleteMatchDoc skipped: not authenticated');
        return false;
      }
      await _firestore!.collection(colDeletedMatches).doc(matchId).set({
        'id': matchId,
        'deletedAt': FieldValue.serverTimestamp(),
        'deletedBy': (user ?? _lastActiveUser)?.id ?? 'organizer',
      });
      await _firestore!.collection(colMatches).doc(matchId).delete();
      final byField = await _firestore!
          .collection(colMatches)
          .where('id', isEqualTo: matchId)
          .get();
      for (final doc in byField.docs) {
        await doc.reference.delete();
      }
      await _firestore!.collection(colInnings).doc('inn_${matchId}_1').delete();
      await _firestore!.collection(colInnings).doc('inn_${matchId}_2').delete();
      return true;
    } catch (e) {
      debugPrint('[FirestoreDatabaseService] deleteMatchDoc error: $e');
      return false;
    }
  }

  static Future<void> deleteTournamentDoc(String tournamentId, {UserAccount? user}) async {
    if (!isFirebaseAvailable || _firestore == null) return;
    try {
      final isAuth = await ensureFirebaseAuthForUser(user ?? _lastActiveUser);
      if (!isAuth) {
        debugPrint('[FirestoreDatabaseService] deleteTournamentDoc skipped: not authenticated');
        return;
      }
      await _firestore!.collection(colTournaments).doc(tournamentId).delete();
      final byField = await _firestore!
          .collection(colTournaments)
          .where('id', isEqualTo: tournamentId)
          .get();
      for (final doc in byField.docs) {
        await doc.reference.delete();
      }
    } catch (e) {
      debugPrint('[FirestoreDatabaseService] deleteTournamentDoc error: $e');
    }
  }
}
