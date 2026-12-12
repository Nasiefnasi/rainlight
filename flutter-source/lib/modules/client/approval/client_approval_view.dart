import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../controllers/app_controller.dart';
import '../../../views/style.dart';
import '../controllers/client_controller.dart';
import '../models/client_project.dart';
import '../views/client_components.dart';
import '../views/client_page.dart';

class ClientApprovalView extends StatelessWidget {
  const ClientApprovalView({
    super.key,
    required this.project,
    required this.controller,
  });
  final ClientProject project;
  final ClientController controller;

  Future<void> _confirm(BuildContext context) async {
    try {
      final approved = await controller.approve(project);
      if (approved && context.mounted) Navigator.pop(context, true);
    } catch (error) {
      notice(app.errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) => Obx(
    () => ClientPage(
      title: tr2('Event approval', 'اعتماد الفعالية'),
      controller: controller,
      child: ListView(
        padding: const EdgeInsets.all(22),
        children: [
          Heading(tr2('Approve the full event?', 'هل تعتمد الفعالية بالكامل؟')),
          Text(titleOf(project.project)),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: SizedBox(height: 164, child: ClientPhoto(project.cover)),
          ),
          Heading(tr2('Included in this approval', 'يتضمن هذا الاعتماد')),
          if (project.artwork.isEmpty)
            Text(tr2('The shared event presentation.', 'عرض الفعالية المشترك.'))
          else
            for (final item in project.artwork) Text(titleOf(item)),
          const SizedBox(height: 20),
          ClientAction(
            tr2('Confirm full event approval', 'تأكيد اعتماد الفعالية بالكامل'),
            onPressed: controller.busy.value ? null : () => _confirm(context),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr2('Back to project', 'العودة إلى المشروع')),
          ),
        ],
      ),
    ),
  );
}
