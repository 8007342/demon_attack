import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'arena_camera.dart';
import 'boss_ascent.dart';
import 'boss_atlas.dart';
import 'boss_director.dart';
import 'boss_painter.dart';
import 'model.dart';
import 'perf/frame_budget.dart';

// ===========================================================================
// boss-ascent (openspec/changes/boss-ascent, design §4, §5, §8): what the
// scene draws for the climb. [AscentDeck] paints the cloud deck below and
// the high sky; [AscentLayer] keeps the next form's hull resident, swaps it
// in under the flash and draws the crossfade. Presentation only.
// ===========================================================================

/// The cloud deck and the sky grade (design §4), drawn in arena space
/// between the background group and the gameplay group.
class AscentDeck {
  /// The high-altitude sky at full grade, and its top.
  static const indigo = Color(0xFF1B1840), indigoTop = Color(0xFF0B0A22);

  /// Cloud tops in sunlight, and their shaded hollows.
  static const tops = Color(0xFFDCE2EE), hollow = Color(0xFF8C93AE);

  /// Draw calls of the last [paint] (profiling, the review's counters).
  int drawCalls = 0, layers = 0;

  final Paint _p = Paint();

  /// Paints the deck. [camera]: the background camera (its matrix gives
  /// the shrunken world's window and horizon). [progress], [coverage],
  /// [grade]: the ascent's eased values. [air]: the sector's cloud colour.
  /// [tileA], [tileB]: the fog's billow tiles. [time]: the deck's scroll
  /// clock (frozen under the calm look). [tier]: LITE paints one layer, no
  /// gaps and no stars. [seed]: the gaps' layout.
  void paint(
    Canvas c, {
    required ArenaCamera camera,
    required double progress,
    required double coverage,
    required double grade,
    required Color air,
    required ui.Image? tileA,
    required ui.Image? tileB,
    required double time,
    required PerfTier tier,
    required int seed,
    double headroom = 0,
  }) {
    drawCalls = layers = 0;
    if (progress <= 0 && camera.groundScale >= 1) return;
    final full = Rect.fromLTWH(-2, -headroom - 2, 364, 524 + headroom);
    Offset at(double x, double y) => camera.backgroundPoint(Offset(x, y));
    // The shrunken world's window (the background drawn from x −40..400,
    // as the follow's overscan) and its horizon.
    final tl = at(-40, -headroom - 40), tr = at(400, -headroom - 40);
    final bl = at(-40, 760), br = at(400, 760);
    final horizon = at(180, GroundCamera.horizon).dy;
    final lite = tier == PerfTier.lite;

    // 1. The margins the shrink uncovers below the horizon: the deck's
    // far tops (opaque: nothing is drawn there).
    final window = Path()
      ..moveTo(tl.dx, tl.dy)
      ..lineTo(tr.dx, tr.dy)
      ..lineTo(br.dx, br.dy)
      ..lineTo(bl.dx, bl.dy)
      ..close();
    final margins = Path.combine(
      PathOperation.difference,
      Path()..addRect(full.inflate(40)),
      window,
    );
    final deckColor = Color.lerp(air, tops, .55)!;
    if (camera.groundScale < 1) {
      _p
        ..shader = null
        ..color = deckColor;
      c.drawPath(margins, _p);
      drawCalls++;
      if (!lite) {
        // The same margins blurred: a soft edge feathering into the window
        // (the hard fill above keeps the void covered).
        _p.maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
        c.drawPath(margins, _p);
        _p.maskFilter = null;
        drawCalls++;
      }
    }

    // 2. The high sky above the horizon: it replaces the sector's sky as
    // the camera climbs, graded toward indigo.
    final skyBottom = Color.lerp(air, tops, .7)!;
    final skyTop = Color.lerp(
      Color.lerp(air, const Color(0xFF6E86B8), .5)!,
      indigoTop,
      grade.clamp(0.0, 1.0),
    )!;
    final skyMid = Color.lerp(skyBottom, indigo, grade * .7)!;
    final skyRect = Rect.fromLTRB(full.left, full.top, full.right, horizon + 6);
    final a = progress.clamp(0.0, 1.0);
    _p
      ..color = const Color(0xFFFFFFFF)
      ..shader = ui.Gradient.linear(
        skyRect.topCenter,
        skyRect.bottomCenter,
        [
          skyTop.withValues(alpha: a),
          skyMid.withValues(alpha: a),
          skyBottom.withValues(alpha: a),
        ],
        const [0, .6, 1],
      );
    c.drawRect(skyRect, _p);
    _p.shader = null;
    drawCalls++;
    if (!lite && grade > .05) {
      // Faint stars where the sky is darkest.
      final rng = math.Random(seed ^ 0x57A2);
      final pts = <Offset>[
        for (var i = 0; i < 28; i++)
          Offset(
            rng.nextDouble() * 360,
            full.top + rng.nextDouble() * (horizon - full.top) * .55,
          ),
      ];
      c.drawPoints(
        ui.PointMode.points,
        pts,
        Paint()
          ..color = const Color(0xFFE8ECFF).withValues(alpha: .55 * grade * a)
          ..strokeWidth = 1.2
          ..strokeCap = StrokeCap.round,
      );
      drawCalls++;
    }

    // 3. The deck over the world below: billows thick at the edges of the
    // window, thinning over the war, with gaps that close as it rises.
    final k = coverage.clamp(0.0, 1.0);
    if (k <= .002 || tileA == null || tileB == null) return;
    final deck = Rect.fromLTRB(
      full.left,
      horizon - 10,
      full.right,
      full.bottom,
    );
    c.saveLayer(deck, Paint());
    layers++;
    for (final (img, scale, speed, alpha, tint) in [
      (tileA, 520.0, 1.0, .9, Color.lerp(deckColor, tops, .5)!),
      if (!lite) (tileB, 300.0, 1.7, .45, Color.lerp(hollow, tops, .35)!),
    ]) {
      final s = scale / img.width;
      _p
        ..colorFilter = ColorFilter.mode(tint, BlendMode.srcIn)
        ..color = Color.fromRGBO(255, 255, 255, (alpha * (.2 + k)).clamp(0, 1))
        ..filterQuality = FilterQuality.low
        ..shader = ImageShader(
          img,
          TileMode.repeated,
          TileMode.repeated,
          _matrix(s, .42, time * 6 * speed, -time * 14 * speed),
          filterQuality: FilterQuality.low,
        );
      c.drawRect(deck, _p);
      drawCalls++;
    }
    _p
      ..colorFilter = null
      ..shader = null;
    // The window over the war: a soft hole under the fight, smaller as the
    // coverage rises (LITE: the same hole, no seeded gaps).
    final mid = at(180, ArenaCamera.warRow);
    final w = (tr.dx - tl.dx).abs();
    final open = (1.25 - k).clamp(.2, 1.0);
    final rx = .5 * w * open, ry = 150 * open;
    _hole(c, Offset(mid.dx, mid.dy - ry * .15), rx, ry, 1);
    if (!lite) {
      final rng = math.Random(seed ^ 0xA5C3);
      for (var i = 0; i < 3; i++) {
        final gx = 40 + rng.nextDouble() * 280;
        final gy = horizon + 30 + rng.nextDouble() * (520 - horizon - 60);
        final r = (26 + rng.nextDouble() * 34) * (1.1 - k);
        if (r > 4) _hole(c, Offset(gx, gy), r * 1.6, r * .7, .85);
      }
    }
    // Along the horizon the deck fades into the sky (no hard seam).
    _p
      ..blendMode = BlendMode.dstOut
      ..shader = ui.Gradient.linear(
        Offset(0, horizon - 10),
        Offset(0, horizon + 26),
        [const Color(0xFF000000), const Color(0x00000000)],
      );
    c.drawRect(
      Rect.fromLTRB(deck.left, horizon - 10, deck.right, horizon + 26),
      _p,
    );
    drawCalls++;
    _p
      ..blendMode = BlendMode.srcOver
      ..shader = null;
    c.restore();
  }

