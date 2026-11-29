// Vehicle HUD logic (node --test tests/js/vehicles.test.js).

'use strict';

const test = require('node:test');
const assert = require('node:assert');
const path = require('node:path');

const hud = require(path.join(__dirname, '..', '..', 'resources', '[wasteland]', 'wasteland_vehicles', 'html', 'hud.js'));

test('speed in km/h or mph', () => {
    assert.deepStrictEqual(hud.speedText(25, true), { value: '90', unit: 'km/h' });
    assert.deepStrictEqual(hud.speedText(25, false), { value: '56', unit: 'mph' });
    assert.strictEqual(hud.speedText(-3, true).value, '0');
});

test('fuel, engine and body levels; lock and warning', () => {
    const v = hud.view({ speed: 0, fuel: 6, tank: 50, engine: 300, body: 900, hasLock: true, locked: true, warning: 'There is no battery.' });
    assert.strictEqual(v.fuel.text, '6 / 50 L');
    assert.strictEqual(v.fuel.level, 'critical');
    assert.strictEqual(v.engine.level, 'low');
    assert.strictEqual(v.body.text, '90%');
    assert.strictEqual(v.lock, 'Locked');
    assert.strictEqual(v.warning, 'There is no battery.');
    assert.strictEqual(hud.view({ fuel: 60, tank: 50 }).fuel.fill, 100);
});

test('layout: size limits, default position, screen fractions', () => {
    assert.strictEqual(hud.clampScale(3), 1.8);
    assert.strictEqual(hud.clampScale(0.1), 0.6);
    assert.strictEqual(hud.clampScale('x'), 1);
    assert.strictEqual(hud.clampScale(1.234), 1.23);
    assert.deepStrictEqual(hud.normalizeLayout(null), { x: null, y: null, scale: 1 });
    assert.deepStrictEqual(hud.normalizeLayout({ x: 0.5 }), { x: null, y: null, scale: 1 });
    assert.deepStrictEqual(hud.normalizeLayout({ x: 2, y: -1, scale: 1.5 }), { x: 1, y: 0, scale: 1.5 });
    const box = { w: 200, h: 100 }, scr = { w: 1200, h: 700 };
    assert.strictEqual(hud.toPixels({}, box, scr), null);
    assert.deepStrictEqual(hud.toPixels({ x: 0.5, y: 1 }, box, scr), { left: 500, top: 600 });
    assert.deepStrictEqual(hud.toFractions(500, 600, box, scr), { x: 0.5, y: 1 });
    assert.deepStrictEqual(hud.toFractions(-50, 9999, box, scr), { x: 0, y: 1 });
});

test('HUD parts: percent, colour level, flat and missing', () => {
    const v = hud.view({ parts: { engine: 72, battery: 0, tyres: [88, 30, 10, -1] } });
    assert.strictEqual(v.parts.engine.text, '72%');
    assert.strictEqual(v.parts.battery.level, 'broken');
    assert.strictEqual(v.parts.tyres[1].level, 'low');
    assert.strictEqual(v.parts.tyres[2].level, 'critical');
    assert.strictEqual(v.parts.tyres[3].level, 'missing');
    assert.strictEqual(hud.view({}).parts, null);
});

const check = require(path.join(__dirname, '..', '..', 'resources', '[wasteland]', 'wasteland_vehicles', 'html', 'check.js'));

test('check panel: missing parts, what fixes them, and whether you carry it', () => {
    const d = { fuel: 0, tank: 50, engine: 1000, body: 950, parts: { battery: false, engine: true, wheels: 3, wheelsMax: 4, cond: { engine: 30, tyres: [90, 100, 100] } },
        carrying: { car_wheel: 1, vehicle_repair_kit: 0, jerry_can: 1, jerry_can_fuel: false }, labels: { car_battery: 'Car battery' } };
    const rows = check.rows(d);
    const row = (n) => rows.find((r) => r.name === n);
    assert.strictEqual(row('Battery').status, 'Missing');
    assert.deepStrictEqual(row('Battery').fixes.map((f) => [f.label, f.have]), [['Car battery', false]]);
    assert.strictEqual(row('Engine parts').level, 'low');
    assert.deepStrictEqual(row('Engine parts').fixes.map((f) => f.item), ['vehicle_repair_kit', 'engine_parts']);
    assert.strictEqual(row('Rear right tyre').status, 'Missing');
    assert.strictEqual(row('Rear right tyre').fixes[0].have, true);
    assert.strictEqual(row('Front right tyre').fixes.length, 0);
    assert.strictEqual(row('Fuel').fixes[0].have, false); // a can, but empty
    assert.strictEqual(row('Lock').status, 'None');
    assert.strictEqual(check.blocker(d), 'No battery');
    assert.strictEqual(check.blocker({ fuel: 10, engine: 1000, parts: { battery: true, engine: true, wheels: 2, wheelsMax: 2, cond: {} }, bike: true }), null);
});
