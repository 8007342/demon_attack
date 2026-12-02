// --- boss-fight-console (openspec/changes/boss-fight-console, design §2-§3):
// the carrier's readability cues (what takes damage now) and the debris
// that breaks off it. Presentation only: both read the model and its
// queued events and never write either.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'boss_atlas.dart';
import 'boss_debris.dart';
import 'boss_director.dart' show BossView;
import 'boss_painter.dart';
import 'boss_readability.dart';
import 'debris_fracture.dart'; // --- boss-destruction
import 'model.dart';

/// A part in flight (world units).
class _Piece {
  _Piece(this.part, this.image, this.src, [this.dst]);
  final BossDebrisPart part;

  /// --- boss-destruction: its fragments (cracked on release) and the
  /// texture they sample; empty without pixels.
  List<DebrisFragment> fragments = const [];
  ui.ImageShader? shader;
  int seed = 0;

  /// Seconds each fragment burns after it breaks free.
  static const burn = 1.8;

  /// A clone of the hull art it was cropped from (disposed with it), and
  /// the source pixels; null draws nothing (boss-debris-edges).
  final ui.Image? image;
  final Rect? src;

  /// --- boss-debris-edges: where the pixels sit around the piece's centre
  /// (a rig layer's own trimmed sprite rect); null: the part's rect.
  final Rect? dst;
  double x = 0, y = 0, vx = 0, vy = 0, spin = 0, rotation = 0, age = 0;
  double life = 2.4;
  double get progress => (age / life).clamp(0.0, 1.0);
  bool get done => age >= life;

  void dispose() {
    shader?.dispose();
    image?.dispose();
  }
}

/// The debris: releases from [BossDebrisPlanner], drawn as crops of the
/// current hull composite (or a part's own layer, later).
class BossDebrisLayer {
  BossDebrisLayer() : planner = BossDebrisPlanner(BossDebrisCatalogue.crops(0));
  final BossDebrisPlanner planner;
  final List<(BossDebrisRelease, double)> _pending = [];
  final List<_Piece> _flying = [];
  Carrier? _fight;
  String? _heroKey;

  /// The live carrier's module rects at its hero view, stage 0 (a left
  /// module mirrors its right one, as the composite draws it); gates are
  /// not modules that break.
  static List<BossModuleRect> modulesOf(BossHeroHull? h) {
    final v = h?.views[BossView.hero.storedTag];
    if (h == null || v == null) return const [];
    final out = <BossModuleRect>[];
    for (final m in h.modules) {
      if (m.id.startsWith('gate')) continue;
      var list = v.layers[m.id];
      var flip = false;
      if (list == null && m.id.endsWith('L')) {
        list = v.layers['${m.id.substring(0, m.id.length - 1)}R'];
        flip = true;
      }
      final sp = list == null || list.isEmpty ? null : list.first;
      if (sp == null) continue;
      final w = sp.w / sp.ppu, hh = sp.h / sp.ppu;
      out.add((
        id: m.id,
        slot: m.module.split('.').first,
        rect: (
          left: flip ? -(sp.dx + w) : sp.dx,
          top: sp.dy,
          width: w,
          height: hh,
        ),
      ));
    }
    return out;
  }

  final Paint _paint = Paint()..filterQuality = FilterQuality.low;

  static final Float64List _identity = Float64List.fromList(const [
    1,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    1,
  ]);

  /// At most this many pieces fly at once (the oldest leave first).
  static const maxFlying = 28;

  /// Pieces in flight and releases still waiting (tests, profiling).
  int get flying => _flying.length;
  int get pending => _pending.length;

  /// GameEvents.listen: queues the event's releases.
  void onGameEvent(GameEvent e) {
    for (final r in planner.onEvent(e.name, e.data)) {
      _pending.add((r, r.delay));
    }
  }

