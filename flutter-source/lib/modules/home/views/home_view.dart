import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../controllers/app_controller.dart';
import '../../../models/domain.dart';
import '../../../models/project_workflow.dart';
import '../../../views/records.dart';
import '../../pavilion/views/pavilion_home.dart';
import '../../client/views/client_shell.dart';
import '../../access/views/guest_grant_view.dart';
import '../../../views/session.dart';
import '../../../views/style.dart';

import '../controllers/home_controller.dart';
import '../models/home_model.dart';
import 'bottom_navigation.dart';
import 'admin_home.dart';
import 'admin_workspace_pages.dart';
import 'graphic_design_queue.dart';
import 'people_directory.dart';
import 'super_admin_home.dart';

class HomeShell extends StatelessWidget {
  const HomeShell({super.key});
  void quick(BuildContext context, Member m) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          Heading(tr2('Quick create', 'إنشاء سريع')),
          for (final k
              in (m.role == Role.admin
                      ? [Kind.project, Kind.task, Kind.announcement]
                      : Kind.values)
                  .where(
                    (kind) =>
                        kind != Kind.clientContact && m.role.creates(kind),
                  ))
            ListTile(
              leading: Icon(iconFor(k)),
              title: Text(
                k == Kind.leave
                    ? tr2('Apply for leave', 'طلب إجازة')
                    : label(modules[k]!.label),
              ),
              onTap: () {
                Navigator.pop(ctx);
                Get.to(() => EntryForm(k));
              },
            ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext c) {
    final m = app.me.value;
    if (m == null) return const SizedBox();
    if ((app.offline || !app.demo) && m.role == Role.outsideEmployee) {
      return _EventCrewHome(m);
    }
    if (m.role == Role.client) return ClientShell(member: m);
    if (m.role == Role.superAdmin) {
      return SuperAdminHome(
        member: m,
        onProfile: () => Get.to(
          () => PageFrame(tr2('Profile', 'الملف الشخصي'), const ProfileView()),
        ),
        onCreate: () => quick(c, m),
        onWorkspace: () => Get.to(
          () =>
              PageFrame(tr2('Workspace', 'مساحة العمل'), const WorkspaceView()),
        ),
        onPeople: () => Get.to(() => const PeopleDirectory()),
        onReports: () => Get.to(() => const ReportsView()),
      );
    }
    return GetX<HomeController>(
      tag: m.uid,
      init: HomeController(app),
      builder: (controller) {
        final tab = controller.selected.value;
        final isAdmin = m.role == Role.admin;
        final items = [
          (HomeTab.dashboard, Icons.home_outlined, tr2('Home', 'الرئيسية')),
          isAdmin
              ? (
                  HomeTab.workspace,
                  Icons.folder_outlined,
                  tr2('Projects', 'المشاريع'),
                )
              : (
                  HomeTab.workspace,
                  Icons.grid_view,
                  tr2('Workspace', 'مساحة العمل'),
                ),
          (HomeTab.create, Icons.add_circle_outline, tr2('New', 'إنشاء')),
          (
            HomeTab.people,
            isAdmin
                ? Icons.bar_chart_outlined
                : m.role.leads
                ? Icons.groups_outlined
                : Icons.calendar_month_outlined,
            isAdmin
                ? tr2('Reports', 'التقارير')
                : m.role.leads
                ? tr2('Team', 'الفريق')
                : tr2('Calendar', 'التقويم'),
          ),
          (HomeTab.profile, Icons.person_outline, tr2('Profile', 'حسابي')),
        ];
        final index = items.indexWhere((item) => item.$1 == tab);
        void select(int index) {
          FocusManager.instance.primaryFocus?.unfocus();
          if (isAdmin && items[index].$1 == HomeTab.workspace) {
            openList(Kind.project);
            return;
          }
          if (isAdmin && items[index].$1 == HomeTab.people) {
            Get.to(() => const AdminReports());
            return;
          }
          controller.select(
            items[index].$1,
            m,
            create: () => quick(c, m),
            calendar: () => openList(Kind.event),
          );
        }

        final body = switch (tab) {
          HomeTab.workspace => const WorkspaceView(),
          HomeTab.people => const TeamView(),
          HomeTab.profile when m.role == Role.admin => AdminProfile(
            member: m,
            onBack: () => select(0),
          ),
          HomeTab.profile => const ProfileView(),
          _ when m.role == Role.admin => AdminHome(
            onWorkspace: () => Get.to(
              () => PageFrame(
                tr2('Workspace', 'مساحة العمل'),
                const WorkspaceView(),
              ),
            ),
          ),
          _ when app.demo && m.role == Role.designer3d => PavilionDesignerHome(
            m,
          ),
          _ => Dashboard(m),
        };
        return Scaffold(
          body: SafeArea(
            top: tab != HomeTab.dashboard,
            bottom: false,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1050),
                child: body,
              ),
            ),
          ),
          bottomNavigationBar: RainlightBottomNavigation(
            selectedIndex: index,
            onSelected: select,
            destinations: [
              for (final item in items) (icon: item.$2, label: item.$3),
            ],
          ),
        );
      },
    );
  }
}

