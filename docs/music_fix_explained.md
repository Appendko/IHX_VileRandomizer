# The X stage music fix, explained simply

A plain-language summary of what the music fix does and how it was built.
The technical details (addresses, experiments) are in `findings.md` and `memory_map.md` §5a.

## 1. The problem

In Vile mode, every stage plays the **same Vile theme**. The "Vile Music Fix" is an ISO patch
that makes each stage play **X's stage theme** instead, but you have to patch your ISO to get it.

**Goal:** get the same result without touching the ISO, by changing the game's memory while it
runs (from the CT or the Python tool).

## 2. How the game plays stage music

Think of a **jukebox with a playlist card**:

- When a stage loads, the game copies all of that stage's sounds from the disc into memory:
  the music and every sound effect.
- It also fills in a **playlist card** (a small table in memory). Each line says "sound number N
  is at this memory address and is this long". **Line 0 is the stage theme.**
- Whenever the music starts (stage start, after every death), the game reads line 0 of the card
  and plays whatever is at that address.

So the game never asks *which* song it is. It just plays whatever line 0 points to.

## 3. The trick

1. Read X's stage theme for that stage **from your own ISO file** (the same file PPSSPP is
   running).
2. Copy it into an **empty spot in the PSP's memory**.
3. **Edit line 0 of the playlist card** so it points to that copy.

From then on the game plays X's theme by itself: it loops it and replays it after each death,
with no further help. Nothing from the hack is shipped: the music comes from your own ISO.

## 4. The timing problem (why the first version failed)

When a stage starts, the game first plays a short **jingle**. It only writes the final address
into line 0 at the **very end of the jingle**, a split second before the theme starts. The first
version edited line 0 too early, and the game overwrote the edit right away.

The fix: during the jingle, the game has already written a "**where it will be**" value that it
later turns into the address. The tool changes *that* value instead. When the game fills in
line 0, it computes the address of **our** copy itself.

## 5. The "empty spot" and why it's safe

The copy needs about 1 MB of memory that the game doesn't use. A large area was **all zeros in
every memory snapshot** taken in many different situations, on both JP and US, and watching it
live showed nothing ever reading or writing it.

That's strong evidence, not proof, so the fix protects itself:

- It writes there **only if the area is empty** (or holds its own earlier copy). If anything
  else is there, it does nothing and you hear the normal Vile music.
- While the copy is in use, it **keeps comparing** it. If anything changes it, it puts the Vile
  theme back and stops for that session.

Worst case: you hear the normal Vile music, not noise.

## 6. What exists now

- **CT:** a new checkbox, "X stage music in Vile stages (reads your .iso)". It finds your ISO
  from PPSSPP's recent files (or from the `MUSIC_ISO` setting in the table script).
- **Python:** `python tools/music_fix.py` does the same thing. With `--guard` it also reports if
  the game ever touches that memory area (to the console and to `music_guard.log`).
- Works on **JP and US**, for all 8 Maverick stages, plus Flame Mammoth's stage with frozen lava
  (after Chill Penguin is beaten, the game loads it as a separate stage with its own files).
  Central Highway is left alone, like the original patch. The Sigma stages already play the same
  music in both modes, so there is nothing to change there.

## 7. How it was tested

- **Listened to in the game**, JP and US, in Cheat Engine and with the Python tool: every Maverick
  stage, frozen-lava Flame Mammoth, respawns (the X theme comes back), and switching the option
  off and on inside a stage (the change is heard from the next respawn).
- **Not checked yet:** a full playthrough with `python tools/music_fix.py --guard` running (boss
  fights, cutscenes, the ending). The guard reports if the game ever touches the memory area of
  the copy; so far it never has.
- If you hear the Vile theme where an X theme should play, or the option's line says
  "OFF for this session", please report it with that line's text.
