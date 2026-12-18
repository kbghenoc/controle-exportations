import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

const fond = Color(0xFF0F172A);
const carte = Color(0xFF1E293B);
const bordure = Color(0xFF243140);
const accent = Color(0xFFF59E0B);
const texte2 = Color(0xFF94A3B8);

void main() => runApp(const App());

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext c) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Controle Exportations',
        theme: ThemeData.dark().copyWith(
          scaffoldBackgroundColor: fond,
          colorScheme: const ColorScheme.dark(primary: accent, surface: carte),
          inputDecorationTheme: InputDecorationTheme(
            filled: true, fillColor: carte,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: bordure)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: bordure)),
          ),
        ),
        home: const Racine(),
      );
}

// ---------- Animation cinematique de demarrage ----------
class Racine extends StatefulWidget { const Racine({super.key}); @override State<Racine> createState() => _RacineState(); }
class _RacineState extends State<Racine> {
  bool intro = true;
  @override Widget build(BuildContext c) => intro
      ? SplashCinematique(onFin: () => setState(() => intro = false))
      : const Demarrage();
}

class SplashCinematique extends StatefulWidget {
  final VoidCallback onFin;
  const SplashCinematique({super.key, required this.onFin});
  @override State<SplashCinematique> createState() => _SplashState();
}
class _SplashState extends State<SplashCinematique> with SingleTickerProviderStateMixin {
  late final AnimationController ctl;
  @override void initState() {
    super.initState();
    ctl = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))..forward();
    ctl.addStatusListener((s) { if (s == AnimationStatus.completed) widget.onFin(); });
  }
  @override void dispose() { ctl.dispose(); super.dispose(); }
  @override Widget build(BuildContext c) {
    final largeur = MediaQuery.of(c).size.width;
    return Scaffold(body: Container(
      decoration: const BoxDecoration(gradient: LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Color(0xFF020617), Color(0xFF0F172A), Color(0xFF1E3A5F)],
      )),
      child: AnimatedBuilder(animation: ctl, builder: (c, _) {
        final t = ctl.value;
        final camionX = -110 + (largeur + 220) * Curves.easeInOut.transform(min(t * 1.15, 1));
        final titreOpacite = ((t - 0.25) / 0.4).clamp(0.0, 1.0);
        return Stack(children: [
          for (int i = 0; i < 26; i++)
            Positioned(
              left: (i * 53) % largeur, top: 40.0 + (i * 37) % 320,
              child: Opacity(opacity: 0.25 + 0.55 * ((t * 3 + i / 26) % 1),
                  child: const Icon(Icons.circle, size: 3, color: Colors.white)),
            ),
          Positioned(left: 0, right: 0, bottom: 190, child: Container(height: 4, color: accent.withOpacity(0.7))),
          Positioned(left: 0, right: 0, bottom: 150, child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(9, (_) => Container(width: 34, height: 5, color: Colors.white24)),
          )),
          Positioned(left: camionX, bottom: 196, child: Icon(Icons.local_shipping, size: 82, color: accent,
              shadows: [Shadow(color: accent.withOpacity(0.8), blurRadius: 28)])),
          Center(child: Opacity(opacity: titreOpacite, child: Transform.translate(
            offset: Offset(0, 20 * (1 - titreOpacite)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('CONTROLE', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900, letterSpacing: 4)),
              const Text('EXPORTATIONS', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900, letterSpacing: 4, color: accent)),
              const SizedBox(height: 8),
              const Text('13 formulaires - Confrontation automatique - Rapport pro',
                  style: TextStyle(color: texte2, fontSize: 12, letterSpacing: 0.5)),
            ]),
          ))),
          Positioned(left: 44, right: 44, bottom: 74, child: Column(children: [
            ClipRRect(borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(value: t, minHeight: 6,
                    backgroundColor: Colors.white12, color: accent)),
            const SizedBox(height: 10),
            Text(t < 0.4 ? 'Chargement des formulaires...' : t < 0.75 ? 'Verification des incoherences...' : 'Preparation du tableau de bord...',
                style: const TextStyle(color: texte2, fontSize: 12)),
          ])),
        ]);
      }),
    ));
  }
}

// ---------- Stockage ----------
Future<List<Map<String, dynamic>>> chargerListe(String cle) async {
  final p = await SharedPreferences.getInstance();
  final s = p.getString(cle);
  if (s == null) return [];
  return (jsonDecode(s) as List).map((e) => Map<String, dynamic>.from(e)).toList();
}
Future<void> sauverListe(String cle, List<Map<String, dynamic>> l) async {
  final p = await SharedPreferences.getInstance();
  await p.setString(cle, jsonEncode(l));
}
String hash(String s) {
  var h = 2166136261;
  for (final u in utf8.encode(s)) { h ^= u; h = (h * 16777619) & 0xFFFFFFFF; }
  return h.toRadixString(16);
}
String maintenant() => DateTime.now().toString().substring(0, 16);
double? nombre(String? s) => double.tryParse((s ?? '').replaceAll(' ', '').replaceAll(',', '.'));
String norm(String s) => s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

// ---------- Definition des 13 formulaires ----------
class Champ { final String cle, label, type; const Champ(this.cle, this.label, [this.type = 't']); }
class FormDef { final String id, titre; final List<Champ> champs; const FormDef(this.id, this.titre, this.champs); }

const communs = [
  Champ('societe', 'Nom societe'), Champ('rccm', 'RCCM'), Champ('lot', 'Numero de lot'),
];
const formulaires = <FormDef>[
  FormDef('F01', 'Demande exportation', [...communs, Champ('produit', 'Produit'), Champ('masse', 'Masse demandee kg', 'n'), Champ('destination', 'Pays destination'), Champ('dateDoc', 'Date de la demande', 'd')]),
  FormDef('F02', 'Licence exportation', [...communs, Champ('licence', 'Numero licence'), Champ('masse', 'Masse autorisee kg', 'n'), Champ('dateDoc', 'Date delivrance licence', 'd'), Champ('dateExpiration', 'Date expiration licence', 'd')]),
  FormDef('F03', 'Certificat origine', [...communs, Champ('origine', 'Zone origine'), Champ('masse', 'Masse kg', 'n'), Champ('dateDoc', 'Date certificat', 'd')]),
  FormDef('F04', 'Analyse laboratoire', [...communs, Champ('teneur', 'Teneur %', 'n'), Champ('masse', 'Masse echantillon kg', 'n'), Champ('datePrelevement', 'Date prelevement', 'd'), Champ('dateDoc', 'Date resultat analyse', 'd')]),
  FormDef('F05', 'Facture commerciale', [...communs, Champ('acheteur', 'Acheteur'), Champ('masse', 'Masse facturee kg', 'n'), Champ('prix', 'Prix unitaire USD', 'n'), Champ('valeur', 'Valeur totale USD', 'n'), Champ('dateDoc', 'Date facture', 'd')]),
  FormDef('F06', 'Declaration douane', [...communs, Champ('declaration', 'Numero declaration'), Champ('masse', 'Masse declaree kg', 'n'), Champ('valeur', 'Valeur declaree USD', 'n'), Champ('dateDoc', 'Date declaration', 'd')]),
  FormDef('F07', 'Evaluation CEEC', [...communs, Champ('masse', 'Masse CEEC kg', 'n'), Champ('prix', 'Prix CEEC USD', 'n'), Champ('valeur', 'Valeur CEEC USD', 'n'), Champ('dateDoc', 'Date evaluation', 'd')]),
  FormDef('F08', 'Autorisation Mines', [...communs, Champ('licence', 'Numero licence'), Champ('masse', 'Masse autorisee kg', 'n'), Champ('prix', 'Prix Mines USD', 'n'), Champ('dateDoc', 'Date autorisation', 'd')]),
  FormDef('F09', 'Bon de chargement', [...communs, Champ('masse', 'Masse chargee kg', 'n'), Champ('camion', 'Plaque camion'), Champ('chauffeur', 'Chauffeur'), Champ('dateDoc', 'Date chargement', 'd')]),
  FormDef('F10', 'Scelle', [...communs, Champ('scelle', 'Numero scelle'), Champ('camion', 'Plaque camion'), Champ('dateDoc', 'Date pose scelle', 'd')]),
  FormDef('F11', 'Transport', [...communs, Champ('camion', 'Plaque camion'), Champ('chauffeur', 'Chauffeur'), Champ('scelle', 'Numero scelle'), Champ('dateDepart', 'Date depart', 'd'), Champ('dateArrivee', 'Date arrivee prevue', 'd')]),
  FormDef('F12', 'Paiement', [...communs, Champ('acheteur', 'Payeur'), Champ('valeur', 'Montant paye USD', 'n'), Champ('banque', 'Banque'), Champ('dateDoc', 'Date paiement', 'd')]),
  FormDef('F13', 'Rapport final', [...communs, Champ('masse', 'Masse finale kg', 'n'), Champ('valeur', 'Valeur finale USD', 'n'), Champ('scelle', 'Numero scelle'), Champ('conclusion', 'Conclusion'), Champ('dateDoc', 'Date rapport', 'd')]),
];

