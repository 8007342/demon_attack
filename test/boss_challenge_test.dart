import 'package:demon_attack/game/model.dart';
import 'package:flutter_test/flutter_test.dart';

/// boss-challenge (openspec/changes/boss-challenge): the carrier made harder
/// again on purpose: the core's force field restored, the core door hit only
/// when clearly open, smaller hatch targets, and fewer, relaxed flocks.
void main() {
  ArcadeModel fight({int route = 0, int seed = 4}) {
    final m = ArcadeModel(seed: seed)..startAt(sector: 5, route: route);
    for (var g = 0; g < 60 * 240; g++) {
      final b = m.boss;
      if (b != null && b.fightReady && m.combat) break;
      m.invulnerable = 2;
      for (final d in List.of(m.demons)) {
        if (!d.entering) m.hitDemon(d, damage: 99);
      }
      m.update(1 / 60);
    }
    expect(m.boss?.fightReady, isTrue);
    return m;
  }

  /// Destroys every upper hatch and steps through the fall and the
  /// transformation into the core chapter (bounded).
  void toCore(ArcadeModel m) {
    final b = m.boss!;
    for (var i = 0; i < 2000 && b.vulnerableTier != null; i++) {
      for (final (k, h) in b.hatches.indexed) {
        if (!h.destroyed) m.hitHatch(k, damage: 3);
      }
    }
    for (var f = 0; f < 60 * 10 && b.chapter != CarrierChapter.core; f++) {
      m.invulnerable = 2;
      m.update(1 / 60);
    }
    expect(b.chapter, CarrierChapter.core);
  }

  test('the core field: its HP per tour and difficulty, in order', () {
    for (var r = 0; r < 5; r++) {
      final hp = [for (final d in Difficulty.values) Carrier(r, difficulty: d)];
      for (final (i, b) in hp.indexed) {
        final shield = DifficultyPolicy(Difficulty.values[i])
            .bossShieldForRoute(r);
        expect(
          b.coreFieldMax,
          (CarrierHatches.coreFieldShares[i] * shield).round(),
        );
        // The hatch chapter's shield is the hatches' pool.
        expect(b.shieldMax, b.hatchPoolMax);
        expect(b.coreFieldUp, isFalse);
      }
      expect(hp[0].coreFieldMax, lessThan(hp[1].coreFieldMax));
      expect(hp[2].coreFieldMax, greaterThanOrEqualTo(hp[1].coreFieldMax));
    }
  });

  test('the field rises with the core door and must break first', () {
    final m = fight();
    final b = m.boss!;
    final core = b.core;
    toCore(m);
    expect(b.shield, b.coreFieldMax);
    expect(b.shieldMax, b.coreFieldMax);
    expect(b.coreFieldUp, isTrue);
    m.takeGameEvents();
    // A real shot meets the field's lip, far from the door, open or shut.
    b.door = 1;
    final before = b.shield;
    final shot = Shot(b.x + 80, b.y + 140, 0, -ArcadeModel.shotSpeed);
    m.shots
      ..clear()
      ..add(shot);
    for (var f = 0; f < 60 && b.shield == before; f++) {
      m.shots.removeWhere((s) => s != shot); // only this shot
      m.invulnerable = 2;
      m.update(1 / 60);
    }
    expect(b.shield, before - 1);
    expect(b.core, core);
    // The rest of it through the direct-damage API; the core stays whole.
    final events = <GameEvent>[];
    for (var i = 0; i < 400 && b.shield > 0; i++) {
      b.door = 1;
      expect(m.hitBoss(b.x), isTrue);
      events.addAll(m.takeGameEvents());
    }
    expect(b.shield, 0);
    expect(b.core, core);
    expect(b.coreFieldUp, isFalse);
    // Its break is the core door's own field-down (the glass stinger), not
    // a second shield-down: those belong to the hatch chapter.
    final down = events.where(
      (e) => e.name == GameEventNames.bossHatchFieldDown,
    );
    expect(down, hasLength(1));
    expect(down.single.data['hatch'], 'core');
    expect(
      events.where((e) => e.name == GameEventNames.bossShieldDown),
      isEmpty,
    );
    expect(
      events.where((e) => e.name == GameEventNames.bossShieldFailing),
      isEmpty,
    );
    // Then the door, only when clearly open.
    b.door = .59;
    expect(m.hitBoss(b.x), isFalse);
    b.door = .6;
    expect(m.hitBoss(b.x), isTrue);
    expect(b.core, core - 1);
  });

  test('the core door: from 0.6 open, 14 × its openness', () {
    expect(CarrierHatches.coreOpenAt, .6);
    expect(CarrierHatches.coreWindow, 14);
    final m = ArcadeModel(seed: 3)..start();
    m.mode = RunMode.playing;
    final b = Carrier(2)..shield = 0;
    m.boss = b;
    final core = b.core;
    b.door = .5;
    expect(m.hitBoss(b.x), isFalse);
    b.door = .8;
    expect(m.hitBoss(b.x + 14 * .8 + 1), isFalse);
    expect(m.hitBoss(b.x + 14 * .8 - 1), isTrue);
    expect(b.core, core - 1);
  });

  test('smaller hatches: a shot 20 units off sparks, 14 units off hits', () {
    expect(CarrierHatches.fieldRadius, 18);
    expect(CarrierHatches.hullRadius, 12);
    for (final (off, hits) in [(22.0, false), (14.0, true)]) {
      final m = fight();
      final b = m.boss!;
      m.shots.clear();
      m.deflects.clear();
      final h = b.vulnerableHatches.first;
      final before = b.shield;
      final row = b.y + h.hatch.y;
      final shot = Shot(
        b.x + h.hatch.x + off,
        row + 30,
        0,
        -ArcadeModel.shotSpeed,
      );
      m.shots.add(shot);
      for (var f = 0; f < 20 && b.shield == before && m.deflects.isEmpty; f++) {
        m.shots.removeWhere((s) => s != shot); // only this shot
        m.update(1 / 60);
      }
      expect(b.shield < before, hits, reason: 'offset $off');
      expect(m.deflects.isNotEmpty, !hits, reason: 'offset $off');
    }
  });

  test('fewer flocks: the fight interval is 1.35 × carrier-v3\'s', () {
    expect(CarrierHatches.flockSpacing, 1.35);
    expect(ArcadeModel.fightFlockSpacing(0, 0), closeTo(5.6 * 1.35, 1e-9));
    expect(ArcadeModel.fightFlockSpacing(3, 4), closeTo(3.25 * 1.35, 1e-9));
    expect(ArcadeModel.fightFlockSpacing(3, 9), closeTo(2.4 * 1.35, 1e-9));
  });

  test('a relax beat after a hatch falls and after the core field breaks', () {
    final m = fight();
    final b = m.boss!;
    expect(m.fightRelaxLeft, 0);
    final h = b.vulnerableHatches.first;
    final i = b.hatches.indexOf(h);
    for (var k = 0; k < 400 && !h.destroyed; k++) {
      m.hitHatch(i, damage: 2);
    }
    expect(m.fightRelaxLeft, CarrierHatches.relaxSeconds);
    for (var f = 0; f < 60 * 4; f++) {
      m.shots.removeWhere((s) => !s.hostile); // no other hatch falls
      m.invulnerable = 2;
      m.update(1 / 60);
    }
    expect(m.fightRelaxLeft, 0);
    toCore(m);
    for (var k = 0; k < 400 && b.shield > 0; k++) {
      m.hitBoss(b.x);
    }
    expect(m.fightRelaxLeft, CarrierHatches.relaxSeconds);
  });

  test('after a hatch falls, no hatch telegraphs for 3 s', () {
    final m = fight(route: 4, seed: 7);
    final b = m.boss!;
    // Wait for a flock to leave: then no hatch is telegraphing.
    var launched = false;
    m.takeGameEvents();
    for (var f = 0; f < 60 * 30 && !launched; f++) {
      m.shots.removeWhere((s) => !s.hostile);
      m.invulnerable = 2;
      m.update(1 / 60);
      launched = m.takeGameEvents().any(
        (e) => e.name == GameEventNames.bossLaunch,
      );
    }
    expect(launched, isTrue);
    final h = b.vulnerableHatches.first;
    final i = b.hatches.indexOf(h);
    for (var k = 0; k < 400 && !h.destroyed; k++) {
      m.hitHatch(i, damage: 3);
    }
    m.takeGameEvents();
    final names = <String>[];
    for (var f = 0; f < 60 * 3 - 2; f++) {
      m.shots.removeWhere((s) => !s.hostile);
      m.invulnerable = 2;
      m.update(1 / 60);
      names.addAll(m.takeGameEvents().map((e) => e.name));
    }
    expect(names, isNot(contains(GameEventNames.bossHatchTelegraph)));
  });
}