class _EventCrewHome extends StatelessWidget {
  final Member member;
  const _EventCrewHome(this.member);
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Obx(() {
        final until = app.accessUntil.value;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Brand(),
            const SizedBox(height: 24),
            Text(
              member.name,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            if (until != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  '${tr2("Access ends", "ينتهي الوصول")} ${DateFormat.yMMMd().add_jm().format(until.toLocal())}',
                ),
              ),
            Heading(tr2('My event assignments', 'مهامي في الفعاليات')),
            if (app.loading.value)
              const LinearProgressIndicator()
            else if (app.problem.value.isNotEmpty)
              Text(app.problem.value)
            else if (app.records.isEmpty)
              Text(
                tr2(
                  'Your manager has not assigned any work yet.',
                  'لم يسند إليك مديرك أي عمل بعد.',
                ),
              ),
            for (final entry in app.records)
              Card(
                child: ExpansionTile(
                  leading: Icon(iconFor(entry.kind)),
                  title: Text(titleOf(entry)),
                  subtitle: Text(label(modules[entry.kind]!.label)),
                  children: [
                    StateBadge(entry.status),
                    for (final spec in modules[entry.kind]!.fields)
                      if (fieldText(entry, spec.key).isNotEmpty)
                        ListTile(
                          title: Text(label(spec.label)),
                          subtitle: Text(
                            displayValue(fieldText(entry, spec.key), spec.type),
                          ),
                        ),
                  ],
                ),
              ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () => Get.to(() => const LanguageView()),
              icon: const Icon(Icons.language),
              label: Text(tr2('Language and theme', 'اللغة والمظهر')),
            ),
            TextButton(
              onPressed: () => app.guard(app.logout),
              child: Text(tr2('Sign out', 'تسجيل الخروج')),
            ),
          ],
        );
      }),
    ),
  );
}

class TeamView extends StatelessWidget {
  const TeamView({super.key});
  @override
  Widget build(BuildContext c) => Obx(
    () => ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Brand(),
        Heading(tr2('People directory', 'دليل الفريق')),
        if (app.connected && app.me.value?.role.manages == true)
          Card(
            child: ListTile(
              leading: const Icon(Icons.person_add_alt_1_outlined),
              title: const Text('Outside Employee access'),
              subtitle: const Text('Grant time-limited event access'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Get.to(() => const GuestGrantView()),
            ),
          ),
        for (final p in app.team)
          Card(
            child: ListTile(
              leading: CircleAvatar(child: Text(p.name.characters.first)),
              title: Text(p.name),
              subtitle: Text(label(p.role.label)),
              onTap: () => Get.to(() => MemberView(p)),
            ),
          ),
      ],
    ),
  );
}

const sections = <Label, List<Kind>>{
  Label('Event operations', 'عمليات الفعاليات'): [
    Kind.project,
    Kind.task,
    Kind.event,
    Kind.milestone,
    Kind.checklist,
    Kind.equipment,
  ],
  Label('Design and production', 'التصميم والإنتاج'): [
    Kind.artwork,
    Kind.printJob,
    Kind.file,
  ],
  Label('People and communication', 'الأفراد والتواصل'): [
    Kind.meetingRequest,
    Kind.message,
    Kind.announcement,
    Kind.attendance,
    Kind.leave,
    Kind.report,
    Kind.contact,
    Kind.department,
    Kind.notification,
  ],
  Label('Finance and purchasing', 'المالية والمشتريات'): [
    Kind.expense,
    Kind.invoice,
    Kind.purchase,
    Kind.supplier,
  ],
};

