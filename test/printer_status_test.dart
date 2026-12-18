import 'dart:typed_data';
import 'dart:io';
import 'package:pdf/pdf.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printing/printing.dart';
import 'package:wms_windows_listener/core/constants/wms_theme.dart';
import 'package:wms_windows_listener/core/cubit/modules/listener/printer_status_cubit.dart';
import 'package:wms_windows_listener/core/models/modules/listener/printer_connection_status.dart';
import 'package:wms_windows_listener/core/services/label_print_service.dart';
import 'package:wms_windows_listener/core/services/windows_printer_connection_service.dart';
import 'package:wms_windows_listener/presentation/pages/listener/widgets/printer_status_badge.dart';

class FakeConnectionService extends WindowsPrinterConnectionService {
  PrinterConnectionStatus status = const PrinterConnectionStatus(
    PrinterAvailability.ready,
    'confirmed',
  );
  @override
  Future<PrinterConnectionStatus> check(
    String printerName, {
    bool probeNetwork = false,
  }) async => status;
}

class FakePrinterService extends LabelPrintService {
  FakePrinterService({WindowsPrinterConnectionService? probe})
    : super(
        connectionService: probe ?? FakeConnectionService(),
        configFile: _testConfig(),
      );
  static File _testConfig() {
    final dir = Directory.systemTemp.createTempSync('listener-print-');
    addTearDown(() => dir.delete(recursive: true));
    return File('${dir.path}/printer.json');
  }

  Completer<bool>? spoolResponse;
  Uint8List? submittedBytes;
  LabelPrinterSettings settings = const LabelPrinterSettings();
  List<Printer> devices = [];
  bool fail = false;
  bool acceptSubmission = true;
  @override
  Future<bool> submitLabel(
    Printer printer,
    Uint8List bytes,
    PdfPageFormat format,
  ) async {
    submittedBytes = bytes;
    return await (spoolResponse?.future ?? Future.value(acceptSubmission));
  }

  int checks = 0;
  @override
  Future<LabelPrinterSettings> load() async => settings;
  @override
  Future<List<Printer>> printers() async {
    checks++;
    if (fail) throw StateError('spooler unavailable');
    return devices;
  }
}

class PendingStatusService extends LabelPrintService {
  final pending = Completer<PrinterConnectionStatus>();
  int checks = 0;
  @override
  Future<PrinterConnectionStatus> printerStatus() {
    checks++;
    return pending.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'shows the submitted bytes while spooling and archives accepted jobs only',
    () async {
      final service = FakePrinterService()
        ..settings = const LabelPrinterSettings(url: 'label')
        ..devices = [const Printer(url: 'label', isAvailable: true)]
        ..spoolResponse = Completer<bool>();
      final shown = Completer<void>();
      service.currentPrint.addListener(() {
        if (!shown.isCompleted) shown.complete();
      });
      final pending = service.printLabel('BOX1', 'qr');
      await shown.future;
      expect(service.currentPrint.value!.bytes, same(service.submittedBytes));
      expect(await service.history.load(), isEmpty);
      service.spoolResponse!.complete(true);
      expect((await pending).status, 200);
      final entry = (await service.history.load()).single;
      expect(await entry.file.readAsBytes(), service.submittedBytes);
      service.spoolResponse = null;
      service.acceptSubmission = false;
      expect((await service.printLabel('BOX2', 'qr')).status, 500);
      expect(
        (await service.history.load()).single.snapshot.title,
        contains('BOX1'),
      );
    },
  );
  test(
    'split label fields require a ready printer and matching saved paper',
    () async {
      final probe = FakeConnectionService();
      final service = FakePrinterService(probe: probe)
        ..settings = const LabelPrinterSettings(url: 'label', splitPaper: 'A4')
        ..devices = [const Printer(url: 'label', isAvailable: true)];
      final fields = [
        for (final box in ['BOX1', 'BOX2'])
          {
            'box': box,
            'assy': 'ASSY',
            'quantity': '1',
            'payload': '$box,ASSY,1',
            'assy_name': 'Harness',
            'ref_pno': 'REF',
          },
      ];
      expect((await service.splitPrinterStatus()).paper, 'A4');
      expect((await service.printBoxLabels(fields, 'A5')).status, 409);
      expect((await service.printBoxLabels(fields, 'A4')).status, 200);
      expect(
        (await service.printBoxLabels(fields, 'A4', isMerge: true)).status,
        200,
      );
      expect(
        (await service.history.load()).first.snapshot.title,
        'Merge Box · BOX1 → BOX2',
      );
      probe.status = WindowsPrinterConnectionService.fromObservation({
        'state': 'unknown',
      });
      expect(probe.status.ready, isFalse);
      expect((await service.splitPrinterStatus()).paper, 'A4');
      expect((await service.printBoxLabels(fields, 'A4')).status, 200);
      for (final state in ['placeholder', 'offline']) {
        probe.status = WindowsPrinterConnectionService.fromObservation({
          'state': state,
        });
        expect((await service.splitPrinterStatus()).status, 503);
        expect((await service.printBoxLabels(fields, 'A4')).status, 503);
      }
      probe.status = const PrinterConnectionStatus(
        PrinterAvailability.unknown,
        'unknown',
      );
      expect((await service.splitPrinterStatus()).status, 503);
      expect((await service.printBoxLabels(fields, 'A4')).status, 503);
    },
  );
  test(
    'successful submission survives unknown status but clears on disconnect or failed print',
    () async {
      final probe = FakeConnectionService()
        ..status = const PrinterConnectionStatus(
          PrinterAvailability.unknown,
          'unconfirmed',
        );
      final service = FakePrinterService(probe: probe)
        ..settings = const LabelPrinterSettings(url: 'label')
        ..devices = [const Printer(url: 'label', isAvailable: true)];
      expect((await service.printLabel('TEST', 'qr')).status, 200);
      expect(
        (await service.printerStatus()).availability,
        PrinterAvailability.submitted,
      );
      probe.status = const PrinterConnectionStatus(
        PrinterAvailability.offline,
        'off',
      );
      expect(
        (await service.printerStatus()).availability,
        PrinterAvailability.offline,
      );
      probe.status = const PrinterConnectionStatus(
        PrinterAvailability.unknown,
        'unconfirmed',
      );
      expect(
        (await service.printerStatus()).availability,
        PrinterAvailability.unknown,
      );
      await service.printLabel('TEST', 'qr');
      service.acceptSubmission = false;
      expect((await service.printLabel('TEST', 'qr')).status, 500);
      expect(
        (await service.printerStatus()).availability,
        PrinterAvailability.unknown,
      );
      service.acceptSubmission = true;
      await service.printLabel('TEST', 'qr');
      service.settings = const LabelPrinterSettings(url: 'other');
      service.devices = [const Printer(url: 'other', isAvailable: true)];
      expect(
        (await service.printerStatus()).availability,
        PrinterAvailability.unknown,
      );
    },
  );

