import 'dart:async';

import 'package:family_ui/family_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/toast/toast_controller.dart';
import '../../../core/widgets/app_brand.dart';
import '../../../core/widgets/love_background.dart';
import '../../../data/family_repository.dart';

class InviteAcceptPage extends StatefulWidget {
  const InviteAcceptPage({
    super.key,
    required this.auth,
    required this.repository,
    required this.toast,
    required this.invitationToken,
  });

  final AuthController auth;
  final FamilyRepository repository;
  final ToastController toast;
  final String invitationToken;

  @override
  State<InviteAcceptPage> createState() => _InviteAcceptPageState();
}

class _InviteAcceptPageState extends State<InviteAcceptPage> {
  bool _processing = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_accept());
  }

  Future<void> _accept() async {
    final token = widget.invitationToken.trim();
    if (token.isEmpty) {
      setState(() {
        _processing = false;
        _error = 'Convite inválido ou expirado.';
      });
      return;
    }
    setState(() {
      _processing = true;
      _error = null;
    });
    try {
      final tenant = await widget.repository.acceptInvitation(token);
      final tenantId = tenant['id']?.toString();
      if (tenantId == null || tenantId.isEmpty) {
        throw StateError('Resposta inválida do servidor.');
      }
      await widget.auth.switchTenant(tenantId);
      if (!mounted) return;
      widget.toast.success('Você entrou na família.');
      context.go('/inicio');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _error = authErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Scaffold(
      backgroundColor: palette.bgStart,
      body: LoveBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: FamilyCard(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const AppBrandLogo(width: 64, height: 64),
                      const SizedBox(height: 18),
                      Text(
                        'Convite de família',
                        style: TextStyle(
                          color: palette.foreground,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_processing) ...[
                        const CircularProgressIndicator(),
                        const SizedBox(height: 14),
                        Text(
                          'Aceitando convite...',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: palette.muted),
                        ),
                      ] else ...[
                        Text(
                          _error ?? 'Não foi possível aceitar o convite.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: palette.muted, height: 1.4),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: FamilyFilledButton.icon(
                            onPressed: _accept,
                            label: const Text('Tentar novamente'),
                            icon: const Icon(FamilyIcons.refresh),
                          ),
                        ),
                        const SizedBox(height: 8),
                        FamilyTextButton(
                          onPressed: () => context.go('/inicio'),
                          child: const Text('Ir para o início'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
