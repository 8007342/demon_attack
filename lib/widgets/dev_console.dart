// The /console route: start a fresh run at any sector, route and difficulty.
//
// Runs launched here are review runs: one life, 0 points, and never ranked.
// They skip no rule of play, but the top-10 board, the initials entry, the
// saved checkpoint and the unlock history are all closed to them
// (ArcadeModel.startAt with console: true; ArcadePage reads model.ranked).
import 'package:flutter/material.dart';

import '../game/boss_atlas.dart'; // --- boss-fight-console
import '../game/boss_grammar.dart'; // --- boss-fight-console
import '../game/boss_rig_hero_atlas.dart'; // --- boss-fight-link
import '../game/model.dart';
import '../game/scene.dart' show ink, mint, gold;
import '../review/dev_nav.dart';
import '../review/page_notes.dart';
import '../review/review_notes.dart';
import '../services/audio.dart';
import 'score_listening_panel.dart'; // --- adaptive-soundtrack

/// Path of the console page.
const consoleRoute = '/console';

/// What console notes are attached to: the page as a whole.
final consoleNotesAsset = ReviewAsset(
  kind: ReviewKind.page,
  id: 'console',
  title: 'Console',
  source: 'lib/widgets/dev_console.dart (/console)',
);

/// Whether [path] (a browser path or route name) names the console page.
bool isConsoleRoute(String? path) {
  if (path == null) return false;
  var p = Uri.tryParse(path)?.path ?? path;
  while (p.length > 1 && p.endsWith('/')) {
    p = p.substring(0, p.length - 1);
  }
  return p.toLowerCase() == consoleRoute;
}

/// Where a console run begins; consumed by ArcadePage.
@immutable
class ConsoleStart {
  const ConsoleStart({
    this.difficulty = Difficulty.normal,
    this.sector = 1,
    this.route = 0,
    this.wave = 1,
    this.bonus,
    this.carrier = ConsoleCarrier.fight,
    this.bossFight,
  });

  /// --- boss-fight-console: a Boss Fight (null: any other console run).
  final BossFightOptions? bossFight;

  /// --- boss-fight-console: the carrier of [route] at once, 20 lives,
  /// never ranked; its end returns to the console.
  factory ConsoleStart.bossFight({
    Difficulty difficulty = Difficulty.normal,
    int route = 0,
    BossFightOptions options = const BossFightOptions(),
  }) => ConsoleStart(
    difficulty: difficulty,
    sector: 5,
    route: route,
    wave: ArcadeModel.wavesFor(sector: 5, route: route),
    carrier: options.decay ? ConsoleCarrier.decay : ConsoleCarrier.fight,
    bossFight: options,
  );

  /// --- console boss launcher (C2): how sector 5 begins.
  final ConsoleCarrier carrier;
  final Difficulty difficulty;

  /// --- bonus levels: the id of a bonus level this sector becomes
  /// (sectors 1-4 only); null: the regular sector.
  final String? bonus;

  /// Sector 1-5 (5 is the carrier).
  final int sector;

  /// Zero-based route (run 1 = route 0).
  final int route;
  final int wave;

  /// The carrier of [route]: its own wave, after the loom waves
  /// (boss-grandeur; sector 5 wave 1 is the loom).
  factory ConsoleStart.boss({
    Difficulty difficulty = Difficulty.normal,
    int route = 0,
    ConsoleCarrier carrier = ConsoleCarrier.fight,
  }) => ConsoleStart(
    difficulty: difficulty,
    sector: 5,
    route: route,
    wave: carrier == ConsoleCarrier.approach
        ? 1
        : ArcadeModel.wavesFor(sector: 5, route: route),
    carrier: carrier,
  );

  /// The first sentinel wave on [route] (at least route 1), preferring
  /// [sector] when it has one.
  factory ConsoleStart.sentinel({
    Difficulty difficulty = Difficulty.normal,
    int sector = 2,
    int route = 1,
  }) {
    final r = route < 1 ? 1 : route;
    final order = [sector, 1, 2, 3, 4];
    for (final s in order) {
      final w = ArcadeModel.sentinelWave(
        difficulty: difficulty,
        sector: s,
        route: r,
      );
      if (w != null) {
        return ConsoleStart(
          difficulty: difficulty,
          sector: s,
          route: r,
          wave: w,
        );
      }
    }
    // Sector 2's last wave always qualifies on route >= 1; keep a fallback.
    return ConsoleStart(
      difficulty: difficulty,
      sector: 2,
      route: r,
      wave: ArcadeModel.wavesFor(sector: 2, route: r),
    );
  }

