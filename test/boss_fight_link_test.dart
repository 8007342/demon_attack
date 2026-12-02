import 'dart:io';

import 'package:demon_attack/game/boss_painter.dart';
import 'package:demon_attack/game/boss_rig_hero_atlas.dart';
import 'package:demon_attack/game/boss_rig_parts.dart';
import 'package:demon_attack/game/model.dart';
import 'package:demon_attack/widgets/dev_console.dart';
import 'package:flutter_test/flutter_test.dart';

/// boss-live-a5000: the console URL's Boss Fight link and the rig-v2 hero
/// art's table (boss-fight-console 4.5).
void main() {
  group('BossFightLink', () {
    test('no fight parameter: no link', () {
      expect(BossFightLink.parse(const {}), isNull);
      expect(BossFightLink.parse(const {'set': 'thorn'}), isNull);
    });

    test('run, set by name, difficulty, flags and art', () {
      final sets = BossFightOptions.setsOf(4);
      final name = sets.last.substring(sets.last.indexOf('-') + 1);
      final link = BossFightLink.parse({
        'fight': '5',
        'set': name,
        'difficulty': 'HARD',
        'decay': '1',
        'ascent': 'true',
        'art': 'rig',
        'go': '1',
      })!;
      expect(link.route, 4);
      expect(BossFightOptions.hullOf(4, link.set), endsWith('-$name'));
      expect(link.difficulty, Difficulty.hard);
      expect(link.options.decay, isTrue);
      expect(link.options.ascent, isTrue);
      expect(link.options.art, BossFightArt.rig);
      expect(link.go, isTrue);
      expect(link.start.bossFight, isNotNull);
      expect(link.start.route, 4);
    });

    test('out-of-range and unknown values fall back', () {
      final link = BossFightLink.parse({
        'fight': '9',
        'set': '99',
        'difficulty': 'impossible',
        'art': 'sketch',
      })!;
      expect(link.route, 4);
      expect(link.set, BossFightOptions.setsOf(4).length - 1);
      expect(link.difficulty, Difficulty.normal);
      expect(link.options.art, BossFightArt.auto);
      expect(link.go, isFalse);
      expect(link.options.decay, isFalse);
    });
  });

  group('rig-v2 hero art', () {
    test('every packed hull is a hero hull with rig geometry', () {
      for (final MapEntry(:key, :value) in BossRigHeroAtlas.hulls.entries) {
        expect(value.key, key);
        expect(BossPainter.packed, contains(key), reason: key);
        expect(bossRigParts, contains(key), reason: key);
        expect(value.pages, isNotEmpty);
        expect(value.layers, isNotEmpty);
      }
    });

    test('layers sit on their pages and name rig parts', () {
      for (final MapEntry(:key, :value) in BossRigHeroAtlas.hulls.entries) {
        final ids = {for (final p in bossRigParts[key]!) p.id};
        for (final l in value.layers) {
          expect(l.page, inInclusiveRange(0, value.pages.length - 1));
          expect(l.x, greaterThanOrEqualTo(0));
          expect(l.y, greaterThanOrEqualTo(0));
          expect(l.x + l.w, lessThanOrEqualTo(2048), reason: l.id);
          expect(l.ppu, greaterThan(0));
          // Every rig part with a layer is drawn from the atlas (the body
          // layers that never break away need not be catalogue parts).
          if (ids.contains(l.id)) continue;
          expect(
            l.id.contains('#') || !l.id.contains('.'),
            isTrue,
            reason: '$key ${l.id}',
          );
        }
      }
    });

    // --- boss-debris-edges: a part without its own layer would fly as a
    // rectangular crop of the hull (a boxy chunk with its neighbours).
    test('every breakaway part of a rig hull has its own layer', () {
      for (final MapEntry(:key, :value) in BossRigHeroAtlas.hulls.entries) {
        final ids = {for (final l in value.layers) l.id, ...value.hidden};
        final missing = [
          for (final p in bossRigParts[key]!)
            if (!ids.contains(p.id)) p.id,
        ];
        expect(missing, isEmpty, reason: key);
      }
    });

    // --- boss-destruction: page names are Flame-relative (assets/images/
    // is prefixed by the loader); a wrong name failed every load silently.
    test('every rig page is an asset under assets/images/', () {
      for (final h in BossRigHeroAtlas.hulls.values) {
        for (final page in h.pages) {
          expect(page.startsWith('assets/'), isFalse, reason: page);
          expect(
            File('assets/images/$page').existsSync(),
            isTrue,
            reason: page,
          );
        }
      }
    });

    test('the console marks a rig hull and the painter keys its art', () {
      for (final key in BossRigHeroAtlas.hulls.keys) {
        final assets = BossPainter.assetsOf('$key${BossPainter.rigSuffix}');
        expect(assets, containsAll(BossRigHeroAtlas.hulls[key]!.pages));
        expect(assets, containsAll(BossPainter.assetsOf(key)));
      }
    });
  });
}
