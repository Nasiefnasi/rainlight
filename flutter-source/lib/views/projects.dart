part of 'records.dart';

class _ProjectsView extends StatefulWidget {
  const _ProjectsView({this.initialBucket = ProjectBucket.active});

  final ProjectBucket initialBucket;

  @override
  State<_ProjectsView> createState() => _ProjectsViewState();
}

class _ProjectsViewState extends State<_ProjectsView> {
  late ProjectBucket _filter = widget.initialBucket;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _caption(ProjectBucket filter) => switch (filter) {
    ProjectBucket.active => tr2('Active', 'نشطة'),
    ProjectBucket.upcoming => tr2('Upcoming', 'قادمة'),
    ProjectBucket.completed => tr2('Completed', 'مكتملة'),
  };

  Future<void> _create() async {
    final project = await Get.to<Entry>(() => const EntryForm(Kind.project));
    if (project == null || !mounted) return;
    setState(() {
      _search.clear();
      _filter = projectBucket(project);
    });
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final member = app.me.value;
    if (member == null || !member.role.sees(Kind.project)) {
      return const Scaffold();
    }
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final ink = dark ? theme.colorScheme.onSurface : navy;
    final muted = dark
        ? theme.colorScheme.onSurfaceVariant
        : const Color(0xff52637d);
    final canCreate = member.role.creates(Kind.project);
    final started = startedProjectIds(app.records);
    final projects = app.of(Kind.project);
    final bucketProjects =
        projects
            .where(
              (p) =>
                  projectBucket(p, linkedWorkStarted: started.contains(p.id)) ==
                  _filter,
            )
            .toList()
          ..sort(newestProjectFirst);
    final count = numberFmt(bucketProjects.length);
    final noun = bucketProjects.length == 1 ? 'project' : 'projects';
    final summary = switch (_filter) {
      ProjectBucket.active => tr2(
        '$count active $noun',
        '$count من المشاريع النشطة',
      ),
      ProjectBucket.upcoming => tr2(
        '$count upcoming $noun',
        '$count من المشاريع القادمة',
      ),
      ProjectBucket.completed => tr2(
        '$count completed $noun',
        '$count من المشاريع المكتملة',
      ),
    };
    final query = _search.text.trim().toLowerCase();
    final taskCounts = <String, (int, int)>{};
    for (final task in app.of(Kind.task)) {
      final (total, completed) = taskCounts[task.projectId] ?? (0, 0);
      taskCounts[task.projectId] = (
        total + 1,
        completed + (task.status == 'completed' ? 1 : 0),
      );
    }
    final rows = bucketProjects.where((project) {
      return [
        titleOf(project),
        project.title,
        fieldText(project, 'client'),
        fieldText(project, 'code'),
        project.id,
      ].join(' ').toLowerCase().contains(query);
    }).toList();
    final buttonStyle = IconButton.styleFrom(
      backgroundColor: dark ? const Color(0xff233a55) : const Color(0xffdfeaf0),
      foregroundColor: ink,
    );

    return Scaffold(
      backgroundColor: dark
          ? theme.scaffoldBackgroundColor
          : const Color(0xffeef3f5),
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
                    icon: const BackButtonIcon(),
                    style: buttonStyle,
                    onPressed: () => Navigator.maybePop(context),
                  ),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Image.asset(
                          'assets/brand/logo.png',
                          width: 31,
                          height: 43,
                          fit: BoxFit.contain,
                        ),
                        const SizedBox(width: 9),
                        Flexible(
                          child: Text(
                            tr2('Workspace', 'مساحة العمل'),
                            style: TextStyle(
                              color: muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (canCreate)
                    IconButton(
                      tooltip: tr2('Create project', 'إنشاء مشروع'),
                      icon: const Icon(Icons.add),
                      style: buttonStyle,
                      onPressed: _create,
                    )
                  else
                    const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 24),
                children: [
                  Text(
                    tr2('Projects', 'المشاريع'),
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(summary, style: TextStyle(color: muted)),
                  const SizedBox(height: 13),
                  TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: rainlightFieldDecoration(
                      context,
                      null,
                      Icons.search,
                      hintText: tr2(
                        'Search projects or clients',
                        'ابحث عن المشاريع أو العملاء',
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final filter in ProjectBucket.values)
                        ChoiceChip(
                          label: Text(_caption(filter)),
                          selected: filter == _filter,
                          onSelected: (_) => setState(() => _filter = filter),
                          showCheckmark: false,
                          side: BorderSide.none,
                          selectedColor: navy,
                          backgroundColor: dark
                              ? const Color(0xff233a55)
                              : const Color(0xfff3f5fa),
                          shape: const StadiumBorder(),
                          labelStyle: TextStyle(
                            color: filter == _filter ? Colors.white : muted,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (rows.isEmpty)
                    Panel(
                      child: Text(
                        tr2('No matching projects.', 'لا توجد مشاريع مطابقة.'),
                      ),
                    ),
                  for (final project in rows)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ProjectCard(
                        project: project,
                        bucket: _filter,
                        tasks: taskCounts[project.id] ?? (0, 0),
                      ),
                    ),
                  if (canCreate)
                    RainlightCreateButton(
                      onPressed: _create,
                      label: tr2('Create project', 'إنشاء مشروع'),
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

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.project,
    required this.bucket,
    required this.tasks,
  });

  final Entry project;
  final ProjectBucket bucket;
  final (int, int) tasks;

  int get _progress => _projectProgress(project, tasks);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final ink = dark ? theme.colorScheme.onSurface : navy;
    final muted = dark
        ? theme.colorScheme.onSurfaceVariant
        : const Color(0xff52637d);
    final metadata = [
      fieldText(project, 'code'),
      fieldText(project, 'client'),
    ].where((value) => value.isNotEmpty).join('  /  ');
    final progress = _progress;
    return Material(
      color: dark ? theme.colorScheme.surfaceContainer : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: BorderSide(
          color: dark
              ? theme.colorScheme.outlineVariant
              : const Color(0xffd7e1ed),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openRecord(project),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (metadata.isNotEmpty) ...[
                Text(
                  metadata,
                  style: TextStyle(
                    color: muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                titleOf(project),
                style: theme.textTheme.titleLarge?.copyWith(
                  color: ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 7),
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: ProjectStatusBadge(bucket),
                    ),
                  ),
                  Text(
                    '${numberFmt(progress)}%',
                    style: TextStyle(color: muted, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: progress / 100,
                semanticsLabel: tr2('Project progress', 'تقدّم المشروع'),
                minHeight: 5,
                borderRadius: BorderRadius.circular(5),
                color: dark ? const Color(0xff9bbbd6) : navy,
                backgroundColor: dark
                    ? const Color(0xff33435b)
                    : const Color(0xffdce2f1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

int _projectProgress(Entry project, (int, int) tasks) {
  final workflowProgress = projectWorkflowPercent(project);
  if (workflowProgress != null) return workflowProgress;
  final recorded = double.tryParse(fieldText(project, 'progress'));
  if (recorded != null && recorded.isFinite) {
    return recorded.clamp(0, 100).round();
  }
  final (total, completed) = tasks;
  return total == 0 ? 0 : (100 * completed / total).round();
}

class ProjectStatusBadge extends StatelessWidget {
  const ProjectStatusBadge(this.bucket, {super.key});

  final ProjectBucket bucket;

  @override
  Widget build(BuildContext context) {
    final (status, tone, ink) = switch (bucket) {
      ProjectBucket.active => (
        tr2('Active', 'نشط'),
        const Color(0xffdff3e7),
        const Color(0xff14532d),
      ),
      ProjectBucket.upcoming => (
        tr2('Upcoming', 'قادم'),
        const Color(0xffffefda),
        const Color(0xff874000),
      ),
      ProjectBucket.completed => (
        tr2('Completed', 'مكتمل'),
        const Color(0xffe8ecf6),
        navy,
      ),
    };
    return DecoratedBox(
      decoration: ShapeDecoration(color: tone, shape: const StadiumBorder()),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          status,
          style: TextStyle(
            color: ink,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
