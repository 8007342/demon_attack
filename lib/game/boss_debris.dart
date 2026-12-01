// --- boss-fight-console (openspec/changes/boss-fight-console, design §3):
// the carrier's parts break off as the fight wears it down.
//
// Pure Dart (no dart:ui, no Flutter): presentation data and the release
// plan. The model never reads it; the scene's BossDebrisLayer
// (boss_debris_layer.dart) feeds it the model's queued decay events and
// draws what it releases. The interface is small on purpose: a part is an
// id, where its pixels come from (a hull-local crop of the current hull
// art, or a named layer), a pivot, and the stage that releases it. The
// rig's true per-module breakaway layers (change `boss-rig-v2`) drop in as
// another [BossDebrisCatalogue] whose parts name their [BossDebrisPart.layer].
import 'dart:math' as math;

import 'boss_rig_parts.dart';
import 'carrier_hatches.dart';
import 'game_events.dart';

/// The fight stages that release parts, in the order a fight reaches them.
enum BossDebrisStage {
  /// A hatch destroyed (`bossHatchDrop`, key: the hatch id).
  hatch,

  /// The last hatch gone, the shield down (`bossShieldDown`).
  shield,

  /// An armour step falls (`bossArmourShed`, key: `plate:<step>`).
  armour,

  /// A form's module tears away (`bossModuleLost`, key: the slot).
  module,

  /// The collapse (`bossCollapseStart`; `bossWreckFalls` by slot): every
  /// part still attached falls.
  collapse,
}

/// A hull-local rectangle (units, the carrier's centre at the origin; y
/// down, as `CarrierHatches` rows).
typedef HullRect = ({double left, double top, double width, double height});

/// A module instance of the drawn hull: its id (`wingL`), its slot (the
/// catalogue family, `wing`) and where its art sits at stage 0.
typedef BossModuleRect = ({String id, String slot, HullRect rect});

/// One piece that can break off the carrier.
class BossDebrisPart {
  const BossDebrisPart({
    required this.id,
    required this.stage,
    required this.rect,
    required this.pivotX,
    required this.pivotY,
    this.key,
    this.layer,
    this.size = 1,
    this.stagger = 0,
  });

  /// Stable id (`hatch:U1L:a`, `plate:3:r`, `module:wing:l`, …).
  final String id;

  /// What releases it, and the event key that must match ([key] null: any
  /// event of the stage).
  final BossDebrisStage stage;
  final String? key;

  /// Its pixels: a hull-local crop of the current hull art.
  final HullRect rect;

  /// A named rig layer instead of the crop (boss-rig-v2); null today.
  final String? layer;

  /// Where it hinges as it breaks away (hull-local units).
  final double pivotX, pivotY;

  /// Relative heft 0.5–2 (a heavier piece falls straighter and spins less).
  final double size;

  /// Seconds after its release event (a rig stage sheds many pieces: they
  /// cascade instead of leaving in one frame).
  final double stagger;
}

/// A release: [part] leaves the hull [delay] s after the event.
class BossDebrisRelease {
  const BossDebrisRelease(this.part, this.delay);
  final BossDebrisPart part;
  final double delay;
}

/// The parts a carrier can shed. Today [BossDebrisCatalogue.crops] (crops
/// of the drawn hull, placed from the simulation's hatch rows and module
/// anchors); boss-rig-v2 supplies its own layers.
class BossDebrisCatalogue {
  const BossDebrisCatalogue(this.parts);
  final List<BossDebrisPart> parts;

  /// Module anchors by slot (hull-local, the right side for a pair). The
  /// carrier's art puts the paired slots at ±x.
  static const slotAnchors = <String, (double, double, bool)>{
    'carapace': (0, -60, false),
    'prow': (0, 40, false),
    'wing': (118, -40, true),
    'spines': (0, -125, false),
    'emitter': (62, -95, true),
    'blister': (74, -8, true),
    'maw': (0, 52, false),
    'barrier': (96, 14, true),
    'tendril': (46, 66, true),
    'sac': (32, -62, true),
    'crown': (0, -165, false),
  };

