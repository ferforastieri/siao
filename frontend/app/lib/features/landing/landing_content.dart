/// Public copy of the landing page.
///
/// This file is intentionally pure Dart (no Flutter imports) so the same
/// strings can feed the Flutter page and the static HTML generated at build
/// time by `tool/prerender.dart`.
library;

const landingTitle = 'Sião — memórias, história e fé da sua família';

const landingDescription =
    'App independente inspirado nos valores SUD para guardar memórias, '
    'história familiar e rotina em um espaço privado. Acolhe todas as '
    'famílias que cuidam do que é sagrado.';

const landingKeywords =
    'Sião, app SUD, Santos dos Últimos Dias, app de família, história familiar, '
    'memórias de família, convênio, templo, app religioso, família';

const landingPath = '/';

const heroKicker = 'Inspirado nos valores SUD. Aberto a todas as famílias.';

const heroTitle = 'Sua família não cabe em um grupo de mensagens.';

const heroLede =
    'O Sião reúne memórias, cartas, história familiar e a rotina de casa em um '
    'espaço privado. Nasceu dos valores de família, convênio e templo — e '
    'acolhe qualquer família que queira guardar o que é sagrado no cotidiano.';

const heroPrimaryCta = 'Criar minha família';
const heroSecondaryCta = 'Ver como funciona';

const heroChips = [
  'Privado por família',
  'Sem anúncios',
  'Web e Android',
];

const heroNote =
    'Projeto independente, sem vínculo ou endosso oficial da Igreja de Jesus '
    'Cristo dos Santos dos Últimos Dias.';

const explanationKicker = 'O que é o Sião';
const explanationTitle = 'Uma casa digital para o que a família guarda e vive.';
const explanationLede =
    'Menos ruído, mais presença. O Sião é um app independente para famílias '
    'que querem guardar memórias, organizar a rotina e conversar em um espaço '
    'só delas.';

class LandingValue {
  const LandingValue(this.title, this.body);

  final String title;
  final String body;
}

const landingValues = [
  LandingValue(
    'Família',
    'A rotina, as conversas e os pequenos rituais que fortalecem o lar.',
  ),
  LandingValue(
    'História familiar',
    'Fotos, cartas e nomes organizados para a próxima geração encontrar o '
        'caminho de volta.',
  ),
  LandingValue(
    'Convênio e templo',
    'Um lugar para guardar as memórias e os propósitos que acompanham a vida '
        'de convênio.',
  ),
  LandingValue(
    'Acolhimento',
    'Feito com o coração no público SUD e aberto a qualquer família que se '
        'identifique com esses valores.',
  ),
];

const privacyTitle = 'Privado por família. Não é um feed.';
const privacyBody =
    'Cada família tem seu próprio espaço, acessível por convite. Fotos e '
    'vídeos ficam em armazenamento privado, com links temporários. A '
    'intimidade de vocês não vira conteúdo público.';
const privacyPoints = [
  'Um espaço isolado para cada família',
  'Entrada por convite e permissões por pessoa',
  'Mídia com acesso temporário e assinado',
  'Sem feed público e sem exposição da rotina',
];

const inclusiveNote =
    'Um app SUD, mas não só para SUD: se os valores de família, história e '
    'cuidado com o sagrado falam com você, o Sião é para a sua família.';

const disclaimer =
    'O Sião é um projeto independente, sem vínculo ou endosso oficial da '
    'Igreja de Jesus Cristo dos Santos dos Últimos Dias.';

const faqKicker = 'Perguntas frequentes';
const faqTitle = 'O que costumam perguntar.';
const faqLede =
    'Se a sua dúvida não estiver aqui, crie o espaço da sua família e conheça '
    'o Sião por dentro.';

class LandingFaq {
  const LandingFaq(this.question, this.answer);

  final String question;
  final String answer;
}

