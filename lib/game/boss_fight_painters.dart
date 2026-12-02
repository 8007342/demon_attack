// --- boss-fight-console (openspec/changes/boss-fight-console, design §2-§3):
// the carrier's readability cues (what takes damage now) and the debris
// that breaks off it. Presentation only: both read the model and its
// queued events and never write either.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'boss_atlas.dart';
import 'boss_debris.dart';
import 'boss_director.dart' show BossView;
import 'boss_painter.dart';
import 'boss_readability.dart';
import 'model.dart';

/// A part in flight (world units).
class _Piece {
  _Piece(this.part, this.image, this.src, [this.dst]);
  final BossDebrisPart part;

  /// A clone of the hull art it was cropped from (disposed with it), and
  /// the source pixels; null draws nothing (boss-debris-edges).
  final ui.Image? image;
  final Rect? src;

  /// --- boss-debris-edges: where the pixels sit around the piece's centre
  /// (a rig layer's own trimmed sprite rect); null: the part's rect.
  final Rect? dst;
  double x = 0, y = 0, vx = 0, vy = 0, spin = 0, rotation = 0, age = 0;
  static const life = 2.4;
  double get progress => (age / life).clamp(0.0, 1.0);
  bool get done => age >= life;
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
      p.image?.dispose();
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
    final p = _Piece(part, image, src, dst)
      ..x = b.x + at.dx
      ..y = b.y + at.dy
      ..vx = side * (14 + 34 * h) / heft
      ..vy = -(10 + 22 * (1 - h)) / heft
      ..spin = (calm ? .3 : 1) * side * (.8 + 2.2 * h) / heft;
    _flying.add(p);
    while (_flying.length > maxFlying) {
      _flying.removeAt(0).image?.dispose();
    }
  }

  void paint(Canvas c, {bool calm = false}) {
    for (final p in _flying) {
      final r = p.part.rect;
      final k = p.progress;
      final scale = 1 - .45 * k;
      final alpha = 1 - ((k - .6) / .4).clamp(0.0, 1.0);
      if (alpha <= 0) continue;
      final dst =
          p.dst ??
          Rect.fromCenter(
            center: Offset.zero,
            width: r.width,
            height: r.height,
          );
      c.save();
      c.translate(p.x, p.y);
      c.rotate(p.rotation);
      c.scale(scale);
      final img = p.image, src = p.src;
      if (img != null && src != null) {
        _paint
          ..color = Color.fromRGBO(255, 255, 255, alpha)
          ..colorFilter = null;
        c.drawImageRect(img, src, dst, _paint);
      }
      // --- boss-debris-edges: a piece with no pixels draws nothing. The old
      // placeholder shard (a filled quad with a light outline) read as a
      // wire frame at the collapse (operator 2026-12-02).
      // The torn piece glows a moment (none with the calm look).
      // --- boss-debris-edges: the glow is the piece's own pixels tinted
      // ember and added on top, so it follows the sprite's shape; never a
      // rectangle around it (that read as a wire frame, operator 2026-12-02).
      if (!calm && p.age < .5 && img != null && src != null && p.dst != null) {
        _glow.colorFilter = ColorFilter.mode(
          const Color(0xFFFF7A3A)
              .withValues(alpha: alpha * (1 - p.age / .5) * .55),
          BlendMode.srcIn,
        );
        c.drawImageRect(img, src, dst, _glow);
      }
      c.restore();
    }
  }

  final Paint _glow = Paint()
    ..blendMode = BlendMode.plus
    ..filterQuality = FilterQuality.low;

  void clear() {
    for (final p in _flying) {
      p.image?.dispose();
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
