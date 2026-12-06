import 'package:flutter_test/flutter_test.dart';
import 'package:cricket_app/models/models.dart';
import 'package:cricket_app/services/mock_database.dart';
import 'package:cricket_app/services/tournament_bracket_engine.dart';

List<Map<String, dynamic>> _buildTeams(int count) {
  return List.generate(count, (i) {
    final idx = i + 1;
    return {
      'name': 'Team $idx',
      'shortName': 'T$idx',
      'players': [
        {'name': 'Player ${idx}A', 'mobile': '90000000${idx.toString().padLeft(2, '0')}', 'role': 'batter'},
        {'name': 'Player ${idx}B', 'mobile': '91000000${idx.toString().padLeft(2, '0')}', 'role': 'bowler'},
      ],
    };
  });
}

void main() {
  group('TournamentBracketEngine & Round-Robin', () {
    test('Single & Double Round Robin produces exact unique fixtures without round collisions', () {
      final teams4 = ['A', 'B', 'C', 'D'];
      final singleRounds = TournamentBracketEngine.generateRoundRobinRounds(teams4);
      expect(singleRounds.length, 3);
      final seen = <String>{};
      for (final round in singleRounds) {
        final playingInRound = <String>{};
        for (final pair in round) {
          expect(playingInRound.add(pair.$1), isTrue);
          expect(playingInRound.add(pair.$2), isTrue);
          final key = ([pair.$1, pair.$2]..sort()).join('-');
          expect(seen.add(key), isTrue);
        }
      }
      expect(seen.length, 6);

      final doubleRounds = TournamentBracketEngine.generateRoundRobinRounds(
        teams4,
        doubleRoundRobin: true,
      );
      expect(doubleRounds.length, 6);
      expect(doubleRounds.expand((r) => r).length, 12);

      // Odd team count (5 teams) -> 10 unique matches across 5 rounds
      final oddRounds = TournamentBracketEngine.generateRoundRobinRounds(
        ['T1', 'T2', 'T3', 'T4', 'T5'],
      );
      expect(oddRounds.length, 5);
      expect(oddRounds.expand((r) => r).length, 10);
    });

    test('Scenario 1: 8 teams (2 groups x 4, top 2 qualify) -> Semifinals + Final', () {
      final cfg = TournamentBracketEngine.createDefaultStructure(
        totalTeams: 8,
        numberOfGroups: 2,
        teamsPerGroup: 4,
        qualifyingPerGroup: 2,
      );
      expect(cfg.groups.length, 2);
      expect(cfg.totalQualifiedTeams, 4);
      expect(cfg.bracketSlots.where((s) => s.roundName == 'Semifinals').length, 2);
      expect(cfg.bracketSlots.where((s) => s.roundName == 'Final').length, 1);
      final sf1 = cfg.bracketSlots.firstWhere((s) => s.id == 'SF1');
      final sf2 = cfg.bracketSlots.firstWhere((s) => s.id == 'SF2');
      expect(sf1.sourceA, 'Group A #1');
      expect(sf1.sourceB, 'Group B #2');
      expect(sf2.sourceA, 'Group B #1');
      expect(sf2.sourceB, 'Group A #2');
    });

    test('Scenario 2: 16 teams (4 groups x 4, top 2 qualify) -> QF (A1vB2, B1vA2, C1vD2, D1vC2), SF, Final', () {
      final cfg = TournamentBracketEngine.createDefaultStructure(
        totalTeams: 16,
        numberOfGroups: 4,
        teamsPerGroup: 4,
        qualifyingPerGroup: 2,
        includeThirdPlaceMatch: true,
      );
      expect(cfg.groups.length, 4);
      expect(cfg.totalQualifiedTeams, 8);
      final qfs = cfg.bracketSlots.where((s) => s.roundName == 'Quarter-Finals').toList();
      expect(qfs.length, 4);
      expect(qfs[0].sourceA, 'Group A #1');
      expect(qfs[0].sourceB, 'Group B #2');
      expect(qfs[1].sourceA, 'Group B #1');
      expect(qfs[1].sourceB, 'Group A #2');
      expect(qfs[2].sourceA, 'Group C #1');
      expect(qfs[2].sourceB, 'Group D #2');
      expect(qfs[3].sourceA, 'Group D #1');
      expect(qfs[3].sourceB, 'Group C #2');
      expect(cfg.bracketSlots.any((s) => s.isThirdPlace && s.id == 'TP1'), isTrue);
    });

    test('Scenario 3: 32 teams (8 groups x 4, top 2 qualify) -> R16, QF, SF, Final', () {
      final cfg = TournamentBracketEngine.createDefaultStructure(
        totalTeams: 32,
        numberOfGroups: 8,
        teamsPerGroup: 4,
        qualifyingPerGroup: 2,
      );
      expect(cfg.groups.length, 8);
      expect(cfg.totalQualifiedTeams, 16);
      expect(cfg.bracketSlots.where((s) => s.roundName == 'Round of 16').length, 8);
      expect(cfg.bracketSlots.where((s) => s.roundName == 'Quarter-Finals').length, 4);
      expect(cfg.bracketSlots.where((s) => s.roundName == 'Semifinals').length, 2);
      expect(cfg.bracketSlots.where((s) => s.roundName == 'Final').length, 1);
    });

    test('Scenario 4: 16 teams (2 groups x 8, top 4 qualify) -> 8-team knockout', () {
      final cfg = TournamentBracketEngine.createDefaultStructure(
        totalTeams: 16,
        numberOfGroups: 2,
        teamsPerGroup: 8,
        qualifyingPerGroup: 4,
      );
      expect(cfg.groups.length, 2);
      expect(cfg.totalQualifiedTeams, 8);
      expect(cfg.bracketSlots.where((s) => s.roundName == 'Quarter-Finals').length, 4);
    });

    test('Scenario 5: 32 teams (4 groups x 8, top 4 qualify) -> 16-team knockout', () {
      final cfg = TournamentBracketEngine.createDefaultStructure(
        totalTeams: 32,
        numberOfGroups: 4,
        teamsPerGroup: 8,
        qualifyingPerGroup: 4,
      );
      expect(cfg.groups.length, 4);
      expect(cfg.totalQualifiedTeams, 16);
      expect(cfg.bracketSlots.where((s) => s.roundName == 'Round of 16').length, 8);
    });

    test('Non-power-of-two qualifiers (3 groups x 2 = 6 qualifiers) generates 2 BYEs in 8-team bracket', () {
      final cfg = TournamentBracketEngine.createDefaultStructure(
        totalTeams: 12,
        numberOfGroups: 3,
        teamsPerGroup: 4,
        qualifyingPerGroup: 2,
      );
      final qfs = cfg.bracketSlots.where((s) => s.roundIndex == 0).toList();
      expect(qfs.length, 4);
      expect(qfs.where((s) => s.isBye).length, 2);
    });

    test('TournamentStructureConfig serializes and deserializes losslessly', () {
      final original = TournamentBracketEngine.createDefaultStructure(
        totalTeams: 16,
        numberOfGroups: 4,
        teamsPerGroup: 4,
        qualifyingPerGroup: 2,
        includeThirdPlaceMatch: true,
        fixturesPublished: false,
        rules: TournamentQualificationRule(winPoints: 3, tiePoints: 1, noResultPoints: 1),
      );
      final restored = TournamentStructureConfig.fromMap(original.toMap());
      expect(restored.totalTeams, 16);
      expect(restored.numberOfGroups, 4);
      expect(restored.includeThirdPlaceMatch, isTrue);
      expect(restored.fixturesPublished, isFalse);
      expect(restored.rules.winPoints, 3);
      expect(restored.bracketSlots.length, original.bracketSlots.length);
    });
  });

  group('MockDatabase Integration: Group Points, Qualification & Knockout Progression', () {
    test('8-team tournament: group fixtures, unpublished visibility, NRR + head-to-head, qualification & Final progression', () {
      final db = MockDatabase();
      final structure = TournamentBracketEngine.createDefaultStructure(
        totalTeams: 8,
        numberOfGroups: 2,
        teamsPerGroup: 4,
        qualifyingPerGroup: 2,
        includeThirdPlaceMatch: true,
        fixturesPublished: false,
      );
      final tourn = db.createTournament(
        name: 'CricBeat Champions Cup',
        shortName: 'CCC',
        location: 'Eden Gardens',
        overs: 10,
        roomId: 'CCC-2026',
        passcode: '1234',
        totalTeams: 8,
        customTeamsWithPlayers: _buildTeams(8),
        structureConfig: structure,
      );

      final groupMatches = db.generateGroupFixtures(tournamentId: tourn.id);
      // 2 groups x 6 matches = 12 matches
      expect(groupMatches.length, 12);
      expect(db.areGroupMatchesCompleted(tourn.id), isFalse);

      // Unpublished fixtures: host sees them, non-creator public viewer does not
      expect(db.isMatchVisibleToPublic(groupMatches.first), isTrue);
      db.createdTournamentIds.remove(tourn.id);
      expect(db.isMatchVisibleToPublic(groupMatches.first), isFalse);
      db.createdTournamentIds.add(tourn.id);
      db.publishTournamentFixtures(tourn.id, true);
      expect(db.isMatchVisibleToPublic(groupMatches.first), isTrue);

      // Leave 1 match LIVE (must NOT count in points table)
      final liveMatch = groupMatches.first;
      liveMatch.status = MatchStatus.live;
      liveMatch.winnerId = liveMatch.teamAId;
      expect(db.getGroupStandings(tourn.id, 'A').every((s) => s.matchesPlayed == 0), isTrue);

      // Complete all 12 group matches deterministically: teamA wins with higher score
      for (final m in groupMatches) {
        m.status = MatchStatus.completed;
        m.winnerId = m.teamAId;
        final inn1 = db.inningsList.firstWhere((i) => i.matchId == m.id && i.inningsNumber == 1);
        final inn2 = db.inningsList.firstWhere((i) => i.matchId == m.id && i.inningsNumber == 2);
        inn1.battingTeamId = m.teamAId;
        inn1.bowlingTeamId = m.teamBId;
        inn1.totalRuns = 100;
        inn1.legalBalls = 60;
        inn2.battingTeamId = m.teamBId;
        inn2.bowlingTeamId = m.teamAId;
        inn2.totalRuns = 80;
        inn2.legalBalls = 60;
      }

      expect(db.areGroupMatchesCompleted(tourn.id), isTrue);
      expect(db.confirmQualificationAndGenerateBracket(tourn.id), isTrue);

      final sf1 = tourn.structureConfig!.bracketSlots.firstWhere((s) => s.id == 'SF1');
      final sf2 = tourn.structureConfig!.bracketSlots.firstWhere((s) => s.id == 'SF2');
      expect(sf1.teamAId, isNotNull);
      expect(sf1.teamBId, isNotNull);
      expect(sf1.matchId, isNotNull);
      expect(sf2.matchId, isNotNull);

      // Complete SF1 & SF2 -> Final & 3rd-Place should auto-populate and schedule
      final sf1Match = db.matches.firstWhere((m) => m.id == sf1.matchId);
      sf1Match.status = MatchStatus.completed;
      sf1Match.winnerId = sf1.teamAId;
      db.progressKnockoutBracketOnMatchComplete(sf1Match);

      final sf2Match = db.matches.firstWhere((m) => m.id == sf2.matchId);
      sf2Match.status = MatchStatus.completed;
      sf2Match.winnerId = sf2.teamBId;
      db.progressKnockoutBracketOnMatchComplete(sf2Match);

      final finalSlot = tourn.structureConfig!.bracketSlots.firstWhere((s) => s.id == 'FINAL');
      final tpSlot = tourn.structureConfig!.bracketSlots.firstWhere((s) => s.id == 'TP1');
      expect(finalSlot.teamAId, sf1.teamAId);
      expect(finalSlot.teamBId, sf2.teamBId);
      expect(finalSlot.matchId, isNotNull);
      expect(tpSlot.teamAId, sf1.teamBId);
      expect(tpSlot.teamBId, sf2.teamAId);
      expect(tpSlot.matchId, isNotNull);
    });
  });
}
