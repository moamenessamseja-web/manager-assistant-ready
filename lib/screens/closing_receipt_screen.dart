import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../design/app_theme.dart';
import '../design/tokens.dart';
import '../services/app_error_service.dart';
import '../services/closing_receipt.dart';
import 'cafe_logo_image.dart';

/// تحويل الإيصال لصورة PNG: `RepaintBoundary` ← PNG.
class ReceiptImage {
  ReceiptImage._();

  /// بيلتقط الـ boundary كله (حتى لو جزء منه برّه الشاشة جوّه ScrollView).
  static Future<Uint8List> capturePng(RenderRepaintBoundary boundary, {double pixelRatio = 3}) async {
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('تعذّر تحويل الإيصال لصورة');
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  static String fileNameFor(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return 'closing-receipt-${t.year}${two(t.month)}${two(t.day)}-${two(t.hour)}${two(t.minute)}.png';
  }

  static Future<File> writeTemp(Uint8List bytes, {DateTime? now, Directory? dir}) async {
    final d = dir ?? await getTemporaryDirectory();
    final f = File('${d.path}/${fileNameFor(now ?? DateTime.now())}');
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }
}

/// إيصال القفل: نص جاهز للمشاركة **أولًا**، وبعدين صورة بنفس المحتوى بالظبط.
/// الاتنين متبنيين من نفس [ClosingReceipt]، فمفيش اختلاف بينهم.
class ClosingReceiptScreen extends StatefulWidget {
  final ClosingReceipt receipt;
  const ClosingReceiptScreen({super.key, required this.receipt});

  @override
  State<ClosingReceiptScreen> createState() => _ClosingReceiptScreenState();
}

class _ClosingReceiptScreenState extends State<ClosingReceiptScreen> {
  final _boundaryKey = GlobalKey();
  bool _busy = false;

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _shareText() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await SharePlus.instance
          .share(ShareParams(text: widget.receipt.toText(), subject: widget.receipt.title));
    } catch (e, st) {
      AppErrorService.log('receipt.shareText', e, st);
      _snack('تعذّرت المشاركة. جرّب «نسخ النص».');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.receipt.toText()));
    _snack('اتنسخ نص الإيصال.');
  }

  Future<void> _shareImage() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final boundary = _boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('الإيصال لسه ما اترسمش');
      final bytes = await ReceiptImage.capturePng(boundary);
      final file = await ReceiptImage.writeTemp(bytes);
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        subject: widget.receipt.title,
      ));
    } catch (e, st) {
      AppErrorService.log('receipt.shareImage', e, st);
      _snack('تعذّر تجهيز صورة الإيصال. شارك النص بدلها.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('إيصال القفل')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.x4),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: RepaintBoundary(
                key: _boundaryKey,
                child: _ReceiptCard(
                  key: const ValueKey('receipt-boundary'),
                  receipt: widget.receipt,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.x4),
          FilledButton.icon(
            key: const ValueKey('receipt-share-text'),
            onPressed: _busy ? null : _shareText,
            icon: const Icon(Icons.share_outlined),
            label: const Text('مشاركة كنص'),
          ),
          const SizedBox(height: AppSpace.x2),
          OutlinedButton.icon(
            onPressed: _busy ? null : _copy,
            icon: const Icon(Icons.copy_outlined),
            label: const Text('نسخ النص'),
          ),
          const SizedBox(height: AppSpace.x2),
          OutlinedButton.icon(
            key: const ValueKey('receipt-share-image'),
            onPressed: _busy ? null : _shareImage,
            icon: const Icon(Icons.image_outlined),
            label: const Text('مشاركة كصورة'),
          ),
        ],
      ),
    );
  }
}

/// شكل الإيصال (بيتصوّر). ألوان ثابتة فاتحة عشان الصورة تطلع واضحة في أي ثيم.
class _ReceiptCard extends StatelessWidget {
  final ClosingReceipt receipt;
  const _ReceiptCard({super.key, required this.receipt});

  static const _ink = Color(0xFF1B1B1B);
  static const _muted = Color(0xFF666666);

  @override
  Widget build(BuildContext context) {
    TextStyle t(double size, {bool bold = false, Color color = _ink}) => TextStyle(
        fontSize: size, fontWeight: bold ? FontWeight.w700 : FontWeight.w400, color: color, height: 1.4);
    Widget rule() => const Padding(
        padding: EdgeInsets.symmetric(vertical: 10), child: Divider(height: 1, color: Color(0xFFCCCCCC)));
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            SizedBox(
                width: 44,
                height: 44,
                child: CafeLogoImage(fallback: Icons.local_cafe_outlined, color: _ink, size: 32)),
            const SizedBox(width: 12),
            Expanded(
                child: Text(receipt.businessName,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: t(18, bold: true))),
          ]),
          const SizedBox(height: 10),
          Text(receipt.title, style: t(16, bold: true)),
          Text(receipt.closedAtLabel, style: t(12, color: _muted)),
          for (final s in receipt.sections) ...[
            rule(),
            if (s.title != null) Text(s.title!, style: t(12, color: _muted)),
            for (final r in s.rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(r.label, style: t(14, bold: r.bold))),
                  const SizedBox(width: 8),
                  Text(r.value, style: t(14, bold: r.bold)),
                ]),
              ),
          ],
          if (receipt.note.isNotEmpty) ...[
            rule(),
            Text('ملاحظة: ${receipt.note}', style: t(13)),
          ],
          rule(),
          Text(ClosingReceipt.disclaimer, style: t(11, color: _muted)),
          const SizedBox(height: 4),
          Text(ClosingReceipt.poweredBy, style: t(12, bold: true, color: _muted)),
        ],
      ),
    );
  }
}
