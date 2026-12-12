part of 'records.dart';

class _AdminRecords extends StatefulWidget {
  const _AdminRecords({required this.kind, this.projectId});

  final Kind kind;
  final String? projectId;

  @override
  State<_AdminRecords> createState() => _AdminRecordsState();
}

class _AdminRecordsState extends State<_AdminRecords> {
  String filter = '';
  String query = '';
  DateTime month = DateUtils.dateOnly(DateTime.now());
  DateTime? day;

  @override
  Widget build(BuildContext context) => Obx(() {
    final member = app.me.value;
    if (member == null) return const SizedBox();
    final kind = widget.kind;
    final event = kind == Kind.event;
    final checklist = kind == Kind.checklist;
    final departments = member.department.trim().toLowerCase();
    final projectNames = {
      for (final project in app.of(Kind.project)) project.id: titleOf(project),
    };
    final (brand, title, subtitle, options) = switch (kind) {
      Kind.announcement => (
        tr2('Communication', 'التواصل'),
        tr2('Announcements', 'الإعلانات'),
        tr2('Company and department updates.', 'تحديثات الشركة والأقسام.'),
        [
          ('', tr2('All', 'الكل')),
          ('company', tr2('Company', 'الشركة')),
          ('department', tr2('My department', 'قسمي')),
        ],
      ),
      Kind.task => (
        tr2('Team work', 'عمل الفريق'),
        tr2('All tasks', 'كل المهام'),
        tr2(
          'Design, production and event operations.',
          'التصميم والإنتاج وعمليات الفعاليات.',
        ),
        [
          ('', tr2('All tasks', 'كل المهام')),
          ('active', tr2('In progress', 'قيد التنفيذ')),
          ('blocked', tr2('Blocked', 'متوقفة')),
        ],
      ),
      Kind.artwork => (
        tr2('Creative studio', 'الاستوديو الإبداعي'),
        tr2('Artwork library', 'مكتبة التصاميم'),
        tr2(
          'Versioned artwork across your projects.',
          'نسخ التصاميم في مشاريعك.',
        ),
        [
          ('', tr2('All artwork', 'كل التصاميم')),
          ('review', tr2('In review', 'قيد المراجعة')),
          ('approved', tr2('Approved', 'معتمدة')),
        ],
      ),
      Kind.event => (
        tr2('Event operations', 'عمليات الفعاليات'),
        tr2('Event calendar', 'تقويم الفعاليات'),
        MaterialLocalizations.of(context).formatMonthYear(month),
        [
          ('', tr2('Month', 'الشهر')),
          ('agenda', tr2('Agenda', 'جدول الأعمال')),
        ],
      ),
      _ => (
        projectNames[widget.projectId] ??
            tr2('Event operations', 'عمليات الفعاليات'),
        tr2('Event checklist', 'قائمة التحقق للفعالية'),
        '',
        <(String, String)>[],
      ),
    };
    final entries = app
        .of(kind)
        .where(
          (entry) =>
              widget.projectId == null || entry.projectId == widget.projectId,
        );
    final rows =
        entries.where((entry) {
          final audience = fieldText(entry, 'audience').trim().toLowerCase();
          final filterMatches = switch (filter) {
            'company' => audience.isEmpty || audience == 'company',
            'department' => departments.isNotEmpty && departments == audience,
            'review' => const {
              'internalReview',
              'clientReview',
            }.contains(entry.status),
            'blocked' =>
              entry.status == 'blocked' || entry.fields['blocked'] == true,
            '' || 'agenda' => true,
            _ => entry.status == filter,
          };
          final date = DateTime.tryParse(fieldText(entry, 'date'));
          return filterMatches &&
              (!event ||
                  filter == 'agenda' ||
                  day == null ||
                  DateUtils.isSameDay(date, day)) &&
              [
                titleOf(entry),
                projectNames[entry.projectId] ?? '',
                fieldText(entry, 'notes'),
              ].join(' ').toLowerCase().contains(query);
        }).toList()..sort(
          event
              ? (a, b) => fieldText(a, 'date').compareTo(fieldText(b, 'date'))
              : (a, b) => b.updated.compareTo(a.updated),
        );
    final verified = rows.where((entry) => entry.status == 'verified').length;
    final pinned = kind == Kind.announcement
        ? rows
              .where(
                (entry) =>
                    entry.fields['pinned'] == true ||
                    fieldText(entry, 'priority').toLowerCase() == 'high',
              )
              .toList()
        : <Entry>[];
    return _ProjectPage(
      title: title,
      brand: brand,
      subtitle: subtitle,
      action: member.role.creates(kind)
          ? IconButton(
              tooltip: kind == Kind.task
                  ? tr2('Assign task', 'إسناد مهمة')
                  : tr2('Create new', 'إنشاء جديد'),
              icon: const Icon(Icons.add),
              onPressed: () =>
                  Get.to(() => EntryForm(kind, project: widget.projectId)),
            )
          : null,
      children: [
        if (kind == Kind.task || kind == Kind.artwork) ...[
          TextField(
            onChanged: (value) =>
                setState(() => query = value.trim().toLowerCase()),
            decoration: rainlightFieldDecoration(
              context,
              null,
              Icons.search,
              hintText: kind == Kind.task
                  ? tr2('Search team tasks', 'ابحث عن مهام الفريق')
                  : tr2('Search artwork or project', 'ابحث عن تصميم أو مشروع'),
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (options.isNotEmpty)
          Wrap(
            spacing: 8,
            children: [
              for (final (value, caption) in options)
                ChoiceChip(
                  label: Text(caption),
                  selected: filter == value,
                  showCheckmark: false,
                  selectedColor: navy,
                  labelStyle: TextStyle(
                    color: filter == value ? Colors.white : null,
                  ),
                  onSelected: (_) => setState(() => filter = value),
                ),
            ],
          ),
        if (event && filter.isEmpty)
          Panel(
            padding: EdgeInsets.zero,
            child: CalendarDatePicker(
              initialDate: day ?? DateTime.now(),
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
              onDateChanged: (value) => setState(() => day = value),
              onDisplayedMonthChanged: (value) => setState(() {
                month = value;
                day = null;
              }),
            ),
          ),
        if (checklist && rows.isNotEmpty) ...[
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr2(
                    '${numberFmt(verified)} of ${numberFmt(rows.length)} checks complete',
                    '${numberFmt(verified)} من ${numberFmt(rows.length)} فحوصات مكتملة',
                  ),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: verified / rows.length),
              ],
            ),
          ),
          Heading(tr2('Setup and safety', 'التجهيز والسلامة')),
        ],
        if (kind == Kind.announcement && pinned.isNotEmpty) ...[
          Heading(tr2('Pinned', 'مثبتة')),
          for (final entry in pinned)
            Panel(
              tap: () => openRecord(entry),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titleOf(entry),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  if (fieldText(entry, 'notes').isNotEmpty)
                    Text(fieldText(entry, 'notes')),
                  _ProjectFields([
                    (tr2('Audience', 'الجمهور'), fieldText(entry, 'audience')),
                    (
                      tr2('Published by', 'نشر بواسطة'),
                      app.person(entry.owner),
                    ),
                    (tr2('Published', 'تاريخ النشر'), dateFmt(entry.created)),
                  ]),
                ],
              ),
            ),
        ],
        if (kind == Kind.announcement) Heading(tr2('Recent', 'الأحدث')),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(tr2('No matching records.', 'لا توجد سجلات مطابقة.')),
          ),
        for (final entry in rows.where((entry) => !pinned.contains(entry)))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _ProjectOverviewRow(
              checklist && entry.status == 'verified'
                  ? Icons.check_circle_outline
                  : iconFor(kind),
              titleOf(entry),
              [
                if (kind == Kind.task || kind == Kind.checklist)
                  entry.assignees.isEmpty
                      ? app.person(entry.owner)
                      : entry.assignees.map(app.person).join(', '),
                if (event || checklist)
                  displayValue(entry.fields['date'], InputType.date),
                if (kind == Kind.task)
                  displayValue(entry.fields['due'], InputType.date),
                if (kind == Kind.announcement) dateFmt(entry.created),
                if (kind == Kind.artwork &&
                    projectNames.containsKey(entry.projectId))
                  projectNames[entry.projectId]!,
                if (kind != Kind.announcement)
                  if (states[entry.status] case final state?) label(state),
              ].where((value) => value.isNotEmpty).join(' · '),
              () => openRecord(entry),
            ),
          ),
        if (kind == Kind.artwork)
          _ProjectOverviewRow(
            Icons.print_outlined,
            tr2('Printing jobs', 'مهام الطباعة'),
            tr2('View the production queue', 'عرض قائمة انتظار الإنتاج'),
            () => openList(Kind.printJob, project: widget.projectId),
          ),
      ],
    );
  });
}

