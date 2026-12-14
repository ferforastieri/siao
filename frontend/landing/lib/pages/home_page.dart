import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../components/seo_head.dart';
import '../components/site_shell.dart';
import '../site_config.dart';

const _androidDownloadUrl =
    'https://github.com/ferforastieri/siao/releases/latest/download/app-release.apk';
const _releasesUrl = 'https://github.com/ferforastieri/siao/releases/latest';

const _title = 'Sião, app de família para Santos dos Últimos Dias';
const _description =
    'App religioso independente para famílias SUD guardarem memórias, história familiar e rotina. Um espaço privado inspirado em família, convênio e templo.';
const _keywords =
    'Sião, app SUD, Santos dos Últimos Dias, app de família SUD, história familiar, família, convênio, templo, memórias de família, app religioso';

class HomePage extends StatelessComponent {
  const HomePage({super.key});

  @override
  Component build(BuildContext context) => SiteShell(
    child: div([
      SeoHead(
        title: _title,
        description: _description,
        keywords: _keywords,
        path: '/',
        jsonLd: {
          '@context': 'https://schema.org',
          '@graph': [
            {
              '@type': 'Organization',
              '@id': '$siteUrl/#organization',
              'name': 'Sião',
              'url': '$siteUrl/',
              'logo': '$siteUrl/assets/family-logo.png',
              'description':
                  'Projeto independente de um app religioso para famílias Santos dos Últimos Dias.',
              'areaServed': 'BR',
              'knowsLanguage': 'pt-BR',
            },
            {
              '@type': 'SoftwareApplication',
              '@id': '$siteUrl/#app',
              'name': 'Sião',
              'url': '$siteUrl/',
              'applicationCategory': 'LifestyleApplication',
              'operatingSystem': 'Web, Android',
              'inLanguage': 'pt-BR',
              'description': _description,
              'downloadUrl': _androidDownloadUrl,
              'isAccessibleForFree': true,
              'publisher': {'@id': '$siteUrl/#organization'},
              'featureList': [
                'Memórias em fotos e vídeos',
                'Cartas e história da família',
                'Listas e rotina compartilhada',
                'Chat da família',
                'Localização com alertas de chegada e saída',
                'Músicas e jogos em família',
              ],
              'offers': {
                '@type': 'Offer',
                'price': '0',
                'priceCurrency': 'BRL',
                'description': 'Plano Free',
              },
            },
          ],
        },
      ),
      _hero(),
      _sprigDivider(),
      _sudSection(),
      _sprigDivider(),
      _featuresSection(),
      _sprigDivider(),
      _plansSection(),
      _faqSection(),
      _finalCta(),
    ]),
  );

  Component _hero() => section(classes: 'hero', id: 'inicio', [
    div(classes: 'hero-inner', [
      img(
        src: '/assets/brand/sprig.png',
        width: 150,
        height: 140,
        alt: '',
        loading: MediaLoading.lazy,
        attributes: const {'decoding': 'async'},
        classes: 'hero-sprig',
      ),
      p(classes: 'kicker', [
        .text('Um app para famílias Santos dos Últimos Dias'),
      ]),
      h1([.text('A memória da sua família, guardada com reverência.')]),
      p(classes: 'hero-lede', [
        .text(
          'O Sião é um app religioso independente para famílias SUD reunirem fotos, cartas, história familiar e a rotina de casa em um espaço privado.',
        ),
      ]),
      div(classes: 'actions', [
        a(href: appHome, classes: 'ds-button ds-button-primary', [
          .text('Criar nosso espaço'),
        ]),
        a(href: '#recursos', classes: 'ds-button ds-button-ghost', [
          .text('Ver o que cabe aqui'),
        ]),
      ]),
      p(classes: 'hero-note', [
        .text(
          'Família, história familiar, convênio e templo no centro. Projeto independente, sem vínculo ou endosso oficial da Igreja.',
        ),
      ]),
      p(classes: 'hero-login', [
        .text('Já tem uma conta? '),
        a(href: appHome, [.text('Entrar no Sião')]),
      ]),
    ]),
  ]);

