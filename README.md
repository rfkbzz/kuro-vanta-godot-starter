# KURO VANTA Drift Phonk Starter: looping music player for Godot 4

Drop-in music player for Godot 4: **gapless OGG loops, fade in / fade out, equal-power crossfade between tracks, optional bar-synced switching**. Ships with one free drift phonk track so it works the moment you press F5.

> **Music generated with AI (ACE-Step 1.5), disclosed.** Tracks selected and edited by us. KURO VANTA is a virtual artist; no real artist is imitated.

## What's inside

```
kuro-vanta-godot-starter/
  project.godot                  open this folder in Godot to try the demo
  README.md
  (test/ lives inside the addon folder)
  addons/kuro_vanta_music/            <- copy this folder into your own project
    music_loop.gd                the MusicLoop node (class_name MusicLoop)
    demo.tscn / demo.gd          demo scene (buttons + keys 1, 2, S, P)
    LICENSE-CODE.txt             MIT (code)
    audio/03-midnight-touge.ogg  KURO VANTA - Midnight Touge (116 s, 44.1 kHz, loop-ready)
    audio/LICENSE-AUDIO.txt      audio licence
```

## Installation

**Try it:** Godot 4 > Import > select `project.godot` > Run (F5).

**Use it in your game:** copy the `addons/kuro_vanta_music/` folder to the root of your project (`res://addons/kuro_vanta_music/`). Keep that path, or re-open `demo.tscn` and let Godot fix the paths.

## Usage

1. Add a `Node` to your scene and attach `music_loop.gd` (or search "MusicLoop" in Add Node).
2. In the Inspector, fill **Tracks** (name -> OGG), e.g. `"race"` -> `my_race.ogg`.
3. Call it from code:

```gdscript
$MusicLoop.play_track("race")        # fade in from silence, or crossfade from the current track
$MusicLoop.play_track("boss", 0.5)   # custom crossfade time (seconds)
$MusicLoop.stop_music()              # fade out, then stop
$MusicLoop.add_track("menu", preload("res://music/menu.ogg"))
$MusicLoop.track_started.connect(func(t): print("now playing ", t))
```

| Inspector property | Default | Role |
|---|---|---|
| `tracks` | `{}` | name -> AudioStream |
| `autoplay_track` | `""` | track started in `_ready()` |
| `volume_db` | `0` | overall music volume |
| `bus` | `Master` | audio bus (tip: create a `Music` bus for a volume slider) |
| `fade_in_time` / `crossfade_time` / `fade_out_time` | 1.5 / 2.0 / 1.5 s | fade durations |
| `force_loop` | on | sets `loop = true` on OGG/MP3 even if the import option is off |
| `play_while_paused` | on | music and fades keep running when `get_tree().paused = true` |
| `sync_to_bar`, `bpm`, `beats_per_bar` | off, 0, 4 | wait for the next bar line before switching |

**Music across scene changes:** save a scene containing only the MusicLoop node (e.g. `music.tscn`) and add it in Project Settings > Autoload as `Music`, then call `Music.play_track("race")` from anywhere.

### Why it sounds clean

- **Gapless loop:** OGG Vorbis loops without a gap in Godot (MP3 encoders can add padding, i.e. a tiny silence at the loop point). The bundled 116 s track is edited so its end flows into its start; no gap or click was heard at the loop point.
- **Equal-power crossfade** (sin/cos curves) instead of a linear volume ramp: no loudness dip halfway through the switch.
- **Interrupt-safe:** spam `play_track()` and fades restart from the current volume, never from zero (limit: two decks, so a third track started mid-crossfade cuts the oldest outgoing one at once). Going back to a track that is still fading out (A -> B -> A) reverses its fade instead of restarting it.
- **Bar-synced switching** (optional): set `bpm` and `sync_to_bar` and the new track enters on the next bar line of the current one, like a DJ transition. Works best when track length is a whole number of bars.

## Licence

- **Code** (`music_loop.gd`, `demo.gd`, `demo.tscn`, `project.godot`): MIT, see `addons/kuro_vanta_music/LICENSE-CODE.txt`.
- **Music** (`audio/03-midnight-touge.ogg`): **CC BY 4.0**, free for commercial and free games, videos and streams, also in open-source repos. Credit "Music: KURO VANTA" and indicate changes. No Content ID registration. See `addons/kuro_vanta_music/audio/LICENSE-AUDIO.txt`.
- **AI disclosure:** Music generated with AI (ACE-Step 1.5), disclosed.

## Known limits

- Godot 4.x only (written for 4.2+); not compatible with Godot 3.
- WAV loops must be enabled in the Import dock (the script warns you); OGG is recommended.
- Fades follow `Engine.time_scale` (slow motion also slows a running fade).
