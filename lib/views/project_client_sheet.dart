part of 'records.dart';

class _AddProjectClientSheet extends StatefulWidget {
  const _AddProjectClientSheet();

  @override
  State<_AddProjectClientSheet> createState() => _AddProjectClientSheetState();
}

class _AddProjectClientSheetState extends State<_AddProjectClientSheet> {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final company = TextEditingController();
  final email = TextEditingController();
  final phone = TextEditingController();
  bool saving = false;
  String error = '';

  @override
  void dispose() {
    for (final controller in [name, company, email, phone]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    if (saving || !formKey.currentState!.validate()) return;
    setState(() {
      saving = true;
      error = '';
    });
    try {
      final details = {
        'company': company.text.trim(),
        'email': email.text.trim(),
        'phone': phone.text.trim(),
      }..removeWhere((_, value) => value.isEmpty);
      final contact = await app.create(
        Kind.clientContact,
        name.text.trim(),
        details,
        '',
        const [],
      );
      if (mounted) Navigator.pop(context, contact);
    } catch (failure) {
      if (!mounted) return;
      setState(() {
        saving = false;
        error = app.errorText(failure);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget field(
      TextEditingController controller,
      String title,
      IconData icon, {
      int limit = 160,
      TextInputType? keyboard,
      FormFieldValidator<String>? validator,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        enabled: !saving,
        decoration: rainlightFieldDecoration(
          context,
          title,
          icon,
        ).copyWith(counterText: ''),
        keyboardType: keyboard,
        maxLength: limit,
        validator: validator,
      ),
    );
    return PopScope(
      canPop: !saving,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Heading(tr2('Add client', 'إضافة عميل')),
                  field(
                    name,
                    tr2('Client name', 'اسم العميل'),
                    Icons.person_outline,
                    validator: (value) => (value ?? '').trim().isEmpty
                        ? tr2('Enter a client name', 'أدخل اسم العميل')
                        : null,
                  ),
                  field(
                    company,
                    tr2('Company', 'الشركة'),
                    Icons.business_outlined,
                  ),
                  field(
                    email,
                    tr2('Email', 'البريد الإلكتروني'),
                    Icons.email_outlined,
                    keyboard: TextInputType.emailAddress,
                    limit: 254,
                    validator: (value) {
                      final address = (value ?? '').trim();
                      return address.isNotEmpty &&
                              !RegExp(
                                r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                              ).hasMatch(address)
                          ? tr2(
                              'Enter a valid email address',
                              'أدخل بريدًا إلكترونيًا صالحًا',
                            )
                          : null;
                    },
                  ),
                  field(
                    phone,
                    tr2('Phone', 'رقم الهاتف'),
                    Icons.phone_outlined,
                    keyboard: TextInputType.phone,
                    limit: 40,
                  ),
                  if (error.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        error,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  FilledButton(
                    onPressed: saving ? null : save,
                    child: Text(
                      saving
                          ? tr2('Saving…', 'جارٍ الحفظ…')
                          : tr2('Save client', 'حفظ العميل'),
                    ),
                  ),
                  TextButton(
                    onPressed: saving ? null : () => Navigator.pop(context),
                    child: Text(
                      MaterialLocalizations.of(context).cancelButtonLabel,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProjectTeamPicker extends StatelessWidget {
  const _ProjectTeamPicker({
    required this.people,
    required this.selected,
    required this.managerId,
    required this.clientName,
    required this.onManagerChanged,
    required this.onSelectionChanged,
  });

  final List<Member> people;
  final Set<String> selected;
  final String? managerId;
  final String clientName;
  final ValueChanged<Member?> onManagerChanged;
  final void Function(Iterable<String>, bool) onSelectionChanged;

  @override
  Widget build(BuildContext context) {
    final managers = people.where(
      (person) => person.role == Role.manager || person.uid == managerId,
    );
    final leads = people.where((person) => person.role == Role.teamLeader);
    final clients = people.where(
      (person) => person.role == Role.client && person.name == clientName,
    );
    Widget roleRow(Role role, String title) {
      final ids = people
          .where((person) => person.role == role)
          .map((person) => person.uid)
          .toList();
      final assigned = ids.where(selected.contains).length;
      return _ProjectTeamCheck(
        title: title,
        subtitle: ids.isEmpty
            ? tr2('No team members available', 'لا يوجد أعضاء متاحون')
            : tr2(
                '${numberFmt(ids.length)} ${ids.length == 1 ? 'member' : 'members'}',
                '${numberFmt(ids.length)} من الأعضاء',
              ),
        checked: ids.isNotEmpty && assigned == ids.length,
        onChanged: ids.isEmpty
            ? null
            : (value) => onSelectionChanged(ids, value),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final person in managers)
          _ProjectTeamCheck(
            title: person.name,
            subtitle: tr2('Project manager', 'مدير المشروع'),
            checked: person.uid == managerId,
            onChanged: (value) => onManagerChanged(value ? person : null),
          ),
        for (final person in leads)
          _ProjectTeamCheck(
            title: person.name,
            subtitle: label(person.role.label),
            checked: selected.contains(person.uid),
            onChanged: (value) => onSelectionChanged([person.uid], value),
          ),
        roleRow(
          Role.graphicDesigner,
          tr2('Graphic Design', 'التصميم الجرافيكي'),
        ),
        roleRow(Role.designer3d, tr2('3D Design', 'التصميم ثلاثي الأبعاد')),
        for (final person in clients)
          _ProjectTeamCheck(
            title: person.name,
            subtitle: tr2('Client app access', 'وصول العميل إلى التطبيق'),
            checked: selected.contains(person.uid),
            onChanged: (value) => onSelectionChanged([person.uid], value),
          ),
      ],
    );
  }
}

class _ProjectTeamCheck extends StatelessWidget {
  const _ProjectTeamCheck({
    required this.title,
    required this.subtitle,
    required this.checked,
    required this.onChanged,
  });

  final String title, subtitle;
  final bool checked;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(14);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: checked ? colors.primary.withValues(alpha: .08) : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: checked ? colors.primary : colors.outlineVariant,
          ),
        ),
        child: CheckboxListTile(
          shape: RoundedRectangleBorder(borderRadius: radius),
          value: checked,
          onChanged: onChanged == null
              ? null
              : (value) => onChanged!(value ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(subtitle),
        ),
      ),
    );
  }
}
