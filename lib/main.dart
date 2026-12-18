import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:open_filex/open_filex.dart';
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
        home: const Demarrage(),
      );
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

// ---------- Confrontation entre formulaires ----------
List<String> alertes(Map<String, dynamic> insp) {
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
      final min = vals.values.reduce(min), max = vals.values.reduce(max);
      if (max > 0 && (max - min) / max > 0.005) {
        a.add('Incoherence $cle : ${vals.entries.map((e) => '${e.key}=${e.value}').join(' / ')}');
      }
    }
  }
  final m = nombre(val('F05', 'masse')), p = nombre(val('F05', 'prix')), v = nombre(val('F05', 'valeur'));
  if (m != null && p != null && v != null && v > 0 && ((m * p) - v).abs() / v > 0.005) {
    a.add('F05 calcul faux : $m x $p = ${m * p} mais valeur ecrite $v');
  }
  DateTime? d(String f, String cle) => DateTime.tryParse(val(f, cle));
  void ordre(String f1, String c1, String l1, String f2, String c2, String l2) {
    final d1 = d(f1, c1), d2 = d(f2, c2);
    if (d1 != null && d2 != null && d1.isAfter(d2)) a.add('Dates : $l1 (${val(f1, c1)}) apres $l2 (${val(f2, c2)})');
  }
  ordre('F04', 'datePrelevement', 'prelevement', 'F04', 'dateDoc', 'resultat analyse');
  ordre('F04', 'dateDoc', 'analyse', 'F08', 'dateDoc', 'autorisation Mines');
  ordre('F08', 'dateDoc', 'autorisation', 'F09', 'dateDoc', 'chargement');
  ordre('F09', 'dateDoc', 'chargement', 'F10', 'dateDoc', 'pose scelle');
  ordre('F10', 'dateDoc', 'scelle', 'F11', 'dateDepart', 'depart');
  ordre('F11', 'dateDepart', 'depart', 'F11', 'dateArrivee', 'arrivee');
  ordre('F02', 'dateDoc', 'licence', 'F02', 'dateExpiration', 'expiration licence');
  final exp = d('F02', 'dateExpiration'), dep = d('F11', 'dateDepart');
  if (exp != null && dep != null && dep.isAfter(exp)) a.add('Licence expiree avant le depart');
  if (val('F10', 'dateDoc').isNotEmpty && val('F10', 'scelle').isEmpty) a.add('F10 date de scelle sans numero de scelle');
  return a;
}
int formsRemplis(Map<String, dynamic> insp) {
  final forms = Map<String, dynamic>.from(insp['forms'] ?? {});
  return formulaires.where((f) {
    final m = forms[f.id] as Map?;
    return m != null && m.values.any((e) => e.toString().trim().isNotEmpty);
  }).length;
}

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

