# What goes online

Everything in the shell that sends something off this machine: what is sent, where to, when, and how to stop it.
Checked against the code on 2026-12-28. Change this file with the code: a new address in `services/`, `modules/` or `tools/`
that is not named here fails `tools/data-flows-check.mjs`.

Everything else stays here: text and QR reading (Lens), notes, activity history, clipboard, usage counts, agents.
There is no telemetry and no account of ours.

## On its own, while something shows it

| Feature | Sent | To | When | Off |
|---|---|---|---|---|
| Covers (`cover-fetch.py`, `art-prefetch.py`) | artist, album and title | iTunes (`itunes.apple.com`), Deezer (`api.deezer.com`), `musicbrainz.org`, `coverartarchive.org` | a song without a cover plays or is listed; new music in the library, only while the library is open | Settings › System › Activity privacy › Online music lookups |
| Covers a player names itself | a request for that picture | the `https` address the player gives | that song plays | the same switch |
| Lyrics (`lyrics-fetch.py`) | artist, title, album, length | `lrclib.net` | something that shows lyrics is open or on, and a named song plays | the same switch, or no lyrics |
| Artist pages (`artist-info.py`) | artist name | `musicbrainz.org`, `www.wikidata.org`, `en.wikipedia.org`, `coverartarchive.org` | the artist page of Inkwell or the Artist wiki widget is open, or Spoken news is on with "About the band that plays" and a new band starts | the same switch |
| Weather (`weather.py`) | the place you set, else the city of the time zone (never the position of the computer); then its coordinates | `geocoding-api.open-meteo.com` once a place, `api.open-meteo.com` | every 30 minutes while a weather module or widget shows | take the module off |
| Updates (`check-updates.sh`) | what `checkupdates` and `yay` send: a request for the package lists, and the names of your AUR packages | the pacman mirrors, `aur.archlinux.org` | every 30 minutes while the updates module or the Command Deck shows, or Spoken news is on with its system updates | take the module off, and Settings › Panels › News › System updates too |
| Spoken news (`news.py`) | a request for the feed, as any reader sends; for a channel you add, its page; the numbers of the 12 Steam games you played last, without your account | the sources you added: their own sites, `www.youtube.com`, `bsky.app`, `github.com`, the Lemmy server of a group (`lemmy.world`, `lemmy.ml`), and of the suggested ones `archlinux.org`, `mshibanami.github.io`, `github.blog`, `feeds.npr.org`, `feeds.megaphone.fm`, `audioboom.com`, `www.atlasobscura.com`, `www.gamingonlinux.com`, `www.phoronix.com`, `hnrss.org`, `www.quantamagazine.org`; for a #topic its words go to `news.google.com`; `store.steampowered.com`; for a cool fact `en.wikipedia.org`, which gets nothing of yours | off until you switch it on; then every 15 minutes to 3 hours, as you set | Settings › Panels › News; the games and the facts have their own switches there |
| Pictures of the news (`news.py picture`) | a request for the picture, as any browser sends | where the story keeps it: its own site or that site's picture server, YouTube's for a video | the Front page widget is on a display and Spoken news is on; once for each of the 8 stories on it, kept for a week in `~/.cache/chameleon/news` | Settings › Panels › News › Pictures on the Front page widget |
| The website you're on (`news-site.py`) | the name of the site (`github`), never the page; the browser's history is read on this computer | `en.wikipedia.org` | off until you switch it on; then a site opened in the last 3 minutes, once a week for each, 45 minutes between two | Settings › Panels › News › The story of the website you're on |
| GitHub activity (`github-activity.py`) | a query for your own contributions, with the sign-in of `gh` | `api.github.com` | every 15 minutes while the widget shows | take the widget off, or `gh auth logout` |

Music lookups never send the titles of browser tabs or bare file names. Answers are kept on disk, so a song is asked for once.

## Only when you press it

| Feature | Sent | To | What it says beforehand |
|---|---|---|---|
| Google Lens (`lens.sh`) | the picture you selected, or the whole screenshot from its pop-up | `lens.google.com`, then the browser opens the results | "GOOGLE LENS: uploads the crop, opens the results"; the pop-up's button says it sends the picture. If the upload fails the picture is only copied, for you to paste |
| Song ID (`song-id.sh`) | a sound fingerprint of 8 seconds of what the speakers play, not the sound; the recording is deleted | Shazam, through `songrec` | the button's name, and "THEN ASKING SHAZAM" while it listens |
| Translate in the launcher (`launcher-translate.py`) | the text after `tr` | `translate.googleapis.com`; `api.mymemory.translated.net` only if you allowed it and Google fails | "Press Enter to translate with Google"; typing alone sends nothing |
| Web search and links in the launcher | the words, or the address | `www.google.com`, or that address, in your browser | the row names it |
| Wallhaven (`wallhaven.py`) | search words, filters, your key if you saved one | `wallhaven.cc` and its picture servers | the tab names it. The key stays in `~/.local/state/chameleon/wallhaven.json`, readable by you only |
| Pinterest and other galleries (`gallery-dl`, `pinterest-wall.py`) | the link you paste | `pinterest.com`, `i.pinimg.com`, or the site of that link | the page names it |
| Send to phone (Stash) | the file or text | your phone, over the local network (LocalSend) | the button names it |
| Follow a podcast by its name (`news.py`) | the words you typed | `itunes.apple.com` | the box asks for a podcast's name |
| Links in widgets | the address | `github.com`, `musicbrainz.org`, in your browser | it is a link |
| Upgrade | what `yay -Syu` sends | the pacman mirrors, `aur.archlinux.org` | a terminal opens |

## Downloads: something is fetched, nothing of yours is sent

| Feature | From | When |
|---|---|---|
| Installer and updates (`install.sh`, `git pull`) | `raw.githubusercontent.com`, `github.com`, the pacman mirrors | you run it |
| Subject finder of the Ash figure (`subject-helper.sh`) | `github.com`, PyPI | you press its button |
| MilkDrop presets of the visualiser screen (`milkdrop.sh`) | `github.com`, your package sources | you choose them in the installer, in Settings or on the screen |
| Voices of the spoken news (`station.sh voices`) | `github.com`, PyPI | you press "Download the voices" |
| Radio station (`integrations/radio/station.sh`) | `github.com`, `nodejs.org`, PyPI, `auth.docker.io` and `registry-1.docker.io` (the AI model) | you set the radio up, or add its AI or its ears |

The radio's phone calls run on this machine, and so does its news show, which reads what the spoken news found (`news.json` in `~/.local/state/chameleon`); while you listen to it, your news sources are looked at too when the spoken news is off. They leave it only if you name another AI server in the radio's own settings; that server then also gets the long news stories, to make them shorter.

## Not ours to switch

Apps and players you use with the shell (a browser, Spotify, MPD streams, `hyprimate`) have their own connections.
The Zen start page asks nothing online by itself; the browser does.
