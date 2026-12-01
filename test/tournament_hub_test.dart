import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cricket_app/models/models.dart';
import 'package:cricket_app/services/mock_database.dart';

void main() {
  group('Tournament Engine & Clean Slate User Flow Tests', () {
    test('MockDatabase starts with clean slate by default (0 demo tournaments)', () {
      final cleanDb = MockDatabase(); // default loadDemoSeed: false
      expect(cleanDb.isDemoDataLoaded, isFalse);
      expect(cleanDb.tournaments, isEmpty);
      expect(cleanDb.matches, isEmpty);
      expect(cleanDb.teams, isEmpty);
      expect(cleanDb.players, isEmpty);
      expect(cleanDb.auctions, isEmpty);
      expect(cleanDb.tournament.id, equals('empty_tourn'));
    });

    test('User organizes tournament and can skip player entry during creation', () {
      final db = MockDatabase();

      // Create tournament with 2 teams, but player entry skipped
      final created = db.createTournament(
        name: 'Salt Lake Cup 2026',
        shortName: 'SLC 2026',
        location: 'Salt Lake Stadium, Kolkata',
        overs: 20,
        roomId: 'TOURN-SLC-2026',
        passcode: '1234',
        totalTeams: 2,
        customTeamsWithPlayers: [
          {
            'name': 'Salt Lake Strikers',
            'shortName': 'SLS',
            'color': const Color(0xFF009270),
            'players': <Map<String, String>>[], // Skipped player entry!
          },
          {
            'name': 'Newtown Navigators',
            'shortName': 'NTN',
            'color': const Color(0xFF0284C7),
            'players': <Map<String, String>>[], // Skipped player entry!
          },
        ],
      );

      expect(created.name, equals('Salt Lake Cup 2026'));
      expect(db.tournaments.length, equals(1));
      expect(db.teams.length, equals(2));
      expect(db.matches.length, equals(1)); // Inaugural match created

      final match = db.matches.first;
      expect(match.teamAId, equals(db.teams[0].id));
      expect(match.teamBId, equals(db.teams[1].id));

      // Because player entry was skipped, scoring must be blocked!
      expect(db.areTeamsReadyForScoring(match.teamAId, match.teamBId), isFalse);
    });

    test('Before start scoring, both teams must fill all players names with mobile numbers', () {
      final db = MockDatabase();

      final created = db.createTournament(
        name: 'Champions Cup 2026',
        shortName: 'CC 2026',
        location: 'Eden Gardens',
        overs: 20,
        roomId: 'TOURN-CC-2026',
        passcode: '1234',
        totalTeams: 2,
      );
      expect(created.name, equals('Champions Cup 2026'));

      final match = db.matches.first;
      final teamAId = match.teamAId;
      final teamBId = match.teamBId;

      // 1. When players are missing: blocked
      expect(db.areTeamsReadyForScoring(teamAId, teamBId), isFalse);

      // 2. When players have name but MISSING mobile number: still blocked!
      db.saveTeamSquadWithMobileNumbers(
        teamId: teamAId,
        playerEntries: [
          {'name': 'Rahul Das', 'mobile': '', 'role': 'batter'}, // Missing mobile!
          {'name': 'Suman Biswas', 'mobile': '9876543210', 'role': 'bowler'},
        ],
      );
      db.saveTeamSquadWithMobileNumbers(
        teamId: teamBId,
        playerEntries: [
          {'name': 'Manoj Tiwary', 'mobile': '9876543211', 'role': 'batter'},
          {'name': 'Akash Deep', 'mobile': '9876543212', 'role': 'bowler'},
        ],
      );
      expect(db.areTeamsReadyForScoring(teamAId, teamBId), isFalse);

      // 3. When both teams fill all player names with mobile numbers: scoring UNLOCKED!
      db.saveTeamSquadWithMobileNumbers(
        teamId: teamAId,
        playerEntries: [
          {'name': 'Rahul Das', 'mobile': '9876543209', 'role': 'batter'},
          {'name': 'Suman Biswas', 'mobile': '9876543210', 'role': 'bowler'},
        ],
      );
      expect(db.areTeamsReadyForScoring(teamAId, teamBId), isTrue);

      // Player objects retain mobile number
      final savedA = db.getTeamPlayers(teamAId);
      expect(savedA.length, equals(2));
      expect(savedA.first.mobileNumber, equals('9876543209'));
    });
  });

  group('Tournament Engine & Leaderboard Tests', () {
    late MockDatabase db;

    setUp(() {
      db = MockDatabase(loadDemoSeed: true);
    });

    test('Orange Cap / Top Batters aggregates runs and sorts descending', () {
      final batters = db.getTournamentTopBatters('tourn_bpl_2026');
      expect(batters, isNotEmpty);

      // Verify sorting descending by runs
      for (int i = 0; i < batters.length - 1; i++) {
        expect(batters[i].runs >= batters[i + 1].runs, isTrue);
      }

      final leader = batters.first;
      expect(leader.runs, greaterThan(0));
      expect(leader.strikeRate, greaterThan(0));
    });

    test('Purple Cap / Top Bowlers aggregates wickets and sorts descending', () {
      final bowlers = db.getTournamentTopBowlers('tourn_bpl_2026');
      expect(bowlers, isNotEmpty);

      for (int i = 0; i < bowlers.length - 1; i++) {
        expect(bowlers[i].wickets >= bowlers[i + 1].wickets, isTrue);
      }

      final leader = bowlers.first;
      expect(leader.wickets, greaterThan(0));
    });

    test('Top Fielders aggregates catches and dismissals accurately', () {
      final fielders = db.getTournamentTopFielders('tourn_bpl_2026');
      expect(fielders, isNotEmpty);

      final topFielder = fielders.first;
      expect(topFielder.totalDismissals, greaterThan(0));
      expect(topFielder.catches, greaterThan(0));
    });

    test('Boundary Tracker tracks fours and sixes', () {
      final boundaries = db.getTournamentBoundaryLeaders('tourn_bpl_2026');
      expect(boundaries, isNotEmpty);

      for (final b in boundaries) {
        expect(b.totalBoundaries, equals(b.fours + b.sixes));
        expect(b.boundaryRuns, equals((b.fours * 4) + (b.sixes * 6)));
      }
    });

    test('Tournament MVP ranks players by fantasy performance points', () {
      final mvps = db.getTournamentMVPList('tourn_bpl_2026');
      expect(mvps, isNotEmpty);

      for (int i = 0; i < mvps.length - 1; i++) {
        expect(mvps[i].points >= mvps[i + 1].points, isTrue);
      }
    });

    test('ICC Points Table calculates matches, points and NRR', () {
      final standings = db.getTournamentStandings('tourn_bpl_2026');
      expect(standings, isNotEmpty);

      for (int i = 0; i < standings.length - 1; i++) {
        expect(standings[i].points >= standings[i + 1].points, isTrue);
      }
    });

    test('Ball-by-ball scoring updates Orange Cap leaderboard in real-time', () {
      // Score a SIX for striker on match_1
      db.recordDelivery(
        inningsId: 'inn_1',
        runsBatter: 6,
        extrasRuns: 0,
        extrasType: ExtrasType.none,
      );

      final updatedBatters = db.getTournamentTopBatters('tourn_bpl_2026');
      final updatedStriker = updatedBatters.firstWhere((b) => b.playerId == 'pl_1');

      expect(updatedStriker.runs, greaterThanOrEqualTo(51));
      expect(updatedStriker.sixes, greaterThanOrEqualTo(2));
    });

    test('Tournament format (overs, venue, name) and teams are fully editable', () {
      final db = MockDatabase();

      final createdTourn = db.createTournament(
        name: 'Initial Cup',
        shortName: 'IC',
        location: 'Ground A',
        overs: 20,
        roomId: 'TOURN-IC',
        totalTeams: 2,
        passcode: '9999',
        createAuction: false,
        customTeamsWithPlayers: [
          {'name': 'Team 1', 'shortName': 'T1', 'color': const Color(0xFF009270), 'players': <Map<String, String>>[]},
          {'name': 'Team 2', 'shortName': 'T2', 'color': const Color(0xFF2563EB), 'players': <Map<String, String>>[]},
        ],
      );

      // Verify initial setup
      expect(createdTourn.overs, equals(20));
      expect(createdTourn.name, equals('Initial Cup'));

      // 1. Edit Tournament Format to 12 overs and new ground
      db.updateTournament(
        tournamentId: createdTourn.id,
        name: 'Premier Box Cup 2026',
        shortName: 'PBC',
        location: 'Indoor Turf Arena',
        overs: 12,
        passcode: '1111',
      );

      final updatedTourn = db.tournaments.firstWhere((t) => t.id == createdTourn.id);
      expect(updatedTourn.name, equals('Premier Box Cup 2026'));
      expect(updatedTourn.shortName, equals('PBC'));
      expect(updatedTourn.location, equals('Indoor Turf Arena'));
      expect(updatedTourn.overs, equals(12));
      expect(updatedTourn.passcode, equals('1111'));

      // 2. Edit Team Details
      final tournTeams = db.teams.where((t) => t.tournamentId == createdTourn.id).toList();
      final teamToEdit = tournTeams.first;

      db.updateTeam(
        teamId: teamToEdit.id,
        name: 'Super Kings XI',
        shortName: 'SKXI',
        primaryColor: const Color(0xFFD97706),
      );

      final editedTeam = db.getTeam(teamToEdit.id);
      expect(editedTeam?.name, equals('Super Kings XI'));
      expect(editedTeam?.shortName, equals('SKXI'));
      expect(editedTeam?.primaryColor, equals(const Color(0xFFD97706)));

      // 3. Add and manage squad players with mobile numbers
      final p1 = db.addPlayerToTeam(
        teamId: teamToEdit.id,
        fullName: 'Rahul Sharma',
        mobileNumber: '9876543210',
        role: PlayerRole.batsman,
      );

      expect(p1.fullName, equals('Rahul Sharma'));
      expect(p1.mobileNumber, equals('9876543210'));
      expect(p1.teamId, equals(teamToEdit.id));

      // Update player details
      db.updatePlayer(
        playerId: p1.id,
        fullName: 'Rahul S. Sharma',
        mobileNumber: '9876500000',
        role: PlayerRole.allRounder,
      );

      final updatedPlayer = db.getPlayer(p1.id);
      expect(updatedPlayer?.fullName, equals('Rahul S. Sharma'));
      expect(updatedPlayer?.mobileNumber, equals('9876500000'));
      expect(updatedPlayer?.role, equals(PlayerRole.allRounder));

      // 4. Delete team
      final teamCountBefore = db.teams.where((t) => t.tournamentId == createdTourn.id).length;
      db.deleteTeam(teamToEdit.id);
      final teamCountAfter = db.teams.where((t) => t.tournamentId == createdTourn.id).length;
      expect(teamCountAfter, equals(teamCountBefore - 1));
      expect(db.getTeam(teamToEdit.id), isNull);
    });

    test('Custom auction creation with team owner mobile numbers differentiates teams and allows mobile entry', () {
      final db = MockDatabase();

      // 1. Organize auction with custom teams and owner mobile numbers
      final customTeams = [
        {'name': 'Kolkata Tigers', 'shortName': 'KT', 'mobile': '9876543201'},
        {'name': 'Mumbai Blasters', 'shortName': 'MB', 'mobile': '9876543202'},
        {'name': 'Chennai Superstars', 'shortName': 'CS', 'mobile': '9876543203'},
        {'name': 'Delhi Dynamos', 'shortName': 'DD', 'mobile': '9876543204'},
      ];

      final createdAuction = db.createAuction(
        title: 'Bengal Community Premier Draft 2026',
        maxPursePerTeam: 15000000,
        minBidIncrement: 50000,
        requiredTeamsCount: 4,
        adminPasscode: 'host888',
        customTeamsWithDetails: customTeams,
      );

      expect(createdAuction.title, equals('Bengal Community Premier Draft 2026'));
      expect(createdAuction.maxPursePerTeam, equals(15000000));
      expect(createdAuction.minBidIncrement, equals(50000));
      expect(createdAuction.requiredTeamsCount, equals(4));

      // Verify teams created with owner mobile numbers
      final teams = db.teams.where((t) => t.tournamentId == createdAuction.tournamentId).toList();
      expect(teams.length, equals(4));
      expect(teams[0].name, equals('Kolkata Tigers'));
      expect(teams[0].ownerMobileNumber, equals('9876543201'));
      expect(teams[1].name, equals('Mumbai Blasters'));
      expect(teams[1].ownerMobileNumber, equals('9876543202'));

      // 2. Team owner enters using auction ID and registered mobile number
      final loginSuccess = db.enterAuctionAsTeamOwner(
        auctionId: createdAuction.id,
        mobileNumber: '9876543201',
      );

      expect(loginSuccess, isTrue);
      expect(db.isAuctionUnlocked, isTrue);
      expect(db.authenticatedTeamId, equals(teams[0].id));
      expect(db.currentAuthenticatedTeam?.name, equals('Kolkata Tigers'));
      expect(db.currentAuthenticatedTeam?.ownerMobileNumber, equals('9876543201'));

      // 3. Invalid mobile fails authentication
      db.exitAuctionRoom();
      expect(db.isAuctionUnlocked, isFalse);

      final failedLogin = db.enterAuctionAsTeamOwner(
        auctionId: createdAuction.id,
        mobileNumber: '9999999999',
      );
      expect(failedLogin, isFalse);
      expect(db.isAuctionUnlocked, isFalse);

      // 4. Host can edit auction setup
      db.updateAuction(
        auctionId: createdAuction.id,
        title: 'Bengal Super Mega Auction 2026',
        maxPursePerTeam: 20000000,
        minBidIncrement: 100000,
        adminPasscode: 'host999',
      );

      final updatedAuc = db.auctions.firstWhere((a) => a.id == createdAuction.id);
      expect(updatedAuc.title, equals('Bengal Super Mega Auction 2026'));
      expect(updatedAuc.maxPursePerTeam, equals(20000000));
      expect(updatedAuc.minBidIncrement, equals(100000));
      expect(updatedAuc.adminPasscode, equals('host999'));

      // 5. Host can add player to pool with mobile number and base price
      final newPlayer = db.addPlayerToAuction(
        auctionId: createdAuction.id,
        fullName: 'Sourav Ganguly',
        mobileNumber: '9830012345',
        role: PlayerRole.batsman,
        basePrice: 100000,
      );

      expect(newPlayer.fullName, equals('Sourav Ganguly'));
      expect(newPlayer.mobileNumber, equals('9830012345'));
      expect(newPlayer.basePrice, equals(100000));

      final lot = db.auctionLots.where((l) => l.auctionId == createdAuction.id && l.playerId == newPlayer.id).firstOrNull;
      expect(lot, isNotNull);
      expect(lot?.basePrice, equals(100000));
      expect(lot?.status, isIn([LotStatus.pending, LotStatus.bidding]));
    });

    test('Full player names are preserved without truncation in MockDatabase', () {
      final db = MockDatabase();
      db.saveTeamSquadWithMobileNumbers(
        teamId: 'team_test_1',
        playerEntries: [
          {'name': 'T2 Rahul Das', 'mobile': '9830110001', 'role': 'batter'},
          {'name': 'GS Suman Biswas', 'mobile': '9830110002', 'role': 'bowler'},
        ],
      );

      final p1 = db.players.firstWhere((p) => p.mobileNumber == '9830110001');
      final p2 = db.players.firstWhere((p) => p.mobileNumber == '9830110002');

      // Verify full names are NOT truncated to "T2" and "GS"
      expect(p1.fullName, equals('T2 Rahul Das'));
      expect(p1.displayName, equals('T2 Rahul Das'));
      expect(p2.fullName, equals('GS Suman Biswas'));
      expect(p2.displayName, equals('GS Suman Biswas'));
    });

    test('Opening Crease selection sets striker, non-striker, bowler and allows pre-match updates', () {
      final db = MockDatabase();
      final tourn = db.createTournament(
        name: 'Crease Test Cup',
        shortName: 'CTC',
        location: 'Eden Gardens',
        overs: 20,
        roomId: 'CTC-ROOM',
        passcode: '1234',
        totalTeams: 2,
        customTeamsWithPlayers: [
          {
            'name': 'Kolkata Tigers',
            'shortName': 'KT',
            'color': const Color(0xFF009270),
            'players': [
              {'name': 'Rahul Das', 'mobile': '9830100001', 'role': 'batter'},
              {'name': 'Amiya Sen', 'mobile': '9830100002', 'role': 'batter'},
              {'name': 'Debayan Paul', 'mobile': '9830100003', 'role': 'allrounder'},
            ],
          },
          {
            'name': 'Howrah Hawks',
            'shortName': 'HH',
            'color': const Color(0xFF0284C7),
            'players': [
              {'name': 'Suman Biswas', 'mobile': '9830200001', 'role': 'bowler'},
              {'name': 'Pankaj Roy', 'mobile': '9830200002', 'role': 'bowler'},
            ],
          },
        ],
      );

      final match = db.matches.firstWhere((m) => m.tournamentId == tourn.id);
      final teamAPlayers = db.getTeamPlayers(match.teamAId);
      final teamBPlayers = db.getTeamPlayers(match.teamBId);

      // 1. Start match with toss and chosen opening crease
      db.startMatchWithToss(
        matchId: match.id,
        tossWonBy: match.teamAId,
        tossDecision: 'bat',
        strikerId: teamAPlayers[0].id, // Rahul Das
        nonStrikerId: teamAPlayers[1].id, // Amiya Sen
        bowlerId: teamBPlayers[0].id, // Suman Biswas
      );

      final inn = db.inningsList.firstWhere((i) => i.matchId == match.id && i.inningsNumber == 1);
      expect(inn.currentStrikerId, equals(teamAPlayers[0].id));
      expect(inn.currentNonStrikerId, equals(teamAPlayers[1].id));
      expect(inn.currentBowlerId, equals(teamBPlayers[0].id));
      expect(inn.legalBalls, equals(0));

      // 2. Scorer changes striker before ball 0.1 is bowled
      db.setStriker(inn.id, teamAPlayers[2].id); // Debayan Paul takes strike
      expect(inn.currentStrikerId, equals(teamAPlayers[2].id));

      // 3. Scorer adjusts entire crease lineup
      db.setOpeningCrease(
        inningsId: inn.id,
        strikerId: teamAPlayers[1].id, // Amiya Sen
        nonStrikerId: teamAPlayers[0].id, // Rahul Das
        bowlerId: teamBPlayers[1].id, // Pankaj Roy
      );
      expect(inn.currentStrikerId, equals(teamAPlayers[1].id));
      expect(inn.currentNonStrikerId, equals(teamAPlayers[0].id));
      expect(inn.currentBowlerId, equals(teamBPlayers[1].id));
    });

    test('Innings 2 Scoring: allows starting chase early, auto-initializes crease, and scores deliveries smoothly without crashing', () {
      final db = MockDatabase();

      final tourn = db.createTournament(
        name: 'Chase Trophy 2026',
        shortName: 'CT 2026',
        location: 'Eden Gardens',
        overs: 5,
        roomId: 'ROOM-CHASE-01',
        passcode: '1234',
        totalTeams: 2,
        customTeamsWithPlayers: [
          {
            'name': 'Gopmahal Sizers',
            'shortName': 'GS',
            'players': [
              {'name': 'GS Striker One', 'mobile': '9800000001', 'role': 'batter'},
              {'name': 'GS Striker Two', 'mobile': '9800000002', 'role': 'batter'},
              {'name': 'GS Bowler Ace', 'mobile': '9800000003', 'role': 'bowler'},
            ],
          },
          {
            'name': 'Howrah Chasers',
            'shortName': 'HC',
            'players': [
              {'name': 'HC Chase Striker', 'mobile': '9811111111', 'role': 'batter'},
              {'name': 'HC Chase NonStriker', 'mobile': '9811111112', 'role': 'batter'},
              {'name': 'HC Bowler Ace', 'mobile': '9811111113', 'role': 'bowler'},
            ],
          },
        ],
      );

      final match = db.matches.firstWhere((m) => m.tournamentId == tourn.id);
      final teamAPlayers = db.getTeamPlayers(match.teamAId);
      final teamBPlayers = db.getTeamPlayers(match.teamBId);

      // 1. Start match with toss: Team A bats first
      db.startMatchWithToss(
        matchId: match.id,
        tossWonBy: match.teamAId,
        tossDecision: 'bat',
        strikerId: teamAPlayers[0].id,
        nonStrikerId: teamAPlayers[1].id,
        bowlerId: teamBPlayers[2].id,
      );

      final inn1 = db.inningsList.firstWhere((i) => i.matchId == match.id && i.inningsNumber == 1);

      // Score some runs in Innings 1: 4, 6, 1
      db.recordDelivery(inningsId: inn1.id, runsBatter: 4);
      db.recordDelivery(inningsId: inn1.id, runsBatter: 6);
      db.recordDelivery(inningsId: inn1.id, runsBatter: 1);

      expect(inn1.totalRuns, equals(11));
      expect(inn1.wickets, equals(0));

      // 2. User ends Innings 1 early or starts Innings 2 chase
      final inn2 = db.startInnings2(matchId: match.id);

      expect(inn1.isCompleted, isTrue);
      expect(inn2.inningsNumber, equals(2));
      expect(inn2.targetRuns, equals(12)); // 11 + 1 = 12
      expect(inn2.battingTeamId, equals(match.teamBId));
      expect(inn2.bowlingTeamId, equals(match.teamAId));
      expect(inn2.currentStrikerId, isNotEmpty);
      expect(inn2.currentNonStrikerId, isNotEmpty);
      expect(inn2.currentBowlerId, isNotEmpty);
      expect(match.currentInningsNumber, equals(2));
      expect(match.status, equals(MatchStatus.live));

      // 3. User scores deliveries in Innings 2 - MUST NOT CRASH with "Bad state: No element"
      db.recordDelivery(inningsId: inn2.id, runsBatter: 4);
      expect(inn2.totalRuns, equals(4));
      expect(inn2.legalBalls, equals(1));

      // Score a wide in Innings 2
      db.recordDelivery(inningsId: inn2.id, runsBatter: 0, extrasRuns: 1, extrasType: ExtrasType.wide);
      expect(inn2.totalRuns, equals(5));
      expect(inn2.totalExtras, equals(1));

      // Hit a six: 5 + 6 = 11 runs
      db.recordDelivery(inningsId: inn2.id, runsBatter: 6);
      expect(inn2.totalRuns, equals(11));

      // Take a single: 11 + 1 = 12 runs (Target reached! 12 >= 12)
      db.recordDelivery(inningsId: inn2.id, runsBatter: 1);
      expect(inn2.totalRuns, equals(12));
      expect(inn2.isCompleted, isTrue);
      expect(match.status, equals(MatchStatus.completed));
      expect(match.winnerId, equals(match.teamBId)); // Howrah Chasers won!
      expect(match.winMargin, contains('wickets'));
    });

    test('Upcoming tournament details, team/player photos, and OTP team invitation join flow', () {
      final db = MockDatabase(loadDemoSeed: false);
      final tourn = db.createTournament(
        name: 'Winter Trophy 2026',
        shortName: 'WT26',
        location: 'Salt Lake Ground',
        overs: 10,
        roomId: 'WT2026',
        passcode: '4321',
        status: 'upcoming',
        startDate: '2026-12-10',
        endDate: '2026-12-20',
        description: 'Knockout & League format',
        logoUrl: 'data:image/png;base64,iVBORw0KGgo=',
        customTeamsWithPlayers: [
          {
            'name': 'Salt Lake XI',
            'shortName': 'SL',
            'logoUrl': 'data:image/png;base64,AAAA',
            'players': [
              {'name': 'Captain A', 'mobile': '9876500001', 'role': 'batter', 'photoUrl': 'data:image/png;base64,BBBB'},
            ],
          },
          {
            'name': 'New Town XI',
            'shortName': 'NT',
            'players': [],
          },
        ],
      );

      expect(tourn.status, equals('upcoming'));
      expect(tourn.description, equals('Knockout & League format'));
      expect(tourn.logoUrl, isNotEmpty);

      final team1 = db.teams.firstWhere((t) => t.tournamentId == tourn.id && t.shortName == 'SL');
      expect(team1.logoUrl, equals('data:image/png;base64,AAAA'));
      final captain = db.players.firstWhere((p) => p.teamId == team1.id);
      expect(captain.photoUrl, equals('data:image/png;base64,BBBB'));

      // Send invitation to a player mobile number
      final invite = db.sendTeamInvitation(
        tournamentId: tourn.id,
        teamId: team1.id,
        invitedMobile: '9876543219',
        invitedPlayerName: 'Invited Star',
        role: PlayerRole.allRounder,
      );
      expect(invite.status, equals(TeamInviteStatus.pending));
      expect(invite.inviteCode, startsWith('INV-'));

      // Generate OTP and verify rejection on wrong OTP
      final otp = db.sendMobileOtp('9876543219');
      expect(
        db.acceptTeamInvitationWithOtp(
          invitationId: invite.id,
          mobileNumber: '9876543219',
          otp: '000000',
        ),
        isFalse,
      );

      // Verify acceptance on valid OTP adds verified player to squad
      final accepted = db.acceptTeamInvitationWithOtp(
        invitationId: invite.id,
        mobileNumber: '9876543219',
        otp: otp,
        photoUrl: 'data:image/png;base64,CCCC',
      );
      expect(accepted, isTrue);
      expect(invite.status, equals(TeamInviteStatus.accepted));
      final joinedPlayer = db.players.firstWhere((p) => p.mobileNumber == '9876543219');
      expect(joinedPlayer.teamId, equals(team1.id));
      expect(joinedPlayer.isMobileVerified, isTrue);
      expect(joinedPlayer.photoUrl, equals('data:image/png;base64,CCCC'));
      expect(team1.squadCount, equals(2));
    });

    test('Impact Player swap replaces a Playing XI player within total squad after match starts', () {
      final db = MockDatabase(loadDemoSeed: false);
      final p1 = db.registerPermanentPlayer(fullName: 'Opener 1', mobileNumber: '9800001001');
      final p2 = db.registerPermanentPlayer(fullName: 'Opener 2', mobileNumber: '9800001002');
      final p3 = db.registerPermanentPlayer(fullName: 'Impact Sub', mobileNumber: '9800001003');
      final b1 = db.registerPermanentPlayer(fullName: 'Bowler 1', mobileNumber: '9800001004', role: PlayerRole.bowler);

      final match = db.createDirectMatch(
        matchName: 'Impact Rule Match',
        teamAName: 'Team A',
        teamBName: 'Team B',
        overs: 5,
        venue: 'Eden Gardens',
        playingXIA: [p1.id, p2.id],
        playingXIB: [b1.id],
        strikerId: p1.id,
        nonStrikerId: p2.id,
        bowlerId: b1.id,
      );
      p3.teamId = match.teamAId;

      final ok = db.swapImpactPlayer(
        matchId: match.id,
        teamId: match.teamAId,
        outPlayerId: p2.id,
        inPlayerId: p3.id,
      );
      expect(ok, isTrue);
      expect(match.playingXIA.contains(p2.id), isFalse);
      expect(match.playingXIA.contains(p3.id), isTrue);

      final inn1 = db.inningsList.firstWhere((i) => i.matchId == match.id);
      expect(inn1.currentNonStrikerId, equals(p3.id));
    });
  });
}
