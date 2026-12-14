import 'dart:convert';
import 'dart:math' as math;

import 'package:family_ui/family_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/toast/toast_controller.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/home_scene.dart';
import '../../../core/widgets/love_background.dart';
import '../../../data/family_repository.dart';
import '../../auth/presentation/auth_sheet.dart';
import 'landing_widgets.dart';

enum _SetupStep { account, familyName, membersCount, members, home, review }

class FamilyOnboardingPage extends StatefulWidget {
  const FamilyOnboardingPage({
    super.key,
    required this.auth,
    required this.repository,
    required this.toast,
    required this.theme,
  });

  final AuthController auth;
  final FamilyRepository repository;
  final ToastController toast;
  final ThemeController theme;

  @override
  State<FamilyOnboardingPage> createState() => _FamilyOnboardingPageState();
}

class _FamilyOnboardingPageState extends State<FamilyOnboardingPage>
    with TickerProviderStateMixin {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _familyName = TextEditingController();
  final _members = <_MemberDraft>[];

  List<_SetupStep> _steps = const [
    _SetupStep.account,
    _SetupStep.familyName,
    _SetupStep.membersCount,
    _SetupStep.members,
    _SetupStep.home,
    _SetupStep.review,
  ];
  int _index = 0;
  int _memberCount = 2;
  bool _acceptedTerms = false;
  bool _obscurePassword = true;
  bool _saving = false;
  bool _initialized = false;
  String? _error;
  String? _tenantSlug;
  String? _invitationToken;
  String? _plan;
  String? _nextPath;
  int _colorIndex = 0;
  AppFontChoice _font = AppFontChoice.moderna;
  HomeScene _scene = HomeScene.flowers;
  late final AnimationController _ambient;
  late final AnimationController _stepAnim;

  @override
  void initState() {
    super.initState();
    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    );
    _stepAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      value: 0,
    );
    _syncMembers();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final query = GoRouterState.of(context).uri.queryParameters;
    _tenantSlug = query['tenantSlug'];
    _invitationToken = query['invitation'];
    _plan = query['plano'];
    _nextPath = query['next'];
    if (_isInvite) {
      _steps = const [_SetupStep.account];
    }
    if (_animations) {
      _ambient.repeat();
      _stepAnim.forward(from: 0);
    } else {
      _ambient.value = .35;
      _stepAnim.value = 1;
    }
  }

  @override
  void dispose() {
    _ambient.dispose();
    _stepAnim.dispose();
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _familyName.dispose();
    for (final member in _members) {
      member.dispose();
    }
    super.dispose();
  }

  bool get _isInvite => _invitationToken?.isNotEmpty == true;

  bool get _animations =>
      !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);

  ThemePrimaryOption get _colorOption => themePrimaryOptions[_colorIndex];

  _SetupStep get _current => _steps[_index];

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

  void _goTo(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _index = index.clamp(0, _steps.length - 1);
      _error = null;
    });
    if (_animations) {
      _stepAnim.forward(from: 0);
    } else {
      _stepAnim.value = 1;
    }
  }

  void _back() {
    if (_index == 0) {
      context.go('/');
      return;
    }
    _goTo(_index - 1);
  }

  bool _validateAccount() {
    if (_name.text.trim().length < 2) {
      setState(() => _error = 'Informe seu nome para continuar.');
      return false;
    }
    final email = _email.text.trim();
    if (!email.contains('@') || !email.contains('.') || email.contains(' ')) {
      setState(() => _error = 'Informe um email válido.');
      return false;
    }
    if (_password.text.length < 8) {
      setState(() => _error = 'A senha deve ter pelo menos 8 caracteres.');
      return false;
    }
    if (!_acceptedTerms) {
      setState(() => _error = 'Aceite os Termos e a Política de privacidade.');
      return false;
    }
    return true;
  }

  void _next() {
    if (_saving) return;
    final step = _current;
    if (step == _SetupStep.account) {
      if (!_validateAccount()) return;
      if (_isInvite) {
        _finish();
        return;
      }
      _goTo(_index + 1);
      return;
    }
    if (step == _SetupStep.familyName) {
      if (_familyName.text.trim().length < 2) {
        setState(() => _error = 'Dê um nome para a família continuar.');
        return;
      }
      _goTo(_index + 1);
      return;
    }
    if (step == _SetupStep.membersCount ||
        step == _SetupStep.members ||
        step == _SetupStep.home) {
      _goTo(_index + 1);
      return;
    }
    if (step == _SetupStep.review) {
      _finish();
    }
  }

  Future<void> _finish() async {
    if (_saving) return;
    if (!_validateAccount()) return;
    if (!_isInvite && _familyName.text.trim().length < 2) {
      _goTo(_steps.indexOf(_SetupStep.familyName));
      setState(() => _error = 'Dê um nome para a família continuar.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });

    final personName = _name.text.trim();
    final email = _email.text.trim();
    final familyName = _familyName.text.trim();
    var sent = 0;

    try {
      if (_isInvite) {
        await widget.auth.register(
          personName,
          email,
          _password.text,
          tenantSlug: _tenantSlug,
          invitationToken: _invitationToken,
        );
        widget.toast.backendSuccess(widget.auth.takeMessage());
        if (!mounted) return;
        widget.toast.success('Você entrou na família.');
        _navigateAfterFinish();
        return;
      }

      await widget.auth.register(personName, email, _password.text);
      await widget.repository.updateTenantName(familyName);

      await widget.theme.setPrimary(_colorOption.color);
      await widget.theme.setFont(_font);
      await widget.theme.setScene(_scene);
      await widget.theme.setMode(ThemeMode.light);

      for (final member in _members) {
        final memberName = member.name.text.trim();
        final memberEmail = member.email.text.trim();
        if (memberName.isEmpty || !_validEmail(memberEmail)) continue;
        try {
          await widget.repository.inviteTenantMember(
            email: memberEmail,
            relationship: member.relationship,
          );
          sent++;
        } catch (_) {
          // A criação da família não deve falhar por causa de um convite.
        }
      }

      try {
        final prefs = await SharedPreferences.getInstance();
        final key = 'onboarding.${widget.auth.user?.tenantKey ?? 'familia'}';
        await prefs.setString(
          key,
          jsonEncode({
            'familyName': familyName,
            'memberCount': _memberCount,
            'invitedCount': sent,
            'color': _colorOption.hex,
            'font': _font.name,
            'scene': _scene.name,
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
        // O rascunho local é opcional.
      }

      try {
        await widget.auth.refreshMe();
      } catch (_) {
        // A sessão pode ser atualizada depois.
      }

      if (!mounted) return;
      widget.toast.success(
        sent > 0
            ? 'Espaço criado. $sent convite(s) enviados.'
            : 'Espaço da família criado.',
      );
      _navigateAfterFinish();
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

  void _navigateAfterFinish() {
    if (_plan == 'Mensal' || _plan == 'Anual') {
      context.go('/plano');
    } else if (_nextPath != null && _nextPath!.startsWith('/')) {
      context.go(_nextPath!);
    } else {
      context.go('/inicio');
    }
  }

  void _openLogin() {
    showAppSheet<void>(
      context: context,
      builder: (sheetContext) => AuthSheet(
        auth: widget.auth,
        toast: widget.toast,
        allowRegister: false,
        tenantSlug: _tenantSlug,
        invitationToken: _invitationToken,
        onAuthenticated: () {
          if (Navigator.of(sheetContext).canPop()) {
            Navigator.of(sheetContext).pop();
          }
          if (_nextPath != null && _nextPath!.startsWith('/')) {
            context.go(_nextPath!);
          } else {
            context.go('/inicio');
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final current = _index + 1;

    return Scaffold(
      backgroundColor: palette.bgStart,
      body: LoveBackground(
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: _SetupDecor(
                      ambient: _ambient,
                      stepAnim: _stepAnim,
                      animations: _animations,
                    ),
                  ),
                ),
              ),
              ListView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 36),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _SetupHeader(
                            first: current == 1,
                            onBack: _back,
                            onClose: _back,
                            stepAnim: _stepAnim,
                            animations: _animations,
                          ),
                          const SizedBox(height: 24),
                          AnimatedSwitcher(
                            duration: _animations
                                ? const Duration(milliseconds: 360)
                                : Duration.zero,
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            transitionBuilder: (child, animation) {
                              if (!_animations) return child;
                              final slide = Tween<Offset>(
                                begin: const Offset(.05, .03),
                                end: Offset.zero,
                              ).animate(CurvedAnimation(
                                parent: animation,
                                curve: Curves.easeOutCubic,
                              ));
                              final scale = Tween<double>(
                                begin: .96,
                                end: 1,
                              ).animate(CurvedAnimation(
                                parent: animation,
                                curve: Curves.easeOutCubic,
                              ));
                              return FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: slide,
                                  child: ScaleTransition(
                                    scale: scale,
                                    child: child,
                                  ),
                                ),
                              );
                            },
                            child: KeyedSubtree(
                              key: ValueKey(_current),
                              child: _buildStep(),
                            ),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 14),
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
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStep() {
    return switch (_current) {
      _SetupStep.account => _buildAccountStep(),
      _SetupStep.familyName => _buildFamilyNameStep(),
      _SetupStep.membersCount => _buildCountStep(),
      _SetupStep.members => _buildMembersStep(),
      _SetupStep.home => _buildHomeStep(),
      _SetupStep.review => _buildReviewStep(),
    };
  }

  Widget _stepHeading({
    required String kicker,
    required String title,
    required String subtitle,
  }) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LandingKicker(kicker),
        const SizedBox(height: 12),
        Text(
          title,
          style: text.display.copyWith(
            color: palette.foreground,
            fontSize: 30,
            height: 1.1,
            fontWeight: FontWeight.w700,
            letterSpacing: -.6,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          subtitle,
          style: TextStyle(color: palette.muted, fontSize: 14.5, height: 1.5),
        ),
      ],
    );
  }

  Widget _buildAccountStep() {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepHeading(
          kicker: _isInvite ? 'Entrar na família' : 'Vamos começar',
          title:
              _isInvite ? 'Crie seu acesso para entrar.' : 'Qual é o seu nome?',
          subtitle: _isInvite
              ? 'Você foi convidado para uma família no Sião. Crie sua conta para aceitar.'
              : 'Conte um pouco sobre você. O resto a gente monta juntos, com calma.',
        ),
        const SizedBox(height: 20),
        FamilyTextField(
          controller: _name,
          autofocus: true,
          textInputAction: TextInputAction.next,
          textCapitalization: TextCapitalization.words,
          maxLength: 80,
          inputFormatters: [LengthLimitingTextInputFormatter(80)],
          onChanged: (_) => setState(() => _error = null),
          decoration: const InputDecoration(
            labelText: 'Seu nome',
            hintText: 'Como podemos te chamar?',
            counterText: '',
          ),
        ),
        const SizedBox(height: 12),
        FamilyTextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() => _error = null),
          decoration: const InputDecoration(
            labelText: 'Email',
            hintText: 'voce@exemplo.com',
          ),
        ),
        const SizedBox(height: 12),
        FamilyTextField(
          controller: _password,
          obscureText: _obscurePassword,
          autofillHints: const [AutofillHints.newPassword],
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() => _error = null),
          onSubmitted: (_) => _next(),
          decoration: InputDecoration(
            labelText: 'Senha',
            helperText: 'Mínimo de 8 caracteres',
            suffixIcon: IconButton(
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
              icon: Icon(
                _obscurePassword
                    ? FamilyIcons.visibilityOutlined
                    : FamilyIcons.visibilityOffOutlined,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 30,
              height: 30,
              child: Checkbox(
                value: _acceptedTerms,
                onChanged: _saving
                    ? null
                    : (value) => setState(() {
                          _acceptedTerms = value ?? false;
                          _error = null;
                        }),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('Li e aceito os ', style: TextStyle(fontSize: 13)),
                  _InlineLink(
                    label: 'Termos',
                    onTap: () => context.push('/termos'),
                  ),
                  const Text(' e a ', style: TextStyle(fontSize: 13)),
                  _InlineLink(
                    label: 'Política de privacidade',
                    onTap: () => context.push('/privacidade'),
                  ),
                  const Text('.', style: TextStyle(fontSize: 13)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Icon(FamilyIcons.lockOutline, size: 16, color: palette.muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Seus dados ficam privados e protegidos.',
                style: TextStyle(color: palette.muted, fontSize: 12.5),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        SizedBox(
          width: double.infinity,
          child: FamilyFilledButton.icon(
            onPressed: _saving ? null : _next,
            icon: Icon(
              _isInvite ? FamilyIcons.login : FamilyIcons.chevronRight,
              size: 19,
            ),
            label: Text(_isInvite ? 'Entrar na família' : 'Continuar'),
          ),
        ),
        if (!_isInvite)
          Center(
            child: FamilyTextButton(
              onPressed: _saving ? null : _openLogin,
              child: const Text('Já tenho conta'),
            ),
          ),
      ],
    );
  }

  Widget _buildFamilyNameStep() {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepHeading(
          kicker: 'Sua família',
          title: 'Como sua família vai se chamar?',
          subtitle:
              'Pode ser o sobrenome, o apelido da casa ou o nome que só vocês usam.',
        ),
        const SizedBox(height: 20),
        FamilyTextField(
          controller: _familyName,
          textInputAction: TextInputAction.next,
          textCapitalization: TextCapitalization.words,
          maxLength: 60,
          inputFormatters: [LengthLimitingTextInputFormatter(60)],
          onChanged: (_) => setState(() => _error = null),
          onSubmitted: (_) => _next(),
          decoration: const InputDecoration(
            labelText: 'Nome da família',
            hintText: 'Ex.: Família Forastieri',
            counterText: '',
          ),
        ),
        const SizedBox(height: 14),
        _FamilyNamePreview(controller: _familyName),
        const SizedBox(height: 18),
        Text(
          'Esse nome aparece no topo do espaço de vocês.',
          style: TextStyle(color: palette.muted, fontSize: 12.5),
        ),
        const SizedBox(height: 22),
        _StepActions(onBack: _back, onNext: _next),
      ],
    );
  }

  Widget _buildCountStep() {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepHeading(
          kicker: 'A família',
          title: 'Quantas pessoas fazem parte?',
          subtitle:
              'Inclua você. Depois você pode convidar ou ajustar as pessoas no espaço da família.',
        ),
        const SizedBox(height: 20),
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
        const SizedBox(height: 22),
        _StepActions(onBack: _back, onNext: _next),
      ],
    );
  }

  Widget _buildMembersStep() {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepHeading(
          kicker: 'Quem são eles',
          title: 'Quem faz parte da sua família?',
          subtitle:
              'Além de você. O nome é obrigatório; o e-mail é opcional e serve para enviar o convite agora.',
        ),
        const SizedBox(height: 20),
        if (_members.isEmpty)
          FamilyCard(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                const LandingIconBubble(
                  icon: FamilyIcons.favoriteOutline,
                  size: 40,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Só você por enquanto. Você pode convidar mais pessoas depois, dentro do app.',
                    style: TextStyle(
                      color: palette.muted,
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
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
        const SizedBox(height: 10),
        _StepActions(onBack: _back, onNext: _next),
      ],
    );
  }

  Widget _buildHomeStep() {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepHeading(
          kicker: 'Sua tela inicial',
          title: 'Como você quer o espaço de vocês?',
          subtitle:
              'Escolha a cor, a fonte e o cenário de fundo. Dá para mudar depois no perfil.',
        ),
        const SizedBox(height: 18),
        _HomeConfigPreview(
          color: _colorOption,
          font: _font,
          scene: _scene,
          palette: palette,
        ),
        const SizedBox(height: 20),
        Text(
          'Cor principal',
          style: TextStyle(
            color: palette.foreground,
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < themePrimaryOptions.length; i++)
              _ColorChoice(
                option: themePrimaryOptions[i],
                selected: i == _colorIndex,
                onTap: () => setState(() => _colorIndex = i),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          'Fonte',
          style: TextStyle(
            color: palette.foreground,
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _FontChoice(
                  title: 'Moderna',
                  sample: 'Nunito Sans',
                  selected: _font == AppFontChoice.moderna,
                  onTap: () => setState(() => _font = AppFontChoice.moderna),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _FontChoice(
                  title: 'Clássica',
                  sample: 'Cormorant',
                  selected: _font == AppFontChoice.logo,
                  onTap: () => setState(() => _font = AppFontChoice.logo),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Cenário de fundo',
          style: TextStyle(
            color: palette.foreground,
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 10.0;
            final width = (constraints.maxWidth - gap) / 2;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final scene in HomeScene.values)
                  SizedBox(
                    width: width,
                    child: _SceneChoice(
                      scene: scene,
                      selected: _scene == scene,
                      onTap: () => setState(() => _scene = scene),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 22),
        _StepActions(onBack: _back, onNext: _next),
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
              width: 148,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Center(child: const LandingKicker('Tudo pronto')),
        const SizedBox(height: 10),
        Center(
          child: Text(
            'O espaço da ${_familyName.text.trim()} está pronto.',
            textAlign: TextAlign.center,
            style: text.display.copyWith(
              color: palette.foreground,
              fontSize: 27,
              height: 1.12,
              fontWeight: FontWeight.w700,
              letterSpacing: -.5,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            'Revise com carinho. Você pode ajustar tudo depois.',
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.muted, fontSize: 14, height: 1.5),
          ),
        ),
        const SizedBox(height: 18),
        FamilyCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ReviewRow(
                label: 'Conta',
                value: '${_name.text.trim()} · ${_email.text.trim()}',
              ),
              _ReviewRow(
                label: 'Família',
                value: '${_familyName.text.trim()} · $_memberCount pessoa(s)',
              ),
              if (named.isNotEmpty)
                _ReviewRow(
                  label: 'Membros',
                  value:
                      named.map((member) => member.name.text.trim()).join(', '),
                ),
              _ReviewRow(
                label: 'Tela inicial',
                value:
                    '${_colorOption.label} · ${_font == AppFontChoice.logo ? 'Clássica' : 'Moderna'} · ${_scene.label}',
              ),
              if (withEmail > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '$withEmail convite(s) serão enviados por e-mail agora.',
                    style: TextStyle(color: palette.muted, fontSize: 12.5),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: FamilyButton(
            onPressed: _saving ? null : _finish,
            loading: _saving,
            expand: true,
            icon: FamilyIcons.checkCircle,
            label: _saving ? 'Criando o espaço...' : 'Criar nossa família',
          ),
        ),
        Center(
          child: FamilyTextButton(
            onPressed: _saving ? null : () => _goTo(_index - 1),
            child: const Text('Voltar e ajustar'),
          ),
        ),
      ],
    );
  }
}

class _StepActions extends StatelessWidget {
  const _StepActions({required this.onBack, required this.onNext});

  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: FamilyOutlinedButton(
            onPressed: onBack,
            child: const Text('Voltar'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: FamilyFilledButton.icon(
            onPressed: onNext,
            icon: const Icon(FamilyIcons.chevronRight, size: 19),
            label: const Text('Continuar'),
          ),
        ),
      ],
    );
  }
}

class _InlineLink extends StatelessWidget {
  const _InlineLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return InkWell(
      onTap: onTap,
      child: Text(
        label,
        style: TextStyle(
          color: palette.primary,
          fontSize: 13,
          fontWeight: FontWeight.w800,
          decoration: TextDecoration.underline,
        ),
      ),
    );
  }
}

class _SetupDecor extends StatelessWidget {
  const _SetupDecor({
    required this.ambient,
    required this.stepAnim,
    required this.animations,
  });

  final Animation<double> ambient;
  final Animation<double> stepAnim;
  final bool animations;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final wide = width >= 900;
        final branchWidth = wide ? 360.0 : 236.0;
        final contentStart = width >= 760 ? (width - 680) / 2 : 20.0;
        final edge = wide
            ? math.max(contentStart - branchWidth + 34, -branchWidth * .25)
            : -branchWidth * .46;
        return RepaintBoundary(
          child: AnimatedBuilder(
            animation: Listenable.merge([ambient, stepAnim]),
            builder: (context, _) {
              final t = ambient.value;
              final wave = math.sin(t * math.pi * 2);
              final waveB = math.sin((t + .32) * math.pi * 2);
              final progress = stepAnim.value;

              double reveal(
                double start,
                double end, [
                Curve curve = Curves.easeOutCubic,
              ]) {
                if (!animations) return 1;
                final local = ((progress - start) / (end - start)).clamp(
                  0.0,
                  1.0,
                );
                return curve.transform(local);
              }

              final leftReveal = reveal(0, .78);
              final rightReveal = reveal(.12, .92);
              final topBloom = reveal(.2, .88, Curves.easeOutBack);
              final bottomBloom = reveal(.32, 1, Curves.easeOutBack);
              final sprigReveal = reveal(.42, 1);

              final leftBranch = Transform.rotate(
                angle:
                    (wide ? -.04 : .05) + wave * .022 - (1 - leftReveal) * .16,
                alignment: wide ? Alignment.bottomLeft : Alignment.bottomCenter,
                child: Transform.translate(
                  offset: wide
                      ? Offset(-(1 - leftReveal) * branchWidth * .35, 0)
                      : Offset(0, (1 - leftReveal) * 70),
                  child: Transform.scale(
                    scale: .8 + leftReveal * .2,
                    alignment:
                        wide ? Alignment.bottomLeft : Alignment.bottomCenter,
                    child: Image.asset(
                      'assets/brand/landing/branch-left.png',
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                ),
              );
              final rightBranch = Transform.rotate(
                angle: (wide ? .04 : -.05) -
                    waveB * .022 +
                    (1 - rightReveal) * .16,
                alignment: wide ? Alignment.topRight : Alignment.bottomCenter,
                child: Transform.translate(
                  offset: wide
                      ? Offset((1 - rightReveal) * branchWidth * .35, 0)
                      : Offset(0, (1 - rightReveal) * 70),
                  child: Transform.scale(
                    scale: .8 + rightReveal * .2,
                    alignment:
                        wide ? Alignment.topRight : Alignment.bottomCenter,
                    child: Image.asset(
                      'assets/brand/landing/branch-right.png',
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                ),
              );
              final topRose = Transform.rotate(
                angle:
                    (wide ? .06 : -.04) + waveB * .07 + (1 - topBloom) * -.35,
                alignment: Alignment.center,
                child: Transform.scale(
                  scale: topBloom * (.94 + wave * .05),
                  child: Image.asset(
                    'assets/brand/landing/rose-cluster.png',
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              );
              final bottomRose = Transform.rotate(
                angle:
                    (wide ? -.06 : .04) - wave * .07 + (1 - bottomBloom) * .35,
                alignment: Alignment.center,
                child: Transform.scale(
                  scale: bottomBloom * (.94 + waveB * .05),
                  child: Image.asset(
                    'assets/brand/landing/rose-cluster.png',
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              );

              return Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _PetalPainter(
                        t: animations ? t : .3,
                        color: palette.primary,
                        deepColor: palette.primaryDark,
                        scale: (width / 390).clamp(.85, 1.55),
                      ),
                    ),
                  ),
                  if (wide) ...[
                    Positioned(
                      left: edge,
                      top: 22,
                      width: branchWidth,
                      child: leftBranch,
                    ),
                    Positioned(
                      right: edge,
                      bottom: 14,
                      width: branchWidth,
                      child: rightBranch,
                    ),
                    Positioned(
                      right: 26,
                      top: 18,
                      width: 200,
                      child: topRose,
                    ),
                    Positioned(
                      left: 26,
                      bottom: 16,
                      width: 215,
                      child: bottomRose,
                    ),
                    Positioned(
                      left: edge + branchWidth * .6,
                      top: 270,
                      width: 92,
                      child: Transform.rotate(
                        angle: .18 + wave * .09 + (1 - sprigReveal) * .5,
                        child: Transform.scale(
                          scale: sprigReveal * (.9 + waveB * .06),
                          child: Image.asset(
                            'assets/brand/landing/rose-cluster.png',
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.high,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: edge + branchWidth * .55,
                      bottom: 250,
                      width: 104,
                      child: Transform.rotate(
                        angle: -.16 - waveB * .09 - (1 - sprigReveal) * .4,
                        child: Transform.scale(
                          scale: sprigReveal * (.9 + wave * .06),
                          child: Image.asset(
                            'assets/brand/landing/rose-cluster.png',
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.high,
                          ),
                        ),
                      ),
                    ),
                  ] else ...[
                    Positioned(
                      left: edge,
                      bottom: 2,
                      width: branchWidth,
                      child: leftBranch,
                    ),
                    Positioned(
                      right: edge,
                      bottom: 2,
                      width: branchWidth,
                      child: rightBranch,
                    ),
                    Positioned(
                      left: -16,
                      top: 42,
                      width: 112,
                      child: topRose,
                    ),
                    Positioned(
                      right: -14,
                      top: 42,
                      width: 112,
                      child: topRose,
                    ),
                  ],
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _PetalPainter extends CustomPainter {
  const _PetalPainter({
    required this.t,
    required this.color,
    required this.deepColor,
    required this.scale,
  });

  final double t;
  final Color color;
  final Color deepColor;
  final double scale;

  static const _petals = <({
    double x,
    double start,
    double phase,
    double size,
    double sway,
    double spin
  })>[
    (x: .08, start: .14, phase: .02, size: 8.0, sway: 22, spin: -.5),
    (x: .19, start: .63, phase: .27, size: 5.5, sway: 16, spin: .35),
    (x: .31, start: .38, phase: .61, size: 6.5, sway: 18, spin: -.25),
    (x: .46, start: .85, phase: .14, size: 5.0, sway: 14, spin: .4),
    (x: .57, start: .22, phase: .49, size: 7.0, sway: 20, spin: -.35),
    (x: .69, start: .71, phase: .82, size: 5.0, sway: 15, spin: .3),
    (x: .81, start: .47, phase: .33, size: 8.0, sway: 21, spin: -.45),
    (x: .92, start: .05, phase: .7, size: 6.0, sway: 17, spin: .25),
    (x: .13, start: .53, phase: .9, size: 5.0, sway: 16, spin: .5),
    (x: .74, start: .93, phase: .56, size: 5.5, sway: 18, spin: -.3),
    (x: .39, start: .29, phase: .18, size: 4.5, sway: 13, spin: .45),
    (x: .63, start: .58, phase: .44, size: 4.5, sway: 14, spin: -.55),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < _petals.length; i++) {
      final petal = _petals[i];
      final progress = (t + petal.phase) % 1.0;
      final y = size.height * 1.09 - progress * size.height * 1.22;
      if (y < -size.height * .08) continue;
      final drift =
          math.sin((progress * 2 + petal.start) * math.pi * 2) * petal.sway;
      final x = size.width * petal.x + drift;
      final angle =
          petal.spin + math.sin((progress + petal.start) * math.pi * 2) * .55;
      final base = i.isEven ? color : deepColor;
      final paint = Paint()
        ..color = base.withValues(alpha: i.isEven ? .24 : .17);
      final s = petal.size * scale;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      final path = Path()
        ..moveTo(0, -s)
        ..quadraticBezierTo(s * .95, -s * .25, 0, s)
        ..quadraticBezierTo(-s * .95, -s * .25, 0, -s)
        ..close();
      canvas.drawPath(path, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_PetalPainter oldDelegate) {
    return oldDelegate.t != t ||
        oldDelegate.color != color ||
        oldDelegate.deepColor != deepColor ||
        oldDelegate.scale != scale;
  }
}

class _SetupHeader extends StatelessWidget {
  const _SetupHeader({
    required this.first,
    required this.onBack,
    required this.onClose,
    required this.stepAnim,
    required this.animations,
  });

  final bool first;
  final VoidCallback onBack;
  final VoidCallback onClose;
  final Animation<double> stepAnim;
  final bool animations;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Row(
      children: [
        IconButton(
          onPressed: first ? onClose : onBack,
          tooltip: first ? 'Voltar ao início' : 'Voltar',
          style: IconButton.styleFrom(
            backgroundColor: palette.card,
            side: BorderSide(color: palette.border.withValues(alpha: .6)),
          ),
          icon: Icon(
            first ? FamilyIcons.close : FamilyIcons.chevronLeft,
            size: 20,
          ),
        ),
        Expanded(
          child: Center(
            child: AnimatedBuilder(
              animation: stepAnim,
              builder: (context, child) {
                final pulse = animations
                    ? math.sin(stepAnim.value * math.pi) * .045
                    : 0.0;
                return Transform.scale(
                  scale: 1 + pulse,
                  child: child,
                );
              },
              child: Semantics(
                image: true,
                label: 'Sião',
                child: Container(
                  width: 78,
                  height: 78,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: palette.card,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: palette.primary.withValues(alpha: .22),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: palette.primary.withValues(alpha: .14),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/brand/family-logo.png',
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 48),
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
      color: palette.card.withValues(alpha: .88),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Image.asset(
              'assets/brand/landing/rose-cluster.png',
              width: 62,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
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

class _HomeConfigPreview extends StatelessWidget {
  const _HomeConfigPreview({
    required this.color,
    required this.font,
    required this.scene,
    required this.palette,
  });

  final ThemePrimaryOption color;
  final AppFontChoice font;
  final HomeScene scene;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final display = font == AppFontChoice.logo
        ? GoogleFonts.cormorantGaramond
        : GoogleFonts.nunitoSans;
    final body = GoogleFonts.nunitoSans;
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: SizedBox(
        height: 178,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: Image.asset(
                scene.asset,
                key: ValueKey(scene),
                fit: BoxFit.cover,
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    palette.bgStart.withValues(alpha: .86),
                    palette.bgStart.withValues(alpha: .38),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Image.asset(
                        'assets/brand/family-logo.png',
                        width: 30,
                        height: 30,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Sião',
                        style: display(
                          color: color.color,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: palette.card.withValues(alpha: .9),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: color.color.withValues(alpha: .35),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: color.color.withValues(alpha: .15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            FamilyIcons.favoriteOutline,
                            color: color.color,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Nossa família',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: display(
                                  color: palette.foreground,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '8 anos de histórias',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: body(
                                  color: palette.muted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ColorChoice extends StatelessWidget {
  const _ColorChoice({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final ThemePrimaryOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Semantics(
      button: true,
      selected: selected,
      label: option.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 42,
                height: 42,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? palette.foreground : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: option.color,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                option.label,
                style: TextStyle(
                  color: selected ? palette.foreground : palette.muted,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FontChoice extends StatelessWidget {
  const _FontChoice({
    required this.title,
    required this.sample,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String sample;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Semantics(
      button: true,
      selected: selected,
      label: title,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected
                ? palette.primary.withValues(alpha: .08)
                : palette.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? palette.primary
                  : palette.border.withValues(alpha: .7),
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                sample,
                style: selected
                    ? (title == 'Clássica'
                        ? GoogleFonts.cormorantGaramond(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: palette.foreground,
                          )
                        : GoogleFonts.nunitoSans(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: palette.foreground,
                          ))
                    : (title == 'Clássica'
                        ? GoogleFonts.cormorantGaramond(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: palette.muted,
                          )
                        : GoogleFonts.nunitoSans(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: palette.muted,
                          )),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: TextStyle(
                  color: selected ? palette.primary : palette.muted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SceneChoice extends StatelessWidget {
  const _SceneChoice({
    required this.scene,
    required this.selected,
    required this.onTap,
  });

  final HomeScene scene;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Semantics(
      button: true,
      selected: selected,
      label: scene.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 96,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? palette.primary
                  : palette.border.withValues(alpha: .7),
              width: selected ? 2.2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(scene.asset, fit: BoxFit.cover),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: .55),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 10,
                right: 10,
                bottom: 8,
                child: Row(
                  children: [
                    Icon(scene.icon, color: Colors.white, size: 16),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        scene.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (selected)
                      const Icon(
                        FamilyIcons.checkCircle,
                        color: Colors.white,
                        size: 16,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 82,
            child: Text(
              label,
              style: TextStyle(
                color: palette.muted,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: palette.foreground,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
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
