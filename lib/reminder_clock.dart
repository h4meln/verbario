import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

Future<TimeOfDay?> pickReminderTime(
  BuildContext context,
  TimeOfDay initial, {
  required bool use24Hours,
}) => showTimePicker(
  context: context,
  initialTime: initial,
  helpText: 'Orario del promemoria',
  builder: (context, picker) {
    final content = MediaQuery(
      data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: use24Hours),
      child: picker!,
    );
    if (use24Hours) return content;
    return Localizations.override(
      context: context,
      delegates: const [_TwelveHourDelegate()],
      child: content,
    );
  },
);

// Italian Material strings default to a 24-hour dial even when the OS flag is false.
// Override only the hour format within this picker, keeping its Italian translations.
class _TwelveHourItalian extends MaterialLocalizationIt {
  _TwelveHourItalian()
    : super(
        fullYearFormat: DateFormat.y('it'),
        compactDateFormat: DateFormat.yMd('it'),
        shortDateFormat: DateFormat.yMMMd('it'),
        mediumDateFormat: DateFormat.MMMEd('it'),
        longDateFormat: DateFormat.yMMMMEEEEd('it'),
        yearMonthFormat: DateFormat.yMMMM('it'),
        shortMonthDayFormat: DateFormat.MMMd('it'),
        decimalFormat: NumberFormat.decimalPattern('it'),
        twoDigitZeroPaddedFormat: NumberFormat('00', 'it'),
      );
  @override
  TimeOfDayFormat timeOfDayFormat({bool alwaysUse24HourFormat = false}) =>
      alwaysUse24HourFormat
      ? TimeOfDayFormat.HH_colon_mm
      : TimeOfDayFormat.h_colon_mm_space_a;
}

class _TwelveHourDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _TwelveHourDelegate();
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'it';
  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture(_TwelveHourItalian());
  @override
  bool shouldReload(_TwelveHourDelegate old) => false;
}
