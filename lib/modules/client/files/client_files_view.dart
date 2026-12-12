import '../../../models/project_workflow.dart';
import 'package:flutter/material.dart';

import '../../../controllers/app_controller.dart';
import '../../../models/domain.dart';
import '../../../views/records.dart';
import '../../../views/style.dart';
import '../models/client_project.dart';
import '../views/client_components.dart';

class ClientFilesView extends StatelessWidget {
  const ClientFilesView({
    super.key,
    required this.project,
    required this.choose,
  });
  final ClientProject project;
  final VoidCallback choose;

  @override
  Widget build(BuildContext context) {
    final files = project.files;
    final status = project.review != null
        ? tr2('Event approved', 'تم اعتماد الفعالية')
        : label(
            states[effectiveProjectStatus(project.project)] ??
                Label(project.project.status, project.project.status),
          );
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 22),
      children: [
        Heading(tr2('Project files', 'ملفات المشروع')),
        ClientSelectedProject(title: titleOf(project.project), onTap: choose),
        const SizedBox(height: 13),
        DecoratedBox(
          decoration: BoxDecoration(
            color: navy,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr2('PROJECT STATUS', 'حالة المشروع'),
                  style: const TextStyle(
                    color: Color(0xffa7ddda),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  status,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  tr2(
                    'Last updated ${dateFmt(files.firstOrNull?.updated ?? project.project.updated)}',
                    'آخر تحديث ${dateFmt(files.firstOrNull?.updated ?? project.project.updated)}',
                  ),
                  style: const TextStyle(
                    color: Color(0xffddebe9),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
        Heading(tr2('Latest file', 'أحدث ملف')),
        if (files.isEmpty)
          Text(tr2('No files shared yet.', 'لم تتم مشاركة ملفات بعد.')),
        if (files.isNotEmpty) RecordTile(files.first),
        if (files.length > 1) ...[
          Heading(tr2('Previous files', 'الملفات السابقة')),
          for (final file in files.skip(1)) RecordTile(file),
        ],
      ],
    );
  }
}
