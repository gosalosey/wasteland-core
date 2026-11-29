// wasteland_vehicles :: html/check.js
// "Check vehicle": a panel over the car. Every part: how it is, what fixes
// it, and whether you carry that (✓ / ✗).
// Data: { name, fuel, tank, engine, body (0-1000), bike, hasLock, locked,
//         parts = { battery, engine (bool), wheels, wheelsMax, cond = { battery, engine, tyres = [] } },
//         cap (toolkit limit %), carrying = { item: count }, labels = { item: label }, pos = { x, y } (0-1) }

(function () {
    'use strict';

    // Pure (unit-tested with Node): the rows of the panel.
    // Row: { name, status, level: ok|low|bad, fixes = [{ item, label, have }] }
    function rows(d) {
        const c = (d.parts && d.parts.cond) || {};
        const p = d.parts || {};
        const carry = d.carrying || {};
        const labels = d.labels || {};
        const cap = d.cap || 80;
        const fix = (item) => ({ item: item, label: labels[item] || item, have: (carry[item] || 0) > 0 });
        const level = (pct) => (pct <= 0 ? 'bad' : pct < 50 ? 'low' : 'ok');
        const out = [];
        // a part that can be missing, worn, or fine
        function part(name, fitted, pct, item) {
            if (!fitted) { out.push({ name: name, status: 'Missing', level: 'bad', fixes: [fix(item)] }); return; }
            const v = Math.floor(pct == null ? 100 : pct);
            const fixes = [];
            if (v < 100) fixes.push(fix(item));
            if (v < cap) fixes.unshift(fix('vehicle_repair_kit'));
            out.push({ name: name, status: v + '%', level: level(v), fixes: fixes });
        }
        part('Battery', p.battery, c.battery, 'car_battery');
        part('Engine parts', p.engine, c.engine, 'engine_parts');
        const names = d.bike ? ['Front tyre', 'Rear tyre'] : ['Front left tyre', 'Front right tyre', 'Rear left tyre', 'Rear right tyre'];
        names.forEach((n, i) => part(n, i < (p.wheels || 0), (c.tyres || [])[i], 'car_wheel'));
        const fuel = Math.round(d.fuel || 0);
        const tank = d.tank || 50;
        out.push({ name: 'Fuel', status: fuel + ' / ' + tank + ' L', level: fuel <= 0 ? 'bad' : fuel < tank * 0.25 ? 'low' : 'ok',
            fixes: fuel < tank - 0.5 ? [Object.assign(fix('jerry_can'), { label: (labels.jerry_can || 'Jerry can') + ' (with fuel)', have: !!carry.jerry_can_fuel })] : [] });
        [['Engine', d.engine], ['Body', d.body]].forEach((e) => {
            const v = Math.floor(Math.max(0, e[1] == null ? 1000 : e[1]) / 10);
            out.push({ name: e[0], status: v + '%', level: v <= 10 ? 'bad' : v < 50 ? 'low' : 'ok', fixes: v < 99 ? [fix('vehicle_repair_kit')] : [] });
        });
        if (d.hasLock) out.push({ name: 'Lock', status: d.locked ? 'Locked' : 'Unlocked', level: d.locked ? 'low' : 'ok',
            fixes: d.locked ? [fix('lockpick')] : [] });
        else out.push({ name: 'Lock', status: 'None', level: 'ok', fixes: [fix('vehicle_lock')] });
        return out;
    }

    // Can it be driven? The first thing stopping it, or null.
    function blocker(d) {
        const p = d.parts || {};
        const c = p.cond || {};
        if (!p.battery) return 'No battery';
        if (!p.engine) return 'No engine parts';
        if ((p.wheels || 0) < (p.wheelsMax || (d.bike ? 2 : 4))) return 'Wheels missing';
        if ((d.fuel || 0) <= 0) return 'No fuel';
        if (c.battery != null && c.battery <= 0) return 'Battery dead';
        if (c.engine != null && c.engine <= 0) return 'Engine parts worn out';
        if ((d.engine == null ? 1000 : d.engine) <= 100) return 'Engine wrecked';
        return null;
    }

    if (typeof module === 'object' && module.exports) {
        module.exports = { rows: rows, blocker: blocker };
        return;
    }

    const UI = window.WastelandUI;
    const h = UI.h;
    let st;

    function place() {
        const pos = st.data.pos;
        if (!pos) { st.panel.style.visibility = 'hidden'; return; }
        st.panel.style.visibility = 'visible';
        st.panel.style.left = (pos.x * 100) + '%';
        st.panel.style.top = (pos.y * 100) + '%';
    }

    function render() {
        const d = st.data;
        st.panel.innerHTML = '';
        const why = blocker(d);
        st.panel.appendChild(h('div', { class: 'wvc-head' },
            h('div', { class: 'wvc-name', text: d.name || 'Vehicle' }),
            h('div', { class: 'wvc-drive ' + (why ? 'is-bad' : 'is-ok'), text: why ? 'Will not run: ' + why : 'Ready to drive' })));
        const list = h('div', { class: 'wvc-rows' });
        rows(d).forEach((r) => {
            const fixes = h('div', { class: 'wvc-fixes' });
            r.fixes.forEach((f) => fixes.appendChild(h('span', { class: 'wvc-fix ' + (f.have ? 'is-have' : 'is-need'),
                text: (f.have ? '✓ ' : '✗ ') + f.label })));
            list.appendChild(h('div', { class: 'wvc-row' },
                h('span', { class: 'wvc-dot is-' + r.level }),
                h('span', { class: 'wvc-part', text: r.name }),
                h('span', { class: 'wvc-status is-' + r.level, text: r.status }),
                fixes));
        });
        st.panel.appendChild(list);
        st.panel.appendChild(h('div', { class: 'wvc-foot', text: '✓ you have it · ✗ you need it · walk away to close' }));
        place();
    }

    UI.registerScreen('vehCheck', {
        mount: function (el, data) {
            st = { data: data, panel: h('div', { class: 'wvc-panel' }) };
            el.appendChild(st.panel);
            el.appendChild(h('style', { text: CSS }));
            render();
        },
        update: function (data) {
            if (data.pos !== undefined && Object.keys(data).length === 1) { st.data.pos = data.pos; place(); return; }
            st.data = Object.assign(st.data, data);
            render();
        },
        unmount: function () { st = null; },
    });

    const CSS = [
        '.wvc-panel { position: absolute; transform: translate(-50%, -100%); width: 340px; pointer-events: none; padding: 10px 12px;',
        '  background: rgba(14,14,12,0.88); border: 1px solid rgba(214,186,140,0.18); border-radius: 10px; box-shadow: 0 10px 30px rgba(0,0,0,0.55);',
        '  color: #ece8da; font-size: 12px; }',
        '.wvc-head { display: flex; flex-direction: column; gap: 2px; margin-bottom: 6px; }',
        '.wvc-name { font-size: 15px; font-weight: 600; }',
        '.wvc-drive { font-size: 12px; font-weight: 600; } .wvc-drive.is-ok { color: #8fd46a; } .wvc-drive.is-bad { color: #ff7a66; }',
        '.wvc-rows { display: flex; flex-direction: column; gap: 3px; }',
        '.wvc-row { display: grid; grid-template-columns: 10px 1fr auto; column-gap: 6px; align-items: center; }',
        '.wvc-dot { width: 8px; height: 8px; border-radius: 50%; } .wvc-dot.is-ok { background: #7fc75a; } .wvc-dot.is-low { background: #d6b23c; } .wvc-dot.is-bad { background: #e0533f; }',
        '.wvc-status { font-weight: 600; } .wvc-status.is-ok { color: #9be27a; } .wvc-status.is-low { color: #e6c35a; } .wvc-status.is-bad { color: #ff7a66; }',
        '.wvc-fixes { grid-column: 2 / 4; display: flex; flex-wrap: wrap; gap: 4px; }',
        '.wvc-fixes:empty { display: none; }',
        '.wvc-fix { font-size: 11px; padding: 1px 6px; border-radius: 4px; }',
        '.wvc-fix.is-have { background: rgba(127,199,90,0.18); color: #a9e58a; } .wvc-fix.is-need { background: rgba(224,83,63,0.16); color: #ff9c8c; }',
        '.wvc-foot { margin-top: 6px; font-size: 10px; color: rgba(236,232,218,0.45); text-align: center; }',
    ].join('\n');
})();
