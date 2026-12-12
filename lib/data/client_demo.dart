import '../models/domain.dart';

List<Entry> demoClientPortfolio() {
  final now = DateTime.now();
  const readers = ['client', 'manager'];
  Entry sample(
    String id,
    Kind kind,
    String title,
    String project,
    String status,
    DateTime date,
    Data fields,
  ) => Entry(
    id: id,
    kind: kind,
    title: title,
    owner: 'manager',
    projectId: project,
    status: status,
    readers: readers,
    assignees: const [],
    fields: fields,
    created: date,
    updated: date,
  );

  final meeting = now.add(const Duration(days: 2));
  final meetingDate = meeting.toIso8601String().split('T').first;
  return [
    sample(
      'client-portfolio-meeting',
      Kind.event,
      'Client design walkthrough',
      'forum',
      'scheduled',
      now,
      {
        'eventType': 'meeting',
        'date': meetingDate,
        'time': '11:00',
        'venue': 'Design studio',
        'titleAr': 'اجتماع لمراجعة التصميم',
      },
    ),
    for (final (id, title, arabic, type, photo, days, stars) in const [
      (
        'harbour-launch',
        'Harbour House Launch',
        'إطلاق هاربور هاوس',
        'Brand launch',
        'forum',
        14,
        5,
      ),
      (
        'winter-market',
        'Winter Makers Market',
        'سوق صنّاع الشتاء',
        'Exhibition',
        'pavilion',
        28,
        4,
      ),
    ]) ...[
      sample(
        id,
        Kind.project,
        title,
        '',
        'completed',
        now.subtract(Duration(days: days)),
        {
          'titleAr': arabic,
          'projectType': type,
          'photo': photo,
          'clientReview.client': {
            'approvedAt': now
                .subtract(Duration(days: days))
                .toUtc()
                .toIso8601String(),
            'rating': stars,
            'comment': stars == 5
                ? 'The stage and branding were exactly what we wanted.'
                : 'The event signage was easy to follow.',
          },
        },
      ),
      sample(
        '$id-photo',
        Kind.event,
        title,
        id,
        'completed',
        now.subtract(Duration(days: days)),
        {'photo': photo, 'titleAr': arabic},
      ),
    ],
  ];
}
