import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/providers/loader_provider.dart';
import '../../../../shared/widgets/busy_button.dart';
import '../../../../shared/widgets/dock_nav_bar.dart';
import '../../../../shared/widgets/form_fields.dart';
import '../../../../shared/widgets/notice_card.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/select_field.dart';
import '../../../../shared/widgets/surface_card.dart';
import '../../../../shared/widgets/time_wheel_dialog.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../data/format.dart';
import '../../data/page_items.dart';
import '../../providers/employee_provider.dart';
import '../../providers/screen_cache_provider.dart';
import '../widgets/loading_views.dart';
import '../widgets/request_card.dart';

class NewRequestScreen extends ConsumerStatefulWidget {
  const NewRequestScreen({super.key});

  @override
  ConsumerState<NewRequestScreen> createState() => _NewRequestScreenState();
}

class _NewRequestScreenState extends ConsumerState<NewRequestScreen> {
  final _note = TextEditingController();
  final _cid = TextEditingController();
  final _crm = TextEditingController();
  final _doctor = TextEditingController();
  List<Map<String, dynamic>> _reasons = [];
  String? _error;
  String? _blocked;
  bool _preparing = true;
  bool _reasonsLoading = false;
  bool _marksLoading = false;
  int _marksTicket = 0;
  int? _employeeId;
  String _kind = 'adjustment';
  String _span = 'day';
  String? _reasonId;
  DateTime _start = DateTime.now();
  DateTime _end = DateTime.now();
  TimeOfDay _from = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _until = const TimeOfDay(hour: 12, minute: 0);
  List<TimeOfDay> _marks = [];
  XFile? _photo;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_prepare);
  }

  @override
  void dispose() {
    _note.dispose();
    _cid.dispose();
    _crm.dispose();
    _doctor.dispose();
    super.dispose();
  }

  Future<void> _prepare() async {
    final loader = ref.read(loaderProvider.notifier);
    loader.state = true;
    setState(() => _error = null);
    try {
      final employee = await ref.read(employeeSnapshotProvider.future);
      if (!mounted) {
        return;
      }
      if (employee == null) {
        setState(
          () => _blocked = 'Seu acesso não está ligado a um funcionário.',
        );
        return;
      }
      if (employee['situation'] == 'dismissed') {
        setState(() => _blocked = 'Funcionário desligado.');
        return;
      }
      final employeeId = employee['id'];
      setState(() {
        _employeeId = employeeId is int
            ? employeeId
            : int.tryParse('$employeeId');
        _preparing = false;
      });
      await _loadKind();
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _preparing = false);
      }
      loader.state = false;
    }
  }

  /// Motivos e marcações do dia, ao mesmo tempo.
  Future<void> _loadKind() async {
    final kind = _kind;
    setState(() => _reasonsLoading = true);
    try {
      await Future.wait([
        _loadReasons().then((reasons) {
          if (mounted && kind == _kind) {
            setState(() => _reasons = reasons);
          }
        }),
        _loadMarksForDay(),
      ]);
    } finally {
      if (mounted && kind == _kind) {
        setState(() => _reasonsLoading = false);
      }
    }
  }

  Future<List<Map<String, dynamic>>> _loadReasons() async {
    const reasonKind = {
      'adjustment': 'adjustment',
      'allowance': 'allowance',
      'certificate': 'certificate',
    };
    final kind = reasonKind[_kind];
    if (kind == null) {
      return [];
    }
    const path = '/api/v1/reasons';
    final query = {'kind': kind, 'active': true, 'limit': 100};
    final cache = ref.read(screenCacheProvider);
    final known = cache.read(path, query: query);
    if (known != null) {
      return pageItems(known);
    }
    return pageItems(
      await cache.refresh(ref.read(apiClientProvider), path, query: query),
    );
  }

  Future<void> _loadMarksForDay() async {
    final employeeId = _employeeId;
    if (_kind != 'adjustment' || employeeId == null) {
      return;
    }
    final ticket = ++_marksTicket;
    setState(() => _marksLoading = true);
    try {
      final page = await ref
          .read(apiClientProvider)
          .get(
            '/api/v1/punches',
            query: {
              'employee_id': employeeId,
              'starts_on': dayStamp(_start),
              'ends_on': dayStamp(_start),
              'valid': true,
              'limit': 100,
            },
          );
      if (!mounted || ticket != _marksTicket || _kind != 'adjustment') {
        return;
      }
      final marks = <TimeOfDay>[];
      for (final item in pageItems(page)) {
        final when = DateTime.tryParse('${item['occurred_at']}');
        if (when == null) {
          continue;
        }
        final local = when.toLocal();
        marks.add(TimeOfDay(hour: local.hour, minute: local.minute));
      }
      marks.sort(_order);
      setState(() => _marks = marks);
    } on ApiException catch (error) {
      if (mounted && ticket == _marksTicket) {
        setState(() {
          _marks = [];
          _error = error.message;
        });
      }
    } finally {
      if (mounted && ticket == _marksTicket) {
        setState(() => _marksLoading = false);
      }
    }
  }

  Future<void> _changeKind(String kind) async {
    setState(() {
      _kind = kind;
      if (kind == 'vacation' && _span == 'hours') {
        _span = 'day';
      }
      _reasonId = null;
      _reasons = [];
      _error = null;
      if (kind != 'adjustment') {
        _marks = [];
      }
    });
    try {
      await _loadKind();
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    }
  }

  Future<void> _pickDay(bool start) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: start ? _start : _end,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) {
      return;
    }
    setState(() {
      if (start) {
        _start = picked;
        if (_end.isBefore(picked)) {
          _end = picked;
        }
      } else {
        _end = picked;
      }
    });
    if (start && _kind == 'adjustment') {
      await _loadMarksForDay();
    }
  }

  Future<void> _pickMark(int index) async {
    final picked = await pickTime(context, initial: _marks[index]);
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      _marks[index] = picked;
      _marks.sort(_order);
    });
  }

  Future<void> _addMark() async {
    final picked = await pickTime(
      context,
      initial: _marks.isEmpty
          ? const TimeOfDay(hour: 8, minute: 0)
          : _marks.last,
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      _marks.add(picked);
      _marks.sort(_order);
    });
  }

  Future<void> _pickHour(bool start) async {
    final picked = await pickTime(
      context,
      initial: start ? _from : _until,
      title: start ? 'Começa às' : 'Termina às',
    );
    if (picked == null) {
      return;
    }
    setState(() {
      if (start) {
        _from = picked;
      } else {
        _until = picked;
      }
    });
  }

  Future<void> _pickPhoto() async {
    final shot = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (shot != null) {
      setState(() => _photo = shot);
    }
  }

  Future<void> _submit() async {
    if (_reasons.isNotEmpty && _reasonId == null) {
      toastError('Selecione o motivo.');
      return;
    }
    final client = ref.read(apiClientProvider);
    final cache = ref.read(screenCacheProvider);
    final loader = ref.read(loaderProvider.notifier);
    loader.state = true;
    try {
      final body = <String, dynamic>{
        'kind': _kind,
        'reason_id': _reasonId == null ? null : int.parse(_reasonId!),
        'note': _note.text.trim().isEmpty ? null : _note.text.trim(),
      };
      if (_kind == 'adjustment') {
        final moments =
            _marks
                .map((mark) => stampAt(_start, mark.hour, mark.minute))
                .toList()
              ..sort();
        body['starts_on'] = dayStamp(_start);
        body['ends_on'] = dayStamp(_start);
        body['punches'] = moments;
      } else {
        final sameDay = _span != 'days';
        body['starts_on'] = dayStamp(_start);
        body['ends_on'] = dayStamp(sameDay ? _start : _end);
        if (_kind != 'vacation' && _span == 'hours') {
          body['starts_at'] = stampAt(_start, _from.hour, _from.minute);
          body['ends_at'] = stampAt(_start, _until.hour, _until.minute);
        }
      }
      if (_kind == 'certificate') {
        body['cid'] = _cid.text.trim();
        body['crm'] = _crm.text.trim();
        body['doctor_name'] = _doctor.text.trim();
        final photo = _photo;
        if (photo != null) {
          final bytes = await photo.readAsBytes();
          final type = photo.mimeType == 'image/png'
              ? 'image/png'
              : 'image/jpeg';
          final stored = await client.postFile(
            '/api/v1/certificate-photos',
            photo.name,
            bytes,
            type,
          );
          body['photo_key'] = stored['key'];
        }
      }
      await client.post('/api/v1/requests', body);
      // Vale mesmo se a pessoa já saiu da tela.
      cache.forget('/api/v1/requests');
      toastSuccess('Solicitação enviada.');
      if (!mounted) {
        return;
      }
      if (context.canPop()) {
        context.pop(true);
      } else {
        context.go('/requests');
      }
    } on ApiException catch (error) {
      toastError(error.message);
    } finally {
      loader.state = false;
    }
  }

  Map<String, String> get _reasonOptions => {
    for (final item in _reasons) '${item['id']}': '${item['name']}',
  };

  @override
  Widget build(BuildContext context) {
    final blocked = _blocked;
    final error = _error;
    return SafeArea(
      top: false,
      bottom: false,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          24,
          8,
          24,
          DockNavBar.contentBottomInset(context),
        ),
        children: [
          ScreenHeader(
            'Nova solicitação',
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/requests'),
          ),
          const SizedBox(height: 8),
          if (blocked != null)
            Center(
              child: NoticeCard(
                icon: LucideIcons.userRound,
                title: 'Não é possível solicitar',
                message: blocked,
              ),
            )
          else if (_preparing)
            const SurfaceCard(child: FormSkeleton())
          else if (error != null)
            Center(
              child: NoticeCard(
                icon: LucideIcons.circleAlert,
                title: 'Não foi possível carregar',
                message: error,
                action: BusyButton(
                  kind: BusyButtonKind.outlined,
                  onPressed: _prepare,
                  label: 'Tentar novamente',
                ),
              ),
            )
          else
            ..._form(),
        ],
      ),
    );
  }

  List<Widget> _form() {
    const gap = SizedBox(height: 16);
    final adjustment = _kind == 'adjustment';
    return [
      _block('Pedido', [
        SelectField(
          label: 'Tipo',
          value: _kind,
          options: requestKindLabel,
          iconOf: requestKindIcon,
          onChanged: _changeKind,
        ),
        if (_reasonsLoading && _reasons.isEmpty)
          const FormSkeleton(fields: 1)
        else if (_reasons.isNotEmpty)
          SelectField(
            label: 'Motivo',
            hint: 'Selecione o motivo',
            value: _reasonId ?? '',
            options: _reasonOptions,
            onChanged: (value) => setState(() => _reasonId = value),
          ),
      ]),
      gap,
      if (adjustment)
        _block('Dia e horários', [
          PickField(
            label: 'Dia',
            text: dayTitle(_start),
            icon: LucideIcons.calendar,
            onTap: () => _pickDay(true),
          ),
          if (_marksLoading) const FormSkeleton(fields: 1) else _marksField(),
        ])
      else
        _block('Período', _period()),
      gap,
      if (_kind == 'certificate') ...[
        _block('Atestado', [
          LabeledTextField(label: 'CID', controller: _cid, optional: true),
          LabeledTextField(label: 'CRM', controller: _crm),
          LabeledTextField(label: 'Nome do médico', controller: _doctor),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const FieldLabel('Foto', optional: true),
              BusyButton(
                kind: BusyButtonKind.outlined,
                onPressed: _pickPhoto,
                icon: _photo == null
                    ? LucideIcons.imagePlus
                    : LucideIcons.check,
                label: _photo == null ? 'Escolher foto' : 'Trocar foto',
              ),
            ],
          ),
        ]),
        gap,
      ],
      SurfaceCard(
        child: LabeledTextField(
          label: 'Observação',
          controller: _note,
          optional: true,
          hint: 'Escreva algo que ajude na análise',
          maxLines: 3,
        ),
      ),
      const SizedBox(height: 20),
      BusyButton(
        onPressed: _submit,
        icon: LucideIcons.send,
        label: 'Enviar solicitação',
      ),
    ];
  }

  /// Cartão com título e os campos separados por igual.
  Widget _block(String title, List<Widget> fields) => SurfaceCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(title),
        for (final field in fields) ...[const SizedBox(height: 16), field],
      ],
    ),
  );

  List<Widget> _period() => [
    SelectField(
      label: 'Período',
      value: _span,
      options: {
        'day': 'Dia inteiro',
        if (_kind != 'vacation') 'hours': 'Algumas horas',
        'days': 'Vários dias',
      },
      onChanged: (value) => setState(() => _span = value),
    ),
    if (_span == 'days')
      _pair(
        PickField(
          label: 'De',
          text: showDay(dayStamp(_start)),
          icon: LucideIcons.calendar,
          onTap: () => _pickDay(true),
        ),
        PickField(
          label: 'Até',
          text: showDay(dayStamp(_end)),
          icon: LucideIcons.calendar,
          onTap: () => _pickDay(false),
        ),
      )
    else
      PickField(
        label: 'Dia',
        text: dayTitle(_start),
        icon: LucideIcons.calendar,
        onTap: () => _pickDay(true),
      ),
    if (_span == 'hours')
      _pair(
        PickField(
          label: 'Das',
          text: _clock(_from),
          icon: LucideIcons.clock3,
          onTap: () => _pickHour(true),
        ),
        PickField(
          label: 'Até as',
          text: _clock(_until),
          icon: LucideIcons.clock3,
          onTap: () => _pickHour(false),
        ),
      ),
  ];

  Widget _pair(Widget left, Widget right) => Row(
    children: [
      Expanded(child: left),
      const SizedBox(width: 12),
      Expanded(child: right),
    ],
  );

  Widget _marksField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FieldLabel('Horários que devem valer'),
        LayoutBuilder(
          builder: (context, box) {
            final width = (box.maxWidth - 10) / 2;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final (index, mark) in _marks.indexed)
                  SizedBox(
                    width: width,
                    child: _MarkTile(
                      text: _clock(mark),
                      onTap: () => _pickMark(index),
                      onRemove: () => setState(() => _marks.removeAt(index)),
                    ),
                  ),
                if (_marks.length < 20)
                  SizedBox(
                    width: _marks.isEmpty ? box.maxWidth : width,
                    child: _AddTile(
                      label: _marks.isEmpty ? 'Adicionar horário' : 'Adicionar',
                      onTap: _addMark,
                    ),
                  ),
              ],
            );
          },
        ),
        if (_marks.isEmpty) ...[
          const SizedBox(height: 8),
          const Text(
            'Nenhuma marcação neste dia.',
            style: TextStyle(fontSize: 13, color: BrandColors.quiet),
          ),
        ],
      ],
    );
  }
}

