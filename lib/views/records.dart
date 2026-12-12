import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import '../controllers/app_controller.dart';
import '../data/workspace.dart';
import '../models/domain.dart';
import '../models/project_workflow.dart';
import '../modules/meetings/views/meeting_queue_view.dart';
import '../modules/home/models/directory_model.dart';
import 'session.dart';
import 'style.dart';

part 'projects.dart';
part 'project_overview.dart';
part 'project_sections.dart';
part 'project_workflow.dart';
part 'print_production_details.dart';
part 'project_client_sheet.dart';
part 'leave_review.dart';
part 'admin_records.dart';

void openRecord(Entry e) => Get.to(
  () => e.kind == Kind.meetingRequest
      ? MeetingRequestView(e.id)
      : e.kind == Kind.project
      ? _ProjectOverview(e.id)
      : e.kind == Kind.printJob
      ? _PrintProductionDetails(e.id)
      : app.me.value?.role == Role.admin &&
            e.kind == Kind.artwork &&
            e.status == 'internalReview'
      ? _AdminArtworkReview(e.id)
      : app.me.value?.role == Role.admin &&
            (e.kind == Kind.task || e.kind == Kind.event) &&
            app.of(Kind.project).any((project) => project.id == e.projectId)
      ? _ProjectEntryPage(
          app
              .of(Kind.project)
              .firstWhere((project) => project.id == e.projectId),
          e.id,
        )
      : DetailView(e.id),
  preventDuplicates: false,
);
void openList(
  Kind k, {
  String? project,
  ProjectBucket initialProjectBucket = ProjectBucket.active,
}) => Get.to(
  () => k == Kind.meetingRequest
      ? const MeetingQueueView()
      : k == Kind.printJob
      ? _PrintingJobs(projectId: project)
      : k == Kind.leave && project == null && app.me.value?.role == Role.admin
      ? const _AdminLeaveQueue()
      : k == Kind.project && project == null
      ? _ProjectsView(initialBucket: initialProjectBucket)
      : app.me.value?.role == Role.admin &&
            const {
              Kind.announcement,
              Kind.task,
              Kind.event,
              Kind.artwork,
              Kind.checklist,
            }.contains(k)
      ? _AdminRecords(kind: k, projectId: project)
      : RecordsView(kind: k, project: project),
  preventDuplicates: false,
);

class RecordTile extends StatelessWidget {
  final Entry entry;
  const RecordTile(this.entry, {super.key});
  @override
  Widget build(BuildContext c) {
    final e = entry;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        tap: () => openRecord(e),
        padding: const EdgeInsets.all(13),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: const Color(0xffdcebf0),
              foregroundColor: navy,
              child: Icon(iconFor(e.kind), size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titleOf(e),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    [
                      label(modules[e.kind]!.label),
                      if (e.fields['due'] != null || e.fields['date'] != null)
                        displayValue(
                          e.fields['due'] ?? e.fields['date'],
                          InputType.date,
                        ),
                    ].join(' · '),
                    style: Theme.of(c).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 104),
              child: e.kind == Kind.project
                  ? ProjectStatusBadge(
                      projectBucket(
                        e,
                        linkedWorkStarted: app.records.any(
                          (row) =>
                              row.projectId == e.id && projectWorkStarted(row),
                        ),
                      ),
                    )
                  : StateBadge(e.status, leave: e.kind == Kind.leave),
            ),
          ],
        ),
      ),
    );
  }
}

String displayValue(dynamic value, InputType type) {
  final str = value?.toString() ?? '';
  if (type == InputType.date) {
    final d = DateTime.tryParse(str);
    if (d != null) return dateFmt(d);
  }
  if (type == InputType.money) {
    final n = num.tryParse(str);
    if (n != null) return '${numberFmt(n)} ${tr2("AED", "د.إ")}';
  }
  return str;
}

String leaveListTitle(Role role) => role.manages
    ? tr2('Leave approvals', 'موافقات الإجازة')
    : tr2('My leave', 'إجازاتي');

bool leaveNotificationVisible(Entry entry, Member viewer) =>
    entry.kind == Kind.leave &&
    (viewer.role.manages
        ? entry.status == 'pending' && entry.owner != viewer.uid
        : entry.owner == viewer.uid && entry.status != 'pending');

class _LeaveTile extends StatelessWidget {
  final Entry entry;
  final bool notification;
  const _LeaveTile(this.entry, {this.notification = false});

