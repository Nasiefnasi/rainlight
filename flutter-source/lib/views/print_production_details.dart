part of 'records.dart';

bool _hasPreviewImage(Entry entry) {
  final filename = fieldText(entry, 'filename').toLowerCase();
  return fieldText(entry, 'contentType').startsWith('image/') ||
      const ['.png', '.jpg', '.jpeg'].any(filename.endsWith);
}

class _PrintProductionDetails extends StatefulWidget {
  const _PrintProductionDetails(this.id);
  final String id;

  @override
  State<_PrintProductionDetails> createState() =>
      _PrintProductionDetailsState();
}

class _PrintProductionDetailsState extends State<_PrintProductionDetails> {
  bool saving = false;

  @override
  Widget build(BuildContext context) => Obx(() {
    final member = app.me.value;
    final entry = app
        .of(Kind.printJob)
        .firstWhereOrNull((row) => row.id == widget.id);
    if (entry == null || member == null) {
      return _ProjectPage(
        title: tr2('Print production', 'إنتاج المطبوعات'),
        brand: tr2('Production', 'الإنتاج'),
        children: const [],
      );
    }
    final project = app
        .of(Kind.project)
        .firstWhereOrNull((row) => row.id == entry.projectId);
    final linkedId = fieldText(entry, 'sourceArtworkId');
    final artwork = app
        .of(Kind.artwork)
        .firstWhereOrNull(
          (row) => row.id == linkedId && row.projectId == entry.projectId,
        );
    final source = _hasPreviewImage(entry) ? entry : artwork;
    final image = source != null && _hasPreviewImage(source) ? source : null;
    final showSample =
        image == null && linkedId.isEmpty && app.demo && entry.id == 'signs';
    final attachments = [
      if (fieldText(entry, 'filename').isNotEmpty) entry,
      if (artwork != null && fieldText(artwork, 'filename').isNotEmpty) artwork,
    ];
    final width = double.tryParse(fieldText(entry, 'width'));
    final height = double.tryParse(fieldText(entry, 'height'));
    final scale = double.tryParse(fieldText(entry, 'scale'));
    final artworkSize =
        width != null &&
            height != null &&
            scale != null &&
            width.isFinite &&
            height.isFinite &&
            scale.isFinite &&
            scale > 0
        ? '${(width / scale).toStringAsFixed(1)} × ${(height / scale).toStringAsFixed(1)}'
        : '';
    final next = actionsFor(entry, member).firstOrNull;
    final theme = Theme.of(context);
    final notes = fieldText(entry, 'notes');
    final replies = app
        .of(Kind.message)
        .where((row) => row.fields['replyTo'] == entry.id);
    return _ProjectPage(
      title: titleOf(entry),
      brand: tr2('Print production', 'إنتاج المطبوعات'),
      subtitle:
          '${app.person(entry.owner)} · ${dateFmt(entry.created.toLocal())}',
      footer: next == null
          ? null
          : SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        setState(() => saving = true);
                        await attempt(() => app.advance(entry, next, ''));
                        if (mounted) setState(() => saving = false);
                      },
                child: Text(label(states[next]!)),
              ),
            ),
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _ProjectStatus(entry.status),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: AspectRatio(
            aspectRatio: 2,
            child: ColoredBox(
              color: theme.colorScheme.surfaceContainerHighest,
              child: image != null
                  ? _PrintArtworkImage(key: ValueKey(image.id), source: image)
                  : showSample
                  ? Image.asset(
                      'assets/brand/welcome-panels-mockup.jpg',
                      fit: BoxFit.cover,
                      semanticLabel: tr2(
                        'Welcome panels sample artwork',
                        'نموذج تصميم لوحات الترحيب',
                      ),
                      errorBuilder: (_, _, _) => const _NoPrintPreview(),
                    )
                  : const _NoPrintPreview(),
            ),
          ),
        ),
        if (showSample) ...[
          const SizedBox(height: 6),
          Text(
            tr2('Sample design preview', 'معاينة نموذج التصميم'),
            style: theme.textTheme.bodySmall,
          ),
        ],
        if (artwork != null) ...[
          const SizedBox(height: 10),
          _ProjectOverviewRow(
            Icons.layers_outlined,
            tr2('Source artwork', 'التصميم الأصلي'),
            titleOf(artwork),
            () => openRecord(artwork),
          ),
        ],
        if (project != null) ...[
          const SizedBox(height: 10),
          _ProjectOverviewRow(
            Icons.folder_outlined,
            tr2('Project', 'المشروع'),
            titleOf(project),
            () => openRecord(project),
          ),
        ],
        Heading(tr2('Print specifications', 'مواصفات الطباعة')),
        _ProjectFields([
          for (final field in modules[Kind.printJob]!.fields)
            if (field.key != 'notes')
              (
                label(field.label),
                displayValue(fieldText(entry, field.key), field.type),
              ),
          (tr2('Artwork size (cm)', 'حجم التصميم (سم)'), artworkSize),
        ]),
        if (notes.isNotEmpty) ...[
          Heading(tr2('Production notes', 'ملاحظات الإنتاج')),
          Text(notes),
        ],
        for (final attachment in attachments) ...[
          const SizedBox(height: 10),
          _ProjectOverviewRow(
            Icons.attach_file,
            tr2('Open attachment', 'فتح المرفق'),
            fieldText(attachment, 'filename'),
            () => attempt(() => previewRecordAttachment(context, attachment)),
          ),
        ],
        if (entry.assignees.isNotEmpty) ...[
          Heading(tr2('Team', 'الفريق')),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final id in entry.assignees)
                Chip(
                  avatar: const Icon(Icons.person_outline, size: 18),
                  label: Text(app.person(id)),
                ),
            ],
          ),
        ],
        if (project != null && member.role.sees(Kind.message)) ...[
          Heading(tr2('Discussion', 'النقاش')),
          for (final reply in replies) RecordTile(reply),
          if (member.role.creates(Kind.message))
            _ProjectOverviewRow(
              Icons.chat_outlined,
              tr2('Add a message', 'إضافة رسالة'),
              '',
              () => Get.to(
                () => EntryForm(
                  Kind.message,
                  project: project.id,
                  replyTo: entry.id,
                ),
              ),
            ),
        ],
        if (entry.fields['history'] case final List history
            when history.isNotEmpty) ...[
          Heading(tr2('Activity history', 'سجل النشاط')),
          _ProjectFields([
            for (final item in history.reversed)
              if (item is Map)
                (
                  states[item['state']] == null
                      ? '${item['state']}'
                      : label(states[item['state']]!),
                  [
                    app.person('${item['by']}'),
                    if (DateTime.tryParse('${item['at']}') case final date?)
                      dateFmt(date.toLocal()),
                    if (item['reason'] case final String reason
                        when reason.isNotEmpty)
                      reason,
                  ].join(' · '),
                ),
          ]),
        ],
      ],
    );
  });
}

class _PrintArtworkImage extends StatefulWidget {
  const _PrintArtworkImage({super.key, required this.source});
  final Entry source;

  @override
  State<_PrintArtworkImage> createState() => _PrintArtworkImageState();
}

class _PrintArtworkImageState extends State<_PrintArtworkImage> {
  late final Future<Uint8List?> bytes = app.download(widget.source);

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: bytes,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      final data = snapshot.data;
      if (data == null) return const _NoPrintPreview();
      return InkWell(
        onTap: () => showDialog<void>(
          context: context,
          builder: (context) =>
              Dialog(child: InteractiveViewer(child: Image.memory(data))),
        ),
        child: Image.memory(
          data,
          fit: BoxFit.contain,
          semanticLabel: tr2('Artwork preview', 'معاينة التصميم'),
          errorBuilder: (_, _, _) => const _NoPrintPreview(),
        ),
      );
    },
  );
}

class _NoPrintPreview extends StatelessWidget {
  const _NoPrintPreview();

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.image_outlined, size: 30),
        const SizedBox(height: 5),
        Text(tr2('No artwork preview available', 'لا تتوفر معاينة للتصميم')),
      ],
    ),
  );
}
