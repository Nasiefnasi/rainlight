import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../controllers/app_controller.dart';
import '../../../models/domain.dart';
import '../../../models/project_workflow.dart';
import '../../../views/records.dart';
import '../../../views/style.dart';
import '../models/operations_overview.dart';
import 'people_directory.dart';

class AdminSupport extends StatelessWidget {
  const AdminSupport({super.key});

  @override
  Widget build(BuildContext context) => PageFrame(
    tr2('Account', 'الحساب'),
    ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Heading(tr2('Help and support', 'المساعدة والدعم')),
        Text(
          tr2(
            'Support for your Rainlight workspace.',
            'الدعم لمساحة عمل رين لايت.',
          ),
        ),
        const SizedBox(height: 16),
        Heading(tr2('Common questions', 'الأسئلة الشائعة')),
        Panel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              ExpansionTile(
                title: Text(
                  tr2('How do approvals work?', 'كيف تعمل الموافقات؟'),
                ),
                children: [
                  ListTile(
                    subtitle: Text(
                      tr2(
                        'Open the artwork version, review the file and approve it or request a revision.',
                        'افتح نسخة التصميم وراجع الملف ثم وافق عليه أو اطلب تعديلاً.',
                      ),
                    ),
                    onTap: () => openList(Kind.artwork),
                  ),
                ],
              ),
              ExpansionTile(
                title: Text(
                  tr2('How do I correct attendance?', 'كيف أصحح سجل الحضور؟'),
                ),
                children: [
                  ListTile(
                    subtitle: Text(
                      tr2(
                        'Send the date, correct shift times and reason to the operations team.',
                        'أرسل التاريخ وأوقات الدوام الصحيحة وسبب التصحيح إلى فريق العمليات.',
                      ),
                    ),
                    onTap: () => Get.to(() => const PeopleDirectory()),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Heading(tr2('Support contact', 'جهة الدعم')),
        _AdminLink(
          icon: Icons.groups_outlined,
          title: tr2('Operations desk', 'مكتب العمليات'),
          onTap: () => Get.to(() => const PeopleDirectory()),
        ),
        _AdminLink(
          icon: Icons.chat_bubble_outline,
          title: tr2('Project conversation', 'محادثة المشروع'),
          subtitle: tr2('Ask your project team', 'اسأل فريق المشروع'),
          onTap: () => openList(Kind.message),
        ),
      ],
    ),
  );
}

class AdminReports extends StatelessWidget {
  const AdminReports({super.key});

  @override
  Widget build(BuildContext context) => Obx(() {
    final records = app.records.toList();
    final overview = OperationsOverview(records, app.team.toList());
    final started = {
      for (final entry in records.where(projectWorkStarted)) entry.projectId,
    };
    final active = overview.projects
        .where(
          (project) =>
              projectBucket(
                project,
                linkedWorkStarted: started.contains(project.id),
              ) ==
              ProjectBucket.active,
        )
        .length;
    final tasks = records.where((entry) => entry.kind == Kind.task);
    final openTasks = tasks
        .where((entry) => entry.status != 'completed')
        .toList();
    var timed = 0;
    var onTime = 0;
    for (final entry in tasks.where((entry) => entry.status == 'completed')) {
      final due = DateTime.tryParse(entry.fields['due']?.toString() ?? '');
      if (due == null) continue;
      timed++;
      if (!DateUtils.dateOnly(
        entry.updated.toLocal(),
      ).isAfter(DateUtils.dateOnly(due))) {
        onTime++;
      }
    }
    final departments = [
      (tr2('Design', 'التصميم'), Role.graphicDesigner),
      (tr2('3D', 'ثلاثي الأبعاد'), Role.designer3d),
      (tr2('Events', 'الفعاليات'), Role.teamLeader),
    ];
    return PageFrame(
      tr2('Management', 'الإدارة'),
      ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Heading(tr2('Reports', 'التقارير')),
          Text(
            '${DateFormat.yMMMM(preferences.arabic.value ? 'ar' : 'en').format(DateTime.now())} / ${tr2('Organization view', 'عرض المؤسسة')}',
          ),
          const SizedBox(height: 12),
          _AdminLink(
            icon: Icons.folder_outlined,
            title: tr2('Active projects', 'المشاريع النشطة'),
            subtitle: numberFmt(active),
            onTap: () => openList(Kind.project),
          ),
          _AdminLink(
            icon: Icons.task_alt,
            title: tr2('On-time tasks', 'المهام في موعدها'),
            subtitle: timed == 0
                ? '—'
                : '${numberFmt((100 * onTime / timed).round())}%',
            onTap: () => openList(Kind.task),
          ),
          const SizedBox(height: 12),
          Heading(tr2('Department workload', 'عبء عمل الأقسام')),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr2(
                    '${numberFmt(openTasks.length)} open tasks',
                    '${numberFmt(openTasks.length)} مهام مفتوحة',
                  ),
                ),
                for (final (title, role) in departments)
                  _WorkloadBar(
                    title: title,
                    count: overview
                        .forDepartment(role)
                        .where(
                          (entry) =>
                              entry.kind == Kind.task &&
                              entry.status != 'completed',
                        )
                        .length,
                    total: openTasks.length,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Heading(tr2('Operational reports', 'تقارير العمليات')),
          for (final (title, kind) in [
            (tr2('Upcoming events', 'الفعاليات القادمة'), Kind.event),
            (tr2('Artwork approvals', 'موافقات الأعمال الفنية'), Kind.artwork),
            (tr2('Printing jobs', 'مهام الطباعة'), Kind.printJob),
          ])
            _AdminLink(
              icon: iconFor(kind),
              title: title,
              onTap: () => openList(kind),
            ),
        ],
      ),
    );
  });
}

class _AdminLink extends StatelessWidget {
  const _AdminLink({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Panel(
      padding: EdgeInsets.zero,
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    ),
  );
}

class _WorkloadBar extends StatelessWidget {
  const _WorkloadBar({
    required this.title,
    required this.count,
    required this.total,
  });
  final String title;
  final int count;
  final int total;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$title · ${numberFmt(count)}'),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: total == 0 ? 0 : count / total,
          borderRadius: BorderRadius.circular(3),
        ),
      ],
    ),
  );
}