  @override
  Widget build(BuildContext context) {
    final owner = app.team.firstWhereOrNull(
      (member) => member.uid == entry.owner,
    );
    final name = owner?.name ?? app.person(entry.owner);
    final email = owner?.email.trim().toLowerCase();
    final contact = email == null || email.isEmpty
        ? null
        : app
              .of(Kind.contact)
              .firstWhereOrNull(
                (record) =>
                    record.fields['email']?.toString().trim().toLowerCase() ==
                    email,
              );
    final portrait = Uri.tryParse(
      contact?.fields['photoLink']?.toString() ?? '',
    );
    Uint8List? photo = entry.owner == app.me.value?.uid
        ? app.avatar.value
        : null;
    final savedPhoto = entry.fields['applicantPortrait'];
    if (photo == null && savedPhoto is String && savedPhoto.length <= 50000) {
      try {
        photo = base64Decode(savedPhoto);
      } on FormatException {
        // A malformed legacy portrait falls back to the directory photo or initials.
      }
    }
    final details = [
      if (owner != null && owner.department.isNotEmpty) owner.department,
      if (owner != null) label(owner.role.label),
    ].join(' · ');
    final dates = ['start', 'due']
        .map((key) => displayValue(entry.fields[key], InputType.date))
        .where((value) => value.isNotEmpty)
        .join(' – ');
    final title = !notification
        ? name
        : switch (entry.status) {
            'approved' => tr2('Leave approved', 'تمت الموافقة على الإجازة'),
            'rejected' => tr2('Leave rejected', 'رُفض طلب الإجازة'),
            _ => tr2('New leave application', 'طلب إجازة جديد'),
          };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        tap: () => openRecord(entry),
        padding: const EdgeInsets.all(13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              foregroundImage: photo != null
                  ? MemoryImage(photo)
                  : portrait?.scheme == 'https' && portrait!.host.isNotEmpty
                  ? NetworkImage(portrait.toString())
                  : null,
              child: Text(name.characters.take(1).toString()),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (notification) Text(name),
                  if (details.isNotEmpty) Text(details),
                  if (dates.isNotEmpty) Text(dates),
                  const SizedBox(height: 6),
                  StateBadge(entry.status, leave: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationEnglish extends StatelessWidget {
  const _NotificationEnglish(this.entry);

  final Entry entry;

  @override
  Widget build(BuildContext context) {
    if (!preferences.arabic.value) return const SizedBox.shrink();
    final notes = entry.fields['notes']?.toString().trim() ?? '';
    if (titleOf(entry) == entry.title &&
        fieldText(entry, 'notes').trim() == notes) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'English',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            Text(entry.title),
            if (notes.isNotEmpty) Text(notes, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class RecordsView extends StatefulWidget {
  final Kind? kind;
  final String? project;
  final String? title;
  const RecordsView({super.key, this.kind, this.project, this.title});
  @override
  State<RecordsView> createState() => _RecordsState();
}

class _RecordsState extends State<RecordsView>
    with SingleTickerProviderStateMixin {
  String search = '', state = '';
  DateTime? day;
  bool mine = false;
  AnimationController? _noticeEntrance;
  Animation<double>? _noticeRouteAnimation;
  bool _noticeEntranceStarted = false;

  @override
  void dispose() {
    _noticeRouteAnimation?.removeStatusListener(_startNoticeEntrance);
    _noticeEntrance?.dispose();
    super.dispose();
  }

  void _startNoticeEntrance(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _noticeRouteAnimation?.removeStatusListener(_startNoticeEntrance);
    _noticeRouteAnimation = null;
    _noticeEntrance?.forward();
  }

  Widget _revealNotice(int index, Widget child) {
    final entrance = _noticeEntrance;
    if (entrance == null || MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    final start = math.min(index, 6) * 0.12;
    final progress = entrance.drive(
      CurveTween(curve: Interval(start, start + 0.28, curve: Curves.easeOut)),
    );
    return FadeTransition(
      opacity: progress,
      child: SlideTransition(
        position: progress.drive(
          Tween(begin: const Offset(0, -0.22), end: Offset.zero),
        ),
        child: child,
      ),
    );
  }

  Widget _noticeTile(BuildContext context, Entry entry) {
    final theme = Theme.of(context);
    final unread = entry.status == 'unread';
    final accent = theme.colorScheme.primary;
    final notes = fieldText(entry, 'notes').trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        tap: () => openRecord(entry),
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: unread ? 0.12 : 0.06),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                unread
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_none,
                color: accent,
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titleOf(entry),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  if (notes.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(notes, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                  const SizedBox(height: 5),
                  Text(
                    dateFmt(entry.created),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (unread)
              Semantics(
                label: label(states['unread']!),
                child: Icon(Icons.circle, size: 8, color: accent),
              )
            else
              Icon(Icons.chevron_right, size: 18, color: accent),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) => Obx(() {
    final k = widget.kind, m = app.me.value;
    if (m == null) return const SizedBox();
    final query = search.toLowerCase().trim();
    final rows = app.records
        .where(
          (e) =>
              (k == null || k == e.kind) &&
              (widget.project == null || widget.project == e.projectId) &&
              (state.isEmpty || e.status == state) &&
              (!mine || e.assignees.contains(m.uid)) &&
              (day == null ||
                  e.fields['date'] ==
                      day!.toIso8601String().split('T').first) &&
              (query.isEmpty ||
                  [
                    titleOf(e),
                    e.title,
                    fieldText(e, 'notes'),
                    if (e.kind == Kind.notification) e.fields['notes'],
                    e.id,
                  ].join(' ').toLowerCase().contains(query)),
        )
        .toList();
    if (k == Kind.event || k == Kind.milestone) {
      rows.sort(
        (a, b) => (a.fields['date'] ?? a.fields['due'] ?? '')
            .toString()
            .compareTo((b.fields['date'] ?? b.fields['due'] ?? '').toString()),
      );
    }
    final leaveNotices = k == Kind.notification
        ? app
              .of(Kind.leave)
              .where((entry) => leaveNotificationVisible(entry, m))
              .toList()
        : <Entry>[];
    final isNotifications = k == Kind.notification;
    if (isNotifications &&
        !_noticeEntranceStarted &&
        (rows.isNotEmpty || leaveNotices.isNotEmpty)) {
      _noticeEntranceStarted = true;
      if (!MediaQuery.disableAnimationsOf(c)) {
        _noticeEntrance = AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 1150),
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final routeAnimation = ModalRoute.of(context)?.animation;
          if (routeAnimation == null || routeAnimation.isCompleted) {
            _startNoticeEntrance(AnimationStatus.completed);
          } else {
            _noticeRouteAnimation = routeAnimation;
            routeAnimation.addStatusListener(_startNoticeEntrance);
          }
        });
      }
    }
    if (k == Kind.leave) {
      rows.sort((a, b) {
        final byStatus = (a.status == 'pending' ? 0 : 1).compareTo(
          b.status == 'pending' ? 0 : 1,
        );
        return byStatus != 0 ? byStatus : b.updated.compareTo(a.updated);
      });
    }
    return PageFrame(
      widget.title ??
          (k == null
              ? tr2('Search workspace', 'البحث في مساحة العمل')
              : k == Kind.leave
              ? leaveListTitle(m.role)
              : label(modules[k]!.label)),
      ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: [
          TextField(
            onChanged: (v) => setState(() => search = v),
            decoration: rainlightFieldDecoration(
              c,
              null,
              Icons.search,
              hintText: tr2(
                'Search by name or description',
                'ابحث بالاسم أو الوصف',
              ),
            ),
          ),
          if (k != null)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final s in ['', ...modules[k]!.states])
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        end: 6,
                        top: 7,
                        bottom: 8,
                      ),
                      child: ChoiceChip(
                        label: Text(
                          s.isEmpty ? tr2('All', 'الكل') : label(states[s]!),
                        ),
                        selected: state == s,
                        onSelected: (_) => setState(() => state = s),
                      ),
                    ),
                  if (k == Kind.task)
                    FilterChip(
                      label: Text(tr2('Assigned to me', 'المسندة إليّ')),
                      selected: mine,
                      onSelected: (v) => setState(() => mine = v),
                    ),
                ],
              ),
            ),
          if (k == Kind.event)
            Wrap(
              children: [
                TextButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: c,
                      initialDate: day ?? DateTime.now(),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (d != null) setState(() => day = d);
                  },
                  icon: const Icon(Icons.calendar_month),
                  label: Text(
                    day == null
                        ? tr2('Choose date', 'اختيار التاريخ')
                        : dateFmt(day!),
                  ),
                ),
                if (day != null)
                  IconButton(
                    onPressed: () => setState(() => day = null),
                    icon: const Icon(Icons.close),
                    tooltip: tr2('Clear date', 'إزالة التاريخ'),
                  ),
              ],
            ),
          if (k == null && search.isNotEmpty)
            for (final p in app.team.where(
              (m) => m.name.toLowerCase().contains(query),
            ))
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(p.name),
                subtitle: Text(label(p.role.label)),
                onTap: () => Get.to(() => MemberView(p)),
              ),
          if (app.loading.value) const LinearProgressIndicator(),
          if (app.problem.value.isNotEmpty) Text(app.problem.value),
          const SizedBox(height: 6),
          for (final (index, entry) in leaveNotices.indexed)
            _revealNotice(index, _LeaveTile(entry, notification: true)),
          if (rows.isEmpty && leaveNotices.isEmpty)
            Padding(
              padding: const EdgeInsets.all(18),
              child: Text(
                isNotifications && query.isEmpty && state.isEmpty
                    ? tr2('No notifications yet.', 'لا توجد إشعارات بعد.')
                    : k == Kind.leave && query.isEmpty && state.isEmpty
                    ? tr2('No leave requests yet.', 'لا توجد طلبات إجازة بعد.')
                    : tr2('No matching records.', 'لا توجد سجلات مطابقة.'),
              ),
            ),
          for (final (index, e) in rows.indexed)
            if (isNotifications)
              _revealNotice(leaveNotices.length + index, _noticeTile(c, e))
            else if (e.kind == Kind.leave)
              _LeaveTile(e)
            else
              RecordTile(e),
          if (k != null && m.role.creates(k))
            RainlightCreateButton(
              onPressed: () =>
                  Get.to(() => EntryForm(k, project: widget.project)),
              label: k == Kind.leave
                  ? tr2('Apply for leave', 'طلب إجازة')
                  : tr2('Create new', 'إنشاء جديد'),
            ),
        ],
      ),
      actions: k == Kind.notification
          ? [
              TextButton(
                onPressed: () => attempt(() async {
                  for (final e
                      in app
                          .of(Kind.notification)
                          .where((e) => actionsFor(e, m).contains('read'))
                          .toList()) {
                    await app.advance(e, 'read', '');
                  }
                }),
                child: Text(tr2('Read all', 'قراءة الكل')),
              ),
            ]
          : null,
    );
  });
}

