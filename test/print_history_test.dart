import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:wms_windows_listener/core/services/print_history_store.dart';

void main() {
  test(
    'restart restores the latest 30 saved designs in reverse print order',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'listener-history-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final store = PrintHistoryStore(directory);
      for (var i = 0; i < 32; i++) {
        await store.save(
          PrintSnapshot(
            'Box $i',
            'A5',
            'Printer',
            DateTime.utc(2026, 1, 1, 0, i),
          ),
          Uint8List.fromList([i]),
        );
      }
      final restored = await PrintHistoryStore(directory).load();
      expect(restored.length, 30);
      expect(restored.first.snapshot.title, 'Box 31');
      expect(restored.last.snapshot.title, 'Box 2');
      expect(await restored.first.file.readAsBytes(), [31]);
      expect(await directory.list().length, 30);
    },
  );
}