  Component _sudSection() => section(classes: 'band', id: 'para-familias-sud', [
    div(classes: 'section', [
      div(classes: 'section-head', [
        div([
          p(classes: 'kicker', [.text('Público e propósito')]),
          h2([.text('Feito para famílias SUD, com a família no centro.')]),
        ]),
        p(classes: 'section-lede', [
          .text(
            'O Sião é um app religioso pensado para Santos dos Últimos Dias. Reunimos memórias, história familiar e rotina em um espaço privado, inspirado nos valores de família, convênio e templo.',
          ),
        ]),
      ]),
      div(classes: 'value-grid', [
        _value(
          'Família',
          'A rotina, as conversas e os pequenos rituais que fortalecem o lar.',
        ),
        _value(
          'História familiar',
          'Fotos, cartas e nomes organizados para a próxima geração encontrar o caminho de volta.',
        ),
        _value(
          'Convênio e templo',
          'Um lugar para guardar as memórias e os propósitos que acompanham a vida de convênio.',
        ),
        _value(
          'Privacidade por família',
          'Cada família tem seu espaço isolado, com entrada por convite. Sem feed público, a intimidade de vocês não vira conteúdo.',
        ),
      ]),
      div(classes: 'disclaimer', [
        strong([.text('Um projeto independente. ')]),
        .text(
          'O Sião não é afiliado, endossado ou operado pela Igreja de Jesus Cristo dos Santos dos Últimos Dias.',
        ),
      ]),
    ]),
  ]);

  Component _featuresSection() => section(classes: 'section', id: 'recursos', [
    div(classes: 'section-head', [
      div([
        p(classes: 'kicker', [.text('O que cabe no Sião')]),
        h2([.text('Uma casa digital para a vida real da família.')]),
      ]),
      p(classes: 'section-lede', [
        .text(
          'Menos ruído, mais presença. O Sião reúne o que a família guarda, organiza e vive junta, sem transformar a intimidade de vocês em conteúdo público.',
        ),
      ]),
    ]),
    div(classes: 'feature-grid', [
      _feature(
        'Memórias em fotos e vídeos',
        'Álbuns privados para os momentos que vocês não querem perder.',
      ),
      _feature(
        'Cartas e história da família',
        'Notas, cartas e capítulos para guardar a voz de cada geração.',
      ),
      _feature(
        'Rotina e conversa',
        'Listas, lembretes e o chat da família no mesmo lugar, sem virar mais um grupo perdido no celular.',
      ),
      _feature(
        'Presença e localização',
        'Compartilhe onde está, celebre chegadas e avise quando precisar, com cuidado e permissão.',
      ),
    ]),
  ]);

  Component _plansSection() => section(classes: 'section', id: 'planos', [
    div(classes: 'section-head', [
      div([
        p(classes: 'kicker', [.text('Planos')]),
        h2([.text('Comece grátis. Amplie quando fizer sentido.')]),
      ]),
      p(classes: 'section-lede', [
        .text(
          'O plano Free cobre o essencial. Os planos mensal e anual liberam todas as funções e as fotos sem limite.',
        ),
      ]),
    ]),
    div(classes: 'plans', [
      _plan('Free', 'R\$ 0', 'para sempre', const [
        'Funções essenciais',
        'Até 10 fotos',
        'Localização em tempo real',
      ], 'Começar grátis'),
      _plan(
        'Mensal',
        'R\$ 30,00',
        'por mês',
        const [
          'Todas as funções liberadas',
          'Fotos sem limite',
          'Cancele quando quiser',
        ],
        'Criar conta e assinar',
        featured: true,
      ),
      _plan('Anual', 'R\$ 300,00', 'por ano', const [
        'Todas as funções liberadas',
        'Fotos sem limite',
        'Melhor custo-benefício',
      ], 'Criar conta e assinar'),
    ]),
    p(classes: 'plan-note', [
      .text('Planos e valores atuais do app. '),
      a(href: appHome, [.text('Confira no Sião')]),
      .text('.'),
    ]),
  ]);

