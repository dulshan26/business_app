import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:own/core/live_controller.dart';
import 'package:own/core/loading.dart';

/// Shows a controller's data: a loader first, then what [builder] draws, or
/// what went wrong with a button to try again. Fades between them.
///
/// Redraws when the data changes, and when any `.obs` value read inside
/// [builder] does.
class LiveView<T> extends StatelessWidget {
  final LiveController<T> controller;
  final Widget loading;
  final Widget Function(T value) builder;

  const LiveView({
    super.key,
    required this.controller,
    required this.builder,
    this.loading = const Loading(),
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final error = controller.error;
      final Widget view;
      if (error != null) {
        view = LoadError(message: error, onRetry: controller.reload);
      } else if (controller.isLoading) {
        view = loading;
      } else {
        view = KeyedSubtree(
          key: const ValueKey('content'),
          child: builder(controller.value),
        );
      }
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topCenter,
          fit: StackFit.passthrough,
          children: [...previous, ?current],
        ),
        child: view,
      );
    });
  }
}
