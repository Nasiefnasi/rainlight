part of 'records.dart';

class _PrintingJobs extends StatefulWidget {
  const _PrintingJobs({this.projectId});

  final String? projectId;

  @override
  State<_PrintingJobs> createState() => _PrintingJobsState();
}

class _PrintingJobsState extends State<_PrintingJobs> {
  String status = 'queued';

  @override
  Widget build(BuildContext context) => Obx(() {
    final member = app.me.value;
    final admin = member?.role == Role.admin;
    final projects = {
      for (final entry in app.of(Kind.project)) entry.id: entry,
    };
    final jobs =
        app
            .of(Kind.printJob)
            .where(
              (entry) =>
                  entry.status == status &&
                  (widget.projectId == null ||
                      entry.projectId == widget.projectId),
            )
            .toList()
          ..sort((a, b) => b.updated.compareTo(a.updated));
    final awaiting = app
        .of(Kind.artwork)
        .where(
          (entry) =>
              (widget.projectId == null ||
                  entry.projectId == widget.projectId) &&
              const {
                'internalReview',
                'clientReview',
                'revisionRequested',
              }.contains(entry.status),
        );
    final tabs = [
      ('queued', tr2('Queue', 'قائمة الانتظار')),
      ('active', tr2('In production', 'قيد الإنتاج')),
      ('delivered', tr2('Delivered', 'تم التسليم')),
    ];
    return _ProjectPage(
      title: tr2('Printing jobs', 'مهام الطباعة'),
      brand: tr2('Production', 'الإنتاج'),
      subtitle: tr2(
        'Production and dispatch by approved artwork version.',
        'الإنتاج والشحن حسب نسخة التصميم المعتمدة.',
      ),
      action: member?.role.creates(Kind.printJob) == true
          ? IconButton(
              tooltip: tr2('Create new', 'إنشاء جديد'),
              icon: const Icon(Icons.add),
              onPressed: () => Get.to(
                () => EntryForm(Kind.printJob, project: widget.projectId),
              ),
            )
          : null,
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final (value, name) in tabs)
              ChoiceChip(
                label: Text(name),
                selected: value == status,
                showCheckmark: false,
                shape: admin ? const StadiumBorder() : null,
                side: admin ? BorderSide.none : null,
                backgroundColor: admin ? const Color(0xfff2f5f9) : null,
                selectedColor: navy,
                labelStyle: TextStyle(
                  color: value == status ? Colors.white : null,
                ),
                onSelected: (_) => setState(() => status = value),
              ),
          ],
        ),
        Heading(
          status == 'queued'
              ? tr2('Ready for production', 'جاهز للإنتاج')
              : tabs.firstWhere((tab) => tab.$1 == status).$2,
        ),
        if (jobs.isEmpty)
          Text(
            tr2(
              'No printing jobs in this stage.',
              'لا توجد مهام طباعة في هذه المرحلة.',
            ),
          ),
        for (final job in jobs)
          if (admin)
            _PrintingQueueCard(
              entry: job,
              subtitle: [
                fieldText(job, 'code'),
                if (projects[job.projectId] case final project?)
                  titleOf(project),
              ].where((part) => part.isNotEmpty).join(' · '),
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Panel(
                tap: () => openRecord(job),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titleOf(job),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          if (projects[job.projectId] case final project?)
                            Text(
                              titleOf(project),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _ProjectStatus(job.status),
                  ],
                ),
              ),
            ),
        if (status == 'queued' && awaiting.isNotEmpty) ...[
          Heading(tr2('Awaiting artwork', 'بانتظار التصميم')),
          for (final artwork in awaiting)
            if (admin)
              _PrintingQueueCard(
                entry: artwork,
                subtitle: tr2(
                  'Internal and client review required',
                  'يلزم الاعتماد الداخلي واعتماد العميل',
                ),
              )
            else
              _ProjectOverviewRow(
                Icons.palette_outlined,
                titleOf(artwork),
                label(states[artwork.status]!),
                () => openRecord(artwork),
              ),
        ],
      ],
    );
  });
}

