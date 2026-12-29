import 'package:flutter/services.dart';

import 'format.dart';

/// Memberi titik ribuan saat mengetik uang.
class RupiahInputFormatter extends TextInputFormatter {
  const RupiahInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final value = parseRupiah(newValue.text);
    if (value == null) return TextEditingValue.empty;
    if (value > 2000000000) return oldValue;
    final text = formatNumber(value);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

TextInputFormatter decimalInputFormatter(int decimals) =>
    TextInputFormatter.withFunction(
      (oldValue, newValue) =>
          RegExp('^\\d{0,8}([.,]\\d{0,$decimals})?\$').hasMatch(newValue.text)
          ? newValue
          : oldValue,
    );
