class ReminderStrings {
  const ReminderStrings._();

  static const windowOpenedChannelId = 'salah_window_opened';
  static const windowOpenedChannelName = 'Window opened';
  static const windowOpenedChannelDescription =
      'Calm alerts when a prayer window begins.';

  static const endingSoonChannelId = 'salah_ending_soon';
  static const endingSoonChannelName = 'Ending soon';
  static const endingSoonChannelDescription =
      'Gentle reminders before a prayer window closes.';

  static const appTitle = 'Salah & Qada';

  static String windowOpenedTitle(String prayer) => prayer;

  static String windowOpenedBody(String prayer, String untilTime) =>
      '$prayer has started · until $untilTime';

  static String endingSoonTitle(String prayer) => prayer;

  static String endingSoonBody({
    required String prayer,
    required int minutesLeft,
    required String untilTime,
  }) =>
      '$prayer: $minutesLeft minutes left (until $untilTime)';

  static String ishaPastMidnightBody(String untilTime) =>
      'Isha: past midnight · until $untilTime';

  static const permissionExplanation =
      'Allow notifications so Salah & Qada can gently remind you when prayer windows open or are about to end.';

  static const permissionDeniedBanner =
      'Notifications are turned off. Enable them in system settings to receive prayer reminders.';

  static const inexactAlarmNote =
      'Exact timing permission is off, so reminders may arrive a few minutes late.';

  static const batteryHelpTitle = 'Reminders not arriving?';
  static const batteryHelpBody =
      'Some phones pause scheduled reminders when battery optimization is enabled.\n\n'
      'To keep reminders reliable:\n'
      '1. Open App Settings below.\n'
      '2. Tap Battery (or App battery usage).\n'
      '3. Select Unrestricted / Don\'t optimize.\n\n'
      'If exact timing is turned off, also allow "Alarms & reminders" in App Settings.';
}
