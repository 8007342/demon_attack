import 'dart:convert';

import 'package:demon_attack/game/model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/boss_fairness.dart';

/// boss-challenge §3 (supersedes carrier-hatches §A11's "easier" bands):
/// the carrier made harder again on purpose, back to about the fight it was
/// before carrier-hatches, checked with the same harness
/// (`test/support/boss_fairness.dart`; plan/calibration-current.md, "Boss
/// challenge"). Measured on `game` at dde01449 (before carrier-hatches):
/// the expert's seconds and lives per five carriers, the naive pilot's kill
/// share.
const before = <String, ({double expert, double lives, double naiveKill})>{
  'easy': (expert: 476.7, lives: 72.67, naiveKill: .967),
  'normal': (expert: 689.3, lives: 111.83, naiveKill: .7),
  'hard': (expert: 666.0, lives: 109.83, naiveKill: .8),
};

/// The carrier-hatches fight as fire-rate-tune left it (`game` 5fc38f4b,
/// the same harness): the one the operator found too easy.
const hatches = <String, ({double expert, double lives})>{
  'easy': (expert: 367.0, lives: 53.83),
  'normal': (expert: 538.6, lives: 86.17),
  'hard': (expert: 572.2, lives: 93.17),
};

void main() {
  for (final difficulty in Difficulty.values) {
    test(
      'carrier fairness ${difficulty.name}: as hard as before the hatches',
      () {
        final out = fairnessOf(difficulty);
        // ignore: avoid_print
        print('BOSS_FAIRNESS ${difficulty.name} ${jsonEncode(out)}');
        final b = before[difficulty.name]!, h = hatches[difficulty.name]!;
        final e = out['expert']!, nv = out['naive']!;
        // About the pre-hatches fight: −10 … +15 % in time and lives.
        expect(
          e['seconds']! / b.expert - 1,
          inInclusiveRange(-.10, .15),
          reason: 'expert time-to-kill against before the hatches',
        );
        expect(
          e['lives']! / b.lives - 1,
          inInclusiveRange(-.10, .15),
          reason: 'expert lives against before the hatches',
        );
        // Clearly harder than the fight the operator found too easy.
        expect(
          e['seconds']! / h.expert,
          greaterThanOrEqualTo(1.15),
          reason: 'expert time-to-kill against carrier-hatches',
        );
        expect(
          e['lives']! / h.lives,
          greaterThanOrEqualTo(1.15),
          reason: 'expert lives against carrier-hatches',
        );
        // Still winnable without leading: every carrier on Easy, most on
        // Normal and Hard. Re-measured after the 2026-12-19 economy restore
        // (dropEvery back to 8 for later routes, calibrated encouragement
        // draw order): the naive pilot's kill share sits ~0.1 below the
        // boss-challenge-era measurements (1.0, 0.733, 0.633 → now 0.967,
        // 0.633, 0.533); the floors keep ~0.03 of margin under it. See
        // plan/calibration-current.md, "Perspective parity restore".
        final killMin = switch (difficulty) {
          Difficulty.easy => .95,
          Difficulty.normal => .60,
          Difficulty.hard => .50,
        };
        expect(
          nv['kill']!,
          greaterThanOrEqualTo(killMin),
          reason: 'naive pilot kill share',
        );
      },
    );
  }
}
