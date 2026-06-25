# Changelog

## 1.0

Initial public release of this fork.

### Added

- In-KOReader AI Dictionary settings menu.
- Saved provider profiles for Perplexity, OpenAI-compatible Chat Completions, OpenAI-compatible Responses API, and Anthropic-compatible Messages API.
- Editable base URL, API key, model, max tokens, and Anthropic API version from the KOReader UI.
- Provider-specific request handling for OpenAI-compatible and Anthropic-compatible APIs.
- `Load models from provider` action that tries `GET /models` and lets users choose a model from the returned list.
- Cached loaded model list with `Choose loaded model`.
- Safe fallback to manual model entry when a provider does not support model listing.
- README for non-technical installation and setup.
- `.gitignore` for local secrets, lookup logs, editor files, caches, and development-only artifacts.

### Changed

- Replaced the Perplexity-only request path with configurable provider profiles.
- Updated plugin metadata to describe configurable AI providers.
- Removed request-body echoing from API error messages to reduce accidental secret exposure.
