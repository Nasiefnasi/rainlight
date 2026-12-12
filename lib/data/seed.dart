import '../models/domain.dart';

final demoTeam = [
  for (final role in Role.values)
    Member(
      uid: role.name,
      org: 'rainlight',
      name: [
        'Mr. Khalid',
        'Adam Malik',
        'Sara Ahmed',
        'Omar Ali',
        'Lina Saleh',
        'Maya Nasser',
        'Rayan',
        'Lina Mansour',
        'Hana Omar',
        'Amir Noor',
        'Ali Salem',
      ][role.index],
      email: '${role.name}@rainlight.example',
      role: role,
      department: [
        'Operations',
        'Operations',
        'Projects',
        'Production',
        'Studio',
        '',
        '3D Studio',
        'Branding',
        'Human Resources',
        'Sales',
        'Event crew',
      ][role.index],
    ),
];

List<Entry> demoLeaveRequests(DateTime now) {
  String day(int offset) =>
      now.add(Duration(days: offset)).toIso8601String().split('T').first;
  return [
    for (final (role, start, reason, reasonAr) in [
      (Role.designer3d, 5, 'Personal appointment.', 'موعد شخصي.'),
      (Role.graphicDesigner, 8, 'Family commitment.', 'التزام عائلي.'),
      (Role.sales, 11, 'Planned annual leave.', 'إجازة سنوية مخططة.'),
      (Role.employee, 1, 'Personal commitment.', 'التزام شخصي.'),
      (Role.teamLeader, 2, 'Family commitments.', 'التزامات عائلية.'),
      (Role.hr, 3, 'Planned time off.', 'إجازة مخططة.'),
    ])
      Entry(
        id: 'sample-leave-${role.name}',
        kind: Kind.leave,
        title: 'Leave application',
        owner: role.name,
        projectId: '',
        status: 'pending',
        readers: [role.name],
        assignees: const [],
        fields: {
          'titleAr': 'طلب إجازة',
          'start': day(start),
          'due': day(start + 1),
          'leaveType': role == Role.designer3d
              ? 'Personal leave'
              : 'Annual leave',
          'leaveTypeAr': role == Role.designer3d
              ? 'إجازة شخصية'
              : 'إجازة سنوية',
          'workingDays': 2,
          'cover': role == Role.graphicDesigner ? 'Raya Saleh' : 'Sara Ahmed',
          'reason': role == Role.graphicDesigner
              ? 'Family visit. Project handover is complete.'
              : reason,
          'reasonAr': role == Role.graphicDesigner
              ? 'زيارة عائلية. اكتمل تسليم المشروع.'
              : reasonAr,
          if (role == Role.graphicDesigner) ...{
            'managerComment': 'Coverage confirmed.',
            'managerCommentAr': 'تم تأكيد التغطية.',
          },
        },
        created: now.subtract(Duration(minutes: start)),
        updated: now.subtract(Duration(minutes: start)),
      ),
  ];
}

