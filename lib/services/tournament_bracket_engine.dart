import '../models/models.dart';

/// Pure, deterministic tournament group, round-robin fixture, and knockout
/// bracket generation engine.
class TournamentBracketEngine {
  /// Returns the smallest power of two >= [n] (minimum 2).
  static int nextPowerOfTwo(int n) {
    if (n <= 2) return 2;
    int p = 1;
    while (p < n) {
      p *= 2;
    }
    return p;
  }

  /// Generates round-robin rounds using the Circle Method.
  /// - Zero duplicate pairings (for single round robin).
  /// - No team plays more than once in any single round.
  /// - Handles odd team counts by inserting a BYE slot that is skipped.
  static List<List<(String, String)>> generateRoundRobinRounds(
    List<String> teamIds, {
    bool doubleRoundRobin = false,
  }) {
    if (teamIds.length < 2) return [];
    final list = List<String>.from(teamIds);
    const byeToken = '__CRICBEAT_BYE__';
    if (list.length.isOdd) {
      list.add(byeToken);
    }
    final n = list.length;
    final half = n ~/ 2;
    final rounds = <List<(String, String)>>[];

    final rotating = List<String>.from(list.sublist(1));
    final fixed = list[0];

    for (int r = 0; r < n - 1; r++) {
      final roundMatches = <(String, String)>[];
      final currentOrder = [fixed, ...rotating];
      for (int i = 0; i < half; i++) {
        final tA = currentOrder[i];
        final tB = currentOrder[n - 1 - i];
        if (tA != byeToken && tB != byeToken) {
          roundMatches.add((tA, tB));
        }
      }
      if (roundMatches.isNotEmpty) {
        rounds.add(roundMatches);
      }
      // Rotate clockwise: last element moves to front of rotating list.
      final last = rotating.removeLast();
      rotating.insert(0, last);
    }

    if (doubleRoundRobin) {
      final returnRounds = rounds
          .map(
            (r) => r.map((pair) => (pair.$2, pair.$1)).toList(),
          )
          .toList();
      rounds.addAll(returnRounds);
    }

    return rounds;
  }

  /// Builds [numberOfGroups] group definitions (`Group A`, `Group B`, ...) and
  /// optionally distributes [teamIds] round-robin across them.
  static List<TournamentGroupConfig> buildDefaultGroups({
    required int numberOfGroups,
    required int teamsPerGroup,
    List<String> teamIds = const [],
  }) {
    final count = numberOfGroups < 1 ? 1 : numberOfGroups;
    final groups = List.generate(count, (i) {
      final id = _groupLetter(i);
      return TournamentGroupConfig(
        id: id,
        name: 'Group $id',
        maxTeams: teamsPerGroup,
      );
    });

    if (teamIds.isNotEmpty) {
      for (int i = 0; i < teamIds.length; i++) {
        groups[i % count].teamIds.add(teamIds[i]);
      }
    }
    return groups;
  }

  static String _groupLetter(int index) {
    if (index < 26) {
      return String.fromCharCode(65 + index); // A..Z
    }
    return 'G${index + 1}';
  }

  /// Creates a complete [TournamentStructureConfig] with initialized groups and
  /// planned knockout bracket slots.
  static TournamentStructureConfig createDefaultStructure({
    TournamentCompetitionFormat format =
        TournamentCompetitionFormat.groupStageKnockout,
    int totalTeams = 16,
    int numberOfGroups = 4,
    int teamsPerGroup = 4,
    int qualifyingPerGroup = 2,
    GroupRoundRobinType roundRobinType = GroupRoundRobinType.single,
    bool includeThirdPlaceMatch = false,
    bool fixturesPublished = true,
    TournamentQualificationRule? rules,
    List<String> initialTeamIds = const [],
  }) {
    final effectiveGroupsCount =
        format == TournamentCompetitionFormat.singleGroupLeague
            ? 1
            : (format == TournamentCompetitionFormat.directKnockout
                ? 0
                : (numberOfGroups < 1 ? 1 : numberOfGroups));
    final effectiveTeamsPerGroup =
        format == TournamentCompetitionFormat.singleGroupLeague
            ? totalTeams
            : teamsPerGroup;

    final groups = effectiveGroupsCount > 0
        ? buildDefaultGroups(
            numberOfGroups: effectiveGroupsCount,
            teamsPerGroup: effectiveTeamsPerGroup,
            teamIds: initialTeamIds,
          )
        : <TournamentGroupConfig>[];

    final config = TournamentStructureConfig(
      format: format,
      totalTeams: totalTeams,
      numberOfGroups: effectiveGroupsCount,
      teamsPerGroup: effectiveTeamsPerGroup,
      qualifyingPerGroup:
          format == TournamentCompetitionFormat.singleGroupLeague
              ? 0
              : (format == TournamentCompetitionFormat.directKnockout
                  ? totalTeams
                  : qualifyingPerGroup),
      roundRobinType: roundRobinType,
      includeThirdPlaceMatch: includeThirdPlaceMatch,
      fixturesPublished: fixturesPublished,
      rules: rules,
      groups: groups,
    );

    config.bracketSlots = generateBracketSlots(
      config: config,
      directTeamIds: initialTeamIds,
    );
    return config;
  }