class _PrintingQueueCard extends StatelessWidget {
  const _PrintingQueueCard({required this.entry, required this.subtitle});
  final Entry entry;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final awaiting = entry.kind == Kind.artwork;
    final verification = entry.fields['verificationRequired'] == true;
    final (caption, ink, fill) = switch ((
      awaiting,
      verification,
      entry.status,
    )) {
      (true, _, _) => (
        tr2('On hold', 'معلقة'),
        const Color(0xff934600),
        const Color(0xffffefdd),
      ),
      (_, true, 'queued') => (
        tr2('Verification', 'التحقق'),
        const Color(0xff934600),
        const Color(0xffffefdd),
      ),
      (_, false, 'queued') => (
        tr2('Ready for print', 'جاهز للطباعة'),
        const Color(0xff12634a),
        const Color(0xffe2f3ea),
      ),
      _ => (label(states[entry.status]!), navy, const Color(0xffe7edf7)),
    };
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: theme.brightness == Brightness.dark
                ? const LinearGradient(
                    colors: [Color(0xff263d51), Color(0xff1b2d40)],
                  )
                : rainlightCardGradient,
          ),
          child: InkWell(
            onTap: () => openRecord(entry),
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                awaiting ? 12 : 0,
                12,
                12,
                12,
              ),
              child: Row(
                children: [
                  if (awaiting)
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xffdce8ef),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.layers_outlined,
                        color: navy,
                        size: 20,
                      ),
                    )
                  else
                    Container(
                      width: 3,
                      height: 38,
                      decoration: BoxDecoration(
                        color: ink,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          titleOf(entry),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(subtitle, style: theme.textTheme.bodySmall),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 110),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: fill,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        caption,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: ink,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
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
        title: tr2('Print job details', 'تفاصيل مهمة الطباعة'),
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
    final isAdmin = member.role == Role.admin;
    final jobCode = fieldText(entry, 'code');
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
      title: tr2('Print job details', 'تفاصيل مهمة الطباعة'),
      brand: tr2('Production', 'الإنتاج'),
      subtitle: [
        if (isAdmin) jobCode.isEmpty ? titleOf(entry) : jobCode,
        if (project != null) titleOf(project),
      ].join(' / '),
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
        if (!isAdmin) Heading(titleOf(entry)),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _ProjectStatus(entry.status),
        ),
        if (artwork != null) ...[
          const SizedBox(height: 10),
          _ProjectOverviewRow(
            Icons.layers_outlined,
            artwork.status == 'approved'
                ? tr2('Approved source', 'التصميم المعتمد')
                : tr2('Source artwork', 'التصميم الأصلي'),
            titleOf(artwork),
            () => openRecord(artwork),
          ),
        ],
        if (image != null || showSample) ...[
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
        ],
        if (showSample) ...[
          const SizedBox(height: 6),
          Text(
            tr2('Sample design preview', 'معاينة نموذج التصميم'),
            style: theme.textTheme.bodySmall,
          ),
        ],
        Heading(tr2('Dimensions', 'الأبعاد')),
        if (isAdmin) ...[
          Row(
            children: [
              Expanded(
                child: Text(tr2('Original dimensions', 'الأبعاد الأصلية')),
              ),
              IconButton(
                tooltip: tr2('Edit dimensions', 'تعديل الأبعاد'),
                icon: const Icon(Icons.edit_outlined, size: 20),
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  isDismissible: false,
                  enableDrag: false,
                  builder: (_) => _PrintDimensionEditor(entry: entry),
                ),
              ),
            ],
          ),
          Panel(
            child:
                width == null ||
                    height == null ||
                    !width.isFinite ||
                    !height.isFinite ||
                    width <= 0 ||
                    height <= 0
                ? Text(tr2('No dimensions recorded.', 'لم تُسجّل الأبعاد.'))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${numberFmt(width)} × ${numberFmt(height)} ${tr2('cm', 'سم')}',
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${numberFmt(width / 100)} × ${numberFmt(height / 100)} ${tr2('m', 'م')}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
          ),
        ] else if (width != null &&
            height != null &&
            width.isFinite &&
            height.isFinite) ...[
          Text(tr2('Original dimensions', 'الأبعاد الأصلية')),
          const SizedBox(height: 6),
          Panel(
            child: Text(
              tr2(
                '${numberFmt(width)} × ${numberFmt(height)} cm',
                '${numberFmt(width)} × ${numberFmt(height)} سم',
              ),
            ),
          ),
        ],
        if (!isAdmin && artworkSize.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(tr2('Working dimensions', 'أبعاد العمل')),
          const SizedBox(height: 6),
          Panel(child: Text(tr2('$artworkSize cm', '$artworkSize سم'))),
        ],
        const SizedBox(height: 12),
        _ProjectFields([
          if (scale != null && scale.isFinite && scale > 0)
            (tr2('Scale', 'المقياس'), '1:${numberFmt(scale)}'),
          for (final key in const [
            'bleed',
            'material',
            'quantity',
            'finishing',
            'machine',
            'due',
          ])
            if (modules[Kind.printJob]!.fields.firstWhereOrNull(
                  (field) => field.key == key,
                )
                case final field?)
              (
                label(field.label),
                displayValue(fieldText(entry, key), field.type),
              ),
        ]),
        if (project != null) ...[
          const SizedBox(height: 10),
          _ProjectOverviewRow(
            Icons.folder_outlined,
            tr2('Project', 'المشروع'),
            titleOf(project),
            () => openRecord(project),
          ),
        ],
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
        if (isAdmin) ...[
          Heading(tr2('Quality check', 'فحص الجودة')),
          _PrintQualityCheck(
            title: tr2('Verify colour proof', 'التحقق من عينة الألوان'),
            subtitle: [
              if (entry.assignees.isNotEmpty) app.person(entry.assignees.first),
              entry.fields['colourProofVerified'] == true
                  ? tr2('Verified', 'تم التحقق')
                  : tr2('Awaiting inspection', 'بانتظار الفحص'),
            ].join(' · '),
            checked: entry.fields['colourProofVerified'] == true,
            onChanged: saving
                ? null
                : (value) => _saveCheck(entry, 'colourProofVerified', value),
          ),
          const SizedBox(height: 8),
          _PrintQualityCheck(
            title: tr2('Confirm dispatch', 'تأكيد الإرسال'),
            subtitle: tr2(
              'Attach signed delivery receipt',
              'أرفق إيصال التسليم الموقّع',
            ),
            checked: entry.fields['dispatchConfirmed'] == true,
            onChanged: saving
                ? null
                : (value) => _saveCheck(entry, 'dispatchConfirmed', value),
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

  Future<void> _saveCheck(Entry entry, String field, bool value) async {
    if (saving) return;
    setState(() => saving = true);
    await attempt(() => app.updatePrintCheck(entry, field, value));
    if (mounted) setState(() => saving = false);
  }
}

class _PrintQualityCheck extends StatelessWidget {
  const _PrintQualityCheck({
    required this.title,
    required this.subtitle,
    required this.checked,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool checked;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: Theme.of(context).brightness == Brightness.dark
          ? const LinearGradient(colors: [Color(0xff263d51), Color(0xff1b2d40)])
          : rainlightCardGradient,
      borderRadius: BorderRadius.circular(18),
    ),
    child: CheckboxListTile(
      contentPadding: const EdgeInsetsDirectional.fromSTEB(9, 0, 14, 0),
      controlAffinity: ListTileControlAffinity.leading,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        title,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        subtitle,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: muted),
      ),
      value: checked,
      onChanged: onChanged == null
          ? null
          : (value) => onChanged!(value ?? false),
    ),
  );
}

