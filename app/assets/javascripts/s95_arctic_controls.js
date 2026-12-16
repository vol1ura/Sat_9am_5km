// Use the original Arctic panels and icons, with real buttons for their triggers.
document.addEventListener('DOMContentLoaded', () => {
  const language = document.documentElement.lang.split('-')[0];
  const labels = {
    ru: ['Меню', 'Фильтры', 'Подсказки', 'Таблицу можно прокручивать по горизонтали'],
    en: ['Menu', 'Filters', 'Help', 'Scroll horizontally to see more columns'],
    sr: ['Meni', 'Filteri', 'Pomoć', 'Pomerite tabelu vodoravno za još kolona'],
  }[language] || ['Menu', 'Filters', 'Help', 'Scroll horizontally to see more columns'];

  function bind(panel, parent, label, openClass, showLabel = false) {
    const button = document.createElement('button');
    button.type = 'button';
    button.className = 's95-arctic-trigger';
    button.setAttribute('aria-label', label);
    button.setAttribute('aria-controls', panel.id);
    button.title = label;
    if (showLabel) button.textContent = label;

    const isOpen = () => panel.classList.contains(openClass);
    const reflect = () => button.setAttribute('aria-expanded', String(isOpen()));
    reflect();
    new MutationObserver(reflect).observe(panel, { attributes: true, attributeFilter: ['class'] });
    button.addEventListener('click', (event) => {
      const open = panel.classList.toggle(openClass);
      if (open && event.detail === 0) {
        const firstLink = panel.id === 'tabs' && panel.querySelector('a[href]');
        if (firstLink) firstLink.focus({ preventScroll: true });
        else {
          panel.tabIndex = -1;
          panel.focus({ preventScroll: true });
        }
      }
    });
    document.addEventListener('keydown', (event) => {
      if (event.key === 'Escape' && !event.defaultPrevented && isOpen() && button.getClientRects().length) {
        panel.classList.remove(openClass);
        button.focus({ preventScroll: true });
      }
    });
    parent.append(button);
  }

  const menu = document.getElementById('tabs');
  const utility = document.getElementById('utility_nav');
  if (menu && utility) {
    utility.removeEventListener('click', window.menuToggle);
    const item = document.createElement('li');
    utility.prepend(item);
    bind(menu, item, labels[0], 'tabs_open');
  }

  const sidebar = document.getElementById('sidebar');
  if (sidebar) {
    // Arctic assumes every sidebar contains filters. Detail sidebars are ordinary links/help.
    sidebar.removeEventListener('click', window.sidebarToggle);
    if (document.body.classList.contains('index')) {
      sidebar.classList.add('s95-arctic-sidebar');
      const filterForm = sidebar.querySelector('form.filter_form');
      const filterSlot = filterForm && document.body.classList.contains('admin_users')
        ? document.getElementById('titlebar_right') : null;
      if (filterSlot) sidebar.classList.add('s95-user-filters');
      bind(sidebar, filterSlot || sidebar, filterForm ? labels[1] : labels[2], 'sidebar_open', Boolean(filterSlot));
    }
  }

  document.querySelectorAll('body.index .paginated_collection_contents, .s95-stats .panel_contents').forEach((container, index) => {
    const table = container.querySelector('table');
    if (!table) return;

    const hint = document.createElement('p');
    hint.className = 's95-scroll-hint';
    hint.id = `s95-scroll-hint-${index}`;
    hint.textContent = labels[3];
    container.before(hint);

    const update = () => {
      const needsScroll = container.scrollWidth > container.clientWidth + 2;
      hint.hidden = !needsScroll;
      if (needsScroll) {
        container.tabIndex = 0;
        container.setAttribute('aria-describedby', hint.id);
      } else {
        container.removeAttribute('tabindex');
        container.removeAttribute('aria-describedby');
      }
    };
    const observer = new ResizeObserver(update);
    observer.observe(container);
    observer.observe(table);
    update();
  });

  // Chromium can focus Quill on a blank-area tap without moving the caret from the previous field.
  document.addEventListener('click', (event) => {
    const editor = event.target;
    if (!event.sourceCapabilities?.firesTouchEvents || !editor.matches?.('.ql-editor[contenteditable="true"]')) return;

    const selection = document.getSelection();
    if (!selection || editor.contains(selection.anchorNode)) return;

    const range = document.createRange();
    range.selectNodeContents(editor.lastElementChild || editor);
    range.collapse(false);
    selection.removeAllRanges();
    selection.addRange(range);
  });

  // The native row menu otherwise wraps into a narrow, scrolling table cell.
  const resultMenus = document.querySelectorAll('#index_table_results .dropdown_menu');
  if (!resultMenus.length) return;
  let activeMenu;
  function placeMenu(dropdown) {
    const popup = dropdown.querySelector('.dropdown_menu_list_wrapper');
    const trigger = dropdown.querySelector('.dropdown_menu_button');
    if (!popup?.offsetWidth || !trigger) return;

    const box = trigger.getBoundingClientRect();
    const spaceBelow = innerHeight - box.bottom;
    const y = spaceBelow < popup.offsetHeight + 8 && box.top > spaceBelow ?
      box.top - popup.offsetHeight - 4 : box.bottom + 4;
    dropdown.style.setProperty('--s95-menu-left', Math.max(8, Math.min(box.right - popup.offsetWidth,
      innerWidth - popup.offsetWidth - 8)) + 'px');
    dropdown.style.setProperty('--s95-menu-top', Math.max(8, Math.min(y, innerHeight - popup.offsetHeight - 8)) + 'px');
  }
  const menuObserver = new MutationObserver((changes) => changes.forEach(({ target }) => {
    const dropdown = target.closest('.dropdown_menu');
    if (target.offsetWidth) {
      activeMenu = dropdown;
      placeMenu(dropdown);
    } else if (activeMenu === dropdown) activeMenu = undefined;
  }));
  resultMenus.forEach((dropdown) => {
    const popup = dropdown.querySelector('.dropdown_menu_list_wrapper');
    if (!popup) return;
    menuObserver.observe(popup, { attributes: true, attributeFilter: ['style'] });
  });
  const refit = () => { if (activeMenu) placeMenu(activeMenu); };
  window.addEventListener('resize', refit, { passive: true });
  window.addEventListener('scroll', refit, { capture: true, passive: true });
});