  void applyTo(ArcadeModel model) {
    // --- boss-fight-console
    final fight = bossFight;
    if (fight != null) {
      model.startBossFight(
        difficulty: difficulty,
        route: route,
        decay: fight.decay,
        runSeed: BossFightOptions.seedFor(route, fight.set),
      );
      return;
    }
    model.startAt(
      difficulty: difficulty,
      sector: sector,
      route: route,
      // Sector 5 is the carrier: its fight straight away (its own wave,
      // the approach and launch waves skipped), or the approach.
      wave: sector == 5
          ? (carrier == ConsoleCarrier.approach ? 1 : null)
          : wave,
      console: true,
      bonus: bonus,
    );
    model.consoleDecay = sector == 5 && carrier == ConsoleCarrier.decay;
  }

  String get label => bossFight != null
      ? 'BOSS FIGHT · RUN ${route + 1} · '
            '${BossFightOptions.setLabel(route, bossFight!.set)}'
      : 'RUN ${route + 1} · SECTOR $sector${sector == 5 ? '' : ' · WAVE $wave'}';
}

/// --- boss-fight-console: the Boss Fight's choices beyond the run and the
/// difficulty. A later option (boss-ascent's `ascent`) is one more field
/// here, read in [ConsoleStart.applyTo].
@immutable
class BossFightOptions {
  const BossFightOptions({
    this.set = 0,
    this.decay = false,
    this.ascent = false,
    this.art = BossFightArt.auto,
  });

  /// --- boss-fight-link: which art the carrier wears (presentation only).
  final BossFightArt art;

  /// Index into [setsOf] (the run's live carriers; run 1 has three).
  final int set;

  /// The console's fast-forwarded decay (one step every 2.5 s).
  final bool decay;

  /// --- boss-ascent: the climb prototype (presentation only: the camera
  /// climbs through the transformation, the world below shrinks under a
  /// cloud deck and the hull grows into the next of its set). The page
  /// hands it to the scene's `BossDirector.ascent`; the model never sees it.
  final bool ascent;

  /// The live carrier hulls of run [route] (zero-based): its baked set
  /// combinations that are packed (`art/families/alien-carriers.json`).
  static List<String> setsOf(int route) {
    final packed = BossHeroAtlas.hulls.keys.toSet();
    final all = BossGrammar.baked[route.clamp(0, 4)];
    final live = [
      for (final k in all)
        if (packed.contains(k)) k,
    ];
    return live.isEmpty ? all : live;
  }

  /// The set's name as the code calls it (`carrier1-thorn` → `THORN`).
  static String setLabel(int route, int set) {
    final sets = setsOf(route);
    final key = sets[set.clamp(0, sets.length - 1)];
    return key.substring(key.indexOf('-') + 1).toUpperCase();
  }

  /// The hull key of [set] on run [route].
  static String hullOf(int route, int set) {
    final sets = setsOf(route);
    return sets[set.clamp(0, sets.length - 1)];
  }

  /// The first run seed (from 1) whose carrier on [route] is [set]: the
  /// set comes from the seed, as in a real run (`BossGrammar.variantFor`).
  static int seedFor(int route, int set) {
    final want = hullOf(route, set);
    final packed = BossHeroAtlas.hulls.keys.toSet();
    for (var seed = 1; seed < 1 << 16; seed++) {
      final a = BossGrammar.forRun(
        route: route,
        variant: BossGrammar.variantFor(seed, route),
        packed: packed,
      );
      if (a.hull == want) return seed;
    }
    return 1;
  }
}

/// --- boss-fight-link: the carrier's art in a Boss Fight. [auto] wears the
/// rig-v2 hero layers when the hull has them (`BossRigHeroAtlas`), else the
/// projection bake; [bake] always the bake; [rig] the rig-v2 layers when
/// present (the console marks a hull without them).
enum BossFightArt {
  auto('AUTO'),
  bake('BAKE (V3)'),
  rig('RIG V2 HERO');

