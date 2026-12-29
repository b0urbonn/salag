(function () {
  'use strict';

  var prefersReducedMotion = Boolean(
    window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches
  );

  // 1. Gated blur + fade + rise reveal (never stalls above-the-fold content)
  var reveals = Array.prototype.slice.call(document.querySelectorAll('.reveal'));
  if ('IntersectionObserver' in window && !prefersReducedMotion && reveals.length > 0) {
    document.documentElement.classList.add('has-reveal');

    var viewportThreshold = window.innerHeight * 0.96;
    var pending = [];

    reveals.forEach(function (el) {
      var rect = el.getBoundingClientRect();
      if (rect.top < viewportThreshold) {
        el.classList.add('visible');
      } else {
        pending.push(el);
      }
    });

    if (pending.length > 0) {
      var io = new IntersectionObserver(
        function (entries) {
          entries.forEach(function (entry) {
            if (!entry.isIntersecting) return;
            var rawDelay = Number(entry.target.getAttribute('data-delay') || 0);
            var delay = isNaN(rawDelay) ? 0 : Math.min(Math.max(rawDelay, 0), 280);
            if (delay > 0) {
              entry.target.style.transitionDelay = delay + 'ms';
            }
            entry.target.classList.add('visible');
            io.unobserve(entry.target);
          });
        },
        { threshold: 0.08, rootMargin: '0px 0px -20px 0px' }
      );

      pending.forEach(function (el) {
        io.observe(el);
      });
    }
  } else {
    reveals.forEach(function (el) {
      el.classList.add('visible');
    });
  }

  // 2. Mobile slide-in navigation drawer
  var menuBtn = document.getElementById('mobile-menu-btn');
  var drawer = document.getElementById('mobile-drawer');
  var backdrop = document.getElementById('drawer-backdrop');
  var closeBtn = document.getElementById('drawer-close-btn');

  function setDrawerOpen(open, restoreFocus) {
    if (!drawer || !backdrop) return;
    drawer.classList.toggle('open', open);
    backdrop.classList.toggle('open', open);
    drawer.setAttribute('aria-hidden', open ? 'false' : 'true');
    if (menuBtn) menuBtn.setAttribute('aria-expanded', open ? 'true' : 'false');
    document.body.style.overflow = open ? 'hidden' : '';

    if (open && closeBtn) {
      closeBtn.focus();
    } else if (!open && restoreFocus !== false && menuBtn) {
      menuBtn.focus();
    }
  }

  if (menuBtn) {
    menuBtn.addEventListener('click', function () {
      setDrawerOpen(true);
    });
  }
  if (closeBtn) {
    closeBtn.addEventListener('click', function () {
      setDrawerOpen(false, true);
    });
  }
  if (backdrop) {
    backdrop.addEventListener('click', function () {
      setDrawerOpen(false, true);
    });
  }
  if (drawer) {
    drawer.querySelectorAll('a[href]').forEach(function (link) {
      link.addEventListener('click', function () {
        if (drawer.classList.contains('open')) {
          setDrawerOpen(false, false);
        }
      });
    });
  }
  document.addEventListener('keydown', function (e) {
    if (e.key === 'Escape' && drawer && drawer.classList.contains('open')) {
      setDrawerOpen(false, true);
    }
  });

  // 3. Smooth hero phone screen tab switcher (click + keyboard arrows/Home/End)
  var tabs = Array.prototype.slice.call(document.querySelectorAll('.screen-tab'));
  var imgs = Array.prototype.slice.call(document.querySelectorAll('.phone-screen img'));

  function activateScreenTab(tab, userTriggered) {
    var target = tab.getAttribute('data-screen');
    tabs.forEach(function (t) {
      var active = t === tab;
      t.classList.toggle('active', active);
      t.setAttribute('aria-selected', active ? 'true' : 'false');
      t.setAttribute('tabindex', active ? '0' : '-1');
    });
    imgs.forEach(function (img) {
      var isMatch = img.getAttribute('data-screen') === target;
      img.classList.toggle('active', isMatch);
      img.setAttribute('aria-hidden', isMatch ? 'false' : 'true');
    });
    if (userTriggered && typeof tab.scrollIntoView === 'function') {
      tab.scrollIntoView({
        behavior: prefersReducedMotion ? 'auto' : 'smooth',
        block: 'nearest',
        inline: 'center'
      });
    }
  }

  tabs.forEach(function (tab, index) {
    tab.addEventListener('click', function () {
      activateScreenTab(tab, true);
    });
    tab.addEventListener('keydown', function (e) {
      var nextIndex = -1;
      if (e.key === 'ArrowRight') {
        nextIndex = (index + 1) % tabs.length;
      } else if (e.key === 'ArrowLeft') {
        nextIndex = (index - 1 + tabs.length) % tabs.length;
      } else if (e.key === 'Home') {
        nextIndex = 0;
      } else if (e.key === 'End') {
        nextIndex = tabs.length - 1;
      }
      if (nextIndex !== -1) {
        e.preventDefault();
        activateScreenTab(tabs[nextIndex], true);
        tabs[nextIndex].focus();
      }
    });
  });

  // 4. EN / Taglish bilingual copy switcher (persisted in sessionStorage, zero cookies)
  var LANG_STORAGE_KEY = 'guardia-lang';
  var langBtns = Array.prototype.slice.call(document.querySelectorAll('.lang-btn'));
  var i18nNodes = Array.prototype.slice.call(document.querySelectorAll('[data-en][data-tl]'));

  function applyLanguage(lang, persist) {
    var normalized = lang === 'tl' ? 'tl' : 'en';
    langBtns.forEach(function (btn) {
      var isCurrent = btn.getAttribute('data-lang') === normalized;
      btn.classList.toggle('active', isCurrent);
      btn.setAttribute('aria-pressed', isCurrent ? 'true' : 'false');
    });
    i18nNodes.forEach(function (node) {
      var value = node.getAttribute(normalized === 'tl' ? 'data-tl' : 'data-en');
      if (!value) return;
      var labelSpan = node.querySelector('[data-i18n-label]');
      if (labelSpan) {
        labelSpan.textContent = value;
      } else {
        node.textContent = value;
      }
    });
    if (persist) {
      try {
        window.sessionStorage.setItem(LANG_STORAGE_KEY, normalized);
      } catch (_) {
        // Ignore storage errors in restricted contexts
      }
    }
  }

  if (langBtns.length > 0) {
    langBtns.forEach(function (btn) {
      btn.addEventListener('click', function () {
        applyLanguage(btn.getAttribute('data-lang'), true);
      });
    });

    try {
      var savedLang = window.sessionStorage.getItem(LANG_STORAGE_KEY);
      if (savedLang === 'tl' || savedLang === 'en') {
        applyLanguage(savedLang, false);
      }
    } catch (_) {
      // Ignore storage read errors
    }
  }

  // 5. Copy-to-clipboard handler with fallback & clean timer management
  function fallbackCopyText(text) {
    return new Promise(function (resolve, reject) {
      try {
        var area = document.createElement('textarea');
        area.value = text;
        area.setAttribute('readonly', '');
        area.style.position = 'fixed';
        area.style.top = '-9999px';
        area.style.left = '-9999px';
        document.body.appendChild(area);
        area.select();
        var ok = document.execCommand('copy');
        document.body.removeChild(area);
        if (ok) resolve();
        else reject(new Error('execCommand copy failed'));
      } catch (err) {
        reject(err);
      }
    });
  }

  function copyText(text) {
    if (navigator.clipboard && typeof navigator.clipboard.writeText === 'function') {
      return navigator.clipboard.writeText(text).catch(function () {
        return fallbackCopyText(text);
      });
    }
    return fallbackCopyText(text);
  }

  document.querySelectorAll('[data-copy]').forEach(function (btn) {
    var resetTimer = null;
    btn.addEventListener('click', function () {
      var text = btn.getAttribute('data-copy');
      if (!text) return;

      if (!btn.getAttribute('data-orig-label')) {
        btn.setAttribute('data-orig-label', btn.textContent);
      }
      var origLabel = btn.getAttribute('data-orig-label');

      copyText(text).then(function () {
        btn.textContent = 'Copied';
        btn.classList.add('copied');
        if (resetTimer) clearTimeout(resetTimer);
        resetTimer = setTimeout(function () {
          btn.textContent = origLabel;
          btn.classList.remove('copied');
          resetTimer = null;
        }, 1800);
      }).catch(function () {
        // Silent fail if browser blocks clipboard completely
      });
    });
  });

  // 6. Auto-open matching <details> accordion when navigating to a hash target
  function openHashAccordion() {
    var hash = window.location.hash;
    if (!hash || hash.length < 2) return;
    var id = decodeURIComponent(hash.slice(1));
    var target = document.getElementById(id);
    if (!target) return;
    var details = target.tagName === 'DETAILS' ? target : target.closest('details');
    if (details) {
      details.open = true;
    }
  }

  openHashAccordion();
  window.addEventListener('hashchange', openHashAccordion);
})();
