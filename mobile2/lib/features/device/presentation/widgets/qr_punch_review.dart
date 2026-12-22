import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/busy_button.dart';
import '../../../../shared/widgets/surface_card.dart';

/// Depois de ler o QR: mostra o que já foi feito e pede a selfie.
class QrPunchReview extends StatelessWidget {
  const QrPunchReview({
    required this.onBack,
    required this.onSelfie,
    required this.onSend,
    this.selfie,
    this.sending = false,
    super.key,
  });

  final VoidCallback onBack;
  final Future<void> Function() onSelfie;
  final Future<void> Function() onSend;
  final ImageProvider? selfie;

  /// Durante o envio não dá para sair, para a pessoa ver o resultado.
  final bool sending;

  @override
  Widget build(BuildContext context) {
    final photo = selfie;
    final side = math.max(24.0, (MediaQuery.sizeOf(context).width - 480) / 2);
    return PopScope(
      canPop: !sending,
      child: Scaffold(
        body: SafeArea(
          child: ListView(
            // Em tablet a coluna fica no meio, sem esticar a foto.
            padding: EdgeInsets.fromLTRB(side, 8, side, 24),
            children: [
              ScreenHeader(
                'Ponto por QR Code',
                onBack: () {
                  if (!sending) {
                    onBack();
                  }
                },
              ),
              const SizedBox(height: 8),
              const SurfaceCard(
                child: _Step(
                  icon: LucideIcons.qrCode,
                  label: 'QR Code',
                  detail: 'Código lido',
                  done: true,
                ),
              ),
              const SizedBox(height: 16),
              SurfaceCard(
                // O botão de texto já tem folga própria embaixo.
                padding: EdgeInsets.fromLTRB(16, 16, 16, photo == null ? 16 : 8),
                child: Column(
                  children: [
                    _Step(
                      icon: LucideIcons.userRound,
                      label: 'Selfie',
                      detail: photo == null ? 'Falta tirar a foto' : 'Foto pronta',
                      done: photo != null,
                    ),
                    const SizedBox(height: 16),
                    if (photo == null)
                      const _EmptyPhoto()
                    else ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: Image(
                            image: photo,
                            fit: BoxFit.cover,
                            semanticLabel: 'Sua selfie',
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      BusyButton(
                        kind: BusyButtonKind.text,
                        onPressed: sending ? null : onSelfie,
                        label: 'Tirar outra selfie',
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),
              if (photo == null)
                BusyButton(
                  key: const ValueKey('selfie'),
                  onPressed: onSelfie,
                  icon: LucideIcons.camera,
                  label: 'Tirar selfie',
                )
              else
                BusyButton(
                  key: const ValueKey('send'),
                  onPressed: onSend,
                  icon: LucideIcons.check,
                  label: 'Registrar ponto',
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.icon,
    required this.label,
    required this.detail,
    required this.done,
  });

  final IconData icon;
  final String label;
  final String detail;
  final bool done;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconTile(icon),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: BrandColors.heading,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.3,
                  color: BrandColors.quiet,
                ),
              ),
            ],
          ),
        ),
        if (done)
          const Padding(
            padding: EdgeInsets.only(left: 12),
            child: Icon(
              LucideIcons.circleCheck,
              size: 22,
              color: BrandColors.successText,
            ),
          ),
      ],
    );
  }
}

class _EmptyPhoto extends StatelessWidget {
  const _EmptyPhoto();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      decoration: BoxDecoration(
        color: BrandColors.tint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Column(
        children: [
          Icon(LucideIcons.scanFace, size: 44, color: BrandColors.cta),
          SizedBox(height: 12),
          Text(
            'A selfie confirma que é você registrando o ponto.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: BrandColors.heading,
            ),
          ),
        ],
      ),
    );
  }
}
