# AI features and API keys

Some Nuvio features use an AI with your own API key: the Settings Assistant (answers in the Settings search), Surprise Me's AI suggestions and For You rows, and AI Subtitles (live translation). The key stays in this Apple TV's Keychain and never syncs. Requests use your provider's quota.

## Getting a key
- **Gemini** (Google): create a free key in Google AI Studio (aistudio.google.com › Get API key). The free tier is enough for occasional questions; heavy use can reach its daily limit.
- **DeepSeek**: create a key at platform.deepseek.com (paid, prepaid credit).
- **OpenRouter**: create a key at openrouter.ai (many models; some free, most paid per use).

## Where to enter it
- **Settings Assistant**: Settings › Integrations › Settings Assistant › AI Provider, then the API key.
- **Surprise Me**: Settings › Integrations › Surprise Me › AI (optional) › AI Provider, then the API key. The Settings Assistant and Surprise Me share the key for a provider.
- **AI Subtitles**: Settings › Integrations › AI Subtitles. Surprise Me and the Settings Assistant fall back to the Gemini or OpenRouter key saved there.

Typing a long key with the remote is slow: an iPhone near the Apple TV offers to type for it, so you can paste the key.

## Problems
- **"The AI provider rejected the key"**: the key is wrong, deleted, or for another provider. Enter it again.
- **"The AI provider's limit is reached"**: wait (free tiers reset daily), or choose another model or provider.
