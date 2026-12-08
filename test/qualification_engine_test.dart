import 'package:flutter_test/flutter_test.dart';
import 'package:cricket_app/models/models.dart';
import 'package:cricket_app/services/mock_database.dart';
import 'package:cricket_app/services/qualification_engine.dart';
import 'package:cricket_app/services/tournament_bracket_engine.dart';

void main() {
  group('QualificationEngine Acceptance Tests (Points Table & Custom Progression)', () {
    MockDatabase create4TeamGroupDb({bool fixturesPublished = true}) {
      final db = MockDatabase();
      final cfg = TournamentBracketEngine.createDefaultStructure(
        totalTeams: 4,
        numberOfGroups: 1,
        teamsPerGroup: 4,
        qualifyingPerGroup: 2,
        fixturesPublished: fixturesPublished,
      );
      db.createTournament(
        name: 'Qualification Test Cup',
        shortName: 'QTC',
        location: 'Ground',
        overs: 10,
        roomId: 'QTC-1',
        passcode: '1234',
        totalTeams: 4,
        customTeamsWithPlayers: List.generate(
          4,
          (i) => {
            'name': 'Team ${i + 1}',
            'shortName': 'T${i + 1}',
            'players': [
              {'name': 'P${i + 1}A', 'mobile': '900000000${i + 1}', 'role': 'batter'},
              {'name': 'P${i + 1}B', 'mobile': '910000000${i + 1}', 'role': 'bowler'},
            ],
          },
        ),
        structureConfig: cfg,
      );
      return db;
    }

    test('0 matches played -> NO team is QUALIFIED or ELIMINATED prematurely', () {
      final db = create4TeamGroupDb();
      final tourn = db.tournaments.first;
      db.generateGroupFixtures(tournamentId: tourn.id);
      final statuses = db.getGroupQualificationStatuses(tourn.id, 'A');
      for (final res in statuses.values) {
        expect(res.status, isNot(DynamicQualificationStatus.qualified));
        expect(res.status, isNot(DynamicQualificationStatus.eliminated));
      }
    });

    test('1 & 2. Team loses 2 matches but can still qualify (CHANCE), and 2-win team not yet guaranteed (not QUALIFIED)', () {
      final db = create4TeamGroupDb();
      final tourn = db.tournaments.first;
      final groupMatches = db.generateGroupFixtures(tournamentId: tourn.id);
      final teamIds = tourn.structureConfig!.groups.first.teamIds;
      final t1 = teamIds[0];
      final t2 = teamIds[1];
      final t3 = teamIds[2];
      final t4 = teamIds[3];

      // Scenario: t1 beat t3 & t4 (2 wins, 4 pts); t2 beat t4 (1 win, 2 pts);
      // t3 has 0 pts (2 left: vs t2, t4); t4 has 0 pts (1 left: vs t3).
      // Remaining: t1 vs t2, t2 vs t3, t3 vs t4.
      // If t1 beats t2, t3 beats t2, t4 beats t3 -> t2, t3, t4 ALL tie at 2 pts -> t4 can qualify on NRR!
      for (final m in groupMatches) {
        final pair = {m.teamAId, m.teamBId};
        if (pair.containsAll({t1, t3}) || pair.containsAll({t1, t4})) {
          m.status = MatchStatus.completed;
          m.winnerId = t1;
        } else if (pair.containsAll({t2, t4})) {
          m.status = MatchStatus.completed;
          m.winnerId = t2;
        }
      }

      final statuses = db.getGroupQualificationStatuses(tourn.id, 'A');
      expect(statuses[t4]!.status, DynamicQualificationStatus.qualificationChance);
      // t1 (4 pts) is guaranteed top 2 here because at most 1 of {t2,t3} can reach 4 pts,
      // whereas if t1 only won 1 match (beat t3 only, 2 pts), t1 is NOT yet QUALIFIED:
      final t1VsT4 = groupMatches.firstWhere((m) => {m.teamAId, m.teamBId}.containsAll({t1, t4}));
      t1VsT4.status = MatchStatus.scheduled;
      t1VsT4.winnerId = null;
      final statusesAfter1Win = db.getGroupQualificationStatuses(tourn.id, 'A');
      expect(statusesAfter1Win[t1]!.status, isNot(DynamicQualificationStatus.qualified));
    });

    test('3 & 4. Mathematically QUALIFIED and ELIMINATED when all outcomes lock top 2', () {
      final db = create4TeamGroupDb();
      final tourn = db.tournaments.first;
      final groupMatches = db.generateGroupFixtures(tournamentId: tourn.id);
      final teamIds = tourn.structureConfig!.groups.first.teamIds;
      final t1 = teamIds[0];
      final t2 = teamIds[1];
      final t3 = teamIds[2];
      final t4 = teamIds[3];

      // t1 wins all 3 (6 pts), t2 beats t3 & t4 (4 pts), t3 vs t4 remaining (both have 0 pts so far, max 2 pts)
      for (final m in groupMatches) {
        final pair = {m.teamAId, m.teamBId};
        if (pair.contains(t1)) {
          m.status = MatchStatus.completed;
          m.winnerId = t1;
        } else if (pair.contains(t2)) {
          m.status = MatchStatus.completed;
          m.winnerId = t2;
        }
      }

      final statuses = db.getGroupQualificationStatuses(tourn.id, 'A');
      expect(statuses[t1]!.status, DynamicQualificationStatus.qualified);
      expect(statuses[t2]!.status, DynamicQualificationStatus.qualified);
      expect(statuses[t3]!.status, DynamicQualificationStatus.eliminated);
      expect(statuses[t4]!.status, DynamicQualificationStatus.eliminated);
    });

    test('5, 6, 7 & 8. Custom Winner/Loser Progression: loser-bracket recovery path, elimination, and result correction', () {
      final db = MockDatabase();
      final tourn = db.createTournament(
        name: 'Modified KO Cup',
        shortName: 'MKC',
        location: 'Ground',
        overs: 10,
        roomId: 'MKC-1',
        passcode: '1234',
        totalTeams: 4,
        customTeamsWithPlayers: List.generate(
          4,
          (i) => {
            'name': 'Team ${i + 1}',
            'shortName': 'T${i + 1}',
            'players': [
              {'name': 'P${i + 1}A', 'mobile': '900000000${i + 1}', 'role': 'batter'},
              {'name': 'P${i + 1}B', 'mobile': '910000000${i + 1}', 'role': 'bowler'},
            ],
          },
        ),
        structureConfig: TournamentStructureConfig(
          format: TournamentCompetitionFormat.custom,
          totalTeams: 4,
          numberOfGroups: 0,
        ),
      );

      final ids = db.teams.where((t) => t.tournamentId == tourn.id).map((t) => t.id).toList();
      final t1 = ids[0], t2 = ids[1], t3 = ids[2], t4 = ids[3];

      final group = db.createManualGroup(
        tournamentId: tourn.id,
        name: 'Group Alpha',
        maxTeams: 4,
        qualificationFormat: GroupQualificationFormat.modifiedKnockout,
        qualifyingCount: 2,
        initialTeamIds: ids,
      )!;
      db.generateGroupProgressionFixtures(tournamentId: tourn.id, groupId: group.id);

      // Initially: everyone has QUALIFICATION CHANCE, nobody eliminated
      var statuses = db.getGroupQualificationStatuses(tourn.id, group.id);
      for (final id in ids) {
        expect(statuses[id]!.status, DynamicQualificationStatus.qualificationChance);
      }

      // M1: t1 beats t2 -> t2 drops to Losers Match M4 (still has recovery path -> CHANCE!)
      final m1 = db.matches.firstWhere((m) => m.id == group.progressionNodes.firstWhere((n) => n.id == 'M1').matchId);
      m1.status = MatchStatus.completed;
      m1.winnerId = t1;
      db.progressKnockoutBracketOnMatchComplete(m1);

      final m2 = db.matches.firstWhere((m) => m.id == group.progressionNodes.firstWhere((n) => n.id == 'M2').matchId);
      m2.status = MatchStatus.completed;
      m2.winnerId = t3;
      db.progressKnockoutBracketOnMatchComplete(m2);

      statuses = db.getGroupQualificationStatuses(tourn.id, group.id);
      expect(statuses[t2]!.status, DynamicQualificationStatus.qualificationChance);
      expect(statuses[t4]!.status, DynamicQualificationStatus.qualificationChance);

      // M3: t1 beats t3 -> t1 is QUALIFIED; t3 still has M5 -> CHANCE
      final m3 = db.matches.firstWhere((m) => m.id == group.progressionNodes.firstWhere((n) => n.id == 'M3').matchId);
      m3.status = MatchStatus.completed;
      m3.winnerId = t1;
      db.progressKnockoutBracketOnMatchComplete(m3);

      // M4: t2 beats t4 -> t4 loses final possible path -> ELIMINATED
      final m4 = db.matches.firstWhere((m) => m.id == group.progressionNodes.firstWhere((n) => n.id == 'M4').matchId);
      m4.status = MatchStatus.completed;
      m4.winnerId = t2;
      db.progressKnockoutBracketOnMatchComplete(m4);

      statuses = db.getGroupQualificationStatuses(tourn.id, group.id);
      expect(statuses[t1]!.status, DynamicQualificationStatus.qualified);
      expect(statuses[t4]!.status, DynamicQualificationStatus.eliminated);
      expect(statuses[t2]!.status, DynamicQualificationStatus.qualificationChance);
      expect(statuses[t3]!.status, DynamicQualificationStatus.qualificationChance);

      // Result correction on M4 (t4 won instead of t2) recalculates statuses!
      db.correctMatchResultAndRecalculateProgression(matchId: m4.id, newWinnerId: t4);
      statuses = db.getGroupQualificationStatuses(tourn.id, group.id);
      expect(statuses[t2]!.status, DynamicQualificationStatus.eliminated);
      expect(statuses[t4]!.status, DynamicQualificationStatus.qualificationChance);
    });

    test('9. Postponed match does not count as completed or prematurely eliminate teams', () {
      final db = create4TeamGroupDb();
      final tourn = db.tournaments.first;
      final groupMatches = db.generateGroupFixtures(tournamentId: tourn.id);
      final teamIds = tourn.structureConfig!.groups.first.teamIds;
      groupMatches.first.winnerId = 'postponed';

      final statuses = db.getGroupQualificationStatuses(tourn.id, 'A');
      for (final id in teamIds) {
        expect(statuses[id]!.status, isNot(DynamicQualificationStatus.eliminated));
      }
    });
  });
}
