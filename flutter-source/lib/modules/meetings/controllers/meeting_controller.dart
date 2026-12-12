import '../../../controllers/app_controller.dart';
import '../../../models/domain.dart';

class MeetingController {
  const MeetingController();

  Future<void> request(
    Entry project,
    String title,
    DateTime time,
    String note,
  ) async {
    final subject = title.trim();
    if (subject.isEmpty ||
        subject.length > 160 ||
        note.length > 1000 ||
        !time.isAfter(DateTime.now())) {
      throw ArgumentError('meetingRequest');
    }
    await app.create(
      Kind.meetingRequest,
      subject,
      {
        'requestedAt': time.millisecondsSinceEpoch,
        if (note.trim().isNotEmpty) 'notes': note.trim(),
      },
      project.id,
      const [],
    );
  }

  Future<void> respond(
    Entry request,
    String status,
    String note, {
    DateTime? time,
  }) => app.respondToMeeting(request, status, note, proposedTime: time);
}
