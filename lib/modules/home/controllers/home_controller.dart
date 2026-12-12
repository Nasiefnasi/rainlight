import 'package:get/get.dart';
import '../../../controllers/app_controller.dart';
import '../../../models/domain.dart';
import '../models/home_model.dart';

class HomeController extends GetxController {
  final AppController workspace;
  final selected = HomeTab.dashboard.obs;
  HomeController(this.workspace);

  void select(
    HomeTab tab,
    Member member, {
    required void Function() create,
    required void Function() calendar,
  }) {
    if (tab == HomeTab.create) {
      create();
      return;
    }
    if (tab == HomeTab.people && !member.role.leads) {
      calendar();
      return;
    }
    selected.value = tab;
  }

  HomeDashboardModel dashboard(Member member) {
    final role = member.role,
        today = DateTime.now().toIso8601String().split('T').first;
    final projects = workspace.of(Kind.project),
        tasks = workspace.of(Kind.task),
        events = workspace.of(Kind.event)
          ..sort(
            (a, b) => (a.fields['date'] ?? '').toString().compareTo(
              (b.fields['date'] ?? '').toString(),
            ),
          );
    final reviews = workspace
        .of(Kind.artwork)
        .where((e) => ['internalReview', 'clientReview'].contains(e.status))
        .toList();
    final upcoming = events
        .where(
          (e) =>
              (e.fields['date'] ?? '').toString().compareTo(today) >= 0 &&
              e.status != 'completed',
        )
        .toList();
    final myTasks = tasks
        .where(
          (e) => e.assignees.contains(member.uid) && e.status != 'completed',
        )
        .toList();
    final pick = role == Role.client
        ? reviews.firstOrNull
        : role == Role.employee
        ? myTasks.firstOrNull
        : upcoming.firstOrNull;
    final metrics = switch (role) {
      Role.employee => [
        (
          tr2('Tasks due today', 'مهام اليوم'),
          myTasks.where((r) => r.fields['due'] == today).length,
          Kind.task,
        ),
        (
          tr2('Upcoming events', 'الفعاليات القادمة'),
          upcoming.length,
          Kind.event,
        ),
      ],
      Role.teamLeader => [
        (
          tr2('Crew on site', 'الطاقم في الموقع'),
          workspace
              .of(Kind.attendance)
              .where((r) => r.status == 'checkedIn')
              .length,
          Kind.attendance,
        ),
        (
          tr2('Setup checks', 'فحوصات التجهيز'),
          workspace.of(Kind.checklist).where((r) => r.status == 'open').length,
          Kind.checklist,
        ),
      ],
      Role.client => [
        (tr2('Your projects', 'مشاريعك'), projects.length, Kind.project),
        (
          tr2('Awaiting review', 'بانتظار مراجعتك'),
          reviews.where((r) => r.status == 'clientReview').length,
          Kind.artwork,
        ),
      ],
      Role.admin || Role.superAdmin => [
        (
          tr2('Active projects', 'المشاريع النشطة'),
          projects.where((r) => r.status != 'completed').length,
          Kind.project,
        ),
        (
          tr2('Pending leave approvals', 'موافقات الإجازة المعلقة'),
          workspace.of(Kind.leave).where((r) => r.status == 'pending').length,
          Kind.leave,
        ),
      ],
      _ => [
        (
          tr2('Active projects', 'المشاريع النشطة'),
          projects.where((r) => r.status != 'completed').length,
          Kind.project,
        ),
        (
          tr2('Pending reviews', 'المراجعات المعلقة'),
          reviews.length,
          Kind.artwork,
        ),
      ],
    };
    final shortcuts = switch (role) {
      Role.client => [Kind.project, Kind.artwork, Kind.message, Kind.file],
      Role.designer3d || Role.graphicDesigner => [
        Kind.task,
        Kind.artwork,
        Kind.file,
        Kind.project,
      ],
      Role.sales => [Kind.task, Kind.contact, Kind.message, Kind.project],
      Role.hr => [Kind.attendance, Kind.leave, Kind.contact, Kind.report],
      Role.outsideEmployee => [Kind.task, Kind.event, Kind.attendance],
      Role.employee => [Kind.task, Kind.attendance, Kind.report, Kind.leave],
      Role.teamLeader => [
        Kind.checklist,
        Kind.task,
        Kind.equipment,
        Kind.attendance,
      ],
      Role.admin || Role.superAdmin => [
        Kind.artwork,
        Kind.printJob,
        Kind.expense,
        Kind.leave,
      ],
      _ => [Kind.project, Kind.message, Kind.announcement, Kind.department],
    };
    final schedule = role == Role.client
        ? [...reviews, ...workspace.of(Kind.message)]
        : [...myTasks, ...upcoming, ...workspace.of(Kind.milestone)];
    return HomeDashboardModel(
      metrics: metrics,
      shortcuts: shortcuts,
      featured: pick,
      schedule: schedule,
    );
  }
}
