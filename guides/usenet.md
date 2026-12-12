# Usenet in Nuvio

Nuvio plays Usenet (NZB) releases directly on the Apple TV with your own Usenet provider. No download program or debrid service is needed.

## What you need first
- An account with a Usenet provider (for example Eweka, Newshosting or Frugal Usenet): its server address, port, your username and password, and how many connections your plan allows.
- An add-on that gives Usenet streams (NZB links). For example an NZB indexer add-on, Usenet Direct, NimeToDex NZB, or AIOStreams with Usenet add-ons. Most of them need an account with a Usenet indexer (for example NZBGeek) entered in the add-on.

## Steps
1. On the Apple TV, open Settings › Integrations › Usenet and select **Add Server**.
2. Enter the server's host, the port (usually 563) with **SSL / TLS** on, your username and password.
3. Set **Connections** to at most what your plan allows (up to 100). A good start is one connection per 10 Mbit/s of your internet line: 20 for 200 Mbit/s, 50 for 500 Mbit/s. Keep **Use This Server** on.
4. With more than one provider (for example a block account), add each server; **Priority** sets the order they're used in.
5. Install an add-on that gives Usenet streams (Settings › Integrations › Add-ons › Add-on URL), or add a Usenet add-on to AIOStreams.
6. Open a movie or an episode: Usenet streams are in the stream list. Select one to play.

## Useful settings (Settings › Integrations › Usenet)
- **Check Availability on Usenet**: when the stream list opens, the first Usenet streams are checked on your servers and each card shows the result. Each check downloads the NZB, which counts against the indexer's limits.
- **Played Releases First**: releases that played on your servers lately come first.
- **Always Use My Servers**: ignores servers an add-on sends with its streams.
- **Performance Profile**, **Read Ahead on Disk**, **Disk Read-Ahead Size**, **Speed Limit** and **Requests per Connection**: for smoother playback and faster skipping.
- **Save to Nuvio Account**: keeps the servers and their passwords in this profile of the Nuvio account, so a reinstall or another Apple TV gets them back.

## Problems
- **"Your Usenet server rejected the login"**: check the username and password, and that the plan is active.
- **"The release is incomplete on your Usenet servers"**: the release was taken down. Pick another stream, or turn on Check Availability on Usenet so incomplete ones are marked.
- **"packed in a 7z/zip archive"** or **"password protected"**: that release can't be streamed. Pick another one.
- **Buffering**: use more connections (within your plan), turn on Read Ahead on Disk, or pick a smaller file. The Playback Debug Overlay (Settings › Advanced) shows the Usenet speed.
