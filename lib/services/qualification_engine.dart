import '../models/models.dart';

/// Mathematical qualification status for a team within a tournament group.
enum DynamicQualificationStatus {
  qualified,
  qualificationChance,
  inContention,
  eliminated;

  String get label {
    switch (this) {
      case DynamicQualificationStatus.qualified:
        return 'QUALIFIED';
      case DynamicQualificationStatus.qualificationChance:
        return 'QUALIFICATION CHANCE';
      case DynamicQualificationStatus.inContention:
        return 'IN CONTENTION';
      case DynamicQualificationStatus.eliminated:
        return 'ELIMINATED';
    }
  }

  String get shortLabel {
    switch (this) {
      case DynamicQualificationStatus.qualified:
        return 'QUALIFIED';
      case DynamicQualificationStatus.qualificationChance:
        return 'CHANCE';
      case DynamicQualificationStatus.inContention:
        return 'CONTENTION';
      case DynamicQualificationStatus.eliminated:
        return 'ELIMINATED';
    }
  }

  String get explanation {
    switch (this) {
      case DynamicQualificationStatus.qualified:
        return 'Qualification secured.';
      case DynamicQualificationStatus.qualificationChance:
        return 'Can still qualify.';
      case DynamicQualificationStatus.inContention:
        return 'Mathematically in contention.';
      case DynamicQualificationStatus.eliminated:
        return 'No remaining qualification path.';
    }
  }
}

class TeamQualificationResult {
  final String teamId;
  final DynamicQualificationStatus status;
  final int played;
  final int currentPoints;
  final int remainingMatches;
  final int maxPossiblePoints;
  final int minPossiblePoints;
  final double currentNrr;

  const TeamQualificationResult({
    required this.teamId,
    required this.status,
    required this.played,
    required this.currentPoints,
    required this.remainingMatches,
    required this.maxPossiblePoints,
    required this.minPossiblePoints,
    required this.currentNrr,
  });
}

