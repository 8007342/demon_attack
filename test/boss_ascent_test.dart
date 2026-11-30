import 'package:demon_attack/game/arena_camera.dart';
import 'package:demon_attack/game/ascent_deck.dart';
import 'package:demon_attack/game/boss_ascent.dart';
import 'package:demon_attack/game/boss_atlas.dart';
import 'package:demon_attack/game/boss_director.dart';
import 'package:demon_attack/game/model.dart';
import 'package:demon_attack/widgets/dev_console.dart';
import 'package:flutter_test/flutter_test.dart';

/// boss-ascent (openspec/changes/boss-ascent, tasks 1.8): the stages, the
/// ladder, the background shrink and the determinism of the prototype.
void main() {
  group('stages and ladder', () {
    test('stage 0 in the hatches, 1 + phase from the transformation', () {
      final c = Carrier(2); // tour 3: four forms
      expect(BossAscent.stageOf(c), 0);
      c.chapter = CarrierChapter.transform;
      expect(BossAscent.stageOf(c), 1, reason: 'the climb is in the beat');
      c.chapter = CarrierChapter.core;
      expect(BossAscent.stageOf(c), 1);
      // The form index comes from the core's damage.
      c.core = (c.coreMax * (1 - 2.2 / c.formCount)).floor();
      expect(c.phase, 2);
      expect(BossAscent.stageOf(c), BossAscent.topStage, reason: 'capped');
      expect(BossAscent.stageOf(c, top: 4), 3, reason: 'full feature');
      expect(BossAscent.stageOf(c, top: 1), 1);
    });

    test('the ladder climbs, shrinks, thickens and darkens monotonically', () {
      const l = BossAscent.ladder;
      expect(l, hasLength(5));
      expect(l.first.altitude, isNull, reason: "stage 0 is today's");
      expect(l.first.groundScale, 1);
      for (var k = 1; k < l.length; k++) {
        if (k > 1) expect(l[k].altitude!, greaterThan(l[k - 1].altitude!));
        expect(l[k].groundScale, lessThan(l[k - 1].groundScale));
        expect(l[k].coverage, greaterThan(l[k - 1].coverage));
        expect(l[k].grade, greaterThan(l[k - 1].grade));
      }
      expect([for (final s in l.skip(1)) s.altitude], [2.4, 3.4, 4.6, 6.0]);
      expect(BossAscent.maxAltitude, 2.4, reason: 'the prototype: stage 1');
    });

    test('the form ladder grows within a set and stays at its top', () {
      expect(BossAscent.nextHull('carrier1-thorn'), 'carrier2-thorn');
      expect(BossAscent.nextHull('carrier2-thorn'), 'carrier5-thorn');
      expect(BossAscent.nextHull('carrier5-thorn'), isNull);
      expect(BossAscent.nextHull('carrier1-lattice'), 'carrier3-lattice');
      expect(BossAscent.nextHull('carrier1-shroud'), 'carrier4-shroud');
      expect(BossAscent.nextHull('carrier4-shroud'), isNull);
      expect(BossAscent.nextHull('nonsense'), isNull);
      expect(BossAscent.routeOf('carrier2-thorn'), 1);
      expect(BossAscent.routeOf('carrier5-thorn'), 4);
      expect(
        ascentPackedHulls(),
        BossHeroAtlas.hulls.keys.toSet(),
        reason: 'every packed hull is on a form ladder',
      );
    });
  });

  group('background camera', () {
    test('the shrink is uniform about the nadir; 1 and 0 are today', () {
      final cam = ArenaCamera();
      expect(cam.identity, isTrue);
      const p = Offset(260, ArenaCamera.warRow + 50);
      final before = cam.backgroundPoint(p);
      cam
        ..groundScale = .62
        ..nadirPull = 1;
      expect(cam.identity, isFalse);
      final anchor = cam.backgroundPoint(const Offset(180, ArenaCamera.warRow));
      expect(anchor.dx, closeTo(ArenaCamera.nadir.dx, 1e-9));
      expect(anchor.dy, closeTo(ArenaCamera.nadir.dy, 1e-9));
      final q = cam.backgroundPoint(p) - anchor;
      expect(q.dx, closeTo(.62 * 80, 1e-9), reason: 'x shrinks');
      expect(q.dy, closeTo(.62 * 50, 1e-9), reason: 'y shrinks alike');
      // With the altitude's stretch the shrink applies after it.
      cam.altitude = 2.4;
      final a2 = cam.backgroundPoint(const Offset(180, ArenaCamera.warRow));
      final q2 = cam.backgroundPoint(p) - a2;
      expect(a2.dy, closeTo(ArenaCamera.nadir.dy, 1e-9));
      expect(q2.dx, closeTo(.62 * 80, 1e-9));
      expect(q2.dy, closeTo(.62 * 2.4 * 50, 1e-9));
      cam.reset();
      expect(cam.identity, isTrue);
      expect(cam.backgroundPoint(p), before);
    });

    test('the gameplay matrix never sees the ascent', () {
      final cam = ArenaCamera()..zoom = .7;
      final m0 = cam.gameplayMatrix;
      cam
        ..groundScale = .5
        ..nadirPull = 1
        ..altitude = 2.4;
      expect(cam.gameplayMatrix, m0);
    });
  });

  group('state', () {
    Carrier inTransform() => Carrier(0)
      ..chapter = CarrierChapter.transform
      ..transformT = 0;

    test('the spring climbs to stage 1 within the 3.5 s beat', () {
      final s = AscentState();
      final c = Carrier(0);
      s.update(1 / 60, carrier: c, base: 1.39, reduced: false);
      expect(s.altitude, 1.39);
      expect(s.groundScale, 1);
      expect(s.coverage, 0);
      final t = inTransform();
      var last = s.altitude;
      for (var f = 0; f < 210; f++) {
        t.transformT += 1 / 60;
        s.update(1 / 60, carrier: t, base: 1.39, reduced: false);
        expect(s.altitude, greaterThanOrEqualTo(last - 1e-9));
        last = s.altitude;
      }
      expect(s.stage, 1);
      expect(s.progress, greaterThan(.85));
      expect(s.groundScale, lessThan(.7));
      expect(s.coverage, greaterThan(.38));
      expect(s.grade, greaterThan(.25));
      expect(s.swapped, isTrue);
      expect(s.swap, 1);
    });

    test('reduced: a 1 s ramp and no flash; the crossfade stays', () {
      final s = AscentState();
      s.update(1 / 60, carrier: Carrier(0), base: 1.39, reduced: true);
      final t = inTransform();
      var flash = 0.0;
      double? swapHalf;
      for (var f = 0; f < 90; f++) {
        t.transformT += 1 / 60;
        s.update(1 / 60, carrier: t, base: 1.39, reduced: true);
        flash = flash > s.flash ? flash : s.flash;
        if (swapHalf == null && s.swap >= .5) swapHalf = t.transformT;
      }
      expect(s.altitude, closeTo(2.4, 1e-6), reason: 'about 1 s');
      expect(flash, 0);
      expect(swapHalf, closeTo(BossAscent.swapAt + .5, .05));
    });

    test('the flash peaks at the swap point; the swap follows it', () {
      final s = AscentState();
      final t = inTransform();
      var peak = 0.0, peakAt = 0.0;
      for (var f = 0; f < 120; f++) {
        t.transformT += 1 / 60;
        s.update(1 / 60, carrier: t, base: 1.39, reduced: false);
        if (s.flash > peak) {
          peak = s.flash;
          peakAt = t.transformT;
        }
        if (t.transformT < BossAscent.swapAt) expect(s.swap, 0);
      }
      expect(peak, greaterThan(.95));
      expect(peakAt, closeTo(BossAscent.swapAt, 1 / 30));
    });
  });

  group('determinism', () {
    /// One seeded console Boss Fight (decay on, through the transformation
    /// and into the core), stepped with the director; returns the raw
    /// events, the game events with their data, the model's state and the
    /// director's gameplay zoom per second.
    (List<String>, List<String>, String, List<double>, BossDirector) fight({
      required bool ascent,
    }) {
      final m = ArcadeModel(seed: 7);
      ConsoleStart.bossFight(
        options: BossFightOptions(decay: true, ascent: ascent),
      ).applyTo(m);
      final d = BossDirector(seed: m.seed)..ascent = ascent;
      final raw = <String>[], named = <String>[];
      final zooms = <double>[];
      for (var f = 0; f < 60 * 40; f++) {
        m.invulnerable = 5;
        m.update(1 / 60);
        d.update(m, 1 / 60, carrier: true);
        raw.addAll(m.takeEvents());
        named.addAll(m.takeGameEvents().map((e) => '${e.name} ${e.data}'));
        if (f % 60 == 0) zooms.add(d.camera.zoom);
        if (m.boss == null) break;
      }
      final b = m.boss;
      final state = [
        m.score,
        m.lives,
        m.shipX.toStringAsFixed(6),
        m.levelClock.toStringAsFixed(6),
        m.demons.length,
        for (final x in m.demons) '${x.x.toStringAsFixed(4)},${x.y}',
        m.ground.units.length,
        m.ground.missiles.length,
        if (b != null) ...[
          b.chapter,
          b.phase,
          b.shield,
          b.core,
          b.x.toStringAsFixed(6),
          b.y.toStringAsFixed(6),
        ],
      ].join('|');
      return (raw, named, state, zooms, d);
    }

    test('the event log and model state are the same with it on and off', () {
      final (rawOff, namedOff, stateOff, zoomOff, dOff) = fight(ascent: false);
      final (rawOn, namedOn, stateOn, zoomOn, dOn) = fight(ascent: true);
      expect(
        namedOn.any((e) => e.startsWith(GameEventNames.bossTransform)),
        isTrue,
        reason: 'the fight went through the transformation',
      );
      expect(dOn.ascending, isTrue);
      expect(dOn.ascentState.stage, 1);
      expect(dOn.camera.groundScale, lessThan(.75), reason: 'it climbed');
      expect(dOff.ascending, isFalse);
      expect(dOff.camera.groundScale, 1);
      expect(rawOn, rawOff);
      expect(namedOn, namedOff);
      expect(stateOn, stateOff);
      expect(zoomOn, zoomOff, reason: 'the gameplay zoom is untouched');
      expect(dOn.altitude, dOff.altitude, reason: "the director's own");
    });

    test('the campaign never climbs: not a Boss Fight, no ascent', () {
      final m = ArcadeModel(seed: 3)
        ..startAt(sector: 5, route: 0, wave: null, console: true);
      final d = BossDirector(seed: m.seed)..ascent = true;
      for (var f = 0; f < 60 * 12; f++) {
        m.invulnerable = 5;
        m.update(1 / 60);
        d.update(m, 1 / 60, carrier: true);
      }
      expect(m.bossFight, isFalse);
      expect(d.ascending, isFalse);
      expect(d.camera.groundScale, 1);
      expect(d.camera.nadirPull, 0);
    });

    test('the console option defaults off and reaches the options', () {
      expect(const BossFightOptions().ascent, isFalse);
      final s = ConsoleStart.bossFight(
        options: const BossFightOptions(ascent: true),
      );
      expect(s.bossFight!.ascent, isTrue);
      final a = ArcadeModel(seed: 5), b = ArcadeModel(seed: 5);
      s.applyTo(a);
      ConsoleStart.bossFight().applyTo(b);
      expect(a.takeEvents(), b.takeEvents(), reason: 'the model never sees it');
      expect(a.runSeed, b.runSeed);
    });
  });
}
