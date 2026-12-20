import 'package:flutter/material.dart';
import 'package:own/core/notice.dart';
import 'package:own/core/save.dart';
import 'package:own/core/theme.dart';

/// For a page or dialog that stays open until its work is done.
mixin BusyState<T extends StatefulWidget> on State<T> {
  bool isBusy = false;

  /// Runs [work] once, however often the button is pressed. Returns false, and
  /// says why, when it did not work.
  Future<bool> runBusy(
    Future<void> Function() work, {
    String? done,
    required String failed,
  }) async {
    if (isBusy) return false;
    setState(() => isBusy = true);
    try {
      await work();
      if (done != null) {
        showNotice(done, kind: NoticeKind.success);
      } else {
        // What an earlier try said is no longer true.
        hideNotice('message');
      }
      return true;
    } catch (error) {
      showNotice(failed, message: errorText(error), kind: NoticeKind.error);
      return false;
    } finally {
      if (mounted) setState(() => isBusy = false);
    }
  }
}

/// The main button of a form. Shows a spinner, and ignores taps, while
/// [isBusy].
class BusyButton extends StatelessWidget {
  final String label;
  final bool isBusy;
  final VoidCallback? onPressed;
  final Color? color;

  const BusyButton({
    super.key,
    required this.label,
    required this.isBusy,
    required this.onPressed,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final background = color ?? AppColors.navy;
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: background,
        // Keeps its colour while it works, so the white spinner shows.
        disabledBackgroundColor: isBusy ? background : null,
      ),
      onPressed: isBusy ? null : onPressed,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 160),
        child: isBusy
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )
            : Text(label),
      ),
    );
  }
}