  /// One presentation step. [carrier]: the fighting carrier or its wreck.
  void update(
    double dt, {
    required Carrier? carrier,
    required int route,
    required BossPainter armada,
    bool calm = false,
  }) {
    // A new fight, or its live hull's art arriving before anything fell:
    // the catalogue from the drawn carrier's modules.
    final key = armada.hero?.key;
    if (carrier != null &&
        (!identical(carrier, _fight) ||
            (key != _heroKey && planner.released.isEmpty))) {
      if (!identical(carrier, _fight)) _pending.clear();
      _fight = carrier;
      _heroKey = key;
      // boss-fight-console 4.4: the rig's breakaway geometry when the hull
      // has it, else crops placed from its modules.
      planner.reset(
        bossRigCatalogue(route, key) ??
            BossDebrisCatalogue.crops(route, modules: modulesOf(armada.hero)),
      );
    }
    for (var i = _pending.length - 1; i >= 0; i--) {
      final (r, left) = _pending[i];
      final next = left - dt;
      if (next > 0) {
        _pending[i] = (r, next);
        continue;
      }
      _pending.removeAt(i);
      final b = carrier ?? _fight;
      if (b == null) continue;
      if (calm && r.part.size < 1) continue; // calm: the big pieces only
      _release(r.part, b, armada, calm);
    }
    for (final p in _flying) {
      p.age += dt;
      p.vy += 64 / p.part.size.clamp(.5, 2) * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.rotation += p.spin * dt;
    }
    _flying.removeWhere((p) {
      if (!p.done) return false;
      p.dispose();
      return true;
    });
  }

  void _release(BossDebrisPart part, Carrier b, BossPainter armada, bool calm) {
    final r = part.rect;
    final cx = r.left + r.width / 2, cy = r.top + r.height / 2;
    final at = armada.carrier ? armada.bent(cx, cy) : Offset(cx, cy);
    ui.Image? image;
    Rect? src;
    final comp = armada.composite();
    // --- boss-live-a5000 (4.5): a rig part with the rig-v2 hero art
    // resident flies with its own layer's pixels, and the hull stops
    // drawing that layer. Otherwise a crop of the live composite.
    final layer = part.layer == null || !armada.rigReady
        ? null
        : armada.rigLayer(part.layer!);
    // --- boss-debris-edges: a rig piece hidden in this view (occluded) is
    // not on the hull, so nothing flies: never a rectangular crop of the
    // hull at its place (a boxy chunk of whatever covers it).
    if (layer == null &&
        part.layer != null &&
        armada.rigReady &&
        armada.rigHero!.hidden.contains(part.layer)) {
      return;
    }
    Rect? dst;
    if (layer != null) {
      image = armada.rigPages![layer.page].clone();
      src = Rect.fromLTWH(
        layer.x.toDouble(),
        layer.y.toDouble(),
        layer.w.toDouble(),
        layer.h.toDouble(),
      );
      // --- boss-debris-edges: the sprite's own (trimmed) rect, placed where
      // the hull drew it, so the piece leaves without a jump or a stretch.
      dst = Rect.fromLTWH(
        layer.dx - cx,
        layer.dy - cy,
        layer.w / layer.ppu,
        layer.h / layer.ppu,
      );
      armada.hideRigLayer(layer.id);
    } else if (comp != null) {
      final hull = Rect.fromLTWH(r.left, r.top, r.width, r.height);
      final cut = hull.intersect(comp.rect);
      if (cut.width > 2 && cut.height > 2) {
        src = Rect.fromLTRB(
          (cut.left - comp.rect.left) * comp.ppu,
          (cut.top - comp.rect.top) * comp.ppu,
          (cut.right - comp.rect.left) * comp.ppu,
          (cut.bottom - comp.rect.top) * comp.ppu,
        );
        image = comp.image.clone();
      }
    }
    // Deterministic per part: no random stream, the same fight looks alike.
    final h = (part.id.hashCode & 0xFFFF) / 0xFFFF;
    final side = cx == 0 ? (h < .5 ? -1.0 : 1.0) : cx.sign;
    final heft = part.size.clamp(.5, 2.0);
    // --- boss-destruction: the piece drifts off slowly and barely turns;
    // it cracks into fragments that break free in a wave from a crack's
    // origin, each burning and fading on its own (no big spinning slab).
    final p = _Piece(part, image, src, dst)
      ..x = b.x + at.dx
      ..y = b.y + at.dy
      ..vx = side * (6 + 14 * h) / heft
      ..vy = -(4 + 8 * (1 - h)) / heft
      ..spin = (calm ? .05 : .18) * side * (.5 + h) / heft
      ..seed = part.id.hashCode & 0x7fffffff;
    final img = image, s = src;
    if (img != null && s != null) {
      final d =
          dst ??
          Rect.fromCenter(
            center: Offset.zero,
            width: r.width,
            height: r.height,
          );
      p.fragments = crackPiece(
        left: d.left,
        top: d.top,
        width: d.width,
        height: d.height,
        srcLeft: s.left,
        srcTop: s.top,
        srcWidth: s.width,
        srcHeight: s.height,
        seed: p.seed,
      );
      p.shader = ui.ImageShader(img, TileMode.clamp, TileMode.clamp, _identity);
      var last = 0.0;
      for (final fr in p.fragments) {
        last = math.max(last, fr.delay);
      }
      p.life = last + _Piece.burn;
    }
    _flying.add(p);
    while (_flying.length > maxFlying) {
      _flying.removeAt(0).dispose();
    }
  }