const _tileRadius = BorderRadius.all(Radius.circular(16));

/// Horário escolhido. Tocar muda, o X tira.
class _MarkTile extends StatelessWidget {
  const _MarkTile({
    required this.text,
    required this.onTap,
    required this.onRemove,
  });

  final String text;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: BrandColors.panel,
      shape: const RoundedRectangleBorder(
        borderRadius: _tileRadius,
        side: BorderSide(color: BrandColors.stroke),
      ),
      child: InkWell(
        borderRadius: _tileRadius,
        onTap: onTap,
        child: SizedBox(
          height: 50,
          child: Row(
            children: [
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  text,
                  semanticsLabel: 'Mudar $text',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: BrandColors.heading,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Tirar $text',
                onPressed: onRemove,
                icon: const Icon(LucideIcons.x, size: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: Material(
        color: BrandColors.tint,
        borderRadius: _tileRadius,
        child: InkWell(
          borderRadius: _tileRadius,
          onTap: onTap,
          child: SizedBox(
            height: 50,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(LucideIcons.plus, size: 18, color: BrandColors.cta),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: BrandColors.cta,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _clock(TimeOfDay time) =>
    '${'${time.hour}'.padLeft(2, '0')}:${'${time.minute}'.padLeft(2, '0')}';

int _order(TimeOfDay left, TimeOfDay right) =>
    left.hour * 60 + left.minute - (right.hour * 60 + right.minute);
