import 'package:material_ui/material_ui.dart';

import '../../../../shared/widgets/skeleton.dart';

/// Início sem a ficha ainda. O título também é barra: pode não haver ficha.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SkeletonShimmer(child: SkeletonBar(width: 96, height: 22, radius: 8)),
        SizedBox(height: 20),
        SkeletonCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _IconRow(),
              SizedBox(height: 30),
              _IconRow(),
              SizedBox(height: 14),
              _IconRow(),
              SizedBox(height: 14),
              _IconRow(),
              SizedBox(height: 14),
              _IconRow(),
            ],
          ),
        ),
        SizedBox(height: 20),
        SkeletonCard(child: _IconRow()),
        SizedBox(height: 24),
        RecentSkeleton(),
      ],
    );
  }
}

/// Últimos registros do Início.
class RecentSkeleton extends StatelessWidget {
  const RecentSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SkeletonBar(width: 130, height: 16),
          for (var i = 0; i < 4; i++) ...[
            const SizedBox(height: 20),
            const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBar(width: 10, height: 10, radius: 5),
                SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBar(width: 52, height: 14),
                      SizedBox(height: 8),
                      SkeletonBar(factor: 0.7, height: 10),
                    ],
                  ),
                ),
                SkeletonBar(width: 48, height: 10),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Saldo do banco de horas, dentro do cartão que já existe.
class BankSkeleton extends StatelessWidget {
  const BankSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const SkeletonShimmer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonBar(width: 130, height: 20),
          SizedBox(height: 12),
          SkeletonBar(factor: 0.7, height: 10),
        ],
      ),
    );
  }
}

/// Cartão com linhas de título e detalhe.
class RowsSkeleton extends StatelessWidget {
  const RowsSkeleton({this.count = 4, super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    return SkeletonCard(
      child: Column(
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(height: 24),
            Row(
              children: [
                const SkeletonBar(width: 36, height: 36, radius: 10),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBar(factor: i.isEven ? 0.6 : 0.45, height: 14),
                      const SizedBox(height: 8),
                      SkeletonBar(factor: i.isEven ? 0.8 : 0.65, height: 10),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Totais do mês e a primeira semana da apuração.
class MonthSkeleton extends StatelessWidget {
  const MonthSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SkeletonCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBar(width: 150, height: 16),
              SizedBox(height: 18),
              _TilePair(),
              SizedBox(height: 10),
              _TilePair(),
            ],
          ),
        ),
        SizedBox(height: 24),
        RowsSkeleton(count: 5),
      ],
    );
  }
}

/// Dias da tela Marcações.
class PunchDaysSkeleton extends StatelessWidget {
  const PunchDaysSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < 3; i++)
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: SkeletonCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBar(width: 170, height: 16),
                  SizedBox(height: 14),
                  _TilePair(),
                  SizedBox(height: 10),
                  _TilePair(),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _TilePair extends StatelessWidget {
  const _TilePair();

  @override
  Widget build(BuildContext context) => const Row(
    children: [
      Expanded(child: SkeletonBar(height: 56, radius: 12)),
      SizedBox(width: 10),
      Expanded(child: SkeletonBar(height: 56, radius: 12)),
    ],
  );
}

/// Cartões da lista de solicitações.
class RequestsSkeleton extends StatelessWidget {
  const RequestsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < 3; i++)
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: SkeletonCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: _IconRow()),
                      SizedBox(width: 8),
                      SkeletonBar(width: 84, height: 26, radius: 13),
                    ],
                  ),
                  SizedBox(height: 24),
                  SkeletonBar(width: 70, height: 10),
                  SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SkeletonBar(width: 58, height: 30, radius: 8),
                      SkeletonBar(width: 58, height: 30, radius: 8),
                      SkeletonBar(width: 58, height: 30, radius: 8),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Campos do formulário de nova solicitação.
class FormSkeleton extends StatelessWidget {
  const FormSkeleton({this.fields = 4, super.key});

  final int fields;

  @override
  Widget build(BuildContext context) {
    return SkeletonShimmer(
      child: Column(
        children: [
          for (var i = 0; i < fields; i++)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: SkeletonBar(factor: 1, height: 54, radius: 10),
            ),
        ],
      ),
    );
  }
}

class _IconRow extends StatelessWidget {
  const _IconRow();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        SkeletonBar(width: 42, height: 42, radius: 12),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBar(factor: 0.6, height: 14),
              SizedBox(height: 8),
              SkeletonBar(factor: 0.85, height: 10),
            ],
          ),
        ),
      ],
    );
  }
}