class _PrintDimensionEditor extends StatefulWidget {
  const _PrintDimensionEditor({required this.entry});

  final Entry entry;

  @override
  State<_PrintDimensionEditor> createState() => _PrintDimensionEditorState();
}

class _PrintDimensionEditorState extends State<_PrintDimensionEditor> {
  final form = GlobalKey<FormState>();
  late final width = TextEditingController(
    text: fieldText(widget.entry, 'width'),
  );
  late final height = TextEditingController(
    text: fieldText(widget.entry, 'height'),
  );
  bool meters = false;
  bool saving = false;

  @override
  void dispose() {
    width.dispose();
    height.dispose();
    super.dispose();
  }

  double? _number(String? value) =>
      double.tryParse((value ?? '').trim().replaceAll(',', '.'));

  void _changeUnit(bool selectedMeters) {
    if (meters == selectedMeters) return;
    final factor = selectedMeters ? 0.01 : 100.0;
    for (final field in [width, height]) {
      final number = _number(field.text);
      if (number != null && number.isFinite && number > 0) {
        field.text = (number * factor).toString();
      }
    }
    setState(() => meters = selectedMeters);
  }

  Future<void> _save() async {
    if (saving || !form.currentState!.validate()) return;
    final factor = meters ? 100.0 : 1.0;
    setState(() => saving = true);
    await attempt(() async {
      await app.updatePrintDimensions(
        widget.entry,
        _number(width.text)! * factor,
        _number(height.text)! * factor,
      );
      if (mounted) Navigator.of(context).pop();
    });
    if (mounted) setState(() => saving = false);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr2('Edit original dimensions', 'تعديل الأبعاد الأصلية'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).closeButtonTooltip,
                    onPressed: saving
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                    value: false,
                    label: Text(tr2('Centimeters', 'سنتيمتر')),
                  ),
                  ButtonSegment(value: true, label: Text(tr2('Meters', 'متر'))),
                ],
                selected: {meters},
                onSelectionChanged: saving
                    ? null
                    : (units) => _changeUnit(units.single),
              ),
              for (final (caption, field) in [
                (tr2('Width', 'العرض'), width),
                (tr2('Height', 'الارتفاع'), height),
              ]) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: field,
                  enabled: !saving,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration:
                      rainlightFieldDecoration(
                        context,
                        caption,
                        Icons.straighten,
                      ).copyWith(
                        suffixText: meters ? tr2('m', 'م') : tr2('cm', 'سم'),
                      ),
                  validator: (value) {
                    final number = _number(value);
                    if (number == null ||
                        !number.isFinite ||
                        number <= 0 ||
                        number * (meters ? 100 : 1) > 1000000000) {
                      return tr2(
                        'Enter a valid positive dimension.',
                        'أدخل بُعدًا موجبًا صالحًا.',
                      );
                    }
                    return null;
                  },
                ),
              ],
              const SizedBox(height: 18),
              FilledButton(
                onPressed: saving ? null : _save,
                child: Text(tr2('Save dimensions', 'حفظ الأبعاد')),
              ),
            ],
          ),
        ),
      ),
    ),
  );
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
