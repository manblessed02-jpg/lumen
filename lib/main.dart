import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'animated_scene.dart';
import 'data.dart';
import 'voice.dart';

void main() => runApp(const LumenApp());

const Color cBg = Color(0xFFF6F1E7);
const Color cCard = Color(0xFFFFFDF8);
const Color cTeal = Color(0xFF1D5B66);
const Color cTealSoft = Color(0xFFE6F0F1);
const Color cGold = Color(0xFFD99B26);
const Color cGoldSoft = Color(0xFFFBF3DF);
const Color cInk = Color(0xFF233036);
const Color cMuted = Color(0xFF607078);
const Color cOk = Color(0xFF227A4E);
const Color cOkBg = Color(0xFFE8F6EE);
const Color cBad = Color(0xFFAE3B32);
const Color cBadBg = Color(0xFFFBECEB);
const String kLumenUrl = 'https://manblessed02-jpg.github.io/lumen/';
const String kLumenVersion = 'v3.3.0';

class LumenApp extends StatelessWidget {
  const LumenApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LUMEN — Guidé par la Parole',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: cBg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: cTeal,
          surface: cCard,
        ),
        fontFamily: 'sans-serif',
      ),
      home: const LumenHome(),
    );
  }
}

class _EtudeRevision {
  final Parcours parcours;
  final Etude etude;
  const _EtudeRevision({required this.parcours, required this.etude});
}

class LumenHome extends StatefulWidget {
  const LumenHome({super.key});
  @override
  State<LumenHome> createState() => _LumenHomeState();
}

class _LumenHomeState extends State<LumenHome> {
  final Random _rng = Random();
  bool _enJeu = false;
  bool _modeRevision = false;
  bool _voixActive = true;
  int _parcoursIdx = 0;
  int _etudeIdx = 0;
  int _lumiere = 50;
  int _score = 0;
  int _bonnes = 0;
  int _serie = 0;
  List<Choix> _choixMelanges = <Choix>[];
  List<_EtudeRevision> _fileRevision = <_EtudeRevision>[];
  int _revisionIdx = 0;
  Choix? _selection;
  final Set<String> _faites = <String>{};
  final Set<String> _aRevoir = <String>{};

  @override
  void initState() {
    super.initState();
    _chargerPrefs();
  }

