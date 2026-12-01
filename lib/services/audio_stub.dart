void audioUnlock() {}
void audioSfx(String name) {}
void audioMute(bool muted) {}
void audioPause() {}
void audioResume() {}
void audioIntensity(int tier) {}
void audioAccent(String name) {}
void audioAccentAt(String name, double inSeconds, double fallbackIn) {}
void audioFleetIntact() {}
void audioSetLevel(String channel, String level) {}
String audioLevel(String channel) => 'full';
void audioPowerLayer(int active, bool falling) {}

// --- adaptive-soundtrack: the score player (web/audio/demon-score.js). Off the
// web there is no score: a move reports -2 (nothing plays).
double audioSong(Map<String, Object?> move) => -2;
double audioTime() => -1;
({String song, String section, double start})? audioScorePosition() => null;

// --- sample-bank: the score's sample-bank switch (off the web: no bank).
bool audioScoreBank() => false;
bool audioSetScoreBank(bool on) => false;
({bool on, int loaded, int sprites, int decodedBytes, int sampled})?
audioScoreBankState() => null;

/// studio-production: no production chain off the web.
ScoreProduction? audioScoreProduction() => null;
ScoreProduction? audioSetScoreProduction({int? rung, List<String>? off}) =>
    null;

/// The sampled score's production chain as the player reports it.
typedef ScoreProduction = ({
  bool available,
  int rung,
  String name,
  int? wanted,
  int? defaultRung,
  List<String> off,
  double outputDb,
  double trimDb,
});
