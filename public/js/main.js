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
