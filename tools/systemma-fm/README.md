# Systemma FM

An unlicensed radio station that broadcasts from inside your computer. Everything runs locally and nothing is sent anywhere. Only this computer can open the page; on a shared computer, that includes its other user accounts.

It is part of Chameleon Shell: nothing to install. The shell's radio button starts it (`tools/radio.sh start`), and it plays on when the panel closes or the shell restarts.

## What comes with the shell, and what is fetched

The program, the music, the adverts and the jingles are in this folder. It needs Python 3.11 or later, and Node.js 20 or later for the sound.

Git cannot carry the voices the hosts speak their own lines with. **Fetch voices** in the panel, or `tools/radio.sh voices`, downloads them once, about 600 MB, into `~/.local/share/systemma-fm`: the voice engine, its voices, the speech recogniser for phone-ins, and Node.js if the system has none. No root. Until then the hosts' lines are written but not spoken. If the station was installed on its own before, its voices are found there and used.

`tools/radio.sh voices --with-ai` adds a small AI model for open questions on the phone: 2.5 GB more, and about 4 GB of memory during a call.

## What is on

| Station | What it is | What drives it |
| --- | --- | --- |
| 88.1 | Colonel Panic, in the back room | programs opening, crashing and taking memory, failed services, disks, sleep |
| 94.7 | Gail Force, on lookout | heat, fans, builds, downloads, memory |
| 91.4 | Slow Leak, dub with Mama Cache | memory and network; echoes follow the traffic |
| 98.0 | Big Endian Radio, beats with Stack Smash | the cores choose how the loop is chopped |
| 101.3 | The cellar, music made live | CPU sets how hard the band plays, cores write the tune, network and disk add notes and clicks, heat bends the pitch |
| 104.4 | Dead Letter Office, a call-in show with Doctor Deadlock | the programs on your machine phone in with their problems |
| 107.5 | The Night Bus, synths with Vera Volt | processor speed is road speed |
| the static | Null | sudo, wrong passwords, refused connections, zombie processes |

At 101.3 you can switch to your own records. The hosts introduce each song.

Stations show as a question mark on the dial until you have found them. The log is called the ledger.

Emergencies interrupt everything, unless the radio is off, when they are shown without sound: a disk at 97%, a battery at 7%, a processor at 97 °C.

## Phoning in

Press **Phone in**, hold the button and talk, or type. The host of the station you are on answers. It understands English.

- Questions about the computer ("why is it slow?", "what's using my memory?", "what happened last night?") are answered from live readings by ordinary code, so the facts are not made up. These are labelled *from live readings*.
- Anything else goes to the AI model, if you installed it, and is labelled *AI answer*. An answer containing a number it was not given is thrown away, but it can still be wrong about other things.
- Your voice is recognised on this computer and is not kept. The hosts cannot change anything on your machine.

## Without a browser

The radio can play with no page open, controlled by another program on your desktop, such as the radio panel in Chameleon Shell. It then uses about 160 MB of memory and a fraction of one processor core, and nothing at all while it is off. Playing your own records this way needs `ffmpeg`; talking on the phone needs `pw-record`, which comes with PipeWire.

The remote control is a socket, `$XDG_RUNTIME_DIR/systemma-fm.sock`, that only your user can open. It takes one JSON object per line: `{"do": "on"}`, `off`, `toggle`, `{"do": "tune", "f": 91.4}`, `{"do": "step", "d": 1}`, `{"do": "volume", "v": 0.8}`, `{"do": "records", "v": true}`, `call`, `{"do": "ask", "q": "Why is it slow?"}`, `hold`, `release`, `hang`, `ok`, `again`, `log`, `hello`. It answers with `{"state": …}` whenever something changes. `tools/radio.sh start` starts the transmitter if it is not running.

## Adverts

Every station has advert breaks of two or three, except Null and your own records. There are 63, and each is heard once before any repeats. To write your own, make `~/.config/systemma-fm/adverts.txt` and restart the radio:

    == Dave's Discount Sofas | rock
    *horn
    sales: Dave has too many sofas! Dave has nowhere to sit!
    small: Sofas may contain Dave.

The built-in adverts and jingles are recorded in advance (`systemma_fm/spoken`, made by `make_spoken.py`). Yours are spoken once and then kept in `~/.cache/systemma-fm`, which stays under 200 MB.

The voices, kinds of music and sounds you can use are listed at the top of `systemma_fm/adverts.txt`.

## Settings

`~/.config/systemma-fm/config.json`, all optional. Restart it with `tools/radio.sh adopt`.

    {"port": 8893, "music": "/home/you/Music", "ignore": ["name-of-a-program"]}

To use an AI server you already run, such as Ollama, add `"ai": {"url": "http://127.0.0.1:11434/v1", "model": "your-model"}`.

## What it reads

`/proc`, `/sys` and, if your user may read it, the system journal. It uses program names, never command lines, window titles or file names. The last 150 log lines are kept, readable only by you, in `~/.local/state/systemma-fm/log.json`.

## Change it

- `systemma_fm/writer.py`: every line the hosts can say. Add sentences to the lists.
- `systemma_fm/shows.py`: the DJs, jingles and callers.
- `systemma_fm/adverts.txt` and `adverts.py`: the adverts, and the code that makes their music and sound effects.
- `systemma_fm/machine.py`: what counts as an event.
- `systemma_fm/web/music.js`: the band.
- `systemma_fm/web/hosts.js`: the portraits on the page in the browser. The panel has its own, in `modules/radio/hosts`.
- `systemma_fm/remote.py` and `player/player.mjs`: the radio without a browser.
- Tests, from this folder: `python3 -m unittest tests.test_radio`

Voices: Kokoro (Apache 2.0). Speech recognition: Moonshine (MIT) through sherpa-onnx (Apache 2.0). AI: Qwen3 4B (Apache 2.0) through llama.cpp (MIT). Sound without a browser: node-web-audio-api (BSD 3-Clause). Fonts: Big Shoulders Stencil and Familjen Grotesk (Open Font License). `tools/radio.sh remove` deletes everything that was fetched, and the log.