Widget champTexte(TextEditingController ctl, String label, {bool secret = false, TextInputType? clavier}) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(controller: ctl, obscureText: secret, keyboardType: clavier,
          decoration: InputDecoration(labelText: label)),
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
            const Icon(Icons.local_shipping, size: 72, color: accent),
            const Text('Controle Exportations', textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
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

  // Chaque compte a ses propres tiroirs de donnees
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

  Future<void> _formSociete([Map<String, dynamic>? s]) async {
    final nom = TextEditingController(text: s?['nom'] ?? '');
    final rccm = TextEditingController(text: s?['rccm'] ?? '');
    final adresse = TextEditingController(text: s?['adresse'] ?? '');
    final contact = TextEditingController(text: s?['contact'] ?? '');
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
          title: Text(s == null ? 'Nouvelle societe' : 'Modifier societe'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            champTexte(nom, 'Nom societe'), champTexte(rccm, 'RCCM'),
            champTexte(adresse, 'Adresse'), champTexte(contact, 'Contact'),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Enregistrer')),
          ],
        ));
    if (ok != true || nom.text.trim().isEmpty) return;
    if (s == null) {
      societes.add({'id': DateTime.now().millisecondsSinceEpoch.toString(), 'nom': nom.text.trim(), 'rccm': rccm.text.trim(), 'adresse': adresse.text.trim(), 'contact': contact.text.trim()});
      await _log('Creation societe ${nom.text.trim()}');
    } else {
      s['nom'] = nom.text.trim(); s['rccm'] = rccm.text.trim(); s['adresse'] = adresse.text.trim(); s['contact'] = contact.text.trim();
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
        'statut': 'En cours', 'forms': {}, 'pieces': [], 'creeLe': maintenant(),
      };

  Future<File> _pdf(Map<String, dynamic> insp) async {
    final soc = societes.where((e) => e['id'] == insp['societeId']);
    final al = alertes(insp);
    final forms = Map<String, dynamic>.from(insp['forms'] ?? {});
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (c) => [
          pw.Text('RAPPORT DE CONTROLE EXPORTATION', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
          pw.Text('Code : ${insp['code']}   Statut : ${insp['statut']}   Inspecteur : ${widget.user['nom']}'),
          pw.Text('Societe : ${soc.isEmpty ? '-' : soc.first['nom']}   RCCM : ${soc.isEmpty ? '-' : soc.first['rccm']}'),
          pw.Text('Formulaires remplis : ${formsRemplis(insp)}/13'),
          pw.SizedBox(height: 12),
          pw.Text(al.isEmpty ? 'CONFORME : aucune incoherence detectee' : 'ALERTES (${al.length})',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          ...al.map((e) => pw.Text('- $e')),
          pw.SizedBox(height: 12),
          for (final f in formulaires) ...[
            pw.Text('${f.id} ${f.titre}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            if (forms[f.id] == null) pw.Text('  Non rempli'),
            if (forms[f.id] != null)
              ...(forms[f.id] as Map).entries.where((e) => e.value.toString().isNotEmpty).map((e) => pw.Text('  ${e.key} : ${e.value}')),
            pw.SizedBox(height: 6),
          ],
        ]));
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/${insp['code']}.pdf');
    await file.writeAsBytes(await doc.save());
    return file;
  }

  Future<void> _envoyerEmailChef(Map<String, dynamic> insp) async {
    if (emailsChef.isEmpty) return message(context, 'Ajoute d abord un e-mail de chef dans Parametres');
    final al = alertes(insp);
    final corps = 'Rapport ${insp['code']}\nFormulaires : ${formsRemplis(insp)}/13\n'
        '${al.isEmpty ? 'CONFORME' : 'Alertes :\n${al.map((e) => '- $e').join('\n')}'}'
        '\n\nLe PDF est a joindre depuis le bouton Partager.';
    final uri = Uri.parse('mailto:${emailsChef.join(',')}?subject=${Uri.encodeComponent('Rapport ${insp['code']}')}&body=${Uri.encodeComponent(corps)}');
    if (await canLaunchUrl(uri)) { await launchUrl(uri); await _log('E-mail rapport ${insp['code']} vers ${emailsChef.join(', ')}'); }
    else message(context, 'Aucune application e-mail trouvee');
  }

  Widget _carteInspection(Map<String, dynamic> insp) {
    final al = alertes(insp);
    final soc = societes.where((e) => e['id'] == insp['societeId']);
    return Card(color: carte, margin: const EdgeInsets.only(bottom: 10), child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(insp['code'], style: const TextStyle(fontWeight: FontWeight.bold))),
          Chip(label: Text(al.isEmpty ? 'CONFORME' : '${al.length} ALERTES'),
              backgroundColor: al.isEmpty ? Colors.green.shade800 : Colors.red.shade800),
        ]),
        Text('${soc.isEmpty ? 'Sans societe' : soc.first['nom']} • ${insp['statut']} • Formulaires ${formsRemplis(insp)}/13', style: const TextStyle(color: texte2)),
        if (al.isNotEmpty) ...al.take(3).map((e) => Text('• $e', style: const TextStyle(color: Colors.redAccent, fontSize: 12))),
        Wrap(spacing: 6, children: [
          TextButton.icon(icon: const Icon(Icons.edit), label: const Text('Ouvrir'), onPressed: () => _ouvrirInspection(insp)),
          TextButton.icon(icon: const Icon(Icons.picture_as_pdf), label: const Text('PDF'),
              onPressed: () async { final f = await _pdf(insp); await Printing.layoutPdf(onLayout: (_) => f.readAsBytes()); await _log('PDF ${insp['code']}'); }),
          TextButton.icon(icon: const Icon(Icons.share), label: const Text('Partager'),
              onPressed: () async { final f = await _pdf(insp); await Share.shareXFiles([XFile(f.path)], text: 'Rapport ${insp['code']}'); await _log('Partage ${insp['code']}'); }),
          TextButton.icon(icon: const Icon(Icons.email), label: const Text('E-mail chef'), onPressed: () => _envoyerEmailChef(insp)),
          TextButton.icon(icon: const Icon(Icons.attach_file), label: Text('Pieces ${(insp['pieces'] as List).length}'),
              onPressed: () => _pieces(insp)),
          IconButton(icon: const Icon(Icons.delete, color: Colors.redAccent), onPressed: () async {
            if (await _confirmer('Supprimer ${insp['code']} ?')) {
              inspections.remove(insp); await _log('Suppression ${insp['code']}'); _sauver();
            }
          }),
        ]),
      ]),
    ));
  }

  Future<void> _pieces(Map<String, dynamic> insp) async {
    await showModalBottomSheet(context: context, builder: (c) => StatefulBuilder(builder: (c, setS) => Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            FilledButton.icon(icon: const Icon(Icons.upload_file), label: const Text('Ajouter photo ou PDF'),
                onPressed: () async {
                  final r = await FilePicker.platform.pickFiles();
                  if (r == null || r.files.single.path == null) return;
                  final dir = await getApplicationDocumentsDirectory();
                  final nomF = '${DateTime.now().millisecondsSinceEpoch}_${r.files.single.name}';
                  await File(r.files.single.path!).copy('${dir.path}/$nomF');
                  (insp['pieces'] as List).add({'nom': r.files.single.name, 'chemin': '${dir.path}/$nomF'});
                  await _log('Upload ${r.files.single.name} sur ${insp['code']}');
                  _sauver(); setS(() {});
                }),
            ...(insp['pieces'] as List).map((p) => ListTile(
                  title: Text(p['nom']), trailing: const Icon(Icons.open_in_new),
                  onTap: () => OpenFilex.open(p['chemin']),
                )),
          ]),
        )));
  }

  @override Widget build(BuildContext c) {
    final q = norm(recherche.text);
    final inspFiltrees = inspections.where((i) => q.isEmpty || norm(jsonEncode(i)).contains(q)).toList();
    final pages = <Widget>[
      ListView(padding: const EdgeInsets.all(16), children: [
        if (societes.isEmpty) const Text('Aucune societe. Appuie sur + Societe.', style: TextStyle(color: texte2)),
        ...societes.map((s) {
          final ses = inspections.where((i) => i['societeId'] == s['id']).toList();
          final rouges = ses.where((i) => alertes(i).isNotEmpty).length;
          return Card(color: carte, margin: const EdgeInsets.only(bottom: 10), child: ListTile(
            leading: CircleAvatar(backgroundColor: accent, child: Text(s['nom'].toString().substring(0, 1).toUpperCase(), style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold))),
            title: Text(s['nom'], style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('RCCM ${s['rccm']}\n${ses.length} inspections • $rouges rouges'),
            isThreeLine: true,
            trailing: Wrap(children: [
              IconButton(icon: const Icon(Icons.add_circle, color: accent), tooltip: 'Nouvelle inspection',
                  onPressed: () => _ouvrirInspection(_nouvelleInspection(s))),
              IconButton(icon: const Icon(Icons.edit), onPressed: () => _formSociete(s)),
              IconButton(icon: const Icon(Icons.delete, color: Colors.redAccent), onPressed: () async {
                if (await _confirmer('Supprimer ${s['nom']} et ses ${ses.length} inspections ?')) {
                  inspections.removeWhere((i) => i['societeId'] == s['id']);
                  societes.remove(s); await _log('Suppression societe ${s['nom']}'); _sauver();
                }
              }),
            ]),
          ));
        }),
      ]),
      Column(children: [
        Padding(padding: const EdgeInsets.all(16), child: TextField(controller: recherche,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Rechercher lot, code, camion, scelle...', prefixIcon: Icon(Icons.search)))),
        Expanded(child: ListView(padding: const EdgeInsets.symmetric(horizontal: 16),
            children: inspFiltrees.map(_carteInspection).toList())),
      ]),
      ListView(padding: const EdgeInsets.all(16), children: [
        if (journal.isEmpty) const Text('Journal vide', style: TextStyle(color: texte2)),
        ...journal.map((j) => ListTile(dense: true, title: Text(j['action']),
            subtitle: Text('${j['date']} • ${j['qui']} • Inspecteur'))),
      ]),
      _parametres(),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(['Societes', 'Inspections', 'Journal', 'Parametres'][onglet]),
          actions: [Padding(padding: const EdgeInsets.only(right: 12),
              child: Center(child: Text(widget.user['nom'], style: const TextStyle(color: texte2))))]),
      body: pages[onglet],
      floatingActionButton: onglet == 0
          ? FloatingActionButton.extended(onPressed: () => _formSociete(), icon: const Icon(Icons.add), label: const Text('Societe'))
          : onglet == 1
              ? FloatingActionButton.extended(
                  onPressed: societes.isEmpty ? () => message(context, 'Cree d abord une societe') : () => _ouvrirInspection(_nouvelleInspection()),
                  icon: const Icon(Icons.add), label: const Text('Inspection'))
              : null,
      bottomNavigationBar: NavigationBar(selectedIndex: onglet, onDestinationSelected: (i) => setState(() => onglet = i),
          destinations: const [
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
          title: Text(widget.user['nom']), subtitle: Text('${widget.user['email']} • Inspecteur')),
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
      const SizedBox(height: 24),
      OutlinedButton.icon(icon: const Icon(Icons.logout), label: const Text('Se deconnecter'),
          onPressed: () async {
            final p = await SharedPreferences.getInstance();
            await p.remove('session'); widget.onDeconnecte();
          }),
    ]);
  }
}