/// Pure, deterministic mathematical engine that calculates exact qualification
/// and elimination statuses for both Points-Table groups and Custom
/// Winner/Loser Progression DAGs.
class QualificationEngine {
  /// Evaluates qualification statuses for a **Points Table** group.
  static Map<String, TeamQualificationResult> evaluatePointsTableGroup({
    required List<TournamentStanding> standings,
    required List<MatchModel> groupMatches,
    required int qualifyCount,
    required TournamentQualificationRule rules,
  }) {
    if (standings.isEmpty) return {};

    final k = qualifyCount.clamp(0, standings.length);
    final teamIds = standings.map((s) => s.teamId).toList();
    final currentPts = {for (final s in standings) s.teamId: s.points};
    final currentNrr = {for (final s in standings) s.teamId: s.netRunRate};
    final playedMap = {for (final s in standings) s.teamId: s.matchesPlayed};

    final remaining = groupMatches
        .where((m) =>
            m.status != MatchStatus.completed &&
            m.winnerId != 'cancelled' &&
            m.winnerId != 'postponed' &&
            teamIds.contains(m.teamAId) &&
            teamIds.contains(m.teamBId))
        .toList();

    final unresolvedDependent = groupMatches
        .where((m) =>
            m.status != MatchStatus.completed &&
            m.winnerId != 'cancelled' &&
            m.winnerId != 'postponed' &&
            (!teamIds.contains(m.teamAId) || !teamIds.contains(m.teamBId)) &&
            (m.sourceA.isNotEmpty || m.sourceB.isNotEmpty))
        .toList();

    final remCount = {for (final id in teamIds) id: 0};
    for (final m in remaining) {
      remCount[m.teamAId] = (remCount[m.teamAId] ?? 0) + 1;
      remCount[m.teamBId] = (remCount[m.teamBId] ?? 0) + 1;
    }

    final directQualifiedIds = <String>{};
    final directEliminatedIds = <String>{};
    for (final m in groupMatches) {
      if (m.status != MatchStatus.completed) continue;
      final w = m.winnerId;
      if (w == null ||
          w.isEmpty ||
          w == 'tie' ||
          w == 'no_result' ||
          w == 'abandoned' ||
          w == 'cancelled' ||
          w == 'postponed' ||
          w == 'super_over') {
        continue;
      }
      if (m.winnerQualifiesForKnockout) {
        directQualifiedIds.add(w);
      }
      if (m.loserEliminatedInGroup) {
        final loser = (w == m.teamAId) ? m.teamBId : m.teamAId;
        if (loser.isNotEmpty && !directQualifiedIds.contains(loser)) {
          directEliminatedIds.add(loser);
        }
      }
    }

    // If no matches exist at all OR k == 0, nobody is qualified/eliminated yet
    // unless a user-configured qualifier/eliminator match has completed.
    if (k == 0 || (groupMatches.isEmpty && remaining.isEmpty)) {
      return {
        for (final id in teamIds)
          id: TeamQualificationResult(
            teamId: id,
            status: directQualifiedIds.contains(id)
                ? DynamicQualificationStatus.qualified
                : (directEliminatedIds.contains(id)
                    ? DynamicQualificationStatus.eliminated
                    : DynamicQualificationStatus.inContention),
            played: playedMap[id] ?? 0,
            currentPoints: currentPts[id] ?? 0,
            remainingMatches: remCount[id] ?? 0,
            maxPossiblePoints:
                (currentPts[id] ?? 0) + (remCount[id] ?? 0) * rules.winPoints,
            minPossiblePoints:
                (currentPts[id] ?? 0) + (remCount[id] ?? 0) * rules.lossPoints,
            currentNrr: currentNrr[id] ?? 0.0,
          ),
      };
    }

    // If all matches in the group are completed, standings order is final.
    if (remaining.isEmpty &&
        unresolvedDependent.isEmpty &&
        groupMatches.isNotEmpty) {
      final results = <String, TeamQualificationResult>{};
      for (int i = 0; i < standings.length; i++) {
        final s = standings[i];
        final isQual = directQualifiedIds.contains(s.teamId) ||
            (!directEliminatedIds.contains(s.teamId) && i < k);
        results[s.teamId] = TeamQualificationResult(
          teamId: s.teamId,
          status: isQual
              ? DynamicQualificationStatus.qualified
              : DynamicQualificationStatus.eliminated,
          played: s.matchesPlayed,
          currentPoints: s.points,
          remainingMatches: 0,
          maxPossiblePoints: s.points,
          minPossiblePoints: s.points,
          currentNrr: s.netRunRate,
        );
      }
      return results;
    }

    final results = <String, TeamQualificationResult>{};
    for (int idx = 0; idx < standings.length; idx++) {
      final t = standings[idx];
      final tid = t.teamId;
      final tRem = remCount[tid] ?? 0;
      final tMax = t.points + (tRem * rules.winPoints);
      final tMin = t.points + (tRem * rules.lossPoints);

      final hasUnresolved = unresolvedDependent.isNotEmpty;
      final isGuaranteed = directQualifiedIds.contains(tid) ||
          (!hasUnresolved &&
              !directEliminatedIds.contains(tid) &&
              _isMathematicallyQualified(
                targetId: tid,
                targetMinPts: tMin,
                targetNrr: t.netRunRate,
                teamIds: teamIds,
                currentPts: currentPts,
                currentNrr: currentNrr,
                remaining: remaining,
                qualifyCount: k,
                rules: rules,
              ));

      final canQualify = isGuaranteed
          ? true
          : (!directEliminatedIds.contains(tid) &&
              (hasUnresolved ||
                  _canMathematicallyQualify(
                    targetId: tid,
                    targetMaxPts: tMax,
                    teamIds: teamIds,
                    currentPts: currentPts,
                    remaining: remaining,
                    qualifyCount: k,
                    rules: rules,
                  )));

      final status = isGuaranteed
          ? DynamicQualificationStatus.qualified
          : (canQualify
              ? DynamicQualificationStatus.qualificationChance
              : DynamicQualificationStatus.eliminated);

      results[tid] = TeamQualificationResult(
        teamId: tid,
        status: status,
        played: t.matchesPlayed,
        currentPoints: t.points,
        remainingMatches: tRem,
        maxPossiblePoints: tMax,
        minPossiblePoints: tMin,
        currentNrr: t.netRunRate,
      );
    }

    return results;
  }

