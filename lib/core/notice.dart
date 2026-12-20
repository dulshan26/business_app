import 'dart:async';

import 'package:flutter/material.dart';
import 'package:own/core/theme.dart';

enum NoticeKind {
  info(Icons.info_outline_rounded, AppColors.blue),
  success(Icons.check_circle_outline_rounded, AppColors.green),
  warning(Icons.warning_amber_rounded, AppColors.amber),
  error(Icons.error_outline_rounded, AppColors.red),

  /// Work in progress. Stays until a notice with the same ID replaces it.
  busy(Icons.sync_rounded, AppColors.blue);

  const NoticeKind(this.icon, this.color);

  final IconData icon;
  final Color color;
}

class Notice {
  final Object id;
  final String title;
  final String? message;
  final NoticeKind kind;
  final String? actionLabel;
  final VoidCallback? onAction;

  const Notice(
    this.title, {
    required this.id,
    this.message,
    this.kind = NoticeKind.info,
    this.actionLabel,
    this.onAction,
  });

  /// How long it stays on screen. Null means until someone closes it.
  Duration? get visibleFor {
    if (kind == NoticeKind.busy || onAction != null) return null;
    final isProblem = kind == NoticeKind.error || kind == NoticeKind.warning;
    return Duration(seconds: isProblem ? 10 : 3);
  }
}

/// The notices on screen, oldest first.
final ValueNotifier<List<Notice>> notices = ValueNotifier(const []);

/// Shows a short message at the top right, above every page and dialog.
///
/// Notices belong to the app, not to a page, so they never block a tap and
/// closing a page never closes the message instead. One with the same [id]
/// takes the place of the old one, so "Saving…" can turn into "Saved".
void showNotice(
  String title, {
  Object id = 'message',
  String? message,
  NoticeKind kind = NoticeKind.info,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final notice = Notice(
    title,
    id: id,
    message: message,
    kind: kind,
    actionLabel: actionLabel,
    onAction: onAction,
  );
  final replaces = notices.value.any((other) => other.id == id);
  notices.value = replaces
      ? [for (final other in notices.value) other.id == id ? notice : other]
      : [...notices.value, notice];
}

void hideNotice(Object id) {
  notices.value = [
    for (final notice in notices.value)
      if (notice.id != id) notice,
  ];
}

/// Draws the notices over the app. Placed once, around the whole app.
class NoticeHost extends StatefulWidget {
  final Widget child;

  const NoticeHost({super.key, required this.child});

  @override
  State<NoticeHost> createState() => _NoticeHostState();
}

class _NoticeHostState extends State<NoticeHost> {
  /// What is drawn: the current notices, and closed ones still fading out.
  List<Notice> _drawn = const [];

  @override
  void initState() {
    super.initState();
    _drawn = notices.value;
    notices.addListener(_onChange);
  }

  @override
  void dispose() {
    notices.removeListener(_onChange);
    super.dispose();
  }

  bool _isOpen(Notice notice) =>
      notices.value.any((other) => other.id == notice.id);

  void _onChange() {
    final drawnIds = {for (final notice in _drawn) notice.id};
    setState(() {
      _drawn = [
        for (final old in _drawn)
          notices.value.where((now) => now.id == old.id).firstOrNull ?? old,
        for (final notice in notices.value)
          if (!drawnIds.contains(notice.id)) notice,
      ];
    });
  }

  void _removeClosed() => setState(() {
    _drawn = _drawn.where(_isOpen).toList();
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final notice in _drawn)
                    TweenAnimationBuilder<double>(
                      key: ValueKey(notice.id),
                      tween: Tween(begin: 0, end: _isOpen(notice) ? 1 : 0),
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      onEnd: _removeClosed,
                      builder: (context, shown, child) => Align(
                        alignment: Alignment.topRight,
                        heightFactor: shown,
                        child: Opacity(opacity: shown, child: child),
                      ),
                      child: _NoticeCard(notice: notice),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _NoticeCard extends StatefulWidget {
  final Notice notice;

  const _NoticeCard({required this.notice});

  @override
  State<_NoticeCard> createState() => _NoticeCardState();
}

class _NoticeCardState extends State<_NoticeCard> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void didUpdateWidget(_NoticeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.notice != widget.notice) _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    final visibleFor = widget.notice.visibleFor;
    if (visibleFor != null) _timer = Timer(visibleFor, _close);
  }

  void _close() => hideNotice(widget.notice.id);

  @override
  Widget build(BuildContext context) {
    final notice = widget.notice;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Material(
            color: Colors.white,
            elevation: 6,
            shadowColor: Colors.black45,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _icon(notice.kind),
                  const SizedBox(width: 12),
                  Expanded(child: _text(notice)),
                  // No tooltip: it needs an Overlay, and this sits above it.
                  Semantics(
                    label: 'Close message',
                    button: true,
                    child: IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      color: AppColors.muted,
                      onPressed: _close,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _icon(NoticeKind kind) {
    return SizedBox.square(
      dimension: 22,
      child: kind == NoticeKind.busy
          ? Padding(
              padding: const EdgeInsets.all(2),
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: kind.color,
              ),
            )
          : Icon(kind.icon, color: kind.color, size: 22),
    );
  }

  Widget _text(Notice notice) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          notice.title,
          style: const TextStyle(
            color: AppColors.navy,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (notice.message != null) ...[
          const SizedBox(height: 2),
          Text(
            notice.message!,
            maxLines: 8,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.body,
              fontSize: 13,
              height: 1.35,
            ),
          ),
        ],
        if (notice.actionLabel != null)
          TextButton(
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 36),
            ),
            onPressed: notice.onAction,
            child: Text(notice.actionLabel!),
          ),
      ],
    );
  }
}
