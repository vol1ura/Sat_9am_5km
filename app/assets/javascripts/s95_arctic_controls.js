// Use the original Arctic panels and icons, with real buttons for their triggers.
document.addEventListener('DOMContentLoaded', () => {
  const language = document.documentElement.lang.split('-')[0];
  const labels = {
    ru: ['Меню', 'Фильтры', 'Подсказки', 'Закрыть фильтры'],
    en: ['Menu', 'Filters', 'Help', 'Close filters'],
    sr: ['Meni', 'Filteri', 'Pomoć', 'Zatvori filtere'],
  }[language] || ['Menu', 'Filters', 'Help', 'Close filters'];

  function bind(panel, parent, label, openClass, closeLabel) {
    const button = document.createElement('button');
    button.type = 'button';
    button.className = closeLabel ? 'filter-drawer-toggle' : 'panel-toggle-hit-area';
    button.setAttribute('aria-label', label);
    button.setAttribute('aria-controls', panel.id);
    button.title = label;

    function closeAndRestoreFocus() {
      panel.classList.remove(openClass);
      button.focus({ preventScroll: true });
    }

    const closeButton = closeLabel ? document.createElement('button') : null;
    if (closeButton) {
      button.textContent = label;
      closeButton.type = 'button';
      closeButton.className = 'filter-drawer-close';
      closeButton.textContent = closeLabel;
      closeButton.addEventListener('click', closeAndRestoreFocus);
      panel.prepend(closeButton);
    }

    const isOpen = () => panel.classList.contains(openClass);
    const reflect = () => {
      button.setAttribute('aria-expanded', String(isOpen()));
      if (closeButton) closeButton.hidden = !isOpen();
    };
    reflect();
    new MutationObserver(reflect).observe(panel, { attributes: true, attributeFilter: ['class'] });
    button.addEventListener('click', (event) => {
      const open = panel.classList.toggle(openClass);
      reflect();
      if (open && event.detail === 0) {
        const firstLink = panel.id === 'tabs' && panel.querySelector('a[href]');
        if (closeButton) closeButton.focus({ preventScroll: true });
        else if (firstLink) firstLink.focus({ preventScroll: true });
        else {
          panel.tabIndex = -1;
          panel.focus({ preventScroll: true });
        }
      }
    });
    document.addEventListener('keydown', (event) => {
      if (event.key === 'Escape' && !event.defaultPrevented && isOpen() && button.getClientRects().length) {
        closeAndRestoreFocus();
      }
    });
    parent.append(button);
  }

  const menu = document.getElementById('tabs');
  const utility = document.getElementById('utility_nav');
  if (menu && utility) {
    const item = document.createElement('li');
    utility.prepend(item);
    bind(menu, item, labels[0], 'tabs_open');
    document.addEventListener('click', (event) => {
      if (!menu.contains(event.target) && !utility.contains(event.target)) {
        menu.classList.remove('tabs_open');
      }
    });
    menu.querySelectorAll('.has_nested').forEach((item) => {
      item.firstElementChild?.addEventListener('click', () => item.classList.toggle('open'));
    });
  }

  const sidebar = document.getElementById('sidebar');
  if (sidebar) {
    if (document.body.classList.contains('index')) {
      sidebar.classList.add('collapsible-sidebar');
      if (sidebar.querySelector('form.filter_form')) {
        const titleActions = document.getElementById('titlebar_right');
        let actions = titleActions.querySelector('.action_items');
        if (!actions) {
          actions = document.createElement('div');
          actions.className = 'action_items';
          titleActions.append(actions);
        }
        sidebar.classList.add('filter-drawer');
        const item = document.createElement('span');
        item.className = 'action_item';
        actions.append(item);
        bind(sidebar, item, labels[1], 'sidebar_open', labels[3]);
      } else {
        bind(sidebar, sidebar, labels[2], 'sidebar_open');
      }
    }
  }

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
    dropdown.style.setProperty('--result-menu-left', Math.max(8, Math.min(box.right - popup.offsetWidth,
      innerWidth - popup.offsetWidth - 8)) + 'px');
    dropdown.style.setProperty('--result-menu-top', Math.max(8, Math.min(y, innerHeight - popup.offsetHeight - 8)) + 'px');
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
