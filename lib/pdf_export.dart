import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'store.dart';

// Les polices PDF standard ne connaissent pas certains signes typographiques.
String _s(String t) => t
    .replaceAll('’', "'")
    .replaceAll('‘', "'")
    .replaceAll('“', '"')
    .replaceAll('”', '"')
    .replaceAll('«', '"')
    .replaceAll('»', '"')
    .replaceAll('–', '-')
    .replaceAll('—', '-')
    .replaceAll('•', '-')
    .replaceAll('·', '-')
    .replaceAll('…', '...')
    .replaceAll('\u00a0', ' ')
    .replaceAll('\u202f', ' ');

const _rose = PdfColor.fromInt(0xFF2F63B8);
const _deep = PdfColor.fromInt(0xFF1E3F8A);
const _pale = PdfColor.fromInt(0xFFE4EAF7);
const _grey = PdfColor.fromInt(0xFF6A6558);
const _gold = PdfColor.fromInt(0xFFC8962E);

pw.Widget _title(String t) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 16, bottom: 6),
      child: pw.Text(_s(t), style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: _deep)),
    );

pw.Widget _bar(double v, {double width = 260}) => pw.Container(
      width: width,
      height: 7,
      decoration: const pw.BoxDecoration(color: _pale),
      child: pw.Align(
        alignment: pw.Alignment.centerLeft,
        child: pw.Container(width: width * v.clamp(0.0, 1.0), height: 7, color: _rose),
      ),
    );

/// Ouvre l'aperçu d'impression du rapport d'avancement (enregistrer en PDF possible).
Future<void> exportReport() async {
  final bytes = await progressPdfBytes();
  await Printing.layoutPdf(name: 'Rapport_avancement_PFE.pdf', onLayout: (format) async => bytes);
}

/// Génère le rapport d'avancement du projet courant (octets PDF).
Future<Uint8List> progressPdfBytes() async {
  final doc = pw.Document();
  final now = DateTime.now();

  pw.Widget taskLine(Task t) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.SizedBox(width: 12, child: pw.Text('-')),
          pw.Expanded(child: pw.Text(_s('${t.title}  (${stages[t.stage]}, priorité ${priorities[t.priority].toLowerCase()}${t.assignee.isEmpty ? '' : ', ${t.assignee}'})'))),
        ]),
      );

  final sessions = [...store.sessions]..sort((a, b) => b.date.compareTo(a.date));
  final refs = [...store.refs]..sort((a, b) => (a.authors.isEmpty ? a.title : a.authors).toLowerCase().compareTo((b.authors.isEmpty ? b.title : b.authors).toLowerCase()));

  final p = store.profile;
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      footer: (ctx) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text('MonPFM - page ${ctx.pageNumber}/${ctx.pagesCount}', style: const pw.TextStyle(fontSize: 9, color: _grey)),
      ),
      build: (ctx) => [
        pw.Container(
          padding: const pw.EdgeInsets.all(18),
          decoration: const pw.BoxDecoration(color: _deep),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('RAPPORT D\'AVANCEMENT', style: const pw.TextStyle(fontSize: 9, color: PdfColors.white)),
            pw.SizedBox(height: 6),
            pw.Text(_s(store.title), style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
            if (p != null) ...[
              pw.SizedBox(height: 6),
              pw.Text(_s([p.school, p.filiere, p.studyYear].where((e) => e.isNotEmpty).join('  -  ')),
                  style: const pw.TextStyle(fontSize: 10, color: PdfColors.white)),
              pw.Text(_s('Etudiant(s) : ${store.members.isEmpty ? p.fullName : store.members.map((m) => m.name).join(', ')}'),
                  style: const pw.TextStyle(fontSize: 10, color: PdfColors.white)),
            ],
            pw.SizedBox(height: 6),
            pw.Text(
              _s('Genere le ${fmtDate(now)}${store.supervisor.isEmpty ? '' : '  -  Encadrant : ${store.supervisor}'}${store.defense == null ? '' : '  -  Soutenance : ${fmtDateTime(store.defense!)}'}'),
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.white),
            ),
          ]),
        ),
        _title('Avancement global'),
        pw.Row(children: [
          _bar(store.progress, width: 300),
          pw.SizedBox(width: 10),
          pw.Text('${(store.progress * 100).round()} %', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        ]),
        pw.SizedBox(height: 4),
        pw.Text(_s('${store.validated} tache(s) validee(s) sur ${store.tasks.length}  -  ${store.sessions.length} seance(s) d\'encadrement'),
            style: const pw.TextStyle(fontSize: 10, color: _grey)),
        _title('Progression par etape'),
        for (var s = 0; s < stages.length; s++)
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 3),
            child: pw.Row(children: [
              pw.SizedBox(width: 110, child: pw.Text(_s(stages[s]))),
              _bar(store.stageProgress(s), width: 230),
              pw.SizedBox(width: 8),
              pw.Text('${(store.stageProgress(s) * 100).round()} %'),
            ]),
          ),
        for (var st = 2; st >= 0; st--) ...[
          _title('${statuses[st]} (${store.tasks.where((t) => t.status == st).length})'),
          if (store.tasks.where((t) => t.status == st).isEmpty)
            pw.Text('Aucune', style: const pw.TextStyle(color: _grey))
          else
            for (final t in store.tasks.where((t) => t.status == st)) taskLine(t),
        ],
        _title('Journal d\'encadrement'),
        if (sessions.isEmpty)
          pw.Text('Aucune seance enregistree.', style: const pw.TextStyle(color: _grey))
        else
          for (final se in sessions)
            pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 8),
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(border: pw.Border.all(color: _pale), borderRadius: pw.BorderRadius.circular(4)),
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                pw.Text(_s('Seance du ${fmtDate(se.date)}'), style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                if (se.remarks.isNotEmpty) pw.Padding(padding: const pw.EdgeInsets.only(top: 3), child: pw.Text(_s(se.remarks))),
                for (final td in se.todos)
                  pw.Text(_s('${td.done ? '[x]' : '[ ]'} ${td.text}'), style: const pw.TextStyle(fontSize: 10)),
              ]),
            ),
        _title('Bibliographie (APA)'),
        if (refs.isEmpty)
          pw.Text('Aucune reference.', style: const pw.TextStyle(color: _grey))
        else
          for (final r in refs) pw.Padding(padding: const pw.EdgeInsets.only(bottom: 5), child: pw.Text(_s(r.citation))),
      ],
    ),
  );

  return doc.save();
}

