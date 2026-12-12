import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../controllers/app_controller.dart';
import '../../../models/domain.dart';
import '../../../views/style.dart';
import '../controllers/meeting_controller.dart';
import '../models/meeting_request.dart';
import 'meeting_shared.dart';

void openMeetingRequests() => Get.to(() => const MeetingQueueView());

class MeetingQueueView extends StatelessWidget {
  const MeetingQueueView({super.key});

  @override
  Widget build(BuildContext context) => Obx(() {
    final requests = app.of(Kind.meetingRequest)
      ..sort((a, b) {
        if ((a.status == 'pending') != (b.status == 'pending')) {
          return a.status == 'pending' ? -1 : 1;
        }
        return b.updated.compareTo(a.updated);
      });
    return PageFrame(
      tr2('Meeting requests', 'طلبات الاجتماعات'),
      ListView(
        padding: const EdgeInsets.all(18),
        children: [
          if (requests.isEmpty)
            Text(tr2('No meeting requests yet.', 'لا توجد طلبات اجتماع بعد.')),
          for (final entry in requests) MeetingRequestCard(entry),
        ],
      ),
    );
  });
}

class MeetingRequestCard extends StatelessWidget {
  const MeetingRequestCard(this.request, {super.key});
  final Entry request;

  @override
  Widget build(BuildContext context) {
    final confirmed = meetingTime(request, 'confirmedAt');
    final proposed = meetingTime(request, 'proposedAt');
    final requested = meetingTime(request, 'requestedAt');
    final note = fieldText(request, 'reviewNote');
    final project = app
        .of(Kind.project)
        .firstWhereOrNull((p) => p.id == request.projectId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Panel(
        tap: () => Get.to(() => MeetingRequestView(request.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 9,
              runSpacing: 4,
              children: [
                Text(
                  titleOf(request),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                MeetingStatus(request.status),
              ],
            ),
            if (project != null) Text(titleOf(project)),
            if (confirmed ?? proposed ?? requested case final time?) ...[
              const SizedBox(height: 6),
              Text(meetingSlot(context, time)),
            ],
            if (note.isNotEmpty) ...[const SizedBox(height: 6), Text(note)],
          ],
        ),
      ),
    );
  }
}

class MeetingRequestView extends StatefulWidget {
  const MeetingRequestView(this.id, {super.key});
  final String id;

  @override
  State<MeetingRequestView> createState() => _MeetingRequestViewState();
}

class _MeetingRequestViewState extends State<MeetingRequestView> {
  bool saving = false;

  Future<void> _review(Entry request, String status) async {
    if (saving) return;
    final client = app.me.value?.role == Role.client;
    if (!client) {
      final reply = await showDialog<({String note, DateTime? slot})>(
        context: context,
        builder: (_) => _MeetingReplyDialog(request: request, status: status),
      );
      if (reply == null || !mounted) return;
      await _save(request, status, reply.note, reply.slot);
    } else {
      await _save(request, status, '', null);
    }
  }

