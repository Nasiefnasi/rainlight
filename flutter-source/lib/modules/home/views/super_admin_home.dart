import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../controllers/app_controller.dart';
import '../../../models/domain.dart';
import '../../../models/project_workflow.dart';
import '../../../views/design_preview.dart';
import '../../../views/records.dart';
import '../../../views/style.dart';
import '../models/operations_overview.dart';
import 'bottom_navigation.dart';

part 'super_admin_charts.dart';

const _ink = Color(0xff111d35);
const _muted = Color(0xff526278);
const _pale = Color(0xffe8f1f7);
const _line = Color(0xffe6ecf1);
const _barColors = [
  Color(0xff99b9cf),
  Color(0xff91b2cb),
  Color(0xff7da5c1),
  Color(0xff6390b0),
  Color(0xff426f98),
  navy,
];
const _statusColors = [
  navy,
  Color(0xff426f98),
  Color(0xff7da5c1),
  Color(0xff99b9cf),
];

String _stageName(WorkStage stage) => switch (stage) {
  WorkStage.active => tr2('In progress', 'قيد التنفيذ'),
  WorkStage.review => tr2('In review', 'قيد المراجعة'),
  WorkStage.pending => tr2('Pending', 'قيد الانتظار'),
  WorkStage.complete => tr2('Completed', 'مكتمل'),
};

class SuperAdminHome extends StatefulWidget {
  final Member member;
  final VoidCallback onProfile, onWorkspace, onPeople, onCreate, onReports;

  const SuperAdminHome({
    super.key,
    required this.member,
    required this.onProfile,
    required this.onWorkspace,
    required this.onPeople,
    required this.onCreate,
    required this.onReports,
  });

  @override
  State<SuperAdminHome> createState() => _SuperAdminHomeState();
}

class _SuperAdminHomeState extends State<SuperAdminHome> {
  final _sections = List.generate(4, (_) => GlobalKey());
  int _destination = 0;
  int _metric = 0;