  /// Builds the ordered list of Round-1 knockout seed pairs `(seedLabelA, seedLabelB)`
  /// supporting cross-group matchups and BYEs when qualifier count is not a
  /// power of two.
  static List<(String, String)> buildSeedPairings(
    TournamentStructureConfig config, {
    List<String> directTeamIds = const [],
  }) {
    if (config.format == TournamentCompetitionFormat.singleGroupLeague) {
      return [];
    }

    if (config.format == TournamentCompetitionFormat.directKnockout) {
      final n = config.totalTeams < 2 ? 2 : config.totalTeams;
      final bracketSize = nextPowerOfTwo(n);
      final seeds = List<String>.generate(bracketSize, (i) {
        if (i < n) {
          return i < directTeamIds.length ? directTeamIds[i] : 'Seed #${i + 1}';
        }
        return 'BYE';
      });
      return _foldTopBottomPairs(seeds);
    }

    final gCount = config.groups.length;
    final qPerGroup = config.qualifyingPerGroup;
    if (gCount == 0 || qPerGroup <= 0) return [];

    // Special canonical cross-group pairing when gCount >= 2 and even,
    // and qPerGroup == 2 (e.g., 4 groups x 2 = 8 teams -> A1vB2, B1vA2, C1vD2, D1vC2;
    // 2 groups x 2 = 4 teams -> A1vB2, B1vA2; 8 groups x 2 = 16 teams -> A1vB2, B1vA2, ...).
    final totalQualifiers = gCount * qPerGroup;
    final bracketSize = nextPowerOfTwo(totalQualifiers);

    if (totalQualifiers == bracketSize && gCount.isEven && qPerGroup == 2) {
      final pairs = <(String, String)>[];
      for (int g = 0; g < gCount; g += 2) {
        final gA = config.groups[g].name;
        final gB = config.groups[g + 1].name;
        pairs.add(('$gA #1', '$gB #2'));
        pairs.add(('$gB #1', '$gA #2'));
      }
      return pairs;
    }

    // General cross-group seeding for arbitrary group counts / qualifying counts:
    // Order seeds rank-by-rank (all #1s, then all #2s, ...), alternating group
    // order on even ranks to avoid same-group Round-1 clashes, then fold top-vs-bottom
    // with BYEs placed at the bottom seeds.
    final orderedSeeds = <String>[];
    for (int rank = 1; rank <= qPerGroup; rank++) {
      final indices = List<int>.generate(gCount, (i) => i);
      if (rank.isEven) {
        // Shift by 1 so Group A #1 doesn't face Group A #k when folded.
        final shifted = [...indices.sublist(1), indices.first];
        for (final idx in shifted) {
          orderedSeeds.add('${config.groups[idx].name} #$rank');
        }
      } else {
        for (final idx in indices) {
          orderedSeeds.add('${config.groups[idx].name} #$rank');
        }
      }
    }

    while (orderedSeeds.length < bracketSize) {
      orderedSeeds.add('BYE');
    }

    return _foldTopBottomPairs(orderedSeeds);
  }

  static List<(String, String)> _foldTopBottomPairs(List<String> seeds) {
    final pairs = <(String, String)>[];
    final half = seeds.length ~/ 2;
    for (int i = 0; i < half; i++) {
      pairs.add((seeds[i], seeds[seeds.length - 1 - i]));
    }
    return pairs;
  }