  Future<void> _chargerPrefs() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      setState(() {
        _voixActive = prefs.getBool('lumen_voix') ?? true;
        _score = prefs.getInt('lumen_score') ?? 0;
        _bonnes = prefs.getInt('lumen_bonnes') ?? 0;
        _faites.addAll(prefs.getStringList('lumen_faites') ?? <String>[]);
        _aRevoir.addAll(prefs.getStringList('lumen_a_revoir') ?? <String>[]);
      });
    } catch (_) {}
  }

  Future<void> _sauverPrefs() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool('lumen_voix', _voixActive);
      await prefs.setInt('lumen_score', _score);
      await prefs.setInt('lumen_bonnes', _bonnes);
      await prefs.setStringList('lumen_faites', _faites.toList());
      await prefs.setStringList('lumen_a_revoir', _aRevoir.toList());
    } catch (_) {}
  }

  Parcours get _parcours => _modeRevision
      ? _fileRevision[_revisionIdx].parcours
      : tousLesParcours[_parcoursIdx];

  Etude get _etude => _modeRevision
      ? _fileRevision[_revisionIdx].etude
      : _parcours.etudes[_etudeIdx];

  int get _etudeTotal => _modeRevision ? _fileRevision.length : _parcours.etudes.length;
  int get _etudeNum => _modeRevision ? _revisionIdx + 1 : _etudeIdx + 1;

  void _demarrerParcours(int idx, {int etude = 0}) {
    setState(() {
      _modeRevision = false;
      _parcoursIdx = idx;
      _etudeIdx = etude;
      _enJeu = true;
      _selection = null;
      _melangerChoix();
    });
    if (_voixActive) {
      Voice.narrerQuestion(_etude);
    }
  }

  void _demarrerRevision() {
    final List<_EtudeRevision> liste = <_EtudeRevision>[];
    for (final Parcours p in tousLesParcours) {
      for (final Etude e in p.etudes) {
        if (_aRevoir.contains(e.code)) {
          liste.add(_EtudeRevision(parcours: p, etude: e));
        }
      }
    }
    if (liste.isEmpty) return;
    liste.shuffle(_rng);
    setState(() {
      _modeRevision = true;
      _fileRevision = liste;
      _revisionIdx = 0;
      _enJeu = true;
      _selection = null;
      _melangerChoix();
    });
    if (_voixActive) {
      Voice.narrerQuestion(_etude);
    }
  }

  void _melangerChoix() {
    _choixMelanges = List<Choix>.from(_etude.choix);
    _choixMelanges.shuffle(_rng);
  }

  void _choisir(Choix c) {
    if (_selection != null) return;
    Voice.stopNarration();
    Voice.playSfx(c.ok);
    setState(() {
      _selection = c;
      _score = max(0, _score + c.pts);
      _lumiere = (_lumiere + (c.ok ? 10 : -8)).clamp(15, 100);
      if (c.ok) {
        _bonnes++;
        _serie++;
        _faites.add(_etude.code);
        _aRevoir.remove(_etude.code);
      } else {
        _serie = 0;
        _aRevoir.add(_etude.code);
      }
    });
    _sauverPrefs();
    if (_voixActive) {
      Voice.narrerLecon(_etude);
    }
  }

  void _suivante() {
    Voice.stopNarration();
    if (_modeRevision) {
      if (_revisionIdx + 1 < _fileRevision.length) {
        setState(() {
          _revisionIdx++;
          _selection = null;
          _melangerChoix();
        });
      } else {
        _retourAccueil();
        return;
      }
    } else if (_etudeIdx + 1 < _parcours.etudes.length) {
      setState(() {
        _etudeIdx++;
        _selection = null;
        _melangerChoix();
      });
    } else if (_parcoursIdx + 1 < tousLesParcours.length) {
      setState(() {
        _parcoursIdx++;
        _etudeIdx = 0;
        _selection = null;
        _melangerChoix();
      });
    } else {
      _retourAccueil();
      return;
    }
    if (_voixActive) {
      Voice.narrerQuestion(_etude);
    }
  }

  void _retourAccueil() {
    Voice.stopNarration();
    setState(() {
      _enJeu = false;
      _modeRevision = false;
      _selection = null;
    });
  }

  void _toggleVoix() {
    setState(() => _voixActive = !_voixActive);
    if (!_voixActive) Voice.stopNarration();
    _sauverPrefs();
  }

  void _copierPourWhatsApp(String texte, String confirmation) {
    Clipboard.setData(ClipboardData(text: texte));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(confirmation),
        backgroundColor: cTeal,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _partagerScore() {
    final int total =
        tousLesParcours.fold<int>(0, (int s, Parcours p) => s + p.etudes.length);
    final String msg = '*LUMEN — Guidé par la Parole*\n\n'
        'Mon avancée actuelle :\n'
        '• Études réussies : ${_faites.length}/$total\n'
        '• Bonnes réponses : $_bonnes\n'
        '• Score : $_score pts (série : $_serie)\n\n'
        'Découvrir le jeu biblique :\n$kLumenUrl';
    _copierPourWhatsApp(
      msg,
      'Score copié ! Collez-le directement dans WhatsApp.',
    );
  }

  void _partagerVerite(Etude e) {
    final String msg = '*LUMEN — Vérité biblique du jour*\n'
        '_${e.ref}_\n\n'
        '✕ Idée reçue : ${e.mythe}\n'
        '✓ Vérité : ${e.verite}\n\n'
        'Verset miroir (${e.miroirRef}) :\n« ${e.miroir} »\n\n'
        'À retenir : ${e.enseignement}\n\n'
        'Tester vos connaissances sur LUMEN :\n$kLumenUrl';
    _copierPourWhatsApp(
      msg,
      'Vérité du jour copiée ! Collez-la dans WhatsApp.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _buildTopBar(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                child: _enJeu ? _buildJeu() : _buildAccueil(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
              child: Text(
                'Conçu par le Pasteur DOUKROU JEAN-VICTORIA · $kLumenVersion',
                style: TextStyle(
                  color: cMuted.withValues(alpha: 0.85),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: cCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7DEC9)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: cTeal.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          GestureDetector(
            onTap: _retourAccueil,
            child: Row(
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset(
                    'assets/icon/lumen_logo.png',
                    width: 30,
                    height: 30,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'LUMEN',
                  style: TextStyle(
                    color: cTeal,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.0,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          _pillBtn(
            label: _voixActive ? 'Voix ON' : 'Voix OFF',
            icon: _voixActive
                ? Icons.volume_up_rounded
                : Icons.volume_off_rounded,
            active: _voixActive,
            onTap: _toggleVoix,
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: cGoldSoft,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: cGold.withValues(alpha: 0.45)),
            ),
            child: Text(
              '$_score pts',
              style: const TextStyle(
                color: cInk,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pillBtn({
    required String label,
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? cTeal : cTealSoft,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 15, color: active ? Colors.white : cTeal),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: active ? Colors.white : cTeal,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccueil() {
    final int total =
        tousLesParcours.fold<int>(0, (int s, Parcours p) => s + p.etudes.length);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          height: 220,
          child: AnimatedScene(
            image: 'assets/scenes/lum_bouclier.jpg',
            badge: '$total études · Guidé par la Parole',
            caption:
                '« Le chrétien ne combat pas pour obtenir la victoire, il combat pour demeurer dans la victoire de Christ. »',
            lumiere: _lumiere,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          decoration: BoxDecoration(
            color: cCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE7DEC9)),
          ),
          child: Column(
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: <Widget>[
                  _stat('$_bonnes', 'Bonnes'),
                  _stat('${_faites.length}/$total', 'Études'),
                  _stat('$_serie', 'Série'),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _partagerScore,
                  icon: const Icon(Icons.share_rounded, size: 16, color: cTeal),
                  label: const Text(
                    'Partager mon score sur WhatsApp',
                    style: TextStyle(
                      color: cTeal,
                      fontSize: 12.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: cTealSoft,
                    side: BorderSide(color: cTeal.withValues(alpha: 0.25)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_aRevoir.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          InkWell(
            onTap: _demarrerRevision,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cGoldSoft,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cGold.withValues(alpha: 0.7)),
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: cGold,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.refresh_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'Révision rapide',
                          style: TextStyle(
                            color: cInk,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_aRevoir.length} étude${_aRevoir.length > 1 ? 's' : ''} à revoir (questions ratées uniquement)',
                          style: const TextStyle(color: cMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.play_arrow_rounded,
                    color: cGold,
                    size: 30,
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        const Text(
          '4 parcours doctrinaux (32 études)',
          style: TextStyle(
            color: cTeal,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        ...List<Widget>.generate(tousLesParcours.length, (int idx) {
          final Parcours p = tousLesParcours[idx];
          final int doneCount =
              p.etudes.where((Etude e) => _faites.contains(e.code)).length;
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              onTap: () => _demarrerParcours(idx),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE7DEC9)),
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: cTealSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          '${idx + 1}',
                          style: const TextStyle(
                            color: cTeal,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            p.titre,
                            style: const TextStyle(
                              color: cInk,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${p.etudes.length} études · $doneCount réussie${doneCount > 1 ? 's' : ''}',
                            style: const TextStyle(color: cMuted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.play_circle_fill_rounded,
                      color: cTeal,
                      size: 30,
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _stat(String value, String label) {
    return Column(
      children: <Widget>[
        Text(
          value,
          style: const TextStyle(
            color: cTeal,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            color: cMuted,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildJeu() {
    final Etude e = _etude;
    final String caption = _selection == null
        ? '« ${e.verset} » (${e.ref})'
        : e.enseignement;
    final String prefix = _modeRevision ? 'Révision' : 'Étude';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            TextButton.icon(
              onPressed: _retourAccueil,
              icon: const Icon(Icons.arrow_back_rounded, size: 18, color: cTeal),
              label: const Text(
                'Parcours',
                style: TextStyle(color: cTeal, fontWeight: FontWeight.w700),
              ),
            ),
            const Spacer(),
            Text(
              '$prefix $_etudeNum/$_etudeTotal · Série $_serie',
              style: const TextStyle(
                color: cMuted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 225,
          child: AnimatedScene(
            image: e.imageAsset,
            badge: '${_parcours.titre} · ${e.titre}',
            caption: caption,
            lumiere: _lumiere,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  if (_selection == null) {
                    Voice.narrerQuestion(e);
                  } else {
                    Voice.narrerLecon(e);
                  }
                },
                icon: const Icon(Icons.replay_rounded, size: 18, color: cTeal),
                label: Text(
                  _selection == null
                      ? 'Réécouter la question'
                      : 'Réécouter l’enseignement',
                  style: const TextStyle(
                    color: cTeal,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: cCard,
                  side: const BorderSide(color: Color(0xFFD5CCB8)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE7DEC9)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                e.ref,
                style: const TextStyle(
                  color: cGold,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '« ${e.verset} »',
                style: const TextStyle(
                  color: cInk,
                  fontSize: 14,
                  fontStyle: FontStyle.italic,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                e.question,
                style: const TextStyle(
                  color: cTeal,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        ...List<Widget>.generate(_choixMelanges.length, (int i) {
          final Choix c = _choixMelanges[i];
          final String lettre = <String>['A', 'B', 'C'][i];
          final bool chosen = _selection == c;
          final bool revealed = _selection != null;
          Color bg = cCard;
          Color border = const Color(0xFFE5DCC8);
          Color badgeBg = cTealSoft;
          Color badgeFg = cTeal;
          if (revealed) {
            if (c.ok) {
              bg = cOkBg;
              border = cOk;
              badgeBg = cOk;
              badgeFg = Colors.white;
            } else if (chosen) {
              bg = cBadBg;
              border = cBad;
              badgeBg = cBad;
              badgeFg = Colors.white;
            }
          }
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: revealed ? null : () => _choisir(c),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: border,
                    width: revealed && (c.ok || chosen) ? 1.8 : 1,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(
                          lettre,
                          style: TextStyle(
                            color: badgeFg,
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            c.texte,
                            style: const TextStyle(
                              color: cInk,
                              fontSize: 13.5,
                              height: 1.32,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (revealed && (chosen || c.ok)) ...<Widget>[
                            const SizedBox(height: 6),
                            Text(
                              c.exp,
                              style: TextStyle(
                                color: c.ok ? cOk : cBad,
                                fontSize: 12.2,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
        if (_selection != null) ...<Widget>[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cGoldSoft,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cGold.withValues(alpha: 0.65)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Idée reçue → Vérité biblique',
                  style: TextStyle(
                    color: cTeal,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '✕  ${e.mythe}',
                  style: const TextStyle(color: cBad, fontSize: 12.5, height: 1.3),
                ),
                const SizedBox(height: 4),
                Text(
                  '✓  ${e.verite}',
                  style: const TextStyle(
                    color: cOk,
                    fontSize: 12.8,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  e.contexte,
                  style: const TextStyle(color: cInk, fontSize: 12.6, height: 1.32),
                ),
                const SizedBox(height: 8),
                Text(
                  'Verset miroir (${e.miroirRef}) : « ${e.miroir} »',
                  style: const TextStyle(
                    color: cTeal,
                    fontSize: 12.5,
                    fontStyle: FontStyle.italic,
                    height: 1.32,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'À retenir : ${e.enseignement}',
                  style: const TextStyle(
                    color: cInk,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 1.32,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _partagerVerite(e),
                    icon: const Icon(
                      Icons.share_rounded,
                      size: 16,
                      color: cTeal,
                    ),
                    label: const Text(
                      'Partager cette vérité sur WhatsApp',
                      style: TextStyle(
                        color: cTeal,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: cCard,
                      side: BorderSide(color: cGold.withValues(alpha: 0.7)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: _suivante,
            icon: const Icon(Icons.arrow_forward_rounded, color: Colors.white),
            label: Text(
              _modeRevision
                  ? (_revisionIdx + 1 < _fileRevision.length
                      ? 'Étude suivante à revoir'
                      : 'Terminer la révision')
                  : (_etudeIdx + 1 < _parcours.etudes.length
                      ? 'Étude suivante'
                      : (_parcoursIdx + 1 < tousLesParcours.length
                          ? 'Parcours suivant'
                          : 'Retour à l’accueil')),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 14.5,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: cTeal,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
