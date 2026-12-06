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
}
