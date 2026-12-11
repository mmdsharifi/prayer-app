import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/dhikr_model.dart';
import '../../../core/prayer_schedule.dart' show faDigits;

/// The text shared for [d]: Arabic, Persian, repeat count, virtue and source.
String dhikrShareText(DhikrItem d) => [
  d.arabic,
  d.translationFa,
  if (d.count > 1) '${faDigits('${d.count}')} بار',
  d.virtue,
  if (d.source.isNotEmpty) '(${d.source})',
].where((s) => s.trim().isNotEmpty).join('\n\n');

/// Copies [dhikr] to the clipboard (DHK-03 share), as the hadith reader does.
class DhikrCopyButton extends StatelessWidget {
  final DhikrItem dhikr;
  final Color color;
  final double size;

  const DhikrCopyButton({
    super.key,
    required this.dhikr,
    required this.color,
    this.size = 18,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: ValueKey('dhikrCopy-${dhikr.id}'),
      tooltip: 'کپی',
      visualDensity: VisualDensity.compact,
      icon: Icon(CupertinoIcons.doc_on_doc, size: size, color: color),
      onPressed: () {
        Clipboard.setData(ClipboardData(text: dhikrShareText(dhikr)));
        ScaffoldMessenger.maybeOf(
          context,
        )?.showSnackBar(const SnackBar(content: Text('کپی شد')));
      },
    );
  }
}
