import 'package:get/get.dart';
import 'package:own/core/background_save.dart';
import 'package:own/core/notice.dart';
import 'package:own/core/save.dart';
import 'package:own/features/courier/curfox_api.dart';
import 'package:own/features/orders/order_service.dart';
import 'package:own/features/orders/sales_order.dart';

/// Books parcels with the courier and keeps their statuses up to date. Each
/// action runs in the background and reports how it went.
class CourierController extends GetxController {
  CourierController({OrderService? orders})
    : _orders = orders ?? OrderService();

  // Nothing changes at the courier after these.
  static const _finalStatuses = {
    'DELIVERED',
    'CANCELLED',
    'RECEIVED FAILED ORDER',
  };

  final OrderService _orders;
  final _booking = <String>{};
  bool _isSyncing = false;

  /// Books a real delivery. The server saves the tracking number and status.
  Future<void> book(
    SalesOrder order, {
    required String city,
    required String state,
  }) async {
    if (!_booking.add(order.id)) return;
    final noticeId = 'booking ${order.id}';
    showNotice(
      'Creating the courier order…',
      id: noticeId,
      message: 'This can take up to a minute.',
      kind: NoticeKind.busy,
    );
    try {
      final result = await CurfoxApi.createOrder(
        saleId: order.id,
        destinationCity: city,
        destinationState: state,
      );
      final waybill = result['waybill'];
      if (waybill != null) {
        showNotice(
          'Courier order created',
          id: noticeId,
          message: 'Tracking number: $waybill',
          kind: NoticeKind.success,
        );
      } else {
        showNotice(
          'Created, but without a tracking number',
          id: noticeId,
          message:
              'Copy it from the Curfox portal into Edit > Tracking number. '
              "Curfox's reply: ${result['reply']}",
          kind: NoticeKind.warning,
          actionLabel: 'OK',
          onAction: () => hideNotice(noticeId),
        );
      }
    } catch (error) {
      // No "Try again" here: the parcel may have been booked after all.
      showNotice(
        'Courier order not created',
        id: noticeId,
        message: errorText(error),
        kind: NoticeKind.error,
        actionLabel: 'OK',
        onAction: () => hideNotice(noticeId),
      );
    } finally {
      _booking.remove(order.id);
    }
  }

  Future<void> changeStatus(SalesOrder order, CurfoxMerchantStatus status) =>
      saveInBackground(
        () => CurfoxApi.updateOrderStatus(saleId: order.id, status: status),
        saving: 'Telling the courier…',
        saved: 'Courier status is now ${status.label}',
        failed: 'The courier did not accept the change',
      );

  /// Asks the courier for this order's latest status.
  Future<void> sync(SalesOrder order) async {
    const noticeId = 'courier sync';
    showNotice('Asking the courier…', id: noticeId, kind: NoticeKind.busy);
    try {
      final status = await _pullStatus(order);
      showNotice(
        status ?? 'The courier has no updates yet',
        id: noticeId,
        message: status == null ? null : 'Latest courier status',
      );
    } catch (error) {
      showNotice(
        'Could not get the courier status',
        id: noticeId,
        message: errorText(error),
        kind: NoticeKind.error,
      );
    }
  }

  /// Updates the courier status of every 'Sent' order. When [quiet], speaks
  /// only if something fails.
  Future<void> syncAll({bool quiet = false}) async {
    if (_isSyncing) return;
    _isSyncing = true;
    const noticeId = 'courier sync';
    if (!quiet) {
      showNotice(
        'Updating courier statuses…',
        id: noticeId,
        kind: NoticeKind.busy,
      );
    }

    try {
      final sent = await _orders.sentOrders();
      final moving = sent
          .where((order) => order.trackingNumber != null)
          .where(
            (order) =>
                !_finalStatuses.contains(order.courierStatus?.toUpperCase()),
          )
          .toList();
      final failures = <String>[];
      // A few at a time, to stay within the courier's limits.
      const batchSize = 5;
      for (var i = 0; i < moving.length; i += batchSize) {
        await Future.wait(
          moving.skip(i).take(batchSize).map((order) async {
            try {
              await _pullStatus(order);
            } catch (error) {
              failures.add('${order.trackingNumber}: ${errorText(error)}');
            }
          }),
        );
      }

      final withoutNumber = sent
          .where((order) => order.trackingNumber == null)
          .length;
      if (failures.isNotEmpty) {
        showNotice(
          '${failures.length} of ${moving.length} courier statuses not updated',
          id: noticeId,
          message: failures.take(3).join('\n'),
          kind: NoticeKind.error,
        );
      } else if (!quiet) {
        showNotice(
          '${moving.length} courier ${moving.length == 1 ? 'status' : 'statuses'} up to date',
          id: noticeId,
          message: withoutNumber == 0
              ? null
              : '$withoutNumber sent order(s) have no tracking number.',
          kind: NoticeKind.success,
        );
      }
    } catch (error) {
      showNotice(
        'Courier statuses not updated',
        id: noticeId,
        message: errorText(error),
        kind: NoticeKind.error,
      );
    } finally {
      _isSyncing = false;
    }
  }

  /// Copies the courier's status onto the order and returns it, or null when
  /// there is none yet. Saves only a change, because every save also runs the
  /// Google Sheet sync.
  Future<String?> _pullStatus(SalesOrder order) async {
    final status = await CurfoxApi.trackingStatus(order.trackingNumber!);
    if (status == null || status.isEmpty) return null;
    if (status != order.courierStatus) {
      await _orders.updateCourierStatus(order.id, status);
    }
    return status;
  }
}
