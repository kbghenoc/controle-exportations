import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:open_filex/open_filex.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';

void main() => runApp(const AppPro());
final _uuid = Uuid();
final _fmt = DateFormat('dd/MM/yyyy HH:mm');

const fond = Color(0xFF0B0F14);
const carte = Color(0xFF151C24);
const carte2 = Color(0xFF1B2531);
const bordure = Color(0xFF243140);
const accent = Color(0xFF2DD4BF);
const accent2 = Color(0xFF38BDF8);
const gris = Color(0xFF94A3B8);
const rouge = Color(0xFFF87171);
const orange = Color(0xFFFBBF24);

const documents13 = [
  'F01 Expedition initiale', 'F02 Declaration Douane',
  'F03 Bon de sortie Douane', 'F04 Paiements et quittance',
  'F05 Autorisation Mines', 'F06 CEEC Licence et Evaluation',
  'F07 PV terrain', 'F08 PV de prelevement',
  'F09 Laboratoire prive', 'F10 Radioactivite CGEA',
  'F11 Facture et Packing List', 'F12 Fiche OGEFREM FERE',
  'F13 Convoi et Non-Objection',
];

// ================= ANIMATION D'APPARITION =================

class Apparition extends StatelessWidget {
  final Widget child;
  final int index;
  const Apparition({super.key, required this.child, this.index = 0});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 450 + index * 70),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 24 * (1 - t)),
          child: Transform.scale(scale: 0.97 + 0.03 * t, child: child),
        ),
      ),
      child: child,
    );
  }
}

// ================= MODELES =================

class Societe {
  String id, nom, rccm, adresse, contact;
  Societe({required this.id, required this.nom, this.rccm = '',
      this.adresse = '', this.contact = ''});
  Map<String, dynamic> toJson() => {'id': id, 'nom': nom, 'rccm': rccm,
      'adresse': adresse, 'contact': contact};
  static Societe fromJson(Map<String, dynamic> j) => Societe(
      id: j['id'], nom: j['nom'], rccm: j['rccm'] ?? '',
      adresse: j['adresse'] ?? '', contact: j['contact'] ?? '');
}

class FichierJoint {
  String nom, date, chemin;
  int tailleKo;
  FichierJoint({required this.nom, required this.tailleKo,
      required this.date, this.chemin = ''});
  Map<String, dynamic> toJson() => {'nom': nom, 'tailleKo': tailleKo,
      'date': date, 'chemin': chemin};
  static FichierJoint fromJson(Map<String, dynamic> j) => FichierJoint(
      nom: j['nom'], tailleKo: j['tailleKo'] ?? 0, date: j['date'] ?? '',
      chemin: j['chemin'] ?? '');
}

class Inspection {
  String id, societeId, code, lot, acheteur, designation;
  double masseNetteKg, masseBruteKg, prixUnitaire, valeurFacture,
      valeurDouane, valeurCeec, valeurMines, montantPaye;
  String numeroLicence, numeroScelle, chauffeur, camion, statut,
      dateCreation, dateAutorisation, datePrelevement, dateDeclaration;
  List<FichierJoint> fichiers;
  Map<String, bool> documents;

  Inspection({
    required this.id, required this.societeId, required this.code,
    required this.lot, this.acheteur = '', this.designation = '',
    this.masseNetteKg = 0, this.masseBruteKg = 0, this.prixUnitaire = 0,
    this.valeurFacture = 0, this.valeurDouane = 0, this.valeurCeec = 0,
    this.valeurMines = 0, this.montantPaye = 0, this.numeroLicence = '',
    this.numeroScelle = '', this.chauffeur = '', this.camion = '',
    this.statut = 'En cours', required this.dateCreation,
    this.dateAutorisation = '', this.datePrelevement = '',
    this.dateDeclaration = '', List<FichierJoint>? fichiers,
    Map<String, bool>? documents,
  })  : fichiers = fichiers ?? [],
        documents = documents ?? {for (final d in documents13) d: false};

  Map<String, dynamic> toJson() => {
        'id': id, 'societeId': societeId, 'code': code, 'lot': lot,
        'acheteur': acheteur, 'designation': designation,
        'masseNetteKg': masseNetteKg, 'masseBruteKg': masseBruteKg,
        'prixUnitaire': prixUnitaire, 'valeurFacture': valeurFacture,
        'valeurDouane': valeurDouane, 'valeurCeec': valeurCeec,
        'valeurMines': valeurMines, 'montantPaye': montantPaye,
        'numeroLicence': numeroLicence, 'numeroScelle': numeroScelle,
        'chauffeur': chauffeur, 'camion': camion, 'statut': statut,
        'dateCreation': dateCreation,
        'dateAutorisation': dateAutorisation,
        'datePrelevement': datePrelevement,
        'dateDeclaration': dateDeclaration,
        'fichiers': fichiers.map((e) => e.toJson()).toList(),
        'documents': documents,
      };

  static Inspection fromJson(Map<String, dynamic> j) => Inspection(
        id: j['id'], societeId: j['societeId'], code: j['code'],
        lot: j['lot'] ?? '', acheteur: j['acheteur'] ?? '',
        designation: j['designation'] ?? '',
        masseNetteKg: (j['masseNetteKg'] ?? 0).toDouble(),
        masseBruteKg: (j['masseBruteKg'] ?? 0).toDouble(),
        prixUnitaire: (j['prixUnitaire'] ?? 0).toDouble(),
        valeurFacture: (j['valeurFacture'] ?? 0).toDouble(),
        valeurDouane: (j['valeurDouane'] ?? 0).toDouble(),
        valeurCeec: (j['valeurCeec'] ?? 0).toDouble(),
        valeurMines: (j['valeurMines'] ?? 0).toDouble(),
        montantPaye: (j['montantPaye'] ?? 0).toDouble(),
        numeroLicence: j['numeroLicence'] ?? '',
        numeroScelle: j['numeroScelle'] ?? '',
        chauffeur: j['chauffeur'] ?? '', camion: j['camion'] ?? '',
        statut: j['statut'] ?? 'En cours',
        dateCreation: j['dateCreation'] ?? '',
        dateAutorisation: j['dateAutorisation'] ?? '',
        datePrelevement: j['datePrelevement'] ?? '',
        dateDeclaration: j['dateDeclaration'] ?? '',
        fichiers: (j['fichiers'] as List? ?? [])
            .map((e) => FichierJoint.fromJson(e)).toList(),
        documents: (j['documents'] as Map?)?.map(
            (k, v) => MapEntry(k.toString(), v == true)),
      );