  void _hole(Canvas c, Offset center, double rx, double ry, double depth) {
    c.save();
    c.translate(center.dx, center.dy);
    c.scale(1, ry / rx);
    _p
      ..blendMode = BlendMode.dstOut
      ..shader = ui.Gradient.radial(
        Offset.zero,
        rx,
        [
          Color.fromRGBO(0, 0, 0, depth),
          Color.fromRGBO(0, 0, 0, depth * .85),
          const Color(0x00000000),
        ],
        const [0, .55, 1],
      );
    c.drawCircle(Offset.zero, rx, _p);
    _p
      ..blendMode = BlendMode.srcOver
      ..shader = null;
    c.restore();
    drawCalls++;
  }

  static Float64List _matrix(double scale, double sy, double ox, double oy) =>
      Float64List.fromList([
        scale, 0, 0, 0, //
        0, scale * sy, 0, 0,
        0, 0, 1, 0,
        ox, oy, 0, 1,
      ]);
}

/// The scene's side of the ascent: the deck, the next form's hull kept
/// resident (design §5, "Residency"), the swap under the flash and the
/// crossfade.
class AscentLayer {
  final deck = AscentDeck();

  /// The next form's hull, preloaded while the fight runs.
  final next = BossPainter();

  /// The old hull's composites for the crossfade (disposed after it).
  List<(ui.Image, Rect)> _ghost = const [];

  /// The old hull's extent over the new one's (the growth's start).
  double growFrom = BossAscent.growFrom;

