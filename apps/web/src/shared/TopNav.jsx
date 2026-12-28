import React, { useEffect, useId, useRef, useState } from 'react';
import { Menu, MoreHorizontal } from 'lucide-react';
import { go } from './router.js';
import { useT } from './ui.jsx';

/**
 * Small dropdown: a trigger button and a panel. Closes on outside click, Escape and route change.
 * children is (close) => panel content.
 */
export function NavMenu({ label, trigger, triggerClass = '', className = '', up = false, children }) {
  const [open, setOpen] = useState(false);
  const wrap = useRef(null); const button = useRef(null); const id = useId();
  useEffect(() => {
    if (!open) return undefined;
    const outside = (event) => { if (wrap.current && !wrap.current.contains(event.target)) setOpen(false); };
    const key = (event) => { if (event.key === 'Escape') { setOpen(false); button.current?.focus(); } };
    const route = () => setOpen(false);
    document.addEventListener('pointerdown', outside);
    document.addEventListener('keydown', key);
    window.addEventListener('hashchange', route);
    return () => { document.removeEventListener('pointerdown', outside); document.removeEventListener('keydown', key); window.removeEventListener('hashchange', route); };
  }, [open]);
  const close = () => setOpen(false);
  return (
    <div className={`tn-menu ${className} ${open ? 'open' : ''}`} ref={wrap}>
      <button type="button" ref={button} className={triggerClass} aria-label={label} title={label} aria-haspopup="menu" aria-expanded={open} aria-controls={id} onClick={() => setOpen((o) => !o)}>{trigger}</button>
      {open && <div className={`tn-panel ${up ? 'up' : ''}`} id={id} role="menu" aria-label={label}>{children(close)}</div>}
    </div>
  );
}

/** Menu rows. An item is { icon, label, to?, onClick?, on?, count?, danger?, note? } or { sep: true }. */
export function MenuItems({ items, close }) {
  return items.map((item, index) => {
    if (item.sep) return <hr key={`sep-${index}`} className="tn-sep" />;
    const Icon = item.icon;
    const run = () => { close(); if (item.onClick) item.onClick(); else if (item.to) go(item.to); };
    return (
      <button type="button" role="menuitem" key={item.key || item.to || item.label} className={`tn-mi ${item.on ? 'on' : ''} ${item.danger ? 'danger' : ''}`} aria-current={item.on ? 'page' : undefined} onClick={run}>
        {Icon && <Icon size={18} aria-hidden="true" />}
        <span className="tn-mi-txt"><span>{item.label}</span>{item.note && <small>{item.note}</small>}</span>
        {item.count > 0 && <i className="tn-count">{item.count}</i>}
      </button>
    );
  });
}

/**
 * Sticky top navbar shared by the Customer and Partner web apps, plus the mobile bottom bar.
 * Desktop: brand + left slot | center slot | primary links | actions + profile menu.
 * Laptop: links show icons only. Tablet: links move into an overflow menu. Mobile: compact header + bottom navigation.
 */
export default function TopNav({ homeTo, homeLabel, brandTag, left, center, items, actions, menu, menuHeader, menuTrigger, menuLabel, bottomItems, navLabel }) {
  const t = useT();
  const header = menuHeader ? <div className="tn-mh"><b>{menuHeader.title}</b>{menuHeader.subtitle && <span>{menuHeader.subtitle}</span>}</div> : null;
  return (
    <>
      <header className={`topnav ${center ? 'has-center' : ''}`}>
        <div className="tn-inner">
          <div className="tn-left">
            <button type="button" className="tn-brand" onClick={() => go(homeTo)} aria-label={homeLabel}><img src="/dialoo-logo-wide.webp" alt="Dialoo" /></button>
            {brandTag}
            {left}
          </div>
          {center && <div className="tn-center">{center}</div>}
          <nav className="tn-links" aria-label={navLabel}>
            {items.map(({ to, icon: Icon, label, on, count }) => (
              <button type="button" key={to} className={`tn-link ${on ? 'on' : ''}`} aria-current={on ? 'page' : undefined} title={label} onClick={() => go(to)}>
                <Icon size={18} strokeWidth={on ? 2.4 : 2} aria-hidden="true" /><span className="tn-lbl">{label}</span>
                {count > 0 && <i className="tn-count" aria-label={`${count}`}>{count}</i>}
              </button>
            ))}
          </nav>
          <div className="tn-actions">
            {actions}
            <NavMenu className="tn-overflow" label={t('Menu', 'मेन्यू')} triggerClass="icon-btn" trigger={<Menu size={20} aria-hidden="true" />}>
              {(close) => <MenuItems items={items} close={close} />}
            </NavMenu>
            <NavMenu className="tn-profile" label={menuLabel} triggerClass="tn-avatar" trigger={menuTrigger}>
              {(close) => <>{header}<MenuItems items={menu} close={close} /></>}
            </NavMenu>
          </div>
        </div>
      </header>
      <nav className="bottomnav tn-bottom" aria-label={navLabel}>
        {bottomItems.map(({ to, icon: Icon, label, on, count }) => (
          <button type="button" key={to} className={`bn-item ${on ? 'on' : ''}`} aria-current={on ? 'page' : undefined} onClick={() => go(to)}>
            <span className="bn-ico"><Icon size={20} strokeWidth={on ? 2.4 : 2} aria-hidden="true" />{count > 0 && <i className="tn-count">{count}</i>}</span><span>{label}</span>
          </button>
        ))}
        <NavMenu className="bn-more" up label={t('More', 'और')} triggerClass="bn-item" trigger={<><span className="bn-ico"><MoreHorizontal size={20} aria-hidden="true" /></span><span>{t('More', 'और')}</span></>}>
          {(close) => <>{header}<MenuItems items={menu} close={close} /></>}
        </NavMenu>
      </nav>
    </>
  );
}
