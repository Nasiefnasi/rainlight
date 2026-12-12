typedef Data = Map<String, dynamic>;

enum Role {
  superAdmin,
  admin,
  manager,
  teamLeader,
  employee,
  client,
  designer3d,
  graphicDesigner,
  hr,
  sales,
  outsideEmployee,
}

enum Kind {
  project,
  task,
  event,
  meetingRequest,
  artwork,
  printJob,
  milestone,
  checklist,
  file,
  message,
  announcement,
  attendance,
  leave,
  report,
  contact,
  clientContact,
  department,
  expense,
  invoice,
  equipment,
  supplier,
  purchase,
  notification,
}

enum InputType { text, multiline, date, number, money, person, project, time }

class Label {
  final String en, ar;
  const Label(this.en, this.ar);
  String inLanguage(bool arabic) => arabic ? ar : en;
}

extension RoleRights on Role {
  bool get adminAccess => this == Role.admin || this == Role.superAdmin;
  bool get manages => adminAccess || this == Role.manager;
  bool get leads => manages || this == Role.teamLeader;
  bool get canUploadDesignPhoto =>
      this == Role.graphicDesigner ||
      this == Role.designer3d ||
      this == Role.teamLeader;
  bool get reviewsMeetings =>
      this == Role.manager || this == Role.teamLeader || this == Role.hr;
  Label get label => const {
    Role.superAdmin: Label('Super Admin', 'مسؤول النظام الأعلى'),
    Role.admin: Label('Admin', 'مسؤول النظام'),
    Role.manager: Label('Manager', 'مدير المشاريع'),
    Role.teamLeader: Label('Team Leader', 'قائد الفريق'),
    Role.employee: Label('Employee', 'موظف'),
    Role.client: Label('Client', 'عميل'),
    Role.designer3d: Label('3D Designer', 'مصمم ثلاثي الأبعاد'),
    Role.graphicDesigner: Label(
      'Graphic Designer / Branding',
      'التصميم الجرافيكي والهوية',
    ),
    Role.sales: Label('Sales Team', 'فريق المبيعات'),
    Role.hr: Label('Human Resources', 'الموارد البشرية'),
    Role.outsideEmployee: Label('Outside Employee', 'موظف خارجي'),
  }[this]!;
  bool sees(Kind k) {
    if (k == Kind.clientContact) return manages;
    if (k == Kind.meetingRequest) return this == Role.client || reviewsMeetings;
    if (this == Role.outsideEmployee) return k == Kind.task || k == Kind.event;
    if (this == Role.client) {
      return [
        Kind.project,
        Kind.event,
        Kind.artwork,
        Kind.milestone,
        Kind.file,
        Kind.message,
        Kind.notification,
      ].contains(k);
    }
    if ([
      Kind.expense,
      Kind.invoice,
      Kind.purchase,
      Kind.supplier,
    ].contains(k)) {
      return adminAccess;
    }
    return true;
  }

  bool creates(Kind k) {
    if (k == Kind.clientContact) return manages;
    if (k == Kind.meetingRequest) return this == Role.client;
    if (this == Role.outsideEmployee || !sees(k)) return false;
    if (k == Kind.leave) return !manages;
    if ([Kind.message, Kind.report, Kind.attendance].contains(k)) {
      return true;
    }
    if (this == Role.client || k == Kind.notification) return false;
    if ([Kind.project, Kind.event, Kind.announcement].contains(k)) {
      return manages;
    }
    if ([Kind.contact, Kind.department].contains(k)) return adminAccess;
    if ([Kind.artwork, Kind.file].contains(k)) return true;
    return leads;
  }
}

class Member {
  final String uid, org, name, email, department;
  final Role role;
  const Member({
    required this.uid,
    required this.org,
    required this.name,
    required this.email,
    required this.role,
    this.department = '',
  });
  factory Member.from(String uid, String org, Data d) => Member(
    uid: uid,
    org: org,
    name: d['name'] as String,
    email: d['email'] as String? ?? '',
    role: Role.values.byName(d['role'] as String),
    department: d['department'] as String? ?? '',
  );
  Data get json => {
    'name': name,
    'email': email,
    'role': role.name,
    'department': department,
  };
}

