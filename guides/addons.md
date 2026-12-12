# Add-ons and plugins

Nuvio gets its catalogs, streams and subtitles from Stremio add-ons and from plugins. Where: Settings › Integrations › Add-ons and Plugins (the Manage buttons on their cards).

## Add a Stremio add-on
1. Get the add-on's install link from its website. It ends in `manifest.json` or starts with `stremio://`. If the add-on has a configuration page (debrid key, languages, quality), configure it there first: the link then holds your choices.
2. On the Apple TV: Settings › Integrations › Add-ons › **Add-on URL**, enter the link and add it. An iPhone near the Apple TV offers to type for it, so you can paste the link there. **Add-on Name (Optional)** gives it your own title (e.g. AIOStreams 4K).
3. Add-ons sync with your Nuvio account, so other devices signed in to the same profile get them too. **Refresh Add-ons** reloads them from the account without clearing caches.
In the list, each add-on can be turned on or off, moved up or down (the order matters for catalogs and sorting), renamed (**Rename Add-on**) and removed. A profile set to use the primary profile's add-ons shows **Using Primary Profile Add-ons** and can't change them.

A catalog add-on (for example Cinemeta) fills Home and the search; a stream add-on gives the streams when you open a title. You need at least one of each.

## Plugins
Plugins are providers written in JavaScript that run on the Apple TV.
1. Settings › Integrations › Plugins › **Repository URL**: the link to a plugin repository (a `manifest.json`, a GitHub link, or a CloudStream repository: repo.json or plugins.json).
2. **Use Plugins**: asks the enabled providers for streams and subtitles next to your add-ons. Each provider can be turned on or off and has its own settings (API keys, logins), a log and a test.
- **Update Automatically**: new versions of the repositories at most once a day, when Nuvio starts. **Update Repository** updates one now.
- **Developer Mode**: downloads the providers' code again before every search, so changes show without updating the repository.
- **Save to Nuvio Account**: keeps the providers' settings, API keys and passwords included, in this profile of the Nuvio account. Turning it off removes them from the account. The repository list always syncs.
- **Set Up from a Computer**: a page to add repositories, enter API keys, test providers and read their logs in a browser on the same network. **Keep the Same Address** lets you bookmark it (give the Apple TV a fixed IP in the router); **New Address** makes a new code in the address; **Try Again** restarts the page.

## CloudStream plugins
CloudStream extensions also run on the Apple TV. Turning one on downloads it and converts it for Apple TV once (up to a few minutes for big ones). They need **CloudStream Support**, a one-time download of about 40 MB. They give streams for any title and their own catalogs, search and details. **CloudStream Log** shows what the extensions and the engine did (also at /cs3 of the setup page on a computer).

## Many add-ons at once
AIOStreams puts many stream add-ons into one, with shared filters and sorting. It can run inside Nuvio on the Apple TV: see the AIOStreams guide.

## Where the streams come from
- Settings › Playback › Source Filters & Sorting decides how Nuvio filters and orders the streams. **Preserve Addon Results & Order** keeps each add-on's own results and order (good with AIOStreams).
- Settings › Layout & Discovery › Stream List changes how the stream list looks.

## Problems
- **"No addons installed"**: add a catalog add-on and a stream add-on.
- **An add-on returns nothing**: open its configuration page on its website again, check its keys, install the new link if it changed, then Refresh Add-ons.
- **An add-on's link doesn't work**: the link must be the add-on's manifest (`…/manifest.json`), not its website or its configuration page.
- **A plugin gives nothing**: check Use Plugins is on and the provider is enabled, open its settings (some need a key), run its test and read its log.