class WorkspaceView extends StatelessWidget {
  const WorkspaceView({super.key});
  @override
  Widget build(BuildContext c) => Obx(() {
    final m = app.me.value!;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Brand(),
        Heading(tr2('Workspace', 'مساحة العمل')),
        for (final s in sections.entries)
          if (s.value.any(m.role.sees)) ...[
            Heading(label(s.key)),
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final k in s.value.where(m.role.sees))
                    ListTile(
                      leading: Icon(iconFor(k)),
                      title: Text(
                        k == Kind.leave
                            ? leaveListTitle(m.role)
                            : label(modules[k]!.label),
                      ),
                      trailing: Text(numberFmt(app.of(k).length)),
                      onTap: () => openList(k),
                    ),
                ],
              ),
            ),
          ],
        if (m.role.adminAccess) ...[
          Heading(tr2('Administration', 'الإدارة')),
          Panel(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.insights),
                  title: Text(tr2('Company reports', 'تقارير الشركة')),
                  onTap: () => Get.to(() => const ReportsView()),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  });
}

class ReportsView extends StatelessWidget {
  const ReportsView({super.key});
  @override
  Widget build(BuildContext c) => Obx(
    () => PageFrame(
      tr2('Company reports', 'تقارير الشركة'),
      ListView(
        padding: const EdgeInsets.all(18),
        children: [
          for (final k in [
            Kind.project,
            Kind.task,
            Kind.artwork,
            Kind.event,
            Kind.expense,
            Kind.invoice,
          ]) ...[Heading(label(modules[k]!.label)), _statusChart(c, k)],
        ],
      ),
    ),
  );

