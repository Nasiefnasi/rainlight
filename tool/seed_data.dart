import 'dart:convert';
import 'dart:io';
import 'package:rainlight_application/data/seed.dart';

void main() {
  stdout.writeln(
    jsonEncode({
      'members': [
        for (final m in demoTeam) {'uid': m.uid, ...m.json},
      ],
      'records': [
        for (final e in demoRecords()) {'id': e.id, ...e.json},
      ],
    }),
  );
}