  /// Dynamically generates all knockout [TournamentBracketSlot]s from Round 1
  /// through Final (plus optional 3rd-place match).
  static List<TournamentBracketSlot> generateBracketSlots({
    required TournamentStructureConfig config,
    List<String> directTeamIds = const [],
  }) {
    final pairings = buildSeedPairings(config, directTeamIds: directTeamIds);
    if (pairings.isEmpty) return [];

    final totalRound1Matches = pairings.length;
    final bracketSize = totalRound1Matches * 2;
    int totalRounds = 0;
    int temp = bracketSize;
    while (temp > 1) {
      temp ~/= 2;
      totalRounds++;
    }

    final allSlots = <TournamentBracketSlot>[];
    final roundsGrid = <List<TournamentBracketSlot>>[];

    for (int r = 0; r < totalRounds; r++) {
      final matchesInRound = bracketSize ~/ (1 << (r + 1));
      final roundLabel = _roundLabelForSize(matchesInRound * 2);
      final prefix = _roundPrefixForSize(matchesInRound * 2);
      final roundSlots = <TournamentBracketSlot>[];

      for (int m = 0; m < matchesInRound; m++) {
        final slotId = matchesInRound == 1 ? 'FINAL' : '$prefix${m + 1}';
        String? srcA;
        String? srcB;
        bool isBye = false;

        if (r == 0) {
          srcA = pairings[m].$1;
          srcB = pairings[m].$2;
          isBye = srcA == 'BYE' || srcB == 'BYE';
        } else {
          final prevA = roundsGrid[r - 1][m * 2];
          final prevB = roundsGrid[r - 1][m * 2 + 1];
          srcA = prevA.isBye
              ? (prevA.sourceA == 'BYE' ? prevA.sourceB : prevA.sourceA)
              : 'Winner ${prevA.id}';
          srcB = prevB.isBye
              ? (prevB.sourceA == 'BYE' ? prevB.sourceB : prevB.sourceA)
              : 'Winner ${prevB.id}';
        }

        final slot = TournamentBracketSlot(
          id: slotId,
          roundName: roundLabel,
          roundIndex: r,
          matchIndex: m,
          sourceA: srcA,
          sourceB: srcB,
          isBye: isBye,
        );

        // If direct knockout with actual teamIds provided, populate teamAId / teamBId
        if (r == 0 &&
            config.format == TournamentCompetitionFormat.directKnockout) {
          if (srcA != null && directTeamIds.contains(srcA)) {
            slot.teamAId = srcA;
          }
          if (srcB != null && directTeamIds.contains(srcB)) {
            slot.teamBId = srcB;
          }
          if (isBye) {
            slot.winnerId = slot.teamAId ?? slot.teamBId;
          }
        }

        roundSlots.add(slot);
      }

      roundsGrid.add(roundSlots);
      allSlots.addAll(roundSlots);
    }

    // Wire nextSlotId / nextSlotSide links.
    for (int r = 0; r < totalRounds - 1; r++) {
      final current = roundsGrid[r];
      final next = roundsGrid[r + 1];
      for (int m = 0; m < current.length; m++) {
        final target = next[m ~/ 2];
        current[m].nextSlotId = target.id;
        current[m].nextSlotSide = m.isEven ? 'A' : 'B';
      }
    }

    // Optional 3rd-Place match when Semifinals exist (totalRounds >= 2).
    if (config.includeThirdPlaceMatch && totalRounds >= 2) {
      final sfRound = roundsGrid[totalRounds - 2];
      if (sfRound.length == 2) {
        final tpSlot = TournamentBracketSlot(
          id: 'TP1',
          roundName: '3rd Place',
          roundIndex: totalRounds - 1,
          matchIndex: 1,
          sourceA: 'Loser ${sfRound[0].id}',
          sourceB: 'Loser ${sfRound[1].id}',
          isThirdPlace: true,
        );
        sfRound[0].loserNextSlotId = tpSlot.id;
        sfRound[0].loserNextSlotSide = 'A';
        sfRound[1].loserNextSlotId = tpSlot.id;
        sfRound[1].loserNextSlotSide = 'B';
        allSlots.add(tpSlot);
      }
    }

    return allSlots;
  }