// ---------- Editeur : 13 formulaires en onglets ----------
class EditeurInspection extends StatefulWidget {
  final Map<String, dynamic> insp; final List<Map<String, dynamic>> societes;
  const EditeurInspection({super.key, required this.insp, required this.societes});
  @override State<EditeurInspection> createState() => _EditeurState();
}
class _EditeurState extends State<EditeurInspection> {
  late Map<String, dynamic> insp;
  final ctls = <String, TextEditingController>{};

  @override void initState() {
    super.initState();
    insp = jsonDecode(jsonEncode(widget.insp));
    final forms = Map<String, dynamic>.from(insp['forms'] ?? {});
    for (final f in formulaires) {
      for (final ch in f.champs) {
        ctls['${f.id}_${ch.cle}'] = TextEditingController(text: ((forms[f.id] as Map?)?[ch.cle] ?? '').toString());
      }
    }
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

  @override Widget build(BuildContext c) {
    final al = alertes(_collecter());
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
            final rempli = f.champs.any((ch) => ctls['${f.id}_${ch.cle}']!.text.trim().isNotEmpty);
            return Tab(child: Row(children: [
              Icon(rempli ? Icons.check_circle : Icons.circle_outlined, size: 15,
                  color: rempli ? Colors.greenAccent : texte2),
              const SizedBox(width: 4), Text(f.id),
            ]));
          }).toList()),
        ),
        body: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: Row(children: [
            Expanded(child: DropdownButtonFormField<String>(
              value: widget.societes.any((s) => s['id'] == insp['societeId']) ? insp['societeId'] : null,
              decoration: const InputDecoration(labelText: 'Societe'),
              items: widget.societes.map((s) => DropdownMenuItem(value: s['id'].toString(), child: Text(s['nom']))).toList(),
              onChanged: (v) => setState(() {
                insp['societeId'] = v;
                final s = widget.societes.firstWhere((e) => e['id'] == v);
                for (final f in formulaires) {
                  if (ctls['${f.id}_societe']!.text.isEmpty) ctls['${f.id}_societe']!.text = s['nom'];
                  if (ctls['${f.id}_rccm']!.text.isEmpty) ctls['${f.id}_rccm']!.text = s['rccm'] ?? '';
                }
              }),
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
            decoration: BoxDecoration(color: al.isEmpty ? Colors.green.shade900 : Colors.red.shade900,
                borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              Icon(al.isEmpty ? Icons.verified : Icons.warning, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(child: Text(
                al.isEmpty ? 'Aucune incoherence pour le moment. Formulaires remplis : ${formsRemplis(insp)}/13'
                           : '${al.length} incoherence(s) : ${al.first}',
                style: const TextStyle(color: Colors.white, fontSize: 13))),
            ]),
          ),
          Expanded(child: TabBarView(children: formulaires.map((f) => ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  Text('${f.id} — ${f.titre}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  const Text('Tu peux laisser vide et revenir plus tard. Enregistre quand tu veux.',
                      style: TextStyle(color: texte2)),
                  const SizedBox(height: 14),
                  ...f.champs.map((ch) {
                    final ctl = ctls['${f.id}_${ch.cle}']!;
                    if (ch.type == 'd') {
                      return Padding(padding: const EdgeInsets.only(bottom: 12), child: TextField(
                        controller: ctl, readOnly: true, onTap: () => _choisirDate(ctl),
                        decoration: InputDecoration(labelText: ch.label, suffixIcon: const Icon(Icons.calendar_month)),
                      ));
                    }
                    return champTexte(ctl, ch.label,
                        clavier: ch.type == 'n' ? const TextInputType.numberWithOptions(decimal: true) : null);
                  }),
                  FilledButton.icon(icon: const Icon(Icons.save), label: const Text('Enregistrer ce formulaire'),
                      onPressed: () => Navigator.pop(context, _collecter())),
                  const SizedBox(height: 30),
                ],
              )).toList())),
        ]),
      ),
    );
  }
}
