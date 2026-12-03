# NPC voices

Story characters (Hollis, Tomas, Crane, Rook) speak their dialogue, and the camp
traders (general, medic, gunsmith) and the tailor say a greeting when you open
their shop. The voices are AI-made recordings, generated offline with
[Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M) (Apache 2.0) and shipped
as `.ogg` files in `wasteland_ui/html/voice/`. Players and servers need nothing extra.

The game's own chatter is switched off on these NPCs so it does not talk over them.

## Changing or adding lines

Lines are matched by their exact text. A line with no recording is just shown,
silently. After changing dialogue (`story.lua`) or greetings (`greet` in
`camps.lua` shops and `tailor.lua`), re-run the generator; it only makes lines
that are new and removes recordings of lines that are gone:

```
py -3.11 -m venv voicegen
voicegen/Scripts/python -m pip install torch --index-url https://download.pytorch.org/whl/cpu
voicegen/Scripts/python -m pip install kokoro soundfile
voicegen/Scripts/python tools/voices/make_voices.py
```

(about 1 GB of downloads, once). Voices per NPC are set in `VOICES` at the top of
`tools/voices/make_voices.py`.

Other modules can speak a recorded line with `exports.wasteland_ui:Say(text)`
(`Say(nil)` stops it), or `WastelandUI.say(text)` from a screen script.
