# Advanced, diagnostics, updates and About

## Advanced
Where: Settings › Advanced.
- **Fast Horizontal Navigation** (off): moves through long poster rows faster.
- Diagnostics:
  - **Playback Issue Reports** (off): keeps diagnostic snapshots after failed playback attempts.
  - **Persistent Playback History** (off): saves recent playback actions on this Apple TV for troubleshooting; nothing is uploaded. **View / Export Diagnostic History**: look at, delete or download it (to send to the developers).
  - **Playback Debug Overlay** (off): live engine, pipeline, codec, HDR, resolution, frame rate, audio and the Usenet speed while playing.
  - **Focus Highlighter** (off): extra focus outlines, for layout debugging.
  - **Account Sync**, **Add-on Sync**, **Watch Progress Sync**, **Continue Watching Row**, **Last Trailer**: status of syncing and of the last trailer, for troubleshooting.
  - **Top Shelf**: shown when the Top Shelf extension isn't signed right (see the Top Shelf guide).
- **Clear Cache**: keeps your settings and logins, wipes cached posters, catalog order and rows, then pulls fresh data from your account. Try it when Home shows stale or broken rows.
- **Reset Settings**: restores the core settings to their defaults.

## About
Where: Settings › About.
- **App Version**, **Latest Version**: the installed version and the newest release.
- **Check for Updates**: looks on GitHub for a newer NuvioTV release. **Check Now** checks right away; **Release Details** shows the release notes and a QR code to download it.
- **Engine Core**, **Playback Stack**, **Catalog Protocol**: what Nuvio is built on.
- Announcements: **Check for Announcements** (notices from the maintainers), **Message Status**, **Read Message**.
- Open Source: **Licenses & Attributions**, the open-source components and data providers.

## Sideload Updates (atvloadly)
Where: Settings › About › Sideload Updates. For a sideloaded Nuvio: atvloadly is a self-hosted signing server on your network that installs apps on the Apple TV.
- **Use atvloadly**: shows Install on the update notice and installs from Check Now.
- **Server**: the address of your atvloadly.
- **Install Updates Automatically** (off): installs a new version from the Home screen after a 10-second countdown, never during playback; Nuvio closes while it updates.
- **Apple TV**: which Apple TV's NuvioTV to update, when atvloadly has several. **Status**: the last check and install.

## Problems
- **Update not offered**: Check for Updates must be on; a sideloaded build updates only through your signing tool or atvloadly.
- **Stale or broken Home rows**: Clear Cache.
- **Reporting a playback problem**: turn on Playback Issue Reports and Persistent Playback History, reproduce it, then export the history from View / Export Diagnostic History.