  void paint(Canvas c, {bool calm = false}) {
    for (final p in _flying) {
      final sh = p.shader;
      final n = p.fragments.length;
      if (sh == null || n == 0) continue;
      final pos = Float32List(n * 12), tex = Float32List(n * 12);
      final base = Int32List(n * 6), glow = Int32List(n * 6);
      final cs = math.cos(p.rotation), sn = math.sin(p.rotation);
      var any = false;
      for (var k = 0; k < n; k++) {
        final f = p.fragments[k];
        final t = p.age - f.delay;
        final b = debrisBurn(t, _Piece.burn, k);
        if (b.alpha > 0) any = true;
        // Free of the piece: it drifts, falls a little, turns and shrinks
        // about its own centre.
        final tt = math.max(0.0, t);
        final ox = f.vx * tt, oy = f.vy * tt + 14 * tt * tt;
        final fa = f.spin * tt;
        final fc = math.cos(fa), fs = math.sin(fa);
        for (var v = 0; v < 6; v++) {
          final o = k * 12 + v * 2;
          final rx = (f.rest[o] - f.cx) * b.scale;
          final ry = (f.rest[o + 1] - f.cy) * b.scale;
          final lx = f.cx + ox + fc * rx - fs * ry;
          final ly = f.cy + oy + fs * rx + fc * ry;
          pos[o] = p.x + cs * lx - sn * ly;
          pos[o + 1] = p.y + sn * lx + cs * ly;
          tex[o] = f.tex[o];
          tex[o + 1] = f.tex[o + 1];
        }
        // Charred: darker and a little warm; the glow is ember light.
        // Scorched from the break (the layers under the armour are only
        // the rig's shading), then charred as it burns.
        final dark = (1 - .32 - .6 * b.char).clamp(.08, 1.0);
        final a = (b.alpha * 255).round().clamp(0, 255);
        final rgb =
            ((255 * dark).round() << 16) |
            ((232 * dark).round() << 8) |
            (220 * dark).round();
        final g = calm ? 0 : (b.glow * b.alpha * 255).round().clamp(0, 255);
        for (var v = 0; v < 6; v++) {
          base[k * 6 + v] = (a << 24) | rgb;
          glow[k * 6 + v] = (g << 24) | 0xFFFFFF;
        }
      }
      if (!any) continue;
      final verts = ui.Vertices.raw(
        ui.VertexMode.triangles,
        pos,
        textureCoordinates: tex,
        colors: base,
      );
      _paint.shader = sh;
      c.drawVertices(verts, BlendMode.modulate, _paint);
      verts.dispose();
      if (!calm) {
        // --- boss-debris-edges / boss-destruction: the burn is the
        // fragment's own pixels lit ember (added on top): it follows the
        // shape, never a rectangle or an outline.
        final lit = ui.Vertices.raw(
          ui.VertexMode.triangles,
          pos,
          textureCoordinates: tex,
          colors: glow,
        );
        _glow.shader = sh;
        c.drawVertices(lit, BlendMode.modulate, _glow);
        lit.dispose();
      }
    }
    _paint.shader = null;
    _glow.shader = null;
  }

  final Paint _glow = Paint()
    ..blendMode = BlendMode.plus
    ..filterQuality = FilterQuality.low
    ..colorFilter = const ColorFilter.mode(Color(0xFFFF7A3A), BlendMode.srcIn);

  void clear() {
    for (final p in _flying) {
      p.dispose();
    }
    _flying.clear();
    _pending.clear();
    _fight = null;
  }
}