const landingFaq = [
  LandingFaq(
    'O que é o Sião?',
    'É um app para a família guardar memórias, organizar a rotina e conversar '
        'em um espaço privado. Fotos, cartas, listas, chat, localização, '
        'músicas e jogos ficam no mesmo lugar.',
  ),
  LandingFaq(
    'O Sião é oficial da Igreja?',
    'Não. O Sião é um projeto independente, sem vínculo ou endosso oficial da '
        'Igreja de Jesus Cristo dos Santos dos Últimos Dias.',
  ),
  LandingFaq(
    'É só para famílias SUD?',
    'O Sião nasceu para famílias Santos dos Últimos Dias, com valores de '
        'família, história familiar, convênio e templo. Qualquer família que se '
        'identifique com esses valores é bem-vinda.',
  ),
  LandingFaq(
    'Onde ficam as fotos e as memórias?',
    'Em armazenamento privado. Cada família vê apenas o próprio espaço, e o '
        'acesso à mídia usa links temporários. Não existe feed público.',
  ),
  LandingFaq(
    'Preciso instalar algo?',
    'Não. O Sião funciona no navegador e também tem aplicativo para Android. '
        'Os dois usam a mesma conta e o mesmo espaço da família.',
  ),
  LandingFaq(
    'Como funcionam os convites?',
    'Cada família tem seu próprio espaço. Você convida as pessoas por e-mail e '
        'define o que cada uma pode acessar. Quem entra por convite encontra a '
        'família já organizada.',
  ),
  LandingFaq(
    'Como começo?',
    'Crie sua conta, dê um nome à família, diga quantas pessoas fazem parte e '
        'convide quem quiser. O onboarding leva menos de um minuto; depois você '
        'ajusta tudo no espaço da família.',
  ),
  LandingFaq(
    'Quanto custa?',
    'Há um plano Free para começar e planos mensal e anual para liberar todas '
        'as funções. Os valores atuais estão na seção de planos e dentro do app.',
  ),
];

const pricingKicker = 'Planos';
const pricingTitle = 'Comece grátis. Amplie quando fizer sentido.';
const pricingLede =
    'O plano Free cobre o essencial. Os planos mensal e anual liberam todas as '
    'funções e as fotos sem limite.';

class LandingPlan {
  const LandingPlan({
    required this.name,
    required this.price,
    required this.cadence,
    required this.description,
    required this.features,
    required this.cta,
    this.highlighted = false,
  });

  final String name;
  final String price;
  final String cadence;
  final String description;
  final List<String> features;
  final String cta;
  final bool highlighted;
}

const landingPlans = [
  LandingPlan(
    name: 'Free',
    price: r'R$ 0',
    cadence: 'para sempre',
    description: 'Comece sem pagar nada.',
    features: [
      'Funções essenciais',
      'Até 10 fotos',
      'Localização em tempo real',
    ],
    cta: 'Começar grátis',
  ),
  LandingPlan(
    name: 'Mensal',
    price: r'R$ 30,00',
    cadence: 'por mês',
    description: 'Para viver o Sião sem limites.',
    features: [
      'Todas as funções liberadas',
      'Fotos sem limite',
      'Cancele quando quiser',
    ],
    cta: 'Criar conta e assinar',
    highlighted: true,
  ),
  LandingPlan(
    name: 'Anual',
    price: r'R$ 300,00',
    cadence: 'por ano',
    description: 'A melhor escolha para a família.',
    features: [
      'Todas as funções liberadas',
      'Fotos sem limite',
      'Melhor custo-benefício',
    ],
    cta: 'Criar conta e assinar',
  ),
];

const pricingNote = 'Planos e valores atuais do app. Cancele quando quiser.';

const finalKicker = 'Comece pela sua família';
const finalTitle = 'O lugar de vocês já tem nome.';
const finalLede =
    'Crie o espaço da sua família ou abra o Sião para continuar de onde parou.';
const finalNote =
    'Um app independente, feito para famílias que guardam memórias e fé.';

const footerTagline = 'Memórias, história e fé em um espaço privado.';
const footerCopyright = '© 2026 Sião. Projeto independente.';

const androidDownloadUrl =
    'https://github.com/ferforastieri/siao/releases/latest/download/app-release.apk';
const releasesUrl = 'https://github.com/ferforastieri/siao/releases/latest';
