import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wms_windows_listener/core/services/label_print_service.dart';
import 'package:wms_windows_listener/core/services/print_history_store.dart';
import 'package:wms_windows_listener/presentation/pages/listener/widgets/print_label_view.dart';

void main() {
  testWidgets('a saved print refreshes the history without a setState error', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: PrintLabelView())),
      ),
    );
    final builder = find.byType(FutureBuilder<List<SavedPrint>>);
    final previous = tester
        .widget<FutureBuilder<List<SavedPrint>>>(builder)
        .future;

    LabelPrintService.instance.historyRevision.value++;
    expect(tester.takeException(), isNull);
    await tester.pump();
    expect(
      tester.widget<FutureBuilder<List<SavedPrint>>>(builder).future,
      isNot(same(previous)),
    );
  });
}
