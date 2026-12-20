import 'package:flutter/services.dart';

/// A Sri Lankan number as 0771234567, or null when it is not one.
String? normalPhone(String entered) {
  final digits = entered.replaceAll(RegExp(r'[\s-]'), '');
  final phone = digits.startsWith('+94')
      ? '0${digits.substring(3)}'
      : digits.startsWith('94')
      ? '0${digits.substring(2)}'
      : digits;
  return RegExp(r'^0\d{9}$').hasMatch(phone) ? phone : null;
}

/// Lets a number be typed or pasted in any usual way, like +94 77 123 4567.
/// Use [normalPhone] before saving it.
final phoneFormatters = <TextInputFormatter>[
  FilteringTextInputFormatter.allow(RegExp(r'[0-9+ -]')),
  LengthLimitingTextInputFormatter(16),
];