/// The readability cues: brackets on what takes damage now (pulsing; steady
/// with the calm look), the core door's opening meter, and the immune rim
/// of the transformation.
class BossCuePainter {
  static const field = Color(0xFF5FE3F0), hull = Color(0xFFFFB24A);
  static const core = Color(0xFFFFD54F), shut = Color(0xFF7D8A9A);
  static const immune = Color(0xFFB18CFF);
  final Paint _p = Paint()
    ..style = PaintingStyle.stroke
    ..isAntiAlias = true;
  TextPainter? _immuneLabel;

  /// [at] maps a hull-local point to the world (the bent hull).
  void paint(
    Canvas c,
    Carrier b,
    Offset Function(double x, double y) at, {
    required double clock,
    bool calm = false,
  }) {
    final pulse = calm ? .85 : .6 + .4 * math.sin(clock * math.pi * 4);
    for (final t in BossReadability.of(b)) {
      final o = at(t.x, t.y);
      switch (t.kind) {
        case BossTargetKind.field || BossTargetKind.hull:
          final color = t.kind == BossTargetKind.field ? field : hull;
          _brackets(c, o, t.halfWidth, t.halfWidth * .75, color, pulse);
          _meter(
            c,
            o + Offset(0, t.halfWidth * .75 + 4),
            t.halfWidth,
            t.health,
            color,
          );
        case BossTargetKind.core:
          final hw = math.max(t.halfWidth, 12.0);
          if (t.live) {
            _brackets(c, o, hw, 13, core, pulse);
          } else {
            _brackets(c, o, hw, 13, shut, .55, dashed: true);
          }
          // The door's opening, with the threshold where it takes damage.
          final w = 26.0, y = o.dy + 18;
          _p
            ..strokeWidth = 2
            ..color = shut.withValues(alpha: .6);
          c.drawLine(Offset(o.dx - w, y), Offset(o.dx + w, y), _p);
          _p.color = (t.live ? core : shut).withValues(alpha: .95);
          c.drawLine(
            Offset(o.dx - w, y),
            Offset(o.dx - w + 2 * w * t.open.clamp(0.0, 1.0), y),
            _p,
          );
          final tick = o.dx - w + 2 * w * CarrierHatches.coreOpenAt;
          _p
            ..strokeWidth = 1
            ..color = core;
          c.drawLine(Offset(tick, y - 3), Offset(tick, y + 3), _p);
        case BossTargetKind.immune:
          final rim = Rect.fromCenter(
            center: o,
            width: t.halfWidth * 2,
            height: 52,
          );
          _p
            ..strokeWidth = 1.5
            ..color = immune.withValues(alpha: calm ? .7 : .45 + .35 * pulse);
          c.drawRRect(
            RRect.fromRectAndRadius(rim, const Radius.circular(18)),
            _p,
          );
          final label = _immuneLabel ??= TextPainter(
            text: const TextSpan(
              text: 'IMMUNE',
              style: TextStyle(
                fontSize: 8,
                letterSpacing: 2,
                fontWeight: FontWeight.bold,
                color: immune,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          label.paint(c, Offset(o.dx - label.width / 2, rim.bottom + 3));
      }
    }
  }

  void _brackets(
    Canvas c,
    Offset o,
    double hw,
    double hh,
    Color color,
    double alpha, {
    bool dashed = false,
  }) {
    final l = math.min(7.0, hw * .6);
    _p
      ..strokeWidth = dashed ? 1 : 1.6
      ..color = color.withValues(alpha: alpha.clamp(0.0, 1.0));
    for (final sx in const [-1.0, 1.0]) {
      for (final sy in const [-1.0, 1.0]) {
        final corner = o + Offset(sx * hw, sy * hh);
        c.drawLine(corner, corner + Offset(-sx * l, 0), _p);
        if (!dashed) c.drawLine(corner, corner + Offset(0, -sy * l), _p);
      }
    }
  }

  void _meter(Canvas c, Offset o, double hw, double health, Color color) {
    _p
      ..strokeWidth = 2
      ..color = const Color(0xFF0C0608).withValues(alpha: .6);
    c.drawLine(o + Offset(-hw * .7, 0), o + Offset(hw * .7, 0), _p);
    _p.color = color.withValues(alpha: .9);
    c.drawLine(
      o + Offset(-hw * .7, 0),
      o + Offset(-hw * .7 + 1.4 * hw * health.clamp(0.0, 1.0), 0),
      _p,
    );
  }
}
