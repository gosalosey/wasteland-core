"""Makes the spoken story lines (AI voices, Kokoro TTS, runs offline).

Reads every NPC line from wasteland_config/config (story.lua, the shop
greetings in camps.lua and tailor.lua), speaks each one
with that NPC's voice and saves wasteland_ui/html/voice/<id>.ogg plus
index.json (shown text -> file). Lines already made are skipped; files of
lines that no longer exist are removed. Re-run after changing the dialogue.

Setup once (outside the repo):
    py -3.11 -m venv voicegen
    voicegen/Scripts/python -m pip install torch --index-url https://download.pytorch.org/whl/cpu
    voicegen/Scripts/python -m pip install kokoro soundfile
Run:
    voicegen/Scripts/python tools/voices/make_voices.py
"""
import hashlib
import json
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RES = os.path.join(ROOT, 'resources', '[wasteland]')
CFG = os.path.join(RES, 'wasteland_config', 'config')
OUT = os.path.join(RES, 'wasteland_ui', 'html', 'voice')
LUA = os.environ.get('LUA', r'C:\Users\Jay\AppData\Local\Programs\Lua\bin\lua.exe')
if not os.path.exists(LUA):
    LUA = 'lua'

# Kokoro voice and speed per story NPC id. Others get DEFAULT.
VOICES = {
    'hollis': ('am_michael', 0.95),   # older radio man, warm, a bit tired
    'crane': ('bm_george', 0.92),     # corporate, cold, British
    'tomas': ('am_puck', 1.05),       # young, scared
    'rook': ('am_onyx', 0.95),        # deep, soldier
    'shop_general': ('am_eric', 1.0),
    'shop_medic': ('am_liam', 1.0),
    'shop_gunsmith': ('am_fenrir', 0.95),
    'tailor': ('af_heart', 1.0),      # the tailor model is a woman
}
DEFAULT = ('am_adam', 1.0)


def lines():
    out = subprocess.run([LUA, os.path.join(os.path.dirname(__file__), 'list_lines.lua'),
                          os.path.join(CFG, 'story.lua'), os.path.join(CFG, 'camps.lua'), os.path.join(CFG, 'tailor.lua')],
                         capture_output=True, text=True, encoding='utf-8', check=True).stdout
    for row in out.splitlines():
        npc, text = row.split('\t', 1)
        yield npc, text.replace('\\n', '\n')


def spoken(text):
    t = re.sub(r'^[A-Z][\w. ]{0,20}:\s*', '', text)        # "Hollis: ..." -> "..."
    return t.replace('\n', ' ').replace('"', '').strip()


def main():
    os.makedirs(OUT, exist_ok=True)
    todo, index = [], {}
    for npc, text in lines():
        voice, speed = VOICES.get(npc, DEFAULT)
        say = spoken(text)
        fid = hashlib.sha1(f'{voice}|{speed}|{say}'.encode('utf-8')).hexdigest()[:12]
        index[text] = fid + '.ogg'
        if not os.path.exists(os.path.join(OUT, fid + '.ogg')):
            todo.append((voice, speed, say, fid))

    if todo:
        import numpy as np
        import soundfile as sf
        from kokoro import KPipeline
        pipe = KPipeline(lang_code='a', repo_id='hexgrad/Kokoro-82M')   # 'a' = American English (handles b* voices too)
        for i, (voice, speed, say, fid) in enumerate(todo, 1):
            audio = [np.asarray(a) for _, _, a in pipe(say, voice=voice, speed=speed)]
            sf.write(os.path.join(OUT, fid + '.ogg'), np.concatenate(audio), 24000, format='OGG', subtype='VORBIS')
            print(f'[{i}/{len(todo)}] {voice}: {say[:70]}')

    keep = set(index.values())
    for f in os.listdir(OUT):
        if f.endswith('.ogg') and f not in keep:
            os.remove(os.path.join(OUT, f))
            print('removed old', f)
    with open(os.path.join(OUT, 'index.json'), 'w', encoding='utf-8', newline='\n') as fh:
        json.dump(index, fh, ensure_ascii=False, indent=1, sort_keys=True)
    print(f'{len(index)} lines, {len(todo)} new')


if __name__ == '__main__':
    sys.exit(main())
