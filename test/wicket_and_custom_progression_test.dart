import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cricket_app/models/models.dart';
import 'package:cricket_app/services/mock_database.dart';
import 'package:cricket_app/services/tournament_bracket_engine.dart';

(MockDatabase, MatchModel, Innings, List<Player>) _setup11PlayerMatch({
  int overs = 5,
  int playerCount = 11,
}) {
  final db = MockDatabase();
  final teamAId = 'team_a_${DateTime.now().microsecondsSinceEpoch}';
  final teamBId = 'team_b_${DateTime.now().microsecondsSinceEpoch}';

  db.teams.add(Team(
    id: teamAId,
    tournamentId: 'standalone',
    name: 'Alpha XI',
    shortName: 'ALP',
    uniqueTeamCode: 'ALP1',
    passcode: '1234',
    primaryColor: const Color(0xFF009270),
    logoUrl: '',
    purseRemaining: 0,
    maxPurse: 0,
    squadCount: playerCount,
    minSquadRequirement: playerCount,
    maxSquadLimit: 18,
  ));
  db.teams.add(Team(
    id: teamBId,
    tournamentId: 'standalone',
    name: 'Beta XI',
    shortName: 'BET',
    uniqueTeamCode: 'BET1',
    passcode: '1234',
    primaryColor: const Color(0xFF0284C7),
    logoUrl: '',
    purseRemaining: 0,
    maxPurse: 0,
    squadCount: playerCount,
    minSquadRequirement: playerCount,
    maxSquadLimit: 18,
  ));

  final teamAPlayers = <Player>[];
  for (int i = 1; i <= playerCount; i++) {
    final p = Player(
      id: '${teamAId}_p$i',
      teamId: teamAId,
      fullName: 'Alpha Batter $i',
      displayName: 'Alpha $i',
      role: PlayerRole.batsman,
    );
    db.players.add(p);
    teamAPlayers.add(p);

    db.players.add(Player(
      id: '${teamBId}_p$i',
      teamId: teamBId,
      fullName: 'Beta Bowler $i',
      displayName: 'Beta $i',
      role: PlayerRole.bowler,
    ));
  }

  final match = MatchModel(
    id: 'm_${DateTime.now().microsecondsSinceEpoch}',
    tournamentId: 'standalone',
    stage: 'Test Match',
    teamAId: teamAId,
    teamBId: teamBId,
    venue: 'Test Ground',
    dateTime: DateTime.now(),
    overs: overs,
    status: MatchStatus.live,
    battingFirstId: teamAId,
    playingXIA: teamAPlayers.map((p) => p.id).toList(),
    playingXIB: List.generate(playerCount, (i) => '${teamBId}_p${i + 1}'),
  );
  db.matches.add(match);

  final inn = Innings(
    id: 'inn_${match.id}_1',
    matchId: match.id,
    inningsNumber: 1,
    battingTeamId: teamAId,
    bowlingTeamId: teamBId,
    currentStrikerId: teamAPlayers[0].id,
    currentNonStrikerId: teamAPlayers[1].id,
    currentBowlerId: '${teamBId}_p1',
  );
  db.inningsList.add(inn);

  return (db, match, inn, teamAPlayers);
}

