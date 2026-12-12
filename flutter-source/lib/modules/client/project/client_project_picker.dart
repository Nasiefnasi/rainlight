import 'package:flutter/material.dart';

import '../../../controllers/app_controller.dart';
import '../../../views/style.dart';
import '../models/client_project.dart';
import '../views/client_components.dart';

Future<ClientProject?> pickClientProject(
  BuildContext context,
  List<ClientProject> projects,
  String? selectedId,
) => showModalBottomSheet<ClientProject>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  backgroundColor: clientPaper(context),
  constraints: const BoxConstraints(maxWidth: 480),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(27)),
  ),
  builder: (context) =>
      _ProjectPicker(projects: projects, selectedId: selectedId),
);

class _ProjectPicker extends StatelessWidget {
  const _ProjectPicker({required this.projects, required this.selectedId});

  final List<ClientProject> projects;
  final String? selectedId;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .68,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 15),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr2('Choose project', 'اختر مشروعًا'),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: clientInk(context),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: () => Navigator.pop(context),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xffe3edf2),
                    foregroundColor: navy,
                  ),
                  icon: const Icon(Icons.close, size: 19),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: projects.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) => _ProjectOption(
                  project: projects[index],
                  selected: projects[index].id == selectedId,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ProjectOption extends StatelessWidget {
  const _ProjectOption({required this.project, required this.selected});

  final ClientProject project;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = clientInk(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: dark
                ? const LinearGradient(
                    colors: [Color(0xff203044), Color(0xff263f58)],
                  )
                : rainlightCardGradient,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? const Color(0xff6887a2)
                  : dark
                  ? const Color(0xff30465a)
                  : const Color(0xffcbdee9),
            ),
          ),
          child: ListTile(
            onTap: () => Navigator.pop(context, project),
            contentPadding: const EdgeInsets.symmetric(horizontal: 11),
            leading: DecoratedBox(
              decoration: BoxDecoration(
                color: selected ? navy : const Color(0xffe3edf2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Padding(
                padding: const EdgeInsets.all(9),
                child: Icon(
                  Icons.folder_outlined,
                  color: selected ? Colors.white : navy,
                  size: 20,
                ),
              ),
            ),
            title: Text(
              titleOf(project.project),
              style: TextStyle(color: accent, fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              project.completed
                  ? tr2('Previous event', 'فعالية سابقة')
                  : tr2('Active project', 'مشروع جارٍ'),
            ),
            trailing: Icon(
              selected ? Icons.check_circle : Icons.chevron_right,
              color: accent,
              size: 19,
            ),
          ),
        ),
      ),
    );
  }
}