class Entry {
  final String id, title, owner, projectId, status;
  final Kind kind;
  final List<String> readers, assignees;
  final Data fields;
  final DateTime created, updated;
  final int revision;
  const Entry({
    required this.id,
    required this.kind,
    required this.title,
    required this.owner,
    required this.projectId,
    required this.status,
    required this.readers,
    required this.assignees,
    required this.fields,
    required this.created,
    required this.updated,
    this.revision = 1,
  });
  Data get json => {
    'kind': kind.name,
    'title': title,
    'owner': owner,
    'projectId': projectId,
    'status': status,
    'readers': readers,
    'assignees': assignees,
    'fields': fields,
    'created': created.toUtc().toIso8601String(),
    'updated': updated.toUtc().toIso8601String(),
    'revision': revision,
  };
  factory Entry.from(String id, Data d) => Entry(
    id: id,
    kind: Kind.values.byName(d['kind']),
    title: d['title'],
    owner: d['owner'],
    projectId: d['projectId'],
    status: d['status'],
    readers: List<String>.from(d['readers']),
    assignees: List<String>.from(d['assignees']),
    fields: Data.from(d['fields']),
    created: DateTime.parse(d['created']).toLocal(),
    updated: DateTime.parse(d['updated']).toLocal(),
    revision: d['revision'] as int,
  );
  Entry next(String state, Data changes) => Entry.from(id, {
    ...json,
    'status': state,
    'fields': {...fields, ...changes},
    'revision': revision + 1,
    'updated': DateTime.now().toUtc().toIso8601String(),
  });
  bool visible(Member m) {
    if (kind == Kind.clientContact) return m.role.manages;
    if (kind == Kind.meetingRequest) {
      return m.role == Role.client
          ? owner == m.uid
          : m.role.reviewsMeetings &&
                (m.role == Role.hr || readers.contains(m.uid));
    }
    return m.role.sees(kind) &&
        (kind == Kind.leave
            ? m.role.manages || m.uid == owner
            : m.role.adminAccess || readers.contains(m.uid)) &&
        (m.role != Role.client ||
            kind != Kind.artwork ||
            ['clientReview', 'approved', 'revisionRequested'].contains(status));
  }
}

class FieldSpec {
  final String key;
  final Label label;
  final InputType type;
  final bool required;
  const FieldSpec(
    this.key,
    this.label, [
    this.type = InputType.text,
    this.required = false,
  ]);
}

class Module {
  final Kind kind;
  final Label label;
  final List<FieldSpec> fields;
  final List<String> states;
  const Module(this.kind, this.label, this.fields, this.states);
}

