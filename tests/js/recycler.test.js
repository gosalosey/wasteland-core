'use strict';
const test = require('node:test');
const assert = require('node:assert');
const path = require('path');
const r = require(path.join(__dirname, '..', '..', 'resources', '[wasteland]', 'wasteland_recycler', 'html', 'recycler.js'));

const items = [
    { uid: 'a', count: 10, quality: 1, yields: [{ name: 'scrap_metal', label: 'Scrap metal', per: 0.5 }] },
    { uid: 'b', count: 1, quality: 0.5, yields: [{ name: 'scrap_metal', label: 'Scrap metal', per: 3 }, { name: 'gun_parts', label: 'Gun parts', per: 2 }] },
];

test('recycler: totals add up the hopper like the server does', () => {
    const t = r.totals({ a: 6, b: 1 }, items);
    assert.deepStrictEqual(t.map((x) => [x.name, x.count]), [['scrap_metal', 5], ['gun_parts', 1]]);
    assert.deepStrictEqual(r.totals({}, items), []);
});

test('recycler: run time is clamped and the hopper is pruned to what is carried', () => {
    const d = { secondsPerItem: 0.6, minSeconds: 2, maxSeconds: 12 };
    assert.strictEqual(r.seconds(1, d), 2);
    assert.strictEqual(r.seconds(100, d), 12);
    assert.deepStrictEqual(r.prune({ a: 20, z: 3 }, items), { a: 10 });
});
