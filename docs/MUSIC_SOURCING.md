# Music sourcing (task 3.2)

How tracks get into the bundled library (`assets/library/`) legally. The rules
are those of `CLAUDE.md`; this file says how to follow them and how to keep
proof. **You choose and download the tracks; Claude Code processes them**
(`tool/prepare_audio.sh`, task 3.3).

## What is allowed

| License | Bundle? | Condition |
|---|---|---|
| `original` (made by us) | Yes | Entry in the manifest. |
| CC0 / public domain | Yes | Proof saved. |
| CC BY 4.0 | Yes | Credit in the Credits screen (task 3.6). |
| Another license that **explicitly** allows redistribution inside apps | Yes | Quote the sentence in the proof file. |
| CC BY-NC, CC BY-ND, CC BY-SA, "free for videos only", "free with a YouTube credit" | **Never** | Not allowed inside a redistributed app. |
| Anything without a clear license | **Never** | When in doubt, skip the track. |

Other limits: no copyrighted pop music, no remixes or covers of it, no
sampled material, no Content ID claims (check the track's page for them). The
clip is cut to at most 29 s, so a track only needs a good 29-s part.

## Where to look

- **Freesound** (freesound.org): filter by license **Creative Commons 0**.
  Best for nature sounds, loops and short stings. Use the license shown on the
  sound's own page, not the search filter alone.
- **Free Music Archive** (freemusicarchive.org): check the license of **each
  track**; one album can mix licenses. Take CC0 or CC BY only.
- **Incompetech** (Kevin MacLeod): CC BY 4.0 for most tracks; read the license
  line of the track you take. Credit goes in the Credits screen.
- **Pixabay Music**: only after reading the current Pixabay Content License
  (https://pixabay.com/service/license-summary/ and its terms,
  https://pixabay.com/service/terms/) and checking that it allows use inside
  an app that is distributed to others. If a track's page or the terms say it
  cannot be redistributed as a standalone file, or you are not sure, skip it.
  Save the license text as it read on the day.
- **Our own**: tracks we recorded or had an AI tool make for us are
  `original`, once the terms of that tool were read
  (`docs/music_proof/wakemix-alarms.md`).

Not a source: YouTube, Spotify, SoundCloud (without a CC0 or CC BY mark on the
track), game or film rips, "royalty-free" sites whose license forbids
redistribution as a file.

## Proof for every track

For each track keep **in the repo** a small file `docs/music_proof/<id>.md`
(the `id` of the manifest entry) with:

1. The title, artist and the **page URL** of the track.
2. The **license name and its URL** (such as
   https://creativecommons.org/licenses/by/4.0/), as the page shows it.
3. The **date** you checked it (YYYY-MM-DD).
4. For anything other than CC0 or CC BY: the sentence of the license that
   allows redistribution inside apps, quoted.
5. Optionally a screenshot of the license on the page, saved next to it as
   `<id>.png`.

The manifest entry (task 3.4) repeats the license and `sourceUrl`;
`tool/check_licenses.dart` (task 3.5) fails the build when an audio file has no
entry, a disallowed license, or is longer than 29 s.

## How a track becomes a clip

1. Download the original. Keep it **outside the repo** (no originals, no user
   audio in git).
2. Check the license (above) and write the proof file.
3. Give Claude Code the file path, the id, the genre (one of the nine of
   `lib/core/genres.dart`) and the intensity (1 gentle, 2 medium, 3 strong).
4. `tool/prepare_audio.sh` cuts to at most 29 s, fades 0.5 s in and out,
   normalizes loudness, and exports `.mp3` and `.caf`.
5. The manifest entry is added and the license check runs.

## How many

Every genre needs **at least 8 clips** (Phase 3 "Done when"), a mix of
intensities, so an alarm can start gentle and get stronger. Start with the
genres that are easiest to find under CC0 or CC BY (nature, lo-fi, classical,
acoustic, electronic) and fill pop, rock and hip-hop last, as they have the
fewest free tracks.

## Checklist before a track goes in

- [ ] License is `original`, CC0, CC BY 4.0, or quoted as allowing redistribution in apps.
- [ ] Page URL, license URL and date saved in `docs/music_proof/<id>.md`.
- [ ] A 29-s part sounds good and ends cleanly.
- [ ] Not a cover, remix or sample of copyrighted music.
- [ ] CC BY: author name and title are ready for the Credits screen.
