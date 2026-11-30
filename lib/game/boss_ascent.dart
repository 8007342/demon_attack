import 'dart:math' as math;

import 'carrier_hatches.dart' show CarrierChapter;
import 'model.dart' show Carrier;

// ===========================================================================
// boss-ascent (openspec/changes/boss-ascent, design §1, §2, §5): the climb's
// stages as data, the form ladder per art set and the eased state the
// presentation reads. Pure Dart (no `dart:ui`): it reads the model's
// carrier and never writes it.
// ===========================================================================

/// One rung of the ascent ladder (design §2). Stage 0's [altitude] is null:
/// today's per-form target (`BossDirector`), unchanged.
class AscentStage {
  const AscentStage({
    required this.altitude,
    required this.groundScale,
    required this.coverage,
    required this.grade,
  });

  /// The background camera's altitude A (null: the director's own target).
  final double? altitude;

  /// The uniform shrink s of the world below, about the nadir.
  final double groundScale;

  /// The cloud deck's coverage 0..1 (gaps close as it rises).
  final double coverage;

  /// The sky's grade toward a high-altitude indigo, 0..1.
  final double grade;
}

abstract final class BossAscent {
  /// The ladder `[UNSOURCED: plan/provenance-audit.md#BA-1]`. Stage k is 0
  /// in the hatch chapter and `1 + phase` from the transformation on.
  static const ladder = <AscentStage>[
    AscentStage(altitude: null, groundScale: 1, coverage: 0, grade: 0),
    AscentStage(altitude: 2.4, groundScale: .62, coverage: .45, grade: .3),
    AscentStage(altitude: 3.4, groundScale: .42, coverage: .65, grade: .55),
    AscentStage(altitude: 4.6, groundScale: .30, coverage: .8, grade: .75),
    AscentStage(altitude: 6.0, groundScale: .22, coverage: .9, grade: .9),
  ];

  /// The highest stage this build climbs to: the prototype stops at 1 (the
  /// one transformation the model has); the full feature (with the model's
  /// per-form breathers) raises it to the ladder's top.
  static const topStage = 1;

  /// The ladder's highest altitude (the director's clamp).
  static double get maxAltitude => ladder[topStage].altitude!;

  /// The stage of carrier [c] (design §1), capped at [topStage].
  static int stageOf(Carrier c, {int top = topStage}) {
    final k = c.chapter == CarrierChapter.hatches ? 0 : 1 + c.phase;
    return math.min(k, math.min(top, ladder.length - 1));
  }

  /// The form ladder per art set (design §5): a run starts at its tour's
  /// hull and steps up one entry per transformation, staying at the top.
  static const forms = <String, List<String>>{
    'thorn': ['carrier1-thorn', 'carrier2-thorn', 'carrier5-thorn'],
    'lattice': ['carrier1-lattice', 'carrier3-lattice'],
    'shroud': ['carrier1-shroud', 'carrier4-shroud'],
  };

  /// The next larger hull of [key]'s set, or null at its set's top (or for
  /// a hull outside the ladder).
  static String? nextHull(String key) {
    final set = key.substring(key.indexOf('-') + 1);
    final line = forms[set];
    if (line == null) return null;
    final i = line.indexOf(key);
    return i < 0 || i + 1 >= line.length ? null : line[i + 1];
  }

  /// The tour (zero-based route) whose grammar assembles hull [key]
  /// (`carrier2-thorn` → 1).
  static int routeOf(String key) =>
      (int.tryParse(key.substring(7, key.indexOf('-'))) ?? 1) - 1;

  // --- the swap's beat, in transformation seconds (design §5) ---
  /// The flash peaks and the hulls start to crossfade here.
  static const swapAt = .9;

  /// The crossfade's length (1 s under reduced effects).
  static const crossfade = .6, crossfadeReduced = 1.0;

  /// The flash's rise and fall around [swapAt].
  static const flashRise = .12, flashFall = .45;

  /// How far the growth scales from: the old hull's extent over the new
  /// one's (the new hull grows into its own size over the crossfade).
  static const growFrom = .82;
}

/// The ascent's eased values (design §1–§2), stepped by the director.
class AscentState {
  /// The current stage (0 at the hatch chapter).
  int stage = 0;

  /// The background altitude the ascent drives (the director's own while
  /// stage 0).
  double altitude = 1;
  double _v = 0;

  /// The altitude the climb left stage 0 from (the ladder's first rung).
  double? _from;