// ---------- Pieces jointes par formulaire (optionnelles) ----------
List<Map<String, dynamic>> piecesToutes(Map<String, dynamic> insp) {
  final res = <Map<String, dynamic>>[];
  final parForm = Map<String, dynamic>.from(insp['piecesParForm'] ?? {});
  for (final f in formulaires) {
    for (final p in ((parForm[f.id] ?? []) as List)) {
      res.add({'formulaire': f.id, 'nom': p['nom'], 'chemin': p['chemin']});
    }
  }
  for (final p in ((insp['pieces'] ?? []) as List)) {
    res.add({'formulaire': 'General', 'nom': p['nom'], 'chemin': p['chemin']});
  }
  return res;
}
int totalPieces(Map<String, dynamic> insp) => piecesToutes(insp).length;

// ---------- Confrontation progressive entre formulaires ----------
int formsRemplis(Map<String, dynamic> insp) {
  final forms = Map<String, dynamic>.from(insp['forms'] ?? {});
  return formulaires.where((f) {
    final m = forms[f.id] as Map?;
    return m != null && m.values.any((e) => e.toString().trim().isNotEmpty);
  }).length;
}
List<String> alertes(Map<String, dynamic> insp) {
  if (formsRemplis(insp) < 2) return [];
  final forms = Map<String, dynamic>.from(insp['forms'] ?? {});
  final a = <String>[];
  String val(String f, String cle) => ((forms[f] as Map?)?[cle] ?? '').toString().trim();
  for (final cle in ['societe', 'rccm', 'lot', 'licence', 'scelle', 'camion', 'acheteur']) {
    final vus = <String, List<String>>{};
    for (final f in formulaires) {
      final v = val(f.id, cle);
      if (v.isNotEmpty) vus.putIfAbsent(norm(v), () => []).add('${f.id}="$v"');
    }
    if (vus.length > 1) a.add('Incoherence $cle : ${vus.values.expand((e) => e).join(' / ')}');
  }
  for (final cle in ['masse', 'prix', 'valeur']) {
    final vals = <String, double>{};
    for (final f in formulaires) {
      final n = nombre(val(f.id, cle));
      if (n != null && n > 0) vals[f.id] = n;
    }
    if (vals.length > 1) {
      final vMin = vals.values.reduce(min), vMax = vals.values.reduce(max);
      if (vMax > 0 && (vMax - vMin) / vMax > 0.005) {
        a.add('Incoherence $cle : ${vals.entries.map((e) => '${e.key}=${e.value}').join(' / ')}');
      }
    }
  }
  final m = nombre(val('F05', 'masse')), p = nombre(val('F05', 'prix')), v = nombre(val('F05', 'valeur'));
  if (m != null && p != null && v != null && v > 0 && ((m * p) - v).abs() / v > 0.005) {
    a.add('F05 calcul faux : masse $m x prix $p = ${m * p} mais valeur ecrite $v');
  }
  DateTime? d(String f, String cle) => DateTime.tryParse(val(f, cle));
  void ordre(String f1, String c1, String l1, String f2, String c2, String l2) {
    final d1 = d(f1, c1), d2 = d(f2, c2);
    if (d1 != null && d2 != null && d1.isAfter(d2)) {
      a.add('Dates contraires : $f1 $l1 = ${val(f1, c1)} apres $f2 $l2 = ${val(f2, c2)}');
    }
  }
  ordre('F04', 'datePrelevement', 'prelevement', 'F04', 'dateDoc', 'resultat analyse');
  ordre('F04', 'dateDoc', 'analyse', 'F08', 'dateDoc', 'autorisation Mines');
  ordre('F08', 'dateDoc', 'autorisation', 'F09', 'dateDoc', 'chargement');
  ordre('F09', 'dateDoc', 'chargement', 'F10', 'dateDoc', 'pose scelle');
  ordre('F10', 'dateDoc', 'scelle', 'F11', 'dateDepart', 'depart');
  ordre('F11', 'dateDepart', 'depart', 'F11', 'dateArrivee', 'arrivee');
  ordre('F02', 'dateDoc', 'licence', 'F02', 'dateExpiration', 'expiration licence');
  final exp = d('F02', 'dateExpiration'), dep = d('F11', 'dateDepart');
  if (exp != null && dep != null && dep.isAfter(exp)) {
    a.add('Licence expiree : F02 expiration = ${val('F02', 'dateExpiration')} avant F11 depart = ${val('F11', 'dateDepart')}');
  }
  if (val('F10', 'dateDoc').isNotEmpty && val('F10', 'scelle').isEmpty) {
    a.add('F10 : date de scelle = ${val('F10', 'dateDoc')} sans numero de scelle');
  }
  return a;
}
String etatConformite(Map<String, dynamic> insp) {
  if (formsRemplis(insp) < 2) return 'EN ATTENTE';
  return alertes(insp).isEmpty ? 'CONFORME' : 'ALERTES';
}
Color couleurEtat(String etat) =>
    etat == 'CONFORME' ? Colors.green.shade800 : etat == 'ALERTES' ? Colors.red.shade800 : Colors.orange.shade800;

// ---------- Demarrage / session ----------
class Demarrage extends StatefulWidget { const Demarrage({super.key}); @override State<Demarrage> createState() => _DemarrageState(); }
class _DemarrageState extends State<Demarrage> {
  Map<String, dynamic>? user; bool pret = false;
  @override void initState() { super.initState(); _init(); }
  Future<void> _init() async {
    final p = await SharedPreferences.getInstance();
    final email = p.getString('session');
    if (email != null) {
      final users = await chargerListe('users');
      final u = users.where((e) => e['email'] == email);
      if (u.isNotEmpty) user = u.first;
    }
    setState(() => pret = true);
  }
  @override Widget build(BuildContext c) {
    if (!pret) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (user == null) return LoginPage(onConnecte: (u) => setState(() => user = u));
    return HomePage(user: user!, onDeconnecte: () => setState(() => user = null));
  }
}

Widget champTexte(TextEditingController ctl, String label,
        {bool secret = false, TextInputType? clavier, bool actif = true}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(controller: ctl, obscureText: secret, keyboardType: clavier, enabled: actif,
          decoration: InputDecoration(labelText: label,
              suffixIcon: actif ? null : const Icon(Icons.lock, size: 17, color: texte2))),
    );
void message(BuildContext c, String t) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(t)));

// ---------- Connexion / inscription / mot de passe oublie ----------
class LoginPage extends StatefulWidget {
  final void Function(Map<String, dynamic>) onConnecte;
  const LoginPage({super.key, required this.onConnecte});
  @override State<LoginPage> createState() => _LoginPageState();
}
class _LoginPageState extends State<LoginPage> {
  final nom = TextEditingController(), email = TextEditingController(), pass = TextEditingController();
  final code = TextEditingController(), nouveauPass = TextEditingController();
  int mode = 0;