  /// Returns true ONLY if in EVERY valid outcome of [remaining], strictly fewer
  /// than [qualifyCount] other teams can finish with points >= [targetMinPts]
  /// (accounting for future NRR tie uncertainty if any team still has matches).
  static bool _isMathematicallyQualified({
    required String targetId,
    required int targetMinPts,
    required double targetNrr,
    required List<String> teamIds,
    required Map<String, int> currentPts,
    required Map<String, double> currentNrr,
    required List<MatchModel> remaining,
    required int qualifyCount,
    required TournamentQualificationRule rules,
  }) {
    // Base points if target loses all its remaining matches
    final basePts = Map<String, int>.from(currentPts);
    final otherMatches = <MatchModel>[];

    for (final m in remaining) {
      if (m.teamAId == targetId) {
        basePts[m.teamBId] = (basePts[m.teamBId] ?? 0) + rules.winPoints;
      } else if (m.teamBId == targetId) {
        basePts[m.teamAId] = (basePts[m.teamAId] ?? 0) + rules.winPoints;
      } else {
        otherMatches.add(m);
      }
    }

    // Upper-bound quick check: count how many other teams could POSSIBLY reach targetMinPts
    final otherRemCount = <String, int>{for (final id in teamIds) id: 0};
    for (final m in otherMatches) {
      otherRemCount[m.teamAId] = (otherRemCount[m.teamAId] ?? 0) + 1;
      otherRemCount[m.teamBId] = (otherRemCount[m.teamBId] ?? 0) + 1;
    }

    int possibleRivals = 0;
    for (final id in teamIds) {
      if (id == targetId) continue;
      final maxPts =
          (basePts[id] ?? 0) + (otherRemCount[id] ?? 0) * rules.winPoints;
      if (maxPts > targetMinPts) {
        possibleRivals++;
      } else if (maxPts == targetMinPts) {
        // Equal points: if either team still has remaining matches, future NRR
        // could put this rival ahead; if both are done, compare current NRR.
        final rivalHasRem = (otherRemCount[id] ?? 0) > 0;
        final targetHasRem =
            remaining.any((m) => m.teamAId == targetId || m.teamBId == targetId);
        if (rivalHasRem ||
            targetHasRem ||
            (currentNrr[id] ?? 0) >= targetNrr) {
          possibleRivals++;
        }
      }
    }

    if (possibleRivals < qualifyCount) {
      return true;
    }

    // Exact DFS when remaining non-target matches <= 12: check if ANY outcome
    // actually allows >= qualifyCount rivals to reach >= targetMinPts simultaneously.
    if (otherMatches.length <= 12) {
      final canBePushedOut = _existsOutcomePushingTargetOut(
        targetId: targetId,
        targetMinPts: targetMinPts,
        otherMatches: otherMatches,
        pts: basePts,
        matchIdx: 0,
        qualifyCount: qualifyCount,
        rules: rules,
      );
      return !canBePushedOut;
    }

    return false;
  }

  static bool _existsOutcomePushingTargetOut({
    required String targetId,
    required int targetMinPts,
    required List<MatchModel> otherMatches,
    required Map<String, int> pts,
    required int matchIdx,
    required int qualifyCount,
    required TournamentQualificationRule rules,
  }) {
    if (matchIdx >= otherMatches.length) {
      int rivalsAboveOrEqual = 0;
      for (final entry in pts.entries) {
        if (entry.key == targetId) continue;
        if (entry.value >= targetMinPts) {
          rivalsAboveOrEqual++;
        }
      }
      return rivalsAboveOrEqual >= qualifyCount;
    }

    final m = otherMatches[matchIdx];
    // Option 1: Team A wins
    pts[m.teamAId] = (pts[m.teamAId] ?? 0) + rules.winPoints;
    pts[m.teamBId] = (pts[m.teamBId] ?? 0) + rules.lossPoints;
    if (_existsOutcomePushingTargetOut(
      targetId: targetId,
      targetMinPts: targetMinPts,
      otherMatches: otherMatches,
      pts: pts,
      matchIdx: matchIdx + 1,
      qualifyCount: qualifyCount,
      rules: rules,
    )) {
      pts[m.teamAId] = (pts[m.teamAId] ?? 0) - rules.winPoints;
      pts[m.teamBId] = (pts[m.teamBId] ?? 0) - rules.lossPoints;
      return true;
    }
    pts[m.teamAId] = (pts[m.teamAId] ?? 0) - rules.winPoints;
    pts[m.teamBId] = (pts[m.teamBId] ?? 0) - rules.lossPoints;

    // Option 2: Team B wins
    pts[m.teamBId] = (pts[m.teamBId] ?? 0) + rules.winPoints;
    pts[m.teamAId] = (pts[m.teamAId] ?? 0) + rules.lossPoints;
    final bWins = _existsOutcomePushingTargetOut(
      targetId: targetId,
      targetMinPts: targetMinPts,
      otherMatches: otherMatches,
      pts: pts,
      matchIdx: matchIdx + 1,
      qualifyCount: qualifyCount,
      rules: rules,
    );
    pts[m.teamBId] = (pts[m.teamBId] ?? 0) - rules.winPoints;
    pts[m.teamAId] = (pts[m.teamAId] ?? 0) - rules.lossPoints;
    return bWins;
  }

