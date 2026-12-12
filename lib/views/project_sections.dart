part of 'records.dart';

class _ProjectPage extends StatelessWidget {
  const _ProjectPage({
    required this.title,
    required this.brand,
    required this.children,
    this.subtitle = '',
    this.action,
    this.footer,
  });

  final String title, brand, subtitle;
  final List<Widget> children;
  final Widget? action, footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark
          ? theme.scaffoldBackgroundColor
          : const Color(0xfff0f5f7),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
              child: Row(
                children: [
                  IconButton(
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).backButtonTooltip,
                    style: IconButton.styleFrom(
                      backgroundColor: dark
                          ? const Color(0xff233a55)
                          : const Color(0xffe0ebf0),
                      foregroundColor: dark ? aqua : navy,
                    ),
                    icon: const BackButtonIcon(),
                    onPressed: () => Navigator.maybePop(context),
                  ),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Image.asset(
                          'assets/brand/logo.png',
                          width: 30,
                          height: 43,
                        ),
                        const SizedBox(width: 9),
                        Flexible(
                          child: Text(
                            brand,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  action ?? const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                children: [
                  Text(
                    title,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  ...children,
                ],
              ),
            ),
            if (footer != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: footer,
              ),
          ],
        ),
      ),
    );
  }
}

String _projectLabel(Entry project) {
  final code = fieldText(project, 'code');
  return code.isEmpty ? titleOf(project) : code;
}

List<String> _projectPeople(Entry project, Iterable<Entry> related) {
  final members = {
    ...project.assignees,
    ...related.expand((row) => row.assignees),
  };
  if (members.isEmpty) members.addAll(project.readers);
  return members.toList();
}

String _projectField(BuildContext context, Entry entry, String key) {
  final value = fieldText(entry, key);
  return const {'start', 'due', 'date'}.contains(key)
      ? _projectDate(context, value)
      : value;
}

