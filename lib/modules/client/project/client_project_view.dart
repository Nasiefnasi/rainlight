import '../../../models/project_workflow.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../controllers/app_controller.dart';
import '../../../models/domain.dart';
import '../../../views/records.dart';
import '../../../views/style.dart';
import '../approval/client_approval_view.dart';
import '../controllers/client_controller.dart';
import '../feedback/client_feedback_view.dart';
import '../models/client_project.dart';
import '../views/client_components.dart';
import '../views/client_page.dart';

class ClientProjectView extends StatelessWidget {
  const ClientProjectView({
    super.key,
    required this.project,
    required this.controller,
    required this.choose,
  });
  final ClientProject project;
  final ClientController controller;
  final VoidCallback choose;

  @override
  Widget build(BuildContext context) => Obx(() {
    final review = controller.reviews[project.id] ?? project.review;
    return ListView(
      key: PageStorageKey('client-project-${project.id}'),
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
      children: [
        Stack(
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 46),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(17),
                child: SizedBox(
                  height: 141,
                  width: double.infinity,
                  child: ClientPhoto(project.cover),
                ),
              ),
            ),
            PositionedDirectional(
              bottom: 0,
              start: 0,
              end: 0,
              child: ClientSelectedProject(
                title: titleOf(project.project),
                onTap: choose,
              ),
            ),
          ],
        ),
        if (project.type.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 9),
            child: Text(project.type),
          ),
        Heading(tr2('Branding items', 'عناصر الهوية')),
        if (project.artwork.isEmpty)
          Text(tr2('No designs shared yet.', 'لم تتم مشاركة أي تصاميم بعد.')),
        for (final item in project.artwork)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: _BrandingItem(item: item, controller: controller),
          ),
        Heading(tr2('Event approval', 'اعتماد الفعالية')),
        if (controller.reviewError.value.isNotEmpty)
          TextButton.icon(
            onPressed: controller.loadReviews,
            icon: const Icon(Icons.refresh),
            label: Text(
              tr2('Reload approval status', 'إعادة تحميل حالة الاعتماد'),
            ),
          )
        else if (!controller.reviewReady.value)
          const LinearProgressIndicator()
        else if (review == null) ...[
          if (hasStage(project.project, StageAction.clientApprovalRecorded))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                tr2(
                  'The project team recorded your approval.',
                  'سجّل فريق المشروع موافقتك.',
                ),
              ),
            ),
          Text(
            tr2(
              'Approve the full event after reviewing the shared designs.',
              'اعتمد الفعالية بالكامل بعد مراجعة التصاميم المشتركة.',
            ),
          ),
          const SizedBox(height: 12),
          ClientAction(
            tr2('Approve entire event', 'اعتماد الفعالية بالكامل'),
            onPressed: project.canApprove && !controller.busy.value
                ? () => _confirm(context)
                : null,
          ),
        ] else ...[
          const StateBadge('approved'),
          if (review.rating == null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: ClientAction(
                tr2('Final feedback', 'التقييم النهائي'),
                onPressed: () => Get.to(
                  () => ClientFeedbackView(
                    project: project,
                    controller: controller,
                  ),
                ),
              ),
            )
          else ...[
            Heading(tr2('Your feedback', 'تقييمك')),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClientRating(review.rating!),
                  if (review.comment.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(review.comment),
                  ],
                ],
              ),
            ),
          ],
        ],
      ],
    );
  });

  Future<void> _confirm(BuildContext context) async {
    final approved = await Get.to<bool>(
      () => ClientApprovalView(project: project, controller: controller),
    );
    if (approved == true && context.mounted) {
      Get.to(
        () => ClientFeedbackView(project: project, controller: controller),
      );
    }
  }
}

class _BrandingItem extends StatelessWidget {
  const _BrandingItem({required this.item, required this.controller});
  final Entry item;
  final ClientController controller;

  @override
  Widget build(BuildContext context) {
    final dimensions = fieldText(item, 'dimensions');
    final description = fieldText(item, 'notes');
    return Panel(
      padding: const EdgeInsets.all(10),
      tap: () => Get.to(() => _ItemDetails(item: item, controller: controller)),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(width: 81, height: 70, child: ClientPhoto(item)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titleOf(item),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                if (description.isNotEmpty)
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                if (dimensions.isNotEmpty)
                  Text(
                    dimensions,
                    style: TextStyle(
                      color: clientInk(context),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

class _ItemDetails extends StatelessWidget {
  const _ItemDetails({required this.item, required this.controller});
  final Entry item;
  final ClientController controller;

  @override
  Widget build(BuildContext context) => ClientPage(
    title: tr2('Design details', 'تفاصيل التصميم'),
    controller: controller,
    child: ListView(
      padding: const EdgeInsets.all(22),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(height: 244, child: ClientPhoto(item)),
        ),
        Heading(titleOf(item)),
        if (fieldText(item, 'notes').isNotEmpty) Text(fieldText(item, 'notes')),
        if (fieldText(item, 'dimensions').isNotEmpty)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr2('Dimensions', 'الأبعاد')),
            subtitle: Text(fieldText(item, 'dimensions')),
          ),
        if (fieldText(item, 'filename').isNotEmpty)
          TextButton.icon(
            icon: const Icon(Icons.file_download_outlined),
            label: Text(tr2('Open attachment', 'فتح المرفق')),
            onPressed: () =>
                attempt(() => previewRecordAttachment(context, item)),
          ),
      ],
    ),
  );
}