  /// Crops of the drawn hull for tour [route] (zero-based). [modules]: the
  /// live carrier's module rects (its hero view at stage 0); without them
  /// the pieces sit at [slotAnchors].
  factory BossDebrisCatalogue.crops(
    int route, {
    List<BossModuleRect> modules = const [],
  }) {
    final parts = <BossDebrisPart>[];
    HullRect box(double cx, double cy, double w, double h) =>
        (left: cx - w / 2, top: cy - h / 2, width: w, height: h);
    // Hatches: the tusk frame (a) and a plate below it (b).
    for (final h in CarrierHatches.forTour(route)) {
      final w = h.width * 1.5;
      parts
        ..add(
          BossDebrisPart(
            id: 'hatch:${h.id}:a',
            stage: BossDebrisStage.hatch,
            key: h.id,
            rect: box(h.x, h.y, w * 1.3, w),
            pivotX: h.x,
            pivotY: h.y + w / 2,
          ),
        )
        ..add(
          BossDebrisPart(
            id: 'hatch:${h.id}:b',
            stage: BossDebrisStage.hatch,
            key: h.id,
            rect: box(h.x + (h.x < 0 ? -8 : 8), h.y + w * .9, w, w * .6),
            pivotX: h.x,
            pivotY: h.y + w * .6,
            size: .6,
          ),
        );
    }
    // The shield down: the plates of the upper rim, in from the edges.
    final top = CarrierHatches.forTour(route).first.y;
    for (final (i, x) in const [-104.0, -44.0, 44.0, 104.0].indexed) {
      parts.add(
        BossDebrisPart(
          id: 'shield:$i',
          stage: BossDebrisStage.shield,
          rect: box(x, top + 26, 34, 18),
          pivotX: x,
          pivotY: top + 18,
          size: .8,
        ),
      );
    }
    // Armour steps: odd steps shed a pair of plates, lower each step.
    for (var s = 1; s < 2 * 4; s += 2) {
      for (final side in const [-1, 1]) {
        final x = side * (52 + 9.0 * s), y = -30 + 7.0 * s;
        parts.add(
          BossDebrisPart(
            id: 'plate:$s:${side < 0 ? 'l' : 'r'}',
            stage: BossDebrisStage.armour,
            key: 'plate:$s',
            rect: box(x, y, 30, 22),
            pivotX: x - side * 12,
            pivotY: y,
          ),
        );
      }
    }
    // Modules and the collapse from the live hull's modules: a module's
    // outer end tears away with its form; its body falls in the collapse.
    final live = [
      for (final m in modules)
        if (slotAnchors.containsKey(m.slot)) m,
    ];
    for (final m in live) {
      final r = m.rect;
      final cx = r.left + r.width / 2, cy = r.top + r.height / 2;
      final out = cx.abs() < 8 ? 0.0 : cx.sign;
      // The outer end: up to 64 × 48 units at the side away from the spine
      // (a centred module: its top).
      final w = math.min(64.0, r.width), h = math.min(48.0, r.height);
      final ex = out == 0
          ? cx
          : (out > 0 ? r.left + r.width - w / 2 : r.left + w / 2);
      final ey = out == 0 ? r.top + h / 2 : cy;
      parts.add(
        BossDebrisPart(
          id: 'module:${m.id}',
          stage: BossDebrisStage.module,
          key: m.slot,
          rect: box(ex, ey, w, h),
          pivotX: ex - out * w / 2,
          pivotY: ey,
          size: 1.4,
        ),
      );
      final bw = math.min(80.0, r.width), bh = math.min(60.0, r.height);
      parts.add(
        BossDebrisPart(
          id: 'collapse:${m.id}',
          stage: BossDebrisStage.collapse,
          key: m.slot,
          rect: box(cx, cy, bw, bh),
          pivotX: cx,
          pivotY: cy - bh / 2,
          size: 2,
        ),
      );
    }
    // Without the live modules: one piece (a pair: two) per slot anchor.
    for (final stage in [
      if (live.isEmpty) BossDebrisStage.module,
      if (live.isEmpty) BossDebrisStage.collapse,
    ]) {
      for (final MapEntry(key: slot, value: (x, y, pair))
          in slotAnchors.entries) {
        final big = stage == BossDebrisStage.collapse;
        final w = big ? 56.0 : 44.0, h = big ? 42.0 : 32.0;
        for (final side in pair ? const [-1, 1] : const [1]) {
          final ax = x * side;
          parts.add(
            BossDebrisPart(
              id: '${stage.name}:$slot${pair ? (side < 0 ? ':l' : ':r') : ''}',
              stage: stage,
              key: slot,
              rect: box(ax, y, w, h),
              pivotX: ax,
              pivotY: y - h / 2,
              size: big ? 2 : 1.4,
            ),
          );
        }
      }
    }
    return BossDebrisCatalogue(parts);
  }
}

// --- boss-fight-console 4.4 / boss-rig-v2 1.5: the rig's breakaway geometry
extension BossRigCatalogue on BossDebrisCatalogue {
  /// The rig stage → event mapping: `armour:N` → the model's odd armour step
  /// `plate:2N-1`; `hatch:N` → hatch `uN` on the piece's side; `shield`;
  /// `collapse` → the slot's wreck (the carapace and prow) or, for any other
  /// slot, its form change (`bossModuleLost`), so a module tears away whole
  /// when the model says it does. A stage the fight never reaches falls at
  /// `bossCollapseStart` with everything else left (the planner's sweep).
  static (BossDebrisStage, String?) stageOf(BossRigPart p) {
    final r = p.release;
    final n = int.tryParse(r.split(':').last) ?? 1;
    if (r.startsWith('armour:')) {
      return (BossDebrisStage.armour, 'plate:${2 * n - 1}');
    }
    if (r.startsWith('hatch:')) {
      return (BossDebrisStage.hatch, 'u$n${p.pivotX < 0 ? 'L' : 'R'}');
    }
    if (r == 'shield') return (BossDebrisStage.shield, null);
    if (p.slot == 'carapace' || p.slot == 'prow') {
      return (BossDebrisStage.collapse, p.slot);
    }
    return (BossDebrisStage.module, p.slot);
  }