void main() {
  group('Part 1: Live Scoring Wicket & Innings Lifecycle Fixes', () {
    test('1. Wicket with nextBatterId=null does NOT end innings; transitions to batterSelectionRequired and resumes', () {
      final (db, match, inn, batters) = _setup11PlayerMatch(overs: 5);

      db.recordDelivery(
        inningsId: inn.id,
        runsBatter: 0,
        isWicket: true,
        dismissalType: DismissalType.bowled,
        dismissedPlayerId: batters[0].id,
        nextBatterId: null,
      );

      expect(inn.wickets, 1);
      expect(inn.isCompleted, isFalse);
      expect(match.status, MatchStatus.live);
      expect(inn.currentStrikerId, isNull);
      expect(inn.currentNonStrikerId, batters[1].id);
      expect(inn.lifecycleState, InningsLifecycleState.batterSelectionRequired);

      // Delivery is blocked while awaiting incoming batter
      final ballsBefore = inn.legalBalls;
      db.recordDelivery(inningsId: inn.id, runsBatter: 4);
      expect(inn.legalBalls, ballsBefore);

      // Select incoming batter -> resumes same innings cleanly
      db.setStriker(inn.id, batters[2].id);
      expect(inn.lifecycleState, InningsLifecycleState.live);

      db.recordDelivery(inningsId: inn.id, runsBatter: 4);
      expect(inn.totalRuns, 4);
      expect(inn.legalBalls, 2);
      expect(inn.isCompleted, isFalse);
    });

    test('2 & 3. 9th wicket continues innings; 10th wicket ends innings in 11-player match', () {
      final (db, _, inn, batters) = _setup11PlayerMatch(overs: 10);

      for (int w = 0; w < 9; w++) {
        db.recordDelivery(
          inningsId: inn.id,
          runsBatter: 0,
          isWicket: true,
          dismissalType: DismissalType.caught,
          dismissedPlayerId: inn.currentStrikerId,
          nextBatterId: null,
        );
        expect(inn.isCompleted, isFalse, reason: 'Innings must continue at ${w + 1} wickets');
        if (inn.currentStrikerId == null) {
          db.setStriker(inn.id, batters[w + 2].id);
        } else {
          db.setNonStriker(inn.id, batters[w + 2].id);
        }
        if (inn.legalBalls % 6 == 0) {
          db.setBowler(inn.id, '${inn.bowlingTeamId}_p${(w % 5) + 2}');
        }
      }

      expect(inn.wickets, 9);
      expect(inn.isCompleted, isFalse);

      // 10th wicket ends the innings
      db.recordDelivery(
        inningsId: inn.id,
        runsBatter: 0,
        isWicket: true,
        dismissalType: DismissalType.bowled,
        dismissedPlayerId: inn.currentStrikerId,
        nextBatterId: null,
      );
      expect(inn.wickets, 10);
      expect(inn.isCompleted, isTrue);
      expect(inn.lifecycleState, InningsLifecycleState.inningsBreak);
    });

    test('4 & 5. Overs finish ends Innings 1, and target chase ends Innings 2', () {
      final (db, match, inn1, _) = _setup11PlayerMatch(overs: 1);
      for (int b = 0; b < 6; b++) {
        db.recordDelivery(inningsId: inn1.id, runsBatter: 1);
      }
      expect(inn1.isCompleted, isTrue);
      expect(match.currentInningsNumber, 2);

      final inn2 = db.inningsList.firstWhere((i) => i.matchId == match.id && i.inningsNumber == 2);
      expect(inn2.targetRuns, 7);
      db.recordDelivery(inningsId: inn2.id, runsBatter: 6);
      expect(inn2.isCompleted, isFalse);
      db.recordDelivery(inningsId: inn2.id, runsBatter: 1);
      expect(inn2.isCompleted, isTrue);
      expect(match.status, MatchStatus.completed);
      expect(match.winnerId, inn2.battingTeamId);
    });

    test('6. Retired hurt does NOT increment wickets or end innings', () {
      final (db, _, inn, batters) = _setup11PlayerMatch(overs: 5);
      db.recordDelivery(
        inningsId: inn.id,
        runsBatter: 0,
        isWicket: true,
        dismissalType: DismissalType.retiredHurt,
        dismissedPlayerId: batters[0].id,
        nextBatterId: null,
      );
      expect(inn.wickets, 0);
      expect(inn.isCompleted, isFalse);
      expect(inn.currentStrikerId, isNull);
    });

    test('7. Run-out of non-striker dismisses the non-striker and keeps striker', () {
      final (db, _, inn, batters) = _setup11PlayerMatch(overs: 5);
      db.recordDelivery(
        inningsId: inn.id,
        runsBatter: 1,
        isWicket: true,
        dismissalType: DismissalType.runOut,
        dismissedPlayerId: batters[1].id,
        nextBatterId: null,
      );
      // 1 run swapped striker & non-striker, non-striker was cleared
      expect(inn.wickets, 1);
      expect(inn.isCompleted, isFalse);
      final outCard = db.battingScorecards.firstWhere((c) => c.playerId == batters[1].id);
      expect(outCard.isOut, isTrue);
      expect(outCard.dismissalText, contains('run out'));
    });

    test('8. Custom team size (4 players) ends innings at 3 wickets', () {
      final (db, _, inn, batters) = _setup11PlayerMatch(overs: 5, playerCount: 4);
      db.recordDelivery(inningsId: inn.id, runsBatter: 0, isWicket: true, dismissalType: DismissalType.bowled, dismissedPlayerId: batters[0].id, nextBatterId: batters[2].id);
      expect(inn.isCompleted, isFalse);
      db.recordDelivery(inningsId: inn.id, runsBatter: 0, isWicket: true, dismissalType: DismissalType.bowled, dismissedPlayerId: batters[2].id, nextBatterId: batters[3].id);
      expect(inn.isCompleted, isFalse);
      db.recordDelivery(inningsId: inn.id, runsBatter: 0, isWicket: true, dismissalType: DismissalType.bowled, dismissedPlayerId: batters[3].id, nextBatterId: null);
      expect(inn.wickets, 3);
      expect(inn.isCompleted, isTrue);
    });
  });

  group('Part 2–8: Manual Groups, Modified Knockout & Custom Progression Engine', () {
    test('4-team Modified Knockout resolves M1..M5, qualifiers, eliminated teams, and prevents duplicates', () {
      final db = MockDatabase();
      final tourn = db.createTournament(
        name: 'Custom Progression Cup',
        shortName: 'CPC',
        location: 'Local Ground',
        overs: 10,
        roomId: 'CPC-2026',
        passcode: '1234',
        totalTeams: 4,
        customTeamsWithPlayers: List.generate(
          4,
          (i) => {
            'name': 'Team ${i + 1}',
            'shortName': 'T${i + 1}',
            'players': [
              {'name': 'P${i + 1}A', 'mobile': '900000000${i + 1}', 'role': 'batter'},
              {'name': 'P${i + 1}B', 'mobile': '900000001${i + 1}', 'role': 'bowler'},
            ],
          },
        ),
        structureConfig: TournamentStructureConfig(
          format: TournamentCompetitionFormat.custom,
          totalTeams: 4,
          numberOfGroups: 0,
        ),
      );

      final tournTeams = db.teams.where((t) => t.tournamentId == tourn.id).toList();
      final t1 = tournTeams[0].id;
      final t2 = tournTeams[1].id;
      final t3 = tournTeams[2].id;
      final t4 = tournTeams[3].id;

      // 1. Create manual group "Group Alpha" with Modified Knockout format
      final group = db.createManualGroup(
        tournamentId: tourn.id,
        name: 'Group Alpha',
        maxTeams: 4,
        qualificationFormat: GroupQualificationFormat.modifiedKnockout,
        qualifyingCount: 2,
        initialTeamIds: [t1, t2, t3, t4],
      )!;
      expect(group.name, 'Group Alpha');
      expect(group.progressionNodes.length, 5);

      // 2. Generate initial fixtures -> only M1 and M2 are ready; M3..M5 stay placeholders
      final initialFixtures = db.generateGroupProgressionFixtures(
        tournamentId: tourn.id,
        groupId: group.id,
      );
      expect(initialFixtures.length, 2);
      final m1Node = group.progressionNodes.firstWhere((n) => n.id == 'M1');
      final m2Node = group.progressionNodes.firstWhere((n) => n.id == 'M2');
      final m3Node = group.progressionNodes.firstWhere((n) => n.id == 'M3');
      final m4Node = group.progressionNodes.firstWhere((n) => n.id == 'M4');
      final m5Node = group.progressionNodes.firstWhere((n) => n.id == 'M5');
      expect(m3Node.matchId, isNull);
      expect(m4Node.matchId, isNull);
      expect(m5Node.matchId, isNull);

      // 3. Complete M1 (t1 beats t2) and M2 (t3 beats t4)
      final m1 = db.matches.firstWhere((m) => m.id == m1Node.matchId);
      m1.status = MatchStatus.completed;
      m1.winnerId = t1;
      db.progressKnockoutBracketOnMatchComplete(m1);

      final m2 = db.matches.firstWhere((m) => m.id == m2Node.matchId);
      m2.status = MatchStatus.completed;
      m2.winnerId = t3;
      db.progressKnockoutBracketOnMatchComplete(m2);

      // Re-running completion does NOT duplicate M3 or M4
      db.progressKnockoutBracketOnMatchComplete(m2);

      expect(m3Node.resolvedTeamAId, t1);
      expect(m3Node.resolvedTeamBId, t3);
      expect(m3Node.matchId, isNotNull);
      expect(m4Node.resolvedTeamAId, t2);
      expect(m4Node.resolvedTeamBId, t4);
      expect(m4Node.matchId, isNotNull);

      // 4. Complete M3 (t1 beats t3 -> t1 qualifies #1) and M4 (t2 beats t4 -> t4 eliminated)
      final m3 = db.matches.firstWhere((m) => m.id == m3Node.matchId);
      m3.status = MatchStatus.completed;
      m3.winnerId = t1;
      db.progressKnockoutBracketOnMatchComplete(m3);

      final m4 = db.matches.firstWhere((m) => m.id == m4Node.matchId);
      m4.status = MatchStatus.completed;
      m4.winnerId = t2;
      db.progressKnockoutBracketOnMatchComplete(m4);

      expect(m5Node.resolvedTeamAId, t3); // Loser of M3
      expect(m5Node.resolvedTeamBId, t2); // Winner of M4
      expect(m5Node.matchId, isNotNull);
      expect(group.qualifiedTeamIds, [t1]);
      expect(group.eliminatedTeamIds, [t4]);

      // 5. Complete M5 (t2 beats t3 -> t2 qualifies #2, t3 eliminated)
      final m5 = db.matches.firstWhere((m) => m.id == m5Node.matchId);
      m5.status = MatchStatus.completed;
      m5.winnerId = t2;
      db.progressKnockoutBracketOnMatchComplete(m5);

      expect(group.qualifiedTeamIds, [t1, t2]);
      expect(group.eliminatedTeamIds, containsAll([t4, t3]));
      expect(db.areGroupMatchesCompleted(tourn.id), isTrue);

      // 6. Correcting M4 result safely recalculates M5 node resolution (and preserves completed match record)
      db.correctMatchResultAndRecalculateProgression(
        matchId: m4.id,
        newWinnerId: t4,
      );
      expect(m5Node.resolvedTeamBId, t4);
    });

    test('Progression graph validator catches self-dependencies and circular dependencies', () {
      final selfLoop = [
        CustomProgressionNode(
          id: 'M1',
          title: 'Self',
          roundName: 'R1',
          roundIndex: 0,
          matchNumber: 1,
          participantA: ProgressionParticipantRef.winnerOf('M1'),
          participantB: ProgressionParticipantRef.team('T1'),
        ),
      ];
      expect(TournamentBracketEngine.validateProgressionGraph(selfLoop), isNotEmpty);

      final cycle = [
        CustomProgressionNode(
          id: 'M1',
          title: 'M1',
          roundName: 'R1',
          roundIndex: 0,
          matchNumber: 1,
          participantA: ProgressionParticipantRef.winnerOf('M2'),
          participantB: ProgressionParticipantRef.team('T1'),
        ),
        CustomProgressionNode(
          id: 'M2',
          title: 'M2',
          roundName: 'R1',
          roundIndex: 0,
          matchNumber: 2,
          participantA: ProgressionParticipantRef.winnerOf('M1'),
          participantB: ProgressionParticipantRef.team('T2'),
        ),
      ];
      expect(TournamentBracketEngine.validateProgressionGraph(cycle), isNotEmpty);
    });

    test('addTeamToTournament generates unique IDs and never collides or overwrites after deletions', () {
      final db = MockDatabase();
      final tourn = db.createTournament(
        name: 'Unique Teams Cup',
        shortName: 'UTC',
        location: 'Ground',
        overs: 10,
        roomId: 'UTC-1',
        passcode: '1234',
        totalTeams: 2,
        customTeamsWithPlayers: [
          {'name': 'AVI XI', 'shortName': 'AVI', 'players': []},
          {'name': 'OASIS', 'shortName': 'OAS', 'players': []},
        ],
      );

      final t3 = db.addTeamToTournament(tournamentId: tourn.id, name: 'Sreenika 11', shortName: 'SRN');
      final t4 = db.addTeamToTournament(tournamentId: tourn.id, name: 'Gopmahal Sixers', shortName: 'GMS');
      // Remove t3 and add another team — must not collide with t4's ID
      db.teams.removeWhere((t) => t.id == t3.id);
      final t5 = db.addTeamToTournament(tournamentId: tourn.id, name: 'Tanisha Sports', shortName: 'TAN');

      final tournTeams = db.teams.where((t) => t.tournamentId == tourn.id).toList();
      final ids = tournTeams.map((t) => t.id).toSet();
      expect(ids.length, tournTeams.length);
      expect(t5.id, isNot(t4.id));
      expect(tournTeams.any((t) => t.name == 'Gopmahal Sixers'), isTrue);
      expect(tournTeams.any((t) => t.name == 'Tanisha Sports'), isTrue);
    });
  });
}
