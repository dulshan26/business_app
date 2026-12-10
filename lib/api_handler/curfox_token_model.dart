class CurfoxTokenModel {
  String? bearerToken;
  int? merchantId;

  bool get isValid => bearerToken != null && bearerToken!.isNotEmpty;

  void clear() {
    bearerToken = null;
    merchantId = null;
  }
}
