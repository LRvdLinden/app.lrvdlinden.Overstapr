// Overstapr — site.js (geen externe afhankelijkheden)
(() => {
  document.documentElement.classList.remove('no-js');
  const reduce = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  // Nav: rand bij scrollen + mobiel menu
  const nav = document.querySelector('.nav');
  const onScroll = () => nav && nav.classList.toggle('scrolled', window.scrollY > 8);
  onScroll();
  window.addEventListener('scroll', onScroll, { passive: true });

  const btn = document.querySelector('.menu-btn');
  const menu = document.getElementById('menu');
  if (btn && menu) {
    btn.addEventListener('click', () => {
      const open = menu.classList.toggle('open');
      btn.setAttribute('aria-expanded', String(open));
    });
    menu.querySelectorAll('a').forEach((a) => a.addEventListener('click', () => {
      menu.classList.remove('open');
      btn.setAttribute('aria-expanded', 'false');
    }));
  }

  // Tellende bedragen: <span data-count="374.5" data-decimals="2" data-prefix="€ ">
  const fmt = (v, d) => v.toLocaleString('nl-NL', { minimumFractionDigits: d, maximumFractionDigits: d });
  const countUp = (el) => {
    const target = parseFloat(el.dataset.count);
    const d = parseInt(el.dataset.decimals || '0', 10);
    const pre = el.dataset.prefix || '';
    const suf = el.dataset.suffix || '';
    if (reduce) { el.textContent = pre + fmt(target, d) + suf; return; }
    const dur = 1400;
    const t0 = performance.now();
    const tick = (t) => {
      const p = Math.min(1, (t - t0) / dur);
      const e = 1 - Math.pow(1 - p, 3);
      el.textContent = pre + fmt(target * e, d) + suf;
      if (p < 1) requestAnimationFrame(tick);
    };
    requestAnimationFrame(tick);
  };

  // Tracker-stappen één voor één afvinken
  const runTracker = (el) => {
    const steps = el.querySelectorAll('.tr-step');
    steps.forEach((s, i) => {
      if (!s.dataset.done) return;
      if (reduce) { s.classList.add('done'); return; }
      setTimeout(() => s.classList.add('done'), 350 + i * 550);
    });
  };

  // Scroll-reveal
  const items = document.querySelectorAll('.reveal, [data-animate]');
  if ('IntersectionObserver' in window) {
    const io = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (!entry.isIntersecting) return;
        const el = entry.target;
        el.classList.add('is-in');
        el.querySelectorAll('[data-count]').forEach(countUp);
        if (el.matches('[data-count]')) countUp(el);
        if (el.classList.contains('tracker')) runTracker(el);
        io.unobserve(el);
      });
    }, { threshold: 0.08, rootMargin: '0px 0px -30px 0px' });
    items.forEach((el) => io.observe(el));
  } else {
    items.forEach((el) => {
      el.classList.add('is-in');
      el.querySelectorAll('[data-count]').forEach(countUp);
      if (el.classList.contains('tracker')) runTracker(el);
    });
  }

  // Subtiele parallax op elementen met data-parallax="0.08"
  if (!reduce) {
    const par = [...document.querySelectorAll('[data-parallax]')];
    if (par.length) {
      let ticking = false;
      const update = () => {
        const vh = window.innerHeight;
        const narrow = window.innerWidth < 860;
        par.forEach((el) => {
          if (narrow) { el.style.transform = ''; return; }
          const r = el.getBoundingClientRect();
          const speed = parseFloat(el.dataset.parallax) || 0.06;
          const offset = (r.top + r.height / 2 - vh / 2) * -speed;
          el.style.transform = `translate3d(0, ${offset.toFixed(1)}px, 0)`;
        });
        ticking = false;
      };
      window.addEventListener('scroll', () => {
        if (!ticking) { requestAnimationFrame(update); ticking = true; }
      }, { passive: true });
      window.addEventListener('resize', update, { passive: true });
      update();
    }
  }

  // Jaartal in footer
  document.querySelectorAll('[data-year]').forEach((el) => { el.textContent = String(new Date().getFullYear()); });
})();
