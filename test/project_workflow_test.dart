import 'package:flutter_test/flutter_test.dart';
import 'package:rainlight_application/data/workspace.dart';
import 'package:rainlight_application/models/domain.dart';
import 'package:rainlight_application/models/project_workflow.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Member person(Role role) => Member(
    uid: role.name,
    org: 'test',
    name: role.name,
    email: '',
    role: role,
  );

  test(
    'assigned designers, lead and client update one shared workflow',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final workspace = DemoWorkspace(
        prefs,
        namespace: 'stages',
        seeded: false,
      );
      final admin = person(Role.superAdmin);
      final lead = person(Role.teamLeader);
      final graphic = person(Role.graphicDesigner);
      final modeler = person(Role.designer3d);
      final client = person(Role.client);
      final now = DateTime.now();
      final people = [lead.uid, graphic.uid, modeler.uid, client.uid];
      final project = Entry(
        id: 'icp',
        kind: Kind.project,
        title: 'ICP',
        owner: admin.uid,
        projectId: '',
        status: 'planning',
        readers: [admin.uid, ...people],
        assignees: people,
        fields: {'workflowVersion': 1},
        created: now,
        updated: now,
      );
      await workspace.create(admin, project);
      expect(projectBucket(project), ProjectBucket.upcoming);
      final art = Entry(
        id: 'art',
        kind: Kind.artwork,
        title: 'Presentation',
        owner: graphic.uid,
        projectId: project.id,
        status: 'clientReview',
        readers: project.readers,
        assignees: [graphic.uid],
        fields: {},
        created: now,
        updated: now,
      );
      workspace.rows.add(art);
      expect(
        (await workspace.watch(graphic).first).map((row) => row.id),
        contains(project.id),
      );
      await expectLater(
        workspace.updateProjectStage(
          modeler,
          project,
          StageAction.brandingDone,
        ),
        throwsStateError,
      );
      await expectLater(
        workspace.updateProjectStage(lead, project, StageAction.production),
        throwsStateError,
      );
      await expectLater(
        workspace.approveClientEvent(client, project, [art]),
        throwsStateError,
      );

      await workspace.updateProjectStage(
        graphic,
        project,
        StageAction.brandingDone,
      );
      final started = workspace.rows.singleWhere((row) => row.id == project.id);
      expect(projectWorkflowPercent(started), 0);
      expect(projectBucket(started), ProjectBucket.active);
      await workspace.updateProjectStage(admin, project, StageAction.planning);
      await workspace.updateProjectStage(
        lead,
        project,
        StageAction.structureAccepted,
      );
      await expectLater(
        workspace.updateProjectStage(
          modeler,
          project,
          StageAction.structureDone,
        ),
        throwsStateError,
      );
      await workspace.updateProjectStage(
        lead,
        project,
        StageAction.brandingAccepted,
      );
      await workspace.updateProjectStage(
        lead,
        project,
        StageAction.presentation,
      );
      final presented = workspace.rows.singleWhere(
        (row) => row.id == project.id,
      );
      await expectLater(
        workspace.updateProjectStage(
          graphic,
          presented,
          StageAction.presentation,
          undo: true,
        ),
        throwsStateError,
      );
      await workspace.updateProjectStage(
        lead,
        presented,
        StageAction.presentation,
        undo: true,
      );
      final pending = workspace.rows.singleWhere((row) => row.id == project.id);
      expect(stageComplete(pending, ProjectStage.presentation), isFalse);
      await expectLater(
        workspace.approveClientEvent(client, project, [art]),
        throwsStateError,
      );
      await workspace.updateProjectStage(
        lead,
        pending,
        StageAction.presentation,
      );
      Entry current() =>
          workspace.rows.singleWhere((row) => row.id == project.id);
      await expectLater(
        workspace.updateProjectStage(
          graphic,
          current(),
          StageAction.clientApprovalRecorded,
        ),
        throwsStateError,
      );
      await workspace.updateProjectStage(
        lead,
        current(),
        StageAction.clientApprovalRecorded,
      );
      expect(
        stageUpdate(current(), StageAction.clientApprovalRecorded)?['by'],
        lead.uid,
      );
      expect((await workspace.clientReviews(client).first)[project.id], isNull);
      await workspace.approveClientEvent(client, current(), [art]);
      expect(
        stageUpdate(current(), StageAction.clientApproval)?['by'],
        client.uid,
      );
      expect(
        projectStageResetAction(current(), lead, ProjectStage.clientApproval),
        isNull,
      );
      expect(
        projectStageResetAction(current(), lead, ProjectStage.production),
        isNull,
      );
      await workspace.updateProjectStage(
        lead,
        current(),
        StageAction.brandingAccepted,
        undo: true,
      );
      expect(hasStage(current(), StageAction.brandingDone), isFalse);
      expect(stageComplete(current(), ProjectStage.branding), isFalse);
      await workspace.updateProjectStage(
        graphic,
        current(),
        StageAction.brandingDone,
      );
      await workspace.updateProjectStage(
        lead,
        current(),
        StageAction.brandingAccepted,
      );
      await workspace.updateProjectStage(
        modeler,
        project,
        StageAction.production,
      );
      final saved = (await DemoWorkspace(
        prefs,
        namespace: 'stages',
        seeded: false,
      ).watch(admin).first).singleWhere((row) => row.id == project.id);
      expect(
        ProjectStage.values.every((stage) => stageComplete(saved, stage)),
        isTrue,
      );
      expect(stageUpdate(saved, StageAction.brandingDone)?['by'], graphic.uid);
      expect(
        stageUpdate(saved, StageAction.structureAccepted)?['by'],
        lead.uid,
      );
      expect(stageUpdate(saved, StageAction.clientApproval)?['by'], client.uid);
      expect(effectiveProjectStatus(saved), 'completed');
      expect(projectWorkflowPercent(saved), 100);
      await workspace.updateProjectStage(
        lead,
        current(),
        StageAction.presentation,
        undo: true,
      );
      expect(effectiveProjectStatus(current()), 'active');
      expect(projectWorkflowPercent(current()), 83);
    },
  );
}
