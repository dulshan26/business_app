import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart' hide ExtensionSnackbar;
import 'package:own/api_handler/curfox_api_service.dart';
import 'package:own/firebase/firestore.dart';
import 'package:own/getxpac/customer/customer_model.dart';
import 'package:own/getxpac/sales/item_selection.dart';
import 'package:own/getxpac/sales/sales_model.dart';
import 'package:own/utils/app_notification.dart';

class SalesOrderCard extends StatelessWidget {
  final SalesModel order;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback onPdfPressed; // 👈 PDF callback parameter

  const SalesOrderCard({
    super.key,
    required this.order,
    required this.onTap,
    required this.onDelete,
    required this.onPdfPressed, // 👈 Required in constructor
  });

  Future<void> _createCourierOrder(BuildContext context) async {
    final destination = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => _CourierDestinationDialog(
        initialCity: order.destinationCity,
        initialState: order.destinationState,
      ),
    );
    if (destination == null) return;

    await FirestoreService().createCourierOrder(
      order,
      destinationCity: destination['city']!,
      destinationState: destination['state']!,
    );
  }

  // 🛠️ Function to show the Status Selector Popup Dialog
  void _showStatusDialog(BuildContext context) {
    final List<String> statusOptions = [
      'Web Sales',
      'Pending',
      'Sent',
      'Cash Collect',
      'Return',
    ];

    String localSelectedStatus = statusOptions.contains(order.status)
        ? order.status
        : 'Pending';
    final hasWaybill = order.trackingNumber?.trim().isNotEmpty == true;
    CurfoxMerchantStatus? localCourierStatus;
    var isSaving = false;

    // Closed with Navigator: Get.back() only dismisses an open snackbar.
    showDialog<void>(
      context: context,
      barrierColor: Colors.black54,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          "Change Order Status",
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            return Material(
              color: Colors.transparent,
              type: MaterialType.transparency,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ...statusOptions.map((status) {
                    return RadioListTile<String>(
                      title: Text(status, style: const TextStyle(fontSize: 14)),
                      value: status,
                      // ignore: deprecated_member_use
                      groupValue: localSelectedStatus,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      dense: true,
                      activeColor: Colors.blue.shade800,
                      // ignore: deprecated_member_use
                      onChanged: (String? value) {
                        if (value != null) {
                          setDialogState(() {
                            localSelectedStatus = value;
                          });
                        }
                      },
                    );
                  }),
                  if (hasWaybill)
                    DropdownButtonFormField<CurfoxMerchantStatus?>(
                      initialValue: localCourierStatus,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Courier status (Royal Express)',
                      ),
                      items: [
                        const DropdownMenuItem(child: Text("Don't change")),
                        ...CurfoxMerchantStatus.values.map(
                          (status) => DropdownMenuItem(
                            value: status,
                            child: Text(status.label),
                          ),
                        ),
                      ],
                      onChanged: (value) =>
                          setDialogState(() => localCourierStatus = value),
                    ),
                ],
              ),
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text("Cancel", style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue.shade800,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () async {
              if (isSaving) return;
              isSaving = true;
              try {
                final courierError = await FirestoreService().updateOrderStatus(
                  order.id!,
                  localSelectedStatus,
                  courierStatus: localCourierStatus,
                );

                if (dialogContext.mounted) Navigator.of(dialogContext).pop();

                Get.snackbar(
                  courierError == null
                      ? "Status Updated"
                      : "Courier refused the change",
                  courierError == null
                      ? "Order status changed to $localSelectedStatus successfully!"
                      : "Your order is now $localSelectedStatus, but the courier "
                            "status did not change: $courierError",
                  snackPosition: SnackPosition.BOTTOM,
                  duration: Duration(seconds: courierError == null ? 3 : 8),
                  backgroundColor: courierError == null
                      ? Colors.green
                      : Colors.orange.shade800,
                  colorText: Colors.white,
                );

                if (localSelectedStatus == 'Return') {
                  await CustomerController().markCustomerAsReturned(
                    order.customerPhone,
                  );
                }
              } catch (e) {
                isSaving = false;
                Get.snackbar(
                  "Error",
                  "Failed to update status: $e",
                  snackPosition: SnackPosition.BOTTOM,
                  backgroundColor: Colors.red,
                  colorText: Colors.white,
                );
              }
            },
            child: const Text("Update Status"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String lastUpdate = order.courierUpdatedAt != null
        ? "${order.courierUpdatedAt!.toDate().hour}:${order.courierUpdatedAt!.toDate().minute.toString().padLeft(2, '0')}"
        : "Not yet";

    final bool isWebSale = order.status == 'Web Sales';
    final Color badgeBgColor = isWebSale
        ? Colors.purple.shade50
        : Colors.blue.shade100;
    final Color badgeTextColor = isWebSale
        ? Colors.purple.shade800
        : const Color(0xFF0C447C);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200, width: 0.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Customer Details
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          onTap: () => copyToClipboard(
                            order.customerName ?? "Unknown",
                            "Customer Name",
                          ),
                          child: Text(
                            order.customerName ?? "Unknown",
                            style: const TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 16,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(height: 4),
                        GestureDetector(
                          onTap: () => copyToClipboard(
                            order.customerAddress ?? 'No Address',
                            "Customer Address",
                          ),
                          child: Text(
                            order.customerAddress ?? 'No Address',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.grey,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        GestureDetector(
                          onTap: () => copyToClipboard(
                            order.customerPhone,
                            "Customer Phone",
                          ),
                          child: Text(
                            order.customerPhone,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      GestureDetector(
                        onTap: () => _showStatusDialog(context),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: badgeBgColor,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                order.status,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: badgeTextColor,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(Icons.edit, size: 12, color: badgeTextColor),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "Rs. ${order.totalAmount.toStringAsFixed(2)}",
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (order.paymentStatus != null)
                        Text(
                          order.isPaid
                              ? "Paid by card"
                              : order.paymentStatus == 'Chargeback'
                              ? "Card payment reversed"
                              : "Cash on delivery",
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: order.isPaid
                                ? Colors.green.shade800
                                : order.paymentStatus == 'Chargeback'
                                ? Colors.red.shade800
                                : Colors.grey.shade700,
                          ),
                        ),
                    ],
                  ),
                ],
              ),

              const Divider(height: 24, thickness: 0.5),

              // 2. Courier Status & Tracking
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => copyToClipboard(
                              order.trackingNumber ?? 'N/A',
                              "Tracking Number",
                            ),
                            child: Text(
                              "Tracking: ${order.trackingNumber?.trim().isNotEmpty == true ? order.trackingNumber : 'N/A'}",
                              style: const TextStyle(fontSize: 12),
                              maxLines: 1,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          "Status: ${order.courierStatus?.trim().isNotEmpty == true ? order.courierStatus : 'Pending'}",
                          style: const TextStyle(
                            overflow: TextOverflow.ellipsis,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        "Last update: $lastUpdate",
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(height: 24, thickness: 0.5),

              // 3. Items List
              if (order.items.isNotEmpty) ...[
                const Text(
                  "Items:",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 5),
                ...order.items.map((item) {
                  final selection = itemSelectionLabel(item);
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "${item['name'] ?? 'Unknown Item'} x${item['quantity'] ?? 1}",
                                style: const TextStyle(fontSize: 12),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (selection.isNotEmpty)
                                Text(
                                  selection,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade700,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const Divider(height: 16, thickness: 0.5),
              ],

              // 4. Action Buttons (Create Courier, Sync, PDF, Edit, Delete)
              Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                runSpacing: 4,
                children: [
                  TextButton(
                    onPressed: () => _createCourierOrder(context),
                    child: const Text("Create Courier"),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh, color: Colors.blue),
                    tooltip: "Sync Courier Status",
                    onPressed: () async {
                      if (order.trackingNumber != null &&
                          order.trackingNumber!.isNotEmpty) {
                        try {
                          await FirestoreService().syncCourierStatus(
                            order.id!,
                            order.trackingNumber!,
                          );
                        } catch (e) {
                          Get.snackbar(
                            "Error",
                            "Sync failed: $e",
                            snackPosition: SnackPosition.BOTTOM,
                            duration: const Duration(seconds: 30),
                          );
                        }
                      } else {
                        Get.snackbar(
                          "Error",
                          "This order has no tracking number. Tap Create Courier, or add the number in Edit.",
                          snackPosition: SnackPosition.BOTTOM,
                          duration: const Duration(seconds: 30),
                        );
                      }
                    },
                  ),
                  // 📄 PDF Invoice Button
                  IconButton(
                    icon: const Icon(
                      Icons.picture_as_pdf_rounded,
                      color: Color(0xFF102A43),
                    ),
                    tooltip: "Print Invoice PDF",
                    onPressed: onPdfPressed,
                  ),
                  TextButton(onPressed: onTap, child: const Text("Edit")),
                  TextButton(
                    onPressed: onDelete,
                    style: TextButton.styleFrom(foregroundColor: Colors.red),
                    child: const Text("Delete"),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void copyToClipboard(String text, String label) {
  Clipboard.setData(ClipboardData(text: text));
  Get.snackbar("Copied", "$label copied to clipboard!");
}

class _CourierDestinationDialog extends StatefulWidget {
  final String? initialCity;
  final String? initialState;

  const _CourierDestinationDialog({
    required this.initialCity,
    required this.initialState,
  });

  @override
  State<_CourierDestinationDialog> createState() =>
      _CourierDestinationDialogState();
}

class _CourierDestinationDialogState extends State<_CourierDestinationDialog> {
  List<Map<String, dynamic>> _cities = [];
  String? _selectedState;
  String? _selectedCity;
  String? _error;
  bool _isLoading = true;

  List<String> get _availableCities =>
      _cities
          .where((city) => city['state_name'] == _selectedState)
          .map((city) => city['name'] as String)
          .toSet()
          .toList()
        ..sort();

  List<String> get _availableStates =>
      _cities.map((city) => city['state_name'] as String).toSet().toList()
        ..sort();

  @override
  void initState() {
    super.initState();
    _loadCities();
  }

  Future<void> _loadCities() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final cities = await FirestoreService().getCachedCities();
      final validCities = cities.where((city) {
        return city['name'] is String &&
            (city['name'] as String).isNotEmpty &&
            city['state_name'] is String &&
            (city['state_name'] as String).isNotEmpty;
      }).toList();
      if (validCities.isEmpty) {
        throw StateError('No destination cities are available.');
      }

      final initialCity = widget.initialCity?.toLowerCase();
      Map<String, dynamic>? matchedCity;
      if (initialCity != null) {
        for (final city in validCities) {
          if (city['name'].toString().toLowerCase() == initialCity) {
            matchedCity = city;
            break;
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _cities = validCities;
        _selectedCity = matchedCity?['name'] as String?;
        _selectedState = matchedCity?['state_name'] as String?;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Select courier destination'),
      content: SizedBox(
        width: 360,
        child: _isLoading
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CircularProgressIndicator()),
              )
            : _error != null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Unable to load states and cities: $_error'),
                  TextButton(
                    onPressed: _loadCities,
                    child: const Text('Try again'),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _selectedState,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'State',
                      border: OutlineInputBorder(),
                    ),
                    items: _availableStates
                        .map(
                          (state) => DropdownMenuItem(
                            value: state,
                            child: Text(state),
                          ),
                        )
                        .toList(),
                    onChanged: (state) => setState(() {
                      _selectedState = state;
                      _selectedCity = null;
                    }),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    // Rebuilt per state so the previous city is cleared.
                    key: ValueKey(_selectedState),
                    initialValue: _selectedCity,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'City',
                      border: OutlineInputBorder(),
                    ),
                    items: _availableCities
                        .map(
                          (city) =>
                              DropdownMenuItem(value: city, child: Text(city)),
                        )
                        .toList(),
                    onChanged: (city) => setState(() => _selectedCity = city),
                  ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _selectedState == null || _selectedCity == null
              ? null
              : () => Navigator.of(
                  context,
                ).pop({'state': _selectedState!, 'city': _selectedCity!}),
          child: const Text('Create Courier'),
        ),
      ],
    );
  }
}
