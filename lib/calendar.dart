import 'package:url_launcher/url_launcher.dart';

String _2(int n) => n.toString().padLeft(2, '0');

String _utc(DateTime d) {
  final u = d.toUtc();
  return '${u.year}${_2(u.month)}${_2(u.day)}T${_2(u.hour)}${_2(u.minute)}${_2(u.second)}Z';
}

/// Ouvre Google Agenda avec l'évènement prérempli.
Future<void> addToCalendar(String title, DateTime start, {int minutes = 60}) async {
  final uri = Uri.https('calendar.google.com', '/calendar/render', {
    'action': 'TEMPLATE',
    'text': title,
    'dates': '${_utc(start)}/${_utc(start.add(Duration(minutes: minutes)))}',
  });
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
}
