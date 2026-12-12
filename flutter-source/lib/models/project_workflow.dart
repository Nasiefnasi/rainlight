import 'domain.dart';

enum ProjectStage {
  planning('Planning', 'التخطيط'),
  branding('2D Branding', 'الهوية ثنائية الأبعاد'),
  structure('3D Structure', 'الهيكل ثلاثي الأبعاد'),
  presentation('Presentation', 'العرض'),
  clientApproval('Client Approval', 'موافقة العميل'),
  production('Production File', 'ملف الإنتاج');

  const ProjectStage(this.en, this.ar);
  final String en, ar;
}

enum StageAction {
  planning(ProjectStage.planning),
  brandingDone(ProjectStage.branding),
  brandingAccepted(ProjectStage.branding),
  structureDone(ProjectStage.structure),
  structureAccepted(ProjectStage.structure),
  presentation(ProjectStage.presentation),
  clientApproval(ProjectStage.clientApproval),
  clientApprovalRecorded(ProjectStage.clientApproval),
  production(ProjectStage.production);

  const StageAction(this.stage);
  final ProjectStage stage;
  String get key => 'workflow_$name';
}

Map? stageUpdate(Entry project, StageAction action) {
  final update = project.fields[action.key];
  return update is Map ? update : null;
}

bool hasStage(Entry project, StageAction action) =>
    stageUpdate(project, action) != null;

bool projectClientApproved(Entry project) =>
    hasStage(project, StageAction.clientApproval) ||
    hasStage(project, StageAction.clientApprovalRecorded) ||
    project.fields.entries.any(
      (field) =>
          field.key.startsWith('clientReview.') &&
          field.value is Map &&
          (field.value as Map)['approvedAt'] is String,
    );

bool stageComplete(Entry p, ProjectStage stage) => switch (stage) {
  ProjectStage.planning => hasStage(p, StageAction.planning),
  ProjectStage.branding => hasStage(p, StageAction.brandingAccepted),
  ProjectStage.structure => hasStage(p, StageAction.structureAccepted),
  ProjectStage.presentation => hasStage(p, StageAction.presentation),
  ProjectStage.clientApproval => projectClientApproved(p),
  ProjectStage.production => hasStage(p, StageAction.production),
};

int completedProjectStages(Entry project) =>
    ProjectStage.values.where((stage) => stageComplete(project, stage)).length;

String effectiveProjectStatus(Entry entry, {bool linkedWorkStarted = false}) {
  if (entry.kind != Kind.project) return entry.status;
  if (entry.status == 'completed' ||
      completedProjectStages(entry) == ProjectStage.values.length) {
    return 'completed';
  }
  final progress = double.tryParse('${entry.fields['progress']}');
  if (entry.status == 'active' ||
      linkedWorkStarted ||
      (progress != null && progress.isFinite && progress > 0) ||
      projectClientApproved(entry) ||
      StageAction.values.any((stage) => hasStage(entry, stage))) {
    return 'active';
  }
  return entry.status;
}

enum ProjectBucket { active, upcoming, completed }

ProjectBucket projectBucket(Entry project, {bool linkedWorkStarted = false}) =>
    switch (effectiveProjectStatus(
      project,
      linkedWorkStarted: linkedWorkStarted,
    )) {
      'completed' => ProjectBucket.completed,
      'active' => ProjectBucket.active,
      _ => ProjectBucket.upcoming,
    };

bool projectWorkStarted(Entry entry) => switch (entry.kind) {
  Kind.task => const {'active', 'review', 'completed'}.contains(entry.status),
  Kind.artwork => const {
    'internalReview',
    'clientReview',
    'revisionRequested',
    'approved',
  }.contains(entry.status),
  Kind.milestone => entry.status == 'completed',
  Kind.event => const {'active', 'completed'}.contains(entry.status),
  Kind.checklist => entry.status == 'verified',
  _ => false,
};

Set<String> startedProjectIds(Iterable<Entry> records) => {
  for (final entry in records)
    if (entry.projectId.isNotEmpty && projectWorkStarted(entry))
      entry.projectId,
};

int newestProjectFirst(Entry a, Entry b) {
  final created = b.created.compareTo(a.created);
  return created == 0 ? b.id.compareTo(a.id) : created;
}