  static String _roundLabelForSize(int teamsInRound) {
    switch (teamsInRound) {
      case 2:
        return 'Final';
      case 4:
        return 'Semifinals';
      case 8:
        return 'Quarter-Finals';
      case 16:
        return 'Round of 16';
      case 32:
        return 'Round of 32';
      default:
        return 'Round of $teamsInRound';
    }
  }

  static String _roundPrefixForSize(int teamsInRound) {
    switch (teamsInRound) {
      case 2:
        return 'FINAL';
      case 4:
        return 'SF';
      case 8:
        return 'QF';
      case 16:
        return 'R16-';
      case 32:
        return 'R32-';
      default:
        return 'R$teamsInRound-';
    }
  }

  /// Builds the canonical 4-team Modified Knockout (Double-Elimination style)
  /// 5-match progression DAG:
  ///   Round 1: M1 (T1 vs T2), M2 (T3 vs T4)
  ///   Round 2: M3 (Winner M1 vs Winner M2 -> Winner qualifies #1),
  ///            M4 (Loser M1 vs Loser M2 -> Loser eliminated)
  ///   Round 3: M5 (Loser M3 vs Winner M4 -> Winner qualifies #2, Loser eliminated)
  static List<CustomProgressionNode> buildModifiedKnockout4TeamPreset(
    List<String> teamIds,
  ) {
    final t0 = teamIds.isNotEmpty ? teamIds[0] : '';
    final t1 = teamIds.length > 1 ? teamIds[1] : '';
    final t2 = teamIds.length > 2 ? teamIds[2] : '';
    final t3 = teamIds.length > 3 ? teamIds[3] : '';

    return [
      CustomProgressionNode(
        id: 'M1',
        title: 'Match 1',
        roundName: 'Round 1',
        roundIndex: 0,
        matchNumber: 1,
        participantA: ProgressionParticipantRef.team(t0),
        participantB: ProgressionParticipantRef.team(t1),
        resolvedTeamAId: t0.isNotEmpty ? t0 : null,
        resolvedTeamBId: t1.isNotEmpty ? t1 : null,
      ),
      CustomProgressionNode(
        id: 'M2',
        title: 'Match 2',
        roundName: 'Round 1',
        roundIndex: 0,
        matchNumber: 2,
        participantA: ProgressionParticipantRef.team(t2),
        participantB: ProgressionParticipantRef.team(t3),
        resolvedTeamAId: t2.isNotEmpty ? t2 : null,
        resolvedTeamBId: t3.isNotEmpty ? t3 : null,
      ),
      CustomProgressionNode(
        id: 'M3',
        title: 'Match 3 – Winners Match',
        roundName: 'Round 2',
        roundIndex: 1,
        matchNumber: 3,
        participantA: ProgressionParticipantRef.winnerOf('M1'),
        participantB: ProgressionParticipantRef.winnerOf('M2'),
        winnerQualifies: true,
        qualificationSlot: 1,
      ),
      CustomProgressionNode(
        id: 'M4',
        title: 'Match 4 – Losers Match',
        roundName: 'Round 2',
        roundIndex: 1,
        matchNumber: 4,
        participantA: ProgressionParticipantRef.loserOf('M1'),
        participantB: ProgressionParticipantRef.loserOf('M2'),
        loserEliminated: true,
      ),
      CustomProgressionNode(
        id: 'M5',
        title: 'Match 5 – Qualifier 2',
        roundName: 'Round 3',
        roundIndex: 2,
        matchNumber: 5,
        participantA: ProgressionParticipantRef.loserOf('M3'),
        participantB: ProgressionParticipantRef.winnerOf('M4'),
        winnerQualifies: true,
        loserEliminated: true,
        qualificationSlot: 2,
      ),
    ];
  }

