import 'package:flutter_test/flutter_test.dart';
import 'package:cricket_app/models/models.dart';
import 'package:cricket_app/services/mock_database.dart';

void main() {
  group('Extras (No-Ball / Wide runs) and Batter Retirement Tests', () {
    test('1. No-Ball with batsman boundary (1nb + 4): 5 runs total, 4 to batter, 1 to extras, legal balls unchanged', () {
      final db = MockDatabase(loadDemoSeed: true);
      final inn = db.inningsList.firstWhere((i) => i.id == 'inn_1');
      final initialRuns = inn.totalRuns;
      final initialLegalBalls = inn.legalBalls;
      final initialExtrasNb = inn.extrasNoBalls;
      final strikerId = inn.currentStrikerId!;
      final bowlerId = inn.currentBowlerId!;

      final strikerCardBefore = db.battingScorecards.firstWhere((b) => b.inningsId == inn.id && b.playerId == strikerId);
      final bowlerCardBefore = db.bowlingScorecards.firstWhere((b) => b.inningsId == inn.id && b.playerId == bowlerId);
      final initialBatterRuns = strikerCardBefore.runs;
      final initialBowlerRunsConceded = bowlerCardBefore.runsConceded;

      // Delivery: No-ball (1 run extra) + 4 runs off the bat
      db.recordDelivery(
        inningsId: inn.id,
        runsBatter: 4,
        extrasRuns: 1,
        extrasType: ExtrasType.noBall,
      );

      expect(inn.totalRuns, initialRuns + 5);
      expect(inn.legalBalls, initialLegalBalls, reason: 'No-ball does not count as a legal ball');
      expect(inn.extrasNoBalls, initialExtrasNb + 1);

      final strikerCardAfter = db.battingScorecards.firstWhere((b) => b.inningsId == inn.id && b.playerId == strikerId);
      final bowlerCardAfter = db.bowlingScorecards.firstWhere((b) => b.inningsId == inn.id && b.playerId == bowlerId);

      expect(strikerCardAfter.runs, initialBatterRuns + 4, reason: 'Batter is credited with boundary runs scored');
      expect(bowlerCardAfter.runsConceded, initialBowlerRunsConceded + 5, reason: 'Bowler is charged both no-ball extra and batter runs');
    });

    test('2. Wide ball with extra runs (1wd + 2 ran runs = 3 runs): charged to bowler, 0 legal balls', () {
      final db = MockDatabase(loadDemoSeed: true);
      final inn = db.inningsList.firstWhere((i) => i.id == 'inn_1');
      final initialRuns = inn.totalRuns;
      final initialLegalBalls = inn.legalBalls;
      final initialWides = inn.extrasWides;

      // Delivery: Wide with 2 additional overthrows/runs = 3 runs total
      db.recordDelivery(
        inningsId: inn.id,
        runsBatter: 0,
        extrasRuns: 3,
        extrasType: ExtrasType.wide,
      );

      expect(inn.totalRuns, initialRuns + 3);
      expect(inn.legalBalls, initialLegalBalls, reason: 'Wide ball does not count as a legal ball');
      expect(inn.extrasWides, initialWides + 3);
    });

    test('3. Retired Hurt: player marked not out, wickets count unchanged, ball is not counted, replacement takes crease', () {
      final db = MockDatabase(loadDemoSeed: true);
      final inn = db.inningsList.firstWhere((i) => i.id == 'inn_1');
      final initialWickets = inn.wickets;
      final initialLegalBalls = inn.legalBalls;
      final retiringStrikerId = inn.currentStrikerId!;
      const replacementId = 'pl_5';

      db.retireBatter(
        inningsId: inn.id,
        retiringPlayerId: retiringStrikerId,
        isHurt: true, // Retired Hurt (Injured)
        replacementPlayerId: replacementId,
      );

      // Wickets and legal balls must NOT change
      expect(inn.wickets, initialWickets, reason: 'Retired Hurt does not increment wickets');
      expect(inn.legalBalls, initialLegalBalls, reason: 'Retiring a batter does not consume a delivery ball');
      expect(inn.currentStrikerId, replacementId, reason: 'Replacement player immediately takes striker spot at crease');

      final card = db.battingScorecards.firstWhere((b) => b.inningsId == inn.id && b.playerId == retiringStrikerId);
      expect(card.isOut, isFalse, reason: 'Retired hurt player remains NOT OUT');
      expect(card.dismissalText, 'retired hurt');
    });

    test('4. Retired Out: player marked dismissed, wickets count increments, ball is not counted, replacement takes crease', () {
      final db = MockDatabase(loadDemoSeed: true);
      final inn = db.inningsList.firstWhere((i) => i.id == 'inn_1');
      final initialWickets = inn.wickets;
      final initialLegalBalls = inn.legalBalls;
      final retiringNonStrikerId = inn.currentNonStrikerId!;
      const replacementId = 'pl_5';

      db.retireBatter(
        inningsId: inn.id,
        retiringPlayerId: retiringNonStrikerId,
        isHurt: false, // Retired Out
        replacementPlayerId: replacementId,
      );

      expect(inn.wickets, initialWickets + 1, reason: 'Retired Out increments wickets count');
      expect(inn.legalBalls, initialLegalBalls, reason: 'Retiring out does not consume a delivery ball');
      expect(inn.currentNonStrikerId, replacementId, reason: 'Replacement player takes non-striker position');

      final card = db.battingScorecards.firstWhere((b) => b.inningsId == inn.id && b.playerId == retiringNonStrikerId);
      expect(card.isOut, isTrue, reason: 'Retired out player is marked OUT');
      expect(card.dismissalText, 'retired out');
    });

    test('5. Innings 1 Completion and Innings 2 explicit Crease Lineup selection', () {
      final db = MockDatabase(loadDemoSeed: true);
      final match = db.matches.firstWhere((m) => m.id == 'match_1');
      final inn1 = db.inningsList.firstWhere((i) => i.id == 'inn_1');

      // Complete Innings 1
      db.endInningsEarly(inn1.id);
      expect(inn1.isCompleted, isTrue);

      // Start Innings 2 with explicit custom lineup selection (not random/auto-assigned)
      const selectedStriker = 'pl_kol_1';
      const selectedNonStriker = 'pl_kol_2';
      const selectedBowler = 'pl_bar_bowler';

      final inn2 = db.startInnings2(
        matchId: match.id,
        strikerId: selectedStriker,
        nonStrikerId: selectedNonStriker,
        bowlerId: selectedBowler,
      );

      expect(inn2.inningsNumber, 2);
      expect(inn2.currentStrikerId, selectedStriker);
      expect(inn2.currentNonStrikerId, selectedNonStriker);
      expect(inn2.currentBowlerId, selectedBowler);
      expect(inn2.targetRuns, inn1.totalRuns + 1);
      expect(match.currentInningsNumber, 2);
    });

    test('Undo restores previous state across wickets and innings transition', () {
      final db = MockDatabase(loadDemoSeed: false);
      final p1 = db.registerPermanentPlayer(fullName: 'Batter One', mobileNumber: '9800003001');
      final p2 = db.registerPermanentPlayer(fullName: 'Batter Two', mobileNumber: '9800003002');
      final p3 = db.registerPermanentPlayer(fullName: 'Batter Three', mobileNumber: '9800003003');
      final b1 = db.registerPermanentPlayer(fullName: 'Bowler One', mobileNumber: '9800003004', role: PlayerRole.bowler);

      final match = db.createDirectMatch(
        matchName: 'Undo Test',
        teamAName: 'Team One',
        teamBName: 'Team Two',
        overs: 1,
        venue: 'Eden',
        playingXIA: [p1.id, p2.id, p3.id],
        playingXIB: [b1.id],
        strikerId: p1.id,
        nonStrikerId: p2.id,
        bowlerId: b1.id,
      );
      final inn1 = db.inningsList.firstWhere((i) => i.matchId == match.id && i.inningsNumber == 1);

      // 5 legal balls + 1 wicket on 6th ball -> ends Innings 1 & starts Innings 2
      for (int i = 0; i < 5; i++) {
        db.recordDelivery(inningsId: inn1.id, runsBatter: 1);
      }
      db.recordDelivery(
        inningsId: inn1.id,
        runsBatter: 0,
        isWicket: true,
        dismissalType: DismissalType.bowled,
        dismissedPlayerId: p2.id,
        nextBatterId: p3.id,
      );
      expect(inn1.isCompleted, isTrue);
      expect(match.currentInningsNumber, 2);
      final inn2 = db.inningsList.firstWhere((i) => i.matchId == match.id && i.inningsNumber == 2);

      // Undo from Innings 2 (0 balls) reverts back to Innings 1 at 0.5 overs & restores dismissed batter
      db.undoLastDelivery(inn2.id);
      expect(match.currentInningsNumber, 1);
      expect(match.status, MatchStatus.live);
      expect(inn1.isCompleted, isFalse);
      expect(inn1.legalBalls, 5);
      expect(inn1.wickets, 0);
      expect(db.inningsList.where((i) => i.matchId == match.id && i.inningsNumber == 2), isEmpty);
      final p2Card = db.battingScorecards.firstWhere((b) => b.inningsId == inn1.id && b.playerId == p2.id);
      expect(p2Card.isOut, isFalse);
      expect(p2Card.dismissalText, 'not out');
    });

    test('Over completion requires selecting a different bowler before next ball can be scored', () {
      final db = MockDatabase(loadDemoSeed: false);
      final p1 = db.registerPermanentPlayer(fullName: 'Bat 1', mobileNumber: '9800004001');
      final p2 = db.registerPermanentPlayer(fullName: 'Bat 2', mobileNumber: '9800004002');
      final b1 = db.registerPermanentPlayer(fullName: 'Bowler A', mobileNumber: '9800004003', role: PlayerRole.bowler);
      final b2 = db.registerPermanentPlayer(fullName: 'Bowler B', mobileNumber: '9800004004', role: PlayerRole.bowler);

      final match = db.createDirectMatch(
        matchName: 'Bowler Change Test',
        teamAName: 'Team One',
        teamBName: 'Team Two',
        overs: 2,
        venue: 'Eden',
        playingXIA: [p1.id, p2.id],
        playingXIB: [b1.id, b2.id],
        strikerId: p1.id,
        nonStrikerId: p2.id,
        bowlerId: b1.id,
      );
      final inn1 = db.inningsList.firstWhere((i) => i.matchId == match.id && i.inningsNumber == 1);

      for (int i = 0; i < 6; i++) {
        db.recordDelivery(inningsId: inn1.id, runsBatter: 1);
      }
      expect(inn1.legalBalls, 6);
      expect(inn1.currentBowlerId, isNull);

      // Cannot score without selecting a bowler
      db.recordDelivery(inningsId: inn1.id, runsBatter: 4);
      expect(inn1.legalBalls, 6);

      // Cannot bowl consecutive over with the same bowler (b1)
      db.setBowler(inn1.id, b1.id);
      db.recordDelivery(inningsId: inn1.id, runsBatter: 4);
      expect(inn1.legalBalls, 6);

      // Selecting a different bowler (b2) allows scoring the next over
      db.setBowler(inn1.id, b2.id);
      db.recordDelivery(inningsId: inn1.id, runsBatter: 4);
      expect(inn1.legalBalls, 7);
    });
  });
}
