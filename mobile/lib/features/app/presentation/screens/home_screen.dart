import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/providers/loader_provider.dart';
import '../../../../shared/widgets/busy_button.dart';
import '../../../../shared/widgets/dock_nav_bar.dart';
import '../../../../shared/widgets/notice_card.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../../shared/widgets/surface_card.dart';
import '../../../../shared/widgets/tag_pill.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../data/clock_flow.dart';
import '../../data/clock_method.dart';
import '../../data/format.dart';
import '../../data/page_items.dart';
import '../../data/punch_reminders.dart';
import '../../data/screen_queries.dart';
import '../../providers/employee_provider.dart';
import '../../providers/home_section_provider.dart';
import '../../providers/screen_cache_provider.dart';
import '../widgets/day_results.dart';
import '../widgets/loading_views.dart';
import '../widgets/punch_days.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const _recentLimit = 5;

  Map<String, dynamic>? _employee;
  Map<String, dynamic>? _journey;
  Map<String, dynamic>? _bank;
  List<Map<String, dynamic>> _punches = [];
  List<Map<String, dynamic>> _recent = [];
  List<Map<String, dynamic>> _days = [];
  HomeSection _section = HomeSection.inicio;
  String? _profileError;
  String? _panelError;
  bool _profileLoading = true;
  bool _panelReady = true;
  bool _recentReady = false;
  bool _missing = false;
  bool _journeyReady = false;
  bool _bankFailed = false;
  int _panelTicket = 0;
  int _recentTicket = 0;
  int? _facePreparedFor;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  Future<void> _load() async {
    final user = ref.read(authProvider).user;
    final personId = user?.personId;
    final tenantId = user?.activeTenant?.id;
    if (personId == null || tenantId == null) {
      if (!mounted) {
        return;
      }
      setState(() {
        _employee = null;
        _missing = false;
        _profileLoading = false;
        _profileError = user == null
            ? 'Sem conexão. A sessão continua neste aparelho.'
            : 'Seu acesso ainda não está ligado a um funcionário.';
      });
      return;
    }
    final store = ref.read(tokenStoreProvider);
    final cached = await store.readEmployee(tenantId);
    if (!mounted) {
      return;
    }
    if (cached != null) {
      setState(() {
        _employee = cached;
        _missing = false;
        _profileError = null;
      });
      _afterEmployee();
    } else {
      // Já consultado nesta sessão: mostra o aviso e confere de novo por trás.
      final known = ref.read(employeeSnapshotProvider);
      if (known.hasValue && known.value == null && !known.isReloading) {
        setState(() => _missing = true);
      }
    }
    final client = ref.read(apiClientProvider);
    ref.read(loaderProvider.notifier).state = true;
    try {
      final people = await ref
          .read(screenCacheProvider)
          .refresh(client, '/api/v1/employees', query: ownEmployeeQuery(personId));
      final rows = pageItems(people);
      if (!mounted) {
        return;
      }
      if (rows.isEmpty) {
        await store.forgetEmployee();
        if (!mounted) {
          return;
        }
        if (ref.read(employeeSnapshotProvider).valueOrNull != null) {
          ref.invalidate(employeeSnapshotProvider);
        }
        setState(() {
          _employee = null;
          _missing = true;
          _profileError = null;
        });
        return;
      }
      final employee = rows.first;
      await store.saveEmployee(tenantId, employee);
      ref.invalidate(employeeSnapshotProvider);
      if (!mounted) {
        return;
      }
      setState(() {
        _employee = employee;
        _missing = false;
        _profileError = null;
      });
      // A ficha salva já disparou o resto. Só repete se algo mudou.
      if (cached == null ||
          _employeeId(cached) != _employeeId(employee) ||
          cached['hour_bank'] != (employee['hour_bank'] == true) ||
          cached['clock_method'] !=
              '${employee['clock_method'] ?? 'simple'}') {
        _afterEmployee();
      }
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      if (_employee == null) {
        setState(() => _profileError = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _profileLoading = false);
      }
      ref.read(loaderProvider.notifier).state = false;
    }
  }

  void _afterEmployee() {
    final employee = _employee;
    if (employee == null) {
      return;
    }
    final id = _employeeId(employee);
    unawaited(
      Future.wait([_loadJourney(), _loadRecent(), _loadBank()]).then((_) {
        if (mounted) {
          unawaited(_warm(id));
        }
      }),
    );
    if (_section != HomeSection.inicio) {
      unawaited(_loadPanel());
    }
    if ('${employee['clock_method'] ?? 'simple'}' != 'face' ||
        _facePreparedFor == id) {
      return;
    }
    _facePreparedFor = id;
    unawaited(_prepareFace());
  }

  Future<void> _loadBank() async {
    final employee = _employee;
    if (employee == null || employee['hour_bank'] != true) {
      return;
    }
    const path = '/api/v1/hour-bank';
    final query = {'employee_id': _employeeId(employee)};
    final cache = ref.read(screenCacheProvider);
    final known = cache.read(path, query: query);
    if (known != null) {
      setState(() => _bank = known);
    }
    try {
      final bank = await cache.refresh(
        ref.read(apiClientProvider),
        path,
        query: query,
      );
      if (mounted) {
        setState(() {
          _bank = bank;
          _bankFailed = false;
        });
      }
    } on ApiException {
      if (mounted) {
        setState(() => _bankFailed = _bank == null);
      }
    }
  }

  Future<void> _loadRecent() async {
    final employee = _employee;
    if (employee == null) {
      return;
    }
    final ticket = ++_recentTicket;
    const path = '/api/v1/punches';
    final query = {
      'employee_id': _employeeId(employee),
      'limit': _recentLimit,
    };
    final cache = ref.read(screenCacheProvider);
    final known = cache.read(path, query: query);
    if (known != null) {
      setState(() {
        _recent = pageItems(known);
        _recentReady = true;
      });
    }
    try {
      final page = await cache.refresh(
        ref.read(apiClientProvider),
        path,
        query: query,
      );
      if (!mounted || ticket != _recentTicket) {
        return;
      }
      setState(() {
        _recent = pageItems(page);
        _recentReady = true;
      });
    } on ApiException {
      if (mounted && ticket == _recentTicket) {
        setState(() => _recentReady = true);
      }
    }
  }

  Future<void> _loadJourney() async {
    final employee = _employee;
    if (employee == null) {
      return;
    }
    const path = '/api/v1/employee-vigencies';
    final query = {
      'employee_id': _employeeId(employee),
      'kind': 'journey',
      'limit': 20,
    };
    final client = ref.read(apiClientProvider);
    final cache = ref.read(screenCacheProvider);
    final known = cache.read(path, query: query);
    if (known != null) {
      final reference = _currentJourney(
        pageItems(known),
        DateTime.now(),
      )?.row['reference_id'];
      final journey = reference == null
          ? null
          : cache.read('/api/v1/journeys/$reference');
      if (reference == null || journey != null) {
        setState(() {
          _journey = journey;
          _journeyReady = true;
        });
      }
    }
    try {
      final page = await cache.refresh(client, path, query: query);
      if (!mounted) {
        return;
      }
      final current = _currentJourney(pageItems(page), DateTime.now());
      final reference = current?.row['reference_id'];
      if (current == null || reference == null) {
        setState(() {
          _journey = null;
          _journeyReady = true;
        });
        unawaited(PunchReminders.instance.clear());
        return;
      }
      final journey = await cache.refresh(
        client,
        '/api/v1/journeys/$reference',
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _journey = journey;
        _journeyReady = true;
      });
      final cycle = current.row['cycle_day'];
      unawaited(
        PunchReminders.instance.sync(
          journey: journey,
          anchor: current.from,
          cycleDay: cycle is num ? cycle.toInt() : current.from.weekday,
        ),
      );
    } on ApiException {
      if (mounted) {
        setState(() => _journeyReady = true);
      }
    }
  }

  ({Map<String, dynamic> row, DateTime from})? _currentJourney(
    List<Map<String, dynamic>> vigencies,
    DateTime today,
  ) {
    ({Map<String, dynamic> row, DateTime from})? current;
    final day = DateTime(today.year, today.month, today.day);
    for (final row in vigencies) {
      final from = DateTime.tryParse('${row['valid_from']}');
      final until = row['valid_to'] == null
          ? null
          : DateTime.tryParse('${row['valid_to']}');
      final open =
          from != null &&
          !from.isAfter(day) &&
          (until == null || !until.isBefore(day));
      if (open && (current == null || from.isAfter(current.from))) {
        current = (row: row, from: from);
      }
    }
    return current;
  }

  /// Adianta as outras abas depois que o Início terminou.
  Future<void> _warm(int employeeId) async {
    final cache = ref.read(screenCacheProvider);
    if (cache.warmed) {
      return;
    }
    cache.warmed = true;
    final client = ref.read(apiClientProvider);
    final pages = [
      ('/api/v1/calculations', calculationsQuery(employeeId, DateTime.now())),
      ('/api/v1/punches', punchesQuery(employeeId)),
      ('/api/v1/requests', requestsQuery()),
    ];
    try {
      for (final (path, query) in pages) {
        if (!mounted) {
          cache.warmed = false;
          return;
        }
        if (cache.read(path, query: query) == null) {
          await cache.refresh(client, path, query: query);
        }
      }
    } on ApiException {
      // A própria tela busca e mostra o erro quando for aberta.
      cache.warmed = false;
    }
  }

  Future<void> _prepareFace() async {
    final client = ref.read(apiClientProvider);
    final flow = ClockFlow(client);
    try {
      final sent = await flow.syncPending();
      if (sent > 0 && mounted) {
        toastSuccess('Marcações offline enviadas.');
        unawaited(_loadRecent());
      }
    } on ApiException {
      return;
    }
    try {
      await flow.refreshFaces();
    } on ApiException {
      return;
    }
  }

  Future<void> _loadPanel() async {
    final employee = _employee;
    final section = _section;
    if (employee == null || section == HomeSection.inicio) {
      return;
    }
    final ticket = ++_panelTicket;
    final id = _employeeId(employee);
    final calculations = section == HomeSection.apuracao;
    final path = calculations ? '/api/v1/calculations' : '/api/v1/punches';
    final query = calculations
        ? calculationsQuery(id, DateTime.now())
        : punchesQuery(id);
    void show(Map<String, dynamic> page) {
      setState(() {
        if (calculations) {
          _days = pageItems(page);
        } else {
          _punches = pageItems(page);
        }
        _panelReady = true;
        _panelError = null;
      });
    }

    final cache = ref.read(screenCacheProvider);
    final known = cache.read(path, query: query);
    if (known != null) {
      show(known);
    } else {
      setState(() => _panelError = null);
    }
    if (calculations) {
      unawaited(_loadBank());
    }
    final loader = ref.read(loaderProvider.notifier);
    loader.state = true;
    try {
      final page = await cache.refresh(
        ref.read(apiClientProvider),
        path,
        query: query,
      );
      if (mounted && ticket == _panelTicket) {
        show(page);
      }
    } on ApiException catch (error) {
      if (mounted && ticket == _panelTicket) {
        if (_panelReady) {
          toastError(error.message);
        } else {
          setState(() => _panelError = error.message);
        }
      }
    } finally {
      if (ticket == _panelTicket) {
        loader.state = false;
      }
    }
  }

  void _applySection(HomeSection section) {
    if (section == _section && (section == HomeSection.inicio || _panelReady || _panelError != null)) {
      if (section != HomeSection.inicio || _recentReady) {
        return;
      }
    }
    setState(() {
      _section = section;
      _panelError = null;
      _panelReady = section == HomeSection.inicio;
    });
    if (section == HomeSection.inicio) {
      unawaited(_loadJourney());
      unawaited(_loadRecent());
      unawaited(_loadBank());
      return;
    }
    unawaited(_loadPanel());
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authProvider, (previous, next) {
      if (previous == null) {
        return;
      }
      final samePerson = previous.user?.personId == next.user?.personId;
      final sameTenant =
          previous.user?.activeTenant?.id == next.user?.activeTenant?.id;
      if (!samePerson || !sameTenant) {
        _facePreparedFor = null;
        _load();
      }
    });
    ref.listen(homeSectionProvider, (previous, next) {
      _applySection(next);
    });
    final selected = ref.watch(homeSectionProvider);
    if (selected != _section) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _applySection(selected);
        }
      });
    }
    final employee = _employee;
    final noEmployee = _missing ||
        (employee == null &&
            !_profileLoading &&
            _profileError ==
                'Seu acesso ainda não está ligado a um funcionário.');
    // Sem título até saber se há ficha: ele sumiria quando o aviso entrasse.
    final loadingProfile = employee == null && _profileLoading;
    return SafeArea(
      top: false,
      bottom: false,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 240),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: noEmployee
            ? Padding(
                key: const ValueKey('no-employee'),
                padding: EdgeInsets.fromLTRB(
                  24,
                  20,
                  24,
                  DockNavBar.contentBottomInset(context),
                ),
                child: const Center(
                  child: NoticeCard(
                    icon: LucideIcons.userRound,
                    title: 'Sem ficha de funcionário',
                    message:
                        'Seu acesso ainda não está ligado a um funcionário.',
                  ),
                ),
              )
            : loadingProfile
            ? Padding(
                key: const ValueKey('loading-profile'),
                padding: EdgeInsets.fromLTRB(
                  24,
                  20,
                  24,
                  DockNavBar.contentBottomInset(context),
                ),
                child: const SingleChildScrollView(child: HomeSkeleton()),
              )
            : ListView(
                key: ValueKey(selected),
                padding: EdgeInsets.fromLTRB(
                  24,
                  20,
                  24,
                  DockNavBar.contentBottomInset(context),
                ),
                children: [
                  Text(
                    _sectionTitle(selected),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: BrandColors.heading,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (employee == null)
                    Center(
                      child: NoticeCard(
                        icon: LucideIcons.circleAlert,
                        title: 'Não foi possível carregar',
                        message:
                            _profileError ??
                            'Sem conexão. A sessão continua neste aparelho.',
                        action: BusyButton(
                          kind: BusyButtonKind.outlined,
                          onPressed: _load,
                          label: 'Tentar novamente',
                        ),
                      ),
                    )
                  else if (selected == HomeSection.inicio)
                    _inicio(employee)
                  else if (_panelError != null)
                    Center(
                      child: NoticeCard(
                        icon: LucideIcons.circleAlert,
                        title: 'Não foi possível carregar',
                        message: _panelError!,
                        action: BusyButton(
                          kind: BusyButtonKind.outlined,
                          onPressed: _loadPanel,
                          label: 'Tentar novamente',
                        ),
                      ),
                    )
                  else if (selected == HomeSection.apuracao)
                    ..._apuracao(employee)
                  else
                    ..._marcacoes(),
                ],
              ),
      ),
    );
  }

  List<Widget> _apuracao(Map<String, dynamic> employee) {
    final now = DateTime.now();
    final days = pastDays(_days, now);
    final bank = _BankCard(employee: employee, bank: _bank, failed: _bankFailed);
    if (!_panelReady) {
      return [bank, const SizedBox(height: 16), const MonthSkeleton()];
    }
    if (days.isEmpty) {
      return [
        bank,
        const SizedBox(height: 16),
        const Center(
          child: NoticeCard(
            icon: LucideIcons.calendarDays,
            title: 'Nenhum dia apurado',
            message: 'Os dias deste mês aparecem aqui.',
          ),
        ),
      ];
    }
    return [
      MonthSummary(
        days: days,
        now: now,
        usesBank: employee['hour_bank'] == true,
      ),
      const SizedBox(height: 16),
      bank,
      WeekCards(days: days, now: now),
    ];
  }

  Widget _inicio(Map<String, dynamic> employee) {
    final method = '${employee['clock_method'] ?? 'simple'}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ProfileCard(
          employee: employee,
          journeyLine: _journey == null ? null : _journeyLine(_journey!),
          journeyLoading: !_journeyReady,
          bankBalance: _bankBalanceLabel(employee, _bank, failed: _bankFailed),
        ),
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: BrandColors.tint,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: BrandColors.card),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: BrandColors.cta.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  clockMethodIcon(method),
                  color: BrandColors.cta,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Registrar ponto',
                      style: TextStyle(fontWeight: FontWeight.w700, color: BrandColors.heading),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      clockMethodHint(method),
                      style: const TextStyle(fontSize: 13, color: BrandColors.quiet),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        if (!_recentReady)
          const RecentSkeleton()
        else
          _RecentRecordsCard(punches: _recent),
      ],
    );
  }

  List<Widget> _marcacoes() {
    if (!_panelReady) {
      return const [PunchDaysSkeleton()];
    }
    final days = punchesByDay(_punches);
    if (days.isEmpty) {
      return const [
        Center(
          child: NoticeCard(
            icon: LucideIcons.clock3,
            title: 'Nenhuma marcação',
            message: 'Seus registros de ponto aparecem aqui.',
          ),
        ),
      ];
    }
    return [
      for (final (:day, :punches) in days)
        Padding(
          key: ValueKey(day),
          padding: const EdgeInsets.only(bottom: 16),
          child: PunchDayCard(day: day, punches: punches),
        ),
    ];
  }
}