  void _navigate(int index) {
    final target = _sections[index].currentContext;
    if (target == null) return;
    setState(() => _destination = index);
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final records = app.records.toList();
    final data = OperationsOverview(records, app.team);
    final stages = [for (final stage in WorkStage.values) data.inStage(stage)];
    final now = DateTime.now();
    final photo = app.avatar.value;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 610),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      key: _sections[0],
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                now.hour < 12
                                    ? tr2('Good morning,', 'صباح الخير،')
                                    : tr2('Welcome,', 'مرحباً،'),
                                style: const TextStyle(
                                  color: _muted,
                                  fontSize: 12,
                                ),
                              ),
                              Wrap(
                                spacing: 10,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    widget.member.name,
                                    style: const TextStyle(
                                      color: _ink,
                                      fontSize: 23,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  _badge(
                                    tr2('Super Admin', 'المشرف العام'),
                                    _pale,
                                    navy,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: tr2('Notifications', 'الإشعارات'),
                          onPressed: () => openList(Kind.notification),
                          icon: Badge(
                            isLabelVisible: records.any(
                              (entry) =>
                                  leaveNotificationVisible(
                                    entry,
                                    widget.member,
                                  ) ||
                                  (entry.kind == Kind.notification &&
                                      entry.status == 'unread'),
                            ),
                            child: const Icon(
                              Icons.notifications_none,
                              color: navy,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: tr2('Profile', 'حسابي'),
                          onPressed: widget.onProfile,
                          icon: CircleAvatar(
                            radius: 22,
                            backgroundColor: const Color(0xffe2eaf3),
                            foregroundColor: navy,
                            backgroundImage: photo == null
                                ? null
                                : MemoryImage(photo),
                            child: photo == null
                                ? Text(
                                    widget.member.name.characters
                                        .take(1)
                                        .toString()
                                        .toUpperCase(),
                                  )
                                : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 15),
                    _snapshot(
                      data.projects,
                      startedProjectIds(records),
                      stages[WorkStage.review.index].length,
                      now,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _shortcut(
                            Icons.call,
                            tr2('Contacts', 'جهات الاتصال'),
                            widget.onPeople,
                          ),
                        ),
                        Expanded(
                          child: _shortcut(
                            Icons.timeline,
                            tr2('Stages', 'المراحل'),
                            openStagesTimeline,
                            asset: 'stages',
                          ),
                        ),
                        Expanded(
                          child: _shortcut(
                            Icons.bar_chart,
                            tr2('Reports', 'التقارير'),
                            widget.onReports,
                            asset: 'reports',
                          ),
                        ),
                        Expanded(
                          child: _shortcut(
                            Icons.admin_panel_settings_outlined,
                            tr2('Access', 'الصلاحيات'),
                            () =>
                                Get.to(() => const DesignPreview(initial: 69)),
                            asset: 'access',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 19),
                    KeyedSubtree(
                      key: _sections[1],
                      child: _performance(records, data, now),
                    ),
                    const SizedBox(height: 20),
                    KeyedSubtree(
                      key: _sections[2],
                      child: _departments(records, data),
                    ),
                    const SizedBox(height: 20),
                    _workflow(stages),
                    const SizedBox(height: 20),
                    _sectionTitle(tr2('Project in focus', 'مشروع تحت الضوء')),
                    if (data.projects.isEmpty)
                      _empty(tr2('No open projects.', 'لا توجد مشاريع مفتوحة.'))
                    else
                      for (final project in data.projects.take(3))
                        RecordTile(project),
                    _sectionTitle(tr2('Review queue', 'قائمة المراجعة')),
                    if (stages[WorkStage.review.index].isEmpty)
                      _empty(
                        tr2(
                          'Nothing is awaiting review.',
                          'لا توجد أعمال بانتظار المراجعة.',
                        ),
                      )
                    else
                      for (final entry in stages[WorkStage.review.index].take(
                        3,
                      ))
                        RecordTile(entry),
                    const SizedBox(height: 14),
                    const ProjectWorkflowUpdates(),
                    KeyedSubtree(key: _sections[3], child: _workspace()),
                    if (app.problem.value.isNotEmpty) Text(app.problem.value),
                  ],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: RainlightBottomNavigation(
          maxWidth: double.infinity,
          fillWidth: true,
          backgroundColor: Colors.transparent,
          tabSpacing: 12,
          selectedIndex: _destination,
          onSelected: _navigate,
          destinations: [
            (icon: Icons.home_outlined, label: tr2('Home', 'الرئيسية')),
            (
              icon: Icons.bar_chart_outlined,
              label: tr2('Analytics', 'التحليلات'),
            ),
            (icon: Icons.groups_outlined, label: tr2('Departments', 'الأقسام')),
            (icon: Icons.settings_outlined, label: tr2('More', 'المزيد')),
          ],
        ),
      ),
    );
  });

  Widget _badge(String text, Color background, Color foreground) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: foreground,
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget _snapshot(
    List<Entry> projects,
    Set<String> started,
    int reviews,
    DateTime now,
  ) {
    final latest = projects.firstOrNull;
    final latestBucket = latest == null
        ? ProjectBucket.active
        : projectBucket(latest, linkedWorkStarted: started.contains(latest.id));
    final active = projects
        .where(
          (project) =>
              projectBucket(
                project,
                linkedWorkStarted: started.contains(project.id),
              ) ==
              ProjectBucket.active,
        )
        .length;
    final upcoming = projects.length - active;
    return Material(
      color: navy,
      borderRadius: BorderRadius.circular(17),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [navy, Color(0xff22486d)]),
        ),
        child: InkWell(
          onTap: () =>
              openList(Kind.project, initialProjectBucket: latestBucket),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 0, 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr2('Company overview', 'نظرة عامة على الشركة'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Wrap(
                        spacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            numberFmt(projects.length),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 37,
                              height: 1.12,
                            ),
                          ),
                          Text(
                            tr2('open projects', 'مشاريع مفتوحة'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        tr2(
                          '${numberFmt(active)} active · ${numberFmt(upcoming)} upcoming',
                          '${numberFmt(active)} نشطة · ${numberFmt(upcoming)} قادمة',
                        ),
                        style: const TextStyle(
                          color: Color(0xffd5e3ef),
                          fontSize: 12,
                        ),
                      ),
                      if (latest != null) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              titleOf(latest),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            ProjectStatusBadge(latestBucket),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 7,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _badge(
                            '${numberFmt(reviews)} ${tr2('reviews', 'مراجعات')}',
                            const Color(0xffdcefe9),
                            const Color(0xff135851),
                          ),
                          Text(
                            tr2('awaiting a decision', 'بانتظار قرار'),
                            style: const TextStyle(
                              color: Color(0xffd5e3ef),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 6, top: 18),
                  child: _ProjectCardStack(
                    count: projects.length,
                    weekEnding: _shortDate(_weekEnd(now)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _svg(String name) => SvgPicture.asset(
    'assets/design/executive_$name.svg',
    excludeFromSemantics: true,
  );

  Widget _shortcut(
    IconData icon,
    String label,
    VoidCallback action, {
    String? asset,
  }) => InkWell(
    borderRadius: BorderRadius.circular(15),
    onTap: action,
    child: Column(
      children: [
        if (asset != null)
          _svg(asset)
        else
          Container(
            width: 44,
            height: 43,
            decoration: BoxDecoration(
              color: _pale,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, color: navy, size: 21),
          ),
        const SizedBox(height: 5),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _ink,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );

  Widget _sectionTitle(
    String title, {
    String? actionLabel,
    VoidCallback? action,
  }) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            color: _ink,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      if (actionLabel != null)
        TextButton(
          onPressed: action,
          child: Text(
            actionLabel,
            style: const TextStyle(fontSize: 12, color: navy),
          ),
        ),
    ],
  );

  DateTime _weekEnd(DateTime date) => DateTime(
    date.year,
    date.month,
    date.day + (DateTime.friday - date.weekday + 7) % 7,
  );

  String _shortDate(DateTime date) =>
      DateFormat('d MMM', Get.locale?.languageCode ?? 'en').format(date);

  Widget _performance(
    List<Entry> records,
    OperationsOverview data,
    DateTime now,
  ) {
    final types = [
      tr2('Delivery', 'التسليم'),
      tr2('Design mix', 'مزيج التصميم'),
      tr2('Sales trend', 'اتجاه المبيعات'),
    ];
    final week = _weekEnd(now);
    final weeks = [
      for (var i = 5; i >= 0; i--)
        DateTime(week.year, week.month, week.day - 7 * i),
    ];
    final sales = data.forDepartment(Role.sales);
    final delivered = records
        .where(
          (entry) =>
              entry.kind == Kind.project &&
              effectiveProjectStatus(entry) == 'completed',
        )
        .toList();
    int countInWeek(List<Entry> entries, DateTime end) {
      final stop = DateTime(end.year, end.month, end.day + 1);
      final start = DateTime(end.year, end.month, end.day - 6);
      return entries
          .where(
            (entry) =>
                !entry.updated.toLocal().isBefore(start) &&
                entry.updated.toLocal().isBefore(stop),
          )
          .length;
    }

    final branding = data.forDepartment(Role.graphicDesigner).toSet();
    final models = data.forDepartment(Role.designer3d).toSet();
    final designCounts = [0, 0, 0];
    for (final item in {...branding, ...models}) {
      switch (OperationsOverview.stage(item)) {
        case WorkStage.complete:
          break;
        case WorkStage.review:
          designCounts[2]++;
        case WorkStage.active:
        case WorkStage.pending:
          designCounts[branding.contains(item) ? 0 : 1]++;
      }
    }
    final salesValues = [for (final end in weeks) countInWeek(sales, end)];
    final deliveryValues = [
      for (final end in weeks) countInWeek(delivered, end),
    ];
    final ticks = weeks.map(_shortDate).toList();
    final previousSales = salesValues[salesValues.length - 2];
    final salesChange = previousSales == 0
        ? null
        : (100 * (salesValues.last - previousSales) / previousSales).round();
    final headline = [
      tr2('Projects delivered', 'المشاريع المسلّمة'),
      tr2('Active design workload', 'عبء عمل التصميم النشط'),
      tr2('Sales work updated', 'أعمال المبيعات المحدّثة'),
    ][_metric];
    final total = switch (_metric) {
      1 => tr2(
        '${numberFmt(designCounts.fold(0, (a, b) => a + b))} active items',
        '${numberFmt(designCounts.fold(0, (a, b) => a + b))} عناصر نشطة',
      ),
      2 => tr2(
        '${numberFmt(salesValues.last)} items this week',
        '${numberFmt(salesValues.last)} عناصر هذا الأسبوع',
      ),
      _ => numberFmt(deliveryValues.fold(0, (a, b) => a + b)),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(
          tr2('Performance', 'الأداء'),
          actionLabel: tr2('View report', 'عرض التقرير'),
          action: widget.onReports,
        ),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: const Color(0xffeef2f5),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              for (var i = 0; i < types.length; i++)
                Expanded(
                  child: Semantics(
                    selected: _metric == i,
                    button: true,
                    child: InkWell(
                      onTap: () => setState(() => _metric = i),
                      borderRadius: BorderRadius.circular(9),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _metric == i ? navy : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          types[i],
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: _metric == i ? Colors.white : _muted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                headline,
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
            ),
            if (_metric == 0 &&
                delivered.any((entry) => entry.fields['demoDelivery'] == true))
              _badge(tr2('Demo data', 'بيانات تجريبية'), _pale, navy),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                total,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (_metric == 2 && salesChange != null)
              _badge(
                '${salesChange > 0 ? '+' : ''}${numberFmt(salesChange)}%',
                salesChange >= 0
                    ? const Color(0xffe2f1eb)
                    : const Color(0xfff6e9e9),
                salesChange >= 0
                    ? const Color(0xff266859)
                    : const Color(0xff85454a),
              ),
          ],
        ),
        const SizedBox(height: 11),
        switch (_metric) {
          1 => _DesignMixChart(designCounts),
          2 => _SalesTrendChart(ticks: ticks, values: salesValues),
          _ => _BarChart(ticks: ticks, values: deliveryValues),
        },
      ],
    );
  }

  Widget _departments(List<Entry> records, OperationsOverview data) {
    final design = {
      ...data.forDepartment(Role.graphicDesigner),
      ...data.forDepartment(Role.designer3d),
    };
    final sales = data.forDepartment(Role.sales);
    final departments = [
      (
        'design',
        tr2('Design studio', 'استوديو التصميم'),
        tr2('2D branding and 3D models', 'الهوية والنماذج الثلاثية'),
        '${numberFmt(design.where((e) => OperationsOverview.stage(e) == WorkStage.complete).length)} ${tr2('approved', 'معتمد')}',
        () => _openResults(
          tr2('Design studio', 'استوديو التصميم'),
          design.toList(),
        ),
      ),
      (
        'sales',
        tr2('Sales', 'المبيعات'),
        tr2('Opportunities and proposals', 'الفرص والعروض'),
        '${numberFmt(sales.where((e) => OperationsOverview.stage(e) != WorkStage.complete).length)} ${tr2('open', 'مفتوح')}',
        () => _openResults(tr2('Sales', 'المبيعات'), sales),
      ),
      (
        'operations',
        tr2('Event operations', 'عمليات الفعاليات'),
        tr2('Production and site readiness', 'الإنتاج وجاهزية الموقع'),
        numberFmt(
          records
              .where((e) => e.kind == Kind.event && e.status != 'completed')
              .length,
        ),
        () => openList(Kind.event),
      ),
      (
        'hr',
        tr2('People & HR', 'الأفراد والموارد البشرية'),
        tr2('Staffing and attendance', 'التوظيف والحضور'),
        numberFmt(app.team.length),
        widget.onPeople,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(
          tr2('Departments', 'الأقسام'),
          actionLabel: tr2('Staff directory', 'دليل الموظفين'),
          action: widget.onPeople,
        ),
        for (final (asset, title, subtitle, number, action) in departments)
          Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: _svg(asset),
                title: Text(
                  title,
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(
                  subtitle,
                  style: const TextStyle(color: _muted, fontSize: 12),
                ),
                trailing: Text(
                  number,
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                onTap: action,
              ),
              const Divider(height: 1, color: _line),
            ],
          ),
      ],
    );
  }

  Widget _workflow(List<List<Entry>> groups) {
    final counts = groups.map((group) => group.length).toList();
    final total = counts.fold(0, (a, b) => a + b);
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xfff6f9fb),
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionTitle(tr2('Workflow status', 'حالة سير العمل')),
          const SizedBox(height: 10),
          Row(
            children: [
              SizedBox.square(
                dimension: 110,
                child: CustomPaint(
                  painter: _WorkflowDonut(counts),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          numberFmt(total),
                          style: const TextStyle(
                            color: _ink,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          tr2('Work items', 'بنود العمل'),
                          style: const TextStyle(color: _muted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  children: [
                    for (final stage in WorkStage.values)
                      InkWell(
                        onTap: () => _openResults(
                          _stageName(stage),
                          groups[stage.index],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              Icon(
                                Icons.circle,
                                color: _statusColors[stage.index],
                                size: 8,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _stageName(stage),
                                  style: const TextStyle(
                                    color: _muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              Text(
                                numberFmt(counts[stage.index]),
                                style: const TextStyle(
                                  color: _ink,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _empty(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Text(text, style: const TextStyle(color: _muted)),
  );

  Widget _workspace() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _sectionTitle(tr2('Workspace tools', 'أدوات مساحة العمل')),
      for (final (icon, title, action) in <(IconData, String, VoidCallback)>[
        (
          Icons.apps,
          tr2('All workspace tools', 'جميع أدوات مساحة العمل'),
          widget.onWorkspace,
        ),
        (
          Icons.event_available_outlined,
          tr2('Leave approvals', 'موافقات الإجازة'),
          () => openList(Kind.leave),
        ),
        (
          Icons.add_circle_outline,
          tr2('Quick create', 'إنشاء سريع'),
          widget.onCreate,
        ),
        (
          Icons.person_outline,
          tr2('People directory', 'دليل الفريق'),
          widget.onPeople,
        ),
        (
          Icons.search,
          tr2('Search', 'بحث'),
          () => Get.to(() => const RecordsView()),
        ),
        (
          Icons.timeline,
          tr2('Stage controls', 'التحكم بالمراحل'),
          () => openList(Kind.milestone),
        ),
        (
          Icons.notifications_none,
          tr2('Notifications', 'الإشعارات'),
          () => openList(Kind.notification),
        ),
        (
          Icons.folder_outlined,
          tr2('Projects', 'المشاريع'),
          () => openList(Kind.project),
        ),
        (
          Icons.chat_outlined,
          tr2('Team chat', 'محادثات الفريق'),
          () => openList(Kind.message),
        ),
        (Icons.attach_file, tr2('Files', 'الملفات'), () => openList(Kind.file)),
        (
          Icons.calendar_month_outlined,
          tr2('Meetings', 'الاجتماعات'),
          () => openList(Kind.event),
        ),
        (Icons.language, tr2('Language', 'اللغة'), widget.onProfile),
      ])
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon, color: navy),
          title: Text(title, style: const TextStyle(color: _ink)),
          trailing: const Icon(Icons.chevron_right, color: _muted),
          onTap: action,
        ),
    ],
  );

  void _openResults(String title, List<Entry> entries) {
    Get.to(
      () => PageFrame(
        title,
        ListView(
          padding: const EdgeInsets.all(18),
          children: [
            if (entries.isEmpty)
              _empty(
                tr2(
                  'No work items in this group.',
                  'لا توجد بنود عمل في هذه المجموعة.',
                ),
              ),
            for (final entry in entries) RecordTile(entry),
          ],
        ),
      ),
    );
  }
}

class _ProjectCardStack extends StatelessWidget {
  const _ProjectCardStack({required this.count, required this.weekEnding});

  final int count;
  final String weekEnding;

  @override
  Widget build(BuildContext context) {
    final layers = math.min(count, 5);
    final direction = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (var layer = layers - 1; layer > 0; layer--)
          PositionedDirectional(
            start: -2.0 * (layer - 1),
            end: 2.0 * (layer - 1),
            top: -12.0 - 3.0 * (layer - 1),
            bottom: 12.0 + 3.0 * (layer - 1),
            child: Transform.rotate(
              key: ValueKey('project-card-layer-$layer'),
              angle: direction * (0.09 + 0.025 * (layer - 1)),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Color.lerp(
                    const Color(0xff365f83),
                    const Color(0xff294d72),
                    (layer - 1) / 3,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        Container(
          key: const ValueKey('project-card-layer-0'),
          width: 116,
          constraints: const BoxConstraints(minHeight: 90),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xff23496e),
            border: Border.all(color: const Color(0xff5c7d9f)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Image.asset(
                'assets/brand/logo.png',
                height: 24,
                width: 17,
                fit: BoxFit.contain,
              ),
              const SizedBox(height: 8),
              Text(
                tr2('Week ending', 'نهاية الأسبوع'),
                style: const TextStyle(color: Color(0xffd5e3ef), fontSize: 10),
              ),
              Text(
                weekEnding,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
        if (count > 5)
          const PositionedDirectional(
            top: -5,
            end: 5,
            child: DecoratedBox(
              key: ValueKey('project-card-stack-overflow'),
              decoration: BoxDecoration(
                color: Color(0xffdceaf4),
                shape: BoxShape.circle,
              ),
              child: SizedBox(
                width: 17,
                height: 17,
                child: Icon(Icons.add, size: 12, color: navy),
              ),
            ),
          ),
      ],
    );
  }
}

class _BarChart extends StatelessWidget {
  final List<String> ticks;
  final List<int> values;
  const _BarChart({required this.ticks, required this.values});

  @override
  Widget build(BuildContext context) {
    final maxValue = values.fold(0, math.max);
    final ceiling = math.max(2, (maxValue / 2).ceil() * 2);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 86,
          width: 27,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final value in [ceiling, ceiling ~/ 2, 0])
                Text(
                  numberFmt(value),
                  style: const TextStyle(color: _muted, fontSize: 10),
                ),
            ],
          ),
        ),
        Expanded(
          child: Stack(
            children: [
              const SizedBox(
                height: 83,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Divider(height: 1, color: _line),
                    Divider(height: 1, color: _line),
                    Divider(height: 1, color: _line),
                  ],
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < values.length; i++)
                    Expanded(
                      child: Semantics(
                        label: '${ticks[i]}: ${numberFmt(values[i])}',
                        child: Column(
                          children: [
                            SizedBox(
                              height: 83,
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: Container(
                                  height: values[i] == 0
                                      ? 2
                                      : 82 * values[i] / ceiling,
                                  width: 19,
                                  decoration: BoxDecoration(
                                    color: values[i] == 0
                                        ? _line
                                        : _barColors[i],
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(4),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              ticks[i],
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 9,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WorkflowDonut extends CustomPainter {
  final List<int> counts;
  final List<Color> colors;
  final double stroke, inset;
  const _WorkflowDonut(
    this.counts, {
    this.colors = _statusColors,
    this.stroke = 10,
    this.inset = 10,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(inset);
    final brush = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawOval(rect, brush..color = const Color(0xffdae6ef));
    final total = counts.fold(0, (sum, count) => sum + count);
    var start = -math.pi / 2;
    for (var i = 0; i < counts.length && total > 0; i++) {
      if (counts[i] == 0) continue;
      final sweep = math.pi * 2 * counts[i] / total;
      final gap = counts[i] == total ? 0.0 : math.min(.065, sweep * .15);
      canvas.drawArc(
        rect,
        start + gap / 2,
        sweep - gap,
        false,
        brush..color = colors[i],
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_WorkflowDonut oldDelegate) =>
      !listEquals(counts, oldDelegate.counts) ||
      !listEquals(colors, oldDelegate.colors) ||
      stroke != oldDelegate.stroke ||
      inset != oldDelegate.inset;
}
