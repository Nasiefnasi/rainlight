import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../controllers/pavilion_controller.dart';
import '../../../models/domain.dart';
import '../models/pavilion_delivery.dart';
import 'pavilion_widgets.dart';
import '../../../views/style.dart';

class PavilionDelivery extends StatefulWidget {
  final Role? viewer;
  final String? reference;
  const PavilionDelivery({super.key, this.viewer, this.reference});
  @override
  State<PavilionDelivery> createState() => _PavilionDeliveryState();
}

class _PavilionDeliveryState extends State<PavilionDelivery> {
  late final controller = PavilionController.instance;
  late String page =
      widget.reference ?? controller.current.value.entry(widget.viewer);
  final history = <String>[];
  final scroll = ScrollController();

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void display(String next, {bool replace = false, bool commit = false}) {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      if (commit) {
        history.clear();
      } else if (!replace) {
        history.add(page);
      }
      page = next;
    });
  }

  void back() {
    if (history.isNotEmpty) {
      display(history.removeLast(), replace: true);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> go(String target) async {
    if (controller.saving.value) return;
    if (target == 'back' || target == 'close') {
      back();
      return;
    }
    if (target == 'exit') {
      Navigator.of(context).pop();
      return;
    }
    if (target == 'replay') {
      try {
        if (await controller.replay() && mounted) {
          display('brief', commit: true);
        }
      } catch (_) {
        if (mounted) {
          notice('Could not save the task on this device. Please try again.');
        }
      }
      return;
    }
    final prefix = target.split(':');
    final next = prefix.last;
    final checkpoint = DeliveryCheckpoint.parse(next);
    if (checkpoint != null && next != controller.current.value.key) {
      try {
        if (!await controller.advance(page, next, widget.viewer)) return;
      } catch (_) {
        if (mounted) {
          notice('Could not save the task on this device. Please try again.');
        }
        return;
      }
      if (mounted) display(next, commit: true);
    } else {
      display(next, replace: prefix.first == 'swap');
    }
  }

  bool allowedLink(String target) {
    final viewer = widget.viewer;
    if (viewer == null) return true;
    if (target.startsWith('teamReview')) return viewer == Role.teamLeader;
    if (target.startsWith('brandReview')) return viewer == Role.graphicDesigner;
    if (target.startsWith('inbox_') ||
        target.startsWith('clientPdf') ||
        target.startsWith('clientCad')) {
      return viewer == Role.client;
    }
    if (target.startsWith('cadPrep') ||
        target.startsWith('pdfPick') ||
        target.startsWith('cadPick')) {
      return viewer == Role.designer3d;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<PavilionBook>(
    future: PavilionBook.bundled,
    initialData: PavilionBook.loaded,
    builder: (context, snapshot) {
      if (!snapshot.hasData) {
        return Scaffold(
          body: Center(
            child: snapshot.hasError
                ? const Text('Unable to open the pavilion task.')
                : const CircularProgressIndicator(),
          ),
        );
      }
      final waiting = page == 'waiting';
      final data = waiting
          ? <String, dynamic>{
              'role': widget.viewer!.label.en,
              'title': '3D design reviews',
              'subtitle': 'Afterlight pavilion · Model M04',
              'body': [
                {
                  'type': 'notice',
                  'args': [
                    'No decision needed',
                    'The next review will appear here when it is your turn.',
                  ],
                },
              ],
              'footer': ['Return to workspace', 'exit'],
            }
          : snapshot.data!.screen(page);
      final rawFooter = List<String>.from(data['footer']);
      final footer = allowedLink(rawFooter[1])
          ? rawFooter
          : ['Return to workspace', 'exit'];
      final blocks = (data['body'] as List).cast<Map<String, dynamic>>().where(
        (b) => widget.viewer == null || b['type'] != 'handoff',
      );
      final closeIcon =
          const {'website', 'tips', 'model'}.contains(page) ||
          RegExp(r'^(pdf[123][12]|plan[12][12])$').hasMatch(page);
      return PopScope(
        canPop: history.isEmpty,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) back();
        },
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.dark.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.white,
            systemNavigationBarIconBrightness: Brightness.dark,
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Scaffold(
              backgroundColor: pavilionPaper,
              body: SafeArea(
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 9),
                          child: Row(
                            children: [
                              IconButton.filledTonal(
                                tooltip: closeIcon ? 'Close preview' : 'Back',
                                onPressed: back,
                                style: IconButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  backgroundColor: const Color(0xffe2ebf2),
                                  minimumSize: const Size(44, 44),
                                ),
                                icon: closeIcon
                                    ? const Icon(
                                        Icons.keyboard_arrow_down,
                                        color: navy,
                                      )
                                    : pavilionIcon('back', 44),
                              ),
                              const SizedBox(width: 14),
                              Image.asset(
                                'assets/brand/logo.png',
                                width: 19,
                                height: 28,
                                fit: BoxFit.contain,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: pavilionText(
                                  data['role'],
                                  13,
                                  color: navy,
                                  weight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: ListView(
                            controller: scroll,
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                            children: [
                              Semantics(
                                header: true,
                                child: pavilionText(
                                  data['title'],
                                  25,
                                  weight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 3),
                              pavilionText(
                                data['subtitle'],
                                12,
                                color: pavilionMuted,
                              ),
                              const SizedBox(height: 16),
                              for (final block in blocks)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: DeliveryBlock(block, go),
                                ),
                              if (widget.viewer == null &&
                                  page.startsWith('status_done'))
                                DeliveryButton(
                                  'Start a new walkthrough',
                                  () => go('replay'),
                                  primary: false,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              bottomNavigationBar: DecoratedBox(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Color(0xffd9e3e9))),
                ),
                child: SafeArea(
                  top: false,
                  child: Center(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                        child: Obx(
                          () => DeliveryButton(
                            footer[0],
                            controller.saving.value
                                ? null
                                : () => go(footer[1]),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
