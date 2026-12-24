import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../design/components.dart';
import '../design/tokens.dart';
import '../network/api.dart';

/// Extension from content, because several endpoints send a generic type.
String sniffExtension(Uint8List b, [String fallback = 'pdf']) {
  bool starts(List<int> s) =>
      b.length >= s.length &&
      [for (var i = 0; i < s.length; i++) b[i] == s[i]].every((e) => e);
  if (starts([0x25, 0x50, 0x44, 0x46])) return 'pdf';
  if (starts([0x89, 0x50, 0x4E, 0x47])) return 'png';
  if (starts([0xFF, 0xD8, 0xFF])) return 'jpg';
  if (starts([0x50, 0x4B, 0x03, 0x04])) {
    return const {'docx', 'pptx', 'xlsx', 'zip'}.contains(fallback)
        ? fallback
        : 'xlsx';
  }
  return fallback;
}

/// Downloads with the user's own session and opens the result in the app.
Future<void> openRemoteDocument(BuildContext context, String path,
    {required String title,
    Map<String, dynamic>? query,
    String fallbackExtension = 'pdf'}) async {
  final nav = Navigator.of(context);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const AlertDialog(
      content: Row(children: [
        CircularProgressIndicator(),
        SizedBox(width: Space.xl),
        Expanded(child: Text('Preparing document…')),
      ]),
    ),
  );
  Object? error;
  Uint8List? data;
  try {
    data = await Api.bytes(path, query);
  } catch (e) {
    error = e;
  }
  nav.pop();
  if (data == null) {
    if (context.mounted) toast(context, friendlyError(error!), error: true);
    return;
  }
  await showDocument(nav, data, title: title, fallback: fallbackExtension);
}

/// Shows bytes that are already in memory.
Future<void> showDocument(NavigatorState nav, Uint8List data,
    {required String title, String fallback = 'pdf'}) async {
  final file = await writeTempFile(data, title, sniffExtension(data, fallback));
  nav.push(MaterialPageRoute(
      settings: const RouteSettings(name: '/document'),
      builder: (_) => DocumentViewer(file: file, title: title)));
}

/// Private cache copy. The folder is emptied at sign-out.
Future<File> writeTempFile(Uint8List data, String title, String ext) async {
  final dir = await documentCache();
  final safe = title.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-');
  final file = File('${dir.path}/$safe.$ext');
  return file.writeAsBytes(data, flush: true);
}

Future<Directory> documentCache() async {
  final dir =
      Directory('${(await getTemporaryDirectory()).path}/tpis_documents');
  return dir.create(recursive: true);
}

Future<void> clearDocumentCache() async {
  try {
    final dir = await documentCache();
    await dir.delete(recursive: true);
  } catch (_) {}
}

class DocumentViewer extends StatefulWidget {
  final File file;
  final String title;
  const DocumentViewer({super.key, required this.file, required this.title});

  @override
  State<DocumentViewer> createState() => _DocumentViewerState();
}

class _DocumentViewerState extends State<DocumentViewer> {
  int _page = 0;
  int _pages = 0;
  String? _error;

  String get _ext => widget.file.path.split('.').last.toLowerCase();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          actions: [
            IconButton(
                tooltip: 'Open in another app',
                icon: const Icon(Icons.open_in_new_rounded),
                onPressed: () => OpenFilex.open(widget.file.path)),
            IconButton(
                tooltip: 'Share',
                icon: const Icon(Icons.share_rounded),
                onPressed: () => Share.shareXFiles([XFile(widget.file.path)])),
          ],
        ),
        body: SafeArea(top: false, child: _body()),
      );

  Widget _body() {
    if (_error != null) return ErrorState(_error!);
    if (_ext == 'pdf') {
      return Stack(children: [
        PDFView(
          filePath: widget.file.path,
          pageSnap: false,
          pageFling: false,
          autoSpacing: false,
          onRender: (n) => setState(() => _pages = n ?? 0),
          onPageChanged: (p, _) => setState(() => _page = p ?? 0),
          onError: (_) =>
              setState(() => _error = 'This PDF could not be displayed.'),
        ),
        if (_pages > 1)
          Positioned(
              bottom: Space.l,
              left: 0,
              right: 0,
              child: Center(
                  child: Chip(label: Text('Page ${_page + 1} of $_pages')))),
      ]);
    }
    if (const {'png', 'jpg', 'jpeg', 'webp', 'gif'}.contains(_ext)) {
      return InteractiveViewer(
          maxScale: 6, child: Center(child: Image.file(widget.file)));
    }
    return EmptyState(
        icon: Icons.insert_drive_file_rounded,
        title: 'File ready',
        message: 'Open it in a compatible app or share it.',
        action: 'Open file',
        onAction: () => OpenFilex.open(widget.file.path));
  }
}