List<Entry> demoRecords() {
  final now = DateTime.now();
  String day(int offset) =>
      now.add(Duration(days: offset)).toIso8601String().split('T').first;
  final rows = <Entry>[];
  void add(
    Kind kind,
    String id,
    String en,
    String ar,
    String status,
    Data fields, {
    String owner = 'manager',
    List<String> team = const ['manager', 'teamLeader', 'employee'],
    String project = 'forum',
  }) {
    rows.add(
      Entry(
        id: id,
        kind: kind,
        title: en,
        owner: owner,
        projectId: project,
        status: status,
        readers: {...team, owner}.toList(),
        assignees: team,
        fields: {'titleAr': ar, ...fields},
        created: now,
        updated: now,
      ),
    );
  }

  const public = ['manager', 'teamLeader', 'employee', 'client'];
  add(
    Kind.project,
    'forum',
    'Future Forum',
    'منتدى المستقبل',
    'active',
    {
      'start': day(-8),
      'due': day(8),
      'client': 'Meridian Group',
      'notes': 'Two days of talks, exhibitions and live production.',
      'notesAr': 'يومان من الجلسات والمعارض والإنتاج الحي.',
    },
    project: '',
    team: [...public, 'graphicDesigner'],
  );
  add(
    Kind.event,
    'keynote',
    'Future Forum opening',
    'افتتاح منتدى المستقبل',
    'scheduled',
    {
      'date': day(1),
      'venue': 'Dubai Exhibition Centre',
      'venueAr': 'مركز دبي للمعارض',
      'time': '09:00',
      'photo': 'forum',
    },
    team: public,
  );
  add(
    Kind.milestone,
    'handover',
    'Venue handover',
    'تسليم الموقع',
    'scheduled',
    {'due': day(1)},
    team: public,
  );
  add(
    Kind.task,
    'lights',
    'Check the lighting cues',
    'مراجعة إشارات الإضاءة',
    'assigned',
    {'due': day(0), 'priority': 'High', 'priorityAr': 'عالية'},
  );
  add(
    Kind.task,
    'entry',
    'Install the entrance signage',
    'تركيب لافتات المدخل',
    'active',
    {'due': day(2)},
  );
  add(
    Kind.artwork,
    'identity',
    'Entrance artwork · v1',
    'تصميم المدخل · الإصدار الأول',
    'clientReview',
    {'version': '1', 'priority': 'High', 'due': day(1), 'time': '14:00'},
    team: [...public, 'graphicDesigner'],
  );
  add(Kind.printJob, 'signs', 'Welcome panels', 'لوحات الترحيب', 'queued', {
    'width': '240',
    'height': '120',
    'scale': '10',
    'material': 'Vinyl',
    'materialAr': 'فينيل',
    'quantity': '3',
    'due': day(1),
  });
  add(
    Kind.checklist,
    'sound',
    'Stage sound check',
    'اختبار صوت المسرح',
    'open',
    {'date': day(1)},
  );
  add(
    Kind.announcement,
    'brief',
    'Crew briefing',
    'إحاطة فريق العمل',
    'published',
    {
      'notes': 'Meet backstage at 08:00.',
      'notesAr': 'التجمع خلف المسرح الساعة الثامنة صباحًا.',
    },
  );
  add(
    Kind.message,
    'hello',
    'Venue access confirmed',
    'تم تأكيد دخول الموقع',
    'published',
    {
      'notes': 'The loading bay opens at 07:30.',
      'notesAr': 'تفتح منطقة التحميل الساعة السابعة والنصف صباحًا.',
    },
    team: public,
  );
  add(
    Kind.equipment,
    'console',
    'Lighting console',
    'وحدة التحكم بالإضاءة',
    'available',
    {'quantity': '1', 'serial': 'RL-008'},
  );
  add(
    Kind.expense,
    'transport',
    'Crew transport',
    'نقل الطاقم',
    'pending',
    {'date': day(0), 'amount': '480'},
    owner: 'admin',
    team: ['superAdmin', 'admin'],
    project: '',
  );
  for (final person in demoTeam) {
    add(
      Kind.notification,
      'notice-${person.uid}',
      'Welcome to Rainlight',
      'مرحبًا بك في رين لايت',
      'unread',
      {'notes': 'Your workspace is ready.', 'notesAr': 'مساحة عملك جاهزة.'},
      owner: person.uid,
      team: [person.uid],
      project: '',
    );
  }
  return rows;
}

List<Entry> demoDeliveryRecords(DateTime today) {
  const counts = [2, 3, 4, 5, 6, 8];
  final friday = DateTime(
    today.year,
    today.month,
    today.day + (DateTime.friday - today.weekday + 7) % 7,
  );
  return [
    for (var week = 0; week < counts.length; week++)
      for (var project = 1; project <= counts[week]; project++)
        _demoDelivery(today, friday, week, project),
  ];
}

Entry _demoDelivery(DateTime today, DateTime friday, int week, int project) {
  final end = DateTime(friday.year, friday.month, friday.day - (5 - week) * 7);
  final completed = end.isAfter(today)
      ? DateTime(today.year, today.month, today.day)
      : end;
  final number = week * 10 + project;
  return Entry(
    id: 'demo-delivery-$week-$project',
    kind: Kind.project,
    title: 'Demo · Event project $number',
    owner: 'superAdmin',
    projectId: '',
    status: 'completed',
    readers: const ['superAdmin'],
    assignees: const [],
    fields: {'titleAr': 'تجريبي · مشروع فعالية $number', 'demoDelivery': true},
    created: DateTime(completed.year, completed.month, completed.day - 14),
    updated: completed,
  );
}
