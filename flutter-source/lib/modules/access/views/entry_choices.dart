import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../controllers/app_controller.dart';
import '../../../models/domain.dart';
import '../../../views/style.dart';
import '../models/entry_model.dart';

const _icons = {
  Role.superAdmin: Icons.shield_outlined,
  Role.admin: Icons.admin_panel_settings_outlined,
  Role.manager: Icons.folder_outlined,
  Role.teamLeader: Icons.groups_outlined,
  Role.employee: Icons.badge_outlined,
  Role.client: Icons.person_outline,
  Role.designer3d: Icons.view_in_ar_outlined,
  Role.graphicDesigner: Icons.layers_outlined,
  Role.sales: Icons.trending_up,
  Role.hr: Icons.people_outline,
  Role.outsideEmployee: Icons.event_available_outlined,
};

class EntryChoices extends StatelessWidget {
  final bool language, create;
  final VoidCallback onBack;
  final ValueChanged<Role> onRole;
  final ValueChanged<bool> onLanguage;
  const EntryChoices({
    super.key,
    required this.language,
    required this.create,
    required this.onBack,
    required this.onRole,
    required this.onLanguage,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? Colors.white : navy;
    final surface = dark ? const Color(0xff25364b) : Colors.white;
    final title = language
        ? tr2('Language', 'اللغة')
        : tr2('Choose your role', 'اختر دورك');
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: ListView(
                key: ValueKey(language),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  Row(
                    children: [
                      IconButton.filledTonal(
                        onPressed: onBack,
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).backButtonTooltip,
                        style: IconButton.styleFrom(
                          backgroundColor: surface,
                          foregroundColor: ink,
                        ),
                        icon: const BackButtonIcon(),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          language
                              ? title
                              : create
                              ? tr2('Choose sign-up role', 'اختر دور التسجيل')
                              : tr2(
                                  'Choose sign-in role',
                                  'اختر دور تسجيل الدخول',
                                ),
                          style: TextStyle(
                            color: ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Image.asset(
                        'assets/brand/logo.png',
                        width: 25,
                        height: 36,
                        fit: BoxFit.contain,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (language) ...[
                    Text(
                      tr2(
                        'Choose the language for your workspace.',
                        'اختر لغة مساحة عملك.',
                      ),
                    ),
                    const SizedBox(height: 16),
                    for (final option in [
                      (false, 'English'),
                      (true, 'العربية'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Material(
                          color: surface,
                          borderRadius: BorderRadius.circular(16),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            minTileHeight: 64,
                            key: ValueKey(
                              'language-${option.$1 ? "ar" : "en"}',
                            ),
                            onTap: () => onLanguage(option.$1),
                            title: Text(
                              option.$2,
                              style: TextStyle(
                                color: ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ] else
                    for (final row in signupRoles.entries)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Material(
                          clipBehavior: Clip.antiAlias,
                          color: surface,
                          borderRadius: BorderRadius.circular(16),
                          child: Ink(
                            decoration: BoxDecoration(
                              gradient: dark
                                  ? const LinearGradient(
                                      colors: [
                                        Color(0xff24394a),
                                        Color(0xff182b3c),
                                      ],
                                    )
                                  : rainlightCardGradient,
                            ),
                            child: InkWell(
                              key: ValueKey('role-${row.key.name}'),
                              onTap: () => onRole(row.key),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 66,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 34,
                                        height: 34,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: dark
                                              ? const Color(0xff33485e)
                                              : [
                                                  Role.designer3d,
                                                  Role.graphicDesigner,
                                                ].contains(row.key)
                                              ? const Color(0xffeee9fa)
                                              : const Color(0xffdfebf3),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Icon(
                                          _icons[row.key],
                                          size: 19,
                                          color: ink,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              row.key == Role.graphicDesigner
                                                  ? tr2(
                                                      'Graphic Designer',
                                                      'مصمم جرافيك',
                                                    )
                                                  : label(row.key.label),
                                              style: TextStyle(
                                                fontSize: 15,
                                                color: ink,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            Text(
                                              label(row.value),
                                              style: TextStyle(
                                                fontSize: 12,
                                                height: 1.3,
                                                color: dark
                                                    ? Colors.white70
                                                    : muted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Icon(
                                        Icons.chevron_right,
                                        size: 19,
                                        color: dark ? Colors.white70 : muted,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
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