  Widget _statusChart(BuildContext context, Kind kind) {
    final records = app.of(kind);
    final started = kind == Kind.project
        ? startedProjectIds(app.records)
        : const <String>{};
    final counts = {
      for (final status in modules[kind]!.states)
        status: records
            .where(
              (record) =>
                  effectiveProjectStatus(
                    record,
                    linkedWorkStarted: started.contains(record.id),
                  ) ==
                  status,
            )
            .length,
    };
    final largest = counts.values.fold<int>(
      1,
      (maximum, count) => count > maximum ? count : maximum,
    );
    final colors = Theme.of(context).colorScheme;
    return Panel(
      child: Column(
        children: [
          for (final entry in counts.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(label(states[entry.key]!))),
                      const SizedBox(width: 12),
                      Text(
                        numberFmt(entry.value),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ExcludeSemantics(
                    child: LinearProgressIndicator(
                      value: entry.value / largest,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(8),
                      backgroundColor: colors.primary.withValues(alpha: .12),
                      color: colors.primary,
                      stopIndicatorColor: Colors.transparent,
                      trackGap: 0,
                    ),
                  ),
                ],
              ),
            ),
          if ([Kind.expense, Kind.invoice].contains(kind)) ...[
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr2('Total (AED)', 'الإجمالي بالدرهم')),
              trailing: Text(
                numberFmt(
                  records.fold<num>(
                    0,
                    (total, record) =>
                        total +
                        (num.tryParse('${record.fields["amount"]}') ?? 0),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class Dashboard extends StatelessWidget {
  final Member member;
  const Dashboard(this.member, {super.key});
  @override
  Widget build(BuildContext c) => Obx(() {
    final role = member.role;
    final dashboard = Get.find<HomeController>(
      tag: member.uid,
    ).dashboard(member);
    final metrics = dashboard.metrics,
        shortcuts = dashboard.shortcuts,
        pick = dashboard.featured,
        schedule = dashboard.schedule;
    final portrait = CircleAvatar(
      radius: 17,
      backgroundColor: Colors.white24,
      backgroundImage: app.avatar.value == null
          ? null
          : MemoryImage(app.avatar.value!),
      child: app.avatar.value != null
          ? null
          : Text(
              member.name
                  .split(' ')
                  .where((s) => s.isNotEmpty)
                  .take(2)
                  .map((s) => s.characters.first)
                  .join(),
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
    );
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Container(
          padding: EdgeInsets.fromLTRB(
            20,
            MediaQuery.paddingOf(c).top + 14,
            20,
            22,
          ),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [navy, Color(0xff153959), Color(0xff315b70)],
            ),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(child: Brand(dark: true)),
                  IconButton(
                    onPressed: () => openList(Kind.notification),
                    tooltip: tr2('Notifications', 'الإشعارات'),
                    icon: Badge(
                      isLabelVisible:
                          app
                              .of(Kind.notification)
                              .any((r) => r.status == 'unread') ||
                          app
                              .of(Kind.leave)
                              .any((r) => leaveNotificationVisible(r, member)),
                      child: const Icon(
                        Icons.notifications_none,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  portrait,
                ],
              ),
              const SizedBox(height: 23),
              Text(
                '${tr2("Welcome,", "مرحبًا،")} ${member.name.split(" ").first}!',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 29,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${DateFormat.MMMMEEEEd(preferences.arabic.value ? "ar" : "en").format(DateTime.now())}  ·  ${label(role.label)}',
                style: const TextStyle(color: Color(0xffd3e6ec)),
              ),
              const SizedBox(height: 18),
              Material(
                color: Colors.white.withValues(alpha: .13),
                borderRadius: BorderRadius.circular(22),
                child: ListTile(
                  dense: true,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                  ),
                  leading: const Icon(Icons.search, color: Colors.white),
                  title: Text(
                    tr2(
                      'Search projects, people or tasks',
                      'ابحث عن المشاريع والأفراد والمهام',
                    ),
                    style: const TextStyle(color: Colors.white),
                  ),
                  onTap: () => Get.to(() => const RecordsView()),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (role == Role.teamLeader) const ProjectWorkflowUpdates(),
              if (role.reviewsMeetings)
                Panel(
                  tap: () => openList(Kind.meetingRequest),
                  child: Row(
                    children: [
                      const Icon(Icons.event_available_outlined, color: navy),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          tr2('Meeting requests', 'طلبات الاجتماعات'),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text(
                        numberFmt(
                          app
                              .of(Kind.meetingRequest)
                              .where((entry) => entry.status == 'pending')
                              .length,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
              if (role == Role.graphicDesigner)
                GraphicDesignQueue(member: member),
              if (app.demo &&
                  const {Role.teamLeader, Role.graphicDesigner}.contains(role))
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: PavilionTaskCard(role),
                ),
              Heading(switch (role) {
                Role.designer3d => tr2(
                  '3D studio',
                  'استوديو التصميم ثلاثي الأبعاد',
                ),
                Role.graphicDesigner => tr2(
                  'Graphic design and branding',
                  'التصميم الجرافيكي والهوية',
                ),
                Role.sales => tr2('Sales workspace', 'مساحة عمل المبيعات'),
                Role.hr => tr2('Human resources', 'الموارد البشرية'),
                Role.outsideEmployee => tr2(
                  'Assigned event work',
                  'مهام الفعالية',
                ),
                Role.employee => tr2('Today’s workload', 'مهام اليوم'),
                Role.teamLeader => tr2('Crew overview', 'نظرة على الطاقم'),
                _ => tr2('Today’s overview', 'نظرة على اليوم'),
              }),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final v in metrics)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Panel(
                          tap: () => openList(v.$3),
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                iconFor(v.$3),
                                color: Theme.of(c).colorScheme.primary,
                              ),
                              const SizedBox(height: 8),
                              Text(v.$1),
                              Text(
                                numberFmt(v.$2),
                                style: Theme.of(c).textTheme.headlineMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (pick != null) ...[
                Heading(
                  role == Role.employee
                      ? tr2('Next assignment', 'المهمة التالية')
                      : tr2('Featured event', 'الفعالية المميزة'),
                ),
                Panel(
                  tap: () => openRecord(pick),
                  padding: EdgeInsets.zero,
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  label(modules[pick.kind]!.label),
                                  style: Theme.of(c).textTheme.labelMedium,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  titleOf(pick),
                                  style: Theme.of(c).textTheme.titleLarge
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 9),
                                Text(
                                  tr2('View details →', 'عرض التفاصيل ←'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: pick.fields['photo'] == 'forum'
                              ? Image.asset(
                                  'assets/brand/forum.jpg',
                                  height: 152,
                                  fit: BoxFit.cover,
                                )
                              : ColoredBox(
                                  color: const Color(0xffd0e4eb),
                                  child: Center(
                                    child: Icon(
                                      iconFor(pick.kind),
                                      size: 46,
                                      color: navy,
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              Heading(tr2('Today’s run sheet', 'جدول العمل')),
              if (schedule.isEmpty)
                Text(tr2('No scheduled items.', 'لا توجد عناصر مجدولة.')),
              for (final e in schedule.take(3)) RecordTile(e),
              Heading(tr2('Workspace', 'مساحة العمل')),
              Panel(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final k in shortcuts)
                      ListTile(
                        leading: Icon(iconFor(k)),
                        title: Text(
                          k == Kind.leave
                              ? leaveListTitle(role)
                              : label(modules[k]!.label),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => openList(k),
                      ),
                  ],
                ),
              ),

              if (app.problem.value.isNotEmpty) Text(app.problem.value),
            ],
          ),
        ),
      ],
    );
  });
}
