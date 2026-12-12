import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../controllers/app_controller.dart';
import '../../../models/domain.dart';
import '../../../models/project_workflow.dart';
import '../../../views/records.dart';
import '../../../views/session.dart';
import '../../../views/style.dart';
import 'admin_workspace_pages.dart';

const _adminGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xff4a687c), Color(0xff193656), navy],
);

class AdminHome extends StatefulWidget {
  const AdminHome({required this.onWorkspace, super.key});

  final VoidCallback onWorkspace;

  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  DateTime snapshot = DateTime.now();

  @override
  Widget build(BuildContext context) => Obx(() {
    final arabic = preferences.arabic.value;
    final locale = arabic ? 'ar' : 'en';
    final records = app.records.toList();
    final artwork = records.where((entry) => entry.kind == Kind.artwork);
    final reviews = artwork
        .where(
          (entry) =>
              const {'internalReview', 'clientReview'}.contains(entry.status),
        )
        .length;
    final startedProjects = {
      for (final entry in records.where(projectWorkStarted)) entry.projectId,
    };
    final projects = records.where((entry) {
      return entry.kind == Kind.project &&
          projectBucket(
                entry,
                linkedWorkStarted: startedProjects.contains(entry.id),
              ) ==
              ProjectBucket.active;
    }).length;
    final today = DateUtils.dateOnly(snapshot);
    final weekEnd = today.add(
      Duration(days: (DateTime.friday - today.weekday) % 7),
    );
    final weeks = List.generate(
      4,
      (index) => weekEnd.subtract(Duration(days: (3 - index) * 7)),
    );
    final approvalDays = artwork.expand(_approvalDays).toList();
    final approvals = [
      for (final end in weeks)
        approvalDays.where((day) {
          return day.isAfter(end.subtract(const Duration(days: 7))) &&
              !day.isAfter(end);
        }).length,
    ];
    final departments = [
      (
        Icons.palette_outlined,
        tr2('Design studio', 'استوديو التصميم'),
        tr2(
          '2D branding and 3D design',
          'العلامات التجارية والتصميم ثلاثي الأبعاد',
        ),
        Kind.artwork,
      ),
      (
        Icons.bar_chart,
        tr2('Sales', 'المبيعات'),
        tr2('Opportunities and proposals', 'الفرص والعروض'),
        Kind.contact,
      ),
      (
        Icons.handyman_outlined,
        tr2('Event operations', 'عمليات الفعاليات'),
        tr2(
          'Setup, checks and production readiness',
          'التجهيز والفحوصات والاستعداد للإنتاج',
        ),
        Kind.event,
      ),
      (
        Icons.groups_outlined,
        tr2('People & HR', 'الموارد البشرية'),
        tr2('Leave and team availability', 'الإجازات وتوفر الفريق'),
        Kind.leave,
      ),
    ];
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: _adminGradient),
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Row(
              children: [
                IconButton.filled(
                  tooltip: tr2('Workspace', 'مساحة العمل'),
                  onPressed: widget.onWorkspace,
                  style: IconButton.styleFrom(
                    backgroundColor: ice,
                    foregroundColor: navy,
                  ),
                  icon: const Icon(Icons.arrow_back),
                ),
                const SizedBox(width: 10),
                Image.asset('assets/brand/logo.png', width: 22, height: 32),
                const SizedBox(width: 8),
                Text(
                  tr2('Admin', 'المسؤول'),
                  style: const TextStyle(color: Colors.white),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              tr2('Operations overview', 'نظرة عامة على العمليات'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              DateFormat('EEEE, d MMMM · HH:mm', locale).format(snapshot),
              style: const TextStyle(color: Color(0xffd5e3ef), fontSize: 12),
            ),
            const SizedBox(height: 12),
            _AdminCard(
              background: const Color(0xfff3f8fa),
              child: _ApprovalChart(
                weeks: weeks,
                approvals: approvals,
                locale: locale,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _metric(
                    tr2('Pending reviews', 'المراجعات المعلقة'),
                    reviews,
                    tr2('Requires a decision', 'تتطلب قرارًا'),
                    Kind.artwork,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _metric(
                    tr2('Active projects', 'المشاريع النشطة'),
                    projects,
                    tr2('Follow project stages', 'تابع مراحل المشاريع'),
                    Kind.project,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => setState(() => snapshot = DateTime.now()),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xffdce8ef),
                foregroundColor: navy,
              ),
              child: Text(tr2('Refresh snapshot', 'تحديث النظرة العامة')),
            ),
            const SizedBox(height: 12),
            Text(
              tr2('Departments', 'الأقسام'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            for (final (icon, title, subtitle, kind) in departments)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _AdminCard(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    onTap: () => openList(kind),
                    minTileHeight: 64,
                    minVerticalPadding: 8,
                    horizontalTitleGap: 10,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    leading: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xffdce8ef),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(icon, size: 18, color: navy),
                    ),
                    title: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      subtitle,
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                    trailing: const Icon(Icons.chevron_right, size: 18),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Text(
              tr2('Admin actions', 'إجراءات المسؤول'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            _AdminCard(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.event_available_outlined),
                    title: Text(leaveListTitle(Role.admin)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openList(Kind.leave),
                  ),
                  for (final kind in [
                    Kind.printJob,
                    Kind.announcement,
                    Kind.task,
                    Kind.expense,
                    Kind.meetingRequest,
                    Kind.notification,
                  ])
                    ListTile(
                      leading: Icon(iconFor(kind)),
                      title: Text(
                        kind == Kind.printJob
                            ? tr2('Printing jobs', 'مهام الطباعة')
                            : label(modules[kind]!.label),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => openList(kind),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  });

  Widget _metric(String title, int value, String subtitle, Kind kind) =>
      _AdminCard(
        child: InkWell(
          onTap: () => openList(kind),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(
                numberFmt(value),
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                  color: navy,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 11, color: muted),
              ),
            ],
          ),
        ),
      );
}

Iterable<DateTime> _approvalDays(Entry artwork) sync* {
  final history = artwork.fields['history'];
  var hasApproval = false;
  if (history is List) {
    for (final event in history.whereType<Map>()) {
      if (event['state'] != 'approved') continue;
      final timestamp = DateTime.tryParse(event['at']?.toString() ?? '');
      if (timestamp == null) continue;
      hasApproval = true;
      yield DateUtils.dateOnly(timestamp.toLocal());
    }
  }
  if (!hasApproval && artwork.status == 'approved') {
    yield DateUtils.dateOnly(artwork.updated.toLocal());
  }
}

class AdminProfile extends StatelessWidget {
  const AdminProfile({required this.member, required this.onBack, super.key});

  final Member member;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Obx(() {
    final current = app.me.value ?? member;
    final avatar = app.avatar.value;
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: _adminGradient),
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              IconButton.filled(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: onBack,
                style: IconButton.styleFrom(
                  backgroundColor: ice,
                  foregroundColor: navy,
                ),
                icon: const Icon(Icons.arrow_back),
              ),
              const Spacer(),
              Image.asset('assets/brand/logo.png', width: 29, height: 42),
              const SizedBox(width: 8),
              Text(
                tr2('Account', 'الحساب'),
                style: const TextStyle(color: Colors.white),
              ),
              const Spacer(),
              const SizedBox(width: 40),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            tr2('My profile', 'ملفي الشخصي'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          _AdminCard(
            child: Column(
              children: [
                ListTile(
                  onTap: () => Get.to(
                    () => PageFrame(
                      tr2('Profile', 'الملف الشخصي'),
                      const ProfileView(),
                    ),
                  ),
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    foregroundImage: avatar == null
                        ? null
                        : MemoryImage(avatar),
                    child: Text(
                      current.name
                          .trim()
                          .split(RegExp(r'\s+'))
                          .take(2)
                          .map((part) => part.characters.take(1).toString())
                          .join(),
                    ),
                  ),
                  title: Text(
                    current.name,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    tr2('Operations administrator', 'مسؤول العمليات'),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (heading, value) in [
                      (tr2('Role', 'الدور'), label(current.role.label)),
                      (
                        tr2('Team', 'الفريق'),
                        current.department.isEmpty ? '—' : current.department,
                      ),
                      (tr2('Workspace', 'مساحة العمل'), 'Rainlight'),
                    ])
                      Expanded(
                        child: Card(
                          color: ice,
                          elevation: 0,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 4,
                            ),
                            child: Column(
                              children: [
                                Text(
                                  heading,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 11,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  value,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            tr2('Account', 'الحساب'),
            style: const TextStyle(color: Colors.white, fontSize: 17),
          ),
          const SizedBox(height: 8),
          _AdminCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.translate),
              title: Text(tr2('Language and theme', 'اللغة والمظهر')),
              subtitle: Text(
                '${tr2('English', 'العربية')} · ${themeName(preferences.mode.value)}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Get.to(() => const LanguageView()),
            ),
          ),
          const SizedBox(height: 6),
          _AdminCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.help_outline),
              title: Text(tr2('Help and support', 'المساعدة والدعم')),
              subtitle: Text(
                tr2(
                  'Workspace help and contacts',
                  'مساعدة مساحة العمل وجهات الاتصال',
                ),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Get.to(() => const AdminSupport()),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ice,
              foregroundColor: navy,
            ),
            onPressed: () => app.guard(app.logout),
            child: Text(tr2('Sign out', 'تسجيل الخروج')),
          ),
        ],
      ),
    );
  });
}

class _AdminCard extends StatelessWidget {
  const _AdminCard({
    required this.child,
    this.background,
    this.padding = const EdgeInsets.all(12),
  });
  final Widget child;
  final Color? background;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: background,
      gradient: background == null ? rainlightCardGradient : null,
      borderRadius: BorderRadius.circular(16),
    ),
    child: DefaultTextStyle.merge(
      style: const TextStyle(color: navy),
      child: Theme(data: rainTheme(Brightness.light), child: child),
    ),
  );
}

class _ApprovalChart extends StatelessWidget {
  const _ApprovalChart({
    required this.weeks,
    required this.approvals,
    required this.locale,
  });
  final List<DateTime> weeks;
  final List<int> approvals;
  final String locale;

  @override
  Widget build(BuildContext context) {
    const barHeight = 54.0;
    final plotHeight =
        barHeight + MediaQuery.textScalerOf(context).scale(11) * 1.4;
    final max = approvals.fold(1, (max, count) => count > max ? count : max);
    final previous = approvals[approvals.length - 2];
    final current = approvals.last;
    final change = previous == 0
        ? null
        : ((current - previous) * 100 / previous).round();
    final movement = '${numberFmt(previous)} → ${numberFmt(current)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr2('DESIGN THROUGHPUT', 'إنتاجية التصميم'),
          style: const TextStyle(
            color: muted,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          tr2(
            '${numberFmt(approvals.last)} design approvals',
            '${numberFmt(approvals.last)} موافقات على التصاميم',
          ),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (index, value) in approvals.indexed)
              Expanded(
                child: Column(
                  children: [
                    SizedBox(
                      height: plotHeight,
                      child: value == 0
                          ? null
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  numberFmt(value),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    height: 1.4,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Container(
                                  width: 30,
                                  height: barHeight * value / max,
                                  decoration: BoxDecoration(
                                    color: index == approvals.length - 1
                                        ? navy
                                        : const Color(0xff91afbf),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ],
                            ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      DateFormat('d MMM', locale).format(weeks[index]),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: muted, fontSize: 10),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          change == null
              ? tr2(
                  'Weekly approvals · $movement',
                  'الموافقات الأسبوعية · $movement',
                )
              : tr2(
                  '${change > 0 ? '+' : ''}${numberFmt(change)}% vs. last week · $movement approvals',
                  '${change > 0 ? '+' : ''}${numberFmt(change)}٪ مقارنة بالأسبوع الماضي · $movement',
                ),
          style: const TextStyle(
            color: Color(0xff18584f),
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}