  Future<void> _connecter(Map<String, dynamic> u) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('session', u['email']);
    widget.onConnecte(u);
  }
  Future<void> _inscription() async {
    if (nom.text.trim().isEmpty || !email.text.contains('@') || pass.text.length < 6) {
      return message(context, 'Nom, e-mail valide et mot de passe de 6 caracteres minimum');
    }
    final users = await chargerListe('users');
    if (users.any((e) => e['email'] == norm(email.text))) return message(context, 'Compte deja existant, connecte-toi');
    final u = {'nom': nom.text.trim(), 'email': norm(email.text), 'pass': hash(pass.text), 'role': 'Inspecteur'};
    users.add(u); await sauverListe('users', users); _connecter(u);
  }
  Future<void> _connexion() async {
    final users = await chargerListe('users');
    final u = users.where((e) => e['email'] == norm(email.text) && e['pass'] == hash(pass.text));
    if (u.isEmpty) return message(context, 'E-mail ou mot de passe incorrect');
    _connecter(u.first);
  }
  Future<void> _oublie() async {
    final users = await chargerListe('users');
    final i = users.indexWhere((e) => e['email'] == norm(email.text));
    if (i < 0) return message(context, 'Aucun compte avec cet e-mail');
    final c = (100000 + Random().nextInt(900000)).toString();
    users[i]['reset'] = c; await sauverListe('users', users);
    final uri = Uri.parse('mailto:${norm(email.text)}?subject=${Uri.encodeComponent('Code de reinitialisation')}&body=${Uri.encodeComponent('Ton code de reinitialisation : $c')}');
    if (await canLaunchUrl(uri)) { await launchUrl(uri); } else { message(context, 'Aucune application e-mail trouvee'); }
    setState(() => mode = 3);
  }
  Future<void> _reinitialiser() async {
    final users = await chargerListe('users');
    final i = users.indexWhere((e) => e['email'] == norm(email.text));
    if (i < 0 || users[i]['reset'] != code.text.trim() || nouveauPass.text.length < 6) {
      return message(context, 'Code incorrect ou mot de passe trop court');
    }
    users[i]['pass'] = hash(nouveauPass.text); users[i].remove('reset');
    await sauverListe('users', users); message(context, 'Mot de passe change, connecte-toi');
    setState(() => mode = 0);
  }

  @override Widget build(BuildContext c) => Scaffold(
        body: SafeArea(child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: 30),
            const Icon(Icons.local_shipping, size: 64, color: accent),
            const Text('Controle Exportations', textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const Text('Role : Inspecteur', textAlign: TextAlign.center, style: TextStyle(color: texte2)),
            const SizedBox(height: 28),
            if (mode == 1) champTexte(nom, 'Nom complet'),
            champTexte(email, 'E-mail', clavier: TextInputType.emailAddress),
            if (mode == 0 || mode == 1) champTexte(pass, 'Mot de passe', secret: true),
            if (mode == 3) champTexte(code, 'Code recu par e-mail', clavier: TextInputType.number),
            if (mode == 3) champTexte(nouveauPass, 'Nouveau mot de passe', secret: true),
            FilledButton(
              onPressed: () => [_connexion, _inscription, _oublie, _reinitialiser][mode](),
              child: Text(['Se connecter', 'Creer mon compte', 'Envoyer le code par e-mail', 'Changer le mot de passe'][mode]),
            ),
            if (mode == 0) TextButton(onPressed: () => setState(() => mode = 1), child: const Text('Pas encore de compte ? Creer un compte')),
            if (mode == 0) TextButton(onPressed: () => setState(() => mode = 2), child: const Text('Mot de passe oublie ?')),
            if (mode != 0) TextButton(onPressed: () => setState(() => mode = 0), child: const Text('Retour a la connexion')),
          ]),
        )),
      );
}

// ---------- Accueil : donnees separees par compte ----------
class HomePage extends StatefulWidget {
  final Map<String, dynamic> user; final VoidCallback onDeconnecte;
  const HomePage({super.key, required this.user, required this.onDeconnecte});
  @override State<HomePage> createState() => _HomePageState();
}
class _HomePageState extends State<HomePage> {
  int onglet = 0;
  List<Map<String, dynamic>> societes = [], inspections = [], journal = [];
  List<String> emailsChef = [];
  final recherche = TextEditingController();

  String get kSocietes => 'societes_${widget.user['email']}';
  String get kInspections => 'inspections_${widget.user['email']}';
  String get kJournal => 'journal_${widget.user['email']}';
  String get kEmailsChef => 'emailsChef_${widget.user['email']}';

  @override void initState() { super.initState(); _charger(); }
  Future<void> _charger() async {
    societes = await chargerListe(kSocietes);
    inspections = await chargerListe(kInspections);
    journal = await chargerListe(kJournal);
    final p = await SharedPreferences.getInstance();
    emailsChef = p.getStringList(kEmailsChef) ?? [];
    setState(() {});
  }
  Future<void> _log(String action) async {
    journal.insert(0, {'date': maintenant(), 'qui': widget.user['nom'], 'action': action});
    await sauverListe(kJournal, journal);
  }
  Future<void> _sauver() async {
    await sauverListe(kSocietes, societes);
    await sauverListe(kInspections, inspections);
    setState(() {});
  }