/// Fiche d'appréciation rédigée par l'encadrant (octets PDF).
Future<Uint8List> appreciationPdfBytes({
  required String projectTitle,
  required String students,
  required String school,
  required String filiere,
  required String year,
  required String supervisor,
  required double progress,
  required String period,
  required List<(String, int)> criteria, // (critère, note sur 5)
  required String strengths,
  required String improvements,
  required String comment,
  required String grade,
}) async {
  final doc = pw.Document();
  const levels = ['Insuffisant', 'Passable', 'Assez bien', 'Bien', 'Tres bien'];
  pw.Widget row(String k, String v) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.SizedBox(width: 120, child: pw.Text(_s(k), style: const pw.TextStyle(color: _grey))),
          pw.Expanded(child: pw.Text(_s(v), style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
        ]),
      );
  pw.Widget block(String t, String body) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        _title(t),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(border: pw.Border.all(color: _pale)),
          child: pw.Text(_s(body.trim().isEmpty ? '-' : body.trim())),
        ),
      ]);
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(40),
    footer: (ctx) => pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Text("MonPFM - fiche d'appreciation - ${fmtDate(DateTime.now())}", style: const pw.TextStyle(fontSize: 9, color: _grey)),
    ),
    build: (ctx) => [
      pw.Container(
        padding: const pw.EdgeInsets.all(18),
        decoration: const pw.BoxDecoration(color: _deep, border: pw.Border(left: pw.BorderSide(color: _gold, width: 5))),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text("FICHE D'APPRECIATION DE L'ENCADRANT", style: const pw.TextStyle(fontSize: 9, color: PdfColors.white)),
          pw.SizedBox(height: 6),
          pw.Text(_s(projectTitle), style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
        ]),
      ),
      pw.SizedBox(height: 12),
      row('Etudiant(s)', students),
      row('Etablissement', school),
      row('Filiere / annee', [filiere, year].where((e) => e.isNotEmpty).join(' - ')),
      row('Encadrant', supervisor),
      row('Periode evaluee', period),
      row('Avancement mesure', '${(progress * 100).round()} %'),
      _title('Evaluation par critere'),
      pw.Table(
        border: pw.TableBorder.all(color: _pale),
        columnWidths: {0: const pw.FlexColumnWidth(3), 1: const pw.FlexColumnWidth(1), 2: const pw.FlexColumnWidth(2)},
        children: [
          pw.TableRow(decoration: const pw.BoxDecoration(color: _pale), children: [
            for (final h in ['Critere', 'Note', 'Appreciation'])
              pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(_s(h), style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
          ]),
          for (final c in criteria)
            pw.TableRow(children: [
              pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(_s(c.$1))),
              pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('${c.$2} / 5')),
              pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(levels[(c.$2 - 1).clamp(0, 4)])),
            ]),
        ],
      ),
      block('Points forts', strengths),
      block("Axes d'amelioration", improvements),
      block('Appreciation generale', comment),
      if (grade.trim().isNotEmpty) ...[
        _title('Note proposee'),
        pw.Text(_s(grade), style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: _deep)),
      ],
      pw.SizedBox(height: 30),
      pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
          pw.Text(_s('Fait le ${fmtDate(DateTime.now())}')),
          pw.SizedBox(height: 4),
          pw.Text(_s(supervisor), style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        ]),
      ),
    ],
  ));
  return doc.save();
}
