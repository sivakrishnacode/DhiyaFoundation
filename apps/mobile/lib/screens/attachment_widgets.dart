import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/files.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

void _showError(ScaffoldMessengerState messenger, String text) => messenger
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text), backgroundColor: AppColors.debit));

/// Camera, photos and PDF buttons. Photos and PDFs allow several at once, unless [single].
class AddFileButtons extends StatelessWidget {
  const AddFileButtons({super.key, required this.onPicked, this.enabled = true, this.photosOnly = false, this.single = false});
  final ValueChanged<List<PickedFile>> onPicked;
  final bool enabled, photosOnly, single;

  Future<void> _pick(BuildContext context, FileSource source) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await pickFiles(source);
      if (result.files.isNotEmpty) onPicked(result.files);
      if (result.rejected.isNotEmpty && context.mounted) {
        // A dialog, because a snack bar would be hidden behind an open form.
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Some files were not added'),
            content: Text('${result.rejected.join('\n')}\n\nUse photos${photosOnly ? '' : ' or PDFs'} up to 10 MB each.'),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
          ),
        );
      }
    } catch (_) {
      _showError(messenger, 'The file could not be opened. Try again.');
    }
  }

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final (source, icon, label) in [
        (FileSource.camera, Icons.photo_camera_outlined, 'Camera'),
        if (single) (FileSource.photo, Icons.photo_outlined, 'Photo') else (FileSource.photos, Icons.photo_library_outlined, 'Photos'),
        if (!photosOnly) (FileSource.pdf, Icons.picture_as_pdf_outlined, 'PDF'),
      ])
        ActionChip(avatar: Icon(icon, size: 18), label: Text(label), onPressed: enabled ? () => _pick(context, source) : null),
    ],
  );
}

/// Files chosen in a form, before it is saved.
class PickedFileList extends StatelessWidget {
  const PickedFileList(this.files, {super.key, required this.onRemove});
  final List<PickedFile> files;
  final ValueChanged<PickedFile>? onRemove;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final f in files)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: SizedBox.square(
            dimension: 44,
            child: f.isPdf
                ? const Icon(Icons.picture_as_pdf_outlined, color: AppColors.debit)
                : ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(f.bytes, fit: BoxFit.cover, cacheWidth: 132, errorBuilder: (_, _, _) => const Icon(Icons.image_outlined)),
                  ),
          ),
          title: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: IconButton(tooltip: 'Remove ${f.name}', icon: const Icon(Icons.close), onPressed: onRemove == null ? null : () => onRemove!(f)),
        ),
    ],
  );
}

/// The file part of a form: the buttons and what was chosen so far. Changes [files] in place.
class FileField extends StatefulWidget {
  const FileField(this.files, {super.key, required this.onChanged, this.enabled = true});
  final List<PickedFile> files;
  final VoidCallback onChanged;
  final bool enabled;
  @override
  State<FileField> createState() => _FileFieldState();
}

class _FileFieldState extends State<FileField> {
  @override
  Widget build(BuildContext context) => LabeledField(
    'Photos and PDFs (optional)',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AddFileButtons(
          enabled: widget.enabled,
          onPicked: (picked) {
            // The form may have been closed while the picker was open.
            if (!mounted) return;
            widget.files.addAll(picked);
            widget.onChanged();
          },
        ),
        PickedFileList(
          widget.files,
          onRemove: widget.enabled
              ? (f) {
                  widget.files.remove(f);
                  widget.onChanged();
                }
              : null,
        ),
      ],
    ),
  );
}

/// Saved photos and PDFs of a customer, or of one entry: add, open, download and delete.
/// The other kinds hold photos only.
class AttachmentsPanel extends ConsumerStatefulWidget {
  const AttachmentsPanel(this.customerId, {super.key, this.entryId, this.kind = AttachmentKind.file});
  final String customerId;
  final String? entryId;
  final AttachmentKind kind;
  @override
  ConsumerState<AttachmentsPanel> createState() => _AttachmentsPanelState();
}