int? projectWorkflowPercent(Entry project) {
  if (effectiveProjectStatus(project) == 'completed') return 100;
  if (project.fields['workflowVersion'] != 1 &&
      !StageAction.values.any(
        (action) =>
            action.stage != ProjectStage.clientApproval &&
            hasStage(project, action),
      )) {
    return null;
  }
  return (100 * completedProjectStages(project) / ProjectStage.values.length)
      .round();
}

bool canUpdateProjectStage(Entry p, Member member, StageAction action) {
  if (p.kind != Kind.project || !p.visible(member) || hasStage(p, action)) {
    return false;
  }
  final assigned = p.assignees.contains(member.uid);
  final lead =
      member.role.manages || (assigned && member.role == Role.teamLeader);
  final designer =
      assigned &&
      (member.role == Role.graphicDesigner || member.role == Role.designer3d);
  return switch (action) {
    StageAction.planning => lead,
    StageAction.brandingDone =>
      assigned &&
          member.role == Role.graphicDesigner &&
          !hasStage(p, StageAction.brandingAccepted),
    StageAction.structureDone =>
      assigned &&
          member.role == Role.designer3d &&
          !hasStage(p, StageAction.structureAccepted),
    StageAction.brandingAccepted || StageAction.structureAccepted => lead,
    StageAction.presentation =>
      lead &&
          hasStage(p, StageAction.brandingAccepted) &&
          hasStage(p, StageAction.structureAccepted),
    StageAction.clientApproval => false,
    StageAction.clientApprovalRecorded =>
      (member.role == Role.superAdmin ||
              assigned && member.role == Role.teamLeader) &&
          !projectClientApproved(p) &&
          canClientReviewProject(p),
    StageAction.production =>
      (assigned && member.role == Role.teamLeader || designer) &&
          projectClientApproved(p),
  };
}

StageAction? projectStageResetAction(
  Entry project,
  Member member,
  ProjectStage stage,
) {
  if (project.kind != Kind.project || !project.visible(member)) return null;
  final assigned = project.assignees.contains(member.uid);
  final lead =
      member.role.manages || (assigned && member.role == Role.teamLeader);

  StageAction? reset(StageAction action, bool permitted) =>
      permitted && hasStage(project, action) ? action : null;
  return switch (stage) {
    ProjectStage.planning => reset(StageAction.planning, lead),
    ProjectStage.branding =>
      reset(StageAction.brandingAccepted, lead) ??
          (!hasStage(project, StageAction.brandingAccepted)
              ? reset(
                  StageAction.brandingDone,
                  lead || assigned && member.role == Role.graphicDesigner,
                )
              : null),
    ProjectStage.structure =>
      reset(StageAction.structureAccepted, lead) ??
          (!hasStage(project, StageAction.structureAccepted)
              ? reset(
                  StageAction.structureDone,
                  lead || assigned && member.role == Role.designer3d,
                )
              : null),
    ProjectStage.presentation => reset(StageAction.presentation, lead),
    ProjectStage.clientApproval || ProjectStage.production => null,
  };
}

Entry changeProjectStage(
  Entry latest,
  Entry expected,
  Member member,
  StageAction action, {
  bool undo = false,
}) {
  if (!undo) {
    if (!canUpdateProjectStage(latest, member, action)) {
      throw StateError('conflict');
    }
    return latest.next(latest.status, stageChanges(action, member));
  }
  if (projectStageResetAction(latest, member, action.stage) != action ||
      stageUpdate(latest, action)?['at'] !=
          stageUpdate(expected, action)?['at']) {
    throw StateError('conflict');
  }

  final cleared = {...latest.fields}..remove(action.key);
  if (action == StageAction.brandingAccepted) {
    cleared.remove(StageAction.brandingDone.key);
  }
  if (action == StageAction.structureAccepted) {
    cleared.remove(StageAction.structureDone.key);
  }
  return Entry.from(latest.id, {
    ...latest.next(latest.status, {}).json,
    'fields': cleared,
  });
}

Data stageChanges(StageAction action, Member member) => {
  action.key: {
    'by': member.uid,
    'at': DateTime.now().toUtc().toIso8601String(),
  },
};

bool canClientReviewProject(Entry project) =>
    project.fields['workflowVersion'] != 1 ||
    hasStage(project, StageAction.presentation);
