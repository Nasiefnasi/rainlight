part of 'records.dart';

void openProjectTimeline(Entry project) => Get.to(
  () => _ProjectSection(project, Kind.milestone),
  preventDuplicates: false,
);

void openStagesTimeline() =>
    Get.to(() => const _StagesTimeline(), preventDuplicates: false);

class _StagesTimeline extends StatefulWidget {
  const _StagesTimeline();

  @override
  State<_StagesTimeline> createState() => _StagesTimelineState();
}

class _StagesTimelineState extends State<_StagesTimeline> {
  String? selectedId;

  Future<void> selectProject(List<Entry> projects, String currentId) async {
    final started = startedProjectIds(app.records);
    final id = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .56,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            children: [
              Heading(tr2('Choose project', 'اختر مشروعًا')),
              for (final project in projects)
                ListTile(
                  leading: const Icon(Icons.folder_outlined),
                  title: Text(titleOf(project)),
                  trailing: project.id == currentId
                      ? const Icon(Icons.check)
                      : ProjectStatusBadge(
                          projectBucket(
                            project,
                            linkedWorkStarted: started.contains(project.id),
                          ),
                        ),
                  selected: project.id == currentId,
                  onTap: () => Navigator.pop(context, project.id),
                ),
            ],
          ),
        ),
      ),
    );
    if (id != null && mounted) setState(() => selectedId = id);
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final projects = app.of(Kind.project)..sort(newestProjectFirst);
    final project =
        projects.firstWhereOrNull((item) => item.id == selectedId) ??
        projects.firstWhereOrNull(
          (item) => effectiveProjectStatus(item) != 'completed',
        ) ??
        projects.firstOrNull;
    if (project == null) {
      return _ProjectPage(
        title: tr2('Project timeline', 'الجدول الزمني للمشروع'),
        brand: tr2('Stages', 'المراحل'),
        children: [
          Text(tr2('No projects available.', 'لا توجد مشاريع متاحة.')),
        ],
      );
    }
    return _ProjectSection(
      project,
      Kind.milestone,
      key: ValueKey(project.id),
      fromStagesShortcut: true,
      projectSelector: _ProjectOverviewRow(
        Icons.folder_outlined,
        tr2('Choose project', 'اختر مشروعًا'),
        titleOf(project),
        () => selectProject(projects, project.id),
      ),
    );
  });
}

class _ProjectStageRow extends StatefulWidget {
  const _ProjectStageRow(
    this.project,
    this.stage,
    this.member, {
    required this.last,
    required this.canEdit,
  });
  final Entry project;
  final ProjectStage stage;
  final Member member;
  final bool last, canEdit;

  @override
  State<_ProjectStageRow> createState() => _ProjectStageRowState();
}

class _ProjectStageRowState extends State<_ProjectStageRow> {
  bool saving = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    final stage = widget.stage;
    final complete = stageComplete(p, stage);
    final updates = StageAction.values.where((action) => action.stage == stage);
    final submitted = switch (stage) {
      ProjectStage.branding => hasStage(p, StageAction.brandingDone),
      ProjectStage.structure => hasStage(p, StageAction.structureDone),
      _ => false,
    };
    final theme = Theme.of(context);
    final allowed = updates.where(
      (action) =>
          widget.canEdit && canUpdateProjectStage(p, widget.member, action),
    );
    final resetAction = widget.canEdit
        ? projectStageResetAction(p, widget.member, stage)
        : null;
    final tapAction = resetAction ?? allowed.firstOrNull;
    final canToggle =
        stage != ProjectStage.clientApproval &&
        stage != ProjectStage.production &&
        tapAction != null;
    Future<void> save(StageAction action, {bool undo = false}) async {
      if (saving) return;
      setState(() => saving = true);
      await attempt(() async {
        final updated = await app.updateProjectStage(p, action, undo: undo);
        if (mounted &&
            effectiveProjectStatus(p) != 'completed' &&
            effectiveProjectStatus(updated) == 'completed') {
          notice(tr2('Project completed · 100%', 'اكتمل المشروع · ١٠٠٪'));
        }
      });
      if (mounted) setState(() => saving = false);
    }