  Inspection copie(String nouveauCode) => Inspection(
        id: _uuid.v4(), societeId: societeId, code: nouveauCode, lot: lot,
        acheteur: acheteur, designation: designation,
        masseNetteKg: masseNetteKg, masseBruteKg: masseBruteKg,
        prixUnitaire: prixUnitaire, valeurFacture: valeurFacture,
        valeurDouane: valeurDouane, valeurCeec: valeurCeec,
        valeurMines: valeurMines, montantPaye: montantPaye,
        numeroLicence: numeroLicence, numeroScelle: numeroScelle,
        chauffeur: chauffeur, camion: camion, statut: 'En cours',
        dateCreation: _fmt.format(DateTime.now()),
        dateAutorisation: dateAutorisation,
        datePrelevement: datePrelevement,
        dateDeclaration: dateDeclaration,
        fichiers: List.from(fichiers), documents: Map.from(documents),
      );

  DateTime? _date(String s) {
    try { return DateFormat('dd/MM/yyyy').parseStrict(s.trim()); }
    catch (_) { return null; }
  }

  List<Map<String, String>> alertes() {
    final l = <Map<String, String>>[];
    void add(String n, String t, String d) =>
        l.add({'niveau': n, 'titre': t, 'detail': d});
    if (numeroScelle.isEmpty) add('ROUGE', 'Scellage sans numero',
        'Aucun controle possible a la frontiere');
    if (lot.isEmpty) add('ROUGE', 'Lot manquant', 'Lot non identifiable');
    if (numeroLicence.isEmpty) add('ROUGE', 'Licence manquante',
        'Numero de licence export absent');
    final prix = {valeurMines, valeurFacture, valeurDouane, valeurCeec}
        .where((v) => v > 0).toSet();
    if (prix.length > 1) add('ROUGE', 'Plusieurs prix pour le meme lot',
        'Mines $valeurMines | Facture $valeurFacture | Douane $valeurDouane | CEEC $valeurCeec USD');
    final calcul = masseNetteKg * prixUnitaire;
    if (masseNetteKg > 0 && prixUnitaire > 0 &&
        (calcul - valeurFacture).abs() > 1) {
      add('ROUGE', 'Calcul facture incorrect',
          '$masseNetteKg x $prixUnitaire = ${calcul.toStringAsFixed(2)} contre $valeurFacture declare');
    }
    if (montantPaye > 0 && valeurFacture > 0 &&
        (montantPaye - valeurFacture).abs() > 1) {
      add('ORANGE', 'Paiement different de la facture',
          'Paye $montantPaye USD contre facture $valeurFacture USD');
    }
    if (masseBruteKg > 0 && masseNetteKg > 0 && masseBruteKg < masseNetteKg) {
      add('ORANGE', 'Masse brute inferieure a la masse nette',
          'Incoherence de pesage');
    }
    if (chauffeur.isEmpty) add('ORANGE', 'Chauffeur non renseigne',
        'A completer avant depart');
    if (camion.isEmpty) add('ORANGE', 'Camion non renseigne',
        'Plaque absente');
    final da = _date(dateAutorisation), dp = _date(datePrelevement),
        dd = _date(dateDeclaration);
    if (da != null && dp != null && dp.isAfter(da)) {
      add('ORANGE', 'Chronologie dates',
          'Prelevement $datePrelevement apres autorisation $dateAutorisation');
    }
    if (dd != null && da != null && dd.isBefore(da)) {
      add('ORANGE', 'Chronologie dates',
          'Declaration $dateDeclaration avant autorisation $dateAutorisation');
    }
    final manquants =
        documents13.where((d) => documents[d] != true).length;
    if (manquants > 0) add('INFO', 'Documents incomplets',
        '$manquants document(s) sur 13 non coche(s)');
    if (fichiers.isEmpty) add('INFO', 'Aucun document joint',
        'Ajouter photos / PV / facture');
    return l;
  }
}

class Journal {
  String id, date, action, detail, code, role;
  Journal({required this.id, required this.date, required this.action,
      required this.detail, required this.code, this.role = ''});
  Map<String, dynamic> toJson() => {'id': id, 'date': date,
      'action': action, 'detail': detail, 'code': code, 'role': role};
  static Journal fromJson(Map<String, dynamic> j) => Journal(
      id: j['id'], date: j['date'], action: j['action'],
      detail: j['detail'], code: j['code'], role: j['role'] ?? '');
}

// ================= APP =================

class AppPro extends StatelessWidget {
  const AppPro({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Controle Exportations Pro',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterialDesign: true,
          brightness: Brightness.dark,
          scaffoldBackgroundColor: fond,
          colorScheme: const ColorScheme.dark(
              primary: accent, surface: carte, onSurface: Colors.white),
          appBarTheme: const AppBarTheme(
              backgroundColor: fond, foregroundColor: Colors.white,
              elevation: 0),
          cardTheme: CardThemeData(
            color: carte, elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: const BorderSide(color: bordure),
            ),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true, fillColor: carte,
            labelStyle: const TextStyle(color: gris),
            hintStyle: const TextStyle(color: gris),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: bordure)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: bordure)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: accent, width: 1.5)),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: const Color(0xFF04211C),
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              textStyle: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: bordure),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
          ),
          navigationBarTheme: const NavigationBarThemeData(
              backgroundColor: carte,
              indicatorColor: Color(0xFF123B35),
              height: 72),
          chipTheme: ChipThemeData(
            backgroundColor: carte2,
            selectedColor: const Color(0xFF123B35),
            side: const BorderSide(color: bordure),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20)),
          ),
          dialogTheme: DialogThemeData(
            backgroundColor: carte,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24)),
          ),
          snackBarTheme: SnackBarThemeData(
            backgroundColor: carte2,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
          ),
        ),
        home: const SplashDark(),
      );
}

// ================= LANCEMENT DARK ANIME =================

class SplashDark extends StatefulWidget {
  const SplashDark({super.key});
  @override
  State<SplashDark> createState() => _SplashState();
}

class _SplashState extends State<SplashDark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 3000))
    ..forward();

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) _ouvrir();
    });
  }

  void _ouvrir() {
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 700),
      pageBuilder: (_, __, ___) => const PagePrincipale(),
      transitionsBuilder: (_, anim, __, child) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(
            scale: Tween(begin: 0.98, end: 1.0).animate(anim),
            child: child),
      ),
    ));
  }

  @override
  void dispose() { _c.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [Color(0xFF0B0F14), Color(0xFF0D1B22),
                Color(0xFF0B0F14)],
          ),
        ),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = Curves.easeInOutCubic.transform(_c.value);
            final largeur = MediaQuery.of(context).size.width - 96;
            return Center(child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Opacity(
                  opacity: t,
                  child: Transform.scale(
                    scale: 0.7 + 0.3 * t,
                    child: Container(
                      width: 124, height: 124,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                            colors: [Color(0xFF123B35), carte]),
                        borderRadius: BorderRadius.circular(36),
                        border: Border.all(color: accent, width: 1.5),
                        boxShadow: [
                          BoxShadow(color: accent.withOpacity(0.25),
                              blurRadius: 36, spreadRadius: 2),
                        ],
                      ),
                      child: const Icon(Icons.verified_user,
                          size: 66, color: accent),
                    ),
                  ),
                ),
                const SizedBox(height: 30),
                Opacity(
                  opacity: t,
                  child: const Text('CONTROLE\nDES EXPORTATIONS',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 27,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 3, height: 1.3)),
                ),
                const SizedBox(height: 12),
                Opacity(
                  opacity: t,
                  child: const Text('Inspection • Analyse • Rapport',
                      style: TextStyle(color: gris, fontSize: 15)),
                ),
                const SizedBox(height: 58),
                SizedBox(
                  width: largeur, height: 56,
                  child: Stack(children: [
                    Positioned(left: 0, right: 0, top: 34,
                        child: Container(height: 3, color: bordure)),
                    Positioned(left: 0, top: 34,
                        child: Container(height: 3,
                            width: largeur * t, color: accent)),
                    Positioned(left: (largeur - 36) * t, top: 0,
                        child: const Icon(Icons.local_shipping,
                            size: 36, color: Colors.white)),
                  ]),
                ),
                const SizedBox(height: 20),
                TextButton(onPressed: _ouvrir,
                    child: const Text('Passer',
                        style: TextStyle(color: gris))),
              ],
            ));
          },
        ),
      ),
    );
  }
}

