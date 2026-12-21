import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:own/core/theme.dart';

/// Asks for a note, starting from [note]. Returns the new note, empty to
/// remove it, or null when cancelled.
Future<String?> askForNote(BuildContext context, {String? note}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _NoteDialog(note: note ?? ''),
    );

/// A note in a yellow box. Tapping it calls [onTap], to change it.
class NoteBox extends StatelessWidget {
  final String note;
  final VoidCallback? onTap;

  const NoteBox(this.note, {super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(10);
    return Tooltip(
      message: 'Change note',
      child: Material(
        color: const Color(0xFFFFF5DC),
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.sticky_note_2_outlined,
                    size: 16,
                    color: AppColors.amber,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    note,
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                ),
                if (onTap != null) ...[
                  const SizedBox(width: 8),
                  const Icon(Icons.edit, size: 14, color: AppColors.amber),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NoteDialog extends StatefulWidget {
  final String note;

  const _NoteDialog({required this.note});

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final _text = TextEditingController(text: widget.note);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _close(String note) => Navigator.of(context).pop(note.trim());

  @override
  Widget build(BuildContext context) {
    final hasNote = widget.note.isNotEmpty;
    return AlertDialog(
      title: Text(hasNote ? 'Change note' : 'Add note'),
      content: SizedBox(
        width: 420,
        child: TextField(
          controller: _text,
          autofocus: true,
          minLines: 3,
          maxLines: 6,
          // Enter saves, as most notes are one line.
          keyboardType: TextInputType.text,
          textInputAction: TextInputAction.done,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: [LengthLimitingTextInputFormatter(500)],
          onSubmitted: _close,
          decoration: const InputDecoration(
            hintText: 'For example: call before delivery',
          ),
        ),
      ),
      actions: [
        if (hasNote)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.red),
            onPressed: () => _close(''),
            child: const Text('Remove'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => _close(_text.text),
          child: const Text('Save note'),
        ),
      ],
    );
  }
}