  /// Heft from the rig's size class (a component `s`/`m`/`l`, or a whole
  /// layer `body`): small pieces are skipped with Reduced effects.
  static double heftOf(BossRigPart p) => switch (p.heft) {
    's' => .6,
    'm' => .9,
    'l' => 1.4,
    _ => p.kind == 'body' ? 2.0 : 1.4,
  };

  /// Each (stage, key) group cascades this far apart, at most [maxCascade].
  static const cascade = .06, maxCascade = 1.2;
}

/// The catalogue of hero hull [hull] for tour [route]: the rig's pieces
/// ([bossRigParts], pixels still cropped from the live composite), plus the
/// hatch and shield crops of [BossDebrisCatalogue.crops] (the runtime hatch
/// slots are not rig layers). Null when the hull has no rig geometry.
BossDebrisCatalogue? bossRigCatalogue(int route, String? hull) {
  final rig = bossRigParts[hull];
  if (rig == null || rig.isEmpty) return null;
  final parts = <BossDebrisPart>[
    for (final p in BossDebrisCatalogue.crops(route).parts)
      if (p.stage == BossDebrisStage.hatch || p.stage == BossDebrisStage.shield)
        p,
  ];
  final seen = <String, int>{};
  for (final p in rig) {
    final (stage, key) = BossRigCatalogue.stageOf(p);
    final g = '${stage.name}/$key';
    final i = seen[g] = (seen[g] ?? -1) + 1;
    parts.add(
      BossDebrisPart(
        id: 'rig:${p.id}',
        stage: stage,
        key: key,
        rect: (left: p.left, top: p.top, width: p.width, height: p.height),
        layer: p.id,
        pivotX: p.pivotX,
        pivotY: p.pivotY,
        size: BossRigCatalogue.heftOf(p),
        stagger: math.min(
          BossRigCatalogue.maxCascade,
          i * BossRigCatalogue.cascade,
        ),
      ),
    );
  }
  return BossDebrisCatalogue(parts);
}

/// Turns the model's queued decay events into releases, each part at most
/// once per fight. Deterministic: the same events give the same releases.
class BossDebrisPlanner {
  BossDebrisPlanner(this.catalogue);
  BossDebrisCatalogue catalogue;
  final Set<String> released = {};

  /// A new fight (or a new hull): nothing has fallen yet.
  void reset([BossDebrisCatalogue? next]) {
    if (next != null) catalogue = next;
    released.clear();
  }

  /// The releases for event [name] with [data] (a [GameEvent]'s fields).
  List<BossDebrisRelease> onEvent(String name, Map<String, Object?> data) {
    final delay = (data['delay'] as num?)?.toDouble() ?? 0;
    switch (name) {
      case GameEventNames.bossHatchDrop:
        return _take(BossDebrisStage.hatch, data['hatch'] as String?);
      case GameEventNames.bossShieldDown:
        return _take(BossDebrisStage.shield, null);
      case GameEventNames.bossArmourShed:
        return _take(BossDebrisStage.armour, 'plate:${data['plate']}');
      case GameEventNames.bossModuleLost:
        final slot = data['slot'] as String?;
        if (slot == null) return const [];
        return _take(BossDebrisStage.module, slot);
      case GameEventNames.bossWreckFalls:
        final slot = data['slot'] as String?;
        if (slot == null) return const [];
        return _take(BossDebrisStage.collapse, slot, delay: delay);
      case GameEventNames.bossCollapseStart:
        // Everything earlier that never fell (a hatch the fast decay
        // skipped, a slot this hull lacks) goes first, in stage order; the
        // collapse pieces follow their own `bossWreckFalls`.
        final out = <BossDebrisRelease>[];
        var i = 0;
        for (final stage in BossDebrisStage.values) {
          if (stage == BossDebrisStage.collapse) break;
          for (final r in _take(stage, null, any: true)) {
            // A rig hull can leave a hundred pieces: the sweep ends by 2.4 s.
            out.add(BossDebrisRelease(r.part, math.min(2.4, .08 * i++)));
          }
        }
        return out;
      case GameEventNames.bossCollapseEnd:
        // Whatever no wreck event named falls at the end.
        return _take(BossDebrisStage.collapse, null, any: true);
    }
    return const [];
  }

  List<BossDebrisRelease> _take(
    BossDebrisStage stage,
    String? key, {
    double delay = 0,
    bool any = false,
  }) {
    final out = <BossDebrisRelease>[];
    for (final p in catalogue.parts) {
      if (p.stage != stage || released.contains(p.id)) continue;
      if (!any && key != null && p.key != key) continue;
      released.add(p.id);
      out.add(BossDebrisRelease(p, delay + p.stagger));
    }
    return out;
  }
}
