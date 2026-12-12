# Anime: AniList, MyAnimeList and Kitsu

Where: Settings › Integrations › Metadata Providers › Anime Integrations. Anime catalogs, search, details and ratings straight from AniList, MyAnimeList (MAL) or Kitsu, your lists from those sites on Home, and episodes you watch written back to them. Each service is opened from Services. Their answers are kept for a while (rows 6 hours, airing titles an hour, finished ones a week).

## AniList
- **Enable AniList** (off): AniList catalogs, search and details.
- **AniList Score**: AniList's average score beside other ratings, also for anime from Cinemeta; works with AniList off. Order it in Rating Providers & Order.
- **AniList Reviews**: AniList's reviews in an anime's details, whichever catalog it's from; works with AniList off.
- **Convert IDs for Other Add-ons** (on): add-ons that don't know AniList ids are asked with kitsu:ID:episode, or the IMDb id with TheTVDB's season and episode. An episode that can't be placed isn't asked by IMDb.
- Add-ons and Offline Tables: **Offline Tables** are the id mapping tables kept on the Apple TV for that conversion.
- Titles: **Title Language** (Romaji, English, Native), **Seasons** (One Title: one series with a tab per AniList entry; Each Entry: every season on its own; progress is kept per choice), **Episode Titles and Pictures** (on; from api.ani.zip with artwork from TheTVDB, TMDB or Metahub), **Adult Titles** (off).
- Home and Search: **AniList Catalogs** (which AniList rows are on Home: overviews, formats, genres, tags, countries, sources, studios, your lists; order them in Layout & Discovery › Home Catalogs), **Search AniList** (on), **Hide Cinemeta Duplicates** (off), **Find on AniList** (on; in a card's long-press menu, opens a Cinemeta, TMDB or MAL anime as its AniList title).
- Account: log in with **Client ID** (create a client at anilist.co › Settings › Developer with the **Redirect URL** shown) and **Log In**, from this Apple TV or **From Your Phone** (on the same Wi-Fi), or **Or Paste the Token** from a client whose Redirect URL is https://anilist.co/api/v2/oauth/pin. Then: **Write Watched Episodes** (on; after an episode is watched to the end or marked, progress only goes forward), **Also Anime from Cinemeta** (on; anime watched from Cinemeta are written too, found on AniList by their TMDB/IMDb id and air date, never by name), **"+" in Details Adds as** (Planning, Watching or Nothing), **AniList Button in Details** (on; your list status beside Play: change it, score, favourite or remove).
- Status: **AniList**, **Home Rows**, **Search**, **Reviews**, **Your List**, **Test Connection** show the last answers; **Clear Saved Answers** asks AniList again for everything.

## MyAnimeList
- **Enable MyAnimeList** (off): MAL catalogs, lists and scores.
- MyAnimeList Titles: **MAL Titles** (on; MAL's own seasons, episodes, cast and recommendations, add-ons with the mal prefix asked with mal:ID:episode; off opens them as AniList titles), **Search MAL**, **Find on MyAnimeList**, **Convert IDs for Other Add-ons** (shared with AniList), **Title Language**, **Seasons**, **Episode Titles and Pictures** (shared with AniList).
- Ratings (work with MyAnimeList off): **Series Score from MAL** (MAL's own score instead of MDBList's copy), **MAL Episode Ratings** (each episode's MAL score on episode cards), **MAL Reviews**.
- Home: **MAL Catalogs** (top lists, seasons, airing days, genres, themes, studios, sources, dubs, streaming services, your lists), **Adult Titles** (off).
- Account: **Client ID** (myanimelist.net/apiconfig › Create ID, App Type "other", with the **App Redirect URL** shown), log in on this Apple TV or **From Your Phone**. Then **Write Watched Episodes**, **"+" in Details Adds as** (Plan to Watch, Watching or Nothing), **MAL Button in Details**.
- Status: **Last Title or Search**, **Tenrai and MAL API**, **Test Connection**, **Clear Saved Answers**. MAL data comes through Tenrai or MAL's own API.

## Kitsu
- **Enable Kitsu** (off): Kitsu catalogs, search and titles (kitsu:ID).
- **Kitsu Score**: Kitsu's score beside other ratings, also for anime from Cinemeta, AniList and MAL; works with Kitsu off.
- Kitsu Titles: **Kitsu Catalogs** (trending, airing, popular, top rated, seasons, types, genres, your lists), **Search Kitsu**, **Convert IDs for Other Add-ons**, **Find on Kitsu**, **Title Language**, **Seasons**, **Episode Titles and Pictures** (shared with AniList), **Adult Titles** (off).
- Account: **Email or Name** and **Password** (used once to log in, never kept), **Log In**. Then **Write Watched Episodes** (Watching, and Completed after the last episode) and **Kitsu Button in Details**.
- Status: **Last Title or Search**, **Kitsu**, **Test Connection**, **Clear Saved Answers**.

## Common tasks
- Anime rows from AniList on Home: Enable AniList, then choose rows in AniList Catalogs and order them in Home Catalogs.
- Your AniList "Watching" list on Home and episodes marked automatically: log in to AniList, keep Write Watched Episodes on, add your list in AniList Catalogs.
- Streams for AniList titles from add-ons that only know IMDb or Kitsu: keep Convert IDs for Other Add-ons on.

## Problems
- **No streams for an AniList anime**: the add-ons may not know its ids; keep Convert IDs for Other Add-ons on. A special or an episode that can't be placed may only be found by add-ons that support anilist, kitsu or mal ids.
- **Old data**: Clear Saved Answers.
- **Login fails**: the Redirect URL in your AniList or MAL client must be exactly the one Nuvio shows; the address changes with the Apple TV's network address (Nuvio shows "Address Changed").