class _ProjectFields extends StatelessWidget {
  const _ProjectFields(this.rows);
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final populated = rows.where((row) => row.$2.isNotEmpty).toList();
    if (populated.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: theme.brightness == Brightness.dark
            ? const LinearGradient(
                colors: [Color(0xff263d51), Color(0xff1b2d40)],
              )
            : rainlightCardGradient,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      child: Column(
        children: [
          for (final (i, (label, value)) in populated.indexed) ...[
            if (i > 0) const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Row(
                children: [
                  Expanded(
                    child: Text(label, style: theme.textTheme.bodySmall),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      value,
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProjectSection extends StatefulWidget {
  const _ProjectSection(
    this.project,
    this.kind, {
    super.key,
    this.fromStagesShortcut = false,
    this.projectSelector,
  });
  final bool fromStagesShortcut;
  final Widget? projectSelector;
  final Entry project;
  final Kind kind;

  @override
  State<_ProjectSection> createState() => _ProjectSectionState();
}

class _ProjectSectionState extends State<_ProjectSection> {
  String query = '';
  String filter = '';
  bool sending = false;
  final message = TextEditingController();

  @override
  void dispose() {
    message.dispose();
    super.dispose();
  }

  void openEntry(Entry entry) {
    if (entry.kind == Kind.task || entry.kind == Kind.event) {
      Get.to(() => _ProjectEntryPage(widget.project, entry.id));
    } else {
      openRecord(entry);
    }
  }

  Future<void> send() async {
    final body = message.text.trim();
    if (sending || body.isEmpty) return;
    setState(() => sending = true);
    await attempt(() async {
      final title = body.split('\n').first.trim();
      await app.create(
        Kind.message,
        String.fromCharCodes(title.runes.take(160)),
        {'notes': body},
        widget.project.id,
        [],
      );
      if (mounted && message.text.trim() == body) message.clear();
    });
    if (mounted) setState(() => sending = false);
  }

  Widget filters(List<(String, String)> options) => Wrap(
    spacing: 8,
    children: [
      for (final (value, title) in options)
        ChoiceChip(
          label: Text(title),
          selected: filter == value,
          showCheckmark: false,
          selectedColor: navy,
          labelStyle: TextStyle(color: filter == value ? Colors.white : null),
          side: BorderSide.none,
          shape: const StadiumBorder(),
          onSelected: (_) => setState(() => filter = value),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => Obx(() {
    final p = app
        .of(Kind.project)
        .firstWhereOrNull((e) => e.id == widget.project.id);
    final role = app.me.value?.role;
    if (p == null || role == null) return const Scaffold();
    final related = app.records.where((e) => e.projectId == p.id).toList();
    final kind = widget.kind;
    final entries = related.where((e) => e.kind == kind).toList();
    final canCreate = role.creates(kind);
    Widget add(Kind type) => IconButton(
      tooltip: tr2('Create new', 'إنشاء جديد'),
      icon: const Icon(Icons.add),
      onPressed: () => Get.to(() => EntryForm(type, project: p.id)),
    );

    if (kind == Kind.milestone) {
      final canEditTimeline =
          !widget.fromStagesShortcut || role == Role.superAdmin;
      entries.sort(
        (a, b) => fieldText(a, 'due').compareTo(fieldText(b, 'due')),
      );
      final dates = ['start', 'due']
          .map((key) => _projectField(context, p, key))
          .where((v) => v.isNotEmpty)
          .join(' – ');
      final dependency = fieldText(p, 'dependencies');
      return _ProjectPage(
        title: tr2('Project timeline', 'الجدول الزمني للمشروع'),
        brand: titleOf(p),
        subtitle: dates,
        action: canCreate && canEditTimeline ? add(kind) : null,
        children: [
          ?widget.projectSelector,
          Heading(tr2('Delivery milestones', 'مراحل التسليم')),
          for (final stage in ProjectStage.values)
            _ProjectStageRow(
              p,
              stage,
              app.me.value!,
              last: stage == ProjectStage.values.last,
              canEdit: canEditTimeline,
            ),
          if (entries.isNotEmpty)
            Heading(tr2('Additional milestones', 'مراحل إضافية')),
          for (final (index, entry) in entries.indexed)
            _MilestoneLine(
              entry: entry,
              last: index == entries.length - 1,
              open: canEditTimeline ? () => openEntry(entry) : null,
            ),
          if (dependency.isNotEmpty) ...[
            Heading(tr2('Dependencies', 'التبعيات')),
            Text(dependency),
          ],
        ],
      );
    }

    if (kind == Kind.message) {
      entries.sort((a, b) => a.created.compareTo(b.created));
      final formatter = MaterialLocalizations.of(context);
      final theme = Theme.of(context);
      final members = _projectPeople(p, related).length;
      final uid = app.me.value?.uid;
      return _ProjectPage(
        title: titleOf(p),
        brand: tr2('Project group', 'مجموعة المشروع'),
        subtitle: tr2(
          '${numberFmt(members)} members · Project conversation',
          '${numberFmt(members)} أعضاء · محادثة المشروع',
        ),
        footer: !canCreate
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr2('Message', 'الرسالة'),
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 7),
                  TextField(
                    controller: message,
                    maxLines: 3,
                    minLines: 1,
                    maxLength: 2000,
                    textInputAction: TextInputAction.send,
                    decoration: rainlightFieldDecoration(
                      context,
                      null,
                      Icons.edit_outlined,
                      hintText: tr2('Write a message…', 'اكتب رسالة…'),
                      suffixIcon: IconButton(
                        onPressed: sending ? null : send,
                        tooltip: tr2('Send message', 'إرسال رسالة'),
                        icon: const Icon(Icons.send_outlined),
                      ),
                    ).copyWith(counterText: ''),
                    onSubmitted: (_) => send(),
                  ),
                ],
              ),
        children: [
          if (entries.isEmpty)
            Text(tr2('No messages yet.', 'لا توجد رسائل بعد.')),
          for (final (i, item) in entries.indexed) ...[
            if (i == 0 ||
                !DateUtils.isSameDay(
                  entries[i - 1].created.toLocal(),
                  item.created.toLocal(),
                ))
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Chip(
                  backgroundColor: navy,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  label: Text(
                    DateUtils.isSameDay(item.created.toLocal(), DateTime.now())
                        ? tr2('Today', 'اليوم')
                        : _projectDate(context, item.created.toIso8601String()),
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
            Align(
              alignment: item.owner == uid
                  ? AlignmentDirectional.centerEnd
                  : AlignmentDirectional.centerStart,
              child: Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(13),
                constraints: const BoxConstraints(maxWidth: 320),
                decoration: BoxDecoration(
                  color: item.owner == uid
                      ? theme.colorScheme.secondaryContainer
                      : theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.owner == uid
                          ? tr2('You', 'أنت')
                          : app.person(item.owner),
                      style: theme.textTheme.labelMedium,
                    ),
                    const SizedBox(height: 5),
                    Text(
                      fieldText(item, 'notes').isEmpty
                          ? titleOf(item)
                          : fieldText(item, 'notes'),
                    ),
                    Text(
                      formatter.formatTimeOfDay(
                        TimeOfDay.fromDateTime(item.created.toLocal()),
                      ),
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      );
    }

    final isTasks = kind == Kind.task;
    final isFiles = kind == Kind.file;
    final statusOptions = isTasks
        ? [
            ('', tr2('All tasks', 'كل المهام')),
            ('active', tr2('In progress', 'قيد التنفيذ')),
            ('review', tr2('In review', 'قيد المراجعة')),
            ('completed', tr2('Completed', 'مكتملة')),
          ]
        : isFiles
        ? [
            ('', tr2('All', 'الكل')),
            ('artwork', tr2('Artwork', 'التصاميم')),
            ('production', tr2('Production', 'الإنتاج')),
          ]
        : [
            ('', tr2('All', 'الكل')),
            ('scheduled', tr2('Scheduled', 'مجدولة')),
            ('active', tr2('In progress', 'قيد التنفيذ')),
            ('completed', tr2('Completed', 'مكتملة')),
          ];
    String fileGroup(Entry item) {
      final type = [
        fieldText(item, 'category'),
        fieldText(item, 'contentType'),
        fieldText(item, 'filename'),
        titleOf(item),
      ].join(' ').toLowerCase();
      return type.contains('artwork') ||
              type.contains('design') ||
              type.contains('image/') ||
              type.contains('render')
          ? 'artwork'
          : 'production';
    }

    final visible = entries
        .where(
          (entry) =>
              (filter.isEmpty ||
                  filter == (isFiles ? fileGroup(entry) : entry.status)) &&
              '${titleOf(entry)} ${fieldText(entry, 'filename')} ${entry.assignees.map(app.person).join(' ')}'
                  .toLowerCase()
                  .contains(query),
        )
        .toList();
    Widget itemRow(Entry entry) {
      final subtitle = [
        if (isFiles) fieldText(entry, 'filename'),
        if (isTasks) ...entry.assignees.map(app.person),
        _projectField(context, entry, isTasks ? 'due' : 'date'),
      ].where((part) => part.isNotEmpty).join(' · ');
      return _ProjectOverviewRow(
        iconFor(kind),
        titleOf(entry),
        subtitle,
        () => openEntry(entry),
        badge: !isFiles ? _ProjectStatus(entry.status) : null,
      );
    }

    return _ProjectPage(
      title: isTasks
          ? tr2('All tasks', 'كل المهام')
          : isFiles
          ? tr2('Project files', 'ملفات المشروع')
          : tr2('Project events', 'فعاليات المشروع'),
      brand: isTasks ? tr2('Team work', 'عمل الفريق') : titleOf(p),
      subtitle: isTasks
          ? tr2(
              'Design, production and event operations.',
              'التصميم والإنتاج وعمليات الفعاليات.',
            )
          : isFiles
          ? tr2(
              'Shared assets and production documents.',
              'الملفات المشتركة ووثائق الإنتاج.',
            )
          : titleOf(p),
      action: canCreate ? add(kind) : null,
      children: [
        if (isTasks || isFiles)
          TextField(
            decoration: rainlightFieldDecoration(
              context,
              null,
              Icons.search,
              hintText: isTasks
                  ? tr2('Search team tasks', 'ابحث عن مهام الفريق')
                  : tr2('Search project files', 'ابحث عن ملفات المشروع'),
            ),
            onChanged: (value) =>
                setState(() => query = value.trim().toLowerCase()),
          ),
        filters(statusOptions),
        if (visible.isEmpty)
          Text(tr2('No matching items.', 'لا توجد عناصر مطابقة.')),
        if (isTasks && visible.isNotEmpty) Heading(titleOf(p)),
        if (isFiles)
          for (final group in statusOptions.skip(1))
            if (visible.any((entry) => fileGroup(entry) == group.$1)) ...[
              Heading(group.$2),
              for (final entry in visible.where(
                (row) => fileGroup(row) == group.$1,
              ))
                itemRow(entry),
            ],
        if (!isFiles)
          for (final entry in visible) itemRow(entry),
      ],
    );
  });
}

class _MilestoneLine extends StatelessWidget {
  const _MilestoneLine({
    required this.entry,
    required this.last,
    required this.open,
  });
  final Entry entry;
  final bool last;
  final VoidCallback? open;

  @override
  Widget build(BuildContext context) {
    final done = entry.status == 'completed';
    final theme = Theme.of(context);
    final notes = fieldText(entry, 'notes');
    return IntrinsicHeight(
      child: InkWell(
        onTap: open,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: done
                      ? const Color(0xffe0f2eb)
                      : const Color(0xffe4edf5),
                  foregroundColor: done ? const Color(0xff17654d) : navy,
                  child: Icon(done ? Icons.check : Icons.schedule, size: 17),
                ),
                if (!last)
                  Expanded(
                    child: VerticalDivider(color: theme.dividerColor, width: 1),
                  ),
              ],
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _projectField(context, entry, 'due').toUpperCase(),
                      style: theme.textTheme.labelSmall,
                    ),
                    Text(titleOf(entry), style: theme.textTheme.titleSmall),
                    Text(
                      notes.isEmpty ? label(states[entry.status]!) : notes,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProjectTeam extends StatefulWidget {
  const _ProjectTeam(this.project);
  final Entry project;

  @override
  State<_ProjectTeam> createState() => _ProjectTeamState();
}

class _ProjectTeamState extends State<_ProjectTeam> {
  String filter = '';

  @override
  Widget build(BuildContext context) => Obx(() {
    final ids = _projectPeople(
      widget.project,
      app.records.where((e) => e.projectId == widget.project.id),
    );
    final directory = {for (final member in app.team) member.uid: member};
    final departments =
        ids
            .map((id) => directory[id]?.department ?? '')
            .where((name) => name.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    return _ProjectPage(
      title: tr2('Project team', 'فريق المشروع'),
      brand: titleOf(widget.project),
      subtitle: tr2(
        'People across design, production and operations.',
        'الأفراد في التصميم والإنتاج والعمليات.',
      ),
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final option in ['', ...departments])
              ChoiceChip(
                label: Text(
                  option.isEmpty ? tr2('All members', 'جميع الأعضاء') : option,
                ),
                selected: filter == option,
                showCheckmark: false,
                selectedColor: navy,
                labelStyle: TextStyle(
                  color: filter == option ? Colors.white : null,
                ),
                side: BorderSide.none,
                shape: const StadiumBorder(),
                onSelected: (_) => setState(() => filter = option),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (ids.isEmpty)
          Text(tr2('No team members assigned.', 'لا يوجد أعضاء معيّنون.')),
        for (final id in ids)
          if (filter.isEmpty || directory[id]?.department == filter)
            _ProjectOverviewRow(
              Icons.person_outline,
              app.person(id),
              [
                if (directory[id] case final member?) ...[
                  label(member.role.label),
                  member.department,
                ],
              ].where((part) => part.isNotEmpty).join(' · '),
              directory[id] == null
                  ? null
                  : () => Get.to(() {
                      final member = directory[id]!;
                      return _ProjectPage(
                        title: member.name,
                        brand: tr2('Project team', 'فريق المشروع'),
                        children: [
                          _ProjectFields([
                            (tr2('Role', 'الدور'), label(member.role.label)),
                            (tr2('Department', 'القسم'), member.department),
                            (
                              tr2('Work email', 'البريد الإلكتروني للعمل'),
                              member.email,
                            ),
                          ]),
                        ],
                      );
                    }),
            ),
      ],
    );
  });
}

class _ProjectEntryPage extends StatefulWidget {
  const _ProjectEntryPage(this.project, this.id);
  final Entry project;
  final String id;

  @override
  State<_ProjectEntryPage> createState() => _ProjectEntryState();
}

class _ProjectEntryState extends State<_ProjectEntryPage> {
  bool busy = false;

  @override
  Widget build(BuildContext context) => Obx(() {
    final member = app.me.value;
    final entry = app.records.firstWhereOrNull(
      (record) => record.id == widget.id,
    );
    if (entry == null || member == null) return const Scaffold();
    final p = widget.project;
    final kind = entry.kind;
    final event = kind == Kind.event;
    final projectInfo = kind == Kind.project;
    final notes = fieldText(entry, 'notes');
    final status = effectiveProjectStatus(
      entry,
      linkedWorkStarted:
          projectInfo &&
          app.records.any(
            (row) => row.projectId == entry.id && projectWorkStarted(row),
          ),
    );
    final transitions = projectInfo && status == 'completed'
        ? const <String>[]
        : actionsFor(entry, member);
    final title = projectInfo
        ? tr2('Project information', 'معلومات المشروع')
        : event
        ? tr2('Event details', 'تفاصيل الفعالية')
        : titleOf(entry);
    final fields = [
      if (projectInfo) (tr2('Project name', 'اسم المشروع'), titleOf(entry)),
      if (projectInfo) (tr2('Created by', 'أنشأه'), app.person(entry.owner)),
      if (projectInfo)
        (tr2('Project code', 'رمز المشروع'), fieldText(entry, 'code')),
      if (entry.assignees.isNotEmpty)
        (
          tr2('Assigned to', 'المكلّفون'),
          entry.assignees.map(app.person).join(', '),
        ),
      for (final field in modules[kind]!.fields)
        if (field.key != 'notes')
          (label(field.label), _projectField(context, entry, field.key)),
      if (event)
        for (final (key, name) in [
          ('siteManager', tr2('Site manager', 'مدير الموقع')),
          ('setup', tr2('Setup', 'التجهيز')),
          ('dismantle', tr2('Dismantle', 'التفكيك')),
        ])
          (name, fieldText(entry, key)),
    ];
    return _ProjectPage(
      title: title,
      brand: _projectLabel(p),
      action: event && member.role.creates(Kind.event)
          ? IconButton(
              tooltip: tr2('Create event', 'إنشاء فعالية'),
              icon: const Icon(Icons.add),
              onPressed: () =>
                  Get.to(() => EntryForm(Kind.event, project: p.id)),
            )
          : null,
      subtitle: [
        fieldText(p, 'code'),
        fieldText(p, 'client'),
      ].where((part) => part.isNotEmpty).join(' / '),
      footer: transitions.isEmpty
          ? null
          : Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                for (final next in transitions)
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () async {
                            setState(() => busy = true);
                            await attempt(() => app.advance(entry, next, ''));
                            if (mounted) setState(() => busy = false);
                          },
                    child: Text(
                      kind == Kind.task && next == 'active'
                          ? tr2('Start task', 'بدء المهمة')
                          : label(states[next]!),
                    ),
                  ),
              ],
            ),
      children: [
        if (event)
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: ColoredBox(
              color: navy,
              child: CustomPaint(
                painter: const _ProjectBannerPattern(),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        [
                              _projectField(context, entry, 'date'),
                              label(states[entry.status]!),
                            ]
                            .where((v) => v.isNotEmpty)
                            .join('  /  ')
                            .toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        titleOf(entry),
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      if (fieldText(entry, 'time').isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          fieldText(entry, 'time'),
                          style: const TextStyle(color: Colors.white),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          )
        else
          Wrap(
            spacing: 8,
            children: [
              _ProjectStatus(status),
              if (!projectInfo && fieldText(entry, 'priority').isNotEmpty)
                Chip(
                  label: Text(fieldText(entry, 'priority')),
                  side: BorderSide.none,
                ),
            ],
          ),
        const SizedBox(height: 12),
        if (!projectInfo && !event && notes.isNotEmpty) ...[
          Text(notes),
          const SizedBox(height: 14),
        ],
        _ProjectFields(fields),
        if ((projectInfo || event) && notes.isNotEmpty) ...[
          Heading(tr2('Description', 'الوصف')),
          Text(notes),
        ],
        if (fieldText(entry, 'filename').isNotEmpty) ...[
          const SizedBox(height: 10),
          _ProjectOverviewRow(
            Icons.attach_file,
            tr2('Attachment', 'المرفق'),
            fieldText(entry, 'filename'),
            () => attempt(() => previewRecordAttachment(context, entry)),
          ),
        ],
        if (event) ...[
          Heading(tr2('Site operations', 'عمليات الموقع')),
          _ProjectOverviewRow(
            Icons.groups_outlined,
            tr2('Event team', 'فريق الفعالية'),
            '',
            () => Get.to(() => _ProjectTeam(p)),
          ),
          for (final (type, title) in [
            (Kind.checklist, tr2('Event checklist', 'قائمة التحقق للفعالية')),
            (Kind.file, tr2('Project files', 'ملفات المشروع')),
            (Kind.report, tr2('Daily work report', 'تقرير العمل اليومي')),
          ])
            if (member.role.sees(type))
              _ProjectOverviewRow(
                iconFor(type),
                title,
                '',
                () => type == Kind.file
                    ? Get.to(() => _ProjectSection(p, type))
                    : openList(type, project: p.id),
              ),
        ],
        if (kind == Kind.task && member.role.sees(Kind.checklist)) ...[
          Heading(tr2('Checklist', 'قائمة التحقق')),
          for (final check
              in app
                  .of(Kind.checklist)
                  .where(
                    (row) =>
                        row.projectId == p.id &&
                        fieldText(row, 'taskId') == entry.id,
                  ))
            _ProjectOverviewRow(
              Icons.check_box_outlined,
              titleOf(check),
              fieldText(check, 'notes'),
              () => openRecord(check),
            ),
          _ProjectOverviewRow(
            Icons.checklist,
            tr2('Project checklist', 'قائمة تحقق المشروع'),
            '',
            () => openList(Kind.checklist, project: p.id),
          ),
        ],
        if (kind == Kind.task || projectInfo) ...[
          Heading(tr2('Activity', 'النشاط')),
          if (projectInfo && member.role.sees(Kind.artwork))
            _ProjectOverviewRow(
              Icons.layers_outlined,
              tr2('Project artwork', 'تصاميم المشروع'),
              '',
              () => openList(Kind.artwork, project: p.id),
            ),
          if (projectInfo && member.role.sees(Kind.checklist))
            _ProjectOverviewRow(
              Icons.checklist,
              tr2('Project checklist', 'قائمة تحقق المشروع'),
              '',
              () => openList(Kind.checklist, project: p.id),
            ),
          if (member.role.sees(Kind.message))
            _ProjectOverviewRow(
              Icons.chat_outlined,
              kind == Kind.task
                  ? tr2('Task comments', 'تعليقات المهمة')
                  : tr2('Project conversation', 'محادثة المشروع'),
              '',
              () => kind == Kind.task
                  ? Get.to(() => _ProjectComments(p, entry))
                  : Get.to(() => _ProjectSection(p, Kind.message)),
            ),
        ],
        if (entry.fields['history'] case final List history
            when history.isNotEmpty) ...[
          Heading(tr2('Activity history', 'سجل النشاط')),
          _ProjectFields([
            for (final item in history.reversed)
              if (item is Map)
                (
                  states[item['state']] == null
                      ? '${item['state']}'
                      : label(states[item['state']]!),
                  [
                    app.person('${item['by']}'),
                    if (DateTime.tryParse('${item['at']}') case final date?)
                      dateFmt(date.toLocal()),
                    if (item['reason'] case final String reason
                        when reason.isNotEmpty)
                      reason,
                  ].join(' · '),
                ),
          ]),
        ],
      ],
    );
  });
}

class _ProjectComments extends StatelessWidget {
  const _ProjectComments(this.project, this.task);
  final Entry project, task;

  @override
  Widget build(BuildContext context) => Obx(() {
    final comments =
        app
            .of(Kind.message)
            .where((entry) => entry.fields['replyTo'] == task.id)
            .toList()
          ..sort((a, b) => a.created.compareTo(b.created));
    final allowed = app.me.value?.role.creates(Kind.message) ?? false;
    return _ProjectPage(
      title: tr2('Task comments', 'تعليقات المهمة'),
      brand: titleOf(project),
      subtitle: titleOf(task),
      action: allowed
          ? IconButton(
              tooltip: tr2('Add a message', 'إضافة رسالة'),
              onPressed: () => Get.to(
                () => EntryForm(
                  Kind.message,
                  project: project.id,
                  replyTo: task.id,
                ),
              ),
              icon: const Icon(Icons.add),
            )
          : null,
      children: [
        if (comments.isEmpty)
          Text(tr2('No task comments yet.', 'لا توجد تعليقات على المهمة بعد.')),
        for (final entry in comments)
          _ProjectOverviewRow(
            Icons.chat_outlined,
            app.person(entry.owner),
            fieldText(entry, 'notes').isEmpty
                ? titleOf(entry)
                : fieldText(entry, 'notes'),
            () => openRecord(entry),
          ),
      ],
    );
  });
}

class _ProjectStatus extends StatelessWidget {
  const _ProjectStatus(this.status);
  final String status;

  @override
  Widget build(BuildContext context) {
    final (background, ink) = switch (status) {
      'completed' => (const Color(0xffe0f1e9), const Color(0xff166048)),
      'review' => (const Color(0xffeee7fa), const Color(0xff53377d)),
      'active' => (const Color(0xffdce9f6), navy),
      _ => (const Color(0xffedf1f8), navy),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label(states[status] ?? const Label('Unknown', 'غير معروف')),
        style: TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}
