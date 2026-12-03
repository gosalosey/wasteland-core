// wasteland_ui :: html/voice.js
// NPC voice lines: plays the recorded AI voice of a line of text, if there is
// one (made by tools/voices/make_voices.py into html/voice/, with index.json
// mapping the shown text to its file). One line at a time; a new line or
// say(null) stops the last one. Lines without a recording stay silent.

(function (global) {
    'use strict';

    function createVoice(opts) {
        let index = null;          // text -> file, once loaded
        let loading = null;
        let current = null;
        let wanted = null;         // the last line asked for (the index may still be loading)

        function load() {
            if (!loading) {
                loading = Promise.resolve(opts.fetchIndex()).then((i) => { index = i || {}; }, () => { index = {}; });
            }
            return loading;
        }

        function stop() {
            if (current) { try { current.pause(); } catch (e) { /* gone */ } }
            current = null;
        }

        function say(text) {
            stop();
            wanted = text || null;
            if (!wanted) return Promise.resolve(false);
            return load().then(() => {
                if (wanted !== text) return false;            // something else was said meanwhile
                const file = index[text];
                if (!file) return false;
                current = opts.makeAudio(opts.base + file);
                current.volume = opts.volume == null ? 0.85 : opts.volume;
                const p = current.play();
                if (p && p.catch) p.catch(() => {});
                return true;
            });
        }

        return { say: say, stop: stop, load: load };
    }

    if (typeof module === 'object' && module.exports) { module.exports = { createVoice: createVoice }; return; }

    global.WastelandVoice = createVoice({
        base: 'voice/',
        fetchIndex: () => fetch('voice/index.json').then((r) => (r.ok ? r.json() : {})),
        makeAudio: (src) => new Audio(src),
    });
})(typeof window !== 'undefined' ? window : this);
