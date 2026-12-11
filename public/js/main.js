// Navigation und Kontaktformular. Keine externen Abhängigkeiten, keine Animationen.
(function () {
  'use strict';

  // Mobilmenü
  var header = document.querySelector('.site-header');
  var toggle = document.querySelector('.nav-toggle');
  if (header && toggle) {
    var close = function () {
      header.classList.remove('nav-open');
      toggle.setAttribute('aria-expanded', 'false');
    };
    toggle.addEventListener('click', function () {
      var open = header.classList.toggle('nav-open');
      toggle.setAttribute('aria-expanded', open ? 'true' : 'false');
    });
    document.addEventListener('keydown', function (e) {
      if (e.key === 'Escape' && header.classList.contains('nav-open')) { close(); toggle.focus(); }
    });
    // Sprunglinks auf der Startseite: Menü nach dem Klick schließen
    header.querySelectorAll('.main-nav a').forEach(function (a) { a.addEventListener('click', close); });
  }

  var reduced = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  // Kopfzeile: Schatten, sobald gescrollt wurde
  if (header) {
    var onScroll = function () { header.classList.toggle('is-scrolled', window.scrollY > 8); };
    window.addEventListener('scroll', onScroll, { passive: true });
    onScroll();
  }

  // Einblenden beim Scrollen: nur Elemente unterhalb des sichtbaren Bereichs, gestaffelt
  var revealSel = '.kicker, .section h2, .section-lead, .cards > li, .cards-more, .not-offered, .examples > li, .steps > li, .price-table-wrap, .challenge-inner, .contact-grid > div';
  if (!reduced && 'IntersectionObserver' in window) {
    var io = new IntersectionObserver(function (entries) {
      entries.filter(function (e) { return e.isIntersecting; }).forEach(function (e, i) {
        var el = e.target;
        el.style.transitionDelay = (i * 90) + 'ms';
        el.classList.remove('reveal-pending');
        io.unobserve(el);
        el.addEventListener('transitionend', function done() {
          el.style.transitionDelay = '';
          el.removeEventListener('transitionend', done);
        });
      });
    }, { rootMargin: '0px 0px -10% 0px' });
    document.querySelectorAll(revealSel).forEach(function (el) {
      if (el.getBoundingClientRect().top > window.innerHeight) {
        el.classList.add('reveal', 'reveal-pending');
        io.observe(el);
      }
    });
  }

  // Terminal im Kopfbereich: tippt Beispiel-Fälle und zeigt die Lösung. Pausiert, wenn nicht sichtbar.
  var term = document.querySelector('.terminal');
  if (term && !reduced) {
    var cases = [
      ['Drucker druckt seit dem neuen Router nicht', 'Drucker wieder im WLAN, feste Adresse vergeben'],
      ['WLAN im Arbeitszimmer bricht ständig ab', 'Mesh-Punkt im Flur, Funkkanal gewechselt'],
      ['Neuer Laptop, alle Daten sollen mit', 'Daten, Mails und Programme übertragen'],
      ['Fernseher findet keine Sender mehr', 'Sendersuchlauf, Liste sortiert, Streaming eingerichtet'],
      ['Handy voll, die Fotos sollen sicher sein', 'Fotos gesichert, Speicher aufgeräumt'],
      ['Waschbecken läuft nur noch langsam ab', 'Siphon gereinigt, läuft wieder']
    ];
    var pEl = term.querySelector('[data-t-problem]');
    var cEl = term.querySelector('[data-t-check]');
    var oEl = term.querySelector('[data-t-ok]');
    var idx = 0, timer = 0, inView = true, active = true;
    var update = function () { active = inView && !document.hidden; };
    var later = function (fn, ms) { clearTimeout(timer); timer = setTimeout(function () { if (active) fn(); else later(fn, 500); }, ms); };
    var type = function (text, pos) {
      pEl.textContent = text.slice(0, pos);
      if (pos < text.length) later(function () { type(text, pos + 1); }, 38 + Math.random() * 40);
      else later(check, 450);
    };
    var check = function () {
      term.classList.remove('is-typing'); term.classList.add('is-checking');
      cEl.textContent = '· ursache wird gesucht …';
      later(function () {
        cEl.textContent = '· ursache gefunden';
        oEl.textContent = '✓ ' + cases[idx][1];
        term.classList.remove('is-checking'); term.classList.add('is-solved');
        later(next, 3200);
      }, 1100);
    };
    var next = function () {
      idx = (idx + 1) % cases.length;
      term.classList.remove('is-solved'); term.classList.add('is-typing');
      type(cases[idx][0], 0);
    };
    if ('IntersectionObserver' in window) {
      new IntersectionObserver(function (e) { inView = e[0].isIntersecting; update(); }).observe(term);
    }
    document.addEventListener('visibilitychange', update);
    later(next, 2600);
  }

  // Kontaktformular: Zeitstempel für den Zeit-Check (Spamschutz) setzen,
  // Thema aus ?thema=... bzw. data-thema des umgebenden Abschnitts vorauswählen, Telefon oder E-Mail verlangen, Doppel-Absenden verhindern.
  var params = new URLSearchParams(window.location.search);
  document.querySelectorAll('form[data-contact-form]').forEach(function (form) {
    var ts = form.querySelector('input[name="ts"]');
    if (ts) ts.value = String(Math.floor(Date.now() / 1000));

    var thema = form.querySelector('select[name="thema"]');
    var holder = form.closest('[data-thema]');
    var wanted = params.get('thema') || (holder && holder.getAttribute('data-thema'));
    if (thema && wanted) {
      for (var i = 0; i < thema.options.length; i++) {
        if (thema.options[i].value === wanted) { thema.selectedIndex = i; break; }
      }
    }

    var tel = form.querySelector('input[name="telefon"]');
    var mail = form.querySelector('input[name="email"]');
    var checkReach = function () {
      if (!tel || !mail) return;
      var missing = !tel.value.trim() && !mail.value.trim();
      tel.setCustomValidity(missing ? 'Bitte Telefon oder E-Mail angeben.' : '');
    };
    if (tel && mail) {
      tel.addEventListener('input', checkReach);
      mail.addEventListener('input', checkReach);
      checkReach();
    }

    var btn = form.querySelector('button[type="submit"]');
    if (btn) btn.dataset.label = btn.textContent;
    form.addEventListener('submit', function () {
      if (btn) { btn.disabled = true; btn.textContent = 'Wird gesendet …'; }
    });
  });

  // Seiten mit bfcache: Button nach Zurück-Navigation wieder freigeben
  window.addEventListener('pageshow', function () {
    document.querySelectorAll('form[data-contact-form] button[type="submit"]').forEach(function (b) {
      b.disabled = false;
      if (b.dataset.label) b.textContent = b.dataset.label;
    });
  });
})();
