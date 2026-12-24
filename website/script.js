(function () {
  'use strict';

  // 1. Staggered blur + fade + rise reveal
  var reveals = document.querySelectorAll('.reveal');
  if ('IntersectionObserver' in window && !window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
    var io = new IntersectionObserver(
      function (entries) {
        entries.forEach(function (entry) {
          if (entry.isIntersecting) {
            var delay = Number(entry.target.getAttribute('data-delay') || 0);
            entry.target.style.transitionDelay = delay + 'ms';
            entry.target.classList.add('visible');
            io.unobserve(entry.target);
          }
        });
      },
      { threshold: 0.12 }
    );
    reveals.forEach(function (el) {
      io.observe(el);
    });
  } else {
    reveals.forEach(function (el) {
      el.classList.add('visible');
    });
  }

  // 2. Mobile slide-in drawer
  var menuBtn = document.getElementById('mobile-menu-btn');
  var drawer = document.getElementById('mobile-drawer');
  var backdrop = document.getElementById('drawer-backdrop');
  var closeBtn = document.getElementById('drawer-close-btn');

  function setDrawerOpen(open) {
    if (!drawer || !backdrop) return;
    drawer.classList.toggle('open', open);
    backdrop.classList.toggle('open', open);
    drawer.setAttribute('aria-hidden', open ? 'false' : 'true');
    if (menuBtn) menuBtn.setAttribute('aria-expanded', open ? 'true' : 'false');
    document.body.style.overflow = open ? 'hidden' : '';
    if (open && closeBtn) {
      closeBtn.focus();
    } else if (!open && menuBtn) {
      menuBtn.focus();
    }
  }

  if (menuBtn) menuBtn.addEventListener('click', function () { setDrawerOpen(true); });
  if (closeBtn) closeBtn.addEventListener('click', function () { setDrawerOpen(false); });
  if (backdrop) backdrop.addEventListener('click', function () { setDrawerOpen(false); });
  document.addEventListener('keydown', function (e) {
    if (e.key === 'Escape' && drawer && drawer.classList.contains('open')) {
      setDrawerOpen(false);
    }
  });

  // 3. Hero phone screen switcher
  var tabs = document.querySelectorAll('.screen-tab');
  var imgs = document.querySelectorAll('.phone-screen img');
  tabs.forEach(function (tab) {
    tab.addEventListener('click', function () {
      var target = tab.getAttribute('data-screen');
      tabs.forEach(function (t) {
        var active = t === tab;
        t.classList.toggle('active', active);
        t.setAttribute('aria-selected', active ? 'true' : 'false');
      });
      imgs.forEach(function (img) {
        img.classList.toggle('active', img.getAttribute('data-screen') === target);
      });
    });
  });

  // 4. EN / Taglish bilingual landing copy switcher
  var langBtns = document.querySelectorAll('.lang-btn');
  var i18nNodes = document.querySelectorAll('[data-en][data-tl]');
  langBtns.forEach(function (btn) {
    btn.addEventListener('click', function () {
      var lang = btn.getAttribute('data-lang');
      langBtns.forEach(function (b) {
        var isCurrent = b.getAttribute('data-lang') === lang;
        b.classList.toggle('active', isCurrent);
        b.setAttribute('aria-pressed', isCurrent ? 'true' : 'false');
      });
      i18nNodes.forEach(function (node) {
        var value = node.getAttribute(lang === 'tl' ? 'data-tl' : 'data-en');
        if (value) node.textContent = value;
      });
    });
  });

  // 5. Copy buttons (aapt2 command & email)
  document.querySelectorAll('[data-copy]').forEach(function (btn) {
    btn.addEventListener('click', function () {
      var text = btn.getAttribute('data-copy');
      if (!text || !navigator.clipboard) return;
      navigator.clipboard.writeText(text).then(function () {
        var orig = btn.textContent;
        btn.textContent = 'Copied';
        setTimeout(function () {
          btn.textContent = orig;
        }, 1800);
      });
    });
  });
})();
