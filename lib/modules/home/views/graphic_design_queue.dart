import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../controllers/app_controller.dart';
import '../../../models/domain.dart';
import '../../../views/records.dart';
import '../../../views/style.dart';

enum _StudioStage { work, teamReview, clientReview, production }

class GraphicDesignQueue extends StatefulWidget {
  const GraphicDesignQueue({super.key, required this.member});

  final Member member;

  @override
  State<GraphicDesignQueue> createState() => _GraphicDesignQueueState();
}

class _GraphicDesignQueueState extends State<GraphicDesignQueue> {
  var _selected = _StudioStage.work;

  int _priority(Entry entry) =>
      switch (entry.fields['priority']?.toString().trim().toLowerCase()) {
        'urgent' || 'critical' || 'عاجلة' => 0,
        'high' || 'عالية' => 1,
        'medium' || 'normal' || 'متوسطة' => 2,
        _ => 3,
      };

  DateTime? _deadline(Entry entry) {
    final due = fieldText(entry, 'due');
    final time = fieldText(entry, 'time');
    return DateTime.tryParse('${due}T$time') ?? DateTime.tryParse(due);
  }

  _StudioStage? _stage(Entry entry) {
    if (entry.kind == Kind.task &&
        entry.status != 'completed' &&
        (entry.owner == widget.member.uid ||
            entry.assignees.contains(widget.member.uid))) {
      return _StudioStage.work;
    }
    if (entry.kind != Kind.artwork) return null;
    return switch (entry.status) {
      'internalReview' => _StudioStage.teamReview,
      'clientReview' => _StudioStage.clientReview,
      'approved' => _StudioStage.production,
      _ => _StudioStage.work,
    };
  }

  String _label(_StudioStage stage) => switch (stage) {
    _StudioStage.work => tr2('Design work', 'أعمال التصميم'),
    _StudioStage.teamReview => tr2('Team review', 'مراجعة الفريق'),
    _StudioStage.clientReview => tr2('Client approval', 'اعتماد العميل'),
    _StudioStage.production => tr2('Production files', 'ملفات الإنتاج'),
  };

  @override
  Widget build(BuildContext context) => Obx(() => _buildQueue(context));

  Widget _buildQueue(BuildContext context) {
    final queues = {for (final stage in _StudioStage.values) stage: <Entry>[]};
    final uploaded = <Object?>{};
    for (final entry in app.records) {
      if (_stage(entry) case final stage?) queues[stage]!.add(entry);
      if (entry.kind == Kind.file) {
        uploaded.add(entry.fields['sourceArtworkId']);
      }
    }
    final work = queues[_selected]!
      ..sort((a, b) {
        if (_selected == _StudioStage.production) {
          final aUploaded = uploaded.contains(a.id);
          final bUploaded = uploaded.contains(b.id);
          if (aUploaded != bUploaded) return aUploaded ? 1 : -1;
        }
        final priority = _priority(a).compareTo(_priority(b));
        if (priority != 0) return priority;
        final aDue = _deadline(a), bDue = _deadline(b);
        if (aDue != null && bDue != null) {
          final dateOrder = aDue.compareTo(bDue);
          if (dateOrder != 0) return dateOrder;
        } else if (aDue != null || bDue != null) {
          return aDue != null ? -1 : 1;
        }
        return b.updated.compareTo(a.updated);
      });
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Heading(tr2('Graphic design studio', 'استوديو التصميم الجرافيكي')),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final stage in _StudioStage.values)
              ChoiceChip(
                selected: stage == _selected,
                onSelected: (_) => setState(() => _selected = stage),
                selectedColor: navy,
                backgroundColor: dark
                    ? const Color(0xff202d40)
                    : const Color(0xffe3edf3),
                showCheckmark: false,
                labelStyle: TextStyle(
                  color: stage == _selected || dark ? Colors.white : navy,
                ),
                label: Text(
                  '${_label(stage)} · ${numberFmt(queues[stage]!.length)}',
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (work.isEmpty)
          Panel(
            child: Text(
              tr2('No items at this stage.', 'لا توجد عناصر في هذه المرحلة.'),
            ),
          ),
        for (final entry in work.take(5))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Panel(
              padding: EdgeInsets.zero,
              tap: () => openRecord(entry),
              child: Ink(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: dark
                        ? const [Color(0xff202d40), Color(0xff233a55)]
                        : const [Color(0xfff8fbfc), Color(0xffd4e4ee)],
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(
                        entry.kind == Kind.task
                            ? Icons.assignment_outlined
                            : Icons.layers_outlined,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              titleOf(entry),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                StateBadge(entry.status),
                                if (_selected == _StudioStage.production)
                                  Text(
                                    uploaded.contains(entry.id)
                                        ? tr2('File uploaded', 'تم رفع الملف')
                                        : tr2('Ready for upload', 'جاهز للرفع'),
                                  ),
                                if (fieldText(entry, 'priority').isNotEmpty)
                                  Text(fieldText(entry, 'priority')),
                                if (_deadline(entry) case final deadline?)
                                  Text(
                                    '${dateFmt(deadline)}${fieldText(entry, 'time').isEmpty ? '' : ' · ${fieldText(entry, 'time')}'}',
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
              ),
            ),
          ),
        Wrap(
          spacing: 8,
          children: [
            TextButton(
              onPressed: () => openList(Kind.artwork),
              child: Text(tr2('Artwork library', 'مكتبة التصاميم')),
            ),
            TextButton(
              onPressed: () => openList(Kind.task),
              child: Text(tr2('Tasks', 'المهام')),
            ),
          ],
        ),
      ],
    );
  }
}
