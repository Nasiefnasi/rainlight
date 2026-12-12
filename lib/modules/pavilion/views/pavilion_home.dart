import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/pavilion_controller.dart';
import '../../../models/domain.dart';
import 'pavilion_delivery.dart';
import 'pavilion_widgets.dart';
import '../../../views/records.dart';
import '../../../views/session.dart';
import '../../../views/style.dart';

class PavilionTaskCard extends StatelessWidget {
  final Role role;
  const PavilionTaskCard(this.role, {super.key});
  @override
  Widget build(BuildContext context) {
    final controller = PavilionController.instance;
    return Obx(() {
      final task = controller.current.value;
      final owner = role == Role.designer3d;
      final caption = switch (role) {
        Role.graphicDesigner => '3D presentation handoff',
        Role.client => '3D design reviews',
        Role.teamLeader => '3D team review',
        _ => 'Afterlight pavilion',
      };
      return Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: const BoxDecoration(
            gradient: rainlightCardGradient,
          ),
          child: InkWell(
            onTap: () => Get.to(() => PavilionDelivery(viewer: role)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: pavilionText(
                          owner
                              ? 'PRIORITY TASK  /  3D DESIGN'
                              : 'AF–018  /  AFTERLIGHT PAVILION',
                          10,
                          color: const Color(0xff44617d),
                          weight: FontWeight.bold,
                        ),
                      ),
                      pavilionText(
                        '${task.percent}%',
                        16,
                        color: navy,
                        weight: FontWeight.bold,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  pavilionText(
                    caption,
                    21,
                    color: navy,
                    weight: FontWeight.bold,
                  ),
                  const SizedBox(height: 5),
                  pavilionText(
                    owner
                        ? 'PDF due 18 Dec · 12:00 GST'
                        : task.actor == role
                        ? 'Ready for your review'
                        : 'View the delivery status',
                    12,
                    color: pavilionMuted,
                  ),
                  const SizedBox(height: 7),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: navy,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: pavilionText(
                      owner ? 'Open task brief  →' : 'Open reviews  →',
                      13,
                      color: Colors.white,
                      weight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}

class PavilionDesignerHome extends StatelessWidget {
  final Member member;
  const PavilionDesignerHome(this.member, {super.key});

  @override
  Widget build(BuildContext context) {
    void task() =>
        Get.to(() => const PavilionDelivery(viewer: Role.designer3d));
    Widget section(String name) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 9),
      child: pavilionText(
        name,
        16,
        color: Colors.white,
        weight: FontWeight.w600,
      ),
    );
    Widget metric(
      String name,
      String number,
      IconData icon,
      VoidCallback open,
    ) => Material(
      color: const Color(0xffdae8ef),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              pavilionText(name, 13, weight: FontWeight.w500),
              const SizedBox(height: 8),
              pavilionText(number, 29, color: navy, weight: FontWeight.bold),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  pavilionText(
                    'Open',
                    11,
                    color: navy,
                    weight: FontWeight.bold,
                  ),
                  Icon(icon, size: 19, color: navy),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    Widget row(String title, String sub, IconData icon, VoidCallback open) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: Material(
            color: const Color(0xffe4edf3),
            borderRadius: BorderRadius.circular(15),
            child: ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              leading: Icon(icon, color: navy),
              title: pavilionText(title, 15, weight: FontWeight.w500),
              subtitle: pavilionText(sub, 12, color: pavilionMuted),
              trailing: pavilionIcon('chevron', 15),
              onTap: open,
            ),
          ),
        );
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xff53708b),
            Color(0xff2b4b6c),
            Color(0xff132d52),
            navy,
          ],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          children: [
            Row(
              children: [
                Image.asset(
                  'assets/brand/logo.png',
                  width: 26,
                  height: 39,
                  fit: BoxFit.contain,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: pavilionText(
                    '3D Designer',
                    17,
                    color: Colors.white,
                    weight: FontWeight.bold,
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Notifications',
                  onPressed: () => openList(Kind.notification),
                  icon: const Icon(Icons.notifications_none, color: navy),
                ),
                const SizedBox(width: 8),
                CircleAvatar(
                  radius: 19,
                  backgroundColor: const Color(0xffe2f4e9),
                  child: pavilionText(
                    member.name.characters.take(2).toString().toUpperCase(),
                    12,
                    color: navy,
                    weight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            pavilionText(
              'Welcome, ${member.name.split(' ').first}!',
              24,
              color: Colors.white,
              weight: FontWeight.bold,
            ),
            const SizedBox(height: 4),
            pavilionText(
              'Friday, 18 December · 3D studio',
              12,
              color: Colors.white,
            ),
            const SizedBox(height: 12),
            const PavilionTaskCard(Role.designer3d),
            const SizedBox(height: 12),
            Material(
              color: const Color(0xffe5eef4),
              borderRadius: BorderRadius.circular(22),
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.search, color: navy),
                title: pavilionText('Search projects, people or tasks', 14),
                onTap: () => Get.to(() => const RecordsView()),
              ),
            ),
            section('Today’s overview'),
            Row(
              children: [
                Expanded(
                  child: metric(
                    'Camera views',
                    '03',
                    Icons.view_in_ar,
                    () => Get.to(
                      () => const PavilionDelivery(
                        viewer: Role.designer3d,
                        reference: 'model',
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: metric(
                    'Model review',
                    '01',
                    Icons.layers_outlined,
                    task,
                  ),
                ),
              ],
            ),
            section('Featured scene'),
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Get.to(
                  () => const PavilionDelivery(
                    viewer: Role.designer3d,
                    reference: 'model',
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            pavilionText(
                              'FEATURED SCENE',
                              10,
                              color: pavilionMuted,
                              weight: FontWeight.bold,
                            ),
                            const SizedBox(height: 7),
                            pavilionText(
                              'Afterlight pavilion',
                              20,
                              color: navy,
                              weight: FontWeight.bold,
                            ),
                            const SizedBox(height: 9),
                            pavilionText(
                              'Open scene  →',
                              12,
                              color: navy,
                              weight: FontWeight.bold,
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: Image.asset(
                        'assets/pavilion/pavilion.png',
                        height: 138,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            section('Today’s render queue'),
            row(
              'Submit 3D for approval',
              'Model, camera views and review status',
              Icons.view_in_ar,
              task,
            ),
            row(
              'Camera set',
              '03 · North elevation · 3 views',
              Icons.layers_outlined,
              () => Get.to(
                () => const PavilionDelivery(
                  viewer: Role.designer3d,
                  reference: 'model',
                ),
              ),
            ),
            row(
              'Model package',
              'Pavilion_v04.glb · 24 MB',
              Icons.folder_outlined,
              () => Get.to(
                () => const PavilionDelivery(
                  viewer: Role.designer3d,
                  reference: 'model',
                ),
              ),
            ),
            section('Workspace'),
            row(
              'Review scene handoff',
              'Afterlight pavilion',
              Icons.assignment_outlined,
              task,
            ),
            row(
              'Project status',
              'Presentation and CAD approvals',
              Icons.timeline,
              task,
            ),
            row(
              'Language',
              'Language and theme',
              Icons.translate,
              () => Get.to(() => const LanguageView()),
            ),
          ],
        ),
      ),
    );
  }
}
