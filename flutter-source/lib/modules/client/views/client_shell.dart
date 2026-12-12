import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../controllers/app_controller.dart';
import '../../../models/domain.dart';
import '../../../views/session.dart';
import '../../../views/style.dart';

import '../controllers/client_controller.dart';
import '../files/client_files_view.dart';
import '../home/client_home_view.dart';
import '../meetings/client_meetings_view.dart';
import '../project/client_project_view.dart';
import '../project/client_project_picker.dart';
import 'client_components.dart';
import 'client_page.dart';

class ClientShell extends StatelessWidget {
  const ClientShell({super.key, required this.member});
  final Member member;

  @override
  Widget build(BuildContext context) => GetX<ClientController>(
    tag: '${member.org}/${member.uid}',
    init: ClientController(app, member),
    builder: (controller) {
      final selected = controller.tab.value;
      final projects = controller.projects;
      final project = controller.selection;
      Future<void> choose() async {
        final choice = await pickClientProject(context, projects, project?.id);
        if (choice != null && context.mounted) {
          controller.select(choice, selected);
        }
      }

      final destinations = ClientNavigation.destinations;
      final home = selected == ClientTab.home;
      return Scaffold(
        backgroundColor: clientPaper(context),
        appBar: AppBar(
          toolbarHeight: 48,
          backgroundColor: clientPaper(context),
          foregroundColor: clientInk(context),
          leading: Padding(
            padding: const EdgeInsetsDirectional.only(start: 12),
            child: IconButton(
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xffeaf0ee),
                foregroundColor: navy,
              ),
              icon: const BackButtonIcon(),
              onPressed: home
                  ? () => Navigator.maybePop(context)
                  : () => controller.tab.value = ClientTab.home,
            ),
          ),
          title: home
              ? null
              : Text(
                  selected == ClientTab.projects
                      ? tr2('Client / Projects', 'العميل / المشاريع')
                      : destinations[selected.index].label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
          actions: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 22),
              child: IconButton(
                tooltip: tr2('Profile', 'الحساب'),
                style: IconButton.styleFrom(
                  backgroundColor: home ? navy : const Color(0xffe5f1ef),
                  foregroundColor: home
                      ? Colors.white
                      : const Color(0xff16746f),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                onPressed: () => Get.to(
                  () =>
                      PageFrame(tr2('Profile', 'الحساب'), const ProfileView()),
                ),
                icon: Text(
                  (app.me.value?.name
                              .trim()
                              .split(RegExp(r'\s+'))
                              .take(2)
                              .where((word) => word.isNotEmpty)
                              .map((word) => word.characters.first)
                              .join() ??
                          '?')
                      .toUpperCase(),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 650),
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: {
                  PointerDeviceKind.touch,
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.stylus,
                  PointerDeviceKind.trackpad,
                },
              ),
              child: selected == ClientTab.home
                  ? ClientHomeView(
                      projects: projects,
                      onOpen: controller.select,
                    )
                  : project == null
                  ? Center(
                      child: Text(
                        tr2(
                          'No shared projects yet.',
                          'لا توجد مشاريع مشتركة بعد.',
                        ),
                      ),
                    )
                  : switch (selected) {
                      ClientTab.projects => ClientProjectView(
                        project: project,
                        controller: controller,
                        choose: choose,
                      ),
                      ClientTab.files => ClientFilesView(
                        project: project,
                        choose: choose,
                      ),
                      ClientTab.meetings => ClientMeetingsView(
                        project: project,
                        choose: choose,
                      ),
                      ClientTab.home => const SizedBox.shrink(),
                    },
            ),
          ),
        ),
        bottomNavigationBar: ClientNavigation(controller),
      );
    },
  );
}
