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
    'famílias.';

const landingKeywords =
    'Sião, app SUD, Santos dos Últimos Dias, app de família, história familiar, '
    'memórias de família, convênio, templo, app religioso, família';

const landingPath = '/';

const heroKicker = 'Inspirado nos valores SUD. Aberto a todas as famílias.';

const heroTitle = 'Sua família não cabe em um grupo de mensagens.';

const heroLede =
    'Memórias, cartas, história familiar e rotina em um espaço privado. '
    'Nasceu dos valores SUD e acolhe todas as famílias.';

const heroPrimaryCta = 'Criar minha família';

const explanationKicker = 'O que é o Sião';
const explanationTitle = 'Tudo o que importa, em um só lugar.';
const explanationLede =
    'Memórias, história familiar e rotina em um espaço privado, sem feed e '
    'sem ruído.';

class LandingValue {
  const LandingValue(this.title, this.body);

  final String title;
  final String body;
}

const landingValues = [
  LandingValue(
    'Família',
    'Rotina, conversas e pequenos rituais do lar.',
  ),
  LandingValue(
    'História familiar',
    'Fotos, cartas e nomes para as próximas gerações.',
  ),
  LandingValue(
    'Convênio e templo',
    'Memórias e propósitos que acompanham a vida de convênio.',
  ),
  LandingValue(
    'Acolhimento',
    'Feito para famílias SUD, aberto a todas as famílias.',
  ),
];

const privacyTitle = 'Privado por família. Não é um feed.';
const privacyBody =
    'Cada família tem seu espaço, acessível por convite. Fotos e vídeos ficam '
    'em armazenamento privado, com acesso temporário.';
const privacyPoints = [
  'Um espaço isolado para cada família',
  'Entrada por convite e permissões por pessoa',
  'Sem feed público e sem exposição da rotina',
];

const inclusiveNote = 'Um app SUD, aberto a todas as famílias.';

const disclaimer =
    'O Sião é um projeto independente, sem vínculo ou endosso oficial da '
    'Igreja de Jesus Cristo dos Santos dos Últimos Dias.';

const faqKicker = 'Perguntas frequentes';
const faqTitle = 'O que costumam perguntar.';
const faqLede =
    'Se a sua dúvida não estiver aqui, é só criar o espaço da sua família.';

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
    'Responda ao questionário de criação da família: seu nome, o nome da '
        'família, os membros e a configuração da tela inicial. Leva menos de '
        'dois minutos.',
  ),
  LandingFaq(
    'Quanto custa?',
    'Há um plano Grátis para começar e planos mensal e anual para liberar todas '
        'as funções. Os valores atuais estão na seção de planos e dentro do app.',
  ),
];

const pricingKicker = 'Planos';
const pricingTitle = 'Comece grátis. Amplie quando fizer sentido.';
const pricingLede =
    'Comece no Grátis. Libere todas as funções quando fizer sentido.';

class LandingPlan {
  const LandingPlan({
    required this.name,
    required this.price,
    required this.cadence,
    required this.description,
    required this.features,
    this.highlighted = false,
  });

  final String name;
  final String price;
  final String cadence;
  final String description;
  final List<String> features;
  final bool highlighted;
}

const landingPlans = [
  LandingPlan(
    name: 'Grátis',
    price: r'R$ 0',
    cadence: 'para sempre',
    description: 'Comece sem pagar nada.',
    features: [
      'Funções essenciais',
      'Até 10 fotos',
      'Localização em tempo real',
    ],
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
  ),
];

const pricingNote = 'Valores atuais do app. Cancele quando quiser.';

const motivationKicker = 'A nossa motivação';
const motivationTitle = 'Nasceu do amor por Jade.';
const motivationBody =
    'O Sião nasceu do amor e da saudade da minha filha Jade. Depois da sua '
    'partida, senti que as memórias da nossa família precisavam de um lugar '
    'seguro para continuar vivendo — as fotos, as cartas, a história e os '
    'pequenos momentos que nos formaram. Que este espaço também ajude outras '
    'famílias a guardar o que é sagrado e a manter viva a memória de quem amam.';
const motivationCta = 'Ir até a flor';
const flowerCaption = 'Em memória de Jade';

const footerCopyright = '© 2026 Sião. Projeto independente.';

const androidDownloadUrl =
    'https://github.com/ferforastieri/siao/releases/latest/download/app-release.apk';
const releasesUrl = 'https://github.com/ferforastieri/siao/releases/latest';
