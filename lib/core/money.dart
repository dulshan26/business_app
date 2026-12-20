import 'package:intl/intl.dart';

final _format = NumberFormat('#,##0.00');

/// An amount as people read it, such as "Rs. 4,500.00".
String money(double amount) => 'Rs. ${_format.format(amount)}';
