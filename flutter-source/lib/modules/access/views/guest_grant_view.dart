import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../controllers/guest_grant_controller.dart';
import '../models/account_access.dart';
import '../../../views/style.dart';

class GuestGrantView extends StatefulWidget {
  const GuestGrantView({super.key});
  @override
  State<GuestGrantView> createState() => _GuestGrantState();
}

class _GuestGrantState extends State<GuestGrantView> {
  final form = GlobalKey<FormState>();
  final username = TextEditingController(),
      mobile = TextEditingController(),
      duration = TextEditingController();
  final controller = GuestGrantController();
  int unit = 60;

  @override
  void dispose() {
    username.dispose();
    mobile.dispose();
    duration.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Outside Employee access')),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Obx(() {
            final expires = controller.expires.value,
                busy = controller.busy.value;
            if (expires != null) {
              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  const Icon(Icons.check_circle_outline, size: 48),
                  const SizedBox(height: 16),
                  Text(
                    'Access granted',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${username.text.trim()} can sign in until ${DateFormat.yMMMd().add_jm().format(expires)}.',
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Done'),
                  ),
                ],
              );
            }
            return Form(
              key: form,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    'Temporary event access',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Access starts when you grant it. The employee signs in with these details and a code sent to their phone.',
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: username,
                    enabled: !busy,
                    autocorrect: false,
                    decoration: rainlightFieldDecoration(
                      context,
                      'Username',
                      Icons.person_outline,
                    ),
                    validator: validateGuestUsername,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: mobile,
                    enabled: !busy,
                    keyboardType: TextInputType.phone,
                    decoration: rainlightFieldDecoration(
                      context,
                      'Mobile with country code',
                      Icons.phone_outlined,
                    ),
                    validator: validateGuestMobile,
                  ),
                  const SizedBox(height: 12),
                  rainlightDropdown<int>(
                    context,
                    initialValue: unit,
                    decoration: rainlightFieldDecoration(
                      context,
                      'Duration unit',
                      Icons.timer_outlined,
                    ),
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('Minutes')),
                      DropdownMenuItem(value: 60, child: Text('Hours')),
                      DropdownMenuItem(value: 1440, child: Text('Days')),
                    ],
                    onChanged: busy ? null : (v) => setState(() => unit = v!),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: duration,
                    enabled: !busy,
                    keyboardType: TextInputType.number,
                    decoration: rainlightFieldDecoration(
                      context,
                      'Duration',
                      Icons.schedule,
                    ),
                    validator: (v) {
                      final minutes =
                          (int.tryParse(v?.trim() ?? '') ?? 0) * unit;
                      return minutes < 1 ||
                              minutes >
                                  DateTime.utc(
                                    9999,
                                    12,
                                    31,
                                    23,
                                    59,
                                  ).difference(DateTime.now()).inMinutes
                          ? 'Enter a positive duration with a valid end date.'
                          : null;
                    },
                  ),
                  if (controller.error.value.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        controller.error.value,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () {
                            if (form.currentState!.validate()) {
                              FocusManager.instance.primaryFocus?.unfocus();
                              controller.grant(
                                username.text,
                                mobile.text,
                                int.parse(duration.text.trim()) * unit,
                              );
                            }
                          },
                    child: Text(busy ? 'Granting access…' : 'Grant access'),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    ),
  );
}
