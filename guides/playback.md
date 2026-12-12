# Player and playback

Where: Settings › Playback. The player, what happens around playback (next episode, trailers, skipping), seek previews and the player's buttons. Stream choice and sorting are in the streams guide; audio and subtitle languages in the subtitles guide; audio and video processing in its own guide.

## Player & Audio/Video
- **Player Engine** (default Auto; choices Auto, AetherEngine, MPVKit): Auto plays with AetherEngine and falls back to MPVKit once if a file won't play. Force one when a file plays badly in the other. Audio and video processing works only with AetherEngine.
- **External Player** (default Nuvio (Built-in); choices Infuse, Native Player, nPlayer, Outplayer, SenPlayer, VidHub, VLC): hands streams to another installed player app. Native Player needs version 1.1.3 or later.
- **Forward Subtitles Externally** (on): sends your preferred add-on subtitles to Infuse or VLC with the stream.
- **Frame Rate Matching** (default Always; choices Off, On start/stop, Always): switches the TV's refresh rate to the video's. Apple TV's own Settings › Video and Audio › Match Content › Match Frame Rate must be on too.
- **Buffer Profile** (default Auto; choices Auto, Conservative, Medium, Large, Max, Ultra): how much of the stream is kept ahead. AetherEngine stores stream segments on disk, MPVKit caches packets on disk. Larger helps unstable connections and big files.
- **Audio & Video Processing**: opens the processing settings (see the audio and video processing guide).
- **Generated Subtitles (English)** (off): on-device English speech-to-text subtitles for English audio when the file has no English dialogue track (a download of about 230 MB on first use; AetherEngine only).

## Playback Behavior
- **Auto-Play Next Episode** (on): plays the next episode when one ends; the Next Episode prompt can cancel it.
- **Post-Play Recommendations** (on): at the end of a movie or series, recommendations with trailer previews and quick play.
- **Show current time** (on): the Apple TV's clock in the player while paused.
- **Show estimated finish time** (on): when the video will end, in the controls.
- **Show loading status** (on): step-by-step progress while the player starts.
- **Shuffle for all series** (off): the Shuffle button normally shows only on shows with stand-alone episodes (sitcoms); on shows it on every series.

## Chapters & Skip
- **Opening & Ending on the Timeline** (off): colors the opening and ending on the timeline. **Opening Color** and **Ending Color**: their colors (also their badges in Chapters).
- Automatic skipping (all off): **Intro / Opening**, **Recap**, **Outro / Ending**, **End Credits** (keeps post-credits scenes). They skip only where Nuvio knows the segment; without that data nothing is skipped.

## Trailers & Previews
- **Autoplay Trailers** (on): previews start after the focus settles on a card. **Trailer Delay** (default 7 s, 0–15).
- **Background Trailers** (off): trailers in the background of details pages.
- **Card Trailer Sound** (off): sound for focused-card trailers. **Trailer Sound**: sound for details, post-play and the Grid hero trailers.
- **Trailer Source** (default Auto; also Trailerio only, add-on trailers only, YouTube only): Auto prefers trailers the add-ons give, then Trailerio, IMDb or YouTube by language.
- **Trailer Language** (default Auto; App Language or a language): independent of the TMDB language. Auto uses English when TMDB trailers are off.

## Seeking Previews
- **Seeking Preview** (on): thumbnails while scrubbing.
- **Previews Beyond the Buffer** (off): also loads thumbnails from the server during playback over a second connection while the buffer is healthy. Off: only while paused.
- **Use Seekr** (off) with **Seekr API Key**: ready-made thumbnails for movies and series from seekr.tv (key from seekr.tv/join).

## Player Buttons
Where: Playback › Player Buttons (Manage), Transport Controls. Turn on or off and order the buttons in the player: PiP, Episodes, Sources, Subtitles, Audio, Speed and Engine Switch. **Reset** restores the default.

## InSight
Where: Playback › InSight Sections (Manage). The InSight panel opens during playback with tabs: Chapters, AutoSubSync, Info, Scene (what's on screen), Up Next, Watch Party. **Enable InSight** allows the panel; the tabs can be turned off and reordered. **Reset** restores the default order and turns InSight on.

## Problems
- **A file won't play or stutters**: try the other Player Engine, a larger Buffer Profile, or another stream. 4K AV1 can be heavy for older Apple TVs (see Prefer Hardware Decoded Streams in the streams guide).
- **The TV doesn't switch frame rate**: turn on Match Content › Match Frame Rate in the Apple TV's settings and keep Frame Rate Matching on.
- **Thumbnails missing while playing**: previews load from the buffer; turn on Previews Beyond the Buffer, or pause to load them.
