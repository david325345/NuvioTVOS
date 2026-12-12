# Trackers: Trakt, Simkl, MDBList, WeTrakr

Where: Settings › Integrations. A tracker keeps your watch history, progress and lists in an online service. Nuvio can send what you watch to several at once (scrobbling) and take Continue Watching, the library and recommendations from one of them. Each profile connects its own accounts.

## Continue Watching & Scrobbling
- **Continue Watching Source** (Nuvio Sync or a connected tracker): which service drives Resume and Continue Watching on Home.
- **Nuvio Sync**: when another source is chosen, also keep saving progress and watched episodes in Nuvio's own sync.
- **Trakt Scrobble**, **Simkl Scrobble**, **MDBList Scrobble**, **WeTrakr Scrobble**: send playback progress and watched updates to that service (each needs the account connected).
- **Library Source**: which library the "+" on a title saves to, and which library you see (Nuvio Library or a tracker's lists).

## Trakt
1. Create an API app at trakt.tv/oauth/applications and enter **Trakt Client ID** (and **Trakt Redirect URI** exactly as registered; **Trakt Client Secret (optional)** only for older apps, new ones use PKCE without a secret).
2. **Connect with Trakt**: scan the QR code or enter the code at trakt.tv/activate.
3. **Trakt Settings** opens the account page: Account (**Username**, **Auth Protocol**, **Token Status**), Watch Stats (**Sync Now** refreshes progress, account and stats), Account Login (**Disconnect**).
Trakt Features:
- **Scrobble Playback**: playback progress and watched updates to Trakt.
- **Library Source**, **Watch Progress**: use Trakt's lists and progress in Nuvio.
- **Comments** (on or off): Trakt reviews on details pages.
- **More Like This**: where details pages take recommendations from (Trakt or TMDB).
- **Continue Watching Window** (14, 30, 60, 90, 180, 365 days or all): how far back Trakt activity appears in Continue Watching.

## Simkl
1. Create an API app at simkl.com/settings/developer with the **Simkl Redirect URI** shown, and enter **Simkl Client ID** (stored only on this Apple TV).
2. Connect with the QR code and PIN at simkl.com/pin. **Simkl Account** opens the account page: Account (**Username**, **Plan**, **Account ID**, **Auth Protocol**, **V1 Client ID** for accounts connected the old way), Watch Stats (**Sync Now**), Account Login (**Disconnect**, and **Upgrade to OAuth 2.0** to reconnect an old-style connection with the QR flow).
Simkl Features: **Scrobble Playback**, **Library Source** (Plan to Watch as your library), **Watch Progress**, **More Like This**, **Plan to Watch on Home** (off; Plan to Watch movies and series as Home rows).
Transfers (copy, nothing is deleted in Simkl): Transfer Watch History (**Transfer to Simkl**), Transfer Library (**Transfer to Simkl Plan to Watch**), Transfer Continue Watching (**Transfer Progress to Simkl**, unfinished positions); each from Nuvio Sync/Nuvio Library or a connected Trakt account.

## MDBList (Watch Progress & Scrobble)
Connect the account, then **MDBList Account** opens it: Account (**Username**, **Display Name**, **Account ID**, **Auth Protocol**), Watch Stats (**Sync Now**), Account Login (**Disconnect**). MDBList Features: **Scrobble Playback**, **Library Source** (MDBList collection and watchlist), **Watch Progress**. MDBList ratings and badges are set separately (see the metadata guide).

## WeTrakr
**WeTrakr Client ID (Optional)**: leave it blank to use Nuvio's built-in key, or enter your own app key. Connect at the **WeTrakr Activation URL** shown. **WeTrakr Account**: Account (**Username**, **Display Name**, **Plan**, **Account ID**, **Auth Protocol**), Watch Stats (**Sync Now**), Account Login (**Disconnect**). WeTrakr Features: **Scrobble Playback**, **Library Source** (WeTrakr tracking lists), **Watch Progress**.

## Tracking Add-ons
**Manage Tracking Add-ons**: Stremio add-ons that can follow what you watch for a tracking service (they declare it in their manifest). Turning one on shares your playback and library activity with it. The page also lists Other add-ons (they can't track) and Couldn't check (their manifest couldn't be read; select one to check again).

## Problems
- **Continue Watching shows nothing from Trakt**: Continue Watching Source must be Trakt, the account connected, and the Continue Watching Window long enough; then Sync Now.
- **Login stuck on "Waiting for approval"**: finish approving on the service's website, or resume the login from the same row.
- **"Enter your Trakt Client ID first"**: the Client ID from your Trakt API app is required before connecting.
