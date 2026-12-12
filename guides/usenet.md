# Usenet in Nuvio

Nuvio plays Usenet (NZB) releases directly on the Apple TV with your own Usenet provider. No download program or debrid service is needed. Where: Settings › Integrations › Usenet.

## What you need first
- An account with a Usenet provider (for example Eweka, Newshosting or Frugal Usenet): its server address, port, your username and password, and how many connections your plan allows.
- An add-on that gives Usenet streams (NZB links). For example an NZB indexer add-on, Usenet Direct, NimeToDex NZB, or AIOStreams with Usenet add-ons. Most of them need an account with a Usenet indexer (for example NZBGeek) entered in the add-on.

## Steps
1. On the Apple TV, open Settings › Integrations › Usenet and select **Add Server**.
2. Connection: **Name**, **Host** (e.g. news.eweka.nl), **SSL / TLS** (on; encrypted, port 563 by default), **Port** (blank for the default: 563 with SSL, 119 without).
3. Authentication: **Username** and **Password** (stored on this Apple TV).
4. **Connections** (up to 100, at most what your plan allows): a good start is one per 10 Mbit/s of your internet line: 20 for 200 Mbit/s, 50 for 500 Mbit/s. More only helps until the line is full.
5. **Priority**: 1 is asked first. Servers with the same priority share the downloading; a lower one is a backup for articles the others lack (a block account). **Use This Server** turns a server on or off.
6. Install an add-on that gives Usenet streams (Settings › Integrations › Add-ons › Add-on URL), or add a Usenet add-on to AIOStreams.
7. Open a movie or an episode: Usenet streams are in the stream list. Select one to play.

## Tune
**Tune** (on a server's row) finds how many connections your plan accepts, then measures which port and how many connections download fastest, with a public test file. It takes a minute or two and uses data; **Apply** saves the result.

## Settings (Settings › Integrations › Usenet)
- **Performance Profile** (default Balanced; Low Memory 32 MB, Balanced 64 MB, High Throughput 128 MB): memory for buffered articles and how far ahead to read.
- **Read Ahead on Disk** (on): downloads ahead of playback into the Apple TV's cache, so skipping forward doesn't wait and a slow line builds a buffer; kept until playback ends. Off: memory only.
- **Disk Read-Ahead Size** (default 1 GB; 512 MB, 1, 2, 4, 8 GB or Custom): 2 GB is about 6 minutes of a 1080p Blu-ray remux. **Custom Size (GB)**: 0.25 to 64 GB. It grows only while more than 1 GB of the Apple TV is free (**Free on This Apple TV** shows how much).
- **Speed Limit** (default no limit; 200, 100, 50 or 25 Mbit/s): caps downloads while playing so buffering doesn't fill your line. 1080p needs about 5–10 Mbit/s, a 4K remux up to 80.
- **Requests per Connection** (default 1; 2 or 4): asks each connection for several articles at once. Helps with few connections or a distant server.
- **Check Availability on Usenet** (default Off; first 3, 5, 10 or All): when the stream list opens, those Usenet streams are checked on your servers and each card shows the result. Each check downloads the NZB, which counts against the indexer's limits.
- **Played Releases First**: releases that played on your servers lately come first among their add-on's streams; incomplete ones always go last.
- **Always Use My Servers**: ignores servers an add-on sends with its streams. Off: yours are the fallback.
- **Save to Nuvio Account**: keeps the servers and their passwords in this profile of the Nuvio account, so a reinstall or another Apple TV gets them back. Turning it off removes them from the account.

## Problems
- **"Your Usenet server rejected the login"**: check the username and password, and that the plan is active.
- **"The release is incomplete on your Usenet servers"**: the release was taken down. Pick another stream, or turn on Check Availability on Usenet so incomplete ones are marked.
- **"packed in a 7z/zip archive"** or **"password protected"**: that release can't be streamed. Pick another one.
- **Buffering**: run Tune, use more connections (within your plan), keep Read Ahead on Disk on, or pick a smaller file. The Playback Debug Overlay (Settings › Advanced) shows the Usenet speed: if it doesn't rise with more connections, go back down.
