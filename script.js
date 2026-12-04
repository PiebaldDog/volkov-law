/* ============================================================================
   СКРИПТЫ ЛЕНДИНГА
   ----------------------------------------------------------------------------
   Всё, что не относится к переносимым блокам lead-modal и mobile-nav:
     • тень шапки и появление липкой кнопки при прокрутке;
     • согласие на обработку данных перед финальной кнопкой;
     • диалог политики конфиденциальности;
     • заглушки внешних ссылок (ВКонтакте) и тост;
     • карусель кейсов: точки, стрелки, клавиатура;
     • появление блоков при прокрутке;
     • актуальный год в подвале.

   Подключается последним, после lead-modal.js и mobile-nav.js.
   ============================================================================ */
(function () {
  'use strict';

  var doc = document.documentElement;
  var reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)');

  /* Скрипт дошёл до конца — страховочный таймер в <head> больше не нужен. */
  doc.classList.add('js-ready');

  function motion() {
    return reduceMotion.matches ? 'auto' : 'smooth';
  }

  /* ======================================================== 1. ПРОКРУТКА */
  var header = document.querySelector('.mn-header');
  var stickyCta = document.getElementById('stickyCta');
  var scrollQueued = false;

  function onScroll() {
    if (scrollQueued) return;
    scrollQueued = true;

    window.requestAnimationFrame(function () {
      var y = window.pageYOffset || doc.scrollTop || 0;

      if (header) header.classList.toggle('is-scrolled', y > 6);
      if (stickyCta) stickyCta.classList.toggle('is-visible', y > 480);

      scrollQueued = false;
    });
  }

  window.addEventListener('scroll', onScroll, { passive: true });
  onScroll();

  /* ============================================ 2. ПОЛИТИКА (ДИАЛОГ) */
  var policy = document.getElementById('policyDialog');
  var policyLocked = false;

  function openPolicy() {
    if (!policy) return;
    if (policy.open) return;

    if (typeof policy.showModal === 'function') {
      policy.showModal();
    } else {
      policy.setAttribute('open', '');
    }

    /* Блокируем прокрутку страницы под диалогом тем же счётчиком,
       что используют модалка и мобильное меню. */
    if (!policyLocked && window.LMLock) {
      window.LMLock.lock();
      policyLocked = true;
    }
  }

  function closePolicy() {
    if (!policy || !policy.open) return;
    if (typeof policy.close === 'function') policy.close();
    else policy.removeAttribute('open');
  }

  if (policy) {
    /* Escape закрывает только верхний диалог, а не модалку под ним. */
    policy.addEventListener('keydown', function (e) {
      if (e.key === 'Escape') e.stopPropagation();
    });

    policy.addEventListener('close', function () {
      if (policyLocked && window.LMLock) {
        window.LMLock.unlock();
        policyLocked = false;
      }
    });

    /* Клик по затемнённой подложке закрывает диалог. */
    policy.addEventListener('click', function (e) {
      if (e.target !== policy) return;
      var r = policy.getBoundingClientRect();
      var outside = e.clientX < r.left || e.clientX > r.right ||
                    e.clientY < r.top || e.clientY > r.bottom;
      if (outside) closePolicy();
    });
  }

  document.addEventListener('click', function (e) {
    if (e.target.closest && e.target.closest('[data-policy-open]')) {
      e.preventDefault();
      openPolicy();
      return;
    }
    if (e.target.closest && e.target.closest('[data-policy-close]')) {
      closePolicy();
    }
  });

  /* ============================================ 3. ТОСТ И ЗАГЛУШКИ */
  var toast = document.getElementById('toast');
  var toastTimer = null;

  function showToast(message) {
    if (!toast) return;
    toast.textContent = message;
    toast.classList.add('is-visible');

    window.clearTimeout(toastTimer);
    toastTimer = window.setTimeout(function () {
      toast.classList.remove('is-visible');
    }, 3400);
  }

  document.addEventListener('click', function (e) {
    var link = e.target.closest ? e.target.closest('[data-placeholder-link]') : null;
    if (!link) return;

    e.preventDefault();
    showToast(link.getAttribute('data-placeholder-link') || 'Ссылка появится позже');
  });

  /* ================================================= 4. КАРУСЕЛЬ КЕЙСОВ */
  var track = document.getElementById('casesTrack');

  if (track) {
    var cards = Array.prototype.slice.call(track.querySelectorAll('.case'));
    var dotsWrap = document.getElementById('casesDots');
    var prevBtn = document.querySelector('[data-carousel-prev]');
    var nextBtn = document.querySelector('[data-carousel-next]');
    var dots = [];
    var carouselQueued = false;

    cards.forEach(function (card, i) {
      card.setAttribute('aria-label', 'Кейс ' + (i + 1) + ' из ' + cards.length);

      if (!dotsWrap) return;
      var dot = document.createElement('button');
      dot.type = 'button';
      dot.className = 'cases__dot';
      dot.setAttribute('aria-label', 'Кейс ' + (i + 1));
      dot.addEventListener('click', function () {
        scrollToCard(i);
      });
      dotsWrap.appendChild(dot);
      dots.push(dot);
    });

    function trackPaddingLeft() {
      return parseFloat(window.getComputedStyle(track).paddingLeft) || 0;
    }

    function cardOffset(i) {
      var card = cards[i];
      if (!card) return 0;
      var trackRect = track.getBoundingClientRect();
      var cardRect = card.getBoundingClientRect();
      return track.scrollLeft + (cardRect.left - trackRect.left) - trackPaddingLeft();
    }

    function scrollToCard(i) {
      if (!cards[i]) return;
      track.scrollTo({ left: cardOffset(i), behavior: motion() });
    }

    function cardStep() {
      var gap = parseFloat(window.getComputedStyle(track).columnGap) || 14;
      var width = cards[0] ? cards[0].getBoundingClientRect().width : 300;
      return width + gap;
    }

    function nearestIndexAt(left) {
      var best = 0;
      var bestDistance = Infinity;

      cards.forEach(function (card, i) {
        var distance = Math.abs(cardOffset(i) - left);
        if (distance < bestDistance) {
          bestDistance = distance;
          best = i;
        }
      });

      return best;
    }

    function nearestIndex() {
      return nearestIndexAt(track.scrollLeft);
    }

    function updateCarousel() {
      var index = nearestIndex();
      var maxScroll = Math.max(0, track.scrollWidth - track.clientWidth);
      var reachableMax = 0;

      /* Точки нужны только для позиций, до которых карусель реально
         может доехать: на широком экране, где видно 3 карточки, их 3,
         на телефоне — по одной на каждый кейс. */
      if (maxScroll > 2) {
        cards.forEach(function (card, i) {
          if (cardOffset(i) <= maxScroll + 2) reachableMax = i;
        });

        /* Последняя карточка может быть видна в конце ленты, даже если
           её левый край не доходит до левого края трека. */
        reachableMax = Math.max(reachableMax, nearestIndexAt(maxScroll));
      }

      var activeIndex = Math.min(index, reachableMax);

      dots.forEach(function (dot, i) {
        var reachable = i <= reachableMax;
        var active = reachable && i === activeIndex;

        dot.hidden = !reachable;
        dot.classList.toggle('is-active', active);
        if (active) dot.setAttribute('aria-current', 'true');
        else dot.removeAttribute('aria-current');
      });

      if (prevBtn) prevBtn.disabled = track.scrollLeft <= 2;
      if (nextBtn) nextBtn.disabled = track.scrollLeft >= maxScroll - 2;
    }

    function queueUpdate() {
      if (carouselQueued) return;
      carouselQueued = true;
      window.requestAnimationFrame(function () {
        updateCarousel();
        carouselQueued = false;
      });
    }

    if (prevBtn) {
      prevBtn.addEventListener('click', function () {
        track.scrollBy({ left: -cardStep(), behavior: motion() });
      });
    }

    if (nextBtn) {
      nextBtn.addEventListener('click', function () {
        track.scrollBy({ left: cardStep(), behavior: motion() });
      });
    }

    track.addEventListener('scroll', queueUpdate, { passive: true });
    window.addEventListener('resize', queueUpdate);

    track.addEventListener('keydown', function (e) {
      if (e.key === 'ArrowRight') {
        e.preventDefault();
        track.scrollBy({ left: cardStep(), behavior: motion() });
      } else if (e.key === 'ArrowLeft') {
        e.preventDefault();
        track.scrollBy({ left: -cardStep(), behavior: motion() });
      } else if (e.key === 'Home') {
        e.preventDefault();
        scrollToCard(0);
      } else if (e.key === 'End') {
        e.preventDefault();
        scrollToCard(cards.length - 1);
      }
    });

    /* Пересчитываем точки после загрузки шрифтов: ширина карточек меняется. */
    if (document.fonts && document.fonts.ready) {
      document.fonts.ready.then(queueUpdate);
    }

    updateCarousel();
  }

  /* ============================================ 5. ПОЯВЛЕНИЕ БЛОКОВ */
  var revealItems = Array.prototype.slice.call(document.querySelectorAll('[data-reveal]'));

  if (revealItems.length) {
    if ('IntersectionObserver' in window) {
      /* Небольшая задержка внутри одной группы: карточки появляются
         по очереди, а не все одновременно. */
      var groups = new Map();

      revealItems.forEach(function (el) {
        var parent = el.parentElement;
        if (!parent) return;
        if (!groups.has(parent)) groups.set(parent, []);
        groups.get(parent).push(el);
      });

      groups.forEach(function (items) {
        items.forEach(function (el, i) {
          el.style.setProperty('--reveal-delay', (Math.min(i, 5) * 0.06) + 's');
        });
      });

      var observer = new IntersectionObserver(function (entries) {
        entries.forEach(function (entry) {
          if (!entry.isIntersecting) return;
          entry.target.classList.add('is-visible');
          observer.unobserve(entry.target);
        });
      }, {
        threshold: 0.08,
        rootMargin: '0px 0px -6% 0px'
      });

      revealItems.forEach(function (el) {
        /* Блоки, которые уже видны на первом экране, показываем сразу. */
        var rect = el.getBoundingClientRect();
        if (rect.top < window.innerHeight * 0.92) {
          el.classList.add('is-visible');
        } else {
          observer.observe(el);
        }
      });
    } else {
      revealItems.forEach(function (el) {
        el.classList.add('is-visible');
      });
    }
  }

  /* ==================================================== 6. МОБИЛЬНОЕ МЕНЮ */
  /* Кнопка «Записаться» внутри выпадающего меню: сначала закрываем меню,
     чтобы оно не осталось открытым под модалкой. */
  var panel = document.getElementById('mnPanel');
  var menuToggle = document.getElementById('mnToggle');

  document.addEventListener('click', function (e) {
    if (!panel || !menuToggle) return;
    if (!panel.classList.contains('is-open')) return;

    var opener = e.target.closest ? e.target.closest('[data-open-modal]') : null;
    if (opener && panel.contains(opener)) menuToggle.click();
  }, true);

  /* ============================================================ 7. ГОД */
  var year = document.getElementById('year');
  if (year) year.textContent = String(new Date().getFullYear());
})();
