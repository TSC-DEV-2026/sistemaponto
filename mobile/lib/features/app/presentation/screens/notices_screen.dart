import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import '../../../../shared/widgets/surface_card.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../data/format.dart';
import '../../data/page_items.dart';
import '../../providers/screen_cache_provider.dart';
import '../../providers/screen_trail_provider.dart';
import '../widgets/loading_views.dart';

class NoticesScreen extends ConsumerStatefulWidget {
  const NoticesScreen({super.key});

  @override
  ConsumerState<NoticesScreen> createState() => _NoticesScreenState();
}

class _NoticesScreenState extends ConsumerState<NoticesScreen> {
  List<Map<String, dynamic>> _items = [];
  String? _error;
  bool _loading = true;
  int _page = 1;
  int _total = 0;
  int _ticket = 0;

  /// Muda a cada marcação: uma consulta mais antiga não desfaz o que mudou.
  int _version = 0;
  static const _limit = 20;
  static const _noticesPath = '/api/v1/notices';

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
    final query = {'page': _page, 'limit': _limit};
    final version = _version;
    void show(Map<String, dynamic> page) {
      setState(() {
        _items = pageItems(page);
        _total = page['total'] is int ? page['total'] as int : 0;
        _loading = false;
      });
    }

    final known = cache.read(_noticesPath, query: query);
    setState(() {
      _error = null;
      _loading = known == null && _items.isEmpty;
    });
    if (known != null) {
      show(known);
    }
    loader.state = true;
    try {
      final page = await cache.refresh(client, _noticesPath, query: query);
      if (mounted && ticket == _ticket && version == _version) {
        show(page);
      }
    } on ApiException catch (error) {
      if (mounted && ticket == _ticket) {
        if (_items.isEmpty) {
          setState(() => _error = error.message);
        } else {
          toastError(error.message);
        }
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

  void _setRead(int id, String? when) => setState(() {
    _version++;
    _items = [
      for (final item in _items)
        item['id'] == id ? {...item, 'read_at': when} : item,
    ];
  });

  /// Marca e avisa na hora, e grava por trás. Se não gravar, volta.
  Future<void> _mark(int id) async {
    final client = ref.read(apiClientProvider);
    final cache = ref.read(screenCacheProvider);
    _setRead(id, DateTime.now().toUtc().toIso8601String());
    cache.store(
      _noticesPath,
      {'items': _items, 'total': _total},
      query: {'page': _page, 'limit': _limit},
    );
    toastSuccess('Aviso marcado como lido.');
    String? failure;
    try {
      await client.put('$_noticesPath/$id', {'read': true});
    } on ApiException catch (error) {
      failure = error.message;
    } catch (_) {
      failure = 'Não foi possível marcar o aviso como lido.';
    }
    if (failure != null) {
      cache.forget(_noticesPath);
      if (mounted) {
        _setRead(id, null);
      }
      toastError(failure);
    }
  }

  void _goTo(int page) {
    setState(() => _page = page);
    _load();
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
          ScreenHeader('Avisos', onBack: () => goBack(context, ref)),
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
          else ...[
            if (_loading && _items.isEmpty)
              const RowsSkeleton()
            else if (_items.isEmpty)
              const Center(
                child: NoticeCard(
                  icon: LucideIcons.bell,
                  title: 'Nenhum aviso',
                  message: 'Os avisos recebidos aparecem aqui.',
                ),
              )
            else
              for (final item in _items)
                Padding(
                  key: ValueKey(item['id']),
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _NoticeTile(
                    notice: item,
                    onRead: () => _mark(item['id'] as int),
                  ),
                ),
            if (_total > _limit)
              Pager(page: _page, total: _total, limit: _limit, onPage: _goTo),
          ],
        ],
      ),
    );
  }
}

class _NoticeTile extends StatelessWidget {
  const _NoticeTile({required this.notice, required this.onRead});

  final Map<String, dynamic> notice;
  final Future<void> Function() onRead;

  @override
  Widget build(BuildContext context) {
    final read = notice['read_at'] != null;
    return SurfaceCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile(read ? LucideIcons.bell : LucideIcons.bellRing),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${notice['body'] ?? ''}',
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.35,
                    fontWeight: read ? FontWeight.w400 : FontWeight.w600,
                    color: BrandColors.heading,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${showWhen('${notice['created_at']}')}${read ? ' · Lido' : ''}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: BrandColors.quiet,
                  ),
                ),
                if (!read)
                  Align(
                    alignment: Alignment.centerRight,
                    child: BusyButton(
                      kind: BusyButtonKind.text,
                      onPressed: onRead,
                      label: 'Marcar como lido',
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
