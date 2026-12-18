import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';
import '../../../../core/services/print_history_store.dart';
import '../../../../core/services/label_print_service.dart';
import '../../../components/section_card.dart';

class PrintLabelView extends StatefulWidget {
  const PrintLabelView({super.key});
  @override
  State<PrintLabelView> createState() => _PrintLabelViewState();
}

class _PrintLabelViewState extends State<PrintLabelView> {
  final _text = TextEditingController();
  String _type = 'qr';
  bool _busy = false;
  String? _message;

  final _service = LabelPrintService.instance;
  late Future<List<SavedPrint>> _history;

  @override
  void initState() {
    super.initState();
    _history = _service.history.load();
    _service.historyRevision.addListener(_refreshHistory);
  }

  void _refreshHistory() {
    final history = _service.history.load();
    setState(() {
      _history = history;
    });
  }

  Future<void> _openSaved(SavedPrint item) async {
    try {
      final bytes = await item.file.readAsBytes();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  ListTile(
                    title: Text(item.snapshot.title),
                    subtitle: Text(
                      '${item.snapshot.timestamp} · ${item.snapshot.description}',
                    ),
                    trailing: IconButton(
                      tooltip: 'Tutup pratinjau',
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  Expanded(
                    child: PdfViewer.data(bytes, sourceName: item.file.path),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pratinjau tersimpan gagal dibuka.')),
        );
      }
    }
  }

  Future<void> _print() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final result = await LabelPrintService.instance.printLabel(
      _text.text,
      _type,
    );
    if (mounted) {
      setState(() {
        _busy = false;
        _message = result.message;
      });
    }
  }

  @override
  void dispose() {
    _service.historyRevision.removeListener(_refreshHistory);
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ValueListenableBuilder(
        valueListenable: _service.currentPrint,
        builder: (context, active, _) {
          if (active == null) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: SectionCard(
              title: 'Pratinjau cetak',
              icon: Icons.preview_outlined,
              subtitle: '${active.job.title} · ${active.job.description}',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    active.status,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: (MediaQuery.sizeOf(context).height * .48).clamp(
                      240.0,
                      600.0,
                    ),
                    child: PdfViewer.data(
                      active.bytes,
                      sourceName:
                          'print-${active.job.time.microsecondsSinceEpoch}',
                      key: ObjectKey(active.job),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      SectionCard(
        title: 'Print label',
        icon: Icons.print_outlined,
        subtitle:
            'Cetak teks beserta QR atau barcode. Pilih printer dan ukuran label di Pengaturan.',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _text,
              enabled: !_busy,
              maxLength: 200,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Teks label',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'qr',
                  label: Text('QR'),
                  icon: Icon(Icons.qr_code),
                ),
                ButtonSegment(
                  value: 'barcode',
                  label: Text('Barcode'),
                  icon: Icon(Icons.view_week_outlined),
                ),
              ],
              selected: {_type},
              onSelectionChanged: _busy
                  ? null
                  : (value) => setState(() => _type = value.single),
            ),
            const SizedBox(height: 10),
            if (_type == 'barcode')
              const Text('Code 128: maksimal 40 karakter ASCII, satu baris.'),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _busy ? null : _print,
              icon: const Icon(Icons.print_outlined),
              label: Text(_busy ? 'Mengirim...' : 'Print label'),
            ),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(_message!),
              ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      SectionCard(
        title: 'Riwayat cetak',
        icon: Icons.history,
        subtitle: '30 pekerjaan terakhir yang diterima antrean Windows.',
        child: FutureBuilder<List<SavedPrint>>(
          future: _history,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return TextButton(
                onPressed: _refreshHistory,
                child: const Text('Gagal memuat riwayat. Coba lagi'),
              );
            }
            if (!snapshot.hasData) return const LinearProgressIndicator();
            final entries = snapshot.data!;
            if (entries.isEmpty) return const Text('Belum ada riwayat cetak.');
            return Column(
              children: [
                for (final entry in entries)
                  ListTile(
                    title: Text(
                      entry.snapshot.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${entry.snapshot.timestamp} · ${entry.snapshot.description}',
                    ),
                    trailing: const Icon(Icons.visibility_outlined),
                    onTap: () => _openSaved(entry),
                  ),
              ],
            );
          },
        ),
      ),
    ],
  );
}
