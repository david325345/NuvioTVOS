# Guides for Nuvio's Settings Assistant

Short how-to guides the Settings Assistant in Nuvio (tvOS) downloads and gives the AI with a question asked in the Settings search, next to the list of settings. They cover what the app's settings can't tell: steps outside the app (a website, a provider) and how the pieces fit together.

- `guides/index.json`: the guides, each with a title, its file and keywords. Nuvio sends every guide while they're small together, and picks by the keywords once they aren't.
- `guides/*.md`: one guide each. Name settings exactly as the app does, with their path (Settings › Integrations › …).

Nuvio downloads the guides from this branch's raw files and keeps them for a day.
