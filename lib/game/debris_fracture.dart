// --- boss-destruction (operator 2026-12-02): a released hull piece cracks
// into fragments that burn and fade, like the hull's own wreck, instead of
// tumbling away as one large chunk. Pure Dart (no dart:ui): geometry only.
import 'dart:math' as math;
import 'dart:typed_data';

/// One fragment of a cracked piece: two triangles (6 vertices) at rest in
/// piece-local units, their texture coordinates (source pixels), its
/// centroid, the crack's delay before it separates, and its drift.
class DebrisFragment {
  DebrisFragment({
    required this.rest,
    required this.tex,
    required this.cx,
    required this.cy,
    required this.delay,
    required this.vx,
    required this.vy,
    required this.spin,
  });

  /// x, y pairs of the two triangles (12 values), piece-local units.
  final Float32List rest;

  /// Source pixel coordinates of the same 6 vertices (12 values).
  final Float32List tex;
  final double cx, cy;

  /// Seconds after the release before it breaks free and starts to burn.
  final double delay;

  /// Drift (units/s) away from the crack's origin, and spin (rad/s).
  final double vx, vy, spin;
}

/// Cracks the rect [left], [top], [width] x [height] (piece-local units)
/// whose pixels are [srcLeft], [srcTop], [srcWidth] x [srcHeight] of its
/// image into a jittered grid of about [cell]-unit fragments (at most
/// [maxSide] per side). Small pieces stay one fragment. Deterministic in
/// [seed]; the crack runs out from a seeded origin at [crackSpeed] units/s.
List<DebrisFragment> crackPiece({
  required double left,
  required double top,
  required double width,
  required double height,
  required double srcLeft,
  required double srcTop,
  required double srcWidth,
  required double srcHeight,
  required int seed,
  double cell = 18,
  int maxSide = 6,
  double crackSpeed = 260,
}) {
  final nx = (width / cell).round().clamp(1, maxSide);
  final ny = (height / cell).round().clamp(1, maxSide);
  final rng = math.Random(seed);
  // Grid vertices; interior ones jittered so the cracks are jagged.
  final gx = Float64List((nx + 1) * (ny + 1));
  final gy = Float64List((nx + 1) * (ny + 1));
  for (var j = 0; j <= ny; j++) {
    for (var i = 0; i <= nx; i++) {
      final inner = i > 0 && i < nx && j > 0 && j < ny;
      final jx = inner ? (rng.nextDouble() - .5) * .7 : 0.0;
      final jy = inner ? (rng.nextDouble() - .5) * .7 : 0.0;
      gx[j * (nx + 1) + i] = left + (i + jx) * width / nx;
      gy[j * (nx + 1) + i] = top + (j + jy) * height / ny;
    }
  }
  final ox = left + width * (.25 + .5 * rng.nextDouble());
  final oy = top + height * (.25 + .5 * rng.nextDouble());
  final sx = srcWidth / width, sy = srcHeight / height;
  final out = <DebrisFragment>[];
  for (var j = 0; j < ny; j++) {
    for (var i = 0; i < nx; i++) {
      final a = j * (nx + 1) + i, b = a + 1;
      final c = a + nx + 1, d = c + 1;
      // Alternate the diagonal so the triangles do not all lean one way.
      final quad = (i + j).isEven ? [a, b, d, a, d, c] : [a, b, c, b, d, c];
      final rest = Float32List(12), tex = Float32List(12);
      var mx = 0.0, my = 0.0;
      for (var v = 0; v < 6; v++) {
        final x = gx[quad[v]], y = gy[quad[v]];
        rest[v * 2] = x;
        rest[v * 2 + 1] = y;
        tex[v * 2] = srcLeft + (x - left) * sx;
        tex[v * 2 + 1] = srcTop + (y - top) * sy;
        mx += x / 6;
        my += y / 6;
      }
      final dx = mx - ox, dy = my - oy;
      final dist = math.sqrt(dx * dx + dy * dy);
      final ux = dist > 1e-6 ? dx / dist : (rng.nextDouble() - .5);
      final uy = dist > 1e-6 ? dy / dist : (rng.nextDouble() - .5);
      final push = 10 + 22 * rng.nextDouble();
      out.add(
        DebrisFragment(
          rest: rest,
          tex: tex,
          cx: mx,
          cy: my,
          delay: nx * ny == 1 ? 0 : dist / crackSpeed,
          vx: ux * push,
          vy: uy * push - 6,
          spin: (rng.nextDouble() - .5) * 2.4,
        ),
      );
    }
  }
  return out;
}

/// The burn of one fragment [t] seconds after it broke free, over [life]
/// seconds: (glow, char, alpha, scale). Glow peaks early and flickers out;
/// the char darkens it; it shrinks and fades in the last part of its life.
({double glow, double char, double alpha, double scale}) debrisBurn(
  double t,
  double life,
  int flickerSeed,
) {
  if (t <= 0) return (glow: 0, char: 0, alpha: 1, scale: 1);
  final u = (t / life).clamp(0.0, 1.0);
  final rise = (t / .12).clamp(0.0, 1.0);
  final flicker = .85 + .15 * math.sin(t * 23 + flickerSeed);
  final glow = rise * (1 - ((u - .15) / .55).clamp(0.0, 1.0)) * flicker;
  final char = ((u - .2) / .5).clamp(0.0, 1.0) * .8;
  final alpha = 1 - ((u - .55) / .45).clamp(0.0, 1.0);
  final scale = 1 - .35 * ((u - .3) / .7).clamp(0.0, 1.0);
  return (glow: glow, char: char, alpha: alpha, scale: scale);
}
