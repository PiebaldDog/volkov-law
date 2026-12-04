/* ============================================================================
   МОБИЛЬНОЕ МЕНЮ (СЕНДВИЧ) — переносимый блок
   ----------------------------------------------------------------------------
   Подключение: <script src="mobile-nav.js" defer></script> перед </body>
   Разметка: см. mobile-nav.html

   Настраивать НЕ нужно. Скрипт сам находит:
     #mnToggle / .mn-toggle — кнопку
     #mnPanel  / .mn-panel  — панель
   и подписан на закрытие по клику на ссылку, клику мимо шапки и Escape.

   Пара соседних блоков (модалка) делит с ним общий счётчик блокировки
   прокрутки, поэтому меню и форма не мешают друг другу.
   ============================================================================ */
(function () {
  'use strict';

  if (window.__mnBound) return;        // защита от двойного подключения
  window.__mnBound = true;

  var toggle = document.getElementById('mnToggle') || document.querySelector('.mn-toggle');
  var panel = document.getElementById('mnPanel') || document.querySelector('.mn-panel');
  if (!toggle || !panel) return;

  var header = toggle.closest('.mn-header') || toggle.closest('header');
  if (!header) header = toggle.parentElement;

  /* ---------------------------------------------------------- блокировка
     Те же функции, что в lead-modal.js. Если модалка подключена —
     берём её версии (window.LMLock), если нет — свои. Счётчик один
     на весь документ, поэтому закрытие одного блока не отпустит
     прокрутку, пока открыт другой. */
  var lock = (window.LMLock && window.LMLock.lock) || function () {
    window.__scrollLocks = (window.__scrollLocks || 0) + 1;
    document.documentElement.style.overflow = 'hidden';
  };
  var unlock = (window.LMLock && window.LMLock.unlock) || function () {
    window.__scrollLocks = Math.max(0, (window.__scrollLocks || 0) - 1);
    if (!window.__scrollLocks) document.documentElement.style.overflow = '';
  };

  /* ------------------------------------------------------------- режим
     Не знаем порога — определяем по факту: кнопка видна = экран узкий.
     Так CSS остаётся единственным источником правды о ширине. */
  function isCompact() {
    return getComputedStyle(toggle).display !== 'none';
  }
  function isOpen() {
    return panel.classList.contains('is-open');
  }

  function setMenu(open) {
    panel.classList.toggle('is-open', open);
    toggle.classList.toggle('is-open', open);
    toggle.setAttribute('aria-expanded', open ? 'true' : 'false');
    toggle.setAttribute('aria-label', open ? 'Закрыть меню' : 'Открыть меню');
    if (open) lock();
    else unlock();
  }

  /* ----------------------------------------------------------- события */
  toggle.addEventListener('click', function (e) {
    e.stopPropagation();               // иначе сразу же сработает «клик мимо»
    setMenu(!isOpen());
  });

  // Любая ссылка внутри панели закрывает меню и открывает якорь
  panel.addEventListener('click', function (e) {
    if (e.target.closest('a')) setMenu(false);
  });

  // Клик мимо шапки. contains(), а не closest(): closest() ждёт селектор,
  // а header — это элемент. Передавали элемент — обработчик падал на
  // TypeError, и меню не закрывалось.
  document.addEventListener('click', function (e) {
    if (!isOpen()) return;
    if (header && header.contains(e.target)) return;
    setMenu(false);
  });

  // Escape с возвратом фокуса на кнопку
  document.addEventListener('keydown', function (e) {
    if (e.key === 'Escape' && isOpen()) {
      setMenu(false);
      toggle.focus();
    }
  });

  // Повернули экран — на широком мониторе панели уже нет, состояние сбросить
  window.addEventListener('resize', function () {
    if (isOpen() && !isCompact()) setMenu(false);
  });

  /* Защита от «залипшей» панели: если в разметке уже есть is-open
     (например, страницу открыли с сохранённым состоянием) — гасим. */
  if (isOpen()) setMenu(false);
})();