class _AttachmentsPanelState extends ConsumerState<AttachmentsPanel> {
  bool _busy = false;

  /// Shown in the panel, because a snack bar would be hidden behind an open sheet.
  String? _message;
  bool _failed = false;

  Future<void> _run(Future<String?> Function(Api api) work) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
      _failed = false;
    });
    final api = ref.read(apiProvider);
    final revision = ref.read(revisionProvider.notifier);
    try {
      _message = await work(api);
    } catch (e) {
      _message = friendlyError(e);
      _failed = true;
    }
    // Also after a failure: earlier files of the batch may have been saved.
    revision.bump();
    if (mounted) setState(() => _busy = false);
  }

  void _add(List<PickedFile> files) {
    if (mounted) _run((api) => _upload(api, files));
  }

  Future<String> _upload(Api api, List<PickedFile> files) async {
    for (final f in files) {
      await api.uploadAttachment(widget.customerId, f, entryId: widget.entryId, kind: widget.kind);
    }
    return files.length == 1 ? 'File added' : '${files.length} files added';
  }

  void _open(Attachment a) => _run((api) async {
    if (a.isPdf) {
      final opened = await launchUrl(await api.attachmentUrl(a), mode: LaunchMode.externalApplication);
      if (!opened) throw const AppException('No app on this phone can open the PDF.');
      return null;
    }
    final bytes = await api.downloadAttachment(a);
    if (!mounted) return null;
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(a.name)),
          body: InteractiveViewer(
            maxScale: 6,
            child: Center(child: Image.memory(bytes, errorBuilder: (_, _, _) => const Text('This phone cannot show this photo. Download it instead.'))),
          ),
        ),
      ),
    );
    return null;
  });

  void _download(Attachment a) => _run((api) async => await saveToDevice(a.name, a.mimeType, await api.downloadAttachment(a)) ? 'Saved to your phone' : null);

  Future<void> _delete(Attachment a) async {
    final ok = await confirmDelete(context, title: 'Delete this file?', body: '${a.name} will be deleted. You cannot undo this.');
    if (!ok || !mounted) return;
    await _run((api) async {
      await api.deleteAttachment(a);
      return 'File deleted';
    });
  }

  @override
  Widget build(BuildContext context) {
    final files = ref.watch(attachmentsProvider((customerId: widget.customerId, entryId: widget.entryId, kind: widget.kind)));
    final photosOnly = widget.kind != AttachmentKind.file, single = widget.kind == AttachmentKind.registration;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_busy) const LinearProgressIndicator(),
          if (!single || (files.value?.isEmpty ?? true))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: AddFileButtons(onPicked: _add, enabled: !_busy && (!single || files.hasValue), photosOnly: photosOnly, single: single),
            ),
          if (_message case final message?)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Semantics(
                liveRegion: true,
                child: Text(message, style: TextStyle(color: _failed ? AppColors.debit : AppColors.credit)),
              ),
            ),
          AsyncView(
            files,
            skeletonRows: 1,
            builder: (rows) => rows.isEmpty
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    child: Text(
                      single
                          ? 'No photo yet.'
                          : photosOnly
                          ? 'No photos yet.'
                          : 'No photos or PDFs yet.',
                      style: const TextStyle(color: AppColors.muted),
                    ),
                  )
                : Column(
                    children: [
                      for (final a in rows)
                        ListTile(
                          leading: Icon(a.isPdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined, color: a.isPdf ? AppColors.debit : AppColors.brand),
                          title: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(formatDateTime(a.createdAt)),
                          onTap: _busy ? null : () => _open(a),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Download ${a.name}',
                                icon: const Icon(Icons.download_outlined),
                                onPressed: _busy ? null : () => _download(a),
                              ),
                              IconButton(tooltip: 'Delete ${a.name}', icon: const Icon(Icons.delete_outline), onPressed: _busy ? null : () => _delete(a)),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