  /// The tour whose grammar assembles the drawn hull (null: the run's).
  int? route;

  /// The hull swapped this fight (tests, review).
  String? swappedTo;

  bool _active = false;

  /// The deck's scroll clock (frozen under the calm look).
  double time = 0;

  /// Keeps the next form's hull resident (design §5: preloaded when the
  /// fight becomes ready). [load]/[evict] as [BossPainter.sync].
  void preload(
    ArcadeModel m,
    BossPainter armada,
    BossDirector director,
    Future<ui.Image> Function(String asset) load,
    void Function(String asset) evict,
  ) {
    final b = m.boss;
    if (!director.ascent || !m.bossFight || b == null || !b.fightReady) return;
    if (swappedTo != null || !armada.carrier) return;
    final key = armada.loadedKey;
    final want = key == null ? null : BossAscent.nextHull(key);
    if (want == null) return;
    next.hullOverride = want;
    next.sync(m, load, evict);
  }

  /// One step after the director's: the swap at the beat's swap point (the
  /// flash's peak), the old hull's art freed at once.
  void update(
    double dt,
    ArcadeModel m,
    BossPainter armada,
    BossDirector director,
    void Function(String asset) evict, {
    bool calm = false,
  }) {
    _active = director.ascending;
    if (!calm) time += dt * director.flowBoost;
    final b = m.boss;
    if (!_active) {
      if (b == null && m.wreckBoss == null && swappedTo != null) {
        armada.hullOverride = null;
        swappedTo = null;
        route = null;
      }
      return;
    }
    final a = director.ascentState;
    if (b != null && swappedTo == null && a.swapped && next.heroReady) {
      final from = armada.hero?.frame, to = next.hero?.frame;
      if (from != null && to != null) {
        final wa = from.$3 - from.$1, wb = to.$3 - to.$1;
        growFrom = wb > 0 ? (wa / wb).clamp(.6, 1.0) : BossAscent.growFrom;
      }
      _dropGhost();
      _ghost = armada.ghost();
      final key = next.loadedKey!;
      armada.adopt(next, evict);
      swappedTo = key;
      route = BossAscent.routeOf(key);
    }
    if (a.swap >= 1 && _ghost.isNotEmpty) _dropGhost();
  }

  void _dropGhost() {
    for (final (img, _) in _ghost) {
      img.dispose();
    }
    _ghost = const [];
  }

  /// The new hull's growth over the crossfade: a scale about the carrier.
  void grow(Canvas c, Carrier b, BossDirector director) {
    if (!_active || swappedTo == null) return;
    final s = _grow(director.ascentState);
    if (s == 1) return;
    c
      ..translate(b.x, b.y)
      ..scale(s)
      ..translate(-b.x, -b.y);
  }

  double _grow(AscentState a) {
    final x = a.swap;
    if (x <= 0 || x >= 1) return 1;
    final e = x * x * (3 - 2 * x);
    return growFrom + (1 - growFrom) * e;
  }

  final Paint _ghostPaint = Paint()..filterQuality = FilterQuality.low;

  /// The old hull fading out over the new one (inside the grown canvas:
  /// both grow together), then the flash. Call at the end of the front
  /// pass.
  void paintSwap(Canvas c, Carrier b, BossDirector director) {
    if (!_active) return;
    final a = director.ascentState;
    final fade = 1 - a.swap;
    if (_ghost.isNotEmpty && fade > 0 && swappedTo != null) {
      c.save();
      c.translate(b.x, b.y);
      c.scale(1 / growFrom);
      _ghostPaint.color = Color.fromRGBO(255, 255, 255, fade * fade);
      for (final (img, r) in _ghost) {
        c.drawImageRect(
          img,
          Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          r,
          _ghostPaint,
        );
      }
      c.restore();
    }
    if (a.flash > .01) {
      final f = a.flash;
      final center = Offset(b.x, b.y + 10);
      // A white-out over the whole arena (the cut hides in it), then the
      // hot core at the hull's centre.
      c.drawRect(
        const Rect.fromLTWH(-200, -200, 760, 920),
        Paint()..color = Color.fromRGBO(255, 248, 236, .62 * f),
      );
      c.drawCircle(
        center,
        260,
        Paint()
          ..shader = ui.Gradient.radial(
            center,
            260,
            [
              Color.fromRGBO(255, 250, 235, .95 * f),
              Color.fromRGBO(255, 196, 140, .55 * f),
              const Color(0x00FFC48C),
            ],
            const [0, .35, 1],
          ),
      );
    }
  }

  void dispose() => _dropGhost();
}

/// The hull keys the ascent can grow into, packed in this build (tests).
Set<String> ascentPackedHulls() => {
  for (final line in BossAscent.forms.values)
    for (final k in line)
      if (BossHeroAtlas.hulls.containsKey(k)) k,
};