    final marked = complete || submitted;
    final ring = marked
        ? const Color(0xff23745d)
        : theme.brightness == Brightness.dark
        ? aqua
        : const Color(0xff657e9b);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 42,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                if (!widget.last)
                  Positioned(
                    top: 21,
                    bottom: 0,
                    child: ColoredBox(
                      color: theme.colorScheme.outlineVariant,
                      child: const SizedBox(width: 1.5),
                    ),
                  ),
                Semantics(
                  button: canToggle,
                  toggled: canToggle ? marked : null,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: canToggle && !saving
                        ? () => save(tapAction, undo: resetAction != null)
                        : null,
                    child: Tooltip(
                      message: resetAction != null
                          ? tr2('Set  to pending', 'إعادة  إلى قيد الانتظار')
                          : tr2(stage.en, stage.ar),
                      child: SizedBox(
                        width: 42,
                        height: 42,
                        child: Center(
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: marked
                                  ? const Color(0xffe0f2eb)
                                  : theme.brightness == Brightness.dark
                                  ? theme.scaffoldBackgroundColor
                                  : const Color(0xfff0f5f7),
                              shape: BoxShape.circle,
                              border: Border.all(color: ring, width: 1.5),
                            ),
                            child: Icon(
                              marked ? Icons.check : Icons.schedule,
                              size: 14,
                              color: ring,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr2(stage.en, stage.ar),
                    style: theme.textTheme.titleSmall,
                  ),
                  if (complete &&
                      stage == ProjectStage.clientApproval &&
                      !hasStage(p, StageAction.clientApproval) &&
                      !hasStage(p, StageAction.clientApprovalRecorded))
                    Text(
                      tr2('Approved by the client', 'وافق العميل'),
                      style: theme.textTheme.bodySmall,
                    ),
                  if (!complete && !submitted)
                    Text(
                      stage == ProjectStage.clientApproval
                          ? tr2(
                              'Awaiting client approval',
                              'بانتظار موافقة العميل',
                            )
                          : tr2('Pending', 'قيد الانتظار'),
                      style: theme.textTheme.bodySmall,
                    ),
                  for (final action in updates.where(
                    (action) =>
                        action != StageAction.clientApproval || complete,
                  ))
                    if (stageUpdate(p, action) case final update?)
                      Text(
                        '${_stageStatus(action)} · ${app.person('${update['by']}')}'
                        '${_stageDate(update)}',
                        style: theme.textTheme.bodySmall,
                      ),
                  if (allowed.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final action in allowed)
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 30),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                              ),
                              shape: const StadiumBorder(),
                              side: BorderSide(
                                color: theme.colorScheme.outlineVariant,
                              ),
                              visualDensity: VisualDensity.compact,
                              textStyle: theme.textTheme.labelMedium,
                            ),
                            onPressed: saving ? null : () => save(action),
                            child: Text(switch (action) {
                              StageAction.brandingAccepted ||
                              StageAction.structureAccepted => tr2(
                                'Accept design',
                                'اعتماد التصميم',
                              ),
                              StageAction.presentation => tr2(
                                'Mark presentation sent',
                                'تأكيد إرسال العرض',
                              ),
                              StageAction.clientApprovalRecorded => tr2(
                                'Record client approval',
                                'تسجيل موافقة العميل',
                              ),
                              StageAction.production => tr2(
                                'Approve production file',
                                'اعتماد ملف الإنتاج',
                              ),
                              _ => tr2('Mark as done', 'تحديد كمكتمل'),
                            }),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _stageStatus(StageAction action) => switch (action) {
  StageAction.brandingDone ||
  StageAction.structureDone => tr2('Design marked done', 'اكتمل التصميم'),
  StageAction.brandingAccepted ||
  StageAction.structureAccepted => tr2('Accepted', 'معتمد'),
  StageAction.presentation => tr2('Presentation sent', 'تم إرسال العرض'),
  StageAction.clientApproval => tr2('Approved by client', 'وافق العميل'),
  StageAction.clientApprovalRecorded => tr2(
    'Client approval recorded by',
    'سجّل موافقة العميل',
  ),
  StageAction.production => tr2('File approved', 'تم اعتماد الملف'),
  StageAction.planning => tr2('Completed', 'مكتمل'),
};

class ProjectWorkflowUpdates extends StatelessWidget {
  const ProjectWorkflowUpdates({super.key});

  @override
  Widget build(BuildContext context) => Obx(() {
    final member = app.me.value;
    if (member == null) return const SizedBox.shrink();
    final pending = [
      for (final project in app.of(Kind.project))
        if (project.assignees.contains(member.uid) || member.role.adminAccess)
          for (final (done, accepted) in [
            (StageAction.brandingDone, StageAction.brandingAccepted),
            (StageAction.structureDone, StageAction.structureAccepted),
          ])
            if (!hasStage(project, accepted) &&
                stageUpdate(project, done) != null)
              (project, done, stageUpdate(project, done)!),
    ]..sort((a, b) => '${b.$3['at']}'.compareTo('${a.$3['at']}'));
    if (pending.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Heading(tr2('Design updates', 'تحديثات التصميم')),
        for (final (project, done, update) in pending)
          _ProjectOverviewRow(
            Icons.notifications_outlined,
            '${titleOf(project)} · ${tr2(done.stage.en, done.stage.ar)}',
            tr2(
              '${app.person('${update['by']}')} marked the design done',
              'أكمل ${app.person('${update['by']}')} التصميم',
            ),
            () => openProjectTimeline(project),
          ),
      ],
    );
  });
}

String _stageDate(Map update) {
  final date = DateTime.tryParse('${update['at']}');
  return date == null ? '' : ' · ${dateFmt(date.toLocal())}';
}