  /// Returns true if there exists AT LEAST ONE valid outcome of [remaining]
  /// where [targetId] finishes with strictly fewer than [qualifyCount] teams
  /// strictly ahead of [targetMaxPts].
  static bool _canMathematicallyQualify({
    required String targetId,
    required int targetMaxPts,
    required List<String> teamIds,
    required Map<String, int> currentPts,
    required List<MatchModel> remaining,
    required int qualifyCount,
    required TournamentQualificationRule rules,
  }) {
    final basePts = Map<String, int>.from(currentPts);
    final otherMatches = <MatchModel>[];

    for (final m in remaining) {
      if (m.teamAId == targetId) {
        basePts[m.teamAId] = (basePts[m.teamAId] ?? 0) + rules.winPoints;
        basePts[m.teamBId] = (basePts[m.teamBId] ?? 0) + rules.lossPoints;
      } else if (m.teamBId == targetId) {
        basePts[m.teamBId] = (basePts[m.teamBId] ?? 0) + rules.winPoints;
        basePts[m.teamAId] = (basePts[m.teamAId] ?? 0) + rules.lossPoints;
      } else {
        otherMatches.add(m);
      }
    }

    // Teams already strictly above targetMaxPts can never be caught even with NRR
    int alreadyStrictlyAbove = 0;
    for (final id in teamIds) {
      if (id == targetId) continue;
      if ((basePts[id] ?? 0) > targetMaxPts) {
        alreadyStrictlyAbove++;
      }
    }
    if (alreadyStrictlyAbove >= qualifyCount) {
      return false;
    }

    // If remaining non-target matches <= 12, exact DFS checks whether ANY
    // outcome keeps strictly fewer than qualifyCount teams > targetMaxPts.
    if (otherMatches.length <= 12) {
      return _existsOutcomeKeepingTargetIn(
        targetId: targetId,
        targetMaxPts: targetMaxPts,
        otherMatches: otherMatches,
        pts: basePts,
        matchIdx: 0,
        qualifyCount: qualifyCount,
        rules: rules,
      );
    }

    // For larger groups (>12 non-target remaining matches), if alreadyStrictlyAbove < qualifyCount,
    // check greedy assignment minimizing teams > targetMaxPts.
    final simPts = Map<String, int>.from(basePts);
    for (final m in otherMatches) {
      final aPts = simPts[m.teamAId] ?? 0;
      final bPts = simPts[m.teamBId] ?? 0;
      // Give win to whichever team is already > targetMaxPts (absorbing points)
      // or whichever currently has fewer points so neither crosses targetMaxPts.
      if (aPts > targetMaxPts) {
        simPts[m.teamAId] = aPts + rules.winPoints;
      } else if (bPts > targetMaxPts) {
        simPts[m.teamBId] = bPts + rules.winPoints;
      } else if (aPts <= bPts) {
        simPts[m.teamAId] = aPts + rules.winPoints;
      } else {
        simPts[m.teamBId] = bPts + rules.winPoints;
      }
    }
    int above = 0;
    for (final id in teamIds) {
      if (id == targetId) continue;
      if ((simPts[id] ?? 0) > targetMaxPts) above++;
    }
    return above < qualifyCount;
  }

