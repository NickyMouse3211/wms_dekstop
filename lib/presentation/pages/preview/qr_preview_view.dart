import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

class QrPreviewView extends StatefulWidget {
  const QrPreviewView({super.key, required this.values, required this.onClose});
  final List<String> values;
  final VoidCallback onClose;

  @override
  State<QrPreviewView> createState() => _QrPreviewViewState();
}

class _QrPreviewViewState extends State<QrPreviewView> {
  bool list = false;
  int index = 0;
  double dragDistance = 0;
  final wheelClock = Stopwatch()..start();
  int lastWheel = -250;

  void move(int target) {
    if (target >= 0 && target < widget.values.length && target != index) {
      setState(() => index = target);
    }
  }

  Widget code(String value, double size) => QrImageView(
    data: value,
    size: size,
    padding: EdgeInsets.all(size * 0.14),
    backgroundColor: Colors.white,
    semanticsLabel: 'Kode QR untuk $value',
    errorStateBuilder: (_, _) =>
        const Center(child: Text('Teks terlalu panjang untuk satu kode QR.')),
  );

  Widget boxes() => LayoutBuilder(
    builder: (context, bounds) {
      const outerPadding = 12.0;
      const cardPadding = 8.0;
      const minCellWidth = 168.0;
      final innerWidth = math.max(0.0, bounds.maxWidth - 2 * outerPadding);
      final columns = math.max(1, (innerWidth / minCellWidth).floor());
      final cellWidth = innerWidth / columns;
      final qrSize = math.min(
        176.0,
        math.max(0.0, cellWidth - 8 - 2 * cardPadding),
      );
      return ListView.builder(
        padding: const EdgeInsets.all(outerPadding),
        itemCount: (widget.values.length + columns - 1) ~/ columns,
        itemBuilder: (_, row) {
          final first = row * columns;
          final end = math.min(first + columns, widget.values.length);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (int i = first; i < end; i++)
                Expanded(
                  child: Card(
                    margin: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                    child: Padding(
                      padding: const EdgeInsets.all(cardPadding),
                      child: Column(
                        children: [
                          code(widget.values[i], qrSize),
                          const SizedBox(height: 4),
                          SelectableText(
                            widget.values[i],
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (end - first < columns) Spacer(flex: columns - (end - first)),
            ],
          );
        },
      );
    },
  );

  Widget page() {
    final count = widget.values.length;
    final start = math.min(math.max(0, index - 3), math.max(0, count - 7));
    final value = widget.values[index];
    return Column(
      children: [
        Expanded(
          child: Listener(
            onPointerSignal: (event) {
              if (event is! PointerScrollEvent || event.scrollDelta.dy == 0) {
                return;
              }
              final now = wheelClock.elapsedMilliseconds;
              if (now - lastWheel >= 220) {
                lastWheel = now;
                move(index + event.scrollDelta.dy.sign.toInt());
              }
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragStart: (_) => dragDistance = 0,
              onVerticalDragUpdate: (e) => dragDistance += e.primaryDelta ?? 0,
              onVerticalDragEnd: (_) {
                if (dragDistance.abs() >= 32) {
                  move(index - dragDistance.sign.toInt());
                }
              },
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (_, bounds) => Center(
                          child: code(
                            value,
                            math.min(bounds.maxWidth, bounds.maxHeight),
                          ),
                        ),
                      ),
                    ),
                    Tooltip(
                      message: value,
                      child: Text(
                        value,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            IconButton(
              tooltip: 'QR sebelumnya',
              onPressed: index == 0 ? null : () => move(index - 1),
              icon: const Icon(Icons.keyboard_arrow_up),
            ),
            for (int i = start; i < math.min(count, start + 7); i++)
              Semantics(
                selected: i == index,
                child: IconButton(
                  tooltip: 'QR ${i + 1}',
                  onPressed: () => move(i),
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 40,
                  ),
                  padding: EdgeInsets.zero,
                  iconSize: 12,
                  icon: Icon(i == index ? Icons.circle : Icons.circle_outlined),
                ),
              ),
            IconButton(
              tooltip: 'QR berikutnya',
              onPressed: index == count - 1 ? null : () => move(index + 1),
              icon: const Icon(Icons.keyboard_arrow_down),
            ),
          ],
        ),
        Semantics(liveRegion: true, child: Text('${index + 1} / $count')),
        const SizedBox(height: 8),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      if (list)
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            move(index + 1),
      if (list)
        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
            move(index - 1),
      const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
    },
    child: Focus(
      autofocus: true,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Tutup pratinjau',
            onPressed: widget.onClose,
            icon: const Icon(Icons.arrow_back),
          ),
          title: const Text('Pratinjau QR'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.grid_view),
                    label: Text('Box'),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.view_agenda_outlined),
                    label: Text('List'),
                  ),
                ],
                selected: {list},
                onSelectionChanged: (selection) =>
                    setState(() => list = selection.single),
              ),
            ),
          ],
        ),
        body: list ? page() : boxes(),
      ),
    ),
  );
}
