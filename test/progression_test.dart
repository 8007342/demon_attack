import 'package:demon_attack/game/model.dart';
import 'package:flutter_test/flutter_test.dart';

void tick(ArcadeModel model, double seconds) {
  for (var frame = 0; frame < (seconds * 60).ceil(); frame++) {
    model.update(1 / 60);
  }
}

void reach(ArcadeModel model, RunMode mode) {
  for (var frame = 0; frame < 1200 && model.mode != mode; frame++) {
    model.update(1 / 60);
  }
  expect(model.mode, mode, reason: 'progression must reach $mode within 20 s');
}

void clearWave(ArcadeModel model) {
  expect(model.mode, RunMode.playing);
  final wave = model.wave;
  for (
    var frame = 0;
    frame < 2400 && model.combat && model.wave == wave;
    frame++
  ) {
    for (final demon in List<Demon>.of(model.demons)) {
      if (demon.entering) continue;
      while (model.demons.contains(demon)) {
        model.hitDemon(demon);
      }
    }
    model.update(1 / 60);
  }
  // Continuous swarm: the next wave of a sector streams in during combat.
  expect(!model.combat || model.wave != wave, isTrue);
}

void main() {
  test('the first swarm flies in only after the arrival hint disappears', () {
    for (final difficulty in Difficulty.values) {
      final model = ArcadeModel()
        ..restoreCheckpoint({
          'difficulty': difficulty.name,
          'routeIndex': 4,
          'sector': 4,
        });
      final initial = List<Demon>.of(model.demons);
      // Waiting arrivals are parked, undrawn, at their far start point just
      // above the horizon (plan/perspective.md).
      final parked = [for (final d in initial) d.y];
      expect(
        initial.every(
          (d) =>
              d.entering &&
              d.entranceProgress == 0 &&
              d.arrivesFromDistance &&
              (d.nearness - Perspective.nearFar).abs() < 1e-9 &&
              d.y == Perspective.arrivalYFor(d.homeY),
        ),
        isTrue,
      );
      tick(model, ArcadeModel.arrivalHintDuration - .2);
      expect(model.mode, RunMode.transition);
      expect([
        for (final d in initial)
          if (d.entranceProgress == 0) d.y,
      ], parked);
      model.pause();
      tick(model, 2);
      expect(initial.every((d) => d.entranceProgress == 0), isTrue);
      model.resume();
      reach(model, RunMode.playing);
      expect(initial.every((d) => d.entranceProgress == 0), isTrue);
      tick(model, .5);
      expect(
        initial.any((d) => d.entranceProgress > 0 && d.entranceProgress < 1),
        isTrue,
      );
      expect(model.shots.where((s) => s.hostile), isEmpty);
      final progress = initial.first.entranceProgress;
      model.pause();
      tick(model, 1);
      model.resume();
      expect(initial.first.entranceProgress, progress);
      tick(model, 1.2);
      expect(initial.every((d) => !d.entering), isTrue);
    }
    final interwave = ArcadeModel()
      ..restoreCheckpoint({'sector': 2, 'wave': 2});
    expect(interwave.demons.every((d) => !d.entering), isTrue);
    final carrier = ArcadeModel()..restoreCheckpoint({'sector': 5});
    expect(carrier.boss, isNotNull);
    expect(carrier.demons, isEmpty);
    expect(carrier.mode, RunMode.transition);
  });

  // cinematic-flow: Pursuit is level clear 2.0 + travel 4.0 (whole beats;
  // a message slot may add up to 2 s), the carrier victory 5.5.
  test('story phases add reading time and salvage stays two seconds', () {
    final m = ArcadeModel()..start();
    expect(m.transitionDuration, ArcadeModel.arrivalHintDuration);
    reach(m, RunMode.playing);
    clearWave(m);
    expect(m.mode, RunMode.playing, reason: 'no interwave transition');
    while (m.wave < m.wavesPerLevel) {
      reach(m, RunMode.playing);
      clearWave(m);
    }
    reach(m, RunMode.playing);
    clearWave(m);
    expect(m.mode, RunMode.salvage);
    expect(m.transitionDuration, 2);
    reach(m, RunMode.levelClear);
    expect(m.transitionDuration, closeTo(2, .0001));
    reach(m, RunMode.travel);
    expect(m.transitionDuration, closeTo(4, .0001));
    m.restoreCheckpoint({'sector': 5});
    reach(m, RunMode.playing);
    final boss = m.boss!..shield = 0;
    boss
      ..core = 1
      ..door = 1;
    m.hitBoss(boss.x);
    expect(m.transitionDuration, closeTo(5.5, .0001));
  });

  test('only the last wave advances each level through clear and travel', () {
    // Spare lives: the ship stands still under hostile fire for five
    // sectors, and this test is about the flow, not survival
    // (fire-rate-tune: the three lives ran out in the carrier's approach).
    final model = ArcadeModel()
      ..start()
      ..lives = 99;
    for (var level = 1; level <= 4; level++) {
      final waveCount = level <= 2 ? 3 : 4;
      for (var wave = 1; wave <= waveCount; wave++) {
        reach(model, RunMode.playing);
        expect(model.level, level);
        expect(model.wave, wave);
        expect(
          model.demons.length,
          model.policy.rosterCount(sector: level, wave: wave, route: 0),
        );
        model.takeEvents();
        clearWave(model);
        expect(model.level, level);
        if (wave < waveCount) {
          expect(model.mode, RunMode.playing); // continuous swarm
          expect(model.wave, wave + 1);
          final events = model.takeEvents();
          expect(events, contains('wave'));
          expect(events, isNot(contains('victory')));
        } else {
          expect(model.mode, RunMode.salvage);
          reach(model, RunMode.levelClear);
          tick(model, 1.8); // cinematic-flow: level clear is 2.0 s
          expect(model.mode, RunMode.levelClear);
          expect(model.level, level);
          reach(model, RunMode.travel);
          expect(model.level, level);
          tick(model, 3.8);
          expect(model.mode, RunMode.travel);
          reach(model, RunMode.transition);
          expect(model.level, level + 1);
        }
      }
    }
    expect(model.level, 5);
    // boss-grandeur: the carrier looms under the fog while its loom wave is
    // fought, then rises (no hitbox until it is out).
    expect(model.boss, isNull);
    expect(model.looming, isTrue);
    reach(model, RunMode.playing);
    // carrier-v3: two launch waves on tour 1.
    for (var i = 0; i < 4 && model.boss == null; i++) {
      clearWave(model);
      tick(model, .5);
    }
    expect(model.wave, ArcadeModel.wavesFor(sector: 5, route: 0));
    expect(model.isBoss, isTrue);
    expect(model.boss!.fightReady, isFalse);
    tick(model, Carrier.riseSeconds + .1);
    expect(model.boss!.fightReady, isTrue);
  });

  test(
    'cinematics freeze combat and powers; pause retains transition progress',
    () {
      final model = ArcadeModel()..start();
      for (final phase in [
        RunMode.transition,
        RunMode.levelClear,
        RunMode.travel,
        RunMode.victory,
      ]) {
        model.mode = phase;
        model.transitionDuration = 4;
        model.transitionLeft = 4;
        model.invulnerable = 0;
        model.collect(Power.rapid);
        final lives = model.lives;
        final score = model.score;
        model.hitPlayer();
        final protectedBoss = Carrier(0);
        model.boss = protectedBoss;
        expect(model.hitBoss(protectedBoss.x), isFalse);
        expect(protectedBoss.shield, protectedBoss.shieldMax);
        model.boss = null;
        tick(model, .5);
        expect(model.mode, phase);
        expect(model.lives, lives);
        expect(model.score, score);
        expect(model.hasPower(Power.rapid), isTrue);
        expect(model.timeLeft(Power.rapid), 9);
        final progress = model.transitionProgress;
        expect(progress, greaterThan(0));
        final remaining = model.transitionLeft;
        expect(remaining, lessThan(4));
        model.pause();
        expect(model.mode, RunMode.paused);
        tick(model, 2);
        expect(model.transitionLeft, remaining);
        expect(model.transitionProgress, progress);
        model.resume();
        expect(model.mode, phase);
        tick(model, .5);
        expect(model.transitionLeft, lessThan(remaining));
        expect(model.transitionProgress, greaterThan(progress));
      }
    },
  );

  test(
    '72 shield hits precede gated core and victory travels to next cycle',
    () {
      final model = ArcadeModel()..start();
      model
        ..mode = RunMode.playing
        ..level = 5
        ..boss = Carrier(0)
        ..lives = 2
        ..score = 1234;
      model.collect(Power.spread);
      final boss = model.boss!;
      // carrier-hatches §A11: the shield is the hatches' pool; with
      // fire-rate-tune 0.425 × 48 over four hatches, 3 + 2 each, and the
      // core 0.55 × 16.
      expect(boss.shield, boss.shieldMax);
      expect(boss.shieldMax, 20);
      expect(boss.core, 9);
      for (var hit = 0; hit < 20; hit++) {
        expect(model.hitBoss(boss.x), isTrue);
        expect(boss.core, 9);
        expect(boss.shield, hit < 19 ? 19 - hit : boss.coreFieldMax);
      }
      // boss-challenge §2.1: the core's force field (0.3 × 48) rises with
      // the exposed door and takes every hit, door open or shut, first.
      expect(boss.shieldMax, 14);
      for (var hit = 0; hit < 14; hit++) {
        boss.door = hit.isEven ? 0 : 1;
        expect(model.hitBoss(boss.x + 60), isTrue);
        expect(boss.core, 9);
        expect(boss.shield, 13 - hit);
      }
      boss.door = 0;
      boss.sideDoorLeft = 0;
      boss.sideDoorRight = 0;
      expect(model.hitBoss(boss.x), isFalse);
      boss.door = 1;
      expect(model.hitBoss(boss.x + 30), isFalse);
      // carrier-hatches §A5: the side hatches are sealed; the core door is
      // the only opening.
      boss.sideDoorLeft = 1;
      expect(model.hitBoss(boss.x - Carrier.sideHatchOffset), isFalse);
      boss.sideDoorLeft = 0;
      for (var hit = 0; hit < 9; hit++) {
        expect(model.hitBoss(boss.x), isTrue);
      }
      expect(model.mode, RunMode.victory);
      expect(model.score, 6234);
      expect(model.lives, 3);
      expect(model.shots, isEmpty);
      expect(model.demons, isEmpty);
      model.hitPlayer();
      tick(model, 5.3);
      expect(model.mode, RunMode.victory);
      expect(model.cycle, 0);
      reach(model, RunMode.travel);
      expect(model.cycle, 0);
      tick(model, 3.8);
      expect(model.mode, RunMode.travel);
      reach(model, RunMode.transition);
      expect(model.cycle, 1);
      expect(model.level, 1);
      expect(model.wave, 1);
      expect(model.score, 6234);
      expect(model.lives, 3);
      expect(model.speed, greaterThan(1));
      expect(model.hasPower(Power.spread), isTrue);
      expect(model.timeLeft(Power.spread), 9);
    },
  );
}
