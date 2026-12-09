import 'package:flutter_test/flutter_test.dart';
import 'package:cricket_app/models/models.dart';
import 'package:cricket_app/services/mock_database.dart';
import 'package:cricket_app/services/qualification_engine.dart';

List<Map<String, dynamic>> _buildTeams(int count) {
  return List.generate(count, (i) {
    final idx = i + 1;
    return {
      'name': 'Team $idx',
      'shortName': 'T$idx',
      'players': [
        {
          'name': 'Player ${idx}A',
          'mobile': '90000000${idx.toString().padLeft(2, '0')}',
          'role': 'batter'
        },
        {
          'name': 'Player ${idx}B',
          'mobile': '91000000${idx.toString().padLeft(2, '0')}',
          'role': 'bowler'
        },
      ],
    };
  });
}

void main() {
  group('Manual Tournament Structure & Road to Final Builder', () {
    test('Custom tournament starts with 0 groups, 0 fixtures, 0 Road to Final slots', () {
      final db = MockDatabase();
      final structure = TournamentStructureConfig(
        format: TournamentCompetitionFormat.custom,
        totalTeams: 4,
        numberOfGroups: 0,
        groups: [],
        bracketSlots: [],
        bracketPublished: false,
      );
      final tourn = db.createTournament(
        name: 'Manual Cup',
        shortName: 'MC',
        location: 'Kolkata',
        overs: 10,
        roomId: 'MC-2026',
        passcode: '1234',
        totalTeams: 4,
        customTeamsWithPlayers: _buildTeams(4),
        structureConfig: structure,
      );

      expect(tourn.structureConfig!.groups, isEmpty);
      expect(tourn.structureConfig!.bracketSlots, isEmpty);
      expect(tourn.structureConfig!.bracketPublished, isFalse);
      expect(
        db.matches.where((m) => m.tournamentId == tourn.id).toList(),
        isEmpty,
      );
    });

    test('Manual group creation and manual fixture scheduling sets groupId', () {
      final db = MockDatabase();
      final tourn = db.createTournament(
        name: 'Manual League',
        shortName: 'ML',
        location: 'Ground',
        overs: 10,
        roomId: 'ML-2026',
        passcode: '1234',
        totalTeams: 4,
        customTeamsWithPlayers: _buildTeams(4),
        structureConfig: TournamentStructureConfig(
          format: TournamentCompetitionFormat.custom,
          totalTeams: 4,
          numberOfGroups: 0,
        ),
      );

      final teams = db.teams.where((t) => t.tournamentId == tourn.id).toList();
      final grp = db.createManualGroup(
        tournamentId: tourn.id,
        name: 'Group Alpha',
        maxTeams: 4,
      );
      expect(grp, isNotNull);

      db.assignTeamToGroup(
        tournamentId: tourn.id,
        teamId: teams[0].id,
        groupId: grp!.id,
      );
      db.assignTeamToGroup(
        tournamentId: tourn.id,
        teamId: teams[1].id,
        groupId: grp.id,
      );

      final match = db.scheduleMatchForTournament(
        tournamentId: tourn.id,
        teamAId: teams[0].id,
        teamBId: teams[1].id,
        venue: 'Ground 1',
        dateTime: DateTime(2026, 12, 10, 10, 0),
        overs: 10,
        stage: 'Group Alpha Match 1',
        groupId: grp.id,
      );

      expect(match.groupId, grp.id);
      expect(
        db.matches.where((m) => m.tournamentId == tourn.id && m.groupId == grp.id).length,
        1,
      );
    });

    test('Manual Road to Final Format A (SF1, SF2, Final) resolves Winner references automatically', () {
      final db = MockDatabase();
      final tourn = db.createTournament(
        name: 'Format A Cup',
        shortName: 'FAC',
        location: 'Eden',
        overs: 10,
        roomId: 'FAC-2026',
        passcode: '1234',
        totalTeams: 4,
        customTeamsWithPlayers: _buildTeams(4),
        structureConfig: TournamentStructureConfig(
          format: TournamentCompetitionFormat.custom,
          totalTeams: 4,
          numberOfGroups: 0,
        ),
      );
      final teams = db.teams.where((t) => t.tournamentId == tourn.id).toList();

      db.addManualBracketRound(tourn.id, 'Semifinals');
      db.addManualBracketRound(tourn.id, 'Final');

      final sf1 = db.addManualBracketMatch(
        tournamentId: tourn.id,
        roundIndex: 0,
        roundName: 'Semifinals',
        slotId: 'SF1',
        teamAId: teams[0].id,
        teamBId: teams[1].id,
        loserEliminated: true,
      )!;
      final sf2 = db.addManualBracketMatch(
        tournamentId: tourn.id,
        roundIndex: 0,
        roundName: 'Semifinals',
        slotId: 'SF2',
        teamAId: teams[2].id,
        teamBId: teams[3].id,
        loserEliminated: true,
      )!;
      final fin = db.addManualBracketMatch(
        tournamentId: tourn.id,
        roundIndex: 1,
        roundName: 'Final',
        slotId: 'FINAL',
        sourceA: 'Winner of SF1',
        sourceB: 'Winner of SF2',
        isFinal: true,
      )!;

      expect(db.validateRoadToFinalBracket(tourn.id), isEmpty);
      expect(fin.teamAId, isNull);
      expect(fin.teamBId, isNull);
      expect(sf1.matchId, isNotNull);
      expect(sf2.matchId, isNotNull);

      // Complete SF1 (team 0 wins)
      final m1 = db.matches.firstWhere((m) => m.id == sf1.matchId);
      m1.status = MatchStatus.completed;
      m1.winnerId = teams[0].id;
      db.progressKnockoutBracketOnMatchComplete(m1);

      expect(fin.teamAId, teams[0].id);
      expect(fin.teamBId, isNull);
      expect(sf1.loserId, teams[1].id);

      // Complete SF2 (team 2 wins)
      final m2 = db.matches.firstWhere((m) => m.id == sf2.matchId);
      m2.status = MatchStatus.completed;
      m2.winnerId = teams[2].id;
      db.progressKnockoutBracketOnMatchComplete(m2);

      expect(fin.teamAId, teams[0].id);
      expect(fin.teamBId, teams[2].id);
      expect(fin.matchId, isNotNull);
    });

    test('Manual Road to Final Format B (M1, M2, M3 Loser of M1 vs Winner of M2, Final) resolves Winner & Loser', () {
      final db = MockDatabase();
      final tourn = db.createTournament(
        name: 'Format B Cup',
        shortName: 'FBC',
        location: 'Eden',
        overs: 10,
        roomId: 'FBC-2026',
        passcode: '1234',
        totalTeams: 4,
        customTeamsWithPlayers: _buildTeams(4),
        structureConfig: TournamentStructureConfig(
          format: TournamentCompetitionFormat.custom,
          totalTeams: 4,
          numberOfGroups: 0,
        ),
      );
      final teams = db.teams.where((t) => t.tournamentId == tourn.id).toList();

      db.addManualBracketRound(tourn.id, 'Playoffs');
      db.addManualBracketRound(tourn.id, 'Eliminator 2');
      db.addManualBracketRound(tourn.id, 'Grand Final');

      final m1Slot = db.addManualBracketMatch(
        tournamentId: tourn.id,
        roundIndex: 0,
        roundName: 'Playoffs',
        slotId: 'M1',
        teamAId: teams[0].id,
        teamBId: teams[1].id,
        winnerQualifiesToFinal: true,
        loserEliminated: false,
      )!;
      final m2Slot = db.addManualBracketMatch(
        tournamentId: tourn.id,
        roundIndex: 0,
        roundName: 'Playoffs',
        slotId: 'M2',
        teamAId: teams[2].id,
        teamBId: teams[3].id,
        loserEliminated: true,
      )!;
      final m3Slot = db.addManualBracketMatch(
        tournamentId: tourn.id,
        roundIndex: 1,
        roundName: 'Eliminator 2',
        slotId: 'M3',
        sourceA: 'Loser of M1',
        sourceB: 'Winner of M2',
        loserEliminated: true,
      )!;
      final finSlot = db.addManualBracketMatch(
        tournamentId: tourn.id,
        roundIndex: 2,
        roundName: 'Grand Final',
        slotId: 'FINAL',
        sourceA: 'Winner of M1',
        sourceB: 'Winner of M3',
        isFinal: true,
      )!;

      expect(db.validateRoadToFinalBracket(tourn.id), isEmpty);

      // Complete M1: Team 0 wins, Team 1 loses
      final m1 = db.matches.firstWhere((m) => m.id == m1Slot.matchId);
      m1.status = MatchStatus.completed;
      m1.winnerId = teams[0].id;
      db.progressKnockoutBracketOnMatchComplete(m1);

      expect(finSlot.teamAId, teams[0].id);
      expect(m3Slot.teamAId, teams[1].id);

      // Complete M2: Team 2 wins, Team 3 eliminated
      final m2 = db.matches.firstWhere((m) => m.id == m2Slot.matchId);
      m2.status = MatchStatus.completed;
      m2.winnerId = teams[2].id;
      db.progressKnockoutBracketOnMatchComplete(m2);

      expect(m3Slot.teamBId, teams[2].id);
      expect(m3Slot.matchId, isNotNull);

      // Complete M3: Team 1 wins -> enters Grand Final vs Team 0
      final m3 = db.matches.firstWhere((m) => m.id == m3Slot.matchId);
      m3.status = MatchStatus.completed;
      m3.winnerId = teams[1].id;
      db.progressKnockoutBracketOnMatchComplete(m3);

      expect(finSlot.teamAId, teams[0].id);
      expect(finSlot.teamBId, teams[1].id);
      expect(finSlot.matchId, isNotNull);
    });

    test('Validation catches circular dependencies, self-dependencies, and duplicate teams', () {
      final db = MockDatabase();
      final tourn = db.createTournament(
        name: 'Validation Cup',
        shortName: 'VC',
        location: 'Eden',
        overs: 10,
        roomId: 'VC-2026',
        passcode: '1234',
        totalTeams: 2,
        customTeamsWithPlayers: _buildTeams(2),
        structureConfig: TournamentStructureConfig(
          format: TournamentCompetitionFormat.custom,
          totalTeams: 2,
          numberOfGroups: 0,
        ),
      );
      final teams = db.teams.where((t) => t.tournamentId == tourn.id).toList();

      db.addManualBracketMatch(
        tournamentId: tourn.id,
        roundIndex: 0,
        roundName: 'Round 1',
        slotId: 'A',
        sourceA: 'Winner of B',
        teamBId: teams[0].id,
      );
      db.addManualBracketMatch(
        tournamentId: tourn.id,
        roundIndex: 0,
        roundName: 'Round 1',
        slotId: 'B',
        sourceA: 'Winner of A',
        teamBId: teams[1].id,
      );
      db.addManualBracketMatch(
        tournamentId: tourn.id,
        roundIndex: 1,
        roundName: 'Self & Dup',
        slotId: 'C',
        sourceA: 'Winner of C',
        teamAId: teams[0].id,
        teamBId: teams[0].id,
      );

      final errors = db.validateRoadToFinalBracket(tourn.id);
      expect(errors.any((e) => e.toLowerCase().contains('circular')), isTrue);
      expect(errors.any((e) => e.toLowerCase().contains('itself')), isTrue);
      expect(errors.any((e) => e.toLowerCase().contains('same team')), isTrue);
      expect(db.publishRoadToFinalBracket(tourn.id, true), isFalse);
    });

    test('Manual group fixture with winnerQualifiesForKnockout marks winner QUALIFIED and resolves Group #1/#2 placeholders', () {
      final db = MockDatabase();
      final tourn = db.createTournament(
        name: 'Qualifier Fixture Cup',
        shortName: 'QFC',
        location: 'Eden',
        overs: 10,
        roomId: 'QFC-2026',
        passcode: '1234',
        totalTeams: 4,
        customTeamsWithPlayers: _buildTeams(4),
        structureConfig: TournamentStructureConfig(
          format: TournamentCompetitionFormat.custom,
          totalTeams: 4,
          numberOfGroups: 0,
        ),
      );
      final teams = db.teams.where((t) => t.tournamentId == tourn.id).toList();
      final gA = db.createManualGroup(tournamentId: tourn.id, name: 'Group A', maxTeams: 2)!;
      final gB = db.createManualGroup(tournamentId: tourn.id, name: 'Group B', maxTeams: 2)!;
      db.assignTeamToGroup(tournamentId: tourn.id, teamId: teams[0].id, groupId: gA.id);
      db.assignTeamToGroup(tournamentId: tourn.id, teamId: teams[1].id, groupId: gA.id);
      db.assignTeamToGroup(tournamentId: tourn.id, teamId: teams[2].id, groupId: gB.id);
      db.assignTeamToGroup(tournamentId: tourn.id, teamId: teams[3].id, groupId: gB.id);

      final mA = db.scheduleMatchForTournament(
        tournamentId: tourn.id,
        teamAId: teams[0].id,
        teamBId: teams[1].id,
        venue: 'Ground',
        dateTime: DateTime(2026, 12, 10),
        overs: 10,
        stage: 'Group A Decider',
        groupId: gA.id,
        winnerQualifiesForKnockout: true,
        loserEliminatedInGroup: true,
      );
      final mB = db.scheduleMatchForTournament(
        tournamentId: tourn.id,
        teamAId: teams[2].id,
        teamBId: teams[3].id,
        venue: 'Ground',
        dateTime: DateTime(2026, 12, 10),
        overs: 10,
        stage: 'Group B Decider',
        groupId: gB.id,
      );

      db.addManualBracketRound(tourn.id, 'Semifinals');
      final sf1 = db.addManualBracketMatch(
        tournamentId: tourn.id,
        roundIndex: 0,
        roundName: 'Semifinals',
        slotId: 'SF1',
        sourceA: 'Group A #1',
        sourceB: 'Group B #2',
      )!;

      // Complete mA (Team 0 wins) and mB (Team 2 wins -> Team 3 is Group B #2)
      mA.status = MatchStatus.completed;
      mA.winnerId = teams[0].id;
      db.progressKnockoutBracketOnMatchComplete(mA);

      final statusesA = db.getGroupQualificationStatuses(tourn.id, gA.id);
      expect(statusesA[teams[0].id]?.status.name, 'qualified');
      expect(statusesA[teams[1].id]?.status.name, 'eliminated');

      mB.status = MatchStatus.completed;
      mB.winnerId = teams[2].id;
      db.progressKnockoutBracketOnMatchComplete(mB);

      expect(sf1.teamAId, teams[0].id);
      expect(sf1.teamBId, teams[3].id);
      expect(sf1.matchId, isNotNull);
    });

    test('Group match Winner/Loser references validate and resolve into Road to Final slots', () {
      final db = MockDatabase();
      final tourn = db.createTournament(
        name: 'Group Match Ref Cup',
        shortName: 'GMR',
        location: 'Eden',
        overs: 10,
        roomId: 'GMR-2026',
        passcode: '1234',
        totalTeams: 4,
        customTeamsWithPlayers: _buildTeams(4),
        structureConfig: TournamentStructureConfig(
          format: TournamentCompetitionFormat.custom,
          totalTeams: 4,
          numberOfGroups: 0,
        ),
      );
      final teams = db.teams.where((t) => t.tournamentId == tourn.id).toList();
      final gA = db.createManualGroup(tournamentId: tourn.id, name: 'Group A', maxTeams: 2)!;
      final gB = db.createManualGroup(tournamentId: tourn.id, name: 'Group B', maxTeams: 2)!;

      final mA = db.scheduleMatchForTournament(
        tournamentId: tourn.id,
        teamAId: teams[0].id,
        teamBId: teams[1].id,
        venue: 'Ground',
        dateTime: DateTime(2026, 12, 10),
        overs: 10,
        stage: 'Group A Match 1',
        groupId: gA.id,
      );
      final mB = db.scheduleMatchForTournament(
        tournamentId: tourn.id,
        teamAId: teams[2].id,
        teamBId: teams[3].id,
        venue: 'Ground',
        dateTime: DateTime(2026, 12, 10),
        overs: 10,
        stage: 'Group B Match 1',
        groupId: gB.id,
      );

      db.addManualBracketRound(tourn.id, 'Semifinal');
      final sf = db.addManualBracketMatch(
        tournamentId: tourn.id,
        roundIndex: 0,
        roundName: 'Semifinal',
        slotId: 'SF1',
        sourceA: 'Winner of Group A Match 1',
        sourceB: 'Loser of Group B Match 1',
      )!;

      expect(db.validateRoadToFinalBracket(tourn.id), isEmpty);

      mA.status = MatchStatus.completed;
      mA.winnerId = teams[0].id;
      db.progressKnockoutBracketOnMatchComplete(mA);

      mB.status = MatchStatus.completed;
      mB.winnerId = teams[2].id;
      db.progressKnockoutBracketOnMatchComplete(mB);

      expect(sf.teamAId, teams[0].id);
      expect(sf.teamBId, teams[3].id);
      expect(sf.matchId, isNotNull);
    });

    test('Manual group fixtures M3 (Winner M1 vs Winner M2) and M4 (Loser M1 vs Loser M2) auto-resolve on completion', () {
      final db = MockDatabase();
      final tourn = db.createTournament(
        name: 'Group Progression Fixture Cup',
        shortName: 'GPF',
        location: 'Eden',
        overs: 10,
        roomId: 'GPF-2026',
        passcode: '1234',
        totalTeams: 4,
        customTeamsWithPlayers: _buildTeams(4),
        structureConfig: TournamentStructureConfig(
          format: TournamentCompetitionFormat.custom,
          totalTeams: 4,
          numberOfGroups: 0,
        ),
      );
      final teams = db.teams.where((t) => t.tournamentId == tourn.id).toList();
      final g1 = db.createManualGroup(tournamentId: tourn.id, name: 'Group 1', maxTeams: 4)!;

      final m1 = db.scheduleMatchForTournament(
        tournamentId: tourn.id,
        teamAId: teams[0].id,
        teamBId: teams[1].id,
        venue: 'Ground',
        dateTime: DateTime(2026, 12, 10),
        overs: 10,
        stage: 'Group 1 Match 1',
        groupId: g1.id,
      );
      final m2 = db.scheduleMatchForTournament(
        tournamentId: tourn.id,
        teamAId: teams[2].id,
        teamBId: teams[3].id,
        venue: 'Ground',
        dateTime: DateTime(2026, 12, 10),
        overs: 10,
        stage: 'Group 1 Match 2',
        groupId: g1.id,
      );
      final m3 = db.scheduleMatchForTournament(
        tournamentId: tourn.id,
        teamAId: '',
        teamBId: '',
        venue: 'Ground',
        dateTime: DateTime(2026, 12, 10),
        overs: 10,
        stage: 'Group 1 Match 3',
        groupId: g1.id,
        sourceA: 'Winner of ${m1.id}',
        sourceB: 'Winner of ${m2.id}',
      );
      final m4 = db.scheduleMatchForTournament(
        tournamentId: tourn.id,
        teamAId: '',
        teamBId: '',
        venue: 'Ground',
        dateTime: DateTime(2026, 12, 10),
        overs: 10,
        stage: 'Group 1 Match 4',
        groupId: g1.id,
        sourceA: 'Loser of ${m1.id}',
        sourceB: 'Loser of ${m2.id}',
      );

      expect(m3.teamAId, isEmpty);
      expect(m3.teamBId, isEmpty);

      m1.status = MatchStatus.completed;
      m1.winnerId = teams[0].id;
      db.progressKnockoutBracketOnMatchComplete(m1);

      m2.status = MatchStatus.completed;
      m2.winnerId = teams[2].id;
      db.progressKnockoutBracketOnMatchComplete(m2);

      final updatedM3 = db.matches.firstWhere((m) => m.id == m3.id);
      final updatedM4 = db.matches.firstWhere((m) => m.id == m4.id);
      expect(updatedM3.teamAId, teams[0].id);
      expect(updatedM3.teamBId, teams[2].id);
      expect(updatedM4.teamAId, teams[1].id);
      expect(updatedM4.teamBId, teams[3].id);
    });

    test('Points table qualification waits for unresolved dependent group fixtures (M3, M4) before finalizing', () {
      final db = MockDatabase();
      final tourn = db.createTournament(
        name: 'Points Table Dependent Cup',
        shortName: 'PTD',
        location: 'Eden',
        overs: 10,
        roomId: 'PTD-2026',
        passcode: '1234',
        totalTeams: 4,
        customTeamsWithPlayers: _buildTeams(4),
        structureConfig: TournamentStructureConfig(
          format: TournamentCompetitionFormat.custom,
          totalTeams: 4,
          numberOfGroups: 0,
        ),
      );
      final teams = db.teams.where((t) => t.tournamentId == tourn.id).toList();
      final g1 = db.createManualGroup(
        tournamentId: tourn.id,
        name: 'Group 1',
        maxTeams: 4,
        qualifyingCount: 2,
      )!;
      for (final t in teams) {
        db.assignTeamToGroup(tournamentId: tourn.id, teamId: t.id, groupId: g1.id);
      }

      final m1 = db.scheduleMatchForTournament(
        tournamentId: tourn.id,
        teamAId: teams[0].id,
        teamBId: teams[1].id,
        venue: 'Ground',
        dateTime: DateTime(2026, 12, 10),
        overs: 10,
        stage: 'Group 1 Match 1',
        groupId: g1.id,
      );
      final m2 = db.scheduleMatchForTournament(
        tournamentId: tourn.id,
        teamAId: teams[2].id,
        teamBId: teams[3].id,
        venue: 'Ground',
        dateTime: DateTime(2026, 12, 10),
        overs: 10,
        stage: 'Group 1 Match 2',
        groupId: g1.id,
      );
      final m3 = db.scheduleMatchForTournament(
        tournamentId: tourn.id,
        teamAId: '',
        teamBId: '',
        venue: 'Ground',
        dateTime: DateTime(2026, 12, 10),
        overs: 10,
        stage: 'Group 1 Match 3',
        groupId: g1.id,
        sourceA: 'Winner of ${m1.id}',
        sourceB: 'Loser of ${m2.id}',
      );
      final m4 = db.scheduleMatchForTournament(
        tournamentId: tourn.id,
        teamAId: '',
        teamBId: '',
        venue: 'Ground',
        dateTime: DateTime(2026, 12, 10),
        overs: 10,
        stage: 'Group 1 Match 4',
        groupId: g1.id,
        sourceA: 'Loser of ${m1.id}',
        sourceB: 'Winner of ${m2.id}',
      );

      // Complete only M1 -> M3 & M4 are still unresolved -> nobody prematurely qualified/eliminated
      m1.status = MatchStatus.completed;
      m1.winnerId = teams[0].id;
      db.progressKnockoutBracketOnMatchComplete(m1);

      final midStatuses = db.getGroupQualificationStatuses(tourn.id, g1.id);
      expect(
        midStatuses.values.every((r) => r.status == DynamicQualificationStatus.qualificationChance),
        isTrue,
      );

      // Complete M2 -> M3 & M4 resolve and remain pending -> still in contention/chance
      m2.status = MatchStatus.completed;
      m2.winnerId = teams[2].id;
      db.progressKnockoutBracketOnMatchComplete(m2);

      // Complete M3 (Team 0 wins -> 4 pts) & M4 (Team 2 wins -> 4 pts) -> Top 2 qualify via points table!
      final rm3 = db.matches.firstWhere((m) => m.id == m3.id);
      rm3.status = MatchStatus.completed;
      rm3.winnerId = teams[0].id;
      db.progressKnockoutBracketOnMatchComplete(rm3);

      final rm4 = db.matches.firstWhere((m) => m.id == m4.id);
      rm4.status = MatchStatus.completed;
      rm4.winnerId = teams[2].id;
      db.progressKnockoutBracketOnMatchComplete(rm4);

      final finalStatuses = db.getGroupQualificationStatuses(tourn.id, g1.id);
      expect(finalStatuses[teams[0].id]?.status, DynamicQualificationStatus.qualified);
      expect(finalStatuses[teams[2].id]?.status, DynamicQualificationStatus.qualified);
      expect(finalStatuses[teams[1].id]?.status, DynamicQualificationStatus.eliminated);
      expect(finalStatuses[teams[3].id]?.status, DynamicQualificationStatus.eliminated);
    });

    test('Web Admin Portal methods delete matches, tournaments (with teams & matches), and auctions', () {
      final db = MockDatabase();
      final tourn = db.createTournament(
        name: 'Admin Delete Cup',
        shortName: 'ADC',
        location: 'Eden',
        overs: 10,
        roomId: 'ADC-2026',
        passcode: '1234',
        totalTeams: 2,
        customTeamsWithPlayers: _buildTeams(2),
        structureConfig: TournamentStructureConfig(
          format: TournamentCompetitionFormat.custom,
          totalTeams: 2,
          numberOfGroups: 0,
        ),
      );
      final teams = db.teams.where((t) => t.tournamentId == tourn.id).toList();
      final m = db.scheduleMatchForTournament(
        tournamentId: tourn.id,
        teamAId: teams[0].id,
        teamBId: teams[1].id,
        venue: 'Ground',
        dateTime: DateTime(2026, 12, 10),
        overs: 10,
      );

      expect(db.adminDeleteMatch(m.id), isTrue);
      expect(db.matches.any((x) => x.id == m.id), isFalse);
      expect(db.deletedMatchIds.contains(m.id), isTrue);

      final m2 = db.scheduleMatchForTournament(
        tournamentId: tourn.id,
        teamAId: teams[0].id,
        teamBId: teams[1].id,
        venue: 'Ground',
        dateTime: DateTime(2026, 12, 10),
        overs: 10,
      );
      expect(db.adminDeleteTournament(tourn.id), isTrue);
      expect(db.tournaments.any((t) => t.id == tourn.id), isFalse);
      expect(db.teams.any((tm) => tm.tournamentId == tourn.id), isFalse);
      expect(db.matches.any((x) => x.id == m2.id), isFalse);
    });
  });
}
