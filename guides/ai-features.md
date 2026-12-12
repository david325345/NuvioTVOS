# AI features and API keys

Some Nuvio features use an AI with your own API key: AI Subtitles (live translation), Surprise Me's AI suggestions and For You rows, and the Settings Assistant. Keys stay in this Apple TV's Keychain and never sync. Requests use your provider's quota.

## Getting a key
- **Gemini** (Google): create a free key in Google AI Studio (aistudio.google.com › Get API key). The free tier is enough for occasional use; each model has its own daily limit, shown in AI Studio (Flash-Lite models allow the most requests).
- **DeepSeek**: a key from platform.deepseek.com (paid, prepaid credit).
- **OpenRouter**: a key from openrouter.ai (many models; most are paid per use).
Typing a long key with the remote is slow: an iPhone near the Apple TV offers to type for it, so you can paste the key.

## AI Subtitles
Where: Settings › Integrations › AI Subtitles › AI Subtitle Translation. Translates the subtitle you're watching, line by line, while you watch; the original stays on screen until each translation is ready.
- **Provider** (Gemini or OpenRouter), the provider's API key, and **Gemini Model** (fast, affordable Gemini and Gemma models) or **OpenRouter Model**.
- **Enable AI Translation** (off): when off, no subtitle text leaves this Apple TV.
- **Translate To** (default Preferred Subtitle, the first of your preferred subtitle languages, or a language).
- **Auto-select Mode** (on): starts translating by itself on compatible playback.
- **Strip Hearing-impaired Annotations** (on): leaves sound and music annotations out of the translation.

## Surprise Me
Where: Settings › Integrations › Surprise Me. A tab that suggests movies and series you haven't seen, chosen for your taste, learned from this profile's history, library and Continue Watching.
- **Show Surprise Me**: adds the tab to the sidebar or top bar (asks first).
- Where suggestions come from: **Suggest** (All, Movies, Series): with All, more of what you watch most.
- **Learn from connected trackers** (on): refreshes Trakt, Simkl, MDBList and WeTrakr history when the tab opens, at most every 30 minutes.
- **Find titles on TMDB** (on; needs TMDB with a key): adds TMDB's recommendations and well-rated titles in your favourite genres, not only your Home catalogs.
- AI (optional): **AI Provider** (Off, Gemini, DeepSeek, OpenRouter), the API key (Surprise Me falls back to the Gemini or OpenRouter key saved for AI Subtitles) and **Model**. The AI learns your taste from your whole history, chooses among the titles found and suggests others, each with a reason. Its own suggestions are checked on TMDB, so nothing that doesn't exist or that you've watched is shown.
- For You rows (need an AI provider with a key and TMDB): **Movies for you**, **Series for you**, **Anime movies for you**, **Anime series for you** add rows at the top of Home, up to 30 titles each, refreshed once a day or after 10 new titles. **Refresh now** rebuilds them.
- What's sent to the provider: titles and years of what you watched, saved and are watching (up to 200), your genre shares and how you reacted to suggestions.

## Settings Assistant
Where: Settings › Integrations › Settings Assistant. Answers a question typed in the Settings search ("how do I set up AIOStreams?") after you select Ask AI, from the list of Nuvio's settings and these guides, and lists the settings it names. **AI Provider**, the key (shared with Surprise Me for the same provider) and **Model**; **Update Guides** downloads the guides again. The provider gets your question, the settings' names and descriptions (not their values) and the guides.

## Problems
- **"The AI provider rejected the key"**: the key is wrong, deleted, or for another provider. Enter it again.
- **"The AI provider's limit is reached"**: wait (free tiers reset daily), or choose another model or provider.
- **No translation**: Enable AI Translation must be on with a key; the subtitle must be a text subtitle.
