# Add-ons and plugins

Nuvio gets its catalogs, streams and subtitles from Stremio add-ons and from plugins.

## Add a Stremio add-on
1. Get the add-on's install link from its website. It ends in `manifest.json` or starts with `stremio://`. If the add-on has a configuration page (debrid key, languages, quality), configure it there first: the link then holds your choices.
2. On the Apple TV: Settings › Integrations › Add-ons › **Add-on URL**, enter the link and add it. An iPhone near the Apple TV offers to type for it, so you can paste the link there. **Add-on Name** is optional.
3. Add-ons sync with your Nuvio account, so other devices signed in to the same profile get them too. **Refresh Add-ons** reloads them.

A catalog add-on (for example Cinemeta) fills Home and the search; a stream add-on gives the streams when you open a title. You need at least one of each.

## Plugins
Plugins are providers written in JavaScript that run on the Apple TV.
1. Settings › Integrations › Plugins › **Repository URL**: enter the link to a plugin repository (a `manifest.json`, a GitHub link, or a CloudStream repository).
2. Keep **Use Plugins** on. **Update Automatically** downloads new versions at most once a day.

The repository list syncs with your Nuvio account; each plugin's settings stay on this Apple TV.

## Many add-ons at once
AIOStreams puts many stream add-ons into one, with shared filters and sorting. It can run inside Nuvio on the Apple TV: see the AIOStreams guide.

## Where the streams come from
- Settings › Playback › Source Filters & Sorting decides how Nuvio filters and orders the streams. **Preserve Addon Results & Order** keeps each add-on's own results and order (good with AIOStreams).
- Settings › Layout & Discovery › Stream List changes how the stream list looks.

## Problems
- **"No addons installed"**: add a catalog add-on and a stream add-on.
- **An add-on returns nothing**: open its configuration page on its website again, check its keys, install the new link if it changed, then Refresh Add-ons.
- **An add-on's link doesn't work**: the link must be the add-on's manifest (`…/manifest.json`), not its website or its configuration page.
