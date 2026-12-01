import 'package:demon_attack/game/boss_atlas.dart';
import 'package:demon_attack/game/boss_debris.dart';
import 'package:demon_attack/game/boss_grammar.dart';
import 'package:demon_attack/game/boss_readability.dart';
import 'package:demon_attack/game/boss_rig_parts.dart';
import 'package:demon_attack/game/model.dart';
import 'package:demon_attack/main.dart';
import 'package:demon_attack/widgets/dev_console.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// boss-fight-console: the /console Boss Fight (start, finish, the
/// readability cues, immune hits and the debris release order).
void main() {
  /// Steps [m] with the ship protected, collecting raw and game events,
  /// until [until] or [seconds] of model time.
  (List<String>, List<String>) run(
    ArcadeModel m, {
    required bool Function() until,
    double seconds = 120,
    bool protect = true,
  }) {
    final raw = <String>[], named = <String>[];
    for (var f = 0; f < seconds * 60 && !until(); f++) {
      if (protect) m.invulnerable = 5;
      m.update(1 / 60);
      raw.addAll(m.takeEvents());
      named.addAll(m.takeGameEvents().map((e) => e.name));
    }
    return (raw, named);
  }

  group('start', () {
    test(
      'every run and difficulty: the carrier at once, 20 lives, unranked',
      () {
        for (var route = 0; route < 5; route++) {
          for (final d in Difficulty.values) {
            final m = ArcadeModel(seed: 7);
            ConsoleStart.bossFight(difficulty: d, route: route).applyTo(m);
            expect(m.bossFight, isTrue);
            expect(m.lives, ArcadeModel.bossFightLives);
            expect(m.lives, 20);
            expect(m.ranked, isFalse);
            expect(m.difficulty, d);
            expect(m.cycle, route);
            expect(m.level, 5);
            expect(m.looming, isFalse, reason: 'no loom, no approach');
            expect(m.wave, m.wavesPerLevel);
            expect(m.boss, isNotNull);
            expect(m.boss!.emerge, 0, reason: 'it closes, as in a real fight');
            expect(m.demons, isEmpty, reason: 'no launch waves');
            expect(m.consoleDecay, isFalse);
            expect(m.runModifierIds, isEmpty);
            expect(m.takeEvents(), contains('boss'));
            expect(
              m.takeGameEvents().map((e) => e.name),
              contains(GameEventNames.bossRise),
            );
          }
        }
      },
    );

    test('the carrier closes and is fought; the decay option is kept', () {
      final m = ArcadeModel(seed: 7);
      ConsoleStart.bossFight(
        route: 2,
        options: const BossFightOptions(decay: true),
      ).applyTo(m);
      expect(m.consoleDecay, isTrue);
      run(m, until: () => m.boss?.fightReady ?? false, seconds: 15);
      expect(m.boss!.fightReady, isTrue);
      expect(m.combat, isTrue);
    });

    test('the SET picks the live carrier of the run', () {
      final packed = BossHeroAtlas.hulls.keys.toSet();
      for (var route = 0; route < 5; route++) {
        final sets = BossFightOptions.setsOf(route);
        expect(sets, isNotEmpty);
        for (var i = 0; i < sets.length; i++) {
          final m = ArcadeModel(seed: 1);
          ConsoleStart.bossFight(
            route: route,
            options: BossFightOptions(set: i),
          ).applyTo(m);
          final hull = BossGrammar.forRun(
            route: route,
            variant: m.bossVariant,
            packed: packed,
          ).hull;
          expect(hull, sets[i], reason: 'run ${route + 1} set $i');
          expect(m.runModifierIds, isEmpty);
        }
      }
      expect(BossFightOptions.setLabel(0, 0), isNotEmpty);
    });

    test('a later start clears the Boss Fight', () {
      final m = ArcadeModel(seed: 2);
      ConsoleStart.bossFight().applyTo(m);
      m.start();
      expect(m.bossFight, isFalse);
      expect(m.bossFightResult, isNull);
      expect(m.ranked, isTrue);
    });
  });

  group('finish', () {
    test('the carrier destroyed: the victory scene, then back (no travel)', () {
      for (final route in [0, 4]) {
        final m = ArcadeModel(seed: 5);
        ConsoleStart.bossFight(
          route: route,
          options: const BossFightOptions(decay: true),
        ).applyTo(m);
        final (raw, named) = run(
          m,
          until: () => m.mode == RunMode.completed,
          seconds: 180,
        );
        expect(m.mode, RunMode.completed, reason: 'route $route');
        expect(m.bossFightResult, BossFightResult.won);
        expect(raw, containsAll(['victory', 'bossDefeated']));
        expect(raw, isNot(contains('travel')));
        expect(raw, isNot(contains('completed')));
        // The music's and radio's events, as in a real fight.
        for (final n in [
          GameEventNames.bossRise,
          GameEventNames.bossShieldDown,
          GameEventNames.bossTransform,
          GameEventNames.bossCoreExposed,
          GameEventNames.bossCollapseStart,
          GameEventNames.bossWreckFalls,
          GameEventNames.bossCollapseEnd,
        ]) {
          expect(named, contains(n), reason: '$n, route $route');
        }
        expect(
          named.indexOf(GameEventNames.bossCollapseStart),
          lessThan(named.indexOf(GameEventNames.bossCollapseEnd)),
        );
      }
    });

    test('a skipped victory ends the fight too', () {
      final m = ArcadeModel(seed: 5);
      ConsoleStart.bossFight(options: const BossFightOptions(decay: true))
          .applyTo(m);
      run(m, until: () => m.mode == RunMode.victory, seconds: 180);
      expect(m.mode, RunMode.victory);
      expect(m.skipTransition(), isTrue);
      expect(m.mode, RunMode.completed);
      expect(m.bossFightResult, BossFightResult.won);
      expect(m.level, 5, reason: 'never the next route');
    });

    test('the last ship lost: the defeat, then back', () {
      final m = ArcadeModel(seed: 5);
      ConsoleStart.bossFight().applyTo(m);
      run(m, until: () => m.boss?.fightReady ?? false, seconds: 15);
      m
        ..lives = 1
        ..invulnerable = 0;
      m.hitPlayer();
      expect(m.mode, RunMode.gameOver);
      final (raw, _) = run(
        m,
        until: () => !m.defeatActive,
        seconds: 10,
        protect: false,
      );
      expect(raw, contains('gameover'));
      expect(m.bossFightResult, BossFightResult.lost);
    });
  });

  group('readability', () {
    test('hatches, the transformation and the core door', () {
      final m = ArcadeModel(seed: 3);
      ConsoleStart.bossFight(route: 1).applyTo(m);
      expect(BossReadability.of(m.boss), isEmpty, reason: 'still closing');
      run(m, until: () => m.boss?.fightReady ?? false, seconds: 15);
      final b = m.boss!;
      var cues = BossReadability.of(b);
      expect(cues, isNotEmpty);
      expect(
        cues.every((t) => t.live && t.kind == BossTargetKind.field),
        isTrue,
      );
      expect(cues.length, b.vulnerableHatches.length);
      // Every hatch destroyed: the transformation is immune.
      for (var i = 0; i < 8; i++) {
        m.consoleDecayNow(); // bounded: one tier per call
      }
      // consoleDecayNow destroys hatches; the fall then the transform run
      // on the clock.
      run(m, until: () => b.chapter == CarrierChapter.transform, seconds: 5);
      cues = BossReadability.of(b);
      expect(cues.single.kind, BossTargetKind.immune);
      expect(cues.single.live, isFalse);
      run(m, until: () => b.chapter == CarrierChapter.core, seconds: 6);
      b.door = 0;
      expect(BossReadability.of(b).single.live, isFalse);
      b.door = 1;
      expect(BossReadability.of(b).single.kind, BossTargetKind.core);
      expect(BossReadability.of(b).single.live, isTrue);
    });

    test('a shot on the armour band sparks and pings (bossImmune)', () {
      final m = ArcadeModel(seed: 3);
      ConsoleStart.bossFight().applyTo(m);
      run(m, until: () => m.boss?.fightReady ?? false, seconds: 15);
      m.takeEvents();
      final b = m.boss!;
      final row = b.y + b.vulnerableHatches.first.hatch.y;
      m.deflects.clear();
      m.shots.add(Shot(b.x, row + 4, 0, -ArcadeModel.shotSpeed));
      m.invulnerable = 5;
      m.update(1 / 60);
      expect(m.deflects.where((d) => d.carrier), isNotEmpty);
      expect(m.takeEvents(), contains(GameEventNames.bossImmune));
    });
  });

  group('debris', () {
    /// The decay events of a fast-decay fight on [route].
    List<GameEvent> fight(int route) {
      final m = ArcadeModel(seed: 9);
      ConsoleStart.bossFight(
        route: route,
        options: const BossFightOptions(decay: true),
      ).applyTo(m);
      final out = <GameEvent>[];
      for (var f = 0; f < 60 * 180 && m.mode != RunMode.completed; f++) {
        m.invulnerable = 5;
        m.update(1 / 60);
        m.takeEvents();
        out.addAll(m.takeGameEvents());
      }
      expect(m.mode, RunMode.completed);
      return out;
    }

    void checkOrder(BossDebrisCatalogue catalogue, List<GameEvent> events) {
      final planner = BossDebrisPlanner(catalogue);
      final order = <BossDebrisPart>[];
      for (final e in events) {
        order.addAll(planner.onEvent(e.name, e.data).map((r) => r.part));
      }
      final ids = order.map((p) => p.id).toList();
      expect(ids.toSet().length, ids.length, reason: 'each part falls once');
      expect(
        ids.toSet(),
        catalogue.parts.map((p) => p.id).toSet(),
        reason: 'everything has fallen by the collapse end',
      );
      int first(BossDebrisStage s) => order.indexWhere((p) => p.stage == s);
      int last(BossDebrisStage s) => order.lastIndexWhere((p) => p.stage == s);
      final plates = [BossDebrisStage.armour, BossDebrisStage.module];
      expect(
        last(BossDebrisStage.hatch),
        lessThan(first(BossDebrisStage.shield)),
      );
      for (final s in plates) {
        if (first(s) < 0) continue;
        expect(last(BossDebrisStage.shield), lessThan(first(s)));
        expect(last(s), lessThan(first(BossDebrisStage.collapse)));
      }
      // The hatches fall in the order they were destroyed (top tier first).
      final drops = [
        for (final e in events)
          if (e.name == GameEventNames.bossHatchDrop) e.data['hatch'],
      ];
      final hatchOrder = [
        for (final p in order)
          if (p.stage == BossDebrisStage.hatch && p.id.endsWith(':a')) p.key,
      ];
      expect(hatchOrder, drops);
    }

    test('release order follows the fight (crops at the slot anchors)', () {
      for (final route in [0, 2, 4]) {
        checkOrder(BossDebrisCatalogue.crops(route), fight(route));
      }
    });

    test('release order with the live carrier\'s modules', () {
      final hull = BossHeroAtlas.hulls[BossFightOptions.hullOf(4, 0)]!;
      // The module rects as the layer reads them (a stand-in per module:
      // the test only needs ids and slots).
      final modules = <BossModuleRect>[
        for (final (i, m) in hull.modules.indexed)
          if (!m.id.startsWith('gate'))
            (
              id: m.id,
              slot: m.module.split('.').first,
              rect: (left: -40.0 + i, top: -30.0, width: 80.0, height: 60.0),
            ),
      ];
      final c = BossDebrisCatalogue.crops(4, modules: modules);
      expect(
        c.parts.where((p) => p.stage == BossDebrisStage.collapse).length,
        modules
            .where((m) => BossDebrisCatalogue.slotAnchors.containsKey(m.slot))
            .length,
      );
      checkOrder(c, fight(4));
    });

    // --- boss-fight-console 4.4: the rig's breakaway geometry
    test('rig catalogue: every hull with geometry releases in fight order', () {
      expect(bossRigParts, isNotEmpty);
      for (final hull in bossRigParts.keys) {
        final route = int.parse(hull.substring(7, 8)) - 1; // carrierN-…
        final c = bossRigCatalogue(route, hull)!;
        final rig = c.parts.where((p) => p.layer != null).toList();
        expect(rig.length, bossRigParts[hull]!.length, reason: hull);
        // No gate or runtime slot is a breakaway piece.
        expect(
          rig.where(
            (p) => p.layer!.startsWith('gate') || p.id.contains('hatchL'),
          ),
          isEmpty,
        );
        // Geometry in the live hero atlas's units, pivots on the hull.
        for (final p in rig) {
          expect(p.rect.width, greaterThan(0), reason: p.id);
          expect(p.rect.left.abs(), lessThan(600), reason: p.id);
          expect(p.pivotY, inInclusiveRange(-700, 700), reason: p.id);
          expect(p.stagger, inInclusiveRange(0, BossRigCatalogue.maxCascade));
        }
        checkOrder(c, fight(route));
      }
    });

    test('rig stages map onto the model\'s decay events', () {
      BossRigPart part(String release, String slot, double x) => (
        id: 't',
        slot: slot,
        kind: 'body',
        release: release,
        seq: 1,
        left: x,
        top: 0,
        width: 1,
        height: 1,
        pivotX: x,
        pivotY: 0,
        heft: 'm',
      );
      expect(BossRigCatalogue.stageOf(part('armour:1', 'wing', 9)), (
        BossDebrisStage.armour,
        'plate:1',
      ));
      expect(BossRigCatalogue.stageOf(part('armour:3', 'wing', 9)), (
        BossDebrisStage.armour,
        'plate:5',
      ));
      expect(BossRigCatalogue.stageOf(part('hatch:2', 'spines', -5)), (
        BossDebrisStage.hatch,
        'u2L',
      ));
      expect(BossRigCatalogue.stageOf(part('collapse', 'wing', 9)), (
        BossDebrisStage.module,
        'wing',
      ));
      expect(BossRigCatalogue.stageOf(part('collapse', 'carapace', 0)), (
        BossDebrisStage.collapse,
        'carapace',
      ));
      expect(bossRigCatalogue(0, 'no-such-hull'), isNull);
    });

    test('a new fight resets the plan', () {
      final p = BossDebrisPlanner(BossDebrisCatalogue.crops(0));
      final a = p.onEvent(GameEventNames.bossShieldDown, const {});
      expect(a, isNotEmpty);
      expect(p.onEvent(GameEventNames.bossShieldDown, const {}), isEmpty);
      p.reset();
      expect(
        p.onEvent(GameEventNames.bossShieldDown, const {}).length,
        a.length,
      );
    });
  });

  testWidgets('console FIGHT starts the Boss Fight; its end returns', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    lastBossFight.value = null;
    await tester.pumpWidget(const DemonAttackApp(initialRoute: '/console'));
    await tester.pump();
    for (final key in ['console-fight-run-1', 'console-fight-difficulty-2']) {
      final f = find.byKey(ValueKey(key));
      await tester.ensureVisible(f);
      await tester.tap(f);
      await tester.pump();
    }
    final fightButton = find.byKey(const ValueKey('console-fight'));
    await tester.ensureVisible(fightButton);
    await tester.tap(fightButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final scene =
        tester
                .widgetList<GameWidget>(
                  find.byWidgetPredicate((w) => w is GameWidget),
                )
                .first
                .game
            as DemonScene;
    final model = scene.model;
    expect(model.bossFight, isTrue);
    expect(model.lives, 20);
    expect(model.cycle, 1);
    expect(model.difficulty, Difficulty.hard);
    expect(model.ranked, isFalse);
    expect(find.text('BOSS FIGHT · NOT RANKED'), findsOneWidget);
    // Wear it down through the real hit path, bounded.
    for (var i = 0; i < 400 && model.mode != RunMode.victory; i++) {
      model.invulnerable = 5;
      if (model.hittableBoss != null) model.consoleDecayNow();
      scene.update(.1); // the game loop does not tick in tests
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(model.mode, RunMode.victory);
    model.skipTransition();
    scene.update(.1); // its tick sees the run end
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const ValueKey('console-fight-panel')), findsOneWidget);
    expect(lastBossFight.value?.result, BossFightResult.won);
    expect(find.byKey(const ValueKey('console-fight-last')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
