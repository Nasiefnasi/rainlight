import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../controllers/app_controller.dart';
import '../../../views/records.dart';
import '../../../models/domain.dart';
import '../../meetings/views/meeting_queue_view.dart';
import '../../meetings/views/new_meeting_view.dart';
import '../../../views/style.dart';
import '../models/client_project.dart';
import '../views/client_components.dart';

class ClientMeetingsView extends StatelessWidget {
  const ClientMeetingsView({
    super.key,
    required this.project,
    required this.choose,
  });
  final ClientProject project;
  final VoidCallback choose;

  @override
  Widget build(BuildContext context) {
    final requests = project.of(Kind.meetingRequest);
    final upcoming = project.meetings
        .where((meeting) => meeting.status != 'completed')
        .toList();
    final previous = project.meetings.where(
      (meeting) => meeting.status == 'completed',
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 22),
      children: [
        Row(
          children: [
            Expanded(
              child: Heading(tr2('Project meetings', 'اجتماعات المشروع')),
            ),
            IconButton.filled(
              tooltip: tr2('New meeting', 'اجتماع جديد'),
              onPressed: () => Get.to(() => NewMeetingView(project.project)),
              icon: const Icon(Icons.add),
              style: IconButton.styleFrom(
                backgroundColor: navy,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
        ClientSelectedProject(title: titleOf(project.project), onTap: choose),
        Heading(tr2('Meeting requests', 'طلبات الاجتماعات')),
        if (requests.isEmpty)
          Text(tr2('No requests yet.', 'لا توجد طلبات بعد.')),
        for (final request in requests) MeetingRequestCard(request),
        Heading(tr2('Upcoming', 'القادمة')),
        if (upcoming.isEmpty)
          Text(tr2('No upcoming meetings.', 'لا توجد اجتماعات قادمة.')),
        for (final meeting in upcoming) RecordTile(meeting),
        if (previous.isNotEmpty) ...[
          Heading(tr2('Previous', 'السابقة')),
          for (final meeting in previous) RecordTile(meeting),
        ],
      ],
    );
  }
}