int _employeeId(Map<String, dynamic> employee) {
  final id = employee['id'];
  if (id is int) {
    return id;
  }
  return (id as num).toInt();
}

String _sectionTitle(HomeSection section) {
  switch (section) {
    case HomeSection.inicio:
      return 'Início';
    case HomeSection.apuracao:
      return 'Apuração do mês';
    case HomeSection.marcacoes:
      return 'Marcações';
  }
}

/// Nulo enquanto o saldo carrega.
String? _bankBalanceLabel(
  Map<String, dynamic> employee,
  Map<String, dynamic>? bank, {
  required bool failed,
}) {
  if (employee['hour_bank'] != true) {
    return 'Não possui';
  }
  if (bank == null) {
    return failed ? 'Não foi possível carregar' : null;
  }
  return showMinutes(bank['balance_minutes']);
}

String _journeyLine(Map<String, dynamic> journey) {
  String piece(String key) => '${journey[key] ?? ''}'.substring(
    0,
    '${journey[key] ?? ''}'.length >= 5 ? 5 : '${journey[key] ?? ''}'.length,
  );
  return '${piece('morning_start')}–${piece('morning_end')} e ${piece('afternoon_start')}–${piece('afternoon_end')}';
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.employee,
    required this.journeyLine,
    required this.journeyLoading,
    required this.bankBalance,
  });

  final Map<String, dynamic> employee;
  final String? journeyLine;
  final bool journeyLoading;
  final String? bankBalance;

  @override
  Widget build(BuildContext context) {
    final active = employee['situation'] != 'dismissed';
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconTile(LucideIcons.userRound),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${employee['full_name']}',
                  style: const TextStyle(
                    fontSize: 17,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                    color: BrandColors.heading,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TagPill(
                active ? 'Ativo' : 'Desligado',
                tone: active ? TagTone.good : TagTone.bad,
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          _Field(
            icon: LucideIcons.calendarClock,
            label: 'Jornada',
            value: '${employee['journey_label'] ?? 'Sem jornada vigente'}',
          ),
          if (journeyLine != null || journeyLoading)
            _Field(
              icon: LucideIcons.clock3,
              label: 'Escala',
              value: journeyLine,
            ),
          if (employee['unit_label'] != null)
            _Field(
              icon: LucideIcons.building2,
              label: 'Empresa',
              value: '${employee['unit_label']}',
            ),
          _Field(
            icon: LucideIcons.wallet,
            label: 'Saldo de horas',
            value: bankBalance,
          ),
        ],
      ),
    );
  }
}

