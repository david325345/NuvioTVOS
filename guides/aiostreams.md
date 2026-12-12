# AIOStreams in Nuvio

AIOStreams puts many stream add-ons (Torrentio, Comet, MediaFusion, debrid stores, Usenet add-ons and more) together into one add-on, with one set of filters, one sort order and one look for every stream. Nuvio on Apple TV can use it in two ways:

- **Built into Nuvio**: the original AIOStreams runs on the Apple TV itself (Settings › Integrations › AIOStreams). Nothing to host. You configure it from a computer on the same network.
- **A hosted AIOStreams**: an instance on the web (a public one, ElfHosted, or your own server), added to Nuvio as an ordinary add-on.

## Built into Nuvio

### What you need first
- A computer or phone with a web browser, on the same network as the Apple TV.
- Optional: the API key of your debrid service (TorBox, Real-Debrid, AllDebrid, Premiumize…) and a TMDB API key. Without debrid, P2P add-ons still work.

### Steps
1. On the Apple TV, open Settings › Integrations › AIOStreams (the card under Plugins) and select **Start AIOStreams**. The first start downloads and unpacks AIOStreams, which takes a while. The status then reads **Running**.
2. The window shows the address of the **configuration page** and a QR code: `http://<the Apple TV's address>:8767/stremio/configure`. Open it in a browser on the computer, or scan the QR code with a phone. It is a configuration page, not an add-on address. It opens only while the AIOStreams window is open on the Apple TV.
3. On the configuration page, go through the menus on the left:
   - **Services**: enter your debrid API key (the cogwheel on the service's row). Add a TMDB key if you have one.
   - **Addons**: in the **Marketplace** tab, add the add-ons you want, for example Torrentio, Comet, MediaFusion or StremThru Torz. The **Nuvio plugins** card makes Nuvio's own JavaScript plugins available inside AIOStreams: turn on Through AIOStreams in each plugin's settings first (see the plugins guide).
   - **Filters**, **Sorting** and **Formatter** are optional; the defaults work. A common tweak: turn on the **Deduplicator** in Filters.
   - **Save & Install**: choose a **password** and select **Create**. Keep the password and the UUID AIOStreams then shows; you need them to edit the configuration later.
4. Back on the Apple TV, Nuvio notices the saved configuration and adds the AIOStreams add-on by itself ("Addon added"). There is no add-on link to copy. **Use the AIOStreams Addon** turns it on or off.
5. Open a movie or an episode: AIOStreams' streams are in the stream list next to your other add-ons.

To change the configuration later, open the AIOStreams window on the Apple TV again, open the configuration page and sign in with the UUID and password.

### Settings in the AIOStreams window
- **Start AIOStreams**: starts it (shown while it isn't running). The first start downloads and unpacks AIOStreams; it then runs until Nuvio is closed.
- **Start with Nuvio**: runs AIOStreams whenever Nuvio runs. Otherwise select Start AIOStreams after each start of Nuvio.
- **Use the AIOStreams Addon**: its streams and catalogs next to your add-ons, on this Apple TV only. Before a configuration is saved it reads "Save a configuration on the page and Nuvio adds the addon".
- **Keep the configuration page address**: the address and QR code stay the same while the Apple TV keeps its network address, so a bookmark keeps working (a fixed address for the Apple TV in the router keeps it so). Off: a new address each time.
- Version: **Check for updates** looks for a newer AIOStreams; **Update AIOStreams** installs it while the current one keeps running, and it takes over at the next start of Nuvio. **Use the previous version** goes back to the one before, from the next start.
- **Source**: where AIOStreams is installed from: AIOStreams' official image (default), another image, or the address of a package (aio.tar.gz); from the next start. **Restore the default source** goes back to the official image.
- **Save to Nuvio Account**: keeps these settings and the configuration with its password in this profile of the Nuvio account, so a reinstall or another Apple TV gets them back. Each Apple TV still runs its own AIOStreams.
- **Anime searches** (with the AniList integration): which ids Nuvio sends AIOStreams for an anime (the AniList id, the IMDb/Kitsu id, or both).
- **Node.js memory limit** (By Apple TV, or a fixed 1024, 768 or 512 MB): how far AIOStreams' memory may grow before Node.js frees it, from the next start. tvOS closes Nuvio when Nuvio and AIOStreams together pass its limit. By Apple TV uses half of what tvOS still allows Nuvio when AIOStreams starts (384–1024 MB).
- **Detailed AIOStreams log**: every request in the log, not only warnings and errors (from the next start). The window also shows the status, start times, memory and the log.
- **Test Node.js only**: runs a short Node.js test without AIOStreams (memory, WebAssembly, files, network). Close and reopen Nuvio afterwards to start AIOStreams.

### Templates (for example Tamtaro's)
On the configuration page: **Save & Install** › **Import Template**, paste the template's link (Tamtaro's: `https://git.tamtaro.de/complete.json`), follow its steps (sources, keys, languages) and save. A full template replaces the whole configuration; a partial one changes only its part (filters, formatter).

### Problems
- **The first search after a start is slow**: that's normal, the next ones are faster. Start with Nuvio gets AIOStreams ready before you search.
- **"Started, but not answering"** or **"Node.js stopped"**: close Nuvio completely (press the TV button twice and swipe Nuvio up) and open it again. AIOStreams can only restart together with Nuvio.
- **No AIOStreams streams**: check that Use the AIOStreams Addon is on, that the configuration has add-ons in Addons › Installed, and that the debrid key is valid.
- **Nuvio closes while searching**: a very large configuration may need more memory than the Apple TV allows. Try a lower Node.js memory limit or fewer add-ons.
- **The configuration page doesn't open**: the AIOStreams window must be open on the Apple TV, and the computer on the same network.

## A hosted AIOStreams
1. Open the instance's configuration page in a browser (an address ending in `/stremio/configure`) and configure it the same way: Services, Addons, then Save & Install › Create.
2. Select **Install** › **Copy URL** to get the add-on's link (it ends in `manifest.json`).
3. On the Apple TV: Settings › Integrations › Add-ons › **Add-on URL**, enter the link (an iPhone near the Apple TV offers to type for it, so you can paste) and add it. **Add-on Name** is optional.
4. Optional: Settings › Playback › Source Filters & Sorting › **Preserve Addon Results & Order** shows AIOStreams' results in its own order, without Nuvio's filtering.
