import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/providers/loader_provider.dart';
import '../../../../shared/widgets/busy_button.dart';
import '../../../../shared/widgets/dock_nav_bar.dart';
import '../../../../shared/widgets/notice_card.dart';
import '../../../../shared/widgets/pager.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/select_field.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../data/format.dart';
import '../../data/page_items.dart';
import '../../data/screen_queries.dart';
import '../../providers/employee_provider.dart';
import '../../providers/screen_cache_provider.dart';
import '../widgets/loading_views.dart';
import '../widgets/request_card.dart';

class RequestsScreen extends ConsumerStatefulWidget {
  const RequestsScreen({super.key});

  @override
  ConsumerState<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends ConsumerState<RequestsScreen> {
  List<Map<String, dynamic>> _items = [];
  String? _error;
  bool _loading = true;
  int _page = 1;
  int _total = 0;
  String _kind = '';
  String _status = '';
  int _ticket = 0;
  static const _limit = requestsPageSize;
  static const _path = '/api/v1/requests';

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  Future<void> _load() async {
    final ticket = ++_ticket;
    final client = ref.read(apiClientProvider);
    final cache = ref.read(screenCacheProvider);
    final loader = ref.read(loaderProvider.notifier);
    final query = requestsQuery(page: _page, kind: _kind, status: _status);
    final known = cache.read(_path, query: query);
    setState(() {
      _error = null;
      _loading = known == null;
      _items = known == null ? [] : pageItems(known);
      _total = known == null ? 0 : _totalOf(known);
    });
    loader.state = true;
    try {
      final page = await cache.refresh(client, _path, query: query);
      if (!mounted || ticket != _ticket) {
        return;
      }
      setState(() {
        _items = pageItems(page);
        _total = _totalOf(page);
      });
    } on ApiException catch (error) {
      if (!mounted || ticket != _ticket) {
        return;
      }
      if (known == null) {
        setState(() => _error = error.message);
      } else {
        toastError(error.message);
      }
    } finally {
      if (ticket == _ticket) {
        if (mounted) {
          setState(() => _loading = false);
        }
        loader.state = false;
      }
    }
  }

  int _totalOf(Map<String, dynamic> page) =>
      page['total'] is int ? page['total'] as int : 0;

  /// Depois de gravar, a lista guardada não vale mais.
  Future<void> _reload() {
    ref.read(screenCacheProvider)
      ..forget(_path)
      ..forgetPunches();
    return _load();
  }

  Future<void> _cancel(int id) async {
    final client = ref.read(apiClientProvider);
    final loader = ref.read(loaderProvider.notifier);
    loader.state = true;
    try {
      await client.put('/api/v1/requests/$id', {
        'status': 'cancelled',
        'decision_note': null,
      });
      toastSuccess('Solicitação cancelada.');
      if (mounted) {
        await _reload();
      }
    } on ApiException catch (error) {
      toastError(error.message);
    } finally {
      loader.state = false;
    }
  }

  Future<void> _openNew() async {
    // Segundo toque enquanto a tela já está abrindo.
    if (ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    final created = await context.push<bool>('/requests/new');
    if (created == true && mounted) {
      await _reload();
    }
  }

  void _applyFilter({String? kind, String? status}) {
    setState(() {
      _kind = kind ?? _kind;
      _status = status ?? _status;
      _page = 1;
    });
    _load();
  }

  void _goTo(int page) {
    setState(() => _page = page);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _kind.isNotEmpty || _status.isNotEmpty;
    final employee = ref.watch(employeeSnapshotProvider).valueOrNull;
    final canRequest =
        employee != null && employee['situation'] != 'dismissed';
    return SafeArea(
      top: false,
      bottom: false,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          24,
          20,
          24,
          DockNavBar.contentBottomInset(context),
        ),
        children: [
          Text(
            'Solicitações',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: BrandColors.heading,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'A solicitação pendente não altera o ponto.',
            style: TextStyle(fontSize: 13, color: BrandColors.quiet),
          ),
          if (canRequest) ...[
            const SizedBox(height: 16),
            // Só abre outra tela, então não espera: quem sai pela barra de baixo
            // não devolve resposta.
            FilledButton.icon(
              onPressed: _openNew,
              icon: const Icon(LucideIcons.plus),
              label: const Text('Nova solicitação'),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: SelectField(
                  label: 'Tipo',
                  allLabel: 'Todos',
                  value: _kind,
                  options: requestKindLabel,
                  iconOf: requestKindIcon,
                  onChanged: (value) => _applyFilter(kind: value),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SelectField(
                  label: 'Situação',
                  allLabel: 'Todas',
                  value: _status,
                  options: requestStatusLabel,
                  iconOf: requestStatusIcon,
                  onChanged: (value) => _applyFilter(status: value),
                ),
              ),
            ],
          ),
          if (filtered)
            Row(
              children: [
                Expanded(
                  child: Text(
                    _loading
                        ? ''
                        : '$_total ${_total == 1 ? 'solicitação' : 'solicitações'}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: BrandColors.quiet,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => _applyFilter(kind: '', status: ''),
                  child: const Text('Limpar filtros'),
                ),
              ],
            )
          else
            const SizedBox(height: 20),
          if (_loading)
            const RequestsSkeleton()
          else if (_error != null)
            Center(
              child: NoticeCard(
                icon: LucideIcons.circleAlert,
                title: 'Não foi possível carregar',
                message: _error!,
                action: BusyButton(
                  kind: BusyButtonKind.outlined,
                  onPressed: _load,
                  label: 'Tentar novamente',
                ),
              ),
            )
          else if (_items.isEmpty)
            Center(
              child: NoticeCard(
                icon: LucideIcons.inbox,
                title: 'Nenhuma solicitação',
                message: filtered
                    ? 'Nada encontrado com esses filtros.'
                    : 'As solicitações enviadas aparecem aqui.',
              ),
            )
          else
            for (final item in _items)
              Padding(
                key: ValueKey(item['id']),
                padding: const EdgeInsets.only(bottom: 16),
                child: RequestCard(
                  request: item,
                  showEmployee: item['employee_id'] != employee?['id'],
                  onCancel: () => _cancel(item['id'] as int),
                ),
              ),
          if (_total > _limit)
            Pager(page: _page, total: _total, limit: _limit, onPage: _goTo),
        ],
      ),
    );
  }
}