// ================= PAGE PRINCIPALE =================

class PagePrincipale extends StatefulWidget {
  const PagePrincipale({super.key});
  @override
  State<PagePrincipale> createState() => _PagePrincipaleState();
}

class _PagePrincipaleState extends State<PagePrincipale> {
  List<Societe> societes = [];
  List<Inspection> inspections = [];
  List<Journal> journal = [];
  int onglet = 0;
  String recherche = '', filtreStatut = 'Tous';
  String role = 'Inspecteur';
  bool get peutSupprimer => role != 'Inspecteur';

  @override
  void initState() { super.initState(); _charger(); }

  Future<Directory> get _dir async {
    final d = await getApplicationDocumentsDirectory();
    final dir = Directory('${d.path}/controle_pro');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<void> _charger() async {
    try {
      final dir = await _dir;
      Future<List<dynamic>> lire(String n) async {
        final f = File('${dir.path}/$n');
        return await f.exists() ? jsonDecode(await f.readAsString()) : [];
      }
      societes = (await lire('societes.json'))
          .map((e) => Societe.fromJson(e)).toList();
      inspections = (await lire('inspections.json'))
          .map((e) => Inspection.fromJson(e)).toList();
      journal = (await lire('journal.json'))
          .map((e) => Journal.fromJson(e)).toList();
      setState(() {});
    } catch (_) {}
  }

  Future<void> _sauver() async {
    final dir = await _dir;
    await File('${dir.path}/societes.json')
        .writeAsString(jsonEncode(societes.map((e) => e.toJson()).toList()));
    await File('${dir.path}/inspections.json').writeAsString(
        jsonEncode(inspections.map((e) => e.toJson()).toList()));
    await File('${dir.path}/journal.json')
        .writeAsString(jsonEncode(journal.map((e) => e.toJson()).toList()));
  }

  void _log(String action, String detail, String code) {
    journal.insert(0, Journal(id: _uuid.v4(),
        date: _fmt.format(DateTime.now()), action: action,
        detail: detail, code: code, role: role));
    _sauver();
    if (mounted) setState(() {});
  }

  String _nouveauCode() {
    final d = DateTime.now();
    String p(int n) => n.toString().padLeft(2, '0');
    return 'INSP-${d.year}${p(d.month)}${p(d.day)}-${p(d.hour)}${p(d.minute)}${p(d.second)}';
  }

  void _msg(String t) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(t)));

  Future<bool> _confirmer(String titre, String msg) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(titre), content: Text(msg),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false),
                child: const Text('Annuler')),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Oui, confirmer',
                    style: TextStyle(color: Colors.white))),
          ],
        ),
      ) ?? false;

  Societe? _societeDe(Inspection ins) {
    final l = societes.where((s) => s.id == ins.societeId);
    return l.isEmpty ? null : l.first;
  }

  // ================= DIALOGUES =================

  Future<void> _dialogSociete({Societe? edit}) async {
    final nom = TextEditingController(text: edit?.nom ?? '');
    final rccm = TextEditingController(text: edit?.rccm ?? '');
    final adr = TextEditingController(text: edit?.adresse ?? '');
    final contact = TextEditingController(text: edit?.contact ?? '');
    Widget champ(TextEditingController c, String l) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(controller: c,
            decoration: InputDecoration(labelText: l)));
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(edit == null ? 'Nouvelle societe' : 'Modifier societe'),
        content: SingleChildScrollView(child: Column(children: [
          champ(nom, 'Nom societe *'), champ(rccm, 'RCCM'),
          champ(adr, 'Adresse'), champ(contact, 'Contact / Telephone'),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false),
              child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(c, true),
              child: const Text('Enregistrer')),
        ],
      ),
    );
    if (ok != true || nom.text.trim().isEmpty) return;
    if (edit == null) {
      final s = Societe(id: _uuid.v4(), nom: nom.text.trim(),
          rccm: rccm.text.trim(), adresse: adr.text.trim(),
          contact: contact.text.trim());
      societes.add(s);
      _log('CREATION SOCIETE', 'Societe ${s.nom} creee', s.nom);
    } else {
      edit.nom = nom.text.trim(); edit.rccm = rccm.text.trim();
      edit.adresse = adr.text.trim(); edit.contact = contact.text.trim();
      _log('MODIFICATION SOCIETE', 'Societe ${edit.nom} modifiee', edit.nom);
    }
    await _sauver(); setState(() {}); _msg('Societe enregistree');
  }

  Future<void> _dialogInspection(
      {Inspection? edit, String? societeIdForce}) async {
    if (societes.isEmpty) { _msg('Cree d abord une societe'); return; }
    String societeId = edit?.societeId ?? societeIdForce ?? societes.first.id;
    String statut = edit?.statut ?? 'En cours';
    final docs = Map<String, bool>.from(edit?.documents ??
        {for (final d in documents13) d: false});
    TextEditingController c(String v) => TextEditingController(text: v);
    String n(double v) => edit == null ? '' : v.toString();
    final lot = c(edit?.lot ?? ''), acheteur = c(edit?.acheteur ?? ''),
        desig = c(edit?.designation ?? ''),
        masseN = c(n(edit?.masseNetteKg ?? 0)),
        masseB = c(n(edit?.masseBruteKg ?? 0)),
        pu = c(n(edit?.prixUnitaire ?? 0)),
        vf = c(n(edit?.valeurFacture ?? 0)),
        vd = c(n(edit?.valeurDouane ?? 0)),
        vc = c(n(edit?.valeurCeec ?? 0)),
        vm = c(n(edit?.valeurMines ?? 0)),
        paye = c(n(edit?.montantPaye ?? 0)),
        lic = c(edit?.numeroLicence ?? ''),
        scelle = c(edit?.numeroScelle ?? ''),
        chauf = c(edit?.chauffeur ?? ''), camion = c(edit?.camion ?? ''),
        dAut = c(edit?.dateAutorisation ?? ''),
        dPrel = c(edit?.datePrelevement ?? ''),
        dDecl = c(edit?.dateDeclaration ?? '');

    Widget champ(TextEditingController t, String l,
            {bool nombre = false}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(controller: t,
              keyboardType: nombre ? TextInputType.number : null,
              decoration: InputDecoration(labelText: l)),
        );
    Widget deux(Widget a, Widget b) => Row(children: [
          Expanded(child: a), const SizedBox(width: 8), Expanded(child: b)]);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(edit == null
            ? 'Nouvelle inspection' : 'Modifier inspection'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: StatefulBuilder(builder: (ctx, setS) => Column(children: [
              DropdownButtonFormField<String>(
                value: societeId,
                decoration: const InputDecoration(labelText: 'Societe'),
                items: societes.map((s) => DropdownMenuItem(
                    value: s.id, child: Text(s.nom))).toList(),
                onChanged: (v) => setS(() => societeId = v!),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: statut,
                decoration: const InputDecoration(labelText: 'Statut'),
                items: ['En cours', 'Terminee', 'Bloquee', 'Modifiee']
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) => setS(() => statut = v!),
              ),
              const SizedBox(height: 12),
              champ(lot, 'Lot *'), champ(acheteur, 'Acheteur'),
              champ(desig, 'Designation'),
              deux(champ(masseN, 'Masse nette kg', nombre: true),
                  champ(masseB, 'Masse brute kg', nombre: true)),
              deux(champ(pu, 'Prix USD/kg', nombre: true),
                  champ(vf, 'Valeur facture USD', nombre: true)),
              deux(champ(vd, 'Valeur Douane', nombre: true),
                  champ(vc, 'Valeur CEEC', nombre: true)),
              deux(champ(vm, 'Valeur Mines USD', nombre: true),
                  champ(paye, 'Montant paye USD', nombre: true)),
              deux(champ(lic, 'N Licence'), champ(scelle, 'N Scelle')),
              deux(champ(chauf, 'Chauffeur'), champ(camion, 'Camion')),
              champ(dAut, 'Date autorisation (jj/mm/aaaa)'),
              champ(dPrel, 'Date prelevement (jj/mm/aaaa)'),
              champ(dDecl, 'Date declaration (jj/mm/aaaa)'),
              const Align(alignment: Alignment.centerLeft,
                  child: Text('Documents presents (13)',
                      style: TextStyle(fontWeight: FontWeight.bold))),
              for (final d in documents13)
                CheckboxListTile(
                  dense: true, contentPadding: EdgeInsets.zero,
                  activeColor: accent,
                  title: Text(d, style: const TextStyle(fontSize: 13)),
                  value: docs[d] ?? false,
                  onChanged: (v) => setS(() => docs[d] = v ?? false),
                ),
            ])),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Enregistrer')),
        ],
      ),
    );
    if (ok != true || lot.text.trim().isEmpty) return;
    double d(TextEditingController t) =>
        double.tryParse(t.text.replaceAll(',', '.')) ?? 0;
    if (edit == null) {
      final ins = Inspection(
        id: _uuid.v4(), societeId: societeId, code: _nouveauCode(),
        lot: lot.text.trim(), acheteur: acheteur.text.trim(),
        designation: desig.text.trim(), masseNetteKg: d(masseN),
        masseBruteKg: d(masseB), prixUnitaire: d(pu),
        valeurFacture: d(vf), valeurDouane: d(vd), valeurCeec: d(vc),
        valeurMines: d(vm), montantPaye: d(paye),
        numeroLicence: lic.text.trim(), numeroScelle: scelle.text.trim(),
        chauffeur: chauf.text.trim(), camion: camion.text.trim(),
        statut: statut, dateCreation: _fmt.format(DateTime.now()),
        dateAutorisation: dAut.text.trim(),
        datePrelevement: dPrel.text.trim(),
        dateDeclaration: dDecl.text.trim(), documents: docs,
      );
      inspections.insert(0, ins);
      _log('CREATION INSPECTION',
          'Inspection ${ins.code} - Lot ${ins.lot} creee', ins.code);
    } else {
      edit.societeId = societeId; edit.lot = lot.text.trim();
      edit.acheteur = acheteur.text.trim();
      edit.designation = desig.text.trim();
      edit.masseNetteKg = d(masseN); edit.masseBruteKg = d(masseB);
      edit.prixUnitaire = d(pu); edit.valeurFacture = d(vf);
      edit.valeurDouane = d(vd); edit.valeurCeec = d(vc);
      edit.valeurMines = d(vm); edit.montantPaye = d(paye);
      edit.numeroLicence = lic.text.trim();
      edit.numeroScelle = scelle.text.trim();
      edit.chauffeur = chauf.text.trim(); edit.camion = camion.text.trim();
      edit.statut = statut; edit.dateAutorisation = dAut.text.trim();
      edit.datePrelevement = dPrel.text.trim();
      edit.dateDeclaration = dDecl.text.trim(); edit.documents = docs;
      _log('MODIFICATION INSPECTION',
          'Inspection ${edit.code} modifiee', edit.code);
    }
    await _sauver(); setState(() {}); _msg('Inspection enregistree');
  }

  Future<void> _dupliquer(Inspection ins) async {
    final copie = ins.copie(_nouveauCode());
    inspections.insert(0, copie);
    _log('DUPLICATION',
        'Inspection ${ins.code} dupliquee vers ${copie.code}', copie.code);
    await _sauver(); setState(() {});
    _msg('Inspection dupliquee : ${copie.code}');
  }

  Future<void> _supprimerInspection(Inspection ins) async {
    if (!peutSupprimer) {
      _msg('Role Inspecteur : suppression interdite'); return;
    }
    if (!await _confirmer('Supprimer ?',
        'Supprimer ${ins.code} - Lot ${ins.lot} ?')) return;
    inspections.remove(ins);
    _log('SUPPRESSION', 'Inspection ${ins.code} supprimee', ins.code);
    await _sauver(); setState(() {});
  }

  Future<void> _supprimerSociete(Societe s) async {
    if (!peutSupprimer) {
      _msg('Role Inspecteur : suppression interdite'); return;
    }
    final nb = inspections.where((i) => i.societeId == s.id).length;
    if (!await _confirmer('Supprimer societe ?',
        'Supprimer ${s.nom} et ses $nb inspection(s) ?')) return;
    inspections.removeWhere((i) => i.societeId == s.id);
    societes.remove(s);
    _log('SUPPRESSION SOCIETE',
        'Societe ${s.nom} supprimee avec $nb inspections', s.nom);
    await _sauver(); setState(() {});
  }

  // ================= UPLOAD =================

  Future<void> _ajouterFichier(Inspection ins) async {
    final resultat = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
      allowMultiple: true,
    );
    if (resultat == null) return;
    final dir = await _dir;
    final dossier = Directory('${dir.path}/pieces/${ins.code}');
    await dossier.create(recursive: true);
    for (final f in resultat.files) {
      if (f.path == null) continue;
      final copie = await File(f.path!).copy('${dossier.path}/${f.name}');
      ins.fichiers.add(FichierJoint(
        nom: f.name, tailleKo: (f.size / 1024).round(),
        date: _fmt.format(DateTime.now()), chemin: copie.path,
      ));
      _log('UPLOAD', 'Fichier ${f.name} ajoute a ${ins.code}', ins.code);
    }
    await _sauver(); setState(() {}); _msg('Document(s) joint(s)');
  }

  void _voirFichiers(Inspection ins) {
    showModalBottomSheet(
      context: context,
      backgroundColor: carte,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (c) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(16),
        children: [
          const ListTile(title: Text('Documents joints',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
          if (ins.fichiers.isEmpty)
            const ListTile(title: Text('Aucun document')),
          for (final f in ins.fichiers)
            ListTile(
              leading: const Icon(Icons.attach_file, color: accent),
              title: Text(f.nom),
              subtitle: Text('${f.tailleKo} Ko • ${f.date}',
                  style: const TextStyle(color: gris)),
              trailing: IconButton(
                icon: const Icon(Icons.open_in_new),
                onPressed: f.chemin.isEmpty
                    ? null : () => OpenFilex.open(f.chemin),
              ),
            ),
        ],
      ),
    );
  }

  // ================= SAUVEGARDE / EXPORTS =================

  Future<void> _sauvegarderTout() async {
    final dir = await _dir;
    final f = File('${dir.path}/sauvegarde_controle.json');
    await f.writeAsString(jsonEncode({
      'societes': societes.map((e) => e.toJson()).toList(),
      'inspections': inspections.map((e) => e.toJson()).toList(),
      'journal': journal.map((e) => e.toJson()).toList(),
    }));
    _log('SAUVEGARDE', 'Sauvegarde complete exportee', '-');
    await Share.shareXFiles([XFile(f.path)],
        text: 'Sauvegarde Controle Exportations');
  }

  Future<void> _restaurerTout() async {
    final r = await FilePicker.platform.pickFiles(
        type: FileType.custom, allowedExtensions: ['json']);
    if (r == null || r.files.single.path == null) return;
    if (!await _confirmer('Restaurer ?',
        'Remplacer toutes les donnees actuelles ?')) return;
    final data =
        jsonDecode(await File(r.files.single.path!).readAsString());
    societes = (data['societes'] as List)
        .map((e) => Societe.fromJson(e)).toList();
    inspections = (data['inspections'] as List)
        .map((e) => Inspection.fromJson(e)).toList();
    journal = (data['journal'] as List)
        .map((e) => Journal.fromJson(e)).toList();
    _log('RESTAURATION', 'Donnees restaurees depuis sauvegarde', '-');
    await _sauver(); setState(() {}); _msg('Restauration terminee');
  }

  Future<void> _exporterJournalCsv() async {
    final dir = await _dir;
    final lignes = [
      'date;role;action;detail;code',
      for (final j in journal)
        '${j.date};${j.role};${j.action};${j.detail.replaceAll(';', ',')};${j.code}',
    ];
    final f = File('${dir.path}/journal.csv');
    await f.writeAsString(lignes.join('\n'));
    _log('EXPORT CSV', 'Journal exporte en CSV', '-');
    await Share.shareXFiles([XFile(f.path)],
        text: 'Journal des operations');
  }

  Future<void> _exporterInspectionsCsv() async {
    final dir = await _dir;
    final lignes = [
      'code;societe;lot;acheteur;masseNetteKg;valeurFacture;statut;rouges',
      for (final i in inspections)
        '${i.code};${_societeDe(i)?.nom ?? ''};${i.lot};${i.acheteur};'
            '${i.masseNetteKg};${i.valeurFacture};${i.statut};'
            '${i.alertes().where((a) => a['niveau'] == 'ROUGE').length}',
    ];
    final f = File('${dir.path}/inspections.csv');
    await f.writeAsString(lignes.join('\n'));
    _log('EXPORT CSV', 'Inspections exportees en CSV', '-');
    await Share.shareXFiles([XFile(f.path)], text: 'Liste des inspections');
  }

  // ================= PDF =================

  pw.Widget _cell(String t, [bool bold = false, bool white = false]) =>
      pw.Container(
        padding: const pw.EdgeInsets.all(7),
        child: pw.Text(t,
            style: pw.TextStyle(
                fontSize: 9,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                color: white ? PdfColors.white : PdfColors.black)),
      );

  Future<Uint8List> _buildPdf(Inspection ins, Societe? soc) async {
    final doc = pw.Document();
    final alertes = ins.alertes();
    final rouges = alertes.where((a) => a['niveau'] == 'ROUGE').length;
    final oranges = alertes.where((a) => a['niveau'] == 'ORANGE').length;
    final th = pw.TextStyle(fontSize: 9, color: PdfColors.grey700);
    pw.Widget titre(String t) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
        child: pw.Text(t,
            style: pw.TextStyle(fontSize: 12,
                fontWeight: pw.FontWeight.bold, color: PdfColors.teal900)));

    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      header: (ctx) => pw.Column(children: [
        pw.Container(
          padding: const pw.EdgeInsets.all(14),
          decoration: pw.BoxDecoration(color: PdfColors.teal900,
              borderRadius: pw.BorderRadius.circular(12)),
          child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('CONTROLE DES EXPORTATIONS',
                          style: pw.TextStyle(color: PdfColors.white,
                              fontSize: 16, fontWeight: pw.FontWeight.bold)),
                      pw.Text('Inspection - Analyse - Rapport',
                          style: pw.TextStyle(
                              color: PdfColors.teal100, fontSize: 9)),
                    ]),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                      horizontal: 10, vertical: 6),
                  decoration: pw.BoxDecoration(
                      color: rouges > 0
                          ? PdfColors.red700 : PdfColors.green700,
                      borderRadius: pw.BorderRadius.circular(20)),
                  child: pw.Text(rouges > 0 ? '$rouges ROUGE' : 'CONFORME',
                      style: pw.TextStyle(color: PdfColors.white,
                          fontSize: 9, fontWeight: pw.FontWeight.bold)),
                ),
              ]),
        ),
        pw.SizedBox(height: 10),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Code : ${ins.code}',
                  style: pw.TextStyle(
                      fontSize: 9, fontWeight: pw.FontWeight.bold)),
              pw.Text('Date : ${ins.dateCreation} - Role : $role',
                  style: th),
            ]),
        pw.Divider(color: PdfColors.teal900, thickness: 1.5),
      ]),
      footer: (ctx) => pw.Column(children: [
        pw.Divider(),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Rapport genere automatiquement', style: th),
              pw.Text('Page ${ctx.pageNumber} / ${ctx.pagesCount}',
                  style: th),
            ]),
      ]),
      build: (ctx) => [
        titre('1. SOCIETE'),
        pw.Table(border: pw.TableBorder.all(color: PdfColors.grey300),
            children: [
              pw.TableRow(children: [_cell('Societe', true),
                _cell(soc?.nom ?? '-'), _cell('RCCM', true),
                _cell(soc?.rccm ?? '-')]),
              pw.TableRow(children: [_cell('Adresse', true),
                _cell(soc?.adresse ?? '-'), _cell('Contact', true),
                _cell(soc?.contact ?? '-')]),
            ]),
        titre('2. DONNEES DE L\'INSPECTION'),
        pw.Table(border: pw.TableBorder.all(color: PdfColors.grey300),
            children: [
              pw.TableRow(children: [_cell('Lot', true), _cell(ins.lot),
                _cell('Acheteur', true), _cell(ins.acheteur)]),
              pw.TableRow(children: [_cell('Designation', true),
                _cell(ins.designation), _cell('Licence', true),
                _cell(ins.numeroLicence)]),
              pw.TableRow(children: [_cell('Masse nette', true),
                _cell('${ins.masseNetteKg} kg'), _cell('Masse brute', true),
                _cell('${ins.masseBruteKg} kg')]),
              pw.TableRow(children: [_cell('Prix unitaire', true),
                _cell('${ins.prixUnitaire} USD/kg'),
                _cell('Montant paye', true),
                _cell('${ins.montantPaye} USD')]),
              pw.TableRow(children: [_cell('Chauffeur / Camion', true),
                _cell('${ins.chauffeur} / ${ins.camion}'),
                _cell('N Scelle', true),
                _cell(ins.numeroScelle.isEmpty
                    ? '(vide)' : ins.numeroScelle)]),
              pw.TableRow(children: [_cell('Autorisation', true),
                _cell(ins.dateAutorisation), _cell('Prelevement', true),
                _cell(ins.datePrelevement)]),
              pw.TableRow(children: [_cell('Declaration', true),
                _cell(ins.dateDeclaration), _cell('Statut', true),
                _cell(ins.statut)]),
            ]),
        titre('3. COMPARAISON DES VALEURS (USD)'),
        pw.Table(border: pw.TableBorder.all(color: PdfColors.grey300),
            children: [
              pw.TableRow(
                  decoration: pw.BoxDecoration(color: PdfColors.teal900),
                  children: [_cell('Source', true, true),
                    _cell('Valeur USD', true, true),
                    _cell('Ecart vs Facture', true, true)]),
              pw.TableRow(children: [_cell('Mines'),
                _cell(ins.valeurMines.toStringAsFixed(2)),
                _cell((ins.valeurMines - ins.valeurFacture)
                    .toStringAsFixed(2))]),
              pw.TableRow(children: [_cell('Facture'),
                _cell(ins.valeurFacture.toStringAsFixed(2)),
                _cell('0.00')]),
              pw.TableRow(children: [_cell('Douane'),
                _cell(ins.valeurDouane.toStringAsFixed(2)),
                _cell((ins.valeurDouane - ins.valeurFacture)
                    .toStringAsFixed(2))]),
              pw.TableRow(children: [_cell('CEEC'),
                _cell(ins.valeurCeec.toStringAsFixed(2)),
                _cell((ins.valeurCeec - ins.valeurFacture)
                    .toStringAsFixed(2))]),
            ]),
        titre('4. ALERTES ($rouges rouges, $oranges oranges)'),
        if (alertes.isEmpty)
          pw.Text('Aucune alerte. Dossier coherent.', style: th),
        ...alertes.map((a) {
          final estRouge = a['niveau'] == 'ROUGE';
          final col = estRouge ? PdfColors.red700 : PdfColors.amber700;
          return pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 6),
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
                color: estRouge ? PdfColors.red50 : PdfColors.amber50,
                border: pw.Border(
                    left: pw.BorderSide(color: col, width: 3)),
                borderRadius: pw.BorderRadius.circular(8)),
            child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('[${a['niveau']}] ${a['titre']}',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold,
                          color: col, fontSize: 10)),
                  pw.Text(a['detail'] ?? '',
                      style: const pw.TextStyle(fontSize: 9)),
                ]),
          );
        }),
        titre('5. DOCUMENTS 13'),
        pw.Table(border: pw.TableBorder.all(color: PdfColors.grey300),
            children: [
              for (final d in documents13)
                pw.TableRow(children: [
                  _cell(d),
                  _cell(ins.documents[d] == true ? 'Present' : 'Manquant'),
                ]),
            ]),
        titre('6. PIECES JOINTES (${ins.fichiers.length})'),
        if (ins.fichiers.isEmpty)
          pw.Text('Aucune piece jointe.', style: th),
        if (ins.fichiers.isNotEmpty)
          pw.Table(border: pw.TableBorder.all(color: PdfColors.grey300),
              children: [
                pw.TableRow(children: [_cell('Nom', true),
                  _cell('Taille', true), _cell('Date', true)]),
                ...ins.fichiers.map((f) => pw.TableRow(children: [
                      _cell(f.nom), _cell('${f.tailleKo} Ko'),
                      _cell(f.date)])),
              ]),
      ],
    ));
    return doc.save();
  }

  Future<File> _fichierPdf(Inspection ins) async {
    final bytes = await _buildPdf(ins, _societeDe(ins));
    final dir = await getApplicationDocumentsDirectory();
    final f = File('${dir.path}/RAPPORT_${ins.code}.pdf');
    await f.writeAsBytes(bytes);
    return f;
  }

  Future<void> _partagerPdf(Inspection ins) async {
    final f = await _fichierPdf(ins);
    _log('PARTAGE PDF', 'PDF ${ins.code} partage', ins.code);
    await Share.shareXFiles([XFile(f.path)],
        text: 'Rapport ${ins.code} - Lot ${ins.lot}');
  }

  Future<void> _ouvrirPdf(Inspection ins) async {
    final f = await _fichierPdf(ins);
    _log('OUVERTURE PDF', 'PDF ${ins.code} ouvert', ins.code);
    await OpenFilex.open(f.path);
  }

  Future<void> _apercuPdf(Inspection ins) async {
    final bytes = await _buildPdf(ins, _societeDe(ins));
    await Printing.layoutPdf(onLayout: (f) => bytes);
  }

  // ================= UI =================

  @override
  Widget build(BuildContext context) {
    final q = recherche.toLowerCase();
    final filtres = inspections.where((i) =>
        (filtreStatut == 'Tous' || i.statut == filtreStatut) &&
        (q.isEmpty || i.lot.toLowerCase().contains(q) ||
            i.code.toLowerCase().contains(q) ||
            i.acheteur.toLowerCase().contains(q) ||
            i.camion.toLowerCase().contains(q))).toList();
    final rougesTotal = inspections.fold(0, (a, i) =>
        a + i.alertes().where((x) => x['niveau'] == 'ROUGE').length);

    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Controle Exportations',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              Text('${societes.length} societes • ${inspections.length} '
                  'inspections • $rougesTotal rouges • $role',
                  style: const TextStyle(fontSize: 12, color: gris)),
            ]),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.admin_panel_settings),
            color: carte2,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18)),
            onSelected: (v) {
              if (['Inspecteur', 'Superviseur', 'Administrateur']
                  .contains(v)) {
                setState(() => role = v);
                _log('ROLE', 'Role actif : $v', '-');
              }
              if (v == 'sauvegarde') _sauvegarderTout();
              if (v == 'restauration') _restaurerTout();
              if (v == 'csvJournal') _exporterJournalCsv();
              if (v == 'csvInspections') _exporterInspectionsCsv();
            },
            itemBuilder: (c) => const [
              PopupMenuItem(value: 'Inspecteur',
                  child: Text('Role : Inspecteur')),
              PopupMenuItem(value: 'Superviseur',
                  child: Text('Role : Superviseur')),
              PopupMenuItem(value: 'Administrateur',
                  child: Text('Role : Administrateur')),
              PopupMenuDivider(),
              PopupMenuItem(value: 'sauvegarde',
                  child: Text('Sauvegarder tout')),
              PopupMenuItem(value: 'restauration',
                  child: Text('Restaurer une sauvegarde')),
              PopupMenuItem(value: 'csvJournal',
                  child: Text('Exporter journal CSV')),
              PopupMenuItem(value: 'csvInspections',
                  child: Text('Exporter inspections CSV')),
            ],
          ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 380),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: SlideTransition(
            position: Tween(
                    begin: const Offset(0.04, 0), end: Offset.zero)
                .animate(anim),
            child: child,
          ),
        ),
        child: KeyedSubtree(
          key: ValueKey(onglet),
          child: onglet == 0
              ? _vueSocietes()
              : onglet == 1
                  ? _vueInspections(filtres)
                  : _vueJournal(),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: onglet,
        animationDuration: const Duration(milliseconds: 450),
        onDestinationSelected: (i) => setState(() => onglet = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.business_outlined),
              selectedIcon: Icon(Icons.business, color: accent),
              label: 'Societes'),
          NavigationDestination(
              icon: Icon(Icons.assignment_outlined),
              selectedIcon: Icon(Icons.assignment, color: accent),
              label: 'Inspections'),
          NavigationDestination(
              icon: Icon(Icons.history),
              selectedIcon: Icon(Icons.history, color: accent),
              label: 'Journal'),
        ],
      ),
      floatingActionButton: onglet == 2
          ? null
          : FloatingActionButton.extended(
              backgroundColor: accent,
              foregroundColor: const Color(0xFF04211C),
              onPressed: () => onglet == 0
                  ? _dialogSociete() : _dialogInspection(),
              icon: const Icon(Icons.add),
              label: Text(onglet == 0 ? 'Societe' : 'Inspection',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
    );
  }

  Widget _vide(String t, String s, IconData ic, VoidCallback on) =>
      Center(child: Padding(
        padding: const EdgeInsets.all(28),
        child: Apparition(child: Column(
            mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 110, height: 110,
            decoration: BoxDecoration(
              color: carte, shape: BoxShape.circle,
              border: Border.all(color: bordure),
            ),
            child: Icon(ic, size: 52, color: accent),
          ),
          const SizedBox(height: 22),
          Text(t, style: const TextStyle(
              fontSize: 21, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(s, textAlign: TextAlign.center,
              style: const TextStyle(color: gris, height: 1.4)),
          const SizedBox(height: 22),
          FilledButton.icon(onPressed: on,
              icon: const Icon(Icons.add),
              label: const Text('Commencer')),
        ])),
      ));

  Widget _vueSocietes() {
    if (societes.isEmpty) {
      return _vide('Aucune societe',
          'Cree ta premiere societe.\nAucune donnee par defaut.',
          Icons.business, () => _dialogSociete());
    }
    final rouges = inspections.fold(0, (a, i) =>
        a + i.alertes().where((x) => x['niveau'] == 'ROUGE').length);
    final valeurTotale =
        inspections.fold(0.0, (a, i) => a + i.valeurFacture);
    return ListView(
      padding: const EdgeInsets.all(16),
      physics: const BouncingScrollPhysics(),
      children: [
        Apparition(child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color(0xFF123B35), Color(0xFF122A3A), carte],
            ),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: accent.withOpacity(0.35)),
            boxShadow: [
              BoxShadow(color: accent.withOpacity(0.12),
                  blurRadius: 28, offset: const Offset(0, 10)),
            ],
          ),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('TABLEAU DE BORD',
                style: TextStyle(color: accent, fontSize: 11,
                    letterSpacing: 2, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Text('${inspections.length} inspections',
                style: const TextStyle(
                    fontSize: 28, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text('$rouges alertes rouges • '
                '${valeurTotale.toStringAsFixed(2)} USD controles',
                style: const TextStyle(color: gris)),
            const SizedBox(height: 18),
            Row(children: [
              _miniStat(Icons.business, '${societes.length}', 'Societes'),
              const SizedBox(width: 10),
              _miniStat(Icons.error_outline, '$rouges', 'Rouges'),
              const SizedBox(width: 10),
              _miniStat(Icons.history, '${journal.length}', 'Operations'),
            ]),
          ]),
        )),
        const SizedBox(height: 18),
        for (var i = 0; i < societes.length; i++)
          Apparition(index: i + 1, child: _carteSociete(societes[i])),
        const SizedBox(height: 80),
      ],
    );
  }

  Widget _miniStat(IconData ic, String v, String l) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.22),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: bordure),
          ),
          child: Column(children: [
            Icon(ic, color: accent, size: 20),
            const SizedBox(height: 6),
            Text(v, style: const TextStyle(
                fontWeight: FontWeight.bold, fontSize: 16)),
            Text(l, style: const TextStyle(color: gris, fontSize: 11)),
          ]),
        ),
      );

  Widget _carteSociete(Societe s) {
    final liste = inspections.where((i) => i.societeId == s.id).toList();
    final rouges = liste.fold(0, (a, i) =>
        a + i.alertes().where((x) => x['niveau'] == 'ROUGE').length);
    final valeur = liste.fold(0.0, (a, i) => a + i.valeurFacture);
    final masse = liste.fold(0.0, (a, i) => a + i.masseNetteKg);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        leading: Container(
          width: 52, height: 52,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
                colors: [Color(0xFF123B35), Color(0xFF122A3A)]),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accent.withOpacity(0.4)),
          ),
          child: Center(child: Text(
              s.nom.isNotEmpty ? s.nom[0].toUpperCase() : '?',
              style: const TextStyle(color: accent,
                  fontWeight: FontWeight.bold, fontSize: 20))),
        ),
        title: Text(s.nom,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(
            '${s.rccm} • ${s.adresse}\n'
            '${liste.length} inspections • $rouges rouges • '
            '${masse.toStringAsFixed(0)} kg • '
            '${valeur.toStringAsFixed(2)} USD',
            style: const TextStyle(color: gris, height: 1.4)),
        isThreeLine: true,
        trailing: PopupMenuButton<String>(
          color: carte2,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18)),
          onSelected: (v) {
            if (v == 'edit') _dialogSociete(edit: s);
            if (v == 'del') _supprimerSociete(s);
            if (v == 'new') _dialogInspection(societeIdForce: s.id);
          },
          itemBuilder: (c) => const [
            PopupMenuItem(value: 'new',
                child: Text('Nouvelle inspection')),
            PopupMenuItem(value: 'edit', child: Text('Modifier')),
            PopupMenuItem(value: 'del', child: Text('Supprimer')),
          ],
        ),
      ),
    );
  }

  Widget _vueInspections(List<Inspection> liste) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          child: TextField(
            onChanged: (v) => setState(() => recherche = v),
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search, color: accent),
                hintText: 'Rechercher lot, code, acheteur, camion...'),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          physics: const BouncingScrollPhysics(),
          child: Row(children: [
            for (final st in ['Tous', 'En cours', 'Terminee', 'Bloquee'])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(st),
                  selected: filtreStatut == st,
                  showCheckmark: false,
                  labelStyle: TextStyle(
                      color: filtreStatut == st ? accent : Colors.white,
                      fontWeight: FontWeight.bold),
                  onSelected: (_) => setState(() => filtreStatut = st),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: liste.isEmpty
              ? _vide('Aucune inspection',
                  'Cree une inspection pour une societe.',
                  Icons.assignment, () => _dialogInspection())
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
                  physics: const BouncingScrollPhysics(),
                  itemCount: liste.length,
                  itemBuilder: (c, idx) => Apparition(
                      index: idx, child: _carteInspection(liste[idx])),
                ),
        ),
      ]);

  Widget _badge(String texte, Color couleur) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: couleur.withOpacity(0.14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: couleur.withOpacity(0.45)),
        ),
        child: Text(texte,
            style: TextStyle(color: couleur,
                fontWeight: FontWeight.bold, fontSize: 11)),
      );

  Widget _carteInspection(Inspection ins) {
    final soc = _societeDe(ins);
    final al = ins.alertes();
    final rouges = al.where((a) => a['niveau'] == 'ROUGE').length;
    final docsOk = documents13.where((d) => ins.documents[d] == true).length;
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
          Row(children: [
            Expanded(child: Text(ins.code,
                style: const TextStyle(
                    color: accent, fontWeight: FontWeight.bold))),
            _badge(rouges > 0 ? '$rouges ROUGE' : 'CONFORME',
                rouges > 0 ? rouge : accent),
          ]),
          const SizedBox(height: 8),
          Text('Lot ${ins.lot} • ${soc?.nom ?? 'Societe inconnue'}',
              style: const TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 17)),
          const SizedBox(height: 5),
          Text('${ins.acheteur} • ${ins.designation} • '
              '${ins.masseNetteKg} kg • ${ins.valeurFacture} USD',
              style: const TextStyle(color: gris, height: 1.35)),
          const SizedBox(height: 12),
          Row(children: [
            _badge(ins.statut, accent2),
            const SizedBox(width: 8),
            _badge('Docs $docsOk/13',
                docsOk == 13 ? accent : orange),
            const SizedBox(width: 8),
            _badge('${ins.fichiers.length} pieces', gris),
          ]),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: docsOk / 13),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (c, v, _) => LinearProgressIndicator(
                value: v, minHeight: 8,
                backgroundColor: bordure,
                color: docsOk == 13 ? accent : orange,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final a in al.take(3))
              Chip(
                label: Text(a['titre'] ?? '',
                    style: const TextStyle(fontSize: 11)),
                backgroundColor: a['niveau'] == 'ROUGE'
                    ? rouge.withOpacity(0.13)
                    : orange.withOpacity(0.13),
                side: BorderSide(
                    color: (a['niveau'] == 'ROUGE' ? rouge : orange)
                        .withOpacity(0.4)),
              ),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: OutlinedButton.icon(
                onPressed: () => _dialogInspection(edit: ins),
                icon: const Icon(Icons.edit, size: 16),
                label: const Text('Modifier'))),
            const SizedBox(width: 6),
            Expanded(child: OutlinedButton.icon(
                onPressed: () => _dupliquer(ins),
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Dupliquer'))),
            IconButton(
                onPressed: () => _supprimerInspection(ins),
                icon: const Icon(Icons.delete, color: rouge)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: OutlinedButton.icon(
                onPressed: () => _ajouterFichier(ins),
                icon: const Icon(Icons.upload_file),
                label: Text('Upload (${ins.fichiers.length})'))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(
                onPressed: () => _voirFichiers(ins),
                icon: const Icon(Icons.attach_file),
                label: const Text('Pieces'))),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: FilledButton.icon(
                onPressed: () => _apercuPdf(ins),
                icon: const Icon(Icons.visibility),
                label: const Text('PDF'))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(
                onPressed: () => _partagerPdf(ins),
                icon: const Icon(Icons.share),
                label: const Text('Partager'))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(
                onPressed: () => _ouvrirPdf(ins),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Ouvrir'))),
          ]),
        ]),
      ),
    );
  }

  Widget _vueJournal() {
    if (journal.isEmpty) {
      return _vide('Journal vide',
          'Chaque operation sera tracee ici.',
          Icons.history, () => setState(() => onglet = 0));
    }
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Expanded(child: OutlinedButton.icon(
              onPressed: _exporterJournalCsv,
              icon: const Icon(Icons.table_chart),
              label: const Text('Journal CSV'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(
              onPressed: _sauvegarderTout,
              icon: const Icon(Icons.backup),
              label: const Text('Sauvegarde'))),
        ]),
      ),
      Expanded(child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        physics: const BouncingScrollPhysics(),
        itemCount: journal.length,
        itemBuilder: (c, i) {
          final j = journal[i];
          final col = j.action.contains('SUPPRESSION')
              ? rouge
              : j.action.contains('CREATION')
                  ? accent
                  : orange;
          final icone = j.action.contains('SUPPRESSION')
              ? Icons.delete_outline
              : j.action.contains('CREATION')
                  ? Icons.add_circle_outline
                  : j.action.contains('PDF')
                      ? Icons.picture_as_pdf_outlined
                      : j.action.contains('UPLOAD')
                          ? Icons.upload_file
                          : Icons.edit_outlined;
          return Apparition(
            index: i,
            child: Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 8),
                leading: Container(
                  width: 46, height: 46,
                  decoration: BoxDecoration(
                    color: col.withOpacity(0.13),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: col.withOpacity(0.35)),
                  ),
                  child: Icon(icone, color: col),
                ),
                title: Text(j.action,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(
                    '${j.detail}\n${j.date} • ${j.code} • ${j.role}',
                    style: const TextStyle(color: gris, height: 1.35)),
                isThreeLine: true,
              ),
            ),
          );
        },
      )),
    ]);
  }
}