  const BossFightArt(this.label);
  final String label;
}

/// --- boss-fight-link: a Boss Fight from the console URL's query.
/// `fight` is the run (1-5; required), `set` an index from 0 or a set name
/// (`thorn`), `difficulty` a [Difficulty] name, `decay`/`ascent`/`go` 1 or
/// true, `art` auto|bake|rig.
@immutable
class BossFightLink {
  const BossFightLink({
    required this.route,
    required this.set,
    required this.difficulty,
    required this.options,
    required this.go,
  });
  final int route, set;
  final Difficulty difficulty;
  final BossFightOptions options;
  final bool go;

  ConsoleStart get start => ConsoleStart.bossFight(
    difficulty: difficulty,
    route: route,
    options: options,
  );

  static bool _on(String? v) => v == '1' || v == 'true' || v == 'yes';

  static BossFightLink? parse(Map<String, String> q) {
    final run = int.tryParse(q['fight'] ?? '');
    if (run == null) return null;
    final route = (run - 1).clamp(0, 4);
    final sets = BossFightOptions.setsOf(route);
    final s = (q['set'] ?? '').toLowerCase();
    var set = int.tryParse(s) ?? -1;
    if (set < 0) {
      set = sets.indexWhere((k) => k.endsWith('-$s'));
    }
    set = set.clamp(0, sets.length - 1);
    final d = Difficulty.values.firstWhere(
      (d) => d.name == (q['difficulty'] ?? '').toLowerCase(),
      orElse: () => Difficulty.normal,
    );
    final art = BossFightArt.values.firstWhere(
      (a) => a.name == (q['art'] ?? '').toLowerCase(),
      orElse: () => BossFightArt.auto,
    );
    return BossFightLink(
      route: route,
      set: set,
      difficulty: d,
      options: BossFightOptions(
        set: set,
        decay: _on(q['decay']),
        ascent: _on(q['ascent']),
        art: art,
      ),
      go: _on(q['go']),
    );
  }
}

/// --- boss-fight-console: how the last Boss Fight went (the console shows
/// it on return; one per page view, never stored).
@immutable
class BossFightOutcome {
  const BossFightOutcome({
    required this.start,
    required this.result,
    required this.seconds,
    required this.shipsLost,
  });
  final ConsoleStart start;
  final BossFightResult result;
  final int seconds, shipsLost;

  String get label {
    final m = seconds ~/ 60, s = (seconds % 60).toString().padLeft(2, '0');
    return 'LAST FIGHT · ${start.label.replaceFirst('BOSS FIGHT · ', '')} · '
        '${start.difficulty.name.toUpperCase()} · '
        '${result == BossFightResult.won ? 'WON' : 'LOST'} · $m:$s · '
        '$shipsLost ${shipsLost == 1 ? 'SHIP' : 'SHIPS'} LOST';
  }
}

/// The last Boss Fight's outcome (set by ArcadePage as it returns).
final lastBossFight = ValueNotifier<BossFightOutcome?>(null);

/// --- console boss launcher (operator C2): the carrier's approach (its
/// launch waves), its fight straight away, or its fight with the decay
/// fast-forwarded (shield → armour → modules → collapse, one step every
/// [ArcadeModel.consoleDecaySeconds]).
enum ConsoleCarrier {
  approach('APPROACH'),
  fight('FIGHT'),
  decay('FAST DECAY');

  const ConsoleCarrier(this.label);
  final String label;
}

/// The console page. [onStart] launches a run; the app pushes ArcadePage.
class DevConsolePage extends StatefulWidget {
  const DevConsolePage({
    super.key,
    required this.onStart,
    this.galleryUrl,
    this.query = const {},
  });
  final void Function(BuildContext context, ConsoleStart start) onStart;

  /// --- boss-fight-link: the console URL's query (`/console?fight=1&set=thorn
  /// &difficulty=hard&decay=1&ascent=1&art=rig&go=1`): presets the Boss Fight
  /// panel; `go=1` launches the fight on load (see [BossFightLink]).
  final Map<String, String> query;

