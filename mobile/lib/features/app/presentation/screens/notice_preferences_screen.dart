import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/providers/loader_provider.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/busy_button.dart';
import '../../../../shared/widgets/dock_nav_bar.dart';
import '../../../../shared/widgets/notice_card.dart';
import '../../../../shared/widgets/select_field.dart';
import '../../../../shared/widgets/surface_card.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../data/format.dart';
import '../../data/page_items.dart';
import '../../providers/screen_cache_provider.dart';
import '../../providers/screen_trail_provider.dart';
import '../widgets/loading_views.dart';

/// Aviso ligado ou não, e por onde ele chega.
typedef _Choice = ({bool enabled, String channel});

const _icons = {
  'request_approved': LucideIcons.circleCheck,
  'request_rejected': LucideIcons.circleX,
  'request_cancelled': LucideIcons.ban,
  'incomplete_punch': LucideIcons.clockAlert,
};

/// Quais avisos a pessoa recebe e por onde. Abre a partir de Minha conta.
class NoticePreferencesScreen extends ConsumerStatefulWidget {
  const NoticePreferencesScreen({super.key});

  @override
  ConsumerState<NoticePreferencesScreen> createState() =>
      _NoticePreferencesScreenState();
}

class _NoticePreferencesScreenState
    extends ConsumerState<NoticePreferencesScreen> {
  List<Map<String, dynamic>> _rows = [];
  String? _error;
  bool _ready = false;

  /// Escolhas que ainda não terminaram de gravar.
  final _wanted = <String, _Choice>{};
  final _saving = <String>{};

  /// Muda a cada gravação: uma consulta mais antiga não desfaz a escolha.
  int _version = 0;
  static const _path = '/api/v1/notice-preferences';
  static const _query = {'page': 1, 'limit': 100};

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  Future<void> _load() async {
    final client = ref.read(apiClientProvider);
    final cache = ref.read(screenCacheProvider);
    final loader = ref.read(loaderProvider.notifier);
    final version = _version;
    void show(Map<String, dynamic> page) => setState(() {
      _rows = pageItems(page);
      _ready = true;
    });

    setState(() => _error = null);
    final known = cache.read(_path, query: _query);
    if (known != null) {
      show(known);
    }
    loader.state = true;
    try {
      final page = await cache.refresh(client, _path, query: _query);
      if (mounted && version == _version) {
        show(page);
      }
    } on ApiException catch (error) {
      if (mounted) {
        if (_ready) {
          toastError(error.message);
        } else {
          setState(() => _error = error.message);
        }
      }
    } finally {
      loader.state = false;
    }
  }

  Map<String, dynamic>? _preference(String kind) {
    for (final row in _rows) {
      if (row['kind'] == kind) return row;
    }
    return null;
  }

  /// O que está gravado no servidor. Sem registro, vale ligado nos dois canais.
  _Choice _saved(String kind) {
    final row = _preference(kind);
    final channel = row?['channel'];
    return (
      enabled: row?['enabled'] != false,
      channel: channel == 'system' || channel == 'email' ? '$channel' : 'both',
    );
  }

  /// O que a tela mostra: a escolha recém-feita vem antes da gravada.
  _Choice _shown(String kind) => _wanted[kind] ?? _saved(kind);

  /// Muda e avisa na hora, e grava por trás. Se não gravar, a escolha volta e
  /// o erro toma o lugar do aviso. Toques seguidos no mesmo aviso não se
  /// atropelam: vai um envio por vez, e a última escolha é a que fica.
  Future<void> _choose(String kind, _Choice choice) async {
    final before = _shown(kind);
    if (choice == before) {
      return;
    }
    setState(() => _wanted[kind] = choice);
    toastSuccess(
      choice.enabled == before.enabled
          ? 'Preferência salva.'
          : choice.enabled
          ? 'Aviso ligado.'
          : 'Aviso desligado.',
    );
    if (!_saving.add(kind)) {
      return;
    }
    final client = ref.read(apiClientProvider);
    final cache = ref.read(screenCacheProvider);
    String? failure;
    try {
      while (_wanted[kind] != _saved(kind)) {
        final next = _wanted[kind]!;
        final row = _preference(kind);
        final body = {'enabled': next.enabled, 'channel': next.channel};
        final answer = row == null
            ? await client.post(_path, {'kind': kind, ...body})
            : await client.put('$_path/${row['id']}', body);
        _version++;
        _rows = [
          for (final item in _rows)
            if (item['kind'] != kind) item,
          {...?row, ...answer, 'kind': kind, ...body},
        ];
        cache.store(_path, {
          'items': _rows,
          'total': _rows.length,
        }, query: _query);
      }
    } on ApiException catch (error) {
      failure = error.message;
    } catch (_) {
      failure = 'Não foi possível salvar a preferência.';
    }
    _saving.remove(kind);
    _wanted.remove(kind);
    if (mounted) {
      setState(() {});
    }
    if (failure != null) {
      toastError(failure);
    }
  }

  @override
  Widget build(BuildContext context) {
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
            'Avisos que recebo',
            onBack: () => goBack(context, ref),
          ),
          const SizedBox(height: 8),
          if (error != null)
            Center(
              child: NoticeCard(
                icon: LucideIcons.circleAlert,
                title: 'Não foi possível carregar',
                message: error,
                action: BusyButton(
                  kind: BusyButtonKind.outlined,
                  onPressed: _load,
                  label: 'Tentar novamente',
                ),
              ),
            )
          else if (!_ready)
            const RowsSkeleton()
          else
            for (final kind in employeeNoticeTitle.keys)
              Padding(
                key: ValueKey(kind),
                padding: const EdgeInsets.only(bottom: 12),
                child: _card(kind),
              ),
        ],
      ),
    );
  }

  Widget _card(String kind) {
    final (:enabled, :channel) = _shown(kind);
    return SurfaceCard(
      child: Column(
        children: [
          MergeSemantics(
            child: Row(
              children: [
                IconTile(_icons[kind] ?? LucideIcons.bell),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    employeeNoticeTitle[kind] ?? kind,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: BrandColors.heading,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Switch(
                  value: enabled,
                  onChanged: (value) =>
                      _choose(kind, (enabled: value, channel: channel)),
                ),
              ],
            ),
          ),
          if (enabled) ...[
            const SizedBox(height: 14),
            SelectField(
              label: 'Receber por',
              value: channel,
              options: const {
                'both': 'Sistema e e-mail',
                'system': 'Só pelo sistema',
                'email': 'Só por e-mail',
              },
              onChanged: (value) =>
                  _choose(kind, (enabled: true, channel: value)),
            ),
          ],
        ],
      ),
    );
  }
}
