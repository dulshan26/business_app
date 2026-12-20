import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:own/core/save.dart';

/// Keeps one live Firestore query open for every page that needs it.
///
/// Opening a query inside a page's `build` starts it again on every redraw,
/// which makes pages flicker and slows them down. Read it inside an `Obx`.
abstract class LiveController<T> extends GetxController {
  LiveController(T initial) : _value = Rx<T>(initial);

  final Rx<T> _value;
  final RxBool _isLoading = true.obs;
  final RxnString _error = RxnString();
  StreamSubscription<T>? _subscription;
  Timer? _patience;

  T get value => _value.value;
  bool get isLoading => _isLoading.value;

  /// Why the data could not be loaded, or null.
  String? get error => _error.value;

  /// The Firestore query to keep open.
  Stream<T> watch();

  @override
  void onInit() {
    super.onInit();
    reload();
  }

  @override
  void onClose() {
    _stop();
    super.onClose();
  }

  void reload() {
    _stop();
    _isLoading.value = true;
    _error.value = null;
    _patience = Timer(saveTimeout, () {
      _error.value = errorText(TimeoutException(null));
    });
    _subscription = watch().listen(
      (value) {
        _patience?.cancel();
        _value.value = value;
        _isLoading.value = false;
        _error.value = null;
      },
      onError: (Object error) {
        _patience?.cancel();
        _error.value = errorText(error);
      },
    );
  }

  void _stop() {
    _patience?.cancel();
    _subscription?.cancel();
  }
}

extension ServerAnswers on Stream<QuerySnapshot<Map<String, dynamic>>> {
  /// While offline, Firestore first reports an empty list from its own memory.
  /// That is not the real answer, so this leaves it out.
  Stream<QuerySnapshot<Map<String, dynamic>>> get fromServer =>
      where((list) => list.docs.isNotEmpty || !list.metadata.isFromCache);
}
