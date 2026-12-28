# Systemma FM

An unlicensed radio station that broadcasts from inside your computer. Everything runs locally and nothing is sent anywhere. Only this computer can open the page; on a shared computer, that includes its other user accounts.

## Setting it up

There is nothing to install: this folder is part of Chameleon Shell, and the shell sets the radio up the first time you open its panel. It needs a 64-bit Intel or AMD computer with `curl`. Everything goes in your home folder, without root. The first time it fetches about 600 MB, the voices and the speech recogniser, after asking in the panel, where you also choose if you want the AI model (2.5 GB more); a computer that already has the voices fetches nothing. In Settings › Panels › Radio you can later download or remove the AI model and the speech recogniser one by one. The station runs while you listen or have the panel open, and leaves by itself three minutes after that. The log is written while it runs.

After a pull that brings a newer radio, the shell puts it in place by itself, once the radio is off. `station.sh` does the work:

    integrations/radio/station.sh setup        # what the panel does, in a terminal
    integrations/radio/station.sh setup --ai   # also a small AI model for open questions on the phone: 2.5 GB, about 5 GB of memory during a call
    integrations/radio/station.sh add ai       # or: add ears, drop ai, drop ears: one part (ears = phoning in by voice)
    integrations/radio/station.sh voices       # only the voices (400 MB), for the shell's spoken news
    integrations/radio/station.sh stop         # what the switch in Settings › Panels › Radio does: nothing of it runs
    integrations/radio/station.sh remove       # take it all away again, voices included; also a button in Settings › Panels › Radio

The radio also works in a browser: run `systemma-fm`.

## What is on

| Station | What it is | What drives it |
| --- | --- | --- |
| 88.1 | Colonel Panic, in the back room | programs opening, crashing and taking memory, failed services, disks, sleep |
| 94.7 | Gail Force, on lookout | heat, fans, builds, downloads, memory |
| 91.4 | Slow Leak, dub with Mama Cache | memory and network; echoes follow the traffic |
| 96.4 | Breaking Change, the news with Max Buffer | what you follow in the shell (Settings › Panels › News): sites, channels, podcasts, games, people |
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

## The news

Max Buffer reads the headline and the first sentences of a story, or what changed in a game, and does not joke about bad news. With the AI model a long story is first told again in fewer words, on this computer; a version with a number, a name or a quote that the source does not have is thrown away. The model then stays in memory (about 5 GB) while you listen to him. While the spoken news is on, new things also cut into any station as breaking news. On the phone, "What's in the news?" and "Tell me more" are answered from the stories themselves.

## Without a browser

The radio can play with no page open, controlled by another program on your desktop, such as the radio panel in Chameleon Shell. It then uses about 200 MB of memory, and about 700 MB more while the hosts have something new to say. Three minutes after you turn it off, nothing is left running. Playing your own records this way needs `ffmpeg`; talking on the phone needs `pw-record`, which comes with PipeWire.

The remote control is a socket, `$XDG_RUNTIME_DIR/systemma-fm.sock`, that only your user can open. It takes one JSON object per line: `{"do": "on"}`, `off`, `toggle`, `{"do": "tune", "f": 91.4}`, `{"do": "step", "d": 1}`, `{"do": "volume", "v": 0.8}`, `{"do": "records", "v": true}`, `call`, `{"do": "ask", "q": "Why is it slow?"}`, `hold`, `release`, `hang`, `ok`, `again`, `log`, `hello`, `{"do": "breaking", "items": [{"source": …, "title": …, "text": …}]}`. It answers with `{"state": …}` whenever something changes. `systemma-fm start` starts the transmitter if it is not running; it stops by itself after three minutes in which nobody listens.

## Adverts

Every station has advert breaks of two or three, except Null and your own records. There are 63, and each is heard once before any repeats. To write your own, make `~/.config/systemma-fm/adverts.txt` and restart the radio:

    == Dave's Discount Sofas | rock
    *horn
    sales: Dave has too many sofas! Dave has nowhere to sit!
    small: Sofas may contain Dave.

The built-in adverts and jingles are recorded in advance (`systemma_fm/spoken`, made by `make_spoken.py`). Yours are spoken once and then kept in `~/.cache/systemma-fm`, which stays under 200 MB.

The voices, kinds of music and sounds you can use are listed at the top of `systemma_fm/adverts.txt`.

## Settings

`~/.config/systemma-fm/config.json`, all optional. Restart with `systemctl --user restart systemma-fm`.

    {"port": 8893, "music": "/home/you/Music", "ignore": ["name-of-a-program"]}

To use an AI server you already run, such as Ollama, add `"ai": {"url": "http://127.0.0.1:11434/v1", "model": "your-model"}`.

## What it reads

`/proc`, `/sys` and, if your user may read it, the system journal. It uses program names, never command lines, window titles or file names. The last 150 log lines are kept, readable only by you, in `~/.local/state/systemma-fm/log.json`.

## Change it

Raise `VERSION` in `systemma_fm/__init__.py` and in `services/radio/RadioLogic.js` with every change, or running copies stay as they are.

- `systemma_fm/writer.py`: every line the hosts can say. Add sentences to the lists.
- `systemma_fm/shows.py`: the DJs, jingles and callers.
- `systemma_fm/newsroom.py`: the news show. The jokes are written by hand, the stories come from the shell's `news.json`.
- `systemma_fm/adverts.txt` and `adverts.py`: the adverts, and the code that makes their music and sound effects.
- `systemma_fm/machine.py`: what counts as an event.
- `systemma_fm/web/music.js`: the band.
- `systemma_fm/web/hosts.js`: the portraits. Run `node make_faces.js` afterwards, which prints them for the panel.
- `systemma_fm/remote.py` and `player/player.mjs`: the radio without a browser.
- Tests: `python3 -m unittest tests.test_radio`, run in this folder

Voices: Kokoro (Apache 2.0). Speech recognition: Moonshine (MIT) through sherpa-onnx (Apache 2.0). AI: Qwen3 4B (Apache 2.0) through llama.cpp (MIT). Sound without a browser: node-web-audio-api (BSD 3-Clause). Fonts: Big Shoulders Stencil and Familjen Grotesk (Open Font License).
