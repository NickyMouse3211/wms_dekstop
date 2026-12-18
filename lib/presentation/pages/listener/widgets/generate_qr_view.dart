import 'package:flutter/material.dart';
import '../../preview/qr_preview_view.dart';

/// Draft owned by the Listener page so navigation does not discard input.
class GenerateQrDraft {
  TextEditingValue input = TextEditingValue.empty;
  String separator = ',';
  bool separateWindow = true;
}

class GenerateQrView extends StatefulWidget {
  const GenerateQrView({
    super.key,
    required this.showWindow,
    required this.closeWindow,
    this.draft,
  });
  final GenerateQrDraft? draft;
  final Future<void> Function(List<String>) showWindow;
  final Future<void> Function() closeWindow;

  @override
  State<GenerateQrView> createState() => _GenerateQrViewState();
}

class _GenerateQrViewState extends State<GenerateQrView> {
  late final GenerateQrDraft draft;
  late final TextEditingController input;
  late String separator;
  late bool separateWindow;
  bool opening = false;
  bool windowOpen = false;
  bool emptyInput = false;

  @override
  void initState() {
    super.initState();
    draft = widget.draft ?? GenerateQrDraft();
    input = TextEditingController.fromValue(draft.input);
    separator = draft.separator;
    separateWindow = draft.separateWindow;
    input.addListener(saveInput);
  }

  void saveInput() => draft.input = input.value;

  Future<void> generate() async {
    final entries = input.text
        .replaceAll('\r\n', '\n')
        .split(separator)
        .map((entry) => entry.trim())
        .where((entry) => entry.isNotEmpty)
        .toList();
    setState(() => emptyInput = entries.isEmpty);
    if (entries.isEmpty) return;
    setState(() => opening = true);
    try {
      if (separateWindow) {
        windowOpen = true;
        await widget.showWindow(entries);
      } else {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (context) => QrPreviewView(
              values: entries,
              onClose: () => Navigator.pop(context),
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuka pratinjau QR: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  void clearResults() {
    if (emptyInput) setState(() => emptyInput = false);
    if (windowOpen) {
      windowOpen = false;
      widget.closeWindow();
    }
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(28),
    children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: form(),
        ),
      ),
    ],
  );

  Widget form() => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<String>(
            initialValue: separator,
            decoration: const InputDecoration(labelText: 'Pemisah'),
            items: const [
              DropdownMenuItem(value: ',', child: Text('Koma (,)')),
              DropdownMenuItem(value: ';', child: Text('Titik koma (;)')),
              DropdownMenuItem(value: '\n', child: Text('Baris baru')),
              DropdownMenuItem(value: '|', child: Text('Garis tegak (|)')),
            ],
            onChanged: (value) {
              if (value == null) return;
              clearResults();
              setState(() => separator = draft.separator = value);
            },
          ),
          const SizedBox(height: 16),
          TextField(
            controller: input,
            minLines: 4,
            maxLines: 8,
            onChanged: (_) => clearResults(),
            decoration: InputDecoration(
              labelText: 'Teks untuk QR',
              alignLabelWithHint: true,
              errorText: emptyInput ? 'Masukkan setidaknya satu teks.' : null,
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: opening
                  ? null
                  : () {
                      input.clear();
                      clearResults();
                    },
              icon: const Icon(Icons.clear),
              label: const Text('Hapus teks'),
            ),
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Buka di jendela baru'),
            value: separateWindow,
            onChanged: (value) {
              clearResults();
              setState(() => separateWindow = draft.separateWindow = value);
            },
          ),
          FilledButton.icon(
            onPressed: opening ? null : generate,
            icon: const Icon(Icons.qr_code),
            label: const Text('Buat QR'),
          ),
        ],
      ),
    ),
  );
}