  Widget _avatarSociete(Map<String, dynamic> s, double rayon) {
    final logo = (s['logo'] ?? '').toString();
    if (logo.isNotEmpty && File(logo).existsSync()) {
      return CircleAvatar(radius: rayon, backgroundImage: FileImage(File(logo)));
    }
    return CircleAvatar(radius: rayon,
        backgroundColor: accent,
        child: Text(s['nom'].toString().substring(0, 1).toUpperCase(),
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: rayon * 0.9)));
  }

  Future<void> _formSociete([Map<String, dynamic>? s]) async {
    final nom = TextEditingController(text: s?['nom'] ?? '');
    final rccm = TextEditingController(text: s?['rccm'] ?? '');
    final adresse = TextEditingController(text: s?['adresse'] ?? '');
    final contact = TextEditingController(text: s?['contact'] ?? '');
    String logo = (s?['logo'] ?? '').toString();
    final ok = await showDialog<bool>(context: context, builder: (c) => StatefulBuilder(
          builder: (c, setS) => AlertDialog(
            title: Text(s == null ? 'Nouvelle societe' : 'Modifier societe'),
            content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
              _avatarSociete({'nom': nom.text.isEmpty ? 'S' : nom.text, 'logo': logo}, 36),
              TextButton.icon(
                icon: const Icon(Icons.image), label: Text(logo.isEmpty ? 'Ajouter un logo' : 'Changer le logo'),
                onPressed: () async {
                  final r = await FilePicker.platform.pickFiles(type: FileType.image);
                  if (r == null || r.files.single.path == null) return;
                  final dir = await getApplicationDocumentsDirectory();
                  final chemin = '${dir.path}/logo_${DateTime.now().millisecondsSinceEpoch}_${r.files.single.name}';
                  await File(r.files.single.path!).copy(chemin);
                  setS(() => logo = chemin);
                },
              ),
              if (logo.isNotEmpty)
                TextButton(onPressed: () => setS(() => logo = ''), child: const Text('Retirer le logo (garder la lettre)')),
              champTexte(nom, 'Nom societe'), champTexte(rccm, 'RCCM'),
              champTexte(adresse, 'Adresse'), champTexte(contact, 'Contact'),
            ])),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Enregistrer')),
            ],
          ),
        ));
    if (ok != true || nom.text.trim().isEmpty) return;
    if (s == null) {
      societes.add({'id': DateTime.now().millisecondsSinceEpoch.toString(), 'nom': nom.text.trim(), 'rccm': rccm.text.trim(), 'adresse': adresse.text.trim(), 'contact': contact.text.trim(), 'logo': logo});
      await _log('Creation societe ${nom.text.trim()}');
    } else {
      s['nom'] = nom.text.trim(); s['rccm'] = rccm.text.trim(); s['adresse'] = adresse.text.trim(); s['contact'] = contact.text.trim(); s['logo'] = logo;
      await _log('Modification societe ${nom.text.trim()}');
    }
    _sauver();
  }

  Future<bool> _confirmer(String texte) async => await showDialog<bool>(context: context, builder: (c) => AlertDialog(
        title: const Text('Confirmer'), content: Text(texte),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Non')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Oui, confirmer')),
        ],
      )) ?? false;

  Future<void> _ouvrirInspection(Map<String, dynamic> insp) async {
    final res = await Navigator.push<Map<String, dynamic>>(context,
        MaterialPageRoute(builder: (_) => EditeurInspection(insp: insp, societes: societes)));
    if (res == null) return;
    final i = inspections.indexWhere((e) => e['id'] == res['id']);
    if (i >= 0) { inspections[i] = res; await _log('Modification inspection ${res['code']}'); }
    else { inspections.insert(0, res); await _log('Creation inspection ${res['code']}'); }
    _sauver();
  }
  Map<String, dynamic> _nouvelleInspection([Map<String, dynamic>? soc]) => {
        'id': DateTime.now().millisecondsSinceEpoch.toString(),
        'code': 'INSP-${DateTime.now().toString().replaceAll(RegExp(r'[^0-9]'), '').substring(0, 14)}',
        'societeId': soc?['id'] ?? (societes.isNotEmpty ? societes.first['id'] : ''),
        'statut': 'En cours', 'forms': {}, 'coches': [], 'pieces': [], 'piecesParForm': {},
        'creeLe': maintenant(),
      };

  // ---------- PDF pro avec tableaux ----------
  Future<File> _pdf(Map<String, dynamic> insp) async {
    final soc = societes.where((e) => e['id'] == insp['societeId']);
    final al = alertes(insp);
    final etat = etatConformite(insp);
    final forms = Map<String, dynamic>.from(insp['forms'] ?? {});
    final pieces = piecesToutes(insp);
    const bleu = PdfColor.fromInt(0xFF0F172A);
    const orange = PdfColor.fromInt(0xFFF59E0B);
    const gris = PdfColor.fromInt(0xFFE2E8F0);
    pw.Widget cellule(String t, {bool gras = false, PdfColor? fondC, PdfColor? couleur}) => pw.Container(
          padding: const pw.EdgeInsets.all(6), color: fondC,
          child: pw.Text(t, style: pw.TextStyle(fontSize: 10, color: couleur,
              fontWeight: gras ? pw.FontWeight.bold : pw.FontWeight.normal)),
        );
    pw.Widget tableau(List<List<String>> lignes, {bool entete = false}) => pw.Table(
          border: pw.TableBorder.all(color: gris, width: 0.7),
          columnWidths: const {0: pw.FlexColumnWidth(1.2), 1: pw.FlexColumnWidth(2)},
          children: [
            for (int i = 0; i < lignes.length; i++)
              pw.TableRow(children: [
                cellule(lignes[i][0], gras: true, fondC: entete && i == 0 ? bleu : gris,
                    couleur: entete && i == 0 ? PdfColors.white : null),
                cellule(lignes[i][1], fondC: entete && i == 0 ? bleu : null,
                    couleur: entete && i == 0 ? PdfColors.white : null),
              ]),
          ],
        );
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      margin: const pw.EdgeInsets.all(28),
      footer: (c) => pw.Text('Controle Exportations - ${insp['code']} - Page ${c.pageNumber}/${c.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey)),
      build: (c) => [
        pw.Container(
          padding: const pw.EdgeInsets.all(16),
          decoration: const pw.BoxDecoration(color: bleu, borderRadius: pw.BorderRadius.all(pw.Radius.circular(10))),
          child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
            pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text('RAPPORT DE CONTROLE', style: pw.TextStyle(fontSize: 20, color: PdfColors.white, fontWeight: pw.FontWeight.bold)),
              pw.Text('EXPORTATIONS', style: pw.TextStyle(fontSize: 20, color: orange, fontWeight: pw.FontWeight.bold)),
            ]),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: pw.BoxDecoration(
                  color: etat == 'CONFORME' ? PdfColors.green : etat == 'ALERTES' ? PdfColors.red : PdfColors.orange,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(20))),
              child: pw.Text(etat == 'ALERTES' ? '${al.length} ALERTES' : etat,
                  style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold)),
            ),
          ]),
        ),
        pw.SizedBox(height: 14),
        tableau([
          ['INFORMATIONS GENERALES', ''],
          ['Code inspection', '${insp['code']}'],
          ['Statut', '${insp['statut']}'],
          ['Etat de conformite', etat],
          ['Inspecteur', '${widget.user['nom']} (${widget.user['email']})'],
          ['Societe', soc.isEmpty ? '-' : '${soc.first['nom']}'],
          ['RCCM', soc.isEmpty ? '-' : '${soc.first['rccm']}'],
          ['Adresse', soc.isEmpty ? '-' : '${soc.first['adresse']}'],
          ['Contact', soc.isEmpty ? '-' : '${soc.first['contact']}'],
          ['Formulaires remplis', '${formsRemplis(insp)} / 13'],
          ['Pieces jointes', '${pieces.length}'],
          ['Rapport genere le', maintenant()],
        ], entete: true),
        pw.SizedBox(height: 14),
        pw.Text('RESULTAT DE LA CONFRONTATION', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        if (etat == 'EN ATTENTE')
          tableau([['Resultat', 'Comparaison impossible : ${formsRemplis(insp)} formulaire(s) rempli(s). La conformite exige au moins 2 formulaires compares.']])
        else if (al.isEmpty)
          tableau([['Resultat', 'CONFORME : les ${formsRemplis(insp)} formulaires remplis sont d accord entre eux, aucune valeur contraire.']])
        else
          pw.Table(border: pw.TableBorder.all(color: gris, width: 0.7),
              columnWidths: const {0: pw.FlexColumnWidth(0.4), 1: pw.FlexColumnWidth(4)},
              children: [
                pw.TableRow(children: [cellule('N', gras: true, fondC: PdfColors.red, couleur: PdfColors.white),
                    cellule('Formulaires et valeurs contraires', gras: true, fondC: PdfColors.red, couleur: PdfColors.white)]),
                for (int i = 0; i < al.length; i++)
                  pw.TableRow(children: [cellule('${i + 1}'), cellule(al[i])]),
              ]),
        pw.SizedBox(height: 14),
        pw.Text('PIECES JOINTES : ${pieces.length}', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        if (pieces.isEmpty)
          tableau([['Pieces', 'Aucune piece jointe']])
        else
          tableau([for (final p in pieces) ['${p['formulaire']}', '${p['nom']}']]),
        for (final f in formulaires) ...[
          pw.SizedBox(height: 16),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: const pw.BoxDecoration(color: bleu, borderRadius: pw.BorderRadius.all(pw.Radius.circular(6))),
            child: pw.Text('${f.id} - ${f.titre}',
                style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 12)),
          ),
          pw.SizedBox(height: 6),
          if (forms[f.id] == null || (forms[f.id] as Map).values.every((e) => e.toString().trim().isEmpty))
            tableau([['Etat', 'Formulaire non rempli'],
                ['Pieces jointes', '${pieces.where((p) => p['formulaire'] == f.id).length}']])
          else
            tableau([
              for (final ch in f.champs)
                if (((forms[f.id] as Map)[ch.cle] ?? '').toString().trim().isNotEmpty)
                  [ch.label, '${(forms[f.id] as Map)[ch.cle]}'],
              ['Pieces jointes', '${pieces.where((p) => p['formulaire'] == f.id).length}'],
            ]),
        ],
        pw.SizedBox(height: 20),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text('Signature inspecteur : ___________________'),
          pw.Text('Date : ${maintenant().substring(0, 10)}'),
        ]),
      ],
    ));
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/${insp['code']}.pdf');
    await file.writeAsBytes(await doc.save());
    return file;
  }

  Future<void> _envoyerEmailChef(Map<String, dynamic> insp) async {
    if (emailsChef.isEmpty) return message(context, 'Ajoute d abord un e-mail de chef dans Parametres');
    final al = alertes(insp);
    final etat = etatConformite(insp);
    final corps = 'Rapport ${insp['code']}\nEtat : $etat\nFormulaires : ${formsRemplis(insp)}/13\nPieces jointes : ${totalPieces(insp)}\n'
        '${etat == 'EN ATTENTE' ? 'Comparaison a partir du 2e formulaire.' : al.isEmpty ? 'Aucune valeur contraire.' : 'Valeurs contraires :\n${al.map((e) => '- $e').join('\n')}'}'
        '\n\nLe PDF est a joindre depuis le bouton Partager.';
    final uri = Uri.parse('mailto:${emailsChef.join(',')}?subject=${Uri.encodeComponent('Rapport ${insp['code']} - $etat')}&body=${Uri.encodeComponent(corps)}');
    if (await canLaunchUrl(uri)) { await launchUrl(uri); await _log('E-mail rapport ${insp['code']} vers ${emailsChef.join(', ')}'); }
    else message(context, 'Aucune application e-mail trouvee');
  }

  // ---------- Export Excel (CSV), export/import JSON ----------
  String _csvCell(Object? v) => '"${(v ?? '').toString().replaceAll('"', '""')}"';
  Future<void> _exportExcel() async {
    final lignes = <String>[];
    lignes.add(['Code', 'Societe', 'Statut', 'Etat conformite', 'Formulaire', 'Champ', 'Valeur', 'Alertes', 'Pieces jointes'].map(_csvCell).join(';'));
    for (final insp in inspections) {
      final soc = societes.where((e) => e['id'] == insp['societeId']);
      final forms = Map<String, dynamic>.from(insp['forms'] ?? {});
      for (final f in formulaires) {
        final m = forms[f.id] as Map?;
        if (m == null) continue;
        for (final ch in f.champs) {
          final v = (m[ch.cle] ?? '').toString();
          if (v.trim().isEmpty) continue;
          lignes.add([insp['code'], soc.isEmpty ? '' : soc.first['nom'], insp['statut'], etatConformite(insp),
              '${f.id} ${f.titre}', ch.label, v, alertes(insp).join(' | '), totalPieces(insp)]
              .map(_csvCell).join(';'));
        }
      }
    }
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/export_excel_${DateTime.now().millisecondsSinceEpoch}.csv');
    await file.writeAsString('\uFEFF${lignes.join('\n')}');
    await Share.shareXFiles([XFile(file.path)], text: 'Export Excel des inspections');
    await _log('Export Excel (${inspections.length} inspections)');
  }
  Future<void> _exportJson() async {
    final data = {
      'application': 'Controle Exportations', 'version': 1, 'exporteLe': maintenant(),
      'compte': widget.user['email'], 'societes': societes, 'inspections': inspections,
      'journal': journal, 'emailsChef': emailsChef,
    };
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/sauvegarde_${DateTime.now().millisecondsSinceEpoch}.json');
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
    await Share.shareXFiles([XFile(file.path)], text: 'Sauvegarde complete de la base');
    await _log('Export JSON de la base');
  }
  Future<void> _importJson() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['json']);
    if (r == null || r.files.single.path == null) return;
    try {
      final data = jsonDecode(await File(r.files.single.path!).readAsString()) as Map<String, dynamic>;
      if (!await _confirmer('Importer cette sauvegarde ? Elle remplace les donnees actuelles de ton compte.')) return;
      societes = (data['societes'] as List).map((e) => Map<String, dynamic>.from(e)).toList();
      inspections = (data['inspections'] as List).map((e) => Map<String, dynamic>.from(e)).toList();
      journal = ((data['journal'] ?? []) as List).map((e) => Map<String, dynamic>.from(e)).toList();
      emailsChef = ((data['emailsChef'] ?? []) as List).map((e) => e.toString()).toList();
      final p = await SharedPreferences.getInstance();
      await p.setStringList(kEmailsChef, emailsChef);
      await sauverListe(kJournal, journal);
      await _sauver();
      await _log('Import JSON de la base');
      message(context, 'Base importee : ${societes.length} societes, ${inspections.length} inspections');
    } catch (e) {
      message(context, 'Fichier JSON invalide');
    }
  }

  Widget _carteInspection(Map<String, dynamic> insp) {
    final al = alertes(insp);
    final etat = etatConformite(insp);
    final soc = societes.where((e) => e['id'] == insp['societeId']);
    return Card(color: carte, margin: const EdgeInsets.only(bottom: 10), child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(insp['code'], style: const TextStyle(fontWeight: FontWeight.bold))),
          Chip(label: Text(etat == 'ALERTES' ? '${al.length} ALERTES' : etat),
              backgroundColor: couleurEtat(etat)),
        ]),
        Text('${soc.isEmpty ? 'Sans societe' : soc.first['nom']} - ${insp['statut']} - Formulaires ${formsRemplis(insp)}/13 - Pieces ${totalPieces(insp)}', style: const TextStyle(color: texte2)),
        const SizedBox(height: 6),
        ClipRRect(borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: formsRemplis(insp) / 13, minHeight: 6,
                backgroundColor: Colors.white12, color: accent)),
        if (etat == 'EN ATTENTE')
          const Padding(padding: EdgeInsets.only(top: 6),
              child: Text('Comparaison a partir du 2e formulaire rempli',
                  style: TextStyle(color: Colors.orangeAccent, fontSize: 12))),
        if (al.isNotEmpty) ...al.take(3).map((e) => Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('- $e', style: const TextStyle(color: Colors.redAccent, fontSize: 12)))),
        Wrap(spacing: 6, children: [
          TextButton.icon(icon: const Icon(Icons.edit), label: const Text('Ouvrir'), onPressed: () => _ouvrirInspection(insp)),
          TextButton.icon(icon: const Icon(Icons.picture_as_pdf), label: const Text('PDF'),
              onPressed: () async { final f = await _pdf(insp); await Printing.layoutPdf(onLayout: (_) => f.readAsBytes()); await _log('PDF ${insp['code']}'); }),
          TextButton.icon(icon: const Icon(Icons.share), label: const Text('Partager'),
              onPressed: () async { final f = await _pdf(insp); await Share.shareXFiles([XFile(f.path)], text: 'Rapport ${insp['code']}'); await _log('Partage ${insp['code']}'); }),
          TextButton.icon(icon: const Icon(Icons.email), label: const Text('E-mail chef'), onPressed: () => _envoyerEmailChef(insp)),
          IconButton(icon: const Icon(Icons.delete, color: Colors.redAccent), onPressed: () async {
            if (await _confirmer('Supprimer ${insp['code']} ?')) {
              inspections.remove(insp); await _log('Suppression ${insp['code']}'); _sauver();
            }
          }),
        ]),
      ]),
    ));
  }

  // ---------- Dashboard pro ----------
  Widget _stat(String titre, String valeur, IconData icone, Color couleur) => Expanded(child: Container(
        margin: const EdgeInsets.all(5), padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [couleur.withOpacity(0.28), carte]),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: couleur.withOpacity(0.55)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icone, color: couleur, size: 26),
          const SizedBox(height: 8),
          Text(valeur, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          Text(titre, style: const TextStyle(color: texte2, fontSize: 12)),
        ]),
      ));

  Widget _dashboard() {
    final conformes = inspections.where((i) => etatConformite(i) == 'CONFORME').length;
    final enAlerte = inspections.where((i) => etatConformite(i) == 'ALERTES').length;
    final enAttente = inspections.where((i) => etatConformite(i) == 'EN ATTENTE').length;
    final totalAlertes = inspections.fold<int>(0, (s, i) => s + alertes(i).length);
    final nbPieces = inspections.fold<int>(0, (s, i) => s + totalPieces(i));
    final moyenneForms = inspections.isEmpty ? 0.0
        : inspections.fold<int>(0, (s, i) => s + formsRemplis(i)) / inspections.length;
    return RefreshIndicator(onRefresh: _charger, child: ListView(padding: const EdgeInsets.all(14), children: [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF1E3A5F), Color(0xFF0F172A)]),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: accent.withOpacity(0.5)),
        ),
        child: Row(children: [
          const Icon(Icons.local_shipping, size: 48, color: accent),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Bonjour ${widget.user['nom']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            const Text('Inspecteur - Controle des exportations', style: TextStyle(color: texte2)),
            Text('Derniere actualisation : ${maintenant()}', style: const TextStyle(color: texte2, fontSize: 12)),
          ])),
        ]),
      ),
      const SizedBox(height: 12),
      Row(children: [
        _stat('Societes', '${societes.length}', Icons.business, Colors.blueAccent),
        _stat('Inspections', '${inspections.length}', Icons.fact_check, accent),
      ]),
      Row(children: [
        _stat('Conformes', '$conformes', Icons.verified, Colors.greenAccent),
        _stat('En alerte', '$enAlerte', Icons.warning, Colors.redAccent),
      ]),
      Row(children: [
        _stat('En attente (moins de 2 formulaires)', '$enAttente', Icons.hourglass_top, Colors.orangeAccent),
        _stat('Pieces jointes', '$nbPieces', Icons.attach_file, Colors.purpleAccent),
      ]),
      const SizedBox(height: 10),
      Container(padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: carte, borderRadius: BorderRadius.circular(16),
            border: Border.all(color: bordure)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Avancement moyen des dossiers', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ClipRRect(borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(value: moyenneForms / 13, minHeight: 12,
                  backgroundColor: Colors.white12, color: accent)),
          const SizedBox(height: 6),
          Text('${moyenneForms.toStringAsFixed(1)} formulaires remplis sur 13 en moyenne - $totalAlertes alerte(s) au total',
              style: const TextStyle(color: texte2)),
          const SizedBox(height: 14),
          const Text('Repartition conformite', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (inspections.isEmpty)
            const Text('Aucune inspection pour le moment', style: TextStyle(color: texte2))
          else
            Row(children: [
              if (conformes > 0) Expanded(flex: conformes, child: Container(height: 16, color: Colors.green)),
              if (enAttente > 0) Expanded(flex: enAttente, child: Container(height: 16, color: Colors.orange)),
              if (enAlerte > 0) Expanded(flex: enAlerte, child: Container(height: 16, color: Colors.red)),
            ]),
          const SizedBox(height: 6),
          Text('Vert : conformes ($conformes) - Orange : en attente ($enAttente) - Rouge : en alerte ($enAlerte)',
              style: const TextStyle(color: texte2, fontSize: 12)),
        ])),
      const SizedBox(height: 16),
      const Text('Dernieres inspections', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
      const SizedBox(height: 8),
      if (inspections.isEmpty)
        const Text('Cree une societe puis une inspection pour commencer.', style: TextStyle(color: texte2)),
      ...inspections.take(5).map(_carteInspection),
      const SizedBox(height: 16),
      const Text('Exports et sauvegarde', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton.icon(icon: const Icon(Icons.table_chart), label: const Text('Export Excel'),
            onPressed: _exportExcel),
        FilledButton.icon(icon: const Icon(Icons.backup), label: const Text('Exporter la base JSON'),
            onPressed: _exportJson),
        OutlinedButton.icon(icon: const Icon(Icons.restore), label: const Text('Importer la base JSON'),
            onPressed: _importJson),
      ]),
      const SizedBox(height: 24),
    ]));
  }

  Widget _pageSocietes() => RefreshIndicator(onRefresh: _charger,
      child: ListView(padding: const EdgeInsets.all(14), children: [
        Container(padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF1E3A5F), carte]),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent.withOpacity(0.45)),
          ),
          child: Row(children: [
            const Icon(Icons.business, size: 42, color: accent),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Espace societes', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              Text('${societes.length} societe(s) - ${inspections.length} inspection(s)',
                  style: const TextStyle(color: texte2)),
            ])),
          ])),
        const SizedBox(height: 14),
        if (societes.isEmpty) const Text('Aucune societe. Appuie sur + Societe.', style: TextStyle(color: texte2)),
        ...societes.map((s) {
          final ses = inspections.where((i) => i['societeId'] == s['id']).toList();
          final rouges = ses.where((i) => etatConformite(i) == 'ALERTES').length;
          final conformes = ses.where((i) => etatConformite(i) == 'CONFORME').length;
          return Container(
            margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF243B55), carte]),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: bordure),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.35), blurRadius: 10, offset: const Offset(0, 5))],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                _avatarSociete(s, 30),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s['nom'], style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                  Text('RCCM ${s['rccm']}', style: const TextStyle(color: accent, fontSize: 12)),
                  if ((s['adresse'] ?? '').toString().isNotEmpty)
                    Text(s['adresse'], style: const TextStyle(color: texte2, fontSize: 12)),
                  if ((s['contact'] ?? '').toString().isNotEmpty)
                    Text(s['contact'], style: const TextStyle(color: texte2, fontSize: 12)),
                ])),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                _miniStat('${ses.length}', 'Inspections', Colors.blueAccent),
                _miniStat('$conformes', 'Conformes', Colors.greenAccent),
                _miniStat('$rouges', 'En alerte', Colors.redAccent),
              ]),
              const SizedBox(height: 8),
              Wrap(spacing: 6, children: [
                FilledButton.icon(icon: const Icon(Icons.add), label: const Text('Inspection'),
                    onPressed: () => _ouvrirInspection(_nouvelleInspection(s))),
                OutlinedButton.icon(icon: const Icon(Icons.edit), label: const Text('Modifier / logo'),
                    onPressed: () => _formSociete(s)),
                IconButton(icon: const Icon(Icons.delete, color: Colors.redAccent), onPressed: () async {
                  if (await _confirmer('Supprimer ${s['nom']} et ses ${ses.length} inspections ?')) {
                    inspections.removeWhere((i) => i['societeId'] == s['id']);
                    societes.remove(s); await _log('Suppression societe ${s['nom']}'); _sauver();
                  }
                }),
              ]),
            ]),
          );
        }),
        const SizedBox(height: 70),
      ]));

  Widget _miniStat(String v, String l, Color c) => Expanded(child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3), padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(color: c.withOpacity(0.14), borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.withOpacity(0.45))),
        child: Column(children: [
          Text(v, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: c)),
          Text(l, style: const TextStyle(color: texte2, fontSize: 11)),
        ]),
      ));

  // ---------- Journal redesigne pro ----------
  (IconData, Color) _styleJournal(String action) {
    final a = norm(action);
    if (a.contains('creation societe')) return (Icons.business, Colors.blueAccent);
    if (a.contains('creation inspection')) return (Icons.fact_check, accent);
    if (a.contains('modification')) return (Icons.edit, Colors.lightBlueAccent);
    if (a.contains('suppression')) return (Icons.delete, Colors.redAccent);
    if (a.contains('upload')) return (Icons.upload_file, Colors.purpleAccent);
    if (a.contains('pdf')) return (Icons.picture_as_pdf, Colors.deepOrangeAccent);
    if (a.contains('partage')) return (Icons.share, Colors.tealAccent);
    if (a.contains('e-mail')) return (Icons.email, Colors.cyanAccent);
    if (a.contains('export excel')) return (Icons.table_chart, Colors.greenAccent);
    if (a.contains('export json')) return (Icons.backup, Colors.indigoAccent);
    if (a.contains('import')) return (Icons.restore, Colors.amberAccent);
    return (Icons.history, texte2);
  }

  Widget _pageJournal() {
    final creations = journal.where((j) => norm(j['action']).contains('creation')).length;
    final suppressions = journal.where((j) => norm(j['action']).contains('suppression')).length;
    final exports = journal.where((j) => norm(j['action']).contains('export')).length;
    return RefreshIndicator(onRefresh: _charger, child: ListView(padding: const EdgeInsets.all(14), children: [
      Container(padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF1E3A5F), Color(0xFF0F172A)]),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: accent.withOpacity(0.5)),
        ),
        child: Row(children: [
          Container(padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: accent.withOpacity(0.18), shape: BoxShape.circle),
              child: const Icon(Icons.history, size: 32, color: accent)),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Journal d activite', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            Text('${journal.length} action(s) tracee(s) - ${widget.user['nom']}',
                style: const TextStyle(color: texte2)),
            const Text('Chaque action est datee et attribuee a ton compte',
                style: TextStyle(color: texte2, fontSize: 12)),
          ])),
        ])),
      const SizedBox(height: 12),
      Row(children: [
        _miniStat('${journal.length}', 'Actions', accent),
        _miniStat('$creations', 'Creations', Colors.greenAccent),
        _miniStat('$exports', 'Exports', Colors.blueAccent),
        _miniStat('$suppressions', 'Suppressions', Colors.redAccent),
      ]),
      const SizedBox(height: 16),
      if (journal.isEmpty)
        const Text('Journal vide. Tes actions apparaitront ici.', style: TextStyle(color: texte2)),
      for (int i = 0; i < journal.length; i++) ...[
        Builder(builder: (c) {
          final j = journal[i];
          final (icone, couleur) = _styleJournal(j['action'].toString());
          return IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Column(children: [
              Container(padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: couleur.withOpacity(0.16), shape: BoxShape.circle,
                      border: Border.all(color: couleur.withOpacity(0.6))),
                  child: Icon(icone, color: couleur, size: 21)),
              if (i < journal.length - 1)
                Expanded(child: Container(width: 2, color: bordure)),
            ]),
            const SizedBox(width: 12),
            Expanded(child: Container(
              margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [couleur.withOpacity(0.12), carte]),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: couleur.withOpacity(0.35)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(j['action'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 7),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  Chip(avatar: const Icon(Icons.schedule, size: 15), label: Text(j['date'],
                      style: const TextStyle(fontSize: 11)), visualDensity: VisualDensity.compact),
                  Chip(avatar: const Icon(Icons.person, size: 15), label: Text('${j['qui']} - Inspecteur',
                      style: const TextStyle(fontSize: 11)), visualDensity: VisualDensity.compact),
                ]),
              ]),
            )),
          ]));
        }),
      ],
      const SizedBox(height: 20),
    ]));
  }

  @override Widget build(BuildContext c) {
    final q = norm(recherche.text);
    final inspFiltrees = inspections.where((i) => q.isEmpty || norm(jsonEncode(i)).contains(q)).toList();
    final pages = <Widget>[
      _dashboard(),
      _pageSocietes(),
      Column(children: [
        Padding(padding: const EdgeInsets.all(16), child: TextField(controller: recherche,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Rechercher lot, code, camion, scelle...', prefixIcon: Icon(Icons.search)))),
        Expanded(child: RefreshIndicator(onRefresh: _charger,
            child: ListView(padding: const EdgeInsets.symmetric(horizontal: 16),
                children: inspFiltrees.map(_carteInspection).toList()))),
      ]),
      _pageJournal(),
      _parametres(),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(['Dashboard', 'Societes', 'Inspections', 'Journal', 'Parametres'][onglet]),
          actions: [
            IconButton(icon: const Icon(Icons.refresh), tooltip: 'Actualiser',
                onPressed: () async { await _charger(); message(context, 'Donnees actualisees'); }),
            Padding(padding: const EdgeInsets.only(right: 12),
                child: Center(child: Text(widget.user['nom'], style: const TextStyle(color: texte2)))),
          ]),
      body: pages[onglet],
      floatingActionButton: onglet == 1
          ? FloatingActionButton.extended(onPressed: () => _formSociete(), icon: const Icon(Icons.add), label: const Text('Societe'))
          : onglet == 2
              ? FloatingActionButton.extended(
                  onPressed: societes.isEmpty ? () => message(context, 'Cree d abord une societe') : () => _ouvrirInspection(_nouvelleInspection()),
                  icon: const Icon(Icons.add), label: const Text('Inspection'))
              : null,
      bottomNavigationBar: NavigationBar(selectedIndex: onglet, onDestinationSelected: (i) => setState(() => onglet = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.dashboard), label: 'Dashboard'),
            NavigationDestination(icon: Icon(Icons.business), label: 'Societes'),
            NavigationDestination(icon: Icon(Icons.fact_check), label: 'Inspections'),
            NavigationDestination(icon: Icon(Icons.history), label: 'Journal'),
            NavigationDestination(icon: Icon(Icons.settings), label: 'Parametres'),
          ]),
    );
  }

  Widget _parametres() {
    final ctl = TextEditingController();
    return ListView(padding: const EdgeInsets.all(16), children: [
      ListTile(leading: const Icon(Icons.person, color: accent),
          title: Text(widget.user['nom']), subtitle: Text('${widget.user['email']} - Inspecteur')),
      const Divider(),
      const Text('E-mails des chefs pour les rapports', style: TextStyle(fontWeight: FontWeight.bold)),
      const Text('Tu peux en connecter plusieurs, le rapport part vers tous.', style: TextStyle(color: texte2)),
      ...emailsChef.map((e) => ListTile(title: Text(e), trailing: IconButton(
            icon: const Icon(Icons.delete, color: Colors.redAccent),
            onPressed: () async {
              emailsChef.remove(e);
              final p = await SharedPreferences.getInstance();
              await p.setStringList(kEmailsChef, emailsChef); setState(() {});
            }))),
      Row(children: [
        Expanded(child: TextField(controller: ctl, keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'E-mail du chef'))),
        const SizedBox(width: 8),
        FilledButton(onPressed: () async {
          if (!ctl.text.contains('@')) return message(context, 'E-mail invalide');
          emailsChef.add(norm(ctl.text));
          final p = await SharedPreferences.getInstance();
          await p.setStringList(kEmailsChef, emailsChef); setState(() {});
        }, child: const Text('Ajouter')),
      ]),
      const Divider(height: 36),
      const Text('Donnees', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton.icon(icon: const Icon(Icons.table_chart), label: const Text('Export Excel'),
            onPressed: _exportExcel),
        FilledButton.icon(icon: const Icon(Icons.backup), label: const Text('Exporter la base JSON'),
            onPressed: _exportJson),
        OutlinedButton.icon(icon: const Icon(Icons.restore), label: const Text('Importer la base JSON'),
            onPressed: _importJson),
        OutlinedButton.icon(icon: const Icon(Icons.refresh), label: const Text('Actualiser'),
            onPressed: () async { await _charger(); message(context, 'Donnees actualisees'); }),
      ]),
      const SizedBox(height: 24),
      OutlinedButton.icon(icon: const Icon(Icons.logout), label: const Text('Se deconnecter'),
          onPressed: () async {
            final p = await SharedPreferences.getInstance();
            await p.remove('session'); widget.onDeconnecte();
          }),
    ]);
  }
}

