import '../../../models/domain.dart';

DateTime? meetingTime(Entry request, String field) {
  final value = request.fields[field];
  return value is int ? DateTime.fromMillisecondsSinceEpoch(value) : null;
}

List<String> meetingActions(Entry request, Member member) {
  if (request.kind != Kind.meetingRequest || !request.visible(member)) {
    return [];
  }
  if (member.role.reviewsMeetings && request.status == 'pending') {
    return ['approved', 'changeProposed', 'rejected'];
  }
  if (member.role == Role.client &&
      request.owner == member.uid &&
      request.status == 'changeProposed') {
    return ['approved'];
  }
  return [];
}

Data meetingDecision(
  Entry request,
  Member member,
  String status,
  String note,
  DateTime? proposedTime,
) {
  if (!meetingActions(request, member).contains(status)) {
    throw StateError('conflict');
  }
  final message = note.trim();
  if (message.length > 1000 || (status != 'approved' && message.isEmpty)) {
    throw ArgumentError('reviewNote');
  }
  final date = switch (status) {
    'changeProposed' => proposedTime,
    'approved' => meetingTime(
      request,
      request.status == 'changeProposed' ? 'proposedAt' : 'requestedAt',
    ),
    _ => null,
  };
  if (status == 'changeProposed' &&
      date == meetingTime(request, 'requestedAt')) {
    throw ArgumentError('meetingTime');
  }
  if (status != 'rejected' && (date == null || !date.isAfter(DateTime.now()))) {
    throw ArgumentError('meetingTime');
  }

  return {
    if (member.role.reviewsMeetings) 'reviewNote': message,
    if (status == 'changeProposed') 'proposedAt': date!.millisecondsSinceEpoch,
    if (status == 'approved') 'confirmedAt': date!.millisecondsSinceEpoch,
  };
}
