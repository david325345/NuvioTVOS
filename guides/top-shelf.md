# Top Shelf (Apple TV Home Screen)

Where: Settings › Layout & Discovery › Top Shelf. What the Apple TV Home Screen shows above the apps when Nuvio is in the top row of the Dock.

## Settings
- **Home Screen Cards**: turns Nuvio's Top Shelf on.
- **Style**: a full-screen carousel (with details or with action buttons), featured cards, or rows of cards or posters.
- **Trailers** (carousel only): staying on a title plays its trailer in the best quality available.
- **Episode & Time Labels**: episode and time-left labels on the artwork.
- **Continue Watching**, **Today**, **Library**: which content is shown. The chips below add Home catalogs too.
- **Up Next in Continue Watching**: Up Next titles as one row, in Home's order. **Shuffle Up Next** shuffles them to show different titles.
- **Source Settings**: a reminder that Continue Watching Source and Library Source are chosen in Settings › Integrations (Continue Watching & Scrobbling).
- **Background Refresh**: when tvOS last let Nuvio refresh the shelf in the background ("Not yet" until it has).

## Requirements and problems
- Nuvio must be in the top row of the Apple TV Dock (hold Select on the app and move it up).
- A sideloaded Nuvio needs its Top Shelf extension installed and signed with an App Group shared with the app. When something is wrong, Settings shows **Top Shelf** and **What's Missing** with the reason (also in Settings › Advanced › Diagnostics): the installer left the extension out, the app has no App Group, or the extension's profile doesn't allow the app's group. Sign and install the app again with its extension and an App Group in your signing tool.
- **Home Catalogs** shows "no catalogs" until Home was opened once.