// ---------- Editeur : 13 formulaires independants, coches, proteges,
// pieces jointes a l'interieur de chaque formulaire ----------
class EditeurInspection extends StatefulWidget {
  final Map<String, dynamic> insp; final List<Map<String, dynamic>> societes;
  const EditeurInspection({super.key, required this.insp, required this.societes});
  @override State<EditeurInspection> createState() => _EditeurState();
}
class _EditeurState extends State<EditeurInspection> {
  late Map<String, dynamic> insp;
  final ctls = <String, TextEditingController>{};
  final deverrouilles = <String>{};

  @override void initState() {
    super.initState();
    insp = jsonDecode(jsonEncode(widget.insp));
    insp['coches'] ??= [];
    insp['piecesParForm'] ??= {};
    final forms = Map<String, dynamic>.from(insp['forms'] ?? {});
    for (final f in formulaires) {
      for (final ch in f.champs) {
        ctls['${f.id}_${ch.cle}'] = TextEditingController(text: ((forms[f.id] as Map?)?[ch.cle] ?? '').toString());
      }
    }
  }
  bool _aDesData(FormDef f) => f.champs.any((ch) => ctls['${f.id}_${ch.cle}']!.text.trim().isNotEmpty);
  bool _coche(FormDef f) => (insp['coches'] as List).contains(f.id) || _aDesData(f);
  List _piecesForm(FormDef f) {
    final parForm = insp['piecesParForm'] as Map<String, dynamic>;
    parForm[f.id] ??= [];
    return parForm[f.id] as List;
  }
  Map<String, dynamic> _collecter() {
    final forms = <String, dynamic>{};
    for (final f in formulaires) {
      final m = <String, String>{};
      for (final ch in f.champs) m[ch.cle] = ctls['${f.id}_${ch.cle}']!.text.trim();
      forms[f.id] = m;
    }
    insp['forms'] = forms;
    return insp;
  }
  Future<void> _choisirDate(TextEditingController ctl) async {
    final d = await showDatePicker(context: context,
        initialDate: DateTime.tryParse(ctl.text) ?? DateTime.now(),
        firstDate: DateTime(2020), lastDate: DateTime(2035));
    if (d != null) setState(() => ctl.text = d.toString().substring(0, 10));
  }
  Future<void> _deverrouiller(FormDef f) async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
          title: Text('Deverrouiller ${f.id} ?'),
          content: Text('${f.id} - ${f.titre} est deja rempli et protege. '
              'Deverrouiller permet de modifier ses valeurs. La confrontation sera recalculee.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Non, garder protege')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Oui, deverrouiller')),
          ],
        ));
    if (ok == true) setState(() => deverrouilles.add(f.id));
  }
  Future<void> _ajouterPiece(FormDef f) async {
    final r = await FilePicker.platform.pickFiles();
    if (r == null || r.files.single.path == null) return;
    final dir = await getApplicationDocumentsDirectory();
    final nomF = '${DateTime.now().millisecondsSinceEpoch}_${r.files.single.name}';
    await File(r.files.single.path!).copy('${dir.path}/$nomF');
    setState(() => _piecesForm(f).add({'nom': r.files.single.name, 'chemin': '${dir.path}/$nomF'}));
    message(context, 'Piece ajoutee a ${f.id}. Pense a enregistrer.');
  }

  @override Widget build(BuildContext c) {
    final copie = _collecter();
    final al = alertes(copie);
    final etat = etatConformite(copie);
    return DefaultTabController(
      length: formulaires.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(insp['code'], style: const TextStyle(fontSize: 15)),
          actions: [
            TextButton.icon(icon: const Icon(Icons.save, color: accent),
                label: const Text('Enregistrer', style: TextStyle(color: accent)),
                onPressed: () => Navigator.pop(context, _collecter())),
          ],
          bottom: TabBar(isScrollable: true, tabs: formulaires.map((f) {
            final coche = _coche(f);
            final verrouille = _aDesData(f) && !deverrouilles.contains(f.id);
            return Tab(child: Row(children: [
              Icon(coche ? Icons.check_circle : Icons.circle_outlined, size: 15,
                  color: coche ? Colors.greenAccent : texte2),
              const SizedBox(width: 4), Text(f.id),
              if (verrouille) const Padding(padding: EdgeInsets.only(left: 3),
                  child: Icon(Icons.lock, size: 12, color: accent)),
            ]));
          }).toList()),
        ),
        body: Column(children: [
          // Societe et statut : rattachement seulement.
          // Ils ne remplissent RIEN dans les formulaires.
          Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: Row(children: [
            Expanded(child: DropdownButtonFormField<String>(
              value: widget.societes.any((s) => s['id'] == insp['societeId']) ? insp['societeId'] : null,
              decoration: const InputDecoration(labelText: 'Societe de l inspection'),
              items: widget.societes.map((s) => DropdownMenuItem(value: s['id'].toString(), child: Text(s['nom']))).toList(),
              onChanged: (v) => setState(() => insp['societeId'] = v),
            )),
            const SizedBox(width: 10),
            Expanded(child: DropdownButtonFormField<String>(
              value: insp['statut'],
              decoration: const InputDecoration(labelText: 'Statut'),
              items: ['En cours', 'Terminee', 'Bloquee'].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
              onChanged: (v) => setState(() => insp['statut'] = v),
            )),
          ])),
          Container(
            margin: const EdgeInsets.all(16), padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: couleurEtat(etat).withOpacity(0.85),
                borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              Icon(etat == 'CONFORME' ? Icons.verified : etat == 'ALERTES' ? Icons.warning : Icons.hourglass_top,
                  color: Colors.white),
              const SizedBox(width: 8),
              Expanded(child: Text(
                etat == 'EN ATTENTE'
                    ? 'EN ATTENTE : ${formsRemplis(copie)}/13 formulaire(s) rempli(s). La comparaison commence au 2e formulaire.'
                    : etat == 'CONFORME'
                        ? 'CONFORME : les ${formsRemplis(copie)} formulaires remplis sont d accord entre eux.'
                        : '${al.length} valeur(s) contraire(s) : ${al.first}',
                style: const TextStyle(color: Colors.white, fontSize: 13))),
            ]),
          ),
          if (al.length > 1)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 12), padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.red.shade900.withOpacity(0.55),
                  borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                  children: al.skip(1).map((e) => Text('- $e',
                      style: const TextStyle(color: Colors.white, fontSize: 12))).toList()),
            ),
          Expanded(child: TabBarView(children: formulaires.map((f) {
            final verrouille = _aDesData(f) && !deverrouilles.contains(f.id);
            final pieces = _piecesForm(f);
            return ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Row(children: [
                  Expanded(child: Text('${f.id} - ${f.titre}',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
                  if (verrouille) const Chip(avatar: Icon(Icons.lock, size: 15, color: accent),
                      label: Text('Protege', style: TextStyle(fontSize: 11))),
                ]),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: Colors.green,
                  title: const Text('Formulaire rempli'),
                  subtitle: Text(_aDesData(f)
                      ? 'Coche automatiquement : ce formulaire contient des donnees'
                      : 'Coche quand ce formulaire est termine, ou remplis-le ci-dessous'),
                  value: _coche(f),
                  onChanged: verrouille ? null : (v) => setState(() {
                    final coches = insp['coches'] as List;
                    if (v == true) { if (!coches.contains(f.id)) coches.add(f.id); }
                    else { coches.remove(f.id); }
                  }),
                ),
                if (verrouille) ...[
                  Container(padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: accent.withOpacity(0.13),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: accent.withOpacity(0.5))),
                    child: const Row(children: [
                      Icon(Icons.lock, color: accent), SizedBox(width: 8),
                      Expanded(child: Text('Formulaire deja rempli et protege contre les modifications accidentelles.')),
                    ])),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(icon: const Icon(Icons.lock_open),
                      label: const Text('Deverrouiller pour modifier'),
                      onPressed: () => _deverrouiller(f)),
                  const SizedBox(height: 14),
                ] else
                  const Padding(padding: EdgeInsets.only(bottom: 14),
                      child: Text('Formulaire independant : ecris toi-meme la societe, le RCCM et le lot tels qu ils sont sur ce document.',
                          style: TextStyle(color: texte2))),
                ...f.champs.map((ch) {
                  final ctl = ctls['${f.id}_${ch.cle}']!;
                  if (ch.type == 'd') {
                    return Padding(padding: const EdgeInsets.only(bottom: 12), child: TextField(
                      controller: ctl, readOnly: true, enabled: !verrouille,
                      onTap: verrouille ? null : () => _choisirDate(ctl),
                      decoration: InputDecoration(labelText: ch.label,
                          suffixIcon: Icon(verrouille ? Icons.lock : Icons.calendar_month, size: 18)),
                    ));
                  }
                  return champTexte(ctl, ch.label, actif: !verrouille,
                      clavier: ch.type == 'n' ? const TextInputType.numberWithOptions(decimal: true) : null);
                }),
                const Divider(height: 28),
                Row(children: [
                  const Icon(Icons.attach_file, color: accent),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Pieces jointes de ${f.id} (optionnel)',
                      style: const TextStyle(fontWeight: FontWeight.bold))),
                  Chip(label: Text('${pieces.length}', style: const TextStyle(fontSize: 11))),
                ]),
                const Text('Photo ou PDF de ce document. Pas obligatoire pour enregistrer.',
                    style: TextStyle(color: texte2, fontSize: 12)),
                const SizedBox(height: 10),
                if (pieces.isEmpty)
                  const Padding(padding: EdgeInsets.only(bottom: 10),
                      child: Text('Aucune piece jointe pour ce formulaire.',
                          style: TextStyle(color: texte2))),
                ...pieces.map((p) => Card(color: carte, child: ListTile(
                      leading: const Icon(Icons.insert_drive_file, color: accent),
                      title: Text(p['nom'], style: const TextStyle(fontSize: 13)),
                      trailing: Wrap(children: [
                        IconButton(icon: const Icon(Icons.open_in_new),
                            onPressed: () => OpenFilex.open(p['chemin'])),
                        IconButton(icon: const Icon(Icons.delete, color: Colors.redAccent),
                            onPressed: verrouille ? null : () => setState(() => pieces.remove(p))),
                      ]),
                    ))),
                OutlinedButton.icon(icon: const Icon(Icons.upload_file),
                    label: Text('Ajouter une piece a ${f.id}'),
                    onPressed: verrouille ? null : () => _ajouterPiece(f)),
                const SizedBox(height: 16),
                FilledButton.icon(icon: const Icon(Icons.save),
                    label: Text(verrouille ? 'Enregistrer et garder protege' : 'Enregistrer ce formulaire'),
                    onPressed: () => Navigator.pop(context, _collecter())),
                const SizedBox(height: 30),
              ],
            );
          }).toList())),
        ]),
      ),
    );
  }
}
