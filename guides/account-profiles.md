# Account and profiles

Where: Settings › Account & Profiles. A Nuvio account syncs profiles, add-ons, library and watch progress between devices. Each profile has its own add-ons, settings, history and connected services (Trakt, Simkl and so on).

## Account
- **Status**, **Email**: whether this Apple TV is signed in to a Nuvio account, and with which email.
- **Sign In**: connect a Nuvio account (scan the QR code with a phone, or sign in). Needed to sync profiles, add-ons and progress with other devices.
- **Sign Out**: removes the Nuvio account from this Apple TV. Shown only while signed in.
- **Reconnect Account**: shown when the session expired. Scan the QR code or sign in again to resume syncing; nothing is lost.
- **Sync Watched State** (on by default): keeps watched history, resume points and library state in the account. Turn it off only if this Apple TV shouldn't share what is watched on it.
- **iCloud Settings Sync** (off by default): syncs themes, layout, player preferences and integration keys between Apple TVs signed in to the same iCloud account. This is separate from the Nuvio account.
- **Sync Now** (with iCloud Settings Sync on): pushes and pulls the latest settings to and from iCloud right away. **Last iCloud Sync** shows when it last happened.

## Profiles
- **Switch Profile**: change to another profile of the account.
- **Profile name**: the name shown for this profile.
- **Choose Avatar**: the profile picture shown across Nuvio.
- **Profile Background**: the background of the profile picker: supporter animated backgrounds or an image from a URL.
- **Profile PIN lock**: asks a 4-digit PIN before switching to this profile.
- **Remember Last Profile** (on by default): Nuvio starts in the last used profile instead of asking.
- **Choose Profile on Return** (off by default): asks "who's watching" every time Nuvio comes back from the background.

## Profiles set on nuvio.tv
On nuvio.tv › Account › Profiles (in a browser) each profile can be set to **Use primary profile's addons** and **Use primary profile's plugins**. Such a profile shows the primary profile's add-on or plugin list, and on the Apple TV Settings › Integrations › Add-ons then reads **Using Primary Profile Add-ons: Read-only** (no Add-on URL field). To give a profile its own add-ons or plugins, turn that option off on nuvio.tv and install them in that profile.

Everything else is per profile: each profile has its own settings (playback, filters such as Cached Only, layout), its own connected services and history. A setting changed in one profile doesn't change the others.

## Reinstalling Nuvio (expired certificate) or a new Apple TV
After signing in to the same Nuvio account and choosing the same profile, these come back by themselves: profiles, add-ons, the plugin repository list, library, watch history and progress, TMDB and MDBList keys, and each profile's settings (most of them; a few stay on each Apple TV). These come back only if their switch was on before the reinstall:
- Usenet servers: Settings › Integrations › Usenet › **Save to Nuvio Account**;
- plugin settings (API keys, logins): Settings › Integrations › Plugins › **Save to Nuvio Account**;
- AIOStreams and its configuration: the AIOStreams window › **Save to Nuvio Account**;
- themes, layout, player preferences and integration keys between Apple TVs on the same iCloud account: **iCloud Settings Sync**.
Turn them on before the signing certificate expires. Then the reinstall only needs signing in.

## Common tasks
- Same add-ons on a second Apple TV: sign in to the same Nuvio account and pick the same profile. Add-ons, progress and most of the profile's settings follow. Usenet servers, plugin settings and AIOStreams follow only with their Save to Nuvio Account switch on.
- Separate history for each person: create a profile per person; each has its own Continue Watching and services.

## Problems
- **A profile shows no streams while another one shows them**: settings are per profile. Check that profile's Settings › Playback › Source Filters & Sorting: **Cached Only** on hides uncached torrents (the stream list then says "No cached streams found" and offers **All cache** to show them). Also check its add-ons (Settings › Integrations › Add-ons).
- **A profile's add-ons can't be changed, or they keep turning into the main profile's**: the profile uses the primary profile's add-ons or plugins (set on nuvio.tv › Account › Profiles); turn that off there.
- **Settings or servers gone after a reinstall**: see Reinstalling Nuvio above; the Save to Nuvio Account switches must be on before.
- **Progress doesn't sync**: check Status (signed in), that Sync Watched State is on, and that both devices use the same profile. If Reconnect Account is shown, sign in again.
