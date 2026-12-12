import 'package:flutter/material.dart';

import '../../../controllers/app_controller.dart';
import '../../../models/domain.dart';
import '../../../views/style.dart';
import '../controllers/meeting_controller.dart';
import 'meeting_shared.dart';

class NewMeetingView extends StatefulWidget {
  const NewMeetingView(this.project, {super.key});
  final Entry project;

  @override
  State<NewMeetingView> createState() => _NewMeetingViewState();
}

class _NewMeetingViewState extends State<NewMeetingView> {
  final form = GlobalKey<FormState>();
  final subject = TextEditingController();
  final note = TextEditingController();
  DateTime? slot;
  bool saving = false;

  @override
  void dispose() {
    subject.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (saving || !form.currentState!.validate()) return;
    final time = slot;
    if (time == null || !time.isAfter(DateTime.now())) {
      notice(
        tr2('Choose a future meeting time.', 'اختر موعد اجتماع في المستقبل.'),
      );
      return;
    }
    setState(() => saving = true);
    try {
      await const MeetingController().request(
        widget.project,
        subject.text,
        time,
        note.text,
      );
      if (mounted) Navigator.pop(context);
      notice(tr2('Meeting request sent.', 'تم إرسال طلب الاجتماع.'));
    } catch (error) {
      notice(app.errorText(error));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    tr2('New meeting', 'اجتماع جديد'),
    Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Heading(titleOf(widget.project)),
          TextFormField(
            controller: subject,
            maxLength: 160,
            decoration: rainlightFieldDecoration(
              context,
              tr2('Meeting subject', 'موضوع الاجتماع'),
              Icons.title,
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? tr2('Enter a meeting subject.', 'أدخل موضوع الاجتماع.')
                : null,
          ),
          const SizedBox(height: 10),
          Panel(
            tap: saving
                ? null
                : () async {
                    final time = await pickMeetingSlot(context, initial: slot);
                    if (time != null && mounted) setState(() => slot = time);
                  },
            child: Row(
              children: [
                const Icon(Icons.calendar_month_outlined),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    slot == null
                        ? tr2('Choose date and time', 'اختر التاريخ والوقت')
                        : meetingSlot(context, slot!),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: note,
            maxLength: 1000,
            minLines: 2,
            maxLines: 4,
            decoration: rainlightFieldDecoration(
              context,
              tr2('Meeting notes (optional)', 'ملاحظات الاجتماع (اختياري)'),
              Icons.notes,
              multiline: true,
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: saving ? null : _submit,
            child: Text(tr2('Send meeting request', 'إرسال طلب الاجتماع')),
          ),
        ],
      ),
    ),
  );
}