  static bool _existsOutcomeKeepingTargetIn({
    required String targetId,
    required int targetMaxPts,
    required List<MatchModel> otherMatches,
    required Map<String, int> pts,
    required int matchIdx,
    required int qualifyCount,
    required TournamentQualificationRule rules,
  }) {
    // Prune immediately if already >= qualifyCount teams strictly exceed targetMaxPts
    int strictlyAbove = 0;
    for (final entry in pts.entries) {
      if (entry.key == targetId) continue;
      if (entry.value > targetMaxPts) strictlyAbove++;
    }
    if (strictlyAbove >= qualifyCount) return false;

    if (matchIdx >= otherMatches.length) {
      return true;
    }

    final m = otherMatches[matchIdx];
    // Option 1: Team A wins
    pts[m.teamAId] = (pts[m.teamAId] ?? 0) + rules.winPoints;
    pts[m.teamBId] = (pts[m.teamBId] ?? 0) + rules.lossPoints;
    if (_existsOutcomeKeepingTargetIn(
      targetId: targetId,
      targetMaxPts: targetMaxPts,
      otherMatches: otherMatches,
      pts: pts,
      matchIdx: matchIdx + 1,
      qualifyCount: qualifyCount,
      rules: rules,
    )) {
      pts[m.teamAId] = (pts[m.teamAId] ?? 0) - rules.winPoints;
      pts[m.teamBId] = (pts[m.teamBId] ?? 0) - rules.lossPoints;
      return true;
    }
    pts[m.teamAId] = (pts[m.teamAId] ?? 0) - rules.winPoints;
    pts[m.teamBId] = (pts[m.teamBId] ?? 0) - rules.lossPoints;

    // Option 2: Team B wins
    pts[m.teamBId] = (pts[m.teamBId] ?? 0) + rules.winPoints;
    pts[m.teamAId] = (pts[m.teamAId] ?? 0) + rules.lossPoints;
    if (_existsOutcomeKeepingTargetIn(
      targetId: targetId,
      targetMaxPts: targetMaxPts,
      otherMatches: otherMatches,
      pts: pts,
      matchIdx: matchIdx + 1,
      qualifyCount: qualifyCount,
      rules: rules,
    )) {
      pts[m.teamBId] = (pts[m.teamBId] ?? 0) - rules.winPoints;
      pts[m.teamAId] = (pts[m.teamAId] ?? 0) - rules.lossPoints;
      return true;
    }
    pts[m.teamBId] = (pts[m.teamBId] ?? 0) - rules.winPoints;
    pts[m.teamAId] = (pts[m.teamAId] ?? 0) - rules.lossPoints;

    // Option 3: Tie / No Result if tiePoints > 0
    if (rules.tiePoints > 0) {
      pts[m.teamAId] = (pts[m.teamAId] ?? 0) + rules.tiePoints;
      pts[m.teamBId] = (pts[m.teamBId] ?? 0) + rules.tiePoints;
      final tieOk = _existsOutcomeKeepingTargetIn(
        targetId: targetId,
        targetMaxPts: targetMaxPts,
        otherMatches: otherMatches,
        pts: pts,
        matchIdx: matchIdx + 1,
        qualifyCount: qualifyCount,
        rules: rules,
      );
      pts[m.teamAId] = (pts[m.teamAId] ?? 0) - rules.tiePoints;
      pts[m.teamBId] = (pts[m.teamBId] ?? 0) - rules.tiePoints;
      if (tieOk) return true;
    }

    return false;
  }