  /// 0..1: how far the camera has climbed into the ladder (0 at stage 0's
  /// altitude, 1 at the top stage's).
  double progress = 0;

  /// The eased ladder values at [altitude].
  double groundScale = 1, coverage = 0, grade = 0;

  /// 0..1 toward the nadir (the shrunken war centres under the fight).
  double pull = 0;

  /// The transformation's clock (seconds), −1 outside it; after it the
  /// swap is complete.
  double beat = -1;

  /// The flash's strength 0..1 (0 under reduced effects).
  double flash = 0;

  /// The crossfade's progress 0..1 (0 before the swap, 1 after it).
  double swap = 0;

  /// The hull has swapped (the swap point of the beat is passed).
  bool get swapped => beat >= BossAscent.swapAt;

  void reset() {
    stage = 0;
    altitude = 1;
    _v = 0;
    _from = null;
    progress = 0;
    groundScale = 1;
    coverage = grade = pull = 0;
    beat = -1;
    flash = swap = 0;
  }

  /// One step. [carrier]: the live carrier (null holds the values: the
  /// wreck falls through the climbed sky). [base]: the director's own
  /// altitude this frame. [reduced]: a 1 s ramp instead of the spring and
  /// no flash.
  void update(
    double dt, {
    required Carrier? carrier,
    required double base,
    required bool reduced,
    double omega = 1.2,
  }) {
    if (carrier != null) {
      stage = BossAscent.stageOf(carrier);
      beat = switch (carrier.chapter) {
        CarrierChapter.hatches => -1,
        CarrierChapter.transform => carrier.transformT,
        CarrierChapter.core => 99,
      };
    }
    if (stage == 0) {
      altitude = base;
      _v = 0;
      _from = null;
    } else {
      final from = _from ??= altitude;
      final target = BossAscent.ladder[stage].altitude!;
      if (reduced) {
        // design §2: the reduced ramp, scaled so a stage takes about 1 s.
        final rate = math.max(.6, (target - from).abs());
        altitude += (target - altitude).clamp(-rate * dt, rate * dt);
        _v = 0;
      } else {
        final acc = omega * omega * (target - altitude) - 2 * omega * _v;
        _v += acc * dt;
        altitude += _v * dt;
      }
    }
    _ease();
    _beat(reduced: reduced);
  }

  /// The ladder's values at [altitude]: interpolated between the rungs
  /// (stage 0's rung is the altitude the climb left from).
  void _ease() {
    final from = _from;
    if (from == null) {
      progress = 0;
      groundScale = 1;
      coverage = grade = pull = 0;
      return;
    }
    const l = BossAscent.ladder;
    double alt(int k) => k == 0 ? from : l[k].altitude!;
    final top = BossAscent.topStage;
    var k = 0;
    while (k < top - 1 && altitude > alt(k + 1)) {
      k++;
    }
    final span = alt(k + 1) - alt(k);
    final u = span.abs() < 1e-9
        ? 1.0
        : ((altitude - alt(k)) / span).clamp(0.0, 1.0);
    final e = u * u * (3 - 2 * u);
    double lerp(double a, double b) => a + (b - a) * e;
    groundScale = lerp(l[k].groundScale, l[k + 1].groundScale);
    coverage = lerp(l[k].coverage, l[k + 1].coverage);
    grade = lerp(l[k].grade, l[k + 1].grade);
    final whole = alt(top) - from;
    progress = whole.abs() < 1e-9
        ? 1
        : ((altitude - from) / whole).clamp(0.0, 1.0);
    pull = progress == 0 ? 0 : math.min(1.0, progress * 1.4);
  }

  void _beat({required bool reduced}) {
    final t = beat;
    if (t < 0) {
      flash = swap = 0;
      return;
    }
    final d = t - BossAscent.swapAt;
    if (reduced) {
      flash = 0;
    } else if (d < -BossAscent.flashRise || d > BossAscent.flashFall) {
      flash = 0;
    } else if (d < 0) {
      flash = 1 + d / BossAscent.flashRise;
    } else {
      final f = 1 - d / BossAscent.flashFall;
      flash = f * f;
    }
    final len = reduced ? BossAscent.crossfadeReduced : BossAscent.crossfade;
    swap = d <= 0 ? 0 : (d / len).clamp(0.0, 1.0);
  }

  /// The progress below which a ground missile is under the deck (its body
  /// hidden; its target marker still warns).
  double get missileDeckT => stage >= 1 ? .4 * math.min(1.0, progress * 2) : 0;
}