  /// Link to the art gallery build, or null to hide it.
  final String? galleryUrl;

  @override
  State<DevConsolePage> createState() => _DevConsolePageState();
}

class _DevConsolePageState extends State<DevConsolePage> {
  Difficulty difficulty = Difficulty.normal;
  int sector = 1;
  int route = 0;

  /// --- bonus levels: 0 = the regular sector, n = bonusLevels[n - 1].
  int bonus = 0;

  /// --- console boss launcher (C2).
  ConsoleCarrier carrier = ConsoleCarrier.fight;

  /// --- boss-fight-console: the set of the run's carrier, the decay.
  int fightSet = 0;
  bool fightDecay = false;
  bool fightAscent = false; // --- boss-ascent
  BossFightArt fightArt = BossFightArt.auto; // --- boss-fight-link
  String? get _bonusId =>
      bonus == 0 || sector == 5 ? null : bonusLevels[bonus - 1].id;

  static const _dim = Color(0xFF8D9EB3);
  static const _faint = Color(0xFF52677E);
  static const _line = Color(0xFF2B4254);
  static const _panel = Color(0xC9081220);
  static const _sectorNames = [
    '',
    'KRYBOR',
    'RINGFALL',
    'EMBER MOON',
    'THE HOLLOW',
    'THE CARRIER',
  ];

  void _launch(ConsoleStart start) {
    // Unlock audio inside the user gesture; the arcade page starts after.
    audioUnlock();
    widget.onStart(context, start);
  }