  /// Evaluates exact mathematical qualification & elimination statuses for a
  /// **Custom Winner/Loser Progression DAG** by enumerating valid remaining
  /// match outcomes in topological order.
  static Map<String, TeamQualificationResult> evaluateProgressionGroup({
    required TournamentGroupConfig group,
  }) {
    final teamIds = group.teamIds;
    if (teamIds.isEmpty) return {};

    final nodes = List<CustomProgressionNode>.from(group.progressionNodes)
      ..sort((a, b) => a.roundIndex.compareTo(b.roundIndex));

    if (nodes.isEmpty) {
      return {
        for (final tid in teamIds)
          tid: TeamQualificationResult(
            teamId: tid,
            status: group.qualifiedTeamIds.contains(tid)
                ? DynamicQualificationStatus.qualified
                : (group.eliminatedTeamIds.contains(tid)
                    ? DynamicQualificationStatus.eliminated
                    : DynamicQualificationStatus.inContention),
            played: 0,
            currentPoints: 0,
            remainingMatches: 0,
            maxPossiblePoints: 0,
            minPossiblePoints: 0,
            currentNrr: 0.0,
          ),
      };
    }

    final uncompletedIndices = <int>[];
    final playedCount = <String, int>{for (final id in teamIds) id: 0};
    final winCount = <String, int>{for (final id in teamIds) id: 0};

    for (int i = 0; i < nodes.length; i++) {
      final n = nodes[i];
      if (n.winnerId != null && n.winnerId!.isNotEmpty) {
        if (n.resolvedTeamAId != null) {
          playedCount[n.resolvedTeamAId!] =
              (playedCount[n.resolvedTeamAId!] ?? 0) + 1;
        }
        if (n.resolvedTeamBId != null) {
          playedCount[n.resolvedTeamBId!] =
              (playedCount[n.resolvedTeamBId!] ?? 0) + 1;
        }
        winCount[n.winnerId!] = (winCount[n.winnerId!] ?? 0) + 1;
      } else {
        uncompletedIndices.add(i);
      }
    }

    final qualAppearances = <String, int>{for (final id in teamIds) id: 0};
    int totalOutcomes = 0;

    if (uncompletedIndices.length <= 12) {
      final simWinners = <String, String>{};
      final simLosers = <String, String>{};
      for (final n in nodes) {
        if (n.winnerId != null && n.winnerId!.isNotEmpty) {
          simWinners[n.id] = n.winnerId!;
          if (n.loserId != null && n.loserId!.isNotEmpty) {
            simLosers[n.id] = n.loserId!;
          }
        }
      }

      void enumerate(int idx) {
        if (idx >= nodes.length) {
          totalOutcomes++;
          final qSet = <String>{};
          for (final n in nodes) {
            final w = simWinners[n.id];
            final l = simLosers[n.id];
            if (n.winnerQualifies && w != null) qSet.add(w);
            if (n.loserQualifies && l != null) qSet.add(l);
          }
          for (final q in qSet) {
            qualAppearances[q] = (qualAppearances[q] ?? 0) + 1;
          }
          return;
        }

        final n = nodes[idx];
        if (n.winnerId != null && n.winnerId!.isNotEmpty) {
          enumerate(idx + 1);
          return;
        }

        final teamA = _resolveSimRef(n.participantA, simWinners, simLosers);
        final teamB = _resolveSimRef(n.participantB, simWinners, simLosers);
        if (teamA == null || teamB == null) {
          enumerate(idx + 1);
          return;
        }

        // Branch 1: A wins
        simWinners[n.id] = teamA;
        simLosers[n.id] = teamB;
        enumerate(idx + 1);

        // Branch 2: B wins
        simWinners[n.id] = teamB;
        simLosers[n.id] = teamA;
        enumerate(idx + 1);

        simWinners.remove(n.id);
        simLosers.remove(n.id);
      }

      enumerate(0);
    }

    final results = <String, TeamQualificationResult>{};
    for (final tid in teamIds) {
      DynamicQualificationStatus status;
      if (totalOutcomes > 0) {
        final count = qualAppearances[tid] ?? 0;
        if (count == totalOutcomes) {
          status = DynamicQualificationStatus.qualified;
        } else if (count == 0) {
          status = DynamicQualificationStatus.eliminated;
        } else {
          status = DynamicQualificationStatus.qualificationChance;
        }
      } else {
        if (group.qualifiedTeamIds.contains(tid)) {
          status = DynamicQualificationStatus.qualified;
        } else if (group.eliminatedTeamIds.contains(tid)) {
          status = DynamicQualificationStatus.eliminated;
        } else {
          status = DynamicQualificationStatus.qualificationChance;
        }
      }

      results[tid] = TeamQualificationResult(
        teamId: tid,
        status: status,
        played: playedCount[tid] ?? 0,
        currentPoints: (winCount[tid] ?? 0) * 2,
        remainingMatches: uncompletedIndices.length,
        maxPossiblePoints: 0,
        minPossiblePoints: 0,
        currentNrr: 0.0,
      );
    }
    return results;
  }

  static String? _resolveSimRef(
    ProgressionParticipantRef ref,
    Map<String, String> winners,
    Map<String, String> losers,
  ) {
    switch (ref.type) {
      case ProgressionParticipantType.team:
        return (ref.teamId != null && ref.teamId!.isNotEmpty)
            ? ref.teamId
            : null;
      case ProgressionParticipantType.winnerOfMatch:
        return winners[ref.sourceNodeId];
      case ProgressionParticipantType.loserOfMatch:
        return losers[ref.sourceNodeId];
    }
  }
}
