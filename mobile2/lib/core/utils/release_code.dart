import 'dart:math' as math;

import 'package:flutter/services.dart';

const releaseCodeLength = 9;
const _groupLength = 3;

String cleanReleaseCode(String value) => value.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');

/// Diz o que há de errado antes de enviar: cada código recusado pela API conta para o bloqueio do aparelho.
String? releaseCodeProblem(String value) {
  final code = cleanReleaseCode(value);
  if (code.isEmpty) {
    return 'Digite o código de liberação.';
  }
  if (code.length != releaseCodeLength) {
    return 'O código tem $releaseCodeLength letras e números.';
  }
  if (RegExp('[01ILO]').hasMatch(code)) {
    return 'O código não usa 0, 1, I, L nem O. Confira no site.';
  }
  return null;
}

/// Mostra o código em grupos de três, como ele aparece no site.
class ReleaseCodeFormatter extends TextInputFormatter {
  const ReleaseCodeFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final all = cleanReleaseCode(newValue.text);
    final code = all.substring(0, math.min(all.length, releaseCodeLength));
    final end = newValue.selection.end;
    final typed = end < 0 ? code.length : cleanReleaseCode(newValue.text.substring(0, end)).length;
    final before = math.min(typed, code.length);
    final text = _grouped(code);
    final offset = before == 0 ? 0 : before + (before - 1) ~/ _groupLength;
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: offset));
  }

  String _grouped(String code) {
    return [
      for (var start = 0; start < code.length; start += _groupLength)
        code.substring(start, math.min(start + _groupLength, code.length)),
    ].join(' ');
  }
}
