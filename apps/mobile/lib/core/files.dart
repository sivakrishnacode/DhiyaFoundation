import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

const maxFileBytes = 10 * 1024 * 1024;

/// The types the database and the storage bucket accept.
String? mimeTypeFor(String name) => switch (name.split('.').last.toLowerCase()) {
  'jpg' || 'jpeg' => 'image/jpeg',
  'png' => 'image/png',
  'webp' => 'image/webp',
  'heic' => 'image/heic',
  'pdf' => 'application/pdf',
  _ => null,
};

/// A chosen file that is not uploaded yet. The id is fixed, so a retry cannot add it twice.
class PickedFile {
  PickedFile(String name, this.mimeType, this.bytes)
    : id = const Uuid().v4(),
      name = name.length <= 200 ? name : name.substring(name.length - 200);
  final String id, name, mimeType;
  final Uint8List bytes;
  bool get isPdf => mimeType == 'application/pdf';
}

enum FileSource { camera, photo, photos, pdf }

/// Returns the usable files, and the names of any that are too large or the wrong type.
Future<({List<PickedFile> files, List<String> rejected})> pickFiles(FileSource source) async {
  // Photos are scaled down: still readable as a bill, and quick to upload.
  const side = 2000.0, quality = 80;
  final chosen = switch (source) {
    FileSource.camera => [?await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: side, maxHeight: side, imageQuality: quality)],
    FileSource.photo => [?await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: side, maxHeight: side, imageQuality: quality)],
    FileSource.photos => await ImagePicker().pickMultiImage(maxWidth: side, maxHeight: side, imageQuality: quality),
    FileSource.pdf => [
      for (final f in await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['pdf'])) f.xFile,
    ],
  };
  final files = <PickedFile>[], rejected = <String>[];
  for (final f in chosen) {
    final type = mimeTypeFor(f.name);
    final size = await f.length();
    if (type == null || size == 0 || size > maxFileBytes) {
      rejected.add(f.name);
    } else {
      files.add(PickedFile(f.name, type, await f.readAsBytes()));
    }
  }
  return (files: files, rejected: rejected);
}

/// Asks where to save, then writes the file there. False when cancelled.
Future<bool> saveToDevice(String name, String mimeType, Uint8List bytes) async =>
    await FilePicker.saveFile(fileName: name, bytes: bytes, mimeType: mimeType) != null;

typedef SharedFile = ({String name, Uint8List bytes});

/// Where the share sheet points on an iPad. Read it before any waiting.
Rect? shareOrigin(BuildContext button) {
  final box = button.findRenderObject() as RenderBox?;
  return box == null ? null : box.localToGlobal(Offset.zero) & box.size;
}

/// Opens the system sheet for WhatsApp, email and printing.
Future<void> shareFiles(List<SharedFile> files, String mimeType, String subject, Rect? origin) async {
  final shared = <XFile>[];
  for (final f in files) {
    if (kIsWeb) {
      shared.add(XFile.fromData(f.bytes, mimeType: mimeType, name: f.name));
    } else {
      final path = '${(await getTemporaryDirectory()).path}/${f.name}';
      await File(path).writeAsBytes(f.bytes, flush: true);
      shared.add(XFile(path, mimeType: mimeType));
    }
  }
  await SharePlus.instance.share(ShareParams(files: shared, subject: subject, sharePositionOrigin: origin));
}
