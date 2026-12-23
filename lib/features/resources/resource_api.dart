import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:image_picker/image_picker.dart' as picker;

import '../../core/network/api.dart';
import '../../core/util/json.dart';
import 'resource_spec.dart';

/// A file chosen in a form, held in memory until the form is sent.
class PickedFile {
  final String name;
  final Uint8List bytes;
  const PickedFile(this.name, this.bytes);

  static const maxBytes = 25 * 1024 * 1024;
}

class ResourceApi {
  ResourceApi._();

  static Future<List<Json>> list(String path,
          {Map<String, String> query = const {},
          List<String> keys = J.defaultKeys,
          bool objectAsRecord = false}) async =>
      J.rows(await Api.get(path, query), keys, objectAsRecord);

  static List<RChoice> toChoices(RSource s, List<Json> rows) => [
        for (final r in rows)
          if (J.str(r, s.value) case final String v)
            RChoice(
                v,
                [
                  J.str(r, s.label) ?? v,
                  if (s.detail != null && J.str(r, s.detail!) != null)
                    J.str(r, s.detail!)!
                ].join(' · '))
      ];

  static Future<List<RChoice>> options(RSource s) async =>
      toChoices(s, await list(s.path, query: s.query, keys: s.keys));

  static Future<List<RChoice>> search(
          RSource s, String param, String text) async =>
      toChoices(
          s,
          await list(s.path,
              query: {...s.query, param: text},
              keys: const ['data', 'rows', 'items', 'results', 'students']));

  static Future<PickedFile?> pick(RAccept accept, {bool camera = false}) async {
    if (camera) {
      final x = await picker.ImagePicker().pickImage(
          source: picker.ImageSource.camera, maxWidth: 2000, imageQuality: 85);
      return x == null ? null : PickedFile(x.name, await x.readAsBytes());
    }
    final groups = switch (accept) {
      RAccept.image => const [
          XTypeGroup(label: 'Images', mimeTypes: ['image/*'])
        ],
      RAccept.document => const [
          XTypeGroup(
              label: 'Documents', mimeTypes: ['application/pdf', 'image/*'])
        ],
      RAccept.spreadsheet => const [
          XTypeGroup(label: 'Spreadsheets', mimeTypes: [
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
            'application/vnd.ms-excel',
            'text/csv',
          ])
        ],
      RAccept.any => const <XTypeGroup>[],
    };
    final x = await openFile(acceptedTypeGroups: groups);
    if (x == null) return null;
    if (await x.length() > PickedFile.maxBytes) {
      throw const ApiException('Choose a file smaller than 25 MB.');
    }
    return PickedFile(x.name, await x.readAsBytes());
  }

  static Future<String> uploadForUrl(String path, PickedFile f) async {
    final r =
        await Api.send('POST', path, files: [ApiFile('file', f.name, f.bytes)]);
    final url = J.str(J.map(r), 'url|data.url|file_url');
    if (url == null) {
      throw const ApiException('The file was uploaded but no link came back.');
    }
    return url;
  }
}
