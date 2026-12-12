import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../controllers/app_controller.dart';
import '../../../models/domain.dart';
import '../../../views/records.dart';
import '../../../views/style.dart';
import '../models/directory_model.dart';

const _ink = Color(0xff111d35);
const _subtle = Color(0xff526278);
const _outline = Color(0xffd5e2ee);
const _surface = Color(0xfff6f8fa);
const _selector = Color(0xffeff4fa);
const _blueTile = Color(0xffe4edf5);

class PeopleDirectory extends StatefulWidget {
  const PeopleDirectory({super.key});

  @override
  State<PeopleDirectory> createState() => _PeopleDirectoryState();
}

class _PeopleDirectoryState extends State<PeopleDirectory> {
  ContactDepartment? _selected;
  bool _expanded = false;

  String _historyKey(Member member) =>
      'directory.recent.${member.org}.${member.uid}';

  List<String> _history(Member member) =>
      app.prefs.getStringList(_historyKey(member)) ?? [];

  List<DirectoryContact> _contacts(Member me) {
    if (app.demo) return sampleDirectory(app.team);
    final recordsByEmail = {
      for (final entry in app.of(Kind.contact))
        if (entry.fields['email'] case final String email
            when email.trim().isNotEmpty)
          email.trim().toLowerCase(): entry,
    };
    return [
      for (final member in app.team)
        if (member.uid != me.uid && member.role != Role.client)
          DirectoryContact.workspace(
            member,
            recordsByEmail[member.email.trim().toLowerCase()],
          ),
    ];
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final member = app.me.value;
    if (member == null) return const SizedBox.shrink();
    final all = _contacts(member);
    final groups = {
      for (final department in ContactDepartment.values)
        department: all
            .where((contact) => contact.department == department)
            .toList(),
    };
    final selected = _selected;
    final shown = selected == null ? all : groups[selected]!;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.white,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
                children: [
                  Row(
                    children: [
                      _headerAction(
                        tooltip: tr2('Back', 'رجوع'),
                        asset: 'back',
                        onTap: () => Navigator.maybePop(context),
                        flip: Directionality.of(context) == TextDirection.rtl,
                      ),
                      const SizedBox(width: 14),
                      Image.asset(
                        'assets/brand/logo.png',
                        height: 24,
                        width: 16,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          label(member.role.label),
                          style: const TextStyle(
                            color: _ink,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      _headerAction(
                        tooltip: tr2('Recent contacts', 'جهات الاتصال الأخيرة'),
                        asset: 'recent',
                        onTap: () => _showHistory(member, all),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    tr2('Department contacts', 'جهات اتصال الأقسام'),
                    style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.bold,
                      fontSize: 25,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    tr2(
                      '${member.name}’s workspace',
                      'مساحة عمل ${member.name}',
                    ),
                    style: const TextStyle(color: _subtle, fontSize: 13),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    tr2('Department', 'القسم'),
                    style: const TextStyle(
                      color: _subtle,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _departmentPicker(selected),
                  if (_expanded) ...[
                    const SizedBox(height: 8),
                    _departmentMenu(all.length, groups),
                    const SizedBox(height: 22),
                    _softButton(
                      tr2('Close dropdown', 'إغلاق القائمة'),
                      () => setState(() => _expanded = false),
                    ),
                  ] else ...[
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            selected == null
                                ? tr2('Staff', 'الموظفون')
                                : tr2('Team members', 'أعضاء الفريق'),
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Text(
                          '${numberFmt(shown.length)} ${tr2('contacts', 'جهة اتصال')}',
                          style: const TextStyle(
                            color: _subtle,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (shown.isEmpty)
                      Text(
                        tr2(
                          'No contacts in this department.',
                          'لا توجد جهات اتصال في هذا القسم.',
                        ),
                        style: const TextStyle(color: _subtle),
                      ),
                    for (final entry in groups.entries)
                      if (entry.value.isNotEmpty &&
                          (selected == null || selected == entry.key)) ...[
                        if (selected == null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              label(entry.key.title),
                              style: const TextStyle(
                                color: _subtle,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        for (final contact in entry.value)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _ContactCard(
                              contact: contact,
                              onProfile: () => _showContact(member, contact),
                              onContact: () => _showContact(member, contact),
                            ),
                          ),
                      ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  });

  Widget _headerAction({
    required String tooltip,
    required String asset,
    required VoidCallback onTap,
    bool flip = false,
  }) => IconButton(
    tooltip: tooltip,
    style: IconButton.styleFrom(
      fixedSize: const Size(44, 44),
      padding: EdgeInsets.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    onPressed: onTap,
    icon: Transform.flip(flipX: flip, child: _directoryIcon(asset)),
  );

  String _departmentName(ContactDepartment? department) => department == null
      ? tr2('All departments', 'كل الأقسام')
      : label(department.title);

  Widget _departmentPicker(ContactDepartment? department) => Semantics(
    button: true,
    expanded: _expanded,
    child: Material(
      color: _selector,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(11),
        side: BorderSide(color: _expanded ? const Color(0xff5d7da7) : _outline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: () => setState(() => _expanded = !_expanded),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
          child: Row(
            children: [
              _directoryIcon('groups'),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _departmentName(department),
                  style: const TextStyle(
                    color: navy,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              AnimatedRotation(
                turns: _expanded ? .5 : 0,
                duration: const Duration(milliseconds: 160),
                child: _directoryIcon('expand'),
              ),
              const SizedBox(width: 7),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _departmentMenu(
    int total,
    Map<ContactDepartment, List<DirectoryContact>> groups,
  ) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      border: Border.all(color: _outline),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      children: [
        _option(null, total),
        for (final entry in groups.entries)
          if (entry.value.isNotEmpty) _option(entry.key, entry.value.length),
      ],
    ),
  );

  Widget _option(ContactDepartment? department, int count) {
    final selected = _selected == department;
    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? const Color(0xffe7eff5) : Colors.white,
        borderRadius: BorderRadius.circular(9),
        child: ListTile(
          minTileHeight: 50,
          title: Text(
            _departmentName(department),
            style: TextStyle(
              color: navy,
              fontSize: 14,
              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                numberFmt(count),
                style: const TextStyle(color: _subtle, fontSize: 13),
              ),
              const SizedBox(width: 12),
              if (selected)
                const Icon(Icons.check, size: 16, color: navy)
              else
                const SizedBox(width: 16),
            ],
          ),
          onTap: () => setState(() {
            _selected = department;
            _expanded = false;
          }),
        ),
      ),
    );
  }

  Widget _softButton(String text, VoidCallback action) => FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: const Color(0xffe7eff5),
      foregroundColor: navy,
    ),
    onPressed: action,
    child: Text(text),
  );

  Future<void> _showContact(Member viewer, DirectoryContact contact) async {
    final previous = _history(viewer).where((id) => id != contact.id);
    final recent = [contact.id, ...previous].take(15).toList();
    await app.prefs.setStringList(_historyKey(viewer), recent);
    if (!mounted) return;
    final number = contact.phone.replaceAll(RegExp(r'[\s().-]'), '');
    final canOpenPhone = RegExp(r'^\+?[0-9]{3,15}$').hasMatch(number);
    await Get.to<void>(
      () => PageFrame(
        tr2('Phone contact', 'جهة اتصال الهاتف'),
        ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Panel(
              child: Row(
                children: [
                  _Portrait(contact),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          contact.name,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(label(contact.job)),
                        Text(label(contact.department.title)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.phone_outlined),
              title: Text(tr2('Work mobile', 'هاتف العمل')),
              subtitle: Text(
                contact.phone.isEmpty
                    ? tr2('No work number saved', 'لم يُحفظ رقم عمل')
                    : contact.phone,
              ),
            ),
            if (canOpenPhone)
              FilledButton.icon(
                icon: const Icon(Icons.open_in_new),
                onPressed: () => _openLink(Uri(scheme: 'tel', path: number)),
                label: Text(tr2('Open phone', 'فتح الهاتف')),
              ),
            if (contact.email.isNotEmpty)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.mail_outline),
                title: Text(tr2('Work email', 'بريد العمل')),
                subtitle: Text(contact.email),
                onTap: () =>
                    _openLink(Uri(scheme: 'mailto', path: contact.email)),
              ),
            if (contact.link case final link?)
              FilledButton.icon(
                icon: const Icon(Icons.link),
                onPressed: () => _openLink(link),
                label: Text(tr2('Open contact link', 'فتح رابط الاتصال')),
              ),
            if (contact.member case final person?)
              _softButton(
                tr2('Open team profile', 'فتح ملف عضو الفريق'),
                () => Get.to(() => MemberView(person)),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openLink(Uri link) async {
    if (!await launchUrl(link, mode: LaunchMode.externalApplication) &&
        mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr2('Could not open the contact link.', 'تعذر فتح رابط الاتصال.'),
          ),
        ),
      );
    }
  }

  void _showHistory(Member member, List<DirectoryContact> all) {
    final byId = {for (final contact in all) contact.id: contact};
    final recent = _history(
      member,
    ).map((id) => byId[id]).whereType<DirectoryContact>();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text(
              tr2('Recent contacts', 'جهات الاتصال الأخيرة'),
              style: const TextStyle(
                color: _ink,
                fontSize: 23,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            if (recent.isEmpty)
              Text(
                tr2(
                  'Contacts you open will appear here.',
                  'ستظهر هنا جهات الاتصال التي تفتحها.',
                ),
                style: const TextStyle(color: _subtle),
              ),
            for (final person in recent)
              ListTile(
                leading: _Portrait(person),
                title: Text(person.name),
                subtitle: Text(label(person.job)),
                onTap: () {
                  Navigator.pop(sheet);
                  _showContact(member, person);
                },
              ),
          ],
        ),
      ),
    );
  }
}

Widget _directoryIcon(String name) => SvgPicture.asset(
  'assets/design/people_$name.svg',
  excludeFromSemantics: true,
);

class _ContactCard extends StatelessWidget {
  final DirectoryContact contact;
  final VoidCallback onProfile, onContact;
  const _ContactCard({
    required this.contact,
    required this.onProfile,
    required this.onContact,
  });

  @override
  Widget build(BuildContext context) {
    final lead = contact.rank == 'Lead';
    return Material(
      color: _surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: _outline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onProfile,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Portrait(contact),
                    const SizedBox(height: 5),
                    Text(
                      contact.name,
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      label(contact.job),
                      style: const TextStyle(color: _subtle, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (contact.rank.isNotEmpty)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: lead
                            ? const Color(0xffe2f0ed)
                            : const Color(0xffe6eef6),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        child: Text(
                          '${tr2('Rank', 'الرتبة')} · ${contact.rank}',
                          style: TextStyle(
                            color: lead ? const Color(0xff14645a) : navy,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: onContact,
                    style: TextButton.styleFrom(
                      foregroundColor: navy,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 39,
                          height: 37,
                          decoration: BoxDecoration(
                            color: _blueTile,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(Icons.call, size: 17),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          tr2('Contact', 'اتصال'),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Portrait extends StatelessWidget {
  final DirectoryContact contact;
  const _Portrait(this.contact);

  @override
  Widget build(BuildContext context) {
    final photo = contact.portrait;
    const size = 43.0;
    if (photo == null) {
      final initials = CircleAvatar(
        radius: size / 2,
        backgroundColor: _blueTile,
        foregroundColor: navy,
        child: Text(contact.name.characters.take(1).toString()),
      );
      final photoLink = contact.photoLink;
      if (photoLink == null) return initials;
      return ClipOval(
        child: Image.network(
          photoLink.toString(),
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: 129,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => initials,
        ),
      );
    }
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          children: [
            Positioned(
              left: -photo.column * size,
              top: -photo.row * size,
              width: photo.strip ? 129 : 172,
              height: photo.strip ? 43 : 86,
              child: Image.asset(
                photo.strip
                    ? 'assets/design/people_portraits_strip.png'
                    : 'assets/design/people_portraits.png',
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
