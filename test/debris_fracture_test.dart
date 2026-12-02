import 'package:demon_attack/game/debris_fracture.dart';
import 'package:flutter_test/flutter_test.dart';

/// boss-destruction: a released piece cracks into fragments that tile it,
/// sample its own pixels, and burn out.
void main() {
  double area(List<DebrisFragment> fs) {
    var sum = 0.0;
    for (final f in fs) {
      for (var t = 0; t < 2; t++) {
        final r = f.rest;
        final o = t * 6;
        final ax = r[o], ay = r[o + 1], bx = r[o + 2], by = r[o + 3];
        final cx = r[o + 4], cy = r[o + 5];
        sum += ((bx - ax) * (cy - ay) - (cx - ax) * (by - ay)).abs() / 2;
      }
    }
    return sum;
  }

  List<DebrisFragment> crack(double w, double h, {int seed = 7}) => crackPiece(
    left: -w / 2,
    top: -h / 2,
    width: w,
    height: h,
    srcLeft: 100,
    srcTop: 50,
    srcWidth: w * 2,
    srcHeight: h * 2,
    seed: seed,
  );

  test('a large piece cracks into a capped grid that tiles it', () {
    final fs = crack(160, 90);
    expect(fs.length, greaterThan(12));
    expect(fs.length, lessThanOrEqualTo(36));
    expect(area(fs), closeTo(160 * 90, 1e-3));
  });

  test('a small piece stays whole and breaks free at once', () {
    final fs = crack(12, 30);
    expect(fs, hasLength(2)); // 1 x 2 cells at 18 units
    final tiny = crack(8, 8);
    expect(tiny, hasLength(1));
    expect(tiny.single.delay, 0);
  });

  test('texture coordinates stay inside the source pixels', () {
    for (final f in crack(140, 140)) {
      for (var v = 0; v < 6; v++) {
        expect(f.tex[v * 2], inInclusiveRange(100, 100 + 280));
        expect(f.tex[v * 2 + 1], inInclusiveRange(50, 50 + 280));
      }
    }
  });

  test('deterministic, and the crack runs outward over time', () {
    final a = crack(120, 80, seed: 3), b = crack(120, 80, seed: 3);
    expect([for (final f in a) f.delay], [for (final f in b) f.delay]);
    final delays = [for (final f in a) f.delay]..sort();
    expect(delays.first, lessThan(delays.last));
    expect(delays.last, lessThan(.5));
  });

  test('a fragment glows, chars, shrinks and is gone at its end', () {
    final start = debrisBurn(0, 1.8, 1);
    expect(start.alpha, 1);
    expect(start.glow, 0);
    final hot = debrisBurn(.2, 1.8, 1);
    expect(hot.glow, greaterThan(.5));
    final late = debrisBurn(1.5, 1.8, 1);
    expect(late.char, greaterThan(.5));
    expect(late.scale, lessThan(1));
    expect(debrisBurn(1.8, 1.8, 1).alpha, closeTo(0, 1e-9));
  });
}
