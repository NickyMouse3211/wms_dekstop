import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

class PrintSnapshot {
  const PrintSnapshot(this.title, this.paper, this.printer, this.time);
  final String title;
  final String paper;
  final String printer;
  final DateTime time;

  String get description => '$paper · $printer';
  String get timestamp => time.toLocal().toString().split('.').first;
}

class SavedPrint {
  const SavedPrint(this.snapshot, this.file);
  final PrintSnapshot snapshot;
  final File file;
}

/// A job becomes visible only after both its metadata and print bytes are saved.
class PrintHistoryStore {
  PrintHistoryStore(this.directory);
  final Directory directory;
  static const limit = 30;

  Future<List<Directory>> _entries() async {
    if (!await directory.exists()) return [];
    final entries = await directory
        .list(followLinks: false)
        .where(
          (entry) =>
              entry is Directory &&
              entry.uri.pathSegments
                  .where((s) => s.isNotEmpty)
                  .last
                  .startsWith('job-'),
        )
        .cast<Directory>()
        .toList();
    entries.sort((a, b) => b.path.compareTo(a.path));
    return entries;
  }

  Future<List<SavedPrint>> load() async {
    final result = <SavedPrint>[];
    for (final dir in (await _entries()).take(limit)) {
      final info = jsonDecode(
        await File('${dir.path}/job.json').readAsString(),
      );
      result.add(
        SavedPrint(
          PrintSnapshot(
            info['title'],
            info['paper'],
            info['printer'],
            DateTime.parse(info['time']),
          ),
          File('${dir.path}/design.pdf'),
        ),
      );
    }
    return result;
  }

  Future<void> save(PrintSnapshot job, Uint8List bytes) async {
    await directory.create(recursive: true);
    final stage = await directory.createTemp('.pending-');
    try {
      await File('${stage.path}/design.pdf').writeAsBytes(bytes, flush: true);
      await File('${stage.path}/job.json').writeAsString(
        jsonEncode({
          'title': job.title,
          'paper': job.paper,
          'printer': job.printer,
          'time': job.time.toUtc().toIso8601String(),
        }),
        flush: true,
      );
      final suffix = stage.uri.pathSegments.where((s) => s.isNotEmpty).last;
      await stage.rename(
        '${directory.path}/job-${job.time.microsecondsSinceEpoch}-$suffix',
      );
    } finally {
      if (await stage.exists()) await stage.delete(recursive: true);
    }
    for (final expired in (await _entries()).skip(limit)) {
      await expired.delete(recursive: true);
    }
  }
}
