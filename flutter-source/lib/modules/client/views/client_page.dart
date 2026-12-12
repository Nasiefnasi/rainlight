import 'package:flutter/material.dart';

import '../../../controllers/app_controller.dart';
import '../../home/views/bottom_navigation.dart';
import '../controllers/client_controller.dart';
import 'client_components.dart';

class ClientNavigation extends StatelessWidget {
  const ClientNavigation(this.controller, {super.key, this.onNavigate});

  final ClientController controller;
  final VoidCallback? onNavigate;

  static List<({IconData icon, String label})> get destinations => [
    (icon: Icons.home_outlined, label: tr2('Home', 'الرئيسية')),
    (icon: Icons.folder_outlined, label: tr2('Projects', 'المشاريع')),
    (icon: Icons.description_outlined, label: tr2('Files', 'الملفات')),
    (icon: Icons.videocam_outlined, label: tr2('Meetings', 'الاجتماعات')),
  ];

  @override
  Widget build(BuildContext context) => RainlightBottomNavigation(
    backgroundColor: clientPaper(context),
    maxWidth: 334,
    tabSpacing: 12,
    destinations: destinations,
    selectedIndex: controller.tab.value.index,
    onSelected: (index) {
      controller.tab.value = ClientTab.values[index];
      onNavigate?.call();
    },
  );
}

class ClientPage extends StatelessWidget {
  const ClientPage({
    super.key,
    required this.title,
    required this.controller,
    required this.child,
  });
  final String title;
  final ClientController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: clientPaper(context),
    appBar: AppBar(
      backgroundColor: clientPaper(context),
      foregroundColor: clientInk(context),
      toolbarHeight: 48,
      title: Text(
        title,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    body: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 650),
        child: child,
      ),
    ),
    bottomNavigationBar: ClientNavigation(
      controller,
      onNavigate: () => Navigator.pop(context),
    ),
  );
}
