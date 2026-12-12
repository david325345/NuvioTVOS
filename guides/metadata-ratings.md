# Metadata and ratings: TMDB and MDBList

Where: Settings › Integrations › Metadata Providers. Optional API keys for richer details, translations, artwork and rating badges.

## TMDB
TMDB Setup:
1. Create an API key at themoviedb.org/settings/api (free) and enter **TMDB API Key** (or set it in Nuvio on another device: it syncs with your account).
2. Turn on **Enable TMDB**.
- Localization: **Language**, the language of titles and descriptions from TMDB.
- Modules (which TMDB data is used): **Home Screen Enrichment** (off; translations and artwork on Home catalogs too), **Trailers**, **Artwork**, **Basic Info** (description, genres, rating), **Details** (runtime, status, country, language), **Credits**, **Productions**, **Networks**, **Episodes** (titles, overviews, thumbnails), **Season Posters**, **More Like This**, **Collections** (movie collections in release order). All on except Home Screen Enrichment.
TMDB is also needed for the Calendar's Today row, Surprise Me's TMDB titles and the For You rows.

## MDBList ratings and badges
Where: Metadata Providers › MDBList Ratings & Badges (API Key).
MDBList Setup:
1. Create a free API key at mdblist.com/preferences and enter **MDBList API Key** (optional when an MDBList account is connected; it syncs with your Nuvio account).
2. Turn on **Enable MDBList Ratings**: ratings from IMDb, TMDB, Rotten Tomatoes and more.
- **Rating Providers & Order**: which rating badges show on Details, episodes and the hero, and in which order (also AniList, MAL and Kitsu scores and ratings add-ons provide).
- **Add-on Custom Icons**: image URLs to replace the icons of ratings that come from add-ons.

## Problems
- **Cast shows initials instead of photos** (or no cast at all): the photos come from TMDB. Enter the TMDB API Key, turn on Enable TMDB and keep the Credits module on. Without TMDB, Cinemeta gives only the names.
- **No ratings** (or "No rating providers found"): Enable MDBList Ratings with a valid key, and turn on providers in Rating Providers & Order. The free key has a daily limit.
- **Details in the wrong language**: set TMDB's Language and keep Basic Info on; for Home rows turn on Home Screen Enrichment.
