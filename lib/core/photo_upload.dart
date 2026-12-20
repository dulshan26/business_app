import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:own/core/save.dart';
import 'package:own/core/theme.dart';

/// Lets the user pick a photo and uploads it into [folder]. Returns its link,
/// or null when they changed their mind.
Future<String?> uploadPhoto(
  BuildContext context, {
  required String folder,
}) async {
  // A phone photo is far larger than any screen needs. Shrinking it first
  // makes the upload, the shop and this app faster.
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 90,
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  if (!context.mounted) return null;
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _UploadDialog(
      bytes: bytes,
      contentType: file.mimeType ?? 'image/jpeg',
      folder: folder,
    ),
  );
}

class _UploadDialog extends StatefulWidget {
  final Uint8List bytes;
  final String contentType;
  final String folder;

  const _UploadDialog({
    required this.bytes,
    required this.contentType,
    required this.folder,
  });

  @override
  State<_UploadDialog> createState() => _UploadDialogState();
}

class _UploadDialogState extends State<_UploadDialog> {
  UploadTask? _task;
  double? _progress;
  String? _error;

  bool get _isUploading => _task != null;

  Future<void> _upload() async {
    final extension = widget.contentType.split('/').last;
    final name = '${DateTime.now().millisecondsSinceEpoch}.$extension';
    final storage = FirebaseStorage.instance
      ..setMaxUploadRetryTime(const Duration(minutes: 1));
    final photo = storage.ref('${widget.folder}/$name');
    final task = photo.putData(
      widget.bytes,
      SettableMetadata(
        contentType: widget.contentType,
        // Every photo has its own name and never changes, so browsers may keep
        // it. Otherwise they download it again on every visit.
        cacheControl: 'public, max-age=31536000, immutable',
      ),
    );
    setState(() {
      _task = task;
      _error = null;
    });
    task.snapshotEvents.listen((event) {
      if (!mounted || event.totalBytes == 0) return;
      setState(() => _progress = event.bytesTransferred / event.totalBytes);
    }, onError: (_) {}); // Reported below.

    try {
      await task;
      final url = await photo.getDownloadURL().timeout(saveTimeout);
      if (mounted) Navigator.of(context).pop(url);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _task = null;
        _progress = null;
        _error = errorText(error);
      });
    }
  }

  void _cancel() {
    _task?.cancel();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isUploading ? 'Uploading photo' : 'Use this photo?'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                widget.bytes,
                height: 260,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 16),
            if (_isUploading) LinearProgressIndicator(value: _progress),
            if (_error != null)
              Text(
                'Upload failed. $_error',
                style: const TextStyle(color: AppColors.red),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _cancel, child: const Text('Cancel')),
        FilledButton(
          onPressed: _isUploading ? null : _upload,
          child: Text(_error == null ? 'Upload' : 'Try again'),
        ),
      ],
    );
  }
}
