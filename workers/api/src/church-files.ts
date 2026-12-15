export interface ChurchFile {
  id: string;
  title: string;
  description: string;
  category: string;
  type: 'pdf' | 'link';
  url: string;
  sizeLabel?: string;
}

export interface ChurchFileCategory {
  id: string;
  label: string;
}

/**
 * Curadoria de materiais oficiais publicados pela Igreja em português.
 * Os arquivos são abertos diretamente no domínio oficial da Igreja; nada é
 * copiado ou hospedado pelo Sião.
 */
export const churchFileCategories: ChurchFileCategory[] = [
  { id: 'escrituras', label: 'Escrituras' },
  { id: 'estudo', label: 'Estudo' },
  { id: 'familia', label: 'Família e juventude' },
  { id: 'revistas', label: 'Revistas e conferências' },
];

export const churchFiles: ChurchFile[] = [
  {
    id: 'livro-de-mormon',
    title: 'O Livro de Mórmon',
    description: 'Outro Testamento de Jesus Cristo, em PDF.',
    category: 'escrituras',
    type: 'pdf',
    url: 'https://www.churchofjesuschrist.org/bc/content/shared/content/portuguese/pdf/language-materials/59012_por.pdf',
    sizeLabel: '6,8 MB',
  },
  {
    id: 'doutrina-e-convenios',
    title: 'Doutrina e Convênios',
    description: 'Revelações e traduções para os últimos dias, em PDF.',
    category: 'escrituras',
    type: 'pdf',
    url: 'https://www.churchofjesuschrist.org/bc/content/shared/content/portuguese/pdf/language-materials/33569_por.pdf',
    sizeLabel: '1,8 MB',
  },
  {
    id: 'escrituras-online',
    title: 'Escrituras online',
    description:
      'Leia a Bíblia, o Livro de Mórmon, Doutrina e Convênios e a Pérola de Grande Valor no site da Igreja.',
    category: 'escrituras',
    type: 'link',
    url: 'https://www.churchofjesuschrist.org/study/scriptures?lang=por',
  },
  {
    id: 'vem-e-segue-me-2026',
    title: 'Vem, e Segue-Me — Velho Testamento 2026',
    description: 'Manual de estudo para uso em casa e na igreja, em PDF.',
    category: 'estudo',
    type: 'pdf',
    url: 'https://assets.churchofjesuschrist.org/72/nq/72nq3dq17qhwdj13f0nfc7wd8fhao3vwey98133t/2026_come_follow_me_for_home_and_church_old_testament.pdf',
    sizeLabel: '52,6 MB',
  },
  {
    id: 'vem-e-segue-me-2027',
    title: 'Vem, e Segue-Me — Novo Testamento 2027',
    description: 'Manual de estudo do próximo ano no site da Igreja.',
    category: 'estudo',
    type: 'link',
    url: 'https://www.churchofjesuschrist.org/study/manual/come-follow-me-for-home-and-church-new-testament-2027?lang=por',
  },
  {
    id: 'pregar-meu-evangelho',
    title: 'Pregar Meu Evangelho',
    description: 'Guia para a obra missionária, em PDF.',
    category: 'estudo',
    type: 'pdf',
    url: 'https://assets.churchofjesuschrist.org/ocriwjtbsk28ogmem4avpwy1ttd4hfydlgerew7q.pdf',
    sizeLabel: '6,5 MB',
  },
  {
    id: 'manual-geral',
    title: 'Manual Geral',
    description:
      'Manual Geral: Servir em A Igreja de Jesus Cristo dos Santos dos Últimos Dias.',
    category: 'estudo',
    type: 'link',
    url: 'https://www.churchofjesuschrist.org/study/manual/general-handbook?lang=por',
  },
  {
    id: 'familia-proclamacao',
    title: 'A Família: Proclamação ao Mundo',
    description:
      'Declaração da Primeira Presidência e do Quórum dos Doze Apóstolos sobre a família.',
    category: 'familia',
    type: 'pdf',
    url: 'https://www.churchofjesuschrist.org/bc/content/shared/content/portuguese/pdf/language-materials/35602_por.pdf',
    sizeLabel: '92 KB',
  },
  {
    id: 'guia-da-familia',
    title: 'Guia da Família',
    description: 'Guia para fortalecer o ensino do evangelho no lar.',
    category: 'familia',
    type: 'pdf',
    url: 'https://www.churchofjesuschrist.org/bc/content/shared/content/portuguese/pdf/language-materials/31180_por.pdf',
    sizeLabel: '360 KB',
  },
  {
    id: 'forca-dos-jovens',
    title: 'Força dos Jovens',
    description: 'Um guia para fazer escolhas.',
    category: 'familia',
    type: 'pdf',
    url: 'https://assets.churchofjesuschrist.org/32/77/327765854bdb11edbec8eeeeac1ea52541edb614/for_the_strength_of_youth_pamphlet_2021_revision.pdf',
    sizeLabel: '8,2 MB',
  },
  {
    id: 'testemunho-joseph-smith',
    title: 'O Testemunho do Profeta Joseph Smith',
    description:
      'O testemunho de Joseph Smith e os primeiros princípios do evangelho.',
    category: 'familia',
    type: 'pdf',
    url: 'https://www.churchofjesuschrist.org/bc/content/shared/content/portuguese/pdf/language-materials/32667_por.pdf',
    sizeLabel: '546 KB',
  },
  {
    id: 'restauracao-do-evangelho',
    title: 'A Restauração do Evangelho de Jesus Cristo',
    description: 'Mensagem sobre a Restauração do evangelho, em PDF.',
    category: 'familia',
    type: 'pdf',
    url: 'https://www.churchofjesuschrist.org/bc/content/shared/content/portuguese/pdf/language-materials/01100_por.pdf',
    sizeLabel: '1,8 MB',
  },
  {
    id: 'liahona-atual',
    title: 'A Liahona — edição atual',
    description: 'Revista oficial da Igreja em português.',
    category: 'revistas',
    type: 'link',
    url: 'https://www.churchofjesuschrist.org/study/magazines/liahona?lang=por',
  },
  {
    id: 'conferencia-geral',
    title: 'Conferência Geral',
    description: 'Discursos das conferências gerais no site da Igreja.',
    category: 'revistas',
    type: 'link',
    url: 'https://www.churchofjesuschrist.org/study/general-conference?lang=por',
  },
  {
    id: 'liahona-novembro-2025',
    title: 'A Liahona — Novembro de 2025',
    description:
      'Edição com os discursos da Conferência Geral de Outubro de 2025, em PDF.',
    category: 'revistas',
    type: 'pdf',
    url: 'https://assets.churchofjesuschrist.org/f8/as/f8asjst6j5onebrx4umqezanzv8qhbdamkbvjzmv/2025_11_november_liahona_magazine.pdf',
    sizeLabel: '1,9 MB',
  },
];