  /// Builds a single-elimination Direct Knockout DAG for a group's teams.
  static List<CustomProgressionNode> buildDirectKnockoutGroupPreset(
    List<String> teamIds,
  ) {
    if (teamIds.length < 2) return [];
    final nodes = <CustomProgressionNode>[];
    int matchNum = 1;
    final round1Count = teamIds.length ~/ 2;
    final prevRoundIds = <String>[];

    for (int i = 0; i < round1Count; i++) {
      final id = 'M$matchNum';
      final tA = teamIds[i * 2];
      final tB = teamIds[i * 2 + 1];
      nodes.add(CustomProgressionNode(
        id: id,
        title: 'Match $matchNum',
        roundName: round1Count == 1 ? 'Group Final' : 'Round 1',
        roundIndex: 0,
        matchNumber: matchNum,
        participantA: ProgressionParticipantRef.team(tA),
        participantB: ProgressionParticipantRef.team(tB),
        resolvedTeamAId: tA,
        resolvedTeamBId: tB,
        winnerQualifies: round1Count == 1,
        loserEliminated: true,
        qualificationSlot: round1Count == 1 ? 1 : null,
      ));
      prevRoundIds.add(id);
      matchNum++;
    }

    int rIdx = 1;
    var currentIds = prevRoundIds;
    while (currentIds.length > 1) {
      final nextIds = <String>[];
      final isFinal = currentIds.length == 2;
      for (int i = 0; i + 1 < currentIds.length; i += 2) {
        final id = 'M$matchNum';
        nodes.add(CustomProgressionNode(
          id: id,
          title: isFinal ? 'Group Final' : 'Match $matchNum',
          roundName: isFinal ? 'Final' : 'Round ${rIdx + 1}',
          roundIndex: rIdx,
          matchNumber: matchNum,
          participantA: ProgressionParticipantRef.winnerOf(currentIds[i]),
          participantB: ProgressionParticipantRef.winnerOf(currentIds[i + 1]),
          winnerQualifies: isFinal,
          loserEliminated: true,
          qualificationSlot: isFinal ? 1 : null,
        ));
        nextIds.add(id);
        matchNum++;
      }
      currentIds = nextIds;
      rIdx++;
    }

    return nodes;
  }

  /// Validates a custom progression DAG for missing participants, self-links,
  /// circular dependencies, and conflicting qualification rules.
  static List<String> validateProgressionGraph(
    List<CustomProgressionNode> nodes,
  ) {
    final errors = <String>[];
    if (nodes.isEmpty) {
      errors.add('Progression graph has no matches.');
      return errors;
    }

    final nodeMap = {for (final n in nodes) n.id: n};
    final usedSlots = <int>{};

    for (final n in nodes) {
      if (n.winnerQualifies && n.winnerEliminated) {
        errors.add('${n.id}: Winner cannot both qualify and be eliminated.');
      }
      if (n.loserQualifies && n.loserEliminated) {
        errors.add('${n.id}: Loser cannot both qualify and be eliminated.');
      }
      if (n.qualificationSlot != null && !usedSlots.add(n.qualificationSlot!)) {
        errors.add('Duplicate qualification slot #${n.qualificationSlot}.');
      }

      for (final ref in [n.participantA, n.participantB]) {
        if (ref.type == ProgressionParticipantType.team) {
          if (ref.teamId == null || ref.teamId!.isEmpty) {
            errors.add('${n.id}: Missing team assignment.');
          }
        } else {
          final srcId = ref.sourceNodeId;
          if (srcId == null || srcId.isEmpty || !nodeMap.containsKey(srcId)) {
            errors.add('${n.id}: References unknown source match "$srcId".');
          } else if (srcId == n.id) {
            errors.add('${n.id}: Cannot depend on itself.');
          }
        }
      }
    }

    // Cycle detection via 3-color DFS
    final state = <String, int>{}; // 0=unvisited, 1=visiting, 2=visited
    bool hasCycle(String id) {
      final cur = state[id] ?? 0;
      if (cur == 1) return true;
      if (cur == 2) return false;
      state[id] = 1;
      final node = nodeMap[id];
      if (node != null) {
        for (final ref in [node.participantA, node.participantB]) {
          if (ref.type != ProgressionParticipantType.team &&
              ref.sourceNodeId != null &&
              nodeMap.containsKey(ref.sourceNodeId)) {
            if (hasCycle(ref.sourceNodeId!)) return true;
          }
        }
      }
      state[id] = 2;
      return false;
    }

    for (final n in nodes) {
      if (hasCycle(n.id)) {
        errors.add('Circular match dependency detected involving ${n.id}.');
        break;
      }
    }

    return errors;
  }
}
