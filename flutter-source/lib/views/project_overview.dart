part of 'records.dart';

class _ProjectOverview extends StatelessWidget {
  const _ProjectOverview(this.id);

  final String id;

  @override
  Widget build(BuildContext context) => Obx(() {
    final project = app
        .of(Kind.project)
        .firstWhereOrNull((row) => row.id == id);
    final member = app.me.value;
    if (project == null || member == null) {
      return PageFrame(
        tr2('Project overview', 'نظرة عامة على المشروع'),
        const SizedBox(),
      );
    }

    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final ink = dark ? theme.colorScheme.onSurface : const Color(0xff142338);
    final secondary = dark
        ? theme.colorScheme.onSurfaceVariant
        : const Color(0xff52677c);
    final linked = app.records.where((row) => row.projectId == id).toList();
    Iterable<Entry> records(Kind kind) =>
        linked.where((row) => row.kind == kind);
    final reached = completedProjectStages(project);
    final next = ProjectStage.values.firstWhereOrNull(
      (stage) => !stageComplete(project, stage),
    );
    final tasks = records(Kind.task).toList();
    final files = records(Kind.file).length;
    final event = records(Kind.event).firstOrNull;
    final teamIds = _projectPeople(project, linked);
    final status = label(
      states[effectiveProjectStatus(
            project,
            linkedWorkStarted: linked.any(projectWorkStarted),
          )] ??
          const Label('Project', 'مشروع'),
    );
    final code = fieldText(project, 'code');
    final manager = fieldText(project, 'projectManager');
    final progress = _projectProgress(project, (
      tasks.length,
      tasks.where((row) => row.status == 'completed').length,
    ));
    final dates = [
      _projectDate(context, fieldText(project, 'start')),
      _projectDate(context, fieldText(project, 'due')),
    ].where((part) => part.isNotEmpty).join(' – ');
    final venue = [
      fieldText(project, 'venue'),
      if (event != null) fieldText(event, 'venue'),
    ].firstWhereOrNull((part) => part.isNotEmpty);
    final rows = <(Kind, IconData, String, String)>[
      (
        Kind.milestone,
        Icons.show_chart,
        tr2('Timeline', 'الجدول الزمني'),
        next == null
            ? tr2('Project milestones', 'مراحل المشروع')
            : '${tr2('Next milestone', 'المرحلة التالية')} · ${tr2(next.en, next.ar)}',
      ),
      (
        Kind.task,
        Icons.assignment_outlined,
        tr2('Project tasks', 'مهام المشروع'),
        tr2(
          'Design, production and site work',
          'التصميم والإنتاج والعمل الميداني',
        ),
      ),
      (
        Kind.file,
        Icons.folder_outlined,
        tr2('Project files', 'ملفات المشروع'),
        tr2('${numberFmt(files)} files', '${numberFmt(files)} ملفات'),
      ),
      (
        Kind.event,
        Icons.event_outlined,
        tr2('Event details', 'تفاصيل الفعالية'),
        event == null
            ? tr2('Project events', 'فعاليات المشروع')
            : titleOf(event),
      ),
      (
        Kind.message,
        Icons.chat_outlined,
        tr2('Project conversation', 'محادثة المشروع'),
        tr2('Project team messages', 'رسائل فريق المشروع'),
      ),
    ];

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
                      foregroundColor: ink,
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
                          fit: BoxFit.contain,
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            code.isEmpty ? tr2('Projects', 'المشاريع') : code,
                            style: TextStyle(color: secondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                children: [
                  Text(
                    tr2('Project overview', 'نظرة عامة على المشروع'),
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    [
                      fieldText(project, 'client'),
                      if (manager.isNotEmpty)
                        tr2('Managed by $manager', 'بإدارة $manager'),
                    ].where((part) => part.isNotEmpty).join('  /  '),
                    style: TextStyle(color: secondary),
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: ColoredBox(
                      color: navy,
                      child: CustomPaint(
                        painter: const _ProjectBannerPattern(),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 135),
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                [code, status]
                                    .where((part) => part.isNotEmpty)
                                    .join('  /  ')
                                    .toUpperCase(),
                                style: const TextStyle(
                                  color: Color(0xffe4edff),
                                  fontSize: 10,
                                  letterSpacing: 1.15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                titleOf(project),
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (dates.isNotEmpty || venue != null) ...[
                                const SizedBox(height: 10),
                                Text(
                                  [
                                    if (dates.isNotEmpty) dates,
                                    ?venue,
                                  ].join('  ·  '),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 17),
                  Text(
                    tr2('Delivery progress', 'تقدّم التسليم'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                    value: progress / 100,
                    minHeight: 5,
                    borderRadius: BorderRadius.circular(8),
                    color: dark ? aqua : navy,
                    backgroundColor: dark
                        ? const Color(0xff34465b)
                        : const Color(0xffdce3ef),
                    semanticsLabel: tr2('Delivery progress', 'تقدّم التسليم'),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    [
                      tr2(
                        '${numberFmt(progress)}% complete',
                        'اكتمل ${numberFmt(progress)}٪',
                      ),
                      if (ProjectStage.values.isNotEmpty)
                        tr2(
                          '${numberFmt(reached)} of ${numberFmt(ProjectStage.values.length)} milestones reached',
                          '${numberFmt(reached)} من ${numberFmt(ProjectStage.values.length)} مراحل مكتملة',
                        ),
                    ].join(' · '),
                    style: TextStyle(color: secondary, fontSize: 12),
                  ),
                  const SizedBox(height: 17),
                  for (final (kind, icon, title, description) in rows) ...[
                    if (member.role.sees(kind))
                      _ProjectOverviewRow(
                        icon,
                        title,
                        description,
                        () => Get.to(
                          () =>
                              kind == Kind.event &&
                                  records(Kind.event).length == 1
                              ? _ProjectEntryPage(project, event!.id)
                              : _ProjectSection(project, kind),
                        ),
                      ),
                    if (kind == Kind.milestone)
                      _ProjectOverviewRow(
                        Icons.groups_outlined,
                        tr2('Project team', 'فريق المشروع'),
                        tr2(
                          '${numberFmt(teamIds.length)} people',
                          '${numberFmt(teamIds.length)} أشخاص',
                        ),
                        () => Get.to(() => _ProjectTeam(project)),
                      ),
                  ],
                  _ProjectOverviewRow(
                    Icons.info_outline,
                    tr2('Project information', 'معلومات المشروع'),
                    tr2(
                      'Dates, ownership and budget',
                      'التواريخ والمسؤولية والميزانية',
                    ),
                    () => Get.to(() => _ProjectEntryPage(project, id)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  });
}

String _projectDate(BuildContext context, String raw) {
  final date = DateTime.tryParse(raw);
  return date == null
      ? raw
      : MaterialLocalizations.of(context).formatShortMonthDay(date.toLocal());
}

class _ProjectOverviewRow extends StatelessWidget {
  const _ProjectOverviewRow(
    this.icon,
    this.title,
    this.description,
    this.onTap, {
    this.badge,
  });

  final IconData icon;
  final String title, description;
  final VoidCallback? onTap;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final ink = dark ? colors.onSurface : navy;
    final radius = BorderRadius.circular(20);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomRight,
              colors: dark
                  ? const [Color(0xff263d51), Color(0xff1b2d40)]
                  : const [Color(0xfff8fbfc), Color(0xffccdde6)],
            ),
          ),
          child: ListTile(
            shape: RoundedRectangleBorder(borderRadius: radius),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            leading: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: dark ? colors.primaryContainer : const Color(0xffdbe8f0),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: ink, size: 22),
            ),
            title: Text(
              title,
              style: TextStyle(
                color: ink,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
            subtitle: Text(
              description,
              style: TextStyle(
                color: dark ? colors.onSurfaceVariant : const Color(0xff52677c),
                fontSize: 12,
              ),
            ),
            trailing:
                badge ??
                (onTap == null
                    ? null
                    : Icon(Icons.chevron_right, color: ink, size: 18)),
            onTap: onTap,
          ),
        ),
      ),
    );
  }
}

class _ProjectBannerPattern extends CustomPainter {
  const _ProjectBannerPattern();

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width, size.height);
    final length = size.height * 1.1;
    final paint = Paint()
      ..color = const Color(0xff21396d)
      ..strokeWidth = 7;
    for (var i = 0; i < 13; i++) {
      final angle = math.pi + i * math.pi / 26;
      final outer = origin + Offset(math.cos(angle), math.sin(angle)) * length;
      canvas.drawLine(origin, outer, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ProjectBannerPattern oldDelegate) => false;
}
