@Tags(['review'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:demon_attack/game/boss_atlas.dart';
import 'package:demon_attack/game/carrier_render_data.dart';
import 'package:demon_attack/game/model.dart';
import 'package:demon_attack/game/scene.dart';
import 'package:demon_attack/widgets/dev_console.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fluid_transitions_test.dart' show Rig, dispose, launch;
import 'playtest_fixes_review_test.dart' show decodeReviewImage, loadReviewArt;

/// boss-ascent review (tasks 1.9): real in-game frames of the console Boss
/// Fight with the ascent on, at 360 × 640: the fight at stage 0, the
/// transformation's shed, the flash and swap, the crossfade, the climb's
/// end and the core chapter at stage 1. The strip goes to
/// `art/contact/boss-ascent-prototype.png` (half size); every frame to
/// `~/.cache/tillandsias-project/review/boss-ascent/`. Run alone:
///
///   flutter test --concurrency=1 --run-skipped --tags review \
///     test/boss_ascent_review_test.dart
const _size = Size(360, 640);
final _dir =
    '${Platform.environment['HOME']}/.cache/tillandsias-project/review/'
    'boss-ascent';

Future<(BossHeroHull, List<ui.Image>, CarrierRenderData?)> _hull(
  WidgetTester tester,
  String key,
) async {
  final hull = BossHeroAtlas.hulls[key]!;
  final data = hull.data;
  final out = await tester.runAsync(() async {
    final pages = [
      for (final p in hull.pages) await decodeReviewImage('assets/images/$p'),
    ];
    CarrierRenderData? rd;
    if (data != null) {
      final page = await decodeReviewImage('assets/images/${data.asset}');
      rd = await CarrierRenderData.decode(data, page);
      page.dispose();
    }
    return (pages, rd);
  });
  return (hull, out!.$1, out.$2);
}

class _Drive {
  _Drive(this.tester, this.rig);
  final WidgetTester tester;
  final Rig rig;
  ArcadeModel get m => rig.model;
  DemonScene get scene => rig.scene;

  Future<void> step(double seconds) async {
    for (var t = 0.0; t < seconds - 1e-9; t += 1 / 60) {
      m
        ..lives = 5
        ..invulnerable = 5;
      scene.advancePresentation(1 / 60);
      m.update(1 / 60);
      scene.creatures.update(m, 1 / 60);
      scene.onTick();
    }
    await tester.pump();
  }

  /// Steps until [until] (at most [seconds]).
  Future<void> stepUntil(bool Function() until, {double seconds = 60}) async {
    for (var t = 0.0; t < seconds && !until(); t += 1 / 60) {
      m
        ..lives = 5
        ..invulnerable = 5;
      scene.advancePresentation(1 / 60);
      m.update(1 / 60);
      scene.creatures.update(m, 1 / 60);
      scene.onTick();
    }
    await tester.pump();
  }

  Future<ui.Image> grab(String label) async {
    final protection = m.invulnerable;
    m.invulnerable = 0;
    await tester.pump();
    final boundary = tester.renderObject(
      find.byKey(const ValueKey('page')),
    ) as RenderRepaintBoundary;
    late ui.Image image;
    await tester.runAsync(() async {
      image = await boundary.toImage();
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('$_dir/$label.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(png!.buffer.asUint8List());
    });
    m.invulnerable = protection;
    final a = scene.bossDirector.ascentState;
    // ignore: avoid_print
    print(
      'BOSS_ASCENT $label stage=${a.stage} '
      'A=${a.altitude.toStringAsFixed(2)} '
      's=${a.groundScale.toStringAsFixed(2)} '
      'cover=${a.coverage.toStringAsFixed(2)} '
      'grade=${a.grade.toStringAsFixed(2)} flash=${a.flash.toStringAsFixed(2)} '
      'swap=${a.swap.toStringAsFixed(2)} hull=${scene.armada.loadedKey} '
      'next=${scene.ascent.next.loadedKey} '
      'deckCalls=${scene.ascent.deck.drawCalls} '
      'deckLayers=${scene.ascent.deck.layers} '
      'composites=${scene.armada.composites} '
      'compositeKB=${scene.armada.compositeBytes ~/ 1024} '
      'meshCalls=${scene.armada.meshCalls}',
    );
    return image;
  }
}

Future<void> _strip(
  WidgetTester tester,
  List<(String, ui.Image)> frames,
) async {
  await tester.runAsync(() async {
    const gap = 4.0, scale = .5, label = 14.0;
    final fw = _size.width * scale, fh = _size.height * scale;
    final sw = gap + frames.length * (fw + gap), sh = gap * 2 + fh + label;
    final rec = ui.PictureRecorder();
    final c = ui.Canvas(rec);
    c.drawRect(
      Rect.fromLTWH(0, 0, sw, sh),
      Paint()..color = const Color(0xFF101018),
    );
    for (final (i, (_, f)) in frames.indexed) {
      final x = gap + i * (fw + gap);
      c.drawImageRect(
        f,
        Rect.fromLTWH(0, 0, f.width.toDouble(), f.height.toDouble()),
        Rect.fromLTWH(x, gap, fw, fh),
        Paint()..filterQuality = FilterQuality.medium,
      );
      // The test font draws boxes: the frames go left to right in the
      // order of the doc comment (their names are the review files').
      c.drawRect(
        Rect.fromLTWH(x, gap + fh + 4, fw * (i + 1) / frames.length, 4),
        Paint()..color = const Color(0xFF6B5A33),
      );
    }
    final pic = rec.endRecording();
    final img = await pic.toImage(sw.round(), sh.round());
    pic.dispose();
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    final file = File('art/contact/boss-ascent-prototype.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(png!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('the climb through the transformation: before, during, after', (
    tester,
  ) async {
    final rig = await launch(tester, _size, seed: 11);
    await tester.runAsync(() => loadReviewArt(rig));
    final d = _Drive(tester, rig);
    final scene = d.scene;
    ConsoleStart.bossFight(
      options: const BossFightOptions(decay: true, ascent: true),
    ).applyTo(d.m);
    scene.bossDirector
      ..reset()
      ..ascent = true;
    final (h1, p1, r1) = await _hull(tester, 'carrier1-thorn');
    scene.armada.setHero(0, h1, p1, data: r1);
    await tester.runAsync(() => scene.carrierV3.ensureField(scene.armada));
    await tester.runAsync(() => scene.breakup.prepare(scene.armada));
    await d.stepUntil(() => d.m.boss!.fightReady);
    expect(d.m.boss!.fightReady, isTrue);
    // design §5: the next form resident once the fight is ready.
    final (h2, p2, r2) = await _hull(tester, 'carrier2-thorn');
    scene.ascent.next.setHero(1, h2, p2, data: r2);
    final frames = <(String, ui.Image)>[];
    await d.step(3);
    frames.add(('0 stage 0', await d.grab('0-stage0')));
    final b = d.m.boss!;
    await d.stepUntil(
      () => b.chapter == CarrierChapter.transform,
      seconds: 120,
    );
    expect(b.chapter, CarrierChapter.transform);
    await d.step(.4);
    frames.add(('1 shed t0.4', await d.grab('1-shed')));
    await d.stepUntil(() => b.transformT >= .92);
    frames.add(('2 flash+swap t0.9', await d.grab('2-flash')));
    expect(scene.ascent.swappedTo, 'carrier2-thorn');
    expect(scene.ascent.next.loadedKey, isNull, reason: 'adopted');
    await d.stepUntil(() => b.transformT >= 1.2);
    frames.add(('3 crossfade t1.2', await d.grab('3-crossfade')));
    await d.stepUntil(() => b.chapter == CarrierChapter.core);
    frames.add(('4 climbed t3.5', await d.grab('4-climbed')));
    await tester.runAsync(() => scene.carrierV3.ensureField(scene.armada));
    await tester.runAsync(() => scene.breakup.prepare(scene.armada));
    await d.step(3);
    frames.add(('5 stage 1 core', await d.grab('5-stage1')));
    final a = scene.bossDirector.ascentState;
    expect(a.stage, 1);
    expect(a.groundScale, lessThan(.7));
    expect(scene.armada.hero!.key, 'carrier2-thorn');
    await _strip(tester, frames);
    for (final (_, f) in frames) {
      f.dispose();
    }
    scene.ascent.dispose();
    await dispose(tester);
  });
}
