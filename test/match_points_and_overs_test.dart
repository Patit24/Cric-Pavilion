import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cricket_app/models/models.dart';
import 'package:cricket_app/services/mock_database.dart';

void main() {
  group('Match Overs Override, Top-Order Wicket Points & Winning-Team MOTM', () {
    test('startMatchWithToss allows overriding tournament match overs before start', () {
      final db = MockDatabase();
      final match = MatchModel(
        id: 'm_ov_test',
        tournamentId: 't_1',
        stage: 'League Match',
        teamAId: 'ta',
        teamBId: 'tb',
        venue: 'Test Ground',
        dateTime: DateTime.now(),
        overs: 10,
      );
      db.matches.add(match);

      db.startMatchWithToss(
        matchId: match.id,
        tossWonBy: 'ta',
        tossDecision: 'bat',
        strikerId: 'pa1',
        nonStrikerId: 'pa2',
        bowlerId: 'pb1',
        overs: 7,
      );

      expect(match.overs, 7);
      expect(match.status, MatchStatus.live);
    });

    test('3 top-order wickets points equal 5 lower-order wickets', () {
      final db = MockDatabase();
      final match = MatchModel(
        id: 'm_pts_test',
        tournamentId: 'standalone',
        stage: 'Points Test',
        teamAId: 't_a',
        teamBId: 't_b',
        venue: 'Test Ground',
        dateTime: DateTime.now(),
        overs: 10,
        status: MatchStatus.completed,
        winnerId: 't_b',
        winMargin: '5 wickets',
      );
      db.matches.add(match);
      db.teams.addAll([
        Team(id: 't_a', tournamentId: 'standalone', name: 'Alpha', shortName: 'ALP', uniqueTeamCode: 'A1', passcode: '1234', ownerMobileNumber: '9000000001', ownerName: 'Owner A', primaryColor: const Color(0xFF000000), logoUrl: '', maxPurse: 1000, purseRemaining: 1000, squadCount: 11),
        Team(id: 't_b', tournamentId: 'standalone', name: 'Beta', shortName: 'BET', uniqueTeamCode: 'B1', passcode: '1234', ownerMobileNumber: '9000000002', ownerName: 'Owner B', primaryColor: const Color(0xFF000000), logoUrl: '', maxPurse: 1000, purseRemaining: 1000, squadCount: 11),
      ]);

      final inn = Innings(
        id: 'inn_pts_1',
        matchId: 'm_pts_test',
        inningsNumber: 1,
        battingTeamId: 't_a',
        bowlingTeamId: 't_b',
      );
      db.inningsList.add(inn);

      // 11 batters in exact batting order (#1..#11)
      for (int i = 1; i <= 11; i++) {
        db.battingScorecards.add(
          BattingScorecard(
            id: 'bat_$i',
            matchId: 'm_pts_test',
            inningsId: 'inn_pts_1',
            playerId: 'bat_p$i',
            playerName: 'Batter $i',
          ),
        );
      }

      // Bowler 1 takes 3 top-order wickets (#1, #2, #3)
      // Bowler 2 takes 5 lower-order wickets (#7, #8, #9, #10, #11)
      db.bowlingScorecards.addAll([
        BowlingScorecard(
          id: 'bw_top',
          matchId: 'm_pts_test',
          inningsId: 'inn_pts_1',
          playerId: 'bowl_top',
          playerName: 'Top Wicket Bowler',
          wickets: 3,
        ),
        BowlingScorecard(
          id: 'bw_low',
          matchId: 'm_pts_test',
          inningsId: 'inn_pts_1',
          playerId: 'bowl_low',
          playerName: 'Lower Wicket Bowler',
          wickets: 5,
        ),
      ]);

      for (int i = 1; i <= 3; i++) {
        db.deliveries.add(
          Delivery(
            id: 'd_top_$i',
            matchId: 'm_pts_test',
            inningsId: 'inn_pts_1',
            overNumber: 1,
            ballInOver: i,
            strikerId: 'bat_p$i',
            nonStrikerId: 'bat_p2',
            bowlerId: 'bowl_top',
            isWicket: true,
            dismissalType: DismissalType.bowled,
            dismissedPlayerId: 'bat_p$i',
            commentaryText: 'Wicket',
            deliverySequence: i,
            timestamp: DateTime.now(),
          ),
        );
      }
      for (int i = 7; i <= 11; i++) {
        db.deliveries.add(
          Delivery(
            id: 'd_low_$i',
            matchId: 'm_pts_test',
            inningsId: 'inn_pts_1',
            overNumber: 5,
            ballInOver: i - 6,
            strikerId: 'bat_p$i',
            nonStrikerId: 'bat_p8',
            bowlerId: 'bowl_low',
            isWicket: true,
            dismissalType: DismissalType.bowled,
            dismissedPlayerId: 'bat_p$i',
            commentaryText: 'Wicket',
            deliverySequence: i,
            timestamp: DateTime.now(),
          ),
        );
      }

      final pts = db.getMatchPlayerPoints('m_pts_test');
      final topBowler = pts.firstWhere((e) => e.playerId == 'bowl_top');
      final lowBowler = pts.firstWhere((e) => e.playerId == 'bowl_low');

      expect(topBowler.topOrderWickets, 3);
      expect(lowBowler.lowerOrderWickets, 5);
      expect(topBowler.bowlingPoints, 75.0);
      expect(lowBowler.bowlingPoints, 75.0);
      expect(topBowler.totalPoints, lowBowler.totalPoints);
    });

    test('Man of the Match is always selected from the winning team', () {
      final db = MockDatabase();
      final inn1 = Innings(
        id: 'inn_motm_1',
        matchId: 'm_motm_test',
        inningsNumber: 1,
        battingTeamId: 't_lose',
        bowlingTeamId: 't_win',
      );
      final m = MatchModel(
        id: 'm_motm_test',
        tournamentId: 'standalone',
        stage: 'MOTM Test',
        teamAId: 't_lose',
        teamBId: 't_win',
        venue: 'Eden Gardens',
        dateTime: DateTime.now(),
        overs: 10,
      );
      db.matches.add(m);
      final inn2 = Innings(
        id: 'inn_motm_2',
        matchId: 'm_motm_test',
        inningsNumber: 2,
        battingTeamId: 't_win',
        bowlingTeamId: 't_lose',
        totalRuns: 130,
        targetRuns: 125,
      );
      db.inningsList.addAll([inn1, inn2]);

      // Losing team A batter scores 120 runs (huge points)
      db.battingScorecards.add(
        BattingScorecard(
          id: 'bat_lose_star',
          matchId: 'm_motm_test',
          inningsId: 'inn_motm_1',
          playerId: 'lose_star',
          playerName: 'Losing Star',
          runs: 120,
          balls: 50,
          fours: 10,
          sixes: 8,
        ),
      );
      // Winning team B bowler takes 1 wicket (fewer points, but on winning team)
      db.bowlingScorecards.add(
        BowlingScorecard(
          id: 'bw_win_hero',
          matchId: 'm_motm_test',
          inningsId: 'inn_motm_1',
          playerId: 'win_hero',
          playerName: 'Winning Hero',
          wickets: 1,
        ),
      );

      db.endInningsEarly(inn2.id);

      expect(m.status, MatchStatus.completed);
      expect(m.winnerId, 't_win');
      expect(m.playerOfTheMatchId, 'win_hero');
      expect(m.playerOfTheMatchName, 'Winning Hero');
    });

    test('getTournamentStandings computes ICC Net Run Rate accurately', () {
      final db = MockDatabase();
      db.teams.addAll([
        Team(id: 'tk', tournamentId: 't_nrr', name: 'Kolkata', shortName: 'KOL', uniqueTeamCode: 'K1', passcode: '1234', ownerMobileNumber: '9000000010', ownerName: 'Owner', primaryColor: const Color(0xFF000000), logoUrl: '', maxPurse: 1000, purseRemaining: 1000, squadCount: 11),
        Team(id: 'tb', tournamentId: 't_nrr', name: 'Barasat', shortName: 'BT', uniqueTeamCode: 'B1', passcode: '1234', ownerMobileNumber: '9000000011', ownerName: 'Owner', primaryColor: const Color(0xFF000000), logoUrl: '', maxPurse: 1000, purseRemaining: 1000, squadCount: 11),
      ]);
      db.matches.add(
        MatchModel(
          id: 'm_nrr_1',
          tournamentId: 't_nrr',
          stage: 'League 1',
          teamAId: 'tk',
          teamBId: 'tb',
          venue: 'Test',
          dateTime: DateTime.now(),
          overs: 2,
          status: MatchStatus.completed,
          winnerId: 'tk',
          winMargin: '9 runs',
        ),
      );
      db.inningsList.addAll([
        Innings(id: 'inn_nrr_1', matchId: 'm_nrr_1', inningsNumber: 1, battingTeamId: 'tk', bowlingTeamId: 'tb', totalRuns: 63, legalBalls: 12),
        Innings(id: 'inn_nrr_2', matchId: 'm_nrr_1', inningsNumber: 2, battingTeamId: 'tb', bowlingTeamId: 'tk', totalRuns: 54, legalBalls: 12),
      ]);

      final standings = db.getTournamentStandings('t_nrr');
      final kol = standings.firstWhere((s) => s.teamId == 'tk');
      final bar = standings.firstWhere((s) => s.teamId == 'tb');

      expect(kol.netRunRate, 4.500);
      expect(bar.netRunRate, -4.500);
    });

    test('undoLastDelivery reverts team score, batter balls/runs, and bowler overs/runs', () {
      final db = MockDatabase();
      final match = MatchModel(
        id: 'm_undo_test',
        tournamentId: 'standalone',
        stage: 'Undo Test',
        teamAId: 't_ua',
        teamBId: 't_ub',
        venue: 'Test',
        dateTime: DateTime.now(),
        overs: 2,
      );
      db.matches.add(match);
      db.teams.addAll([
        Team(id: 't_ua', tournamentId: 'standalone', name: 'Team A', shortName: 'TA', uniqueTeamCode: 'TA1', passcode: '1234', ownerMobileNumber: '9000000020', ownerName: 'Owner', primaryColor: const Color(0xFF000000), logoUrl: '', maxPurse: 1000, purseRemaining: 1000, squadCount: 11),
        Team(id: 't_ub', tournamentId: 'standalone', name: 'Team B', shortName: 'TB', uniqueTeamCode: 'TB1', passcode: '1234', ownerMobileNumber: '9000000021', ownerName: 'Owner', primaryColor: const Color(0xFF000000), logoUrl: '', maxPurse: 1000, purseRemaining: 1000, squadCount: 11),
      ]);
      db.players.addAll([
        Player(id: 'ua1', teamId: 't_ua', fullName: 'Sumit', displayName: 'Sumit', role: PlayerRole.batsman),
        Player(id: 'ua2', teamId: 't_ua', fullName: 'Vulu', displayName: 'Vulu', role: PlayerRole.batsman),
        Player(id: 'ub1', teamId: 't_ub', fullName: 'KK', displayName: 'KK', role: PlayerRole.bowler),
      ]);

      db.startMatchWithToss(
        matchId: match.id,
        tossWonBy: 't_ua',
        tossDecision: 'bat',
        strikerId: 'ua1',
        nonStrikerId: 'ua2',
        bowlerId: 'ub1',
      );
      final inn = db.inningsList.firstWhere((i) => i.matchId == match.id);

      db.recordDelivery(inningsId: inn.id, runsBatter: 6);
      db.recordDelivery(inningsId: inn.id, runsBatter: 6);
      expect(inn.totalRuns, 12);
      expect(inn.legalBalls, 2);

      db.undoLastDelivery(inn.id);
      db.undoLastDelivery(inn.id);

      final batCard = db.battingScorecards.firstWhere((b) => b.inningsId == inn.id && b.playerId == 'ua1');
      final bowlCard = db.bowlingScorecards.firstWhere((b) => b.inningsId == inn.id && b.playerId == 'ub1');

      expect(inn.totalRuns, 0);
      expect(inn.legalBalls, 0);
      expect(batCard.runs, 0);
      expect(batCard.balls, 0);
      expect(batCard.sixes, 0);
      expect(bowlCard.runsConceded, 0);
      expect(bowlCard.legalBalls, 0);
      expect(bowlCard.oversStr, '0.0');
    });
  });
}
