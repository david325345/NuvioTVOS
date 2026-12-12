# Subtitles and audio languages

Languages: Settings › Playback › Audio & Subtitle Languages and AutoSubSync. Look: Settings › Subtitle Style. Translation with AI: see the AI guide.

## Audio & Subtitle Languages
- **Preferred Audio**: the audio language picked by default (System follows the Apple TV).
- **Preferred Secondary Audio**: the language preferred when choosing a second source. **Prioritize Audio Language in Secondary Sources** (on): sources in that language go first instead of sorting by video quality first.
- **Preferred Subtitle**: any number of languages, in order of priority. The first one found is turned on.
- **Forced Subtitles** (on): uses forced subtitles (signs, foreign dialogue) when a matching track exists.
- **Prefer External Subtitles** (off): add-on subtitles before the file's own when both are in your language.
- **Preferred Subtitle Format** (default Auto; Text, SRT, ASS, VTT, PGS): which format to take when several tracks match; falls back if it isn't there.
- **ASS/SSA Override** (default Off; Strip, Scale, Force): Off keeps the subtitle's own styling and positions (anime signs). Strip turns dialogue into the app's style; Scale keeps the layout and adjusts size; Force applies the app's style everywhere.
- **Secondary Subtitle Position** (default Auto; Top, Above Primary, Bottom, Stacked Above Primary): where a second subtitle track shows when two are on. Auto puts it at the bottom when the first is ASS signs and songs, and at the top when it's dialogue.

## AutoSubSync
Lines add-on subtitles up with the timing of the subtitles inside the video (MKV). Only the subtitle being played is checked; it switches to the synced copy within seconds, and a different intro or a cut scene gets a shift of its own. Works with debrid, Usenet and media servers.
- **Use AutoSubSync** (off).
- **AutoSubSync Tolerance** (0, 100, 200, 300 or 500 ms): corrections this small or smaller are ignored.
- The original timing stays available in the player's subtitle settings; the InSight panel has an AutoSubSync tab.

## Subtitle Style
Where: Settings › Subtitle Style. The look of text subtitles. ASS subtitles keep their own styling unless ASS/SSA Override changes it.
- Text: **Font** (default System; Rounded, Serif, Monospaced, Trebuchet MS, Helvetica Neue, Futura, Avenir Next, Georgia, Menlo, Courier New, and your custom fonts), **Text Size** (default 100 %, 5–220 %), **Bold** (off), **Letter Spacing** (default 0, −8 to 40), **Text Color** (default white), **Text Opacity** (default 100 %, 20–100 %).
- Position: **Screen Position** (Bottom or Top), **Vertical Position** (default 20; higher moves captions away from the edge), **Horizontal Margin** (default 25, 0–200).
- Outline: **Outline** (on), **Outline Color** (default black), **Outline Thickness** (default 2, 1–6).
- Background: **Background** (off) draws a box behind the text, **Background Color** (default black), **Background Opacity** (default 65 %, 10–100 %).
- **Reset Defaults**: clears every value on the screen.

## Presets
Where: Subtitle Style › Presets (Manage). Six built-in styles (Classic, Outline Text, Large Text, Yellow on Black, Solid Black, Transparent Background) and your own.
- Select a preset to load and edit it. **New Preset Name** and **Save Current Style as New Preset** create one from the current look; **Rename Style** renames one; presets can be moved and deleted.
- **Reset All Styles to Defaults**: restores the six built-in styles.

## Custom Fonts
Where: Subtitle Style › Custom Fonts (in the Text group). Your own fonts for subtitles.
- **Add Fonts**: open the page shown (address and QR code) on a phone or computer on the same network and send TTF, OTF or TTC files, or a ZIP with fonts. **Keep the Same Address** (on) lets you bookmark it; **New Address** makes a new one (the old one stops working).
- **From a Link**: a font file or ZIP from the web, or a GitHub, Dropbox, Google Drive or Google Fonts link.
- **Your Fonts**: the fonts added; they appear in the Font list.

## Problems
- **Subtitle out of sync**: turn on AutoSubSync (for add-on subtitles), or shift it in the player's subtitle settings.
- **Anime signs in the wrong place or style**: keep ASS/SSA Override Off.
- **No subtitle turns on**: check Preferred Subtitle has your language and Match Subtitle Language is on (Playback › Smart Stream Selection).
