import 'package:flutter/painting.dart';

/// Five decimals are a hundredth of a millimetre.
double shortNumber(double value) => double.parse(value.toStringAsFixed(5));

double numberFrom(Object? json) => (json! as num).toDouble();

String colorToHex(Color color) =>
    '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}'
        .toUpperCase();

Color colorFromHex(String hex) =>
    Color(0xff000000 | int.parse(hex.substring(1), radix: 16));
