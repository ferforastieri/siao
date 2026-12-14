import 'dart:convert';

import 'package:family_ui/family_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/toast/toast_controller.dart';
import '../../../core/widgets/love_background.dart';
import '../../../data/family_repository.dart';
import 'landing_widgets.dart';

class FamilyOnboardingPage extends StatefulWidget {
  const FamilyOnboardingPage({
    super.key,
    required this.auth,
    required this.repository,
    required this.toast,
  });

  final AuthController auth;
  final FamilyRepository repository;
  final ToastController toast;

  @override
  State<FamilyOnboardingPage> createState() => _FamilyOnboardingPageState();
}

class _FamilyOnboardingPageState extends State<FamilyOnboardingPage> {
  static const _totalSteps = 4;

  final _familyName = TextEditingController();
  final _members = <_MemberDraft>[];
  int _step = 0;
  int _memberCount = 2;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _syncMembers();
  }

  @override
  void dispose() {
    _familyName.dispose();
    for (final member in _members) {
      member.dispose();
    }
    super.dispose();
  }

  bool get _animations => !MediaQuery.of(context).disableAnimations;

  void _syncMembers() {
    final desired = (_memberCount - 1).clamp(0, 19);
    while (_members.length > desired) {
      _members.removeLast().dispose();
    }
    while (_members.length < desired) {
      _members.add(_MemberDraft());
    }
  }

  void _setCount(int value) {
    final next = value.clamp(1, 20);
    setState(() {
      _memberCount = next;
      _syncMembers();
    });
  }

  void _goTo(int step) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _step = step;
      _error = null;
    });
  }

  void _next() {
    if (_step == 0) {
      if (_familyName.text.trim().length < 2) {
        setState(() => _error = 'Dê um nome para a família continuar.');
        return;
      }
      _goTo(1);
      return;
    }
    if (_step == 1) {
      _goTo(_memberCount == 1 ? 3 : 2);
      return;
    }
    if (_step == 2) {
      _goTo(3);
    }
  }

  void _back() {
    if (_step == 0) {
      context.go('/');
      return;
    }
    _goTo(_step - 1);
  }

  Future<void> _finish() async {
    if (_saving) return;
    final name = _familyName.text.trim();
    if (name.length < 2) {
      _goTo(0);
      setState(() => _error = 'Dê um nome para a família continuar.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });

    var sent = 0;
    try {
      await widget.repository.updateTenantName(name);

      for (final member in _members) {
        final memberName = member.name.text.trim();
        final email = member.email.text.trim();
        if (memberName.isEmpty || !_validEmail(email)) continue;
        try {
          await widget.repository.inviteTenantMember(
            email: email,
            relationship: member.relationship,
          );
          sent++;
        } catch (_) {
          // O cadastro da família não deve falhar por um convite específico.
        }
      }

      try {
        final prefs = await SharedPreferences.getInstance();
        final key = 'onboarding.${widget.auth.user?.tenantKey ?? 'familia'}';
        await prefs.setString(
          key,
          jsonEncode({
            'familyName': name,
            'memberCount': _memberCount,
            'invitedCount': sent,
            'members': [
              for (final member in _members)
                if (member.name.text.trim().isNotEmpty)
                  {
                    'name': member.name.text.trim(),
                    'email': member.email.text.trim(),
                    'relationship': member.relationship,
                  },
            ],
          }),
        );
      } catch (_) {
        // O rascunho local é opcional; o nome e os convites já foram salvos.
      }

      try {
        await widget.auth.refreshMe();
      } catch (_) {
        // O nome já foi salvo; a sessão pode ser atualizada depois.
      }

      if (!mounted) return;
      widget.toast.success(
        sent > 0
            ? 'Espaço criado. $sent convite(s) enviados.'
            : 'Espaço da família criado.',
      );
      final query = GoRouterState.of(context).uri.queryParameters;
      final plan = query['plano'];
      final next = query['next'];
      if (plan == 'Mensal' || plan == 'Anual') {
        context.go('/plano');
      } else if (next != null && next.startsWith('/')) {
        context.go(next);
      } else {
        context.go('/inicio');
      }
    } catch (error) {
      if (!mounted) return;
      final message = authErrorMessage(error);
      setState(() {
        _saving = false;
        _error = message;
      });
      widget.toast.error(message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final width = MediaQuery.sizeOf(context).width;
    final contentWidth = width >= 760 ? 660.0 : width - 40;

    return Scaffold(
      backgroundColor: palette.bgStart,
      body: LoveBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 36),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  _OnboardingHeader(
                    step: _step,
                    total: _totalSteps,
                    onBack: _back,
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: contentWidth,
                    child: AnimatedSwitcher(
                      duration: _animations
                          ? const Duration(milliseconds: 360)
                          : Duration.zero,
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) {
                        if (!_animations) return child;
                        final slide = Tween<Offset>(
                          begin: const Offset(.035, 0),
                          end: Offset.zero,
                        ).animate(animation);
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: slide,
                            child: child,
                          ),
                        );
                      },
                      child: KeyedSubtree(
                        key: ValueKey(_step),
                        child: _buildStep(),
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStep() {
    return switch (_step) {
      0 => _buildNameStep(),
      1 => _buildSizeStep(),
      2 => _buildPeopleStep(),
      _ => _buildReviewStep(),
    };
  }

  Widget _buildNameStep() {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const LandingKicker('Sua família'),
        const SizedBox(height: 12),
        Text(
          'Como sua família vai se chamar?',
          style: text.display.copyWith(
            color: palette.foreground,
            fontSize: 32,
            height: 1.1,
            fontWeight: FontWeight.w700,
            letterSpacing: -.6,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Esse nome aparece no espaço de vocês. Pode ser o sobrenome, o apelido '
          'da casa, o que fizer sentido.',
          style: TextStyle(color: palette.muted, fontSize: 14.5, height: 1.55),
        ),
        const SizedBox(height: 22),
        FamilyTextField(
          controller: _familyName,
          autofocus: true,
          textInputAction: TextInputAction.next,
          textCapitalization: TextCapitalization.words,
          maxLength: 60,
          inputFormatters: [LengthLimitingTextInputFormatter(60)],
          decoration: const InputDecoration(
            labelText: 'Nome da família',
            hintText: 'Ex.: Família Forastieri',
            counterText: '',
          ),
          onChanged: (_) => setState(() => _error = null),
          onSubmitted: (_) => _next(),
        ),
        const SizedBox(height: 16),
        _FamilyNamePreview(controller: _familyName),
        const SizedBox(height: 26),
        SizedBox(
          width: double.infinity,
          child: FamilyFilledButton.icon(
            onPressed: _next,
            icon: const Icon(FamilyIcons.chevronRight, size: 19),
            label: const Text('Continuar'),
          ),
        ),
        const SizedBox(height: 4),
        Center(
          child: FamilyTextButton(
            onPressed: () => context.go('/inicio'),
            child: const Text('Agora não'),
          ),
        ),
      ],
    );
  }

  Widget _buildSizeStep() {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const LandingKicker('A família'),
        const SizedBox(height: 12),
        Text(
          'Quantas pessoas fazem parte da sua família?',
          style: text.display.copyWith(
            color: palette.foreground,
            fontSize: 30,
            height: 1.12,
            fontWeight: FontWeight.w700,
            letterSpacing: -.5,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Conte você também. Depois você pode convidar ou ajustar as pessoas '
          'no espaço da família.',
          style: TextStyle(color: palette.muted, fontSize: 14.5, height: 1.55),
        ),
        const SizedBox(height: 24),
        FamilyCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
          color: palette.card,
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _RoundIconButton(
                    icon: FamilyIcons.horizontalRuleRounded,
                    onPressed: _memberCount > 1
                        ? () => _setCount(_memberCount - 1)
                        : null,
                    tooltip: 'Menos uma pessoa',
                  ),
                  const SizedBox(width: 26),
                  AnimatedSwitcher(
                    duration: _animations
                        ? const Duration(milliseconds: 220)
                        : Duration.zero,
                    child: Text(
                      '$_memberCount',
                      key: ValueKey(_memberCount),
                      style: text.display.copyWith(
                        color: palette.foreground,
                        fontSize: 58,
                        height: 1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 26),
                  _RoundIconButton(
                    icon: FamilyIcons.add,
                    onPressed: _memberCount < 20
                        ? () => _setCount(_memberCount + 1)
                        : null,
                    tooltip: 'Mais uma pessoa',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                _memberCount == 1
                    ? 'Só você, por enquanto.'
                    : 'Incluindo você e mais ${_memberCount - 1} pessoa(s).',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.muted, fontSize: 12.5),
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 7,
                runSpacing: 7,
                children: [
                  for (final value in [1, 2, 3, 4, 5, 6, 8, 10])
                    FamilyChip(
                      label: '$value',
                      selected: _memberCount == value,
                      onTap: () => _setCount(value),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 26),
        Row(
          children: [
            Expanded(
              child: FamilyOutlinedButton(
                onPressed: _back,
                child: const Text('Voltar'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: FamilyFilledButton.icon(
                onPressed: _next,
                icon: const Icon(FamilyIcons.chevronRight, size: 19),
                label: const Text('Continuar'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPeopleStep() {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const LandingKicker('Quem são eles'),
        const SizedBox(height: 12),
        Text(
          'Quem faz parte da sua família?',
          style: text.display.copyWith(
            color: palette.foreground,
            fontSize: 30,
            height: 1.12,
            fontWeight: FontWeight.w700,
            letterSpacing: -.5,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Além de você. O nome é obrigatório; o e-mail é opcional e serve para '
          'enviar o convite agora. Quem não tiver e-mail pode entrar depois.',
          style: TextStyle(color: palette.muted, fontSize: 14.5, height: 1.55),
        ),
        const SizedBox(height: 20),
        for (var i = 0; i < _members.length; i++) ...[
          _MemberEditor(
            index: i,
            member: _members[i],
            onRemove: _members.length > 1
                ? () {
                    setState(() {
                      _members.removeAt(i).dispose();
                      _memberCount = _members.length + 1;
                    });
                  }
                : null,
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 12),
        ],
        if (_members.length < 19)
          Align(
            alignment: Alignment.centerLeft,
            child: FamilyTextButton.icon(
              onPressed: () {
                setState(() {
                  _members.add(_MemberDraft());
                  _memberCount = _members.length + 1;
                });
              },
              icon: const Icon(FamilyIcons.add, size: 18),
              label: const Text('Adicionar pessoa'),
            ),
          ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: FamilyOutlinedButton(
                onPressed: _back,
                child: const Text('Voltar'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: FamilyFilledButton.icon(
                onPressed: _next,
                icon: const Icon(FamilyIcons.chevronRight, size: 19),
                label: const Text('Continuar'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildReviewStep() {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    final named =
        _members.where((member) => member.name.text.trim().isNotEmpty).toList();
    final withEmail =
        named.where((member) => _validEmail(member.email.text.trim())).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: ExcludeSemantics(
            child: Image.asset(
              'assets/brand/landing/rose-cluster.png',
              width: 156,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Center(child: const LandingKicker('Tudo pronto')),
        const SizedBox(height: 12),
        Center(
          child: Text(
            'O espaço da ${_familyName.text.trim()} está pronto.',
            textAlign: TextAlign.center,
            style: text.display.copyWith(
              color: palette.foreground,
              fontSize: 28,
              height: 1.12,
              fontWeight: FontWeight.w700,
              letterSpacing: -.5,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: Text(
            'Você pode ajustar tudo depois. Agora é só entrar e começar a '
            'guardar o que importa.',
            textAlign: TextAlign.center,
            style:
                TextStyle(color: palette.muted, fontSize: 14.5, height: 1.55),
          ),
        ),
        const SizedBox(height: 22),
        FamilyCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const LandingIconBubble(
                    icon: FamilyIcons.peopleOutline,
                    size: 40,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '$_memberCount pessoa(s) na família',
                      style: TextStyle(
                        color: palette.foreground,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
              if (named.isNotEmpty) ...[
                const SizedBox(height: 14),
                for (final member in named)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Row(
                      children: [
                        Icon(
                          FamilyIcons.personOutline,
                          size: 16,
                          color: palette.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            member.name.text.trim(),
                            style: TextStyle(
                              color: palette.foreground,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                        if (_validEmail(member.email.text.trim()))
                          Text(
                            'convite',
                            style: TextStyle(
                              color: palette.primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
              if (withEmail > 0) ...[
                const SizedBox(height: 8),
                Text(
                  '$withEmail convite(s) serão enviados por e-mail agora.',
                  style: TextStyle(color: palette.muted, fontSize: 12.5),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 22),
        SizedBox(
          width: double.infinity,
          child: FamilyButton(
            onPressed: _saving ? null : _finish,
            loading: _saving,
            expand: true,
            icon: FamilyIcons.checkCircle,
            label: _saving ? 'Preparando...' : 'Entrar no Sião',
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: FamilyTextButton(
            onPressed: _saving ? null : () => _goTo(2),
            child: const Text('Voltar e ajustar'),
          ),
        ),
      ],
    );
  }
}

class _OnboardingHeader extends StatelessWidget {
  const _OnboardingHeader({
    required this.step,
    required this.total,
    required this.onBack,
  });

  final int step;
  final int total;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    return Column(
      children: [
        Row(
          children: [
            IconButton(
              onPressed: onBack,
              tooltip: step == 0 ? 'Voltar ao início' : 'Voltar',
              style: IconButton.styleFrom(
                backgroundColor: palette.card,
                side: BorderSide(color: palette.border.withValues(alpha: .6)),
              ),
              icon: Icon(
                step == 0 ? FamilyIcons.close : FamilyIcons.chevronLeft,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Image.asset(
              'assets/brand/family-logo.png',
              width: 40,
              height: 40,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Sião',
                style: text.display.copyWith(
                  color: palette.foreground,
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              'Passo ${step + 1} de $total',
              style: TextStyle(
                color: palette.muted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: step / total, end: (step + 1) / total),
            duration: MediaQuery.of(context).disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) => LinearProgressIndicator(
              value: value,
              minHeight: 5,
              backgroundColor: palette.primary.withValues(alpha: .12),
              valueColor: AlwaysStoppedAnimation(palette.primary),
            ),
          ),
        ),
      ],
    );
  }
}

class _FamilyNamePreview extends StatelessWidget {
  const _FamilyNamePreview({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    return FamilyCard(
      padding: const EdgeInsets.all(16),
      color: palette.card.withValues(alpha: .86),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Image.asset(
              'assets/brand/landing/rose-cluster.png',
              width: 64,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Família',
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .6,
                  ),
                ),
                const SizedBox(height: 3),
                AnimatedBuilder(
                  animation: controller,
                  builder: (context, _) {
                    final name = controller.text.trim();
                    return AnimatedSwitcher(
                      duration: MediaQuery.of(context).disableAnimations
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      child: Text(
                        name.isEmpty ? 'O nome de vocês' : 'Família $name',
                        key: ValueKey(name),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.display.copyWith(
                          color: palette.foreground,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          Icon(
            FamilyIcons.favorite,
            color: palette.primary.withValues(alpha: .5),
            size: 20,
          ),
        ],
      ),
    );
  }
}

class _MemberEditor extends StatelessWidget {
  const _MemberEditor({
    required this.index,
    required this.member,
    required this.onRemove,
    required this.onChanged,
  });

  final int index;
  final _MemberDraft member;
  final VoidCallback? onRemove;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return FamilyCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: palette.primary.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    color: palette.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Pessoa ${index + 1}',
                  style: TextStyle(
                    color: palette.foreground,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (onRemove != null)
                IconButton(
                  onPressed: onRemove,
                  tooltip: 'Remover pessoa',
                  icon: const Icon(FamilyIcons.close, size: 18),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 10),
          FamilyTextField(
            controller: member.name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            maxLength: 80,
            inputFormatters: [LengthLimitingTextInputFormatter(80)],
            onChanged: (_) => onChanged(),
            decoration: const InputDecoration(
              labelText: 'Nome',
              hintText: 'Ex.: Ana',
              counterText: '',
            ),
          ),
          const SizedBox(height: 10),
          FamilySelect<String>(
            value: member.relationship,
            label: 'Parentesco',
            options: const [
              FamilySelectOption(value: 'husband', label: 'Esposo'),
              FamilySelectOption(value: 'wife', label: 'Esposa'),
              FamilySelectOption(value: 'children', label: 'Filho(a)'),
              FamilySelectOption(value: 'friends', label: 'Outro'),
            ],
            onChanged: (value) {
              if (value == null) return;
              member.relationship = value;
              onChanged();
            },
          ),
          const SizedBox(height: 10),
          FamilyTextField(
            controller: member.email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            onChanged: (_) => onChanged(),
            decoration: const InputDecoration(
              labelText: 'E-mail (opcional)',
              hintText: 'Para enviar o convite agora',
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.icon,
    required this.onPressed,
    required this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      style: IconButton.styleFrom(
        backgroundColor: palette.primary.withValues(alpha: .1),
        foregroundColor: palette.primary,
        minimumSize: const Size(48, 48),
        shape: const CircleBorder(),
      ),
      icon: Icon(icon, size: 22),
    );
  }
}

class _MemberDraft {
  _MemberDraft();

  final name = TextEditingController();
  final email = TextEditingController();
  String relationship = 'friends';

  void dispose() {
    name.dispose();
    email.dispose();
  }
}

bool _validEmail(String value) {
  final email = value.trim();
  return email.length >= 5 &&
      email.contains('@') &&
      email.contains('.') &&
      !email.contains(' ');
}
