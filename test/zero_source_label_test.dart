import 'package:flutter_test/flutter_test.dart';
import 'package:wms_windows_listener/core/services/box_label_layout.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final merge in [false, true]) {
    test(
      'Empty source leaves only the first slot white (merge=$merge)',
      () async {
        final source = {
          'box': 'A',
          'assy': '123',
          'quantity': '0',
          'payload': 'A',
          'assy_name': 'Part',
          'ref_pno': 'REF',
        };
        final destination = {
          ...source,
          'box': 'B',
          'payload': 'B',
          'quantity': '5',
        };
        final layout = BoxLabelLayout.fromData([
          source,
          destination,
        ], isMerge: merge);
        final sheet = await layout.renderPage(296, 420, 0, sticker: false);
        final bytes = (await sheet.toByteData())!.buffer.asUint8List();
        sheet.dispose();
        final half = bytes.length ~/ 2;
        expect(bytes.take(half).every((b) => b == 255), isTrue);
        expect(bytes.skip(half).any((b) => b != 255), isTrue);

        for (final qty in ['0.00', '0.5']) {
          final job = BoxLabelLayout.fromData([
            {...source, 'quantity': qty},
            destination,
          ], isMerge: merge);
          for (final page in [0, 1]) {
            final image = await job.renderPage(296, 210, page, sticker: true);
            final pixels = (await image.toByteData())!.buffer.asUint8List();
            image.dispose();
            expect(pixels.every((b) => b == 255), page == 0 && qty == '0.00');
          }
        }
      },
    );
  }
}
