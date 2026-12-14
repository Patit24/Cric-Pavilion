import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cricket_app/models/models.dart';
import 'package:cricket_app/services/mock_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Team makeTeam(String id, String tournId, String name, String shortName, Color color) {
    return Team(
      id: id,
      tournamentId: tournId,
      name: name,
      shortName: shortName,
      primaryColor: color,
      logoUrl: '',
      purseRemaining: 0,
      maxPurse: 0,
      squadCount: 0,
    );
  }

  Player makePlayer(String id, String name, PlayerRole role, String teamId) {
    return Player(
      id: id,
      fullName: name,
      displayName: name,
      role: role,
      battingStyle: 'RHB',
      bowlingStyle: 'RM',
      basePrice: 0,
      teamId: teamId,
    );
  }

  group('Manual Tournament Match Creation & Statistics Engine', () {
    test('Creates manual matches without fixtures, aggregates stats, isolates tournaments, excludes abandoned matches, and supports MVP override', () async {
      final db = MockDatabase(loadDemoSeed: false);
      db.signInWithGoogle(
        email: 'organizer@cricbeat.app',
        displayName: 'Organizer',
      );

      // 1. Create Tournament 1 (no fixtures generated)
      final t1 = Tournament(
        id: 't_manual_1',
        name: 'CricBeat Cup 2026',
        shortName: 'CBC',
        location: 'Eden Ground',
        startDate: '2026-12-15',
        endDate: '2026-12-20',
        overs: 10,
        totalTeams: 4,
        status: 'ongoing',
        bannerUrl: '',
        createdByUserId: db.currentUser!.id,
        createdByEmail: db.currentUser!.email,
      );
      db.tournaments.add(t1);

      // 2. Add 4 teams and players
      final teamA = makeTeam('tm_a', t1.id, 'Alpha XI', 'ALP', Colors.teal);
      final teamB = makeTeam('tm_b', t1.id, 'Bravo XI', 'BRV', Colors.blue);
      final teamC = makeTeam('tm_c', t1.id, 'Charlie XI', 'CHR', Colors.orange);
      final teamD = makeTeam('tm_d', t1.id, 'Delta XI', 'DLT', Colors.purple);
      db.teams.addAll([teamA, teamB, teamC, teamD]);

      final pA1 = makePlayer('p_a1', 'Rahul Das', PlayerRole.batsman, teamA.id);
      final pA2 = makePlayer('p_a2', 'Ayan Roy', PlayerRole.allRounder, teamA.id);
      final pB1 = makePlayer('p_b1', 'Vikram Sen', PlayerRole.bowler, teamB.id);
      final pB2 = makePlayer('p_b2', 'Karan Paul', PlayerRole.wicketKeeper, teamB.id);
      final pC1 = makePlayer('p_c1', 'Suman Ghosh', PlayerRole.batsman, teamC.id);
      db.players.addAll([pA1, pA2, pB1, pB2, pC1]);

      // 3. Create Manual Match 1 without any fixtures
      final m1 = await db.createManualTournamentMatch(
        tournamentId: t1.id,
        teamAId: teamA.id,
        teamBId: teamB.id,
        stage: 'Manual Match 1',
        overs: 10,
        maxOversPerBowler: 2,
        playersPerTeam: 11,
        matchFormat: 'T10',
        playingXIA: [pA1.id, pA2.id],
        playingXIB: [pB1.id, pB2.id],
        captainAId: pA1.id,
        captainBId: pB1.id,
        keeperAId: pA2.id,
        keeperBId: pB2.id,
        tossWonBy: teamA.id,
        tossDecision: 'bat',
        startImmediately: true,
      );

      expect(m1.tournamentId, t1.id);
      expect(m1.status, MatchStatus.live);
      expect(m1.maxOversPerBowler, 2);
      expect(m1.matchFormat, 'T10');

      // Record realistic scorecard + deliveries for Match 1
      m1.status = MatchStatus.completed;
      m1.winnerId = teamA.id;
      m1.winMargin = '18 runs';
      m1.playerOfTheMatchId = pA1.id;
      m1.playerOfTheMatchName = pA1.fullName;

      db.battingScorecards.addAll([
        BattingScorecard(id: 'bc_1', matchId: m1.id, inningsId: '${m1.id}_inn1', playerId: pA1.id, playerName: pA1.fullName, runs: 64, balls: 30, fours: 6, sixes: 4, isOut: false),
        BattingScorecard(id: 'bc_2', matchId: m1.id, inningsId: '${m1.id}_inn1', playerId: pA2.id, playerName: pA2.fullName, runs: 18, balls: 14, fours: 2, sixes: 0, isOut: true),
      ]);
      db.bowlingScorecards.addAll([
        BowlingScorecard(id: 'bw_1', matchId: m1.id, inningsId: '${m1.id}_inn1', playerId: pB1.id, playerName: pB1.fullName, legalBalls: 12, runsConceded: 16, wickets: 3, maidens: 0),
      ]);
      db.deliveries.addAll([
        Delivery(
          id: 'd_catch_1',
          matchId: m1.id,
          inningsId: '${m1.id}_inn1',
          overNumber: 1,
          ballInOver: 3,
          deliverySequence: 3,
          strikerId: pA2.id,
          nonStrikerId: pA1.id,
          bowlerId: pB1.id,
          isWicket: true,
          dismissalType: DismissalType.caught,
          dismissedPlayerId: pA2.id,
          fielderId: pB2.id,
          commentaryText: 'Caught!',
          timestamp: DateTime.now(),
        ),
        Delivery(
          id: 'd_ro_1',
          matchId: m1.id,
          inningsId: '${m1.id}_inn1',
          overNumber: 2,
          ballInOver: 1,
          deliverySequence: 7,
          strikerId: pA1.id,
          nonStrikerId: pA2.id,
          bowlerId: pB1.id,
          isWicket: true,
          dismissalType: DismissalType.runOut,
          dismissedPlayerId: pA2.id,
          fielderId: pB2.id,
          commentaryText: 'Run out!',
          timestamp: DateTime.now(),
        ),
      ]);

      // Verify Orange Cap, Purple Cap, Fielders, Best Perf, MVP, Player Profile
      final batters = db.getTournamentTopBatters(t1.id);
      expect(batters.first.playerId, pA1.id);
      expect(batters.first.runs, 64);
      expect(batters.first.notOuts, 1);

      final bowlers = db.getTournamentTopBowlers(t1.id);
      expect(bowlers.first.playerId, pB1.id);
      expect(bowlers.first.wickets, 3);

      final fielders = db.getTournamentTopFielders(t1.id);
      expect(fielders.first.playerId, pB2.id);
      expect(fielders.first.catches, 1);
      expect(fielders.first.runOuts, 1);

      final bestBat = db.getTournamentBestBattingPerformances(t1.id);
      expect(bestBat.first.playerId, pA1.id);
      expect(bestBat.first.headline, '64* (30)');

      final mvpList = db.getTournamentMVPList(t1.id);
      expect(mvpList.first.playerId, pA1.id);
      expect(mvpList.first.potmCount, 1);

      final profile = db.getTournamentPlayerProfile(t1.id, pA1.id);
      expect(profile, isNotNull);
      expect(profile!.runs, 64);
      expect(profile.matches, 1);

      // 4. Abandoned match must NOT count in stats
      final mAbandoned = await db.createManualTournamentMatch(
        tournamentId: t1.id,
        teamAId: teamC.id,
        teamBId: teamD.id,
        stage: 'Abandoned Match',
        overs: 10,
      );
      db.battingScorecards.add(
        BattingScorecard(id: 'bc_ab', matchId: mAbandoned.id, inningsId: '${mAbandoned.id}_inn1', playerId: pC1.id, playerName: pC1.fullName, runs: 99, balls: 20, fours: 10, sixes: 8, isOut: false),
      );
      await db.abandonTournamentMatch(mAbandoned.id);
      expect(db.getTournamentTopBatters(t1.id).any((b) => b.playerId == pC1.id), isFalse);

      // 5. Tournament 2 stats remain 100% isolated
      final t2 = Tournament(
        id: 't_manual_2',
        name: 'Other Cup',
        shortName: 'OTH',
        location: 'Ground 2',
        startDate: '2026-12-21',
        endDate: '2026-12-22',
        overs: 10,
        totalTeams: 2,
        status: 'ongoing',
        bannerUrl: '',
      );
      db.tournaments.add(t2);
      expect(db.getTournamentTopBatters(t2.id), isEmpty);
      expect(db.getTournamentTopBowlers(t2.id), isEmpty);
      expect(db.getTournamentMVPList(t2.id), isEmpty);

      // 6. Organizer Manual MVP override
      await db.setTournamentManualMvp(t1.id, pB1.id);
      final overriddenMvp = db.getTournamentMVPList(t1.id);
      expect(overriddenMvp.first.playerId, pB1.id);
      expect(overriddenMvp.first.isManualOverride, isTrue);
    });
  });
}