  // --- boss-fight-link: preset the panel from the URL, and launch on `go`.
  @override
  void initState() {
    super.initState();
    final link = BossFightLink.parse(widget.query);
    if (link == null) return;
    route = link.route;
    fightSet = link.set;
    difficulty = link.difficulty;
    fightDecay = link.options.decay;
    fightAscent = link.options.ascent;
    fightArt = link.options.art;
    if (link.go) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        // No user gesture here: the browser keeps audio locked until the
        // first tap in the arcade (which unlocks it as usual).
        widget.onStart(context, link.start);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sentinel = ConsoleStart.sentinel(
      difficulty: difficulty,
      sector: sector == 5 ? 2 : sector,
      route: route,
    );
    final waves = ArcadeModel.wavesFor(sector: sector, route: route);
    final sentinelHere = ArcadeModel.sentinelWave(
      difficulty: difficulty,
      sector: sector,
      route: route,
    );
    return Scaffold(
      backgroundColor: ink,
      // Notes on the console and the runs started from it, shared with the
      // studio and the gallery (lib/review/page_notes.dart).
      floatingActionButton: PageNotesButton(asset: consoleNotesAsset),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            key: const ValueKey('console-scroll'),
            padding: const EdgeInsets.fromLTRB(16, 28, 16, 40),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _label('KRYBOR / DEFENSE SYSTEM', const Color(0xFF94A6B8), 9),
                  const SizedBox(height: 18),
                  const FittedBox(
                    child: Text(
                      'CONSOLE',
                      style: TextStyle(
                        fontSize: 54,
                        height: 1,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 10,
                        color: mint,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _label(
                    'JUMP TO ANY SECTOR · 1 LIFE · 0 POINTS · NOT RANKED',
                    _dim,
                    9,
                  ),
                  const SizedBox(height: 26),
                  _panelBox([
                    _heading('DIFFICULTY'),
                    _choices(
                      'difficulty',
                      [for (final d in Difficulty.values) d.name.toUpperCase()],
                      Difficulty.values.indexOf(difficulty),
                      (i) => setState(() => difficulty = Difficulty.values[i]),
                    ),
                    const SizedBox(height: 18),
                    _heading('RUN'),
                    _choices(
                      'run',
                      ['1', '2', '3', '4', '5'],
                      route,
                      (i) => setState(() => route = i),
                    ),
                    const SizedBox(height: 18),
                    _heading('SECTOR'),
                    _choices(
                      'sector',
                      ['1', '2', '3', '4', '5'],
                      sector - 1,
                      (i) => setState(() => sector = i + 1),
                    ),
                    const SizedBox(height: 10),
                    _label(
                      sector == 5
                          ? 'CARRIER · BOSS FORM ${route + 1}'
                          : '${_sectorNames[sector]} · $waves WAVES · '
                                '${sentinelHere == null ? 'NO SENTINEL' : 'SENTINEL W$sentinelHere'}',
                      _dim,
                      8,
                    ),
                    const SizedBox(height: 18),
                    if (sector == 5) ...[
                      // --- console boss launcher (C2): bonus levels never
                      // replace the carrier, so its row picks how the
                      // carrier begins (LAUNCH and BOSS).
                      _heading('CARRIER'),
                      _choices(
                        'carrier',
                        [for (final c in ConsoleCarrier.values) c.label],
                        carrier.index,
                        (i) =>
                            setState(() => carrier = ConsoleCarrier.values[i]),
                      ),
                    ] else ...[
                      // --- bonus levels: play this sector as a bonus level.
                      _heading('BONUS LEVEL'),
                      _choices(
                        'bonus',
                        ['NONE', for (final b in bonusLevels) b.label],
                        bonus,
                        (i) => setState(() => bonus = i),
                      ),
                    ],
                  ]),
                  const SizedBox(height: 16),
                  FilledButton(
                    key: const ValueKey('console-launch'),
                    onPressed: () => _launch(
                      sector == 5
                          ? ConsoleStart.boss(
                              difficulty: difficulty,
                              route: route,
                              carrier: carrier,
                            )
                          : ConsoleStart(
                              difficulty: difficulty,
                              sector: sector,
                              route: route,
                              bonus: _bonusId,
                            ),
                    ),
                    child: Text(
                      'LAUNCH · RUN ${route + 1} · SECTOR $sector  →',
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          key: const ValueKey('console-boss'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: gold,
                            side: const BorderSide(color: Color(0xFF6B5A33)),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 20,
                            ),
                          ),
                          onPressed: () => _launch(
                            ConsoleStart.boss(
                              difficulty: difficulty,
                              route: route,
                              carrier: carrier,
                            ),
                          ),
                          child: const Text('BOSS'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          key: const ValueKey('console-sentinel'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 20,
                            ),
                          ),
                          onPressed: () => _launch(sentinel),
                          child: const Text('SENTINEL'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _label(
                          'CARRIER · RUN ${route + 1} · ${carrier.label}',
                          _faint,
                          8,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: _label(sentinel.label, _faint, 8)),
                    ],
                  ),
                  // --- dev-pages-overhaul: the dev pages' navigation (the
                  // gallery's scenes and the asset review studio).
                  if (widget.galleryUrl != null) ...[
                    const SizedBox(height: 22),
                    const DevNavBar(current: DevPage.console),
                  ],
                  // --- boss-fight-console: the Boss Fight panel.
                  const SizedBox(height: 22),
                  _bossFightPanel(),
                  // --- adaptive-soundtrack: hear the score's sections and
                  // transitions, driven by the game's own events.
                  const SizedBox(height: 22),
                  const ScoreListeningPanel(),
                  const SizedBox(height: 18),
                  _label(
                    'EARLIER RUNS COUNT AS WON · NO TOP 10 · NO SAVED RUN',
                    _faint,
                    8,
                  ),
                  const SizedBox(height: 12),
                  const DevFooter(page: DevPage.console),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- boss-fight-console: run, set, difficulty and decay, then FIGHT.
  Widget _bossFightPanel() {
    final sets = BossFightOptions.setsOf(route);
    final set = fightSet.clamp(0, sets.length - 1);
    final start = ConsoleStart.bossFight(
      difficulty: difficulty,
      route: route,
      options: BossFightOptions(
        set: set,
        decay: fightDecay,
        ascent: fightAscent,
        art: fightArt,
      ),
    );
    return Container(
      key: const ValueKey('console-fight-panel'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _panel,
        border: Border.all(color: const Color(0xFF6B5A33)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading('BOSS FIGHT'),
          _label('THE CARRIER AT ONCE · 20 LIVES · NOT RANKED', _dim, 8),
          const SizedBox(height: 14),
          _heading('RUN'),
          _choices(
            'fight-run',
            ['1', '2', '3', '4', '5'],
            route,
            (i) => setState(() {
              route = i;
              fightSet = 0;
            }),
          ),
          if (sets.length > 1) ...[
            const SizedBox(height: 14),
            _heading('SET'),
            _choices(
              'fight-set',
              [
                for (var i = 0; i < sets.length; i++)
                  BossFightOptions.setLabel(route, i),
              ],
              set,
              (i) => setState(() => fightSet = i),
            ),
          ],
          const SizedBox(height: 14),
          _heading('DIFFICULTY'),
          _choices(
            'fight-difficulty',
            [for (final d in Difficulty.values) d.name.toUpperCase()],
            Difficulty.values.indexOf(difficulty),
            (i) => setState(() => difficulty = Difficulty.values[i]),
          ),
          const SizedBox(height: 14),
          _heading('DECAY'),
          _choices(
            'fight-decay',
            ['REAL FIGHT', 'FAST DECAY'],
            fightDecay ? 1 : 0,
            (i) => setState(() => fightDecay = i == 1),
          ),
          // --- boss-ascent: the climb prototype.
          const SizedBox(height: 14),
          _heading('ASCENT'),
          _choices(
            'fight-ascent',
            ['LEVEL FLIGHT', 'CLIMB (PROTOTYPE)'],
            fightAscent ? 1 : 0,
            (i) => setState(() => fightAscent = i == 1),
          ),
          // --- boss-fight-link: the carrier's art.
          const SizedBox(height: 14),
          _heading('ART'),
          _choices(
            'fight-art',
            [for (final a in BossFightArt.values) a.label],
            fightArt.index,
            (i) => setState(() => fightArt = BossFightArt.values[i]),
          ),
          const SizedBox(height: 8),
          _label(
            '${BossFightOptions.hullOf(route, set)}'
            '${BossRigHeroAtlas.hulls.containsKey(BossFightOptions.hullOf(route, set)) ? ' · RIG V2 HERO ART' : ' · BAKE ONLY'}',
            _faint,
            8,
          ),
          const SizedBox(height: 14),
          FilledButton(
            key: const ValueKey('console-fight'),
            style: FilledButton.styleFrom(backgroundColor: gold),
            onPressed: () => _launch(start),
            child: Text(
              'FIGHT · RUN ${route + 1} · ${BossFightOptions.setLabel(route, set)}'
              ' · ${difficulty.name.toUpperCase()}  →',
              textAlign: TextAlign.center,
            ),
          ),
          ValueListenableBuilder<BossFightOutcome?>(
            valueListenable: lastBossFight,
            builder: (_, last, _) => last == null
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      last.label,
                      key: const ValueKey('console-fight-last'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 8,
                        letterSpacing: 1.5,
                        height: 1.4,
                        color: last.result == BossFightResult.won
                            ? mint
                            : const Color(0xFFFF7A6B),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _panelBox(List<Widget> children) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: _panel,
      border: Border.all(color: _line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(fontSize: 9, letterSpacing: 2, color: gold),
    ),
  );

  Widget _choices(
    String id,
    List<String> labels,
    int selected,
    ValueChanged<int> onSelect,
  ) => Row(
    children: [
      for (var i = 0; i < labels.length; i++) ...[
        if (i > 0) const SizedBox(width: 6),
        Expanded(
          child: TextButton(
            key: ValueKey('console-$id-$i'),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              shape: const RoundedRectangleBorder(),
              foregroundColor: i == selected ? ink : const Color(0xFFD7E5EF),
              backgroundColor: i == selected ? mint : const Color(0xFF101F2D),
              side: BorderSide(
                color: i == selected ? mint : const Color(0xFF33485A),
              ),
            ),
            onPressed: () => onSelect(i),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                labels[i],
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 2,
                  fontWeight: i == selected ? FontWeight.bold : null,
                ),
              ),
            ),
          ),
        ),
      ],
    ],
  );

  Widget _label(String value, Color color, double size) => Text(
    value,
    textAlign: TextAlign.center,
    style: TextStyle(
      fontSize: size,
      letterSpacing: 1.5,
      color: color,
      height: 1.4,
    ),
  );
}