class _BankCard extends StatelessWidget {
  const _BankCard({
    required this.employee,
    required this.bank,
    required this.failed,
  });

  final Map<String, dynamic> employee;
  final Map<String, dynamic>? bank;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final enabled = employee['hour_bank'] == true;
    if (!enabled) {
      return const SurfaceCard(
        child: Row(
          children: [
            IconTile(LucideIcons.wallet, size: 38),
            SizedBox(width: 12),
            Expanded(child: SectionLabel('Banco de horas')),
            SizedBox(width: 8),
            Text(
              'Não possui',
              style: TextStyle(fontSize: 14, color: BrandColors.quiet),
            ),
          ],
        ),
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BrandColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BrandColors.card),
        boxShadow: [
          BoxShadow(
            color: BrandColors.ink.withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: BrandColors.cta.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(LucideIcons.wallet, color: BrandColors.cta, size: 18),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Banco de horas',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: BrandColors.heading,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (bank == null && failed)
            const Text(
              'Não foi possível carregar o saldo.',
              style: TextStyle(fontSize: 14, color: BrandColors.quiet),
            )
          else if (bank == null)
            const BankSkeleton()
          else ...[
            Text(
              'Saldo ${showMinutes(bank!['balance_minutes'])}',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: BrandColors.heading,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Créditos ${showMinutes(bank!['credit_minutes'])} · Débitos ${showMinutes(bank!['debit_minutes'])}',
              style: const TextStyle(fontSize: 13, color: BrandColors.quiet),
            ),
            if ('${bank!['warning'] ?? ''}'.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '${bank!['warning']}',
                style: const TextStyle(fontSize: 13, color: BrandColors.warn, fontWeight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: 8),
            const Text(
              'O adicional noturno fica separado do saldo.',
              style: TextStyle(fontSize: 12, color: BrandColors.quiet),
            ),
          ],
        ],
      ),
    );
  }
}

