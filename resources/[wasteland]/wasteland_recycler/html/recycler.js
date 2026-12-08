// wasteland_recycler :: html/recycler.js
// Recycler screen. Left: what you carry that can be recycled (click to load
// one, Shift-click or right-click to load all). Right: the hopper, what the
// load gives back (live), and the Recycle button.
// Data: { title, items = [{ uid, name, label, image, count, quality, worn, yields = [{ name, label, image, per }] }],
//         maxLoad, secondsPerItem, minSeconds, maxSeconds }
// Update: { items?, running? (seconds), done?, message?, ok?, got? = [{ name, label, image, count }] }

(function () {
    'use strict';

    // ------------------------------------------------------------------
    // Pure helpers (unit-tested with Node; same maths as shared/rules.lua)
    // ------------------------------------------------------------------

    function amount(per, count, q) { return Math.floor(per * count * (q == null ? 1 : q) + 0.5); }

    // hopper: { [uid]: count }; items: the list from the server.
    // -> [{ name, label, image, count }] biggest first
    function totals(hopper, items) {
        const byName = {};
        (items || []).forEach((it) => {
            const n = hopper[it.uid];
            if (!n) return;
            it.yields.forEach((y) => {
                const got = amount(y.per, n, it.quality);
                if (got <= 0) return;
                const t = byName[y.name] || (byName[y.name] = { name: y.name, label: y.label, image: y.image, count: 0 });
                t.count += got;
            });
        });
        return Object.keys(byName).map((k) => byName[k]).sort((a, b) => b.count - a.count || (a.label < b.label ? -1 : 1));
    }

    function seconds(total, d) {
        return Math.max(d.minSeconds || 0, Math.min(d.maxSeconds || 0, total * (d.secondsPerItem || 0)));
    }

    // Keep the hopper to what is still carried.
    function prune(hopper, items) {
        const out = {};
        (items || []).forEach((it) => { if (hopper[it.uid]) out[it.uid] = Math.min(hopper[it.uid], it.count); });
        return out;
    }

    if (typeof module === 'object' && module.exports) {
        module.exports = { amount: amount, totals: totals, seconds: seconds, prune: prune };
        return;
    }

    // ------------------------------------------------------------------
    // Screen
    // ------------------------------------------------------------------

    const UI = window.WastelandUI;
    const h = UI.h;
    let st;

    const GEAR = '<svg viewBox="0 0 24 24" width="100%" height="100%"><path fill="currentColor" d="M19.4 13a7.5 7.5 0 0 0 0-2l2.1-1.6-2-3.5-2.5 1a7.6 7.6 0 0 0-1.7-1L15 3.3h-4l-.4 2.6a7.6 7.6 0 0 0-1.7 1l-2.5-1-2 3.5L6.6 11a7.5 7.5 0 0 0 0 2l-2.1 1.6 2 3.5 2.5-1a7.6 7.6 0 0 0 1.7 1l.4 2.6h4l.4-2.6a7.6 7.6 0 0 0 1.7-1l2.5 1 2-3.5zM13 15.5a3.5 3.5 0 1 1 0-7 3.5 3.5 0 0 1 0 7z" transform="translate(-1 0)"/></svg>';

    function img(src, cls) {
        const el = h('img', { class: cls, draggable: false });
        if (src) el.src = src; else el.classList.add('is-missing');
        el.addEventListener('error', () => { el.removeAttribute('src'); el.classList.add('is-missing'); });
        return el;
    }

    function gear(cls) {
        const g = h('div', { class: 'wrc-gear ' + (cls || '') });
        g.innerHTML = GEAR;
        return g;
    }

    function find(uid) { return st.data.items.filter((i) => i.uid === uid)[0]; }
    function loaded() { return Object.keys(st.hopper).filter((u) => st.hopper[u] > 0); }
    function loadCount() { return loaded().reduce((n, u) => n + st.hopper[u], 0); }

    function add(it, n) {
        if (st.running) return;
        const cur = st.hopper[it.uid] || 0;
        if (!cur && loaded().length >= (st.data.maxLoad || 20)) {
            flash('The hopper takes ' + st.data.maxLoad + ' different items at a time.', false);
            return;
        }
        st.hopper[it.uid] = Math.max(0, Math.min(it.count, cur + n));
        if (!st.hopper[it.uid]) delete st.hopper[it.uid];
        st.got = null;
        render();
    }

    function setCount(it, n) {
        if (st.running) return;
        n = Math.max(0, Math.min(it.count, Math.floor(Number(n) || 0)));
        if (n) st.hopper[it.uid] = n; else delete st.hopper[it.uid];
        st.got = null;
        render();
    }

    function flash(text, ok) {
        st.message = text || '';
        st.ok = ok;
        if (st.msgEl) {
            st.msgEl.textContent = st.message;
            st.msgEl.className = 'wrc-msg' + (st.message ? (ok ? ' is-ok' : ' is-error') : '');
        }
    }

    function quality(it) {
        if (!it.worn) return null;
        const pct = Math.round(it.quality * 100);
        const bar = h('div', { class: 'wrc-q' }, h('div', { class: 'wrc-qfill' }));
        bar.firstChild.style.width = pct + '%';
        bar.firstChild.style.background = pct > 70 ? 'var(--wl-ok)' : pct > 55 ? '#d8b24a' : 'var(--wl-accent)';
        bar.title = 'Condition: worn items give back less (' + pct + '%)';
        return bar;
    }

    function card(it) {
        const inHopper = st.hopper[it.uid] || 0;
        const left = it.count - inHopper;
        const c = h('div', { class: 'wrc-card' + (inHopper ? ' is-loaded' : '') + (left <= 0 ? ' is-empty' : '') },
            h('div', { class: 'wrc-cardimg' }, img(it.image, 'wrc-img')),
            it.count > 1 && left > 0 ? h('div', { class: 'wrc-count', text: 'x' + left }) : null,
            inHopper ? h('div', { class: 'wrc-badge', text: inHopper > 1 ? inHopper + ' in' : 'in' }) : null,
            h('div', { class: 'wrc-cardname', text: it.label }),
            quality(it));
        c.title = it.label + '  →  ' + it.yields.map((y) => y.label).join(', ') +
            '\nClick: load one · Shift-click or right-click: load all';
        c.addEventListener('click', (e) => add(it, e.shiftKey ? it.count : 1));
        c.addEventListener('contextmenu', (e) => { e.preventDefault(); add(it, it.count); });
        return c;
    }

    function hopperRow(it) {
        const n = st.hopper[it.uid];
        const field = h('input', { class: 'wl-input wrc-num', attrs: { type: 'number', min: '0', max: String(it.count) } });
        field.value = String(n);
        field.addEventListener('change', () => setCount(it, field.value));
        const yields = it.yields.map((y) => {
            const got = amount(y.per, n, it.quality);
            return got > 0 ? got + ' ' + y.label : null;
        }).filter(Boolean).join(' · ');
        return h('div', { class: 'wrc-row' },
            img(it.image, 'wrc-rowimg'),
            h('div', { class: 'wrc-rowtext' },
                h('div', { class: 'wrc-rowname', text: it.label }),
                h('div', { class: 'wrc-rowyield', text: yields ? '→ ' + yields : 'too little to give anything yet' })),
            h('div', { class: 'wrc-step' },
                h('button', { class: 'wl-btn wrc-mini', text: '−', onclick: () => setCount(it, n - 1) }),
                field,
                h('button', { class: 'wl-btn wrc-mini', text: '+', onclick: () => setCount(it, n + 1) }),
                it.count > 1 ? h('button', { class: 'wl-btn wrc-mini', text: 'All', onclick: () => setCount(it, it.count) }) : null),
            h('button', { class: 'wrc-x', text: '✕', attrs: { title: 'Take out' }, onclick: () => setCount(it, 0) }));
    }

    function chip(o, i) {
        const c = h('div', { class: 'wrc-chip' }, img(o.image, 'wrc-chipimg'), h('div', { class: 'wrc-chipn', text: '×' + o.count }),
            h('div', { class: 'wrc-chiplabel', text: o.label }));
        c.style.animationDelay = (i * 70) + 'ms';
        return c;
    }

    function render() {
        const d = st.data;
        const items = d.items || [];
        // Only the first draw plays the intro animations; redraws (count changes) must not flash.
        if (st.root.firstChild) st.root.classList.add('wrc-settled');
        st.root.innerHTML = '';

        // Left: your items
        const search = h('input', { class: 'wl-input wrc-search', attrs: { type: 'text', placeholder: 'Search your items…' } });
        search.value = st.search || '';
        const grid = h('div', { class: 'wrc-grid' });
        const q = (st.search || '').toLowerCase();
        const shown = items.filter((it) => !q || it.label.toLowerCase().indexOf(q) >= 0);
        shown.forEach((it) => grid.appendChild(card(it)));
        if (!items.length) {
            grid.appendChild(h('div', { class: 'wrc-empty' }, h('div', { class: 'wrc-emptyicon', text: '♻' }),
                h('div', { text: 'Nothing in your bags can be recycled.' }),
                h('div', { class: 'wl-hint', text: 'Bring cans, tools, weapons, clothes, car parts and junk you find while looting.' })));
        } else if (!shown.length) {
            grid.appendChild(h('div', { class: 'wrc-empty' }, h('div', { text: 'No item matches “' + st.search + '”.' })));
        }
        search.addEventListener('input', () => {
            st.search = search.value;
            const pos = search.selectionStart;
            render();
            const s2 = st.root.querySelector('.wrc-search');
            s2.focus();
            s2.setSelectionRange(pos, pos);
        });
        const left = h('div', { class: 'wrc-left' },
            h('div', { class: 'wrc-sectionhead' }, h('span', { text: 'Your items' }), h('span', { class: 'wrc-dim', text: items.length + ' recyclable' })),
            search, grid,
            h('div', { class: 'wrc-tip', text: 'Click to load one · Shift-click or right-click to load all' }));

        // Right: hopper, yield, run
        const rows = loaded().map(find).filter(Boolean);
        const hopper = h('div', { class: 'wrc-hopper' });
        rows.forEach((it) => hopper.appendChild(hopperRow(it)));
        if (!rows.length) {
            hopper.appendChild(h('div', { class: 'wrc-hopperempty' }, gear('is-idle'),
                h('div', { text: 'The hopper is empty' }), h('div', { class: 'wl-hint', text: 'Pick items on the left to load them.' })));
        }

        const out = st.got ? st.got : totals(st.hopper, items);
        const yieldBox = h('div', { class: 'wrc-yield' + (st.got ? ' is-got' : '') });
        out.forEach((o, i) => yieldBox.appendChild(chip(o, i)));
        if (!out.length) yieldBox.appendChild(h('div', { class: 'wl-hint wrc-yieldnone', text: 'What you get back shows here.' }));

        const total = loadCount();
        const secs = seconds(total, d);
        const go = h('button', { class: 'wl-btn wrc-go', onclick: () => {
            const load = loaded().map((u) => ({ uid: u, count: st.hopper[u] }));
            if (!load.length || st.running) return;
            flash('', true);
            st.api.post('recycle', { load: load });
        } }, gear('wrc-gogear'), h('span', { text: total ? 'Recycle ' + total + ' item' + (total === 1 ? '' : 's') : 'Recycle' }));
        go.disabled = !total || !!st.running;
        const clear = UI.button('Clear', () => { if (!st.running) { st.hopper = {}; st.got = null; render(); } });
        clear.disabled = !total || !!st.running;

        const run = h('div', { class: 'wrc-run' + (st.running ? ' is-on' : '') },
            h('div', { class: 'wrc-runlabel' }, gear('wrc-rungear'), h('span', { text: 'Shredding…' })),
            h('div', { class: 'wrc-bar' }, h('div', { class: 'wrc-barfill' })));
        if (st.running) {
            const fill = run.querySelector('.wrc-barfill');
            const elapsed = Date.now() - st.runStart;
            fill.style.transition = 'none';
            fill.style.width = Math.min(100, elapsed / (st.running * 10)) + '%';
            requestAnimationFrame(() => requestAnimationFrame(() => {
                fill.style.transition = 'width ' + Math.max(0, st.running * 1000 - elapsed) + 'ms linear';
                fill.style.width = '100%';
            }));
        }

        st.msgEl = h('div', { class: 'wrc-msg' + (st.message ? (st.ok ? ' is-ok' : ' is-error') : ''), text: st.message || '' });

        const right = h('div', { class: 'wrc-right' },
            h('div', { class: 'wrc-sectionhead' }, h('span', { text: 'Hopper' }),
                h('span', { class: 'wrc-dim', text: rows.length + ' / ' + (d.maxLoad || 20) })),
            hopper,
            h('div', { class: 'wrc-arrow' }, h('span'), h('b', { text: st.got ? 'RECOVERED' : 'YOU GET' }), h('span')),
            yieldBox,
            run,
            st.msgEl,
            h('div', { class: 'wrc-foot' },
                h('div', { class: 'wrc-time', text: total ? '≈ ' + (Math.round(secs * 10) / 10) + ' s' : '' }),
                clear, go));

        const panel = h('div', { class: 'wrc-panel' + (st.running ? ' is-running' : '') },
            h('div', { class: 'wrc-head' },
                gear('wrc-logo'),
                h('div', { class: 'wrc-titles' }, h('div', { class: 'wrc-title', text: 'Scrap Recycler' }),
                    h('div', { class: 'wrc-sub', text: d.title || '' })),
                h('button', { class: 'wrc-close', text: '✕', attrs: { title: 'Close (Esc)' }, onclick: () => st.api.post('close') })),
            h('div', { class: 'wrc-body' }, left, right),
            h('div', { class: 'wrc-stripes' }));
        st.root.appendChild(panel);
        const g = st.root.querySelector('.wrc-grid');
        g.scrollTop = st.gridScroll || 0;
        g.addEventListener('scroll', () => { st.gridScroll = g.scrollTop; });
    }

    function onKey(e) { if (e.key === 'Escape' && st && !st.running) st.api.post('close'); }

    UI.registerScreen('recycler', {
        mount: function (el, data, api) {
            st = { root: h('div', { class: 'wrc-root' }), data: data, api: api, hopper: {}, search: '', got: null, running: 0 };
            el.appendChild(st.root);
            el.appendChild(h('style', { text: CSS }));
            document.addEventListener('keydown', onKey);
            render();
        },
        update: function (data) {
            if (data.items) { st.data.items = data.items; st.hopper = prune(st.hopper, data.items); }
            if (data.running) { st.running = data.running; st.runStart = Date.now(); st.got = null; }
            if (data.done) {
                st.running = 0;
                if (data.ok) { st.hopper = {}; st.got = data.got || []; }
            }
            if (data.message !== undefined) { st.message = data.message || ''; st.ok = !!data.ok; }
            render();
        },
        unmount: function () { document.removeEventListener('keydown', onKey); st = null; },
    });

    const CSS = `
.wrc-root { position: absolute; inset: 0; display: flex; align-items: center; justify-content: center;
  background: radial-gradient(ellipse at center, rgba(0,0,0,0.35), rgba(0,0,0,0.7)); font-family: var(--wl-font); color: var(--wl-text); }
.wrc-panel { position: relative; width: min(1040px, 94vw); height: min(660px, 88vh); display: flex; flex-direction: column; overflow: hidden;
  border-radius: 14px; border: 1px solid rgba(214,186,140,0.18);
  background:
    linear-gradient(180deg, rgba(255,240,210,0.045), rgba(255,240,210,0) 140px),
    repeating-linear-gradient(135deg, rgba(255,255,255,0.012) 0 2px, transparent 2px 7px),
    rgba(18,16,13,0.95);
  box-shadow: 0 30px 80px rgba(0,0,0,0.7), inset 0 1px 0 rgba(255,240,210,0.07); animation: wrc-in 220ms ease-out; }
.wrc-settled .wrc-panel, .wrc-settled .wrc-row, .wrc-settled .wrc-card { animation: none !important; }
@keyframes wrc-in { from { opacity: 0; transform: translateY(10px) scale(0.985); } to { opacity: 1; transform: none; } }
.wrc-panel::before { content: ""; position: absolute; top: 0; left: 0; right: 0; height: 3px;
  background: linear-gradient(90deg, transparent, var(--wl-accent) 20%, var(--wl-accent-strong) 50%, var(--wl-accent) 80%, transparent); }
.wrc-stripes { position: absolute; left: 0; right: 0; bottom: 0; height: 6px; opacity: 0.55;
  background: repeating-linear-gradient(135deg, #d9a72b 0 12px, #1b1813 12px 24px); }
.wrc-head { display: flex; align-items: center; gap: 14px; padding: 18px 22px 14px; border-bottom: 1px solid rgba(214,186,140,0.1); }
.wrc-gear { display: inline-block; color: var(--wl-accent); }
.wrc-logo { width: 34px; height: 34px; filter: drop-shadow(0 0 8px var(--wl-accent-glow)); }
.is-running .wrc-logo, .wrc-rungear, .is-running .wrc-gogear { animation: wrc-spin 1.1s linear infinite; }
@keyframes wrc-spin { to { transform: rotate(360deg); } }
.wrc-titles { flex: 1; }
.wrc-title { font-family: var(--wl-font-display); font-size: 22px; font-weight: 700; letter-spacing: 2px; text-transform: uppercase; }
.wrc-sub { color: var(--wl-text-dim); font-size: 12px; letter-spacing: 1px; text-transform: uppercase; margin-top: 2px; }
.wrc-close { width: 34px; height: 34px; border-radius: 8px; border: 1px solid rgba(214,186,140,0.18); background: rgba(0,0,0,0.25);
  color: var(--wl-text-dim); font-size: 15px; cursor: pointer; transition: all 120ms; }
.wrc-close:hover { color: #fff; border-color: var(--wl-accent); background: var(--wl-accent-soft); }
.wrc-body { flex: 1; display: grid; grid-template-columns: 1.25fr 1fr; gap: 18px; padding: 16px 22px 24px; min-height: 0; }
.wrc-left, .wrc-right { display: flex; flex-direction: column; min-height: 0; }
.wrc-sectionhead { display: flex; justify-content: space-between; align-items: baseline; margin-bottom: 10px;
  font-family: var(--wl-font-display); font-size: 13px; font-weight: 700; letter-spacing: 1.5px; text-transform: uppercase; color: var(--wl-accent-strong); }
.wrc-dim { color: var(--wl-text-dim); font-weight: 400; letter-spacing: 0.5px; text-transform: none; font-family: var(--wl-font); }
.wrc-search { margin-bottom: 10px; }
.wrc-grid { flex: 1; overflow-y: auto; display: grid; grid-template-columns: repeat(auto-fill, minmax(104px, 1fr)); gap: 10px;
  align-content: start; padding: 2px 6px 2px 2px; }
.wrc-card { position: relative; border-radius: 10px; padding: 10px 8px 8px; cursor: pointer; user-select: none; text-align: center;
  background: linear-gradient(180deg, rgba(255,240,210,0.05), rgba(0,0,0,0.25)); border: 1px solid rgba(214,186,140,0.12);
  transition: transform 110ms, border-color 110ms, box-shadow 110ms; }
.wrc-card:hover { transform: translateY(-2px); border-color: rgba(240,151,58,0.6); box-shadow: 0 6px 18px rgba(0,0,0,0.4), 0 0 0 1px rgba(240,151,58,0.2); }
.wrc-card:active { transform: translateY(0) scale(0.97); }
.wrc-card.is-loaded { border-color: var(--wl-accent); background: linear-gradient(180deg, rgba(217,130,43,0.18), rgba(0,0,0,0.25)); }
.wrc-card.is-empty .wrc-cardimg, .wrc-card.is-empty .wrc-cardname { opacity: 0.5; }
.wrc-cardimg { height: 56px; display: flex; align-items: center; justify-content: center; }
.wrc-img { max-width: 64px; max-height: 56px; object-fit: contain; filter: drop-shadow(0 4px 6px rgba(0,0,0,0.5)); }
.wrc-img.is-missing, .wrc-rowimg.is-missing, .wrc-chipimg.is-missing { visibility: hidden; }
.wrc-cardname { margin-top: 6px; font-size: 12px; line-height: 1.2; height: 29px; overflow: hidden; }
.wrc-count { position: absolute; top: 6px; right: 7px; font-size: 11px; color: var(--wl-text-dim); font-weight: 700; }
.wrc-badge { position: absolute; top: 6px; left: 6px; padding: 1px 6px; border-radius: 9px; font-size: 10px; font-weight: 700;
  background: var(--wl-accent); color: #1a120a; text-transform: uppercase; }
.wrc-q { height: 3px; margin-top: 6px; border-radius: 2px; background: rgba(255,255,255,0.08); overflow: hidden; }
.wrc-qfill { height: 100%; }
.wrc-tip { margin-top: 8px; font-size: 11px; color: var(--wl-text-dim); text-align: center; }
.wrc-empty { grid-column: 1 / -1; text-align: center; padding: 40px 10px; color: var(--wl-text-dim); display: flex; flex-direction: column; gap: 6px; }
.wrc-emptyicon { font-size: 40px; color: var(--wl-accent); opacity: 0.6; }
.wrc-right { border-radius: 12px; padding: 14px; background: rgba(0,0,0,0.28); border: 1px solid rgba(214,186,140,0.1);
  box-shadow: inset 0 2px 12px rgba(0,0,0,0.35); }
.wrc-hopper { flex: 1; overflow-y: auto; min-height: 90px; display: flex; flex-direction: column; gap: 6px; padding-right: 4px; }
.wrc-hopperempty { margin: auto; text-align: center; color: var(--wl-text-dim); display: flex; flex-direction: column; align-items: center; gap: 4px; }
.wrc-hopperempty .wrc-gear { width: 40px; height: 40px; opacity: 0.35; }
.wrc-row { display: flex; align-items: center; gap: 10px; padding: 7px 8px; border-radius: 8px; background: rgba(255,240,210,0.04);
  border: 1px solid rgba(214,186,140,0.08); animation: wrc-in 160ms ease-out; }
.wrc-rowimg { width: 34px; height: 34px; object-fit: contain; }
.wrc-rowtext { flex: 1; min-width: 0; }
.wrc-rowname { font-size: 13px; font-weight: 600; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.wrc-rowyield { font-size: 11px; color: var(--wl-text-dim); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.wrc-step { display: flex; align-items: center; gap: 3px; }
.wrc-mini { min-width: 26px; height: 26px; padding: 0 6px; font-size: 13px; }
.wrc-num { width: 46px; height: 26px; text-align: center; padding: 0 2px; }
.wrc-x { border: none; background: none; color: var(--wl-text-dim); cursor: pointer; font-size: 13px; padding: 4px; }
.wrc-x:hover { color: var(--wl-danger); }
.wrc-arrow { display: flex; align-items: center; gap: 10px; margin: 12px 0 8px; color: var(--wl-text-dim); font-size: 11px; letter-spacing: 2px; }
.wrc-arrow span { flex: 1; height: 1px; background: linear-gradient(90deg, transparent, rgba(214,186,140,0.3), transparent); }
.wrc-yield { display: flex; flex-wrap: wrap; gap: 8px; min-height: 76px; align-content: flex-start; }
.wrc-yieldnone { margin: auto; }
.wrc-chip { position: relative; width: 78px; padding: 8px 4px 6px; border-radius: 10px; text-align: center;
  background: linear-gradient(180deg, rgba(127,174,90,0.12), rgba(0,0,0,0.2)); border: 1px solid rgba(127,174,90,0.28); }
.wrc-yield.is-got .wrc-chip { animation: wrc-pop 380ms cubic-bezier(.2,1.6,.4,1) both; border-color: rgba(127,174,90,0.6);
  box-shadow: 0 0 16px rgba(127,174,90,0.25); }
@keyframes wrc-pop { from { opacity: 0; transform: scale(0.6) translateY(8px); } to { opacity: 1; transform: none; } }
.wrc-chipimg { width: 38px; height: 34px; object-fit: contain; }
.wrc-chipn { position: absolute; top: 4px; right: 6px; font-weight: 800; font-size: 13px; color: #b9e08f; text-shadow: 0 1px 2px #000; }
.wrc-chiplabel { font-size: 11px; line-height: 1.15; margin-top: 2px; height: 26px; overflow: hidden; }
.wrc-run { max-height: 0; overflow: hidden; opacity: 0; transition: all 200ms; }
.wrc-run.is-on { max-height: 60px; opacity: 1; margin-top: 10px; }
.wrc-runlabel { display: flex; align-items: center; gap: 8px; font-size: 12px; letter-spacing: 1px; text-transform: uppercase; color: var(--wl-accent-strong); }
.wrc-rungear { width: 16px; height: 16px; }
.wrc-bar { margin-top: 6px; height: 10px; border-radius: 5px; overflow: hidden; background: rgba(0,0,0,0.5); border: 1px solid rgba(214,186,140,0.15); }
.wrc-barfill { width: 0; height: 100%; border-radius: 5px;
  background: repeating-linear-gradient(135deg, var(--wl-accent-strong) 0 10px, var(--wl-accent) 10px 20px); background-size: 28px 28px;
  box-shadow: 0 0 12px var(--wl-accent-glow); animation: wrc-move 0.6s linear infinite; }
@keyframes wrc-move { to { background-position: 28px 0; } }
.wrc-msg { min-height: 18px; margin-top: 8px; font-size: 12px; color: var(--wl-text-dim); }
.wrc-msg.is-ok { color: #b9e08f; }
.wrc-msg.is-error { color: #ec7b6f; }
.wrc-foot { display: flex; align-items: center; gap: 8px; margin-top: 6px; }
.wrc-time { flex: 1; font-size: 12px; color: var(--wl-text-dim); }
.wrc-go { display: flex; align-items: center; gap: 8px; height: 42px; padding: 0 22px; font-size: 15px; font-weight: 700; letter-spacing: 1px;
  text-transform: uppercase; color: #1a120a; border: none; border-radius: 9px;
  background: linear-gradient(180deg, var(--wl-accent-strong), var(--wl-accent)); box-shadow: 0 6px 18px rgba(217,130,43,0.35), inset 0 1px 0 rgba(255,255,255,0.3); }
.wrc-go:hover:not(:disabled) { filter: brightness(1.08); box-shadow: 0 8px 24px rgba(240,151,58,0.5), inset 0 1px 0 rgba(255,255,255,0.3); }
.wrc-go:disabled { filter: grayscale(0.7) brightness(0.6); box-shadow: none; cursor: default; }
.wrc-gogear { width: 18px; height: 18px; color: #1a120a; }
`;
})();
