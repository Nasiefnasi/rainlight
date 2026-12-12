import 'package:flutter/material.dart';

import '../../../controllers/app_controller.dart';
import '../../../models/domain.dart';
import '../../../views/style.dart';

String meetingSlot(BuildContext context, DateTime time) =>
    '${dateFmt(time)} · ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(time))} ${time.timeZoneName}';

Future<DateTime?> pickMeetingSlot(
  BuildContext context, {
  DateTime? initial,
}) async {
  final now = DateTime.now();
  final starting = initial != null && initial.isAfter(now) ? initial : now;
  final date = await showDatePicker(
    context: context,
    firstDate: DateUtils.dateOnly(now),
    initialDate: starting,
    lastDate: DateTime(now.year + 5, 12, 31),
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(starting),
  );
  return time == null
      ? null
      : DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

class MeetingStatus extends StatelessWidget {
  const MeetingStatus(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final (text, background, ink) = switch (status) {
      'approved' => (
        tr2('Confirmed', 'مؤكد'),
        const Color(0xffdff3e7),
        const Color(0xff14532d),
      ),
      'rejected' => (
        tr2('Unavailable', 'غير متاح'),
        const Color(0xfffce3e3),
        const Color(0xff8a1c1c),
      ),
      'changeProposed' => (
        tr2('New time proposed', 'تم اقتراح وقت جديد'),
        const Color(0xffffefcc),
        const Color(0xff704607),
      ),
      _ => (label(states['pending']!), const Color(0xffe6edf5), navy),
    };
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: background,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        child: Text(
          text,
          style: TextStyle(
            color: ink,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