  test('normal queue does not override unknown physical status', () async {
    final probe = FakeConnectionService()
      ..status = const PrinterConnectionStatus(
        PrinterAvailability.unknown,
        'unconfirmed',
      );
    final service = FakePrinterService(probe: probe)
      ..settings = const LabelPrinterSettings(url: 'label')
      ..devices = [const Printer(url: 'label', isAvailable: true)];
    expect((await service.printerStatus()).ready, isFalse);
    probe.status = const PrinterConnectionStatus(
      PrinterAvailability.offline,
      'unplugged',
    );
    expect(
      (await service.printerStatus()).availability,
      PrinterAvailability.offline,
    );
  });

  test('USB placeholder and unsupported observations never become ready', () {
    for (final value in ['placeholder', 'unknown', 'offline', null]) {
      expect(
        WindowsPrinterConnectionService.fromObservation({'state': value}).ready,
        isFalse,
      );
    }
    expect(
      WindowsPrinterConnectionService.fromObservation({
        'state': 'connected',
      }).ready,
      isTrue,
    );
  });
  test(
    'selected printer status uses availability, not merely installed presence',
    () async {
      final service = FakePrinterService();
      expect(
        (await service.printerStatus()).availability,
        PrinterAvailability.notConfigured,
      );
      expect(service.checks, 0);
      service.settings = const LabelPrinterSettings(url: 'label');
      service.devices = [const Printer(url: 'another', isAvailable: true)];
      expect(
        (await service.printerStatus()).availability,
        PrinterAvailability.offline,
      );
      service.devices = [const Printer(url: 'label', isAvailable: false)];
      expect((await service.printerStatus()).ready, isFalse);
      service.devices = [const Printer(url: 'label', isAvailable: true)];
      expect((await service.printerStatus()).ready, isTrue);
      service.fail = true;
      expect(
        (await service.printerStatus()).availability,
        PrinterAvailability.unknown,
      );
    },
  );

  testWidgets('header badge refreshes from online to offline', (tester) async {
    final service = FakePrinterService()
      ..settings = const LabelPrinterSettings(url: 'label')
      ..devices = [const Printer(url: 'label', isAvailable: true)];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PrinterStatusBadge(service: service)),
      ),
    );
    await tester.pump();
    expect(find.text('PRINTER SIAP'), findsOneWidget);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.print_outlined)).color,
      WmsColors.success,
    );
    service.devices = [const Printer(url: 'label', isAvailable: false)];
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.text('PRINTER OFFLINE'), findsOneWidget);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.print_outlined)).color,
      WmsColors.textLight,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'status queries do not overlap and ignore completion after close',
    (tester) async {
      final service = PendingStatusService();
      final cubit = PrinterStatusCubit(service: service)..start();
      await tester.pump(const Duration(seconds: 20));
      expect(service.checks, 1);
      await cubit.close();
      service.pending.complete(
        const PrinterConnectionStatus(PrinterAvailability.ready, 'online'),
      );
      await tester.pump();
      expect(cubit.state.availability, PrinterAvailability.checking);
    },
  );
}