  Future<void> _save(
    Entry request,
    String status,
    String note,
    DateTime? slot,
  ) async {
    setState(() => saving = true);
    try {
      await const MeetingController().respond(
        request,
        status,
        note,
        time: slot,
      );
    } on ArgumentError {
      notice(
        tr2(
          'Choose a different future time.',
          'اختر موعدًا مستقبليًا مختلفًا.',
        ),
      );
    } catch (error) {
      notice(app.errorText(error));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final request = app
        .of(Kind.meetingRequest)
        .firstWhereOrNull((row) => row.id == widget.id);
    final member = app.me.value;
    if (request == null || member == null) return const SizedBox.shrink();
    final actions = meetingActions(request, member);
    final note = fieldText(request, 'notes');
    final review = fieldText(request, 'reviewNote');
    return PageFrame(
      tr2('Meeting request', 'طلب اجتماع'),
      ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Heading(titleOf(request)),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: MeetingStatus(request.status),
          ),
          const SizedBox(height: 13),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (key, caption) in [
                  ('requestedAt', tr2('Requested time', 'الوقت المطلوب')),
                  ('proposedAt', tr2('Proposed time', 'الوقت المقترح')),
                  ('confirmedAt', tr2('Confirmed time', 'الوقت المؤكد')),
                ])
                  if (meetingTime(request, key) case final time?)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(caption),
                      subtitle: Text(meetingSlot(context, time)),
                    ),
              ],
            ),
          ),
          if (note.isNotEmpty) ...[
            Heading(tr2('Client notes', 'ملاحظات العميل')),
            Text(note),
          ],
          if (review.isNotEmpty) ...[
            Heading(tr2('Office response', 'رد المكتب')),
            Text(review),
          ],
          const SizedBox(height: 14),
          for (final action in actions)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: action == 'approved'
                  ? FilledButton(
                      onPressed: saving ? null : () => _review(request, action),
                      child: Text(
                        member.role == Role.client
                            ? tr2('Accept proposed time', 'قبول الوقت المقترح')
                            : tr2(
                                'Approve requested time',
                                'الموافقة على الموعد المطلوب',
                              ),
                      ),
                    )
                  : OutlinedButton(
                      onPressed: saving ? null : () => _review(request, action),
                      child: Text(
                        action == 'changeProposed'
                            ? tr2('Suggest another time', 'اقتراح موعد آخر')
                            : tr2(
                                'Decline with a reason',
                                'الرفض مع ذكر السبب',
                              ),
                      ),
                    ),
            ),
        ],
      ),
    );
  });
}

class _MeetingReplyDialog extends StatefulWidget {
  const _MeetingReplyDialog({required this.request, required this.status});
  final Entry request;
  final String status;

  @override
  State<_MeetingReplyDialog> createState() => _MeetingReplyDialogState();
}

class _MeetingReplyDialogState extends State<_MeetingReplyDialog> {
  final form = GlobalKey<FormState>();
  final note = TextEditingController();
  DateTime? slot;
  bool missingSlot = false;

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final needsTime = widget.status == 'changeProposed';
    final needsNote = widget.status != 'approved';
    return AlertDialog(
      title: Text(switch (widget.status) {
        'approved' => tr2('Confirm this time?', 'تأكيد هذا الموعد؟'),
        'changeProposed' => tr2('Suggest another time', 'اقتراح موعد آخر'),
        _ => tr2('Decline meeting request', 'رفض طلب الاجتماع'),
      }),
      content: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (needsTime)
                TextButton.icon(
                  onPressed: () async {
                    final time = await pickMeetingSlot(
                      context,
                      initial:
                          slot ?? meetingTime(widget.request, 'requestedAt'),
                    );
                    if (time != null && mounted) {
                      setState(() {
                        slot = time;
                        missingSlot = false;
                      });
                    }
                  },
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(
                    slot == null
                        ? tr2('Choose another time', 'اختر موعدًا آخر')
                        : meetingSlot(context, slot!),
                  ),
                ),
              if (missingSlot)
                Text(
                  tr2(
                    'Choose a different future time.',
                    'اختر موعدًا مستقبليًا مختلفًا.',
                  ),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              TextFormField(
                controller: note,
                minLines: 2,
                maxLines: 4,
                maxLength: 1000,
                decoration: rainlightFieldDecoration(
                  context,
                  needsNote
                      ? tr2(
                          'Reason or review note',
                          'السبب أو ملاحظات المراجعة',
                        )
                      : tr2('Optional note', 'ملاحظة اختيارية'),
                  Icons.notes,
                  multiline: true,
                ),
                validator: (value) => needsNote && (value ?? '').trim().isEmpty
                    ? tr2(
                        'Enter a reason for the client.',
                        'أدخل سببًا ليظهر للعميل.',
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: () {
            final valid = form.currentState!.validate();
            if (needsTime &&
                (slot == null ||
                    !slot!.isAfter(DateTime.now()) ||
                    slot == meetingTime(widget.request, 'requestedAt'))) {
              setState(() => missingSlot = true);
              return;
            }
            if (valid) {
              Navigator.pop(context, (note: note.text, slot: slot));
            }
          },
          child: Text(tr2('Send response', 'إرسال الرد')),
        ),
      ],
    );
  }
}
