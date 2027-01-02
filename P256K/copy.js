// copy.js: makes [data-copy] buttons work. Proposed location: Resources/21-dev/static/copy.js,
// loaded once by the page template with a deferred script tag whose src is /static/copy.js.
// Allowed by the site's existing security header (script-src 'self'); no header change needed.
// Without this file the buttons stay hidden and visitors select the text by clicking it.
(() => {
  if (!navigator.clipboard || !window.isSecureContext) return;
  const buttons = document.querySelectorAll('button[data-copy]');
  if (!buttons.length) return;
  document.documentElement.dataset.copy = 'ready'; // hides the "click to select" hints
  for (const button of buttons) {
    const source = document.getElementById(button.dataset.copy);
    if (!source) continue;
    const status = button.parentElement.querySelector('[role="status"]');
    let timer;
    button.hidden = false;
    button.addEventListener('click', async () => {
      let state = 'copied';
      try {
        await navigator.clipboard.writeText(source.textContent.replace(/\n+$/, ''));
      } catch {
        state = 'failed';
      }
      button.dataset.state = state;
      if (status) status.textContent = state === 'copied' ? 'Copied' : 'Copy failed. Select the text and copy it yourself.';
      clearTimeout(timer);
      timer = setTimeout(() => {
        delete button.dataset.state;
        if (status) status.textContent = '';
      }, 2000);
    });
  }
})();