/// Ícone, rótulo e valor. O valor nulo mostra a barra de carregamento.
class _Field extends StatelessWidget {
  const _Field({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final text = value;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        children: [
          IconTile(icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: BrandColors.quiet,
                  ),
                ),
                const SizedBox(height: 2),
                if (text == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: SkeletonShimmer(child: SkeletonBar(width: 110)),
                  )
                else
                  Text(
                    text,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                      color: BrandColors.heading,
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

class _RecentRecordsCard extends StatelessWidget {
  const _RecentRecordsCard({required this.punches});

  final List<Map<String, dynamic>> punches;

  static const _timeline = Color(0xFF7BB6B8);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: BrandColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BrandColors.card),
        boxShadow: [
          BoxShadow(
            color: BrandColors.ink.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Últimos registros',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: BrandColors.heading,
            ),
          ),
          const SizedBox(height: 16),
          if (punches.isEmpty)
            const Text(
              'Nenhum registro ainda.',
              style: TextStyle(fontSize: 13, color: BrandColors.quiet),
            )
          else
            for (var i = 0; i < punches.length; i++)
              _TimelinePunchEntry(
                punch: punches[i],
                isLast: i == punches.length - 1,
                accent: _timeline,
              ),
        ],
      ),
    );
  }
}

class _TimelinePunchEntry extends StatelessWidget {
  const _TimelinePunchEntry({
    required this.punch,
    required this.isLast,
    required this.accent,
  });

  final Map<String, dynamic> punch;
  final bool isLast;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final occurredAt = '${punch['occurred_at'] ?? ''}';
    final valid = punch['valid'] != false;
    final detail = punchDetailLabel(punch['source']);
    final subtitle = valid ? detail : '$detail · Não vale mais';

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 18,
            child: Column(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: BrandColors.white,
                    border: Border.all(color: accent, width: 2),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      color: accent.withValues(alpha: 0.55),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 4 : 18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          showClock(occurredAt),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: BrandColors.heading,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            fontSize: 13,
                            color: BrandColors.quiet,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    showRelativeDay(occurredAt),
                    style: const TextStyle(
                      fontSize: 13,
                      color: BrandColors.quiet,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
