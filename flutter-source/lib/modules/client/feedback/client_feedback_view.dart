import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../controllers/app_controller.dart';
import '../../../views/style.dart';
import '../controllers/client_controller.dart';
import '../models/client_project.dart';
import '../views/client_components.dart';
import '../views/client_page.dart';

class ClientFeedbackView extends StatefulWidget {
  const ClientFeedbackView({
    super.key,
    required this.project,
    required this.controller,
  });
  final ClientProject project;
  final ClientController controller;

  @override
  State<ClientFeedbackView> createState() => _ClientFeedbackViewState();
}

class _ClientFeedbackViewState extends State<ClientFeedbackView> {
  final comment = TextEditingController();
  int stars = 0;
  bool submitted = false;

  @override
  void dispose() {
    comment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    try {
      final saved = await widget.controller.saveFeedback(
        widget.project,
        stars,
        comment.text,
      );
      if (saved && mounted) setState(() => submitted = true);
    } catch (error) {
      notice(app.errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final review = widget.controller.reviews[widget.project.id];
    final done = submitted || review?.rating != null;
    final saving = widget.controller.busy.value;
    return ClientPage(
      title: tr2('Final feedback', 'التقييم النهائي'),
      controller: widget.controller,
      child: ListView(
        padding: const EdgeInsets.all(22),
        children: [
          const Align(
            alignment: AlignmentDirectional.centerStart,
            child: StateBadge('approved'),
          ),
          Heading(
            done
                ? tr2('Feedback submitted', 'تم إرسال التقييم')
                : tr2('How was your event?', 'كيف كانت فعاليتك؟'),
          ),
          Text(titleOf(widget.project.project)),
          if (done) ...[
            const SizedBox(height: 15),
            ClientRating(review?.rating ?? stars),
            if ((review?.comment ?? comment.text).trim().isNotEmpty)
              Text(review?.comment ?? comment.text.trim()),
            const SizedBox(height: 20),
            ClientAction(
              tr2('Return to Client Home', 'العودة إلى الرئيسية'),
              onPressed: () {
                widget.controller.tab.value = ClientTab.home;
                Navigator.pop(context);
              },
            ),
          ] else ...[
            Heading(tr2('Star rating *', 'التقييم بالنجوم *')),
            ClientRating(
              stars,
              onChanged: (value) => setState(() => stars = value),
            ),
            Heading(
              tr2('Written feedback (optional)', 'ملاحظات مكتوبة (اختياري)'),
            ),
            TextField(
              controller: comment,
              maxLines: 4,
              maxLength: 1000,
              decoration: rainlightFieldDecoration(
                context,
                null,
                Icons.edit_outlined,
                hintText: tr2(
                  'Tell us about your experience',
                  'أخبرنا عن تجربتك',
                ),
                multiline: true,
              ),
            ),
            ClientAction(
              tr2('Submit feedback', 'إرسال التقييم'),
              onPressed: stars == 0 || saving ? null : _save,
            ),
          ],
        ],
      ),
    );
  });
}
