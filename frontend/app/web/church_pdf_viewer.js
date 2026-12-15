import * as pdfjsLib from '/pdfjs/pdf.min.mjs';

pdfjsLib.GlobalWorkerOptions.workerSrc = '/pdfjs/pdf.worker.min.mjs';

const statusEl = document.getElementById('status');
const pagesEl = document.getElementById('pages');
const errorBox = document.getElementById('error-box');

function showError(message) {
  statusEl.textContent = 'Não foi possível abrir o PDF';
  errorBox.style.display = 'block';
  errorBox.textContent = message;
}

function load() {
  const params = new URLSearchParams(window.location.search);
  const fileUrl = (params.get('url') || '').trim();
  if (!fileUrl) {
    showError('Endereço do arquivo não informado.');
    return;
  }
  const src = '/api/church/pdf?url=' + encodeURIComponent(fileUrl);
  let resizeTimer = null;

  const loadingTask = pdfjsLib.getDocument({
    url: src,
    withCredentials: true,
    standardFontDataUrl: '/pdfjs/standard_fonts/',
  });

  loadingTask.onProgress = ({ loaded, total }) => {
    if (total > 0) {
      const percent = Math.min(100, Math.round((loaded / total) * 100));
      statusEl.textContent = `Carregando PDF… ${percent}%`;
    } else {
      statusEl.textContent = 'Carregando PDF…';
    }
  };

  const containers = [];
  let pdfDoc = null;

  async function renderPage(container) {
    if (!pdfDoc) return;
    const state = container.dataset.state;
    if (state === 'rendering' || state === 'rendered' || state === 'error') {
      return;
    }
    container.dataset.state = 'rendering';
    try {
      const pageNumber = Number(container.dataset.page);
      const page = await pdfDoc.getPage(pageNumber);
      const baseViewport = page.getViewport({ scale: 1 });
      const available = Math.min(
        Math.max(container.clientWidth || window.innerWidth - 16, 260),
        920,
      );
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      const viewport = page.getViewport({
        scale: (available / baseViewport.width) * dpr,
      });
      const canvas = document.createElement('canvas');
      canvas.width = Math.max(1, Math.floor(viewport.width));
      canvas.height = Math.max(1, Math.floor(viewport.height));
      const ctx = canvas.getContext('2d', { alpha: false });
      await page.render({ canvasContext: ctx, viewport }).promise;
      if (container.dataset.state !== 'rendering') return;
      container.replaceChildren(canvas);
      container.dataset.state = 'rendered';
    } catch (_) {
      container.dataset.state = 'error';
      container.dataset.label = `Página ${container.dataset.page} indisponível`;
    }
  }

  function releasePage(container) {
    const state = container.dataset.state;
    if (state === 'rendered' || state === 'error') {
      container.dataset.state = 'idle';
      container.replaceChildren();
    }
  }

  const renderObserver = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        if (entry.isIntersecting) renderPage(entry.target);
      }
    },
    { rootMargin: '700px 0px' },
  );

  const cleanupObserver = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        if (!entry.isIntersecting) releasePage(entry.target);
      }
    },
    { rootMargin: '1800px 0px' },
  );

  loadingTask.promise
    .then(async (pdf) => {
      pdfDoc = pdf;
      statusEl.textContent =
        pdf.numPages === 1
          ? '1 página'
          : `${pdf.numPages} páginas`;
      const firstPage = await pdf.getPage(1);
      const base = firstPage.getViewport({ scale: 1 });
      const aspectRatio = base.width / base.height;
      for (let number = 1; number <= pdf.numPages; number += 1) {
        const container = document.createElement('div');
        container.className = 'page';
        container.dataset.page = String(number);
        container.dataset.label = `Página ${number}`;
        container.dataset.state = 'idle';
        container.style.aspectRatio = String(aspectRatio);
        pagesEl.appendChild(container);
        containers.push(container);
        renderObserver.observe(container);
        cleanupObserver.observe(container);
      }

      window.addEventListener('resize', () => {
        window.clearTimeout(resizeTimer);
        resizeTimer = window.setTimeout(() => {
          for (const container of containers) {
            releasePage(container);
            const rect = container.getBoundingClientRect();
            if (rect.bottom > -700 && rect.top < window.innerHeight + 700) {
              renderPage(container);
            }
          }
        }, 220);
      });
    })
    .catch((error) => {
      showError(
        error && error.message
          ? `Não foi possível carregar o arquivo (${error.message}).`
          : 'Não foi possível carregar o arquivo.',
      );
    });
}

load();