const due = FieldSpec(
  'due',
  Label('Due date', 'تاريخ الاستحقاق'),
  InputType.date,
  true,
);
const date = FieldSpec('date', Label('Date', 'التاريخ'), InputType.date, true);
const start = FieldSpec(
  'start',
  Label('Start date', 'تاريخ البدء'),
  InputType.date,
  true,
);
const notes = FieldSpec(
  'notes',
  Label('Description', 'الوصف'),
  InputType.multiline,
);
const money = FieldSpec(
  'amount',
  Label('Amount (AED)', 'المبلغ بالدرهم'),
  InputType.money,
  true,
);
const site = FieldSpec('venue', Label('Venue', 'المكان'), InputType.text, true);
const modules = <Kind, Module>{
  Kind.project: Module(
    Kind.project,
    Label('Projects', 'المشاريع'),
    [
      start,
      due,
      FieldSpec('client', Label('Client', 'العميل')),
      FieldSpec('projectType', Label('Project type', 'نوع المشروع')),
      FieldSpec('projectManager', Label('Project manager', 'مدير المشروع')),
      FieldSpec('departments', Label('Departments', 'الأقسام')),
      FieldSpec(
        'approvedBudget',
        Label('Approved budget (AED)', 'الميزانية المعتمدة (درهم)'),
      ),
      FieldSpec('priority', Label('Priority', 'الأولوية')),
      notes,
    ],
    ['planning', 'active', 'completed'],
  ),
  Kind.task: Module(
    Kind.task,
    Label('Tasks', 'المهام'),
    [due, FieldSpec('priority', Label('Priority', 'الأولوية')), notes],
    ['assigned', 'active', 'review', 'completed'],
  ),
  Kind.event: Module(
    Kind.event,
    Label('Event calendar', 'تقويم الفعاليات'),
    [
      date,
      site,
      FieldSpec('eventType', Label('Event type', 'نوع الفعالية')),
      FieldSpec('time', Label('Call time', 'وقت التجمّع'), InputType.time),
      notes,
    ],
    ['scheduled', 'active', 'completed'],
  ),
  Kind.meetingRequest: Module(
    Kind.meetingRequest,
    Label('Meeting requests', 'طلبات الاجتماعات'),
    [],
    ['pending', 'changeProposed', 'approved', 'rejected'],
  ),
  Kind.artwork: Module(
    Kind.artwork,
    Label('Artwork approvals', 'اعتمادات التصاميم'),
    [
      FieldSpec('version', Label('Version', 'الإصدار'), InputType.number, true),
      FieldSpec('priority', Label('Priority', 'الأولوية')),
      FieldSpec('dimensions', Label('Dimensions', 'الأبعاد')),
      FieldSpec('due', Label('Deadline', 'الموعد النهائي'), InputType.date),
      FieldSpec('time', Label('Deadline time', 'وقت التسليم'), InputType.time),
      notes,
    ],
    [
      'draft',
      'internalReview',
      'clientReview',
      'approved',
      'revisionRequested',
    ],
  ),
  Kind.printJob: Module(
    Kind.printJob,
    Label('Print production', 'إنتاج المطبوعات'),
    [
      FieldSpec(
        'width',
        Label('Width (cm)', 'العرض (سم)'),
        InputType.number,
        true,
      ),
      FieldSpec(
        'height',
        Label('Height (cm)', 'الارتفاع (سم)'),
        InputType.number,
        true,
      ),
      FieldSpec(
        'scale',
        Label('Scale denominator (1:n)', 'مقام مقياس الرسم (١:ن)'),
        InputType.number,
        true,
      ),
      FieldSpec('material', Label('Material', 'الخامة')),
      FieldSpec(
        'quantity',
        Label('Quantity', 'الكمية'),
        InputType.number,
        true,
      ),
      FieldSpec(
        'bleed',
        Label('Bleed (cm)', 'هوامش القص (سم)'),
        InputType.number,
      ),
      FieldSpec('finishing', Label('Finishing', 'التشطيب')),
      FieldSpec('machine', Label('Machine', 'الآلة')),
      due,
      notes,
    ],
    ['queued', 'active', 'delivered'],
  ),
  Kind.milestone: Module(
    Kind.milestone,
    Label('Timeline', 'الجدول الزمني'),
    [due, notes],
    ['scheduled', 'completed'],
  ),
  Kind.checklist: Module(
    Kind.checklist,
    Label('Site checklist', 'قائمة فحص الموقع'),
    [date, notes],
    ['open', 'verified'],
  ),
  Kind.file: Module(
    Kind.file,
    Label('Project files', 'ملفات المشروع'),
    [notes],
    ['published'],
  ),
  Kind.message: Module(
    Kind.message,
    Label('Conversations', 'المحادثات'),
    [notes],
    ['published'],
  ),
  Kind.announcement: Module(
    Kind.announcement,
    Label('Announcements', 'الإعلانات'),
    [notes],
    ['published'],
  ),
  Kind.attendance: Module(Kind.attendance, Label('Attendance', 'الحضور'), [], [
    'checkedIn',
    'checkedOut',
  ]),
  Kind.leave: Module(
    Kind.leave,
    Label('Leave', 'الإجازات'),
    [
      FieldSpec(
        'leaveType',
        Label('Leave type', 'نوع الإجازة'),
        InputType.text,
      ),
      start,
      FieldSpec(
        'due',
        Label('End date', 'تاريخ الانتهاء'),
        InputType.date,
        true,
      ),
      FieldSpec(
        'workingDays',
        Label('Working days', 'أيام العمل'),
        InputType.number,
      ),
      FieldSpec(
        'workingHours',
        Label('Working hours', 'ساعات العمل'),
        InputType.number,
      ),
      FieldSpec('cover', Label('Cover', 'البديل'), InputType.text),
      FieldSpec('reason', Label('Reason', 'السبب'), InputType.multiline, true),
    ],
    ['pending', 'approved', 'rejected'],
  ),
  Kind.report: Module(
    Kind.report,
    Label('Daily reports', 'التقارير اليومية'),
    [
      date,
      FieldSpec(
        'hours',
        Label('Hours worked', 'ساعات العمل'),
        InputType.number,
        true,
      ),
      FieldSpec(
        'completedWork',
        Label('Completed work', 'الأعمال المنجزة'),
        InputType.multiline,
        true,
      ),
      FieldSpec('blockers', Label('Blockers', 'العوائق'), InputType.multiline),
    ],
    ['submitted'],
  ),
  Kind.clientContact: Module(
    Kind.clientContact,
    Label('Client contacts', 'جهات اتصال العملاء'),
    [
      FieldSpec('company', Label('Company', 'الشركة')),
      FieldSpec('email', Label('Email', 'البريد الإلكتروني')),
      FieldSpec('phone', Label('Phone', 'رقم الهاتف')),
    ],
    ['active'],
  ),
  Kind.contact: Module(
    Kind.contact,
    Label('Contacts', 'جهات الاتصال'),
    [
      FieldSpec('email', Label('Email', 'البريد الإلكتروني')),
      FieldSpec('phone', Label('Phone', 'رقم الهاتف')),
      FieldSpec('contactLink', Label('Contact link', 'رابط الاتصال')),
      FieldSpec('photoLink', Label('Portrait link', 'رابط الصورة')),
      FieldSpec('rank', Label('Rank', 'الرتبة')),
      notes,
    ],
    ['active'],
  ),
  Kind.department: Module(
    Kind.department,
    Label('Departments', 'الأقسام'),
    [notes],
    ['active'],
  ),
  Kind.expense: Module(
    Kind.expense,
    Label('Expenses', 'المصروفات'),
    [date, money, notes],
    ['pending', 'approved', 'rejected'],
  ),
  Kind.invoice: Module(
    Kind.invoice,
    Label('Invoices', 'الفواتير'),
    [due, money, notes],
    ['draft', 'issued', 'paid'],
  ),
  Kind.equipment: Module(
    Kind.equipment,
    Label('Equipment', 'المعدات'),
    [
      FieldSpec('serial', Label('Asset tag', 'معرّف المعدة')),
      FieldSpec(
        'quantity',
        Label('Quantity', 'الكمية'),
        InputType.number,
        true,
      ),
      notes,
    ],
    ['available', 'issued', 'returned'],
  ),
  Kind.supplier: Module(
    Kind.supplier,
    Label('Suppliers', 'الموردون'),
    [FieldSpec('phone', Label('Phone', 'رقم الهاتف')), notes],
    ['active'],
  ),
  Kind.purchase: Module(
    Kind.purchase,
    Label('Purchase requests', 'طلبات الشراء'),
    [due, money, notes],
    ['pending', 'approved', 'ordered', 'delivered'],
  ),
  Kind.notification: Module(
    Kind.notification,
    Label('Notifications', 'الإشعارات'),
    [notes],
    ['unread', 'read'],
  ),
};
const states = <String, Label>{
  'planning': Label('Planning', 'التخطيط'),
  'active': Label('In progress', 'قيد التنفيذ'),
  'completed': Label('Completed', 'مكتمل'),
  'assigned': Label('Assigned', 'مسندة'),
  'review': Label('In review', 'قيد المراجعة'),
  'scheduled': Label('Scheduled', 'مجدول'),
  'draft': Label('Draft', 'مسودة'),
  'internalReview': Label('Internal review', 'مراجعة داخلية'),
  'clientReview': Label('Client review', 'مراجعة العميل'),
  'approved': Label('Approved', 'معتمد'),
  'revisionRequested': Label('Revision requested', 'طُلب تعديل'),
  'queued': Label('Queued', 'في الانتظار'),
  'delivered': Label('Delivered', 'تم التسليم'),
  'open': Label('Open', 'مفتوح'),
  'verified': Label('Verified', 'تم التحقق'),
  'published': Label('Published', 'منشور'),
  'checkedIn': Label('Checked in', 'تم تسجيل الحضور'),
  'checkedOut': Label('Checked out', 'تم تسجيل الانصراف'),
  'pending': Label('Pending', 'قيد الانتظار'),
  'changeProposed': Label('New time proposed', 'تم اقتراح وقت جديد'),
  'rejected': Label('Rejected', 'مرفوض'),
  'submitted': Label('Submitted', 'تم الإرسال'),
  'issued': Label('Issued', 'تم الإصدار'),
  'paid': Label('Paid', 'مدفوع'),
  'available': Label('Available', 'متاح'),
  'returned': Label('Returned', 'تم الإرجاع'),
  'ordered': Label('Ordered', 'تم الطلب'),
  'unread': Label('Unread', 'غير مقروء'),
  'read': Label('Read', 'مقروء'),
};
List<String> actionsFor(Entry e, Member m) {
  if (!e.visible(m) || e.kind == Kind.meetingRequest) return [];
  if (e.kind == Kind.artwork) {
    if (e.status == 'clientReview' && m.role == Role.client) {
      return ['approved', 'revisionRequested'];
    }
    if (e.status == 'internalReview' && m.role.manages) {
      return ['clientReview', 'revisionRequested'];
    }
    if (['draft', 'revisionRequested'].contains(e.status) &&
        m.role != Role.client &&
        (m.role.leads || m.uid == e.owner)) {
      return ['internalReview'];
    }
    return [];
  }
  if (e.kind == Kind.leave || e.kind == Kind.expense) {
    if (e.kind == Kind.leave &&
        e.status == 'rejected' &&
        m.role == Role.admin &&
        m.uid != e.owner) {
      return ['approved'];
    }
    return m.role.manages && m.uid != e.owner && e.status == 'pending'
        ? ['approved', 'rejected']
        : [];
  }
  if (e.kind == Kind.attendance) {
    return e.owner == m.uid && e.status == 'checkedIn' ? ['checkedOut'] : [];
  }
  if (e.kind == Kind.notification) {
    return e.owner == m.uid && e.status == 'unread' ? ['read'] : [];
  }
  if (m.role == Role.client ||
      !(m.role.leads || e.owner == m.uid || e.assignees.contains(m.uid))) {
    return [];
  }
  final flow = modules[e.kind]!.states, index = flow.indexOf(e.status);
  return index >= 0 && index + 1 < flow.length ? [flow[index + 1]] : [];
}