  Component _faqSection() => section(classes: 'section', id: 'faq', [
    div(classes: 'section-head', [
      div([
        p(classes: 'kicker', [.text('Dúvidas')]),
        h2([.text('O que costumam perguntar.')]),
      ]),
      p(classes: 'section-lede', [
        .text(
          'Se a sua dúvida não estiver aqui, abra o app para conhecer o espaço da sua família.',
        ),
      ]),
    ]),
    div(classes: 'ds-card faq-card', [
      div(classes: 'faq-list', [
        _faq(
          'O que é o Sião?',
          'É um app para a família guardar memórias, organizar a rotina e conversar em um espaço privado. Fotos, cartas, listas, chat, localização, músicas e jogos ficam no mesmo lugar.',
        ),
        _faq(
          'O Sião é oficial da Igreja?',
          'Não. O Sião é um projeto independente, sem vínculo ou endosso oficial da Igreja de Jesus Cristo dos Santos dos Últimos Dias.',
        ),
        _faq(
          'É só para famílias SUD?',
          'O foco é o público SUD, com valores de família, história familiar, convênio e templo. Qualquer família que se identifique com esses valores pode usar.',
        ),
        _faq(
          'Onde ficam as fotos e as memórias?',
          'Em armazenamento privado. Cada família vê apenas o próprio espaço, e o acesso à mídia usa links temporários. Não existe feed público.',
        ),
        _faq(
          'Preciso instalar algo?',
          'Não. O Sião funciona no navegador e também tem aplicativo para Android. Os dois usam a mesma conta e o mesmo espaço da família.',
        ),
        _faq(
          'Como recebo uma versão nova do app?',
          'Ao abrir, o Sião consulta a última versão publicada no GitHub. Se houver uma mais nova, aparece um aviso curto com o link para baixar, uma vez por versão.',
        ),
        _faq(
          'Quanto custa?',
          'Há um plano Free e planos mensal e anual. Os valores atuais estão na seção de planos e dentro do app.',
        ),
      ]),
    ]),
  ]);

  Component _finalCta() => section(classes: 'section final-section', [
    div(classes: 'ds-card final-cta', [
      img(
        src: '/assets/brand/sprig.png',
        width: 150,
        height: 140,
        alt: '',
        loading: MediaLoading.lazy,
        attributes: const {'decoding': 'async'},
        classes: 'final-sprig',
      ),
      div(classes: 'final-copy', [
        p(classes: 'kicker', [.text('Comece pela sua família')]),
        h2([.text('O lugar de vocês já tem nome.')]),
        p([
          .text(
            'Crie o espaço da sua família ou abra o app para continuar de onde parou.',
          ),
        ]),
        div(classes: 'actions', [
          a(href: appHome, classes: 'ds-button ds-button-primary', [
            .text('Criar nosso espaço'),
          ]),
          a(href: _androidDownloadUrl, classes: 'ds-button ds-button-ghost', [
            .text('Baixar para Android'),
          ]),
        ]),
        p(classes: 'final-note', [
          .text(
            'App religioso independente para famílias Santos dos Últimos Dias. ',
          ),
          a(href: _releasesUrl, [.text('Ver versões')]),
        ]),
      ]),
    ]),
  ]);

  Component _value(String title, String body) =>
      article(classes: 'ds-card value-card', [
        h3([.text(title)]),
        p([.text(body)]),
      ]);

  Component _feature(String title, String body) =>
      article(classes: 'ds-card feature-card', [
        h3([.text(title)]),
        p([.text(body)]),
      ]);

  Component _plan(
    String title,
    String price,
    String cadence,
    List<String> features,
    String action, {
    bool featured = false,
  }) => article(classes: 'ds-card plan${featured ? ' plan-featured' : ''}', [
    if (featured)
      span(classes: 'ds-chip plan-badge', [.text('Mais escolhido')]),
    h3([.text(title)]),
    p(classes: 'plan-price', [
      strong([.text(price)]),
      span([.text(' $cadence')]),
    ]),
    ul(classes: 'plan-list', [
      for (final feature in features) li([.text(feature)]),
    ]),
    a(href: appHome, classes: 'ds-button ds-button-primary', [.text(action)]),
  ]);

  Component _faq(String question, String answer) => details([
    summary([.text(question)]),
    p([.text(answer)]),
  ]);

  Component _sprigDivider() => div(
    classes: 'sprig-divider',
    attributes: const {'aria-hidden': 'true'},
    [
      img(
        src: '/assets/brand/sprig.png',
        width: 150,
        height: 140,
        alt: '',
        loading: MediaLoading.lazy,
        attributes: const {'decoding': 'async'},
        classes: 'sprig-img',
      ),
    ],
  );
}