class MemberView extends StatelessWidget {
  final Member member;
  const MemberView(this.member, {super.key});
  @override
  Widget build(BuildContext c) => Obx(
    () => PageFrame(
      member.name,
      ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label(member.role.label)),
                Text(member.email),
                if (member.department.isNotEmpty) Text(member.department),
              ],
            ),
          ),
          Heading(tr2('Assigned work', 'الأعمال المسندة')),
          for (final e in app.records.where(
            (r) => r.assignees.contains(member.uid),
          ))
            RecordTile(e),
        ],
      ),
    ),
  );
}

const _mime = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'pdf': 'application/pdf',
};
Future<PlatformFile?> pickAsset({bool allowImages = true}) async {
  final picked = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: allowImages ? _mime.keys.toList() : ['pdf'],
    withData: true,
  );
  final f = picked?.files.single;
  if (f != null &&
      (f.bytes == null ||
          f.size == 0 ||
          f.size > maxAttachment ||
          !_mime.containsKey(f.extension?.toLowerCase()))) {
    throw const FormatException('file');
  }
  return f;
}

class EntryForm extends StatefulWidget {
  final Kind kind;
  final String? project, replyTo;
  final Entry? sourceArtwork;
  const EntryForm(
    this.kind, {
    super.key,
    this.project,
    this.replyTo,
    this.sourceArtwork,
  });
  @override
  State<EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<EntryForm> {
  final key = GlobalKey<FormState>();
  final title = TextEditingController();
  final values = <String, TextEditingController>{};
  final selected = <String>{};
  late String project;
  PlatformFile? asset;
  bool saving = false;
  Entry? pending;
  String projectClientChoice = '';
  String? projectClientContactId;
  String? projectManagerId;
  final recentClientContacts = <String, Entry>{};
  String printArtworkId = '';

  List<FieldSpec> get formFields {
    if (app.me.value?.role == Role.admin) {
      if (widget.kind == Kind.announcement) {
        return const [
          FieldSpec('audience', Label('Audience', 'الجمهور')),
          FieldSpec('priority', Label('Priority', 'الأولوية')),
          FieldSpec(
            'notes',
            Label('Message', 'الرسالة'),
            InputType.multiline,
            true,
          ),
        ];
      }
      if (widget.kind == Kind.task) {
        return const [
          FieldSpec('department', Label('Department', 'القسم')),
          start,
          due,
          FieldSpec('time', Label('Due time', 'وقت التسليم'), InputType.time),
          FieldSpec('priority', Label('Priority', 'الأولوية')),
          FieldSpec(
            'estimate',
            Label('Estimate (hours)', 'المدة المقدرة (ساعات)'),
            InputType.number,
          ),
          FieldSpec(
            'notes',
            Label('Description', 'الوصف'),
            InputType.multiline,
          ),
        ];
      }
    }
    return modules[widget.kind]!.fields;
  }

  @override
  void initState() {
    super.initState();
    project = widget.project ?? '';
    final artwork = widget.sourceArtwork;
    if (artwork != null) {
      title.text =
          '${tr2('Production file', 'ملف الإنتاج')} · ${titleOf(artwork)}';
    }
    if (widget.kind == Kind.leave) {
      title.text = tr2('Leave application', 'طلب إجازة');
    }
    for (final f in formFields) {
      values[f.key] = TextEditingController(
        text: switch (f.key) {
          'version' => '1',
          'priority' when widget.kind == Kind.project => 'Normal',
          _ => '',
        },
      );
    }
  }

  @override
  void dispose() {
    title.dispose();
    for (final v in values.values) {
      v.dispose();
    }
    super.dispose();
  }

  bool get projectAllowed => [
    Kind.task,
    Kind.event,
    Kind.milestone,
    Kind.printJob,
    Kind.artwork,
    Kind.checklist,
    Kind.file,
    Kind.message,
    Kind.report,
    Kind.equipment,
  ].contains(widget.kind);
  bool get attach => [Kind.file, Kind.artwork].contains(widget.kind);
  Future<void> save() async {
    if (saving || !key.currentState!.validate()) return;
    if (widget.sourceArtwork case final artwork?) {
      final current = app
          .of(Kind.artwork)
          .firstWhereOrNull((entry) => entry.id == artwork.id);
      if (current?.status != 'approved' || current?.projectId != project) {
        notice(
          tr2(
            'Client approval is required before uploading a production file.',
            'يلزم اعتماد العميل قبل رفع ملف الإنتاج.',
          ),
        );
        return;
      }
    }
    if (widget.kind == Kind.printJob &&
        printArtworkId.isNotEmpty &&
        !app
            .of(Kind.artwork)
            .any(
              (item) =>
                  item.id == printArtworkId &&
                  item.projectId == project &&
                  item.status == 'approved',
            )) {
      notice(
        tr2(
          'Choose approved artwork from this project.',
          'اختر تصميمًا معتمدًا من هذا المشروع.',
        ),
      );
      return;
    }
    if (attach && asset == null) {
      notice(
        tr2(
          'Choose a PNG, JPG or PDF up to 5 MB.',
          'اختر ملف PNG أو JPG أو PDF بحجم أقصاه ٥ م.ب.',
        ),
      );
      return;
    }
    if (projectAllowed &&
        app.me.value!.role == Role.client &&
        project.isEmpty) {
      notice(tr2('Select a project.', 'اختر مشروعًا.'));
      return;
    }
    final data = <String, dynamic>{
      for (final item in values.entries)
        if (item.value.text.trim().isNotEmpty) item.key: item.value.text.trim(),
      if (widget.replyTo != null) 'replyTo': widget.replyTo,
      if (widget.sourceArtwork case final artwork?)
        'sourceArtworkId': artwork.id,
      if (widget.kind == Kind.project)
        'clientContactId': ?projectClientContactId,
      if (widget.kind == Kind.printJob && printArtworkId.isNotEmpty)
        'sourceArtworkId': printArtworkId,
      if (asset != null) 'filename': asset!.name,
      if (asset != null) 'contentType': _mime[asset!.extension?.toLowerCase()],
    };
    if (data['due'] != null &&
        data['start'] != null &&
        (data['due'] as String).compareTo(data['start']) < 0) {
      notice(
        tr2(
          'The deadline must follow the start date.',
          'يجب أن يكون الموعد النهائي في تاريخ البدء أو بعده.',
        ),
      );
      return;
    }
    setState(() => saving = true);
    try {
      final e =
          pending ??
          await app.create(
            widget.kind,
            title.text.trim(),
            data,
            project,
            selected.toList(),
          );
      pending = e;
      if (asset != null) {
        await app.upload(e, asset!.bytes!, data['contentType']);
      }
      if (mounted) {
        Navigator.of(context).pop(widget.kind == Kind.project ? e : null);
        notice(tr2('Saved', 'تم الحفظ'));
      }
    } catch (e) {
      notice(app.errorText(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Set<ContactDepartment> projectDepartments = {};

  Future<String?> chooseProjectManager(
    BuildContext context,
    List<Member> people,
  ) {
    final managers = [
      for (final person in [?app.me.value, ...people])
        if (person.role.manages) person,
    ]..sort((a, b) => a.name.compareTo(b.name));
    return showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(tr2('Project manager', 'مدير المشروع')),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, ''),
            child: Text(tr2('Unassigned', 'غير مسند')),
          ),
          for (final manager in managers)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, manager.uid),
              child: Text(manager.name),
            ),
        ],
      ),
    );
  }

  void setProjectManager(Member? manager) {
    final previous = projectManagerId;
    if (previous != null) selected.remove(previous);
    projectManagerId = manager?.uid;
    values['projectManager']!.text = manager?.name ?? '';
    if (manager != null) selected.add(manager.uid);
  }

  Future<Set<ContactDepartment>?> chooseProjectDepartments(
    BuildContext context,
  ) {
    final selection = {...projectDepartments};
    return showDialog<Set<ContactDepartment>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(tr2('Departments', 'الأقسام')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final department in ContactDepartment.values)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(label(department.title)),
                    value: selection.contains(department),
                    onChanged: (checked) => update(() {
                      if (checked == true) {
                        selection.add(department);
                      } else {
                        selection.remove(department);
                      }
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, selection),
              child: Text(tr2('Done', 'تم')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _projectForm(BuildContext context, List<Member> people) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final background = dark
        ? theme.scaffoldBackgroundColor
        : const Color(0xffeef3f5);
    final ink = dark ? theme.colorScheme.onSurface : navy;
    final secondary = dark
        ? theme.colorScheme.onSurfaceVariant
        : const Color(0xff52637d);
    final clientContacts = {
      ...recentClientContacts,
      for (final item in app.of(Kind.clientContact)) item.id: item,
    };
    final clientNames = {
      for (final person in people)
        if (person.role == Role.client) person.name,
      for (final item in app.of(Kind.project))
        if (fieldText(item, 'client').isNotEmpty) fieldText(item, 'client'),
    };
    final contactsByChoice = {
      for (final entry in clientContacts.values) 'contact:${entry.id}': entry,
    };
    final options =
        {
          for (final name in clientNames) name: name,
          for (final option in contactsByChoice.entries)
            option.key: [
              option.value.title,
              fieldText(option.value, 'company'),
            ].where((text) => text.isNotEmpty).join(' · '),
        }.entries.toList()..sort(
          (a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()),
        );

    Future<void> addClient() async {
      final contact = await showModalBottomSheet<Entry>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        constraints: const BoxConstraints(maxWidth: 480),
        backgroundColor: background,
        builder: (_) => const _AddProjectClientSheet(),
      );
      if (contact == null || !mounted) return;
      setState(() => recentClientContacts[contact.id] = contact);
    }

    Widget field(String label, Widget input) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: TextStyle(color: ink, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          input,
        ],
      ),
    );

    Widget dropdown(
      String hint,
      String initialValue,
      Map<String, String> options,
      ValueChanged<String?> onChanged,
    ) {
      final border = OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(
          color: dark
              ? theme.colorScheme.outlineVariant
              : const Color(0xffd7e1ed),
        ),
      );
      return rainlightDropdown(
        context,
        initialValue: initialValue,
        decoration: InputDecoration(
          filled: true,
          fillColor: dark ? theme.colorScheme.surfaceContainer : Colors.white,
          enabledBorder: border,
          focusedBorder: border.copyWith(borderSide: BorderSide(color: ink)),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 10,
          ),
        ),
        items: [
          DropdownMenuItem(value: '', child: Text(hint)),
          for (final option in options.entries)
            DropdownMenuItem(
              value: option.key,
              child: Text(option.value, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: onChanged,
      );
    }

    Widget projectPicker(
      IconData icon,
      String value,
      String hint,
      VoidCallback? onTap, {
      Widget? trailing,
    }) => Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: InputDecorator(
          isEmpty: value.isEmpty,
          decoration: rainlightFieldDecoration(
            context,
            null,
            icon,
            suffixIcon: trailing,
          ),
          child: Text(
            value.isEmpty ? hint : value,
            style: TextStyle(color: secondary),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );

    Widget dateField(String key, String title) {
      final controller = values[key]!;
      final date = DateTime.tryParse(controller.text);
      return field(
        title,
        TextFormField(
          key: ValueKey((key, controller.text)),
          initialValue: date == null ? '' : dateFmt(date),
          readOnly: true,
          decoration: rainlightFieldDecoration(
            context,
            null,
            Icons.calendar_today_outlined,
            hintText: title,
          ),
          validator: (_) => controller.text.isEmpty
              ? tr2('Required', 'هذا الحقل مطلوب')
              : null,
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: date ?? DateTime.now(),
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
            );
            if (picked != null && mounted) {
              setState(
                () =>
                    controller.text = picked.toIso8601String().split('T').first,
              );
            }
          },
        ),
      );
    }

    final heading = tr2('Create project', 'إنشاء مشروع');
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        centerTitle: true,
        leading: Padding(
          padding: const EdgeInsetsDirectional.only(start: 8),
          child: IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            icon: const BackButtonIcon(),
            onPressed: () => Navigator.maybePop(context),
            style: IconButton.styleFrom(
              backgroundColor: dark
                  ? const Color(0xff233a55)
                  : const Color(0xffdfeaf0),
              foregroundColor: ink,
            ),
          ),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/brand/logo.png',
              width: 31,
              height: 43,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 9),
            Text(
              tr2('Projects', 'المشاريع'),
              style: TextStyle(color: secondary, fontSize: 14),
            ),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Form(
          key: key,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 20),
            children: [
              Text(
                heading,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                tr2(
                  'Project codes are assigned when you create the record.',
                  'يُعيَّن رمز المشروع عند إنشاء السجل.',
                ),
                style: TextStyle(color: secondary),
              ),
              const SizedBox(height: 12),
              field(
                tr2('Project name', 'اسم المشروع'),
                TextFormField(
                  controller: title,
                  maxLength: 160,
                  decoration: rainlightFieldDecoration(
                    context,
                    null,
                    Icons.edit_outlined,
                    hintText: tr2('Enter project name', 'أدخل اسم المشروع'),
                  ).copyWith(counterText: ''),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? tr2('Enter a project name', 'أدخل اسم المشروع')
                      : null,
                ),
              ),
              field(
                tr2('Client', 'العميل'),
                dropdown(
                  tr2('Select client', 'اختر العميل'),
                  projectClientChoice,
                  {
                    for (final option in options) option.key: option.value,
                    '\u0000': tr2('Enter a client name', 'أدخل اسم العميل'),
                  },
                  (value) => setState(() {
                    projectClientChoice = value ?? '';
                    selected.removeAll(
                      people
                          .where((person) => person.role == Role.client)
                          .map((person) => person.uid),
                    );
                    final contact = contactsByChoice[value];
                    projectClientContactId = contact?.id;
                    values['client']!.text = value == '\u0000'
                        ? ''
                        : contact?.title ?? value ?? '';
                  }),
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: saving ? null : addClient,
                  icon: const Icon(Icons.add_circle_outline, size: 19),
                  label: Text(tr2('Add client', 'إضافة عميل')),
                ),
              ),
              if (projectClientChoice == '\u0000')
                field(
                  tr2('Client name', 'اسم العميل'),
                  TextFormField(
                    controller: values['client'],
                    decoration: rainlightFieldDecoration(
                      context,
                      null,
                      Icons.person_outline,
                    ),
                    validator: (value) => (value ?? '').trim().isEmpty
                        ? tr2('Enter a client name', 'أدخل اسم العميل')
                        : null,
                  ),
                ),
              field(
                tr2('Project type', 'نوع المشروع'),
                dropdown(
                  tr2('Select project type', 'اختر نوع المشروع'),
                  values['projectType']!.text,
                  {
                    'Reception': tr2('Reception', 'حفل استقبال'),
                    'Conference': tr2('Conference', 'مؤتمر'),
                    'Exhibition': tr2('Exhibition', 'معرض'),
                    'Launch': tr2('Launch', 'حفل إطلاق'),
                    'Other': tr2('Other', 'أخرى'),
                  },
                  (value) => values['projectType']!.text = value ?? '',
                ),
              ),
              field(
                tr2('Description', 'الوصف'),
                TextFormField(
                  controller: values['notes'],
                  minLines: 2,
                  maxLines: 4,
                  decoration: rainlightFieldDecoration(
                    context,
                    null,
                    Icons.edit_outlined,
                    hintText: tr2('Describe the project', 'صف المشروع'),
                    multiline: true,
                  ),
                ),
              ),
              dateField('start', tr2('Start date', 'تاريخ البدء')),
              dateField('due', tr2('Deadline', 'الموعد النهائي')),
              field(
                tr2('Priority', 'الأولوية'),
                dropdown(
                  tr2('Select priority', 'اختر الأولوية'),
                  values['priority']!.text,
                  {
                    'Low': tr2('Low', 'منخفضة'),
                    'Normal': tr2('Normal', 'عادية'),
                    'High': tr2('High', 'عالية'),
                    'Urgent': tr2('Urgent', 'عاجلة'),
                  },
                  (value) => values['priority']!.text = value ?? '',
                ),
              ),
              field(
                tr2('Project manager', 'مدير المشروع'),
                projectPicker(
                  Icons.person_outline,
                  values['projectManager']!.text,
                  tr2('Select project manager', 'اختر مدير المشروع'),
                  () async {
                    final manager = await chooseProjectManager(context, people);
                    if (manager != null && mounted) {
                      setState(
                        () => setProjectManager(
                          [
                            ?app.me.value,
                            ...people,
                          ].firstWhereOrNull((person) => person.uid == manager),
                        ),
                      );
                    }
                  },
                ),
              ),
              field(
                tr2('Departments', 'الأقسام'),
                projectPicker(
                  Icons.groups_outlined,
                  projectDepartments
                      .map((department) => label(department.title))
                      .join(', '),
                  tr2('Select departments', 'اختر الأقسام'),
                  () async {
                    final departments = await chooseProjectDepartments(context);
                    if (departments != null && mounted) {
                      setState(() {
                        projectDepartments = departments;
                        values['departments']!.text = departments
                            .map((department) => department.title.en)
                            .join(', ');
                      });
                    }
                  },
                ),
              ),
              field(
                tr2('Approved budget', 'الميزانية المعتمدة'),
                TextFormField(
                  controller: values['approvedBudget'],
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: rainlightFieldDecoration(
                    context,
                    null,
                    Icons.edit_outlined,
                    hintText: 'AED 0.00',
                  ),
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    if (text.isEmpty) return null;
                    final amount = num.tryParse(text.replaceAll(',', ''));
                    return amount == null || !amount.isFinite || amount < 0
                        ? tr2('Enter a valid budget', 'أدخل ميزانية صالحة')
                        : null;
                  },
                ),
              ),
              field(
                tr2('Attachment', 'المرفق'),
                projectPicker(
                  Icons.edit_outlined,
                  asset?.name ?? '',
                  tr2('Choose PDF or image', 'اختر ملف PDF أو صورة'),
                  pending != null
                      ? null
                      : () => attempt(() async {
                          final file = await pickAsset();
                          if (file != null && mounted) {
                            setState(() => asset = file);
                          }
                        }),
                  trailing: const Icon(Icons.attach_file_outlined, size: 20),
                ),
              ),

              Heading(tr2('Project team', 'فريق المشروع')),
              _ProjectTeamPicker(
                people: [?app.me.value, ...people],
                selected: selected,
                managerId: projectManagerId,
                clientName: projectClientContactId == null
                    ? values['client']!.text
                    : '',
                onManagerChanged: (manager) =>
                    setState(() => setProjectManager(manager)),
                onSelectionChanged: (ids, checked) => setState(() {
                  if (checked) {
                    selected.addAll(ids);
                  } else {
                    selected.removeAll(ids);
                  }
                }),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Material(
        color: dark ? theme.colorScheme.surface : Colors.white,
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: FilledButton(
            onPressed: saving ? null : save,
            style: FilledButton.styleFrom(
              backgroundColor: navy,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(50),
              shape: const StadiumBorder(),
            ),
            child: Text(
              saving ? tr2('Saving…', 'جارٍ الحفظ…') : heading,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final module = modules[widget.kind]!, me = app.me.value!;
    final projects = app.of(Kind.project);
    final parent = projects.firstWhereOrNull((p) => p.id == project);
    final people = app.team
        .where(
          (p) =>
              p.uid != me.uid &&
              (parent == null || parent.readers.contains(p.uid)),
        )
        .toList();
    if (widget.kind == Kind.project) {
      return Obx(
        () => _projectForm(
          c,
          app.team.where((person) => person.uid != me.uid).toList(),
        ),
      );
    }
    final adminAnnouncement =
        me.role == Role.admin && widget.kind == Kind.announcement;
    final adminTask = me.role == Role.admin && widget.kind == Kind.task;
    return PageFrame(
      adminAnnouncement
          ? tr2('New announcement', 'إعلان جديد')
          : adminTask
          ? tr2('Assign task', 'إسناد مهمة')
          : widget.kind == Kind.leave
          ? tr2('Apply for leave', 'طلب إجازة')
          : '${tr2("New", "إنشاء")} · ${label(module.label)}',
      Form(
        key: key,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (adminAnnouncement || adminTask) ...[
              Text(
                adminAnnouncement
                    ? tr2(
                        'Choose the audience for this update.',
                        'اختر جمهور هذا التحديث.',
                      )
                    : tr2(
                        'Set the owner, due date and delivery requirements.',
                        'حدد المسؤول والموعد النهائي ومتطلبات التسليم.',
                      ),
              ),
              const SizedBox(height: 14),
            ],
            if (widget.kind != Kind.leave)
              TextFormField(
                controller: title,
                maxLength: 160,
                decoration: rainlightFieldDecoration(
                  c,
                  adminTask
                      ? tr2('Task title', 'عنوان المهمة')
                      : tr2('Title', 'العنوان'),
                  Icons.title,
                ),
                validator: (v) => (v ?? '').trim().isEmpty
                    ? tr2('Enter a title', 'أدخل عنوانًا')
                    : null,
              ),
            if (projectAllowed && projects.isNotEmpty)
              rainlightDropdown<String>(
                c,
                initialValue: project,
                decoration: rainlightFieldDecoration(
                  c,
                  tr2('Project', 'المشروع'),
                  Icons.folder_outlined,
                ),
                items: [
                  DropdownMenuItem(
                    value: '',
                    child: Text(tr2('Select project', 'اختيار مشروع')),
                  ),
                  for (final p in projects)
                    DropdownMenuItem(
                      value: p.id,
                      child: Text(titleOf(p), overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: widget.project != null
                    ? null
                    : (v) => setState(() {
                        project = v ?? '';
                        printArtworkId = '';
                        selected.clear();
                      }),
              ),
            if (widget.kind == Kind.printJob && project.isNotEmpty)
              Padding(
                key: ValueKey(project),
                padding: const EdgeInsets.only(top: 12),
                child: rainlightDropdown<String>(
                  c,

                  initialValue: printArtworkId,
                  decoration: rainlightFieldDecoration(
                    c,
                    tr2('Source artwork', 'التصميم الأصلي'),
                    Icons.image_outlined,
                  ),
                  items: [
                    DropdownMenuItem(
                      value: '',
                      child: Text(tr2('Choose artwork', 'اختر التصميم')),
                    ),
                    for (final artwork in app.of(Kind.artwork))
                      if (artwork.projectId == project &&
                          artwork.status == 'approved')
                        DropdownMenuItem(
                          value: artwork.id,
                          child: Text(
                            titleOf(artwork),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                  ],
                  onChanged: saving
                      ? null
                      : (value) => setState(() => printArtworkId = value ?? ''),
                ),
              ),
            for (final f in formFields)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: TextFormField(
                  controller: values[f.key],
                  maxLines: f.type == InputType.multiline ? 3 : 1,
                  readOnly: [InputType.date, InputType.time].contains(f.type),
                  keyboardType:
                      [InputType.money, InputType.number].contains(f.type)
                      ? const TextInputType.numberWithOptions(decimal: true)
                      : TextInputType.text,
                  decoration: rainlightFieldDecoration(
                    c,
                    label(f.label),
                    switch (f.type) {
                      InputType.date => Icons.calendar_today_outlined,
                      InputType.time => Icons.schedule,
                      InputType.number => Icons.numbers,
                      InputType.money => Icons.payments_outlined,
                      InputType.person => Icons.person_outline,
                      InputType.project => Icons.folder_outlined,
                      InputType.multiline => Icons.notes,
                      InputType.text => Icons.subject,
                    },
                    multiline: f.type == InputType.multiline,
                  ),
                  onTap: f.type == InputType.date
                      ? () async {
                          final d = await showDatePicker(
                            context: c,
                            initialDate:
                                DateTime.tryParse(values[f.key]!.text) ??
                                DateTime.now(),
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100),
                          );
                          if (d != null) {
                            values[f.key]!.text = d
                                .toIso8601String()
                                .split('T')
                                .first;
                          }
                        }
                      : f.type == InputType.time
                      ? () async {
                          final t = await showTimePicker(
                            context: c,
                            initialTime: TimeOfDay.now(),
                          );
                          if (t != null) {
                            values[f.key]!.text =
                                '${t.hour.toString().padLeft(2, "0")}:${t.minute.toString().padLeft(2, "0")}';
                          }
                        }
                      : null,
                  validator: (v) {
                    if (f.required && (v ?? '').trim().isEmpty) {
                      return tr2('Required', 'هذا الحقل مطلوب');
                    }
                    if ([InputType.number, InputType.money].contains(f.type) &&
                        (v ?? '').isNotEmpty) {
                      final n = num.tryParse(v!);
                      if (n == null || !n.isFinite || n <= 0) {
                        return tr2(
                          'Enter a positive number',
                          'أدخل رقمًا أكبر من صفر',
                        );
                      }
                    }
                    return null;
                  },
                ),
              ),
            if (me.role.leads &&
                people.isNotEmpty &&
                [
                  Kind.project,
                  Kind.task,
                  Kind.event,
                  Kind.equipment,
                  Kind.milestone,
                  Kind.announcement,
                ].contains(widget.kind)) ...[
              Heading(
                widget.kind == Kind.project
                    ? tr2('Project team and clients', 'فريق المشروع والعملاء')
                    : tr2('Assign people', 'إسناد إلى'),
              ),
              Wrap(
                spacing: 6,
                children: [
                  for (final p in people)
                    FilterChip(
                      label: Text(p.name),
                      selected: selected.contains(p.uid),
                      onSelected: (on) => setState(
                        () => on ? selected.add(p.uid) : selected.remove(p.uid),
                      ),
                    ),
                ],
              ),
            ],
            if (attach)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.attach_file),
                  label: Text(
                    asset?.name ??
                        (widget.kind == Kind.artwork &&
                                !me.role.canUploadDesignPhoto
                            ? tr2('Choose PDF', 'اختر ملف PDF')
                            : tr2('Choose attachment', 'اختيار مرفق')),
                  ),
                  onPressed: () => attempt(() async {
                    final file = await pickAsset(
                      allowImages:
                          widget.kind != Kind.artwork ||
                          me.role.canUploadDesignPhoto,
                    );
                    if (file != null) setState(() => asset = file);
                  }),
                ),
              ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: saving ? null : save,
              child: Text(
                saving
                    ? tr2('Saving…', 'جارٍ الحفظ…')
                    : widget.kind == Kind.leave
                    ? tr2('Submit application', 'إرسال الطلب')
                    : adminAnnouncement
                    ? tr2('Publish announcement', 'نشر الإعلان')
                    : adminTask
                    ? tr2('Assign task', 'إسناد المهمة')
                    : tr2('Save', 'حفظ'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> previewRecordAttachment(BuildContext context, Entry e) async {
  final bytes = await app.download(e);
  if (bytes == null) throw StateError('missing');
  if (!context.mounted) return;
  if ((e.fields['contentType'] ?? '').toString().startsWith('image/')) {
    await showDialog<void>(
      context: context,
      builder: (ctx) =>
          Dialog(child: InteractiveViewer(child: Image.memory(bytes))),
    );
  } else {
    await FilePicker.platform.saveFile(
      fileName: e.fields['filename'],
      bytes: Uint8List.fromList(bytes),
    );
  }
}

class DetailView extends StatefulWidget {
  final String id;
  const DetailView(this.id, {super.key});
  @override
  State<DetailView> createState() => _DetailState();
}

class _DetailState extends State<DetailView> {
  bool busy = false;
  Future<void> act(Future<void> Function() f) async {
    if (busy) return;
    setState(() => busy = true);
    await attempt(f);
    if (mounted) setState(() => busy = false);
  }

  Future<void> preview(Entry e) => previewRecordAttachment(context, e);

  @override
  Widget build(BuildContext c) => Obx(() {
    final m = app.me.value,
        e = app.records.firstWhereOrNull((r) => r.id == widget.id);
    if (e == null || m == null) {
      return PageFrame(tr2('Record', 'السجل'), const SizedBox());
    }
    if (e.kind == Kind.leave && m.role == Role.admin) {
      return _LeaveReview(
        entry: e,
        busy: busy,
        onDecision: (status, comment) async {
          var saved = false;
          await act(() async {
            await app.advance(e, status, comment);
            saved = true;
          });
          return saved;
        },
      );
    }
    final project = e.kind == Kind.project
        ? e
        : app.records.firstWhereOrNull((r) => r.id == e.projectId);
    final replies = app.records.where((r) => r.fields['replyTo'] == e.id);
    return PageFrame(
      e.kind == Kind.leave && m.role.manages
          ? tr2('Review leave request', 'مراجعة طلب الإجازة')
          : label(modules[e.kind]!.label),
      ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StateBadge(
                  effectiveProjectStatus(e),
                  leave: e.kind == Kind.leave,
                ),
                const SizedBox(height: 12),
                Text(
                  titleOf(e),
                  style: Theme.of(c).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text('${app.person(e.owner)} · ${dateFmt(e.created)}'),
                if (e.kind == Kind.notification &&
                    fieldText(e, 'notes').trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(fieldText(e, 'notes')),
                ],
                if (e.kind == Kind.notification) _NotificationEnglish(e),
                if (project != null && project.id != e.id)
                  TextButton(
                    onPressed: () => openRecord(project),
                    child: Text(titleOf(project)),
                  ),
              ],
            ),
          ),
          if (e.kind == Kind.artwork &&
              (m.role == Role.graphicDesigner || m.role.manages))
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: _ArtworkWorkflow(
                entry: e,
                canUpload: m.role.creates(Kind.file),
              ),
            ),
          if (e.fields['photo'] == 'forum')
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Image.asset(
                  'assets/brand/forum.jpg',
                  height: 180,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          for (final f in modules[e.kind]!.fields)
            if (e.kind != Kind.notification && fieldText(e, f.key).isNotEmpty)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                title: Text(label(f.label)),
                subtitle: Text(displayValue(fieldText(e, f.key), f.type)),
                onTap: ['email', 'phone'].contains(f.key)
                    ? () => attempt(() async {
                        final uri = Uri(
                          scheme: f.key == 'email' ? 'mailto' : 'tel',
                          path: fieldText(e, f.key),
                        );
                        if (!await launchUrl(uri)) {
                          throw StateError('No contact application');
                        }
                      })
                    : null,
              ),

          if (e.fields['filename'] != null)
            OutlinedButton.icon(
              onPressed: busy ? null : () => act(() => preview(e)),
              icon: const Icon(Icons.attach_file),
              label: Text(e.fields['filename']),
            ),
          if (e.assignees.isNotEmpty) ...[
            Heading(tr2('Team', 'الفريق')),
            Wrap(
              spacing: 6,
              children: [
                for (final id in e.assignees) Chip(label: Text(app.person(id))),
              ],
            ),
          ],
          for (final next in actionsFor(e, m))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: FilledButton.tonal(
                onPressed: busy
                    ? null
                    : () => act(() async {
                        String reason = '';
                        if (['revisionRequested', 'rejected'].contains(next)) {
                          final answer = await askText(
                            c,
                            tr2('Reason for the decision', 'سبب القرار'),
                          );
                          if (answer == null) return;
                          if (answer.trim().isEmpty) {
                            notice(tr2('Enter a reason.', 'أدخل السبب.'));
                            return;
                          }
                          reason = answer.trim();
                        }
                        await app.advance(e, next, reason);
                      }),
                child: Text(
                  e.kind == Kind.leave
                      ? (next == 'approved'
                            ? tr2('Approve leave', 'الموافقة على الإجازة')
                            : tr2('Reject leave', 'رفض الإجازة'))
                      : switch ((e.kind, next)) {
                          (Kind.artwork, 'internalReview') => tr2(
                            'Submit for team review',
                            'إرسال لمراجعة الفريق',
                          ),
                          (Kind.artwork, 'clientReview') => tr2(
                            'Send to client review',
                            'إرسال لمراجعة العميل',
                          ),
                          (Kind.artwork, 'approved') => tr2(
                            'Approve artwork',
                            'اعتماد التصميم',
                          ),
                          _ => label(states[next]!),
                        },
                ),
              ),
            ),
          if (e.kind == Kind.project) ...[
            Heading(tr2('Project workspace', 'مساحة المشروع')),
            Wrap(
              spacing: 8,
              children: [
                for (final k in [
                  Kind.task,
                  Kind.event,
                  Kind.milestone,
                  Kind.file,
                  Kind.artwork,
                  Kind.checklist,
                  Kind.message,
                ])
                  if (m.role.sees(k))
                    ActionChip(
                      avatar: Icon(iconFor(k), size: 18),
                      label: Text(label(modules[k]!.label)),
                      onPressed: () => openList(k, project: e.id),
                    ),
              ],
            ),
          ],
          if (project != null) ...[
            Heading(tr2('Discussion', 'النقاش')),
            for (final r in replies) RecordTile(r),
            OutlinedButton.icon(
              onPressed: () => Get.to(
                () =>
                    EntryForm(Kind.message, project: project.id, replyTo: e.id),
              ),
              icon: const Icon(Icons.reply_outlined),
              label: Text(tr2('Add a message', 'إضافة رسالة')),
            ),
          ],
          if ((e.fields['history'] as List? ?? []).isNotEmpty) ...[
            Heading(tr2('Activity history', 'سجل النشاط')),
            for (final h in (e.fields['history'] as List).reversed)
              ListTile(
                title: Text(label(states[h['state']]!)),
                subtitle: Text(
                  [
                    app.person(h['by']),
                    dateFmt(DateTime.parse(h['at']).toLocal()),
                    if (h['reason'] != '') h['reason'],
                  ].join(' · '),
                ),
              ),
          ],
        ],
      ),
    );
  });
}

class _ArtworkWorkflow extends StatelessWidget {
  final Entry entry;
  final bool canUpload;
  const _ArtworkWorkflow({required this.entry, required this.canUpload});

  @override
  Widget build(BuildContext context) {
    final stage = switch (entry.status) {
      'internalReview' => 1,
      'clientReview' => 2,
      'approved' => 3,
      _ => 0,
    };
    final steps = [
      tr2('In progress', 'قيد التنفيذ'),
      tr2('Team review', 'مراجعة الفريق'),
      tr2('Client approval', 'اعتماد العميل'),
      tr2('Production files', 'ملفات الإنتاج'),
    ];
    final files = app
        .of(Kind.file)
        .where((file) => file.fields['sourceArtworkId'] == entry.id);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr2('Artwork workflow', 'سير عمل التصميم'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < steps.length; i++)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: i < stage
                  ? const Icon(Icons.check_circle_outline)
                  : CircleAvatar(radius: 12, child: Text(numberFmt(i + 1))),
              title: Text(steps[i]),
              trailing: i == stage ? StateBadge(entry.status) : null,
            ),
          if (entry.status == 'approved') ...[
            for (final file in files) RecordTile(file),
            if (canUpload)
              OutlinedButton.icon(
                icon: const Icon(Icons.upload_file_outlined),
                onPressed: () => Get.to(
                  () => EntryForm(
                    Kind.file,
                    project: entry.projectId,
                    sourceArtwork: entry,
                  ),
                ),
                label: Text(tr2('Upload production file', 'رفع ملف الإنتاج')),
              ),
          ],
        ],
      ),
    );
  }
}
