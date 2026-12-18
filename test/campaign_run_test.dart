import 'package:demon_attack/game/model.dart';
import 'package:flutter_test/flutter_test.dart';

void advance(ArcadeModel m, double seconds) {
  for (var i = 0; i < (seconds * 60).ceil(); i++) {
    m.update(1 / 60);
  }
}

void until(ArcadeModel m, RunMode mode) {
  for (var i = 0; i < 1200 && m.mode != mode; i++) {
    m.update(1 / 60);
  }
  expect(m.mode, mode);
}

void defeatRoster(ArcadeModel m) {
  final wave = m.wave;
  for (var frame = 0; frame < 2400 && m.combat && m.wave == wave; frame++) {
    for (final d in List<Demon>.of(m.demons)) {
      if (d.entering) continue;
      for (var guard = 0; guard < 1000 && m.demons.contains(d); guard++) {
        m.hitDemon(d);
      }
    }
    m.update(1 / 60);
  }
  // Continuous swarm: the next wave of a sector streams in while combat
  // goes on; the last wave of a sector still ends combat (salvage).
  expect(
    !m.combat || m.wave != wave,
    isTrue,
    reason: 'all finite flocks must clear the wave',
  );
}

void main() {
  for (final difficulty in Difficulty.values) {
    test(
      'five complete routes in ${difficulty.name} end with five rewards',
      () {
        final m = ArcadeModel(seed: 1982)..start(difficulty: difficulty);
        var previousScore = 0;
        var totalWaves = 0;
        for (var route = 0; route < 5; route++) {
          expect(m.cycle, route);
          while (m.level < 5) {
            until(m, RunMode.playing);
            if (m.level == 5) break;
            totalWaves++;
            expect(m.demons.length, lessThanOrEqualTo(36));
            expect(m.demons.every((d) => d.homeY <= 284), isTrue);
            expect(
              m.demons.where((d) => d.isLarge).length,
              lessThanOrEqualTo(1),
            );
            // Exercise actual attacks and motion before clearing each roster.
            m.invulnerable = 100;
            advance(m, 4);
            expect(
              m.shots.where((s) => s.hostile).length,
              lessThanOrEqualTo(120),
            );
            defeatRoster(m);
          }
          until(m, RunMode.playing);
          // boss-grandeur: the loom waves first, then the carrier rises.
          while (m.boss == null && m.combat) {
            m.invulnerable = 100;
            defeatRoster(m);
          }
          final boss = m.boss!;
          advance(m, Carrier.riseSeconds + .1);
          expect(boss.fightReady, isTrue);
          // carrier-hatches §A11: the hatches' pool and the core's share.
          expect(
            boss.shieldMax,
            lessThanOrEqualTo(m.policy.bossShieldForRoute(route)),
          );
          expect(
            boss.coreMax,
            lessThanOrEqualTo(m.policy.bossCoreForRoute(route)),
          );
          m.invulnerable = 100;
          advance(m, 4);
          expect(
            m.shots.where((s) => s.hostile).length,
            lessThanOrEqualTo(120),
          );
          m.collect(Power.rapid);
          final lives = m.lives;
          for (var guard = 0; guard < 100000 && boss.shield > 0; guard++) {
            m.hitBoss(boss.x);
          }
          boss.door = 1;
          for (var guard = 0; guard < 100000 && m.boss != null; guard++) {
            m.hitBoss(boss.x);
          }
          expect(m.mode, RunMode.victory);
          expect(m.lives, lives + 1);
          expect(m.medals, route + 1);
          expect(m.wreckBoss, same(boss));
          expect(m.score, greaterThan(previousScore));
          previousScore = m.score;
          final kills = m.kills;
          final time = m.activeMilliseconds;
          m.pause();
          advance(m, 1);
          m.resume();
          expect(m.lives, lives + 1);
          expect(m.hitBoss(boss.x), isFalse);
          expect(m.activeMilliseconds, time);
          if (route < 4) {
            until(m, RunMode.travel);
            until(m, RunMode.transition);
            expect(m.level, 1);
            expect(m.wave, 1);
            expect(m.score, previousScore);
            expect(m.kills, kills);
            expect(m.timeLeft(Power.rapid), 9);
            expect(m.activeMilliseconds, time);
          } else {
            until(m, RunMode.completed);
            expect(m.remainingLives, lives + 1);
            expect(m.cycle, 4);
            expect(m.medals, 5);
            expect(m.takeEvents().where((e) => e == 'completed').length, 1);
            advance(m, 30);
            expect(m.mode, RunMode.completed);
            expect(m.activeMilliseconds, time);
            expect(m.lives, lives + 1);
          }
        }
        // --- encouragement drop: the weighted power selection and Large Fleet
        // Supply crate change the random draw pattern, shifting the wave count.
        // Easy has a different draw pattern than Normal/Hard.
        final expectedWaves = difficulty == Difficulty.easy ? 105 : 106;
        expect(totalWaves, expectedWaves);
      },
    );
  }
  test('interwave and final salvage allow protected piloting and pickup collection', () {
    final m = ArcadeModel()..start();
    until(m, RunMode.playing);
    defeatRoster(m);
    // Continuous swarm: the next wave streams in, combat goes on.
    expect(m.mode, RunMode.playing);
    expect(m.canPilot, isTrue);
    m.pickups.clear();
    m.pickups.add(Pickup(250, 445, Power.spread));
    m.moveTo(250);
    advance(m, .4);
    expect(m.shipX, 250);
    expect(m.hasPower(Power.spread), isTrue);
    final duration = m.timeLeft(Power.spread);
    advance(m, .3);
    expect(m.timeLeft(Power.spread), lessThan(duration)); // combat goes on
    until(m, RunMode.playing);
    while (m.wave < m.wavesPerLevel) {
      defeatRoster(m);
      until(m, RunMode.playing);
    }
    defeatRoster(m);
    expect(m.mode, RunMode.salvage);
    m.pickups.clear();
    m.pickups.add(Pickup(150, 220, Power.shield));
    m.moveTo(150);
    m.invulnerable = 0;
    m.hitPlayer();
    expect(m.lives, 3);
    advance(m, 1.7);
    expect(m.mode, RunMode.salvage);
    expect(m.hasPower(Power.shield), isTrue);
    expect(m.shots, isEmpty);
    final progress = m.transitionProgress;
    m.pause();
    expect(m.canPilot, isFalse);
    final ship = m.shipX;
    m.moveTo(300);
    advance(m, 3);
    expect(m.shipX, ship);
    expect(m.transitionProgress, progress);
    m.resume();
    until(m, RunMode.levelClear);
    expect(m.pickups, isEmpty);
  });
  test(
    'final route caps waves density health and speed while elites attack',
    () {
      final m = ArcadeModel()..start();
      m.cycle = 4;
      until(m, RunMode.playing);
      defeatRoster(m);
      until(m, RunMode.playing);
      // Continuous swarm: wave 2 streams in; let its skeins land.
      m.invulnerable = 100;
      for (var i = 0; i < 60 * 20 && m.demons.any((d) => d.entering); i++) {
        m.update(1 / 60);
        m.shots.removeWhere((s) => !s.hostile); // nobody shoots meanwhile
      }
      expect(m.wavesPerLevel, 6);
      expect(m.demons.length, lessThanOrEqualTo(30));
      expect(m.speed, 1.16);
      expect(m.demons.every((d) => d.maxHp <= 5), isTrue);
      expect(m.demons.any((d) => d.maxHp == 4), isTrue);
      final elite = m.demons.firstWhere((d) => d.elite);
      bool busy() =>
          elite.divePrep > 0 ||
          elite.telegraph > 0 ||
          elite.dive > 0 ||
          elite.entering;
      for (var i = 0; i < 60 * 20 && busy(); i++) {
        m.update(1 / 60);
        m.shots.removeWhere((s) => !s.hostile);
      }
      elite.attackLeft = .01;
      m.shots.clear();
      m.update(1 / 60);
      expect(m.shots.where((s) => s.hostile).length, greaterThanOrEqualTo(3));
      expect(elite.divePrep, greaterThan(0));
      advance(m, ArcadeModel.divePrepBeat + 1 / 60);
      expect(elite.telegraph, greaterThan(.55 - 3 / 60));
      final sampled = elite.targetX;
      m.moveTo(300);
      advance(m, .2);
      expect(elite.targetX, sampled);
      m.hitDemon(elite);
      expect(elite.moltStage, 1);
      m.shots.addAll(
        List.generate(120, (i) => Shot(20, 10, 0, 0, hostile: true)),
      );
      elite.attackLeft = .01;
      final count = m.shots.where((s) => s.hostile).length;
      m.update(1 / 60);
      expect(m.shots.where((s) => s.hostile).length, lessThanOrEqualTo(count));
    },
  );
}
