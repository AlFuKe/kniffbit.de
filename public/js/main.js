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

  // Karte „So kann ich helfen“: wechselt ruhig zwischen Beispielen (Problem, dann Lösung).
  // Hält bei Maus/Fokus an, Knopf „Anhalten“ stoppt dauerhaft (WCAG 2.2.2). Bei „Bewegung reduzieren“: kein Wechsel.
  var card = document.querySelector('.helpcard');
  if (card) {
    var pauseBtn = card.querySelector('.helpcard-pause');
    if (reduced) {
      if (pauseBtn) pauseBtn.hidden = true;
      var dotsEl = card.querySelector('.helpcard-dots');
      if (dotsEl) dotsEl.hidden = true;
    } else {
      var cases = [
        ['Der Drucker druckt nicht mehr, seit es einen neuen Router gibt.', 'Drucker wieder mit dem WLAN verbunden und fest eingerichtet.'],
        ['Im Arbeitszimmer bricht das WLAN ständig ab.', 'Zusätzlichen WLAN-Punkt im Flur eingerichtet, jetzt stabil im ganzen Haus.'],
        ['Ein neuer Laptop ist da, alle Daten sollen mit.', 'Dateien, E-Mails und Programme übertragen, alles wie gewohnt.'],
        ['Der Fernseher findet keine Sender mehr.', 'Sender neu gesucht, Liste sortiert, Streaming eingerichtet.'],
        ['Das Handy ist voll und die Fotos sollen sicher sein.', 'Fotos gesichert, Speicher aufgeräumt und erklärt, wie es künftig geht.'],
        ['Das Waschbecken läuft nur noch langsam ab.', 'Siphon gereinigt, das Wasser läuft wieder.']
      ];
      var body = card.querySelector('[data-hc-body]');
      var probEl = card.querySelector('[data-hc-problem]');
      var solEl = card.querySelector('[data-hc-solution]');
      var dots = card.querySelectorAll('.helpcard-dots i');
      var idx = 0, timer = 0, inView = true, hovered = false, stopped = false;
      var running = function () { return inView && !hovered && !stopped && !document.hidden; };
      var wait = function (fn, ms) {
        clearTimeout(timer);
        timer = setTimeout(function () { if (running()) fn(); else wait(fn, 400); }, ms);
      };
      var show = function () {
        body.classList.add('is-fading');
        setTimeout(function () {
          idx = (idx + 1) % cases.length;
          probEl.textContent = cases[idx][0];
          solEl.textContent = cases[idx][1];
          dots.forEach(function (d, n) { d.classList.toggle('is-on', n === idx); });
          card.classList.add('is-asking');
          body.classList.remove('is-fading');
          wait(function () { card.classList.remove('is-asking'); wait(show, 7000); }, 1800);
        }, 400);
      };
      card.addEventListener('mouseenter', function () { hovered = true; });
      card.addEventListener('mouseleave', function () { hovered = false; });
      card.addEventListener('focusin', function () { hovered = true; });
      card.addEventListener('focusout', function () { hovered = false; });
      if (pauseBtn) {
        pauseBtn.addEventListener('click', function () {
          stopped = !stopped;
          pauseBtn.setAttribute('aria-pressed', stopped ? 'true' : 'false');
          pauseBtn.textContent = stopped ? 'Weiter' : 'Anhalten';
        });
      }
      if ('IntersectionObserver' in window) {
        new IntersectionObserver(function (e) { inView = e[0].isIntersecting; }).observe(card);
      }
      wait(show, 7000);
    }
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
