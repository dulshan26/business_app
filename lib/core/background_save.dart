import 'package:own/core/notice.dart';
import 'package:own/core/save.dart';

/// Runs [work] while the user carries on, and reports how it went. If it
/// fails, the message stays on screen with a button to try again.
///
/// Returns whether the first try worked.
Future<bool> saveInBackground(
  Future<void> Function() work, {
  required String saving,
  required String saved,
  required String failed,
  Object? noticeId,
}) async {
  final id = noticeId ?? Object();
  showNotice(saving, id: id, kind: NoticeKind.busy);
  try {
    await work();
    showNotice(saved, id: id, kind: NoticeKind.success);
    return true;
  } catch (error) {
    showNotice(
      failed,
      id: id,
      message: errorText(error),
      kind: NoticeKind.error,
      actionLabel: 'Try again',
      onAction: () => saveInBackground(
        work,
        saving: saving,
        saved: saved,
        failed: failed,
        noticeId: id,
      ),
    );
    return false;
  }
}
