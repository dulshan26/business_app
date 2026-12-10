class CurfoxConfig {
  //Merchant Portal
  static const String baseUrl = 'https://v2-int-operations.api.curfox.com/api';
  static const String tenant = 'royalexpress';
  static const String hash = String.fromEnvironment('CURFOX_HASH');

  // Endpoints
  static const String generateTokenPath =
      // "intergration" is Curfox's own spelling; the correct spelling is a 404.
      '/staff/merchant/business/test-intergration';
  static const String singleOrderPath = '/public/merchant/order/single';
  static const String bulkOrderPath = '/public/merchant/order/bulk';
  static const String statePath = '/public/merchant/state';
  static const String statusUpdatePath = '/merchant/order/status-update';
  static const String trackingInfoPath = '/public/order/tracking-info';
}