class _AdminArtworkReview extends StatefulWidget {
  const _AdminArtworkReview(this.id);
  final String id;

  @override
  State<_AdminArtworkReview> createState() => _AdminArtworkReviewState();
}

class _AdminArtworkReviewState extends State<_AdminArtworkReview> {
  bool saving = false;

  Future<void> _decide(Entry artwork, String target) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final reason = target == 'revisionRequested'
          ? await askText(context, tr2('Reason for the decision', 'سبب القرار'))
          : '';
      if (reason == null ||
          (target == 'revisionRequested' && reason.trim().isEmpty)) {
        return;
      }
      await attempt(() => app.advance(artwork, target, reason.trim()));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final member = app.me.value;
    final artwork = app
        .of(Kind.artwork)
        .firstWhereOrNull((entry) => entry.id == widget.id);
    if (artwork == null || member == null) return const SizedBox();
    final project = app
        .of(Kind.project)
        .firstWhereOrNull((entry) => entry.id == artwork.projectId);
    final actions = actionsFor(artwork, member);
    final notes = fieldText(artwork, 'notes');
    return _ProjectPage(
      title: tr2('Artwork approval', 'اعتماد التصميم'),
      brand: tr2('Creative studio', 'الاستوديو الإبداعي'),
      subtitle: [
        if (project != null) titleOf(project),
        titleOf(artwork),
      ].join(' / '),
      footer: actions.isEmpty
          ? null
          : Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (actions.contains('revisionRequested'))
                  OutlinedButton(
                    onPressed: saving
                        ? null
                        : () => _decide(artwork, 'revisionRequested'),
                    child: Text(tr2('Request a revision', 'طلب تعديل')),
                  ),
                if (actions.contains('clientReview'))
                  FilledButton(
                    onPressed: saving
                        ? null
                        : () => _decide(artwork, 'clientReview'),
                    child: Text(
                      tr2(
                        'Approve and send to client',
                        'اعتماد وإرسال إلى العميل',
                      ),
                    ),
                  ),
              ],
            ),
      children: [
        if (_hasPreviewImage(artwork))
          AspectRatio(
            aspectRatio: 2,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: _PrintArtworkImage(
                key: ValueKey(artwork.revision),
                source: artwork,
              ),
            ),
          )
        else if (fieldText(artwork, 'filename').isNotEmpty)
          _ProjectOverviewRow(
            Icons.attach_file,
            fieldText(artwork, 'filename'),
            '',
            () => attempt(() => previewRecordAttachment(context, artwork)),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _ProjectStatus(artwork.status),
        ),
        if (notes.isNotEmpty) ...[
          Heading(tr2('What changed', 'ما الذي تغيّر')),
          Text(notes),
        ],
        const SizedBox(height: 12),
        _ProjectFields([
          (tr2('File version', 'نسخة الملف'), fieldText(artwork, 'version')),
          (tr2('Designer', 'المصمم'), app.person(artwork.owner)),
          (tr2('Submitted', 'تاريخ الإرسال'), dateFmt(artwork.updated)),
        ]),
      ],
    );
  });
}
