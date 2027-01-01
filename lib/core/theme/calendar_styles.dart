import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';

/// Nomes dos dias da semana legíveis nos dois temas. O padrão do
/// `table_calendar` é um cinza fixo, que some no fundo escuro.
DaysOfWeekStyle appDaysOfWeekStyle(ColorScheme colors) {
  final style = TextStyle(color: colors.onSurfaceVariant);
  return DaysOfWeekStyle(weekdayStyle: style, weekendStyle: style);
}

/// Sábado e domingo com a mesma cor dos outros dias.
TextStyle appWeekendTextStyle(ColorScheme colors) =>
    TextStyle(color: colors.onSurface);

/// Dias do mês vizinho: mais apagados, mas ainda legíveis.
TextStyle appOutsideTextStyle(ColorScheme colors) =>
    TextStyle(color: colors.onSurfaceVariant);
