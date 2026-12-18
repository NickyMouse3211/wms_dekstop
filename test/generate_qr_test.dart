import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:wms_windows_listener/presentation/pages/listener/widgets/generate_qr_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wms_windows_listener/core/constants/listener_constants.dart';
import 'package:wms_windows_listener/core/cubit/modules/listener/listener_cubit.dart';
import 'package:wms_windows_listener/presentation/pages/listener/listener_page.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:wms_windows_listener/presentation/pages/preview/qr_preview_view.dart';

import 'navigation_test.dart' show PreviewRepository, RecordingPreviewWindows;

void main() {
  testWidgets('opens a separate QR preview by default', (tester) async {
    List<String>? values;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GenerateQrView(
            showWindow: (batch) async {
              values = batch;
            },
            closeWindow: () async {},
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'A,B,A');
    await tester.tap(find.text('Buat QR'));
    await tester.pumpAndSettle();
    expect(values, ['A', 'B', 'A']);
    expect(find.byType(QrImageView), findsNothing);
  });

  testWidgets('Box keeps one QR per card and regroups when resized', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    tester.view.physicalSize = const Size(720, 900);
    await tester.pumpWidget(
      MaterialApp(
        home: QrPreviewView(
          values: const ['A', 'B', 'A', 'C', 'D'],
          onClose: () {},
        ),
      ),
    );
    Finder codesInCard(int i) => find.descendant(
      of: find.byType(Card).at(i),
      matching: find.byType(QrImageView),
    );
    void checkCards(int columns) {
      expect(find.byType(Card), findsNWidgets(5));
      for (var i = 0; i < 5; i++) {
        expect(codesInCard(i), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(Card).at(i),
            matching: find.byType(SelectableText),
          ),
          findsOneWidget,
        );
      }
      final first = tester.getTopLeft(codesInCard(0));
      final lastInRow = tester.getTopLeft(codesInCard(columns - 1));
      final nextRow = tester.getTopLeft(codesInCard(columns));
      expect(lastInRow.dy, first.dy);
      expect(lastInRow.dx, greaterThan(first.dx));
      expect(nextRow.dx, first.dx);
      expect(nextRow.dy, greaterThan(first.dy));
    }

    checkCards(4);
    tester.view.physicalSize = const Size(420, 900);
    await tester.pumpAndSettle();
    checkCards(2);
    expect(
      tester
          .widgetList<QrImageView>(find.byType(QrImageView))
          .map((qr) => qr.semanticsLabel),
      [
        'Kode QR untuk A',
        'Kode QR untuk B',
        'Kode QR untuk A',
        'Kode QR untuk C',
        'Kode QR untuk D',
      ],
    );
  });

  for (final width in [720.0, 1280.0]) {
    testWidgets('Text to QR navigation and batch at width $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 1600);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final cubit = ListenerCubit(PreviewRepository());
      addTearDown(cubit.close);
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider.value(
            value: cubit,
            child: ListenerPage(previewWindows: RecordingPreviewWindows()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final menu = find.text('Text to QR');
      if (!ListenerConstants.generateQrEnabled) {
        expect(menu, findsNothing);
        return;
      }
      await tester.tap(menu);
      await tester.pumpAndSettle();
      expect(find.text('Koma (,)'), findsOneWidget);
      final field = find.byType(TextField);
      final generate = find.text('Buat QR');
      await tester.enterText(field, ' , , ');
      await tester.tap(generate);
      await tester.pumpAndSettle();
      expect(find.text('Masukkan setidaknya satu teks.'), findsOneWidget);
      await tester.tap(find.text('Buka di jendela baru'));
      await tester.pumpAndSettle();
      await tester.enterText(field, ' A,,B,A ');
      await tester.tap(generate);
      await tester.pumpAndSettle();
      expect(
        tester
            .widgetList<QrImageView>(find.byType(QrImageView))
            .map((qr) => qr.semanticsLabel),
        ['Kode QR untuk A', 'Kode QR untuk B', 'Kode QR untuk A'],
      );
      await tester.tap(find.text('List'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 3'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(find.text('2 / 3'), findsOneWidget);
      await tester.tap(find.byTooltip('QR berikutnya'));
      await tester.pump();
      expect(find.text('3 / 3'), findsOneWidget);
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(find.byType(QrImageView)),
          scrollDelta: const Offset(0, -120),
        ),
      );
      await tester.pump();
      expect(find.text('2 / 3'), findsOneWidget);
      await tester.tap(find.byTooltip('QR 1'));
      await tester.pump();
      expect(find.text('1 / 3'), findsOneWidget);
      await tester.tap(find.byTooltip('Tutup pratinjau'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Koma (,)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Baris baru').last);
      await tester.pumpAndSettle();
      expect(find.byType(QrImageView), findsNothing);
      await tester.enterText(field, 'A,B\r\nC');
      await tester.tap(find.text('Hapus teks'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      expect(find.text('Baris baru'), findsOneWidget);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse,
      );
      await tester.tap(find.text('Dashboard').last);
      await tester.pumpAndSettle();
      await tester.tap(menu.last);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      expect(find.text('Baris baru'), findsOneWidget);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse,
      );
      await tester.enterText(field, 'A,B\r\nC');
      final draftText = tester.widget<TextField>(field).controller!.text;
      await tester.tap(find.text('Dashboard').last);
      await tester.pumpAndSettle();
      await tester.tap(menu.last);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, draftText);
      expect(find.text('Baris baru'), findsOneWidget);
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isFalse,
      );
      await tester.tap(generate);
      await tester.pumpAndSettle();
      expect(find.text('A,B'), findsOneWidget);
      expect(find.text('C'), findsOneWidget);
    });
  }
}
