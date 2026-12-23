import 'dart:convert';
import 'dart:typed_data';
import 'package:share_plus/share_plus.dart';

/// Builds a CSV file (opens correctly in Excel, Arabic included) and shares it.
/// On the web it is downloaded; on a phone the share sheet opens (save to Files, WhatsApp, e-mail…).
Future<void> exportCsv(String fileName, List<String> header, List<List<Object?>> rows) async {
  String cell(Object? v) {
    final s = '${v ?? ''}';
    return s.contains(RegExp(r'[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
  }

  final csv = StringBuffer('﻿') // BOM so Excel reads Arabic as UTF-8
    ..writeln(header.map(cell).join(','));
  for (final r in rows) {
    csv.writeln(r.map(cell).join(','));
  }
  final bytes = Uint8List.fromList(utf8.encode(csv.toString()));
  await SharePlus.instance.share(ShareParams(
    files: [XFile.fromData(bytes, mimeType: 'text/csv', name: fileName)],
    fileNameOverrides: [fileName],
    subject: fileName,
    downloadFallbackEnabled: true,
  ));
}
