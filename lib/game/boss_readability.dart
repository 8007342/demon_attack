// --- boss-fight-console (openspec/changes/boss-fight-console, design §2):
// what of the carrier takes damage right now, for the scene's cues.
//
// Pure Dart (no dart:ui): a read of the model, never a write. The rules it
// mirrors are the model's: the vulnerable tier's hatches (their field, then
// their hull), the core door while it is open past
// `CarrierHatches.coreOpenAt` in the core chapter, and nothing in the
// transformation.
import 'model.dart';

/// What a cue marks.
enum BossTargetKind {
  /// A vulnerable hatch whose own field still stands (shield).
  field,

  /// A vulnerable hatch whose field is down (its hull).
  hull,

  /// The core door (the maw).
  core,

  /// The whole hull while it transforms: immune.
  immune,
}

/// One cue: hull-local centre and half-width (units), and whether a shot
/// there does damage now. [open] is the core door's openness 0..1 (1 for a
/// hatch), [health] what is left of the part 0..1.
class BossTarget {
  const BossTarget({
    required this.kind,
    required this.x,
    required this.y,
    required this.halfWidth,
    required this.live,
    this.open = 1,
    this.health = 1,
    this.id = '',
  });
  final BossTargetKind kind;
  final double x, y, halfWidth, open, health;
  final bool live;
  final String id;
}

abstract final class BossReadability {
  /// The carrier's cues now: empty when no carrier can be hit (none, or
  /// still closing out of the fog).
  static List<BossTarget> of(Carrier? b) {
    if (b == null || !b.fightReady) return const [];
    switch (b.chapter) {
      case CarrierChapter.hatches:
        return [
          for (final h in b.vulnerableHatches)
            BossTarget(
              kind: h.field > 0 ? BossTargetKind.field : BossTargetKind.hull,
              id: h.hatch.id,
              x: h.hatch.x,
              y: h.hatch.y,
              halfWidth: h.field > 0
                  ? CarrierHatches.fieldRadius
                  : CarrierHatches.hullRadius,
              live: true,
              health: h.field > 0
                  ? h.field / h.fieldMax
                  : (h.hullMax <= 0 ? 0 : h.hull / h.hullMax),
            ),
        ];
      case CarrierChapter.transform:
        return [
          BossTarget(
            kind: BossTargetKind.immune,
            id: 'hull',
            x: 0,
            y: CarrierHatches.core.y,
            halfWidth: 78,
            live: false,
            open: 0,
            health: b.coreMax <= 0 ? 0 : b.core / b.coreMax,
          ),
        ];
      case CarrierChapter.core:
        final open = b.door >= CarrierHatches.coreOpenAt;
        return [
          BossTarget(
            kind: BossTargetKind.core,
            id: 'core',
            x: 0,
            y: CarrierHatches.core.y,
            halfWidth: CarrierHatches.coreWindow * b.door.clamp(.35, 1.0),
            live: open,
            open: b.door,
            health: b.coreMax <= 0 ? 0 : b.core / b.coreMax,
          ),
        ];
    }
  }
}
