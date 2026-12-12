# Guides for Nuvio's Settings Assistant

Short how-to guides the Settings Assistant in Nuvio (tvOS) downloads and gives the AI with a question asked in the Settings search, next to the list of settings. Together they cover every setting of Nuvio's Settings: what it does, its default and choices, what it depends on, common tasks and problems, and the steps outside the app (a website, a provider).

- `guides/index.json`: the guides, each with a title, its file and keywords in English and Czech. Nuvio sends every guide while they fit 48,000 characters together; past that, the ones whose keywords appear in the question, most matching first. Keep keywords specific: a short one that appears inside other words ("nas" in "nastavit") would pick its guide for unrelated questions.
A setting's name is a link to the setting, `[Name](setting:key)`, which Nuvio shows as a button that goes to it (on GitHub it reads as the name). `scripts/link_settings_guides.py` in NuvioTVOS writes them from the settings list: write a setting's name in bold and run it. Raise `version` in `index.json` with every change, so Nuvio downloads the guides again (a guide with a lower version than the app's own isn't used).

- `guides/*.md`: one guide per area. Name settings exactly as the app does, with their path (Settings › Integrations › …).

| Guide | Area |
|---|---|
| account-profiles.md | Account & Profiles |
| appearance.md | Appearance, Custom Poster URL |
| home-layout.md | Layout & Discovery: Home, Continue Watching, Details, Discovery, Home Catalogs, Collections |
| top-shelf.md | Top Shelf |
| stream-list.md | Stream List, Manage Badges |
| playback.md | Player, behavior, chapters and skipping, trailers, seek previews, Player Buttons, InSight |
| audio-video-processing.md | Audio & Video Processing |
| streams-and-sources.md | Smart Stream Selection, Source Filters & Sorting |
| subtitles.md | Audio & subtitle languages, AutoSubSync, Subtitle Style, presets, custom fonts |
| trackers.md | Continue Watching & Scrobbling, Trakt, Simkl, MDBList, WeTrakr, Tracking Add-ons |
| anime.md | AniList, MyAnimeList, Kitsu |
| metadata-ratings.md | TMDB, MDBList ratings |
| debrid-p2p.md | Debrid, P2P BitTorrent |
| media-servers.md | SMB, Jellyfin, Emby, Plex |
| usenet.md | Usenet: providers and indexers, the three ways, why on the Apple TV, what plays, starting time |
| usenet-direct.md | The Usenet Direct plugin: install, indexers, priorities, Titulky.com, through AIOStreams |
| addons.md | Stremio add-ons |
| plugins.md | Plugins, plugins through AIOStreams, CloudStream |
| aiostreams.md | AIOStreams in Nuvio and hosted, Usenet through AIOStreams (NNTP), load on the Apple TV |
| ai-features.md | AI Subtitles, Surprise Me, Settings Assistant, API keys |
| advanced-about.md | Advanced, About, Sideload Updates |

Nuvio downloads the guides from this branch's raw files and keeps them for a day.
