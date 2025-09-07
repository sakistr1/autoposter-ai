(function () {
  // ΜΗΝ τρέχει στη σελίδα /history.html (εκεί θέλουμε να φαίνεται)
  var p = (location.pathname || '').toLowerCase();
  if (p.endsWith('/history.html') || p === '/history.html') return;

  const SELECTORS = [
    '#history-strip', '.history-strip', '[data-history-strip]',
    '#history-grid', '[data-history-grid]',
    '.history-thumbs', '.history-row', '.history-holder',
    '.recent-strip', '#recent-strip',
    '#preview-history', '.preview-history',
    '#history', '.history'
  ];

  function nuke() {
    SELECTORS.forEach(sel => {
      document.querySelectorAll(sel).forEach(el => {
        el.remove(); // εξαφάνισε εντελώς
      });
    });
  }

  // 1η καθαριότητα
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', nuke, { once: true });
  } else {
    nuke();
  }

  // Παρακολούθηση για μελλοντικά injects
  const mo = new MutationObserver(nuke);
  mo.observe(document.documentElement, { childList: true, subtree: true });
})();
