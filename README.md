# AI Dictionary for KOReader

AI Dictionary is a KOReader plugin that helps you understand selected text with AI while you read.

Instead of only showing a dictionary entry, it can explain a word, phrase, idiom, or sentence using the surrounding context from your book. This is useful when a normal dictionary gives too many meanings, misses an expression, or cannot explain a fictional/place-specific term.

## What It Can Do

- **AI Dictionary**: get a short dictionary-style answer for the selected text.
- **AI Explain**: understand a highlighted passage in the context of the book.
- **AI English Explain**: rewrite the meaning in simpler English.
- **Lookup log**: save selected lookups beside the book in an `AI Lookups` folder.
- **Provider settings inside KOReader**: choose and edit your AI provider, model, base URL, and API key from the KOReader menu.
- **Model picker**: load available models from your provider when the provider supports a `/models` endpoint.

## Supported AI Providers

The plugin includes ready-made profiles for:

- Perplexity
- OpenAI-compatible Chat Completions APIs
- OpenAI-compatible Responses APIs
- Anthropic-compatible Messages APIs

You can also use many other services if they provide an OpenAI-compatible or Anthropic-compatible API.

## Before You Start

You need:

1. A device that can run [KOReader](https://koreader.rocks/).
2. Internet access from that device.
3. An API key from the AI provider you want to use.

Most AI providers require you to create an account. Some may also require adding a small amount of credit before API calls work.

## Installation

1. Download this plugin folder.
2. Copy the whole `AI_Dictionary.koplugin` folder to KOReader's `plugins` folder on your device.
3. Restart KOReader.
4. Open a book.
5. Open KOReader's top menu, then go to **More tools** -> **AI Dictionary**.
6. Open **Edit active profile**.
7. Enter your API key.
8. Check that the selected provider and base URL match the AI service you want to use.
9. Save the profile.
10. Optional but recommended: choose **Load models from provider**. If the provider returns a model list, pick one from the list. If it does not work, enter the model name manually in **Edit active profile**.

After setup, select text in a book and choose **AI Dictionary**, **AI Explain**, or **AI English Explain** from the selection menu.

## Common Setup Examples

### Perplexity

- Active profile: `Perplexity`
- Provider type: `OpenAI-compatible Chat Completions`
- Base URL: `https://api.perplexity.ai`
- Model: `sonar`

### OpenAI Chat Completions

- Active profile: `OpenAI Chat`
- Provider type: `OpenAI-compatible Chat Completions`
- Base URL: `https://api.openai.com/v1`
- Model: a chat-capable OpenAI model available to your account

### OpenAI Responses API

- Active profile: `OpenAI Responses`
- Provider type: `OpenAI-compatible Responses API`
- Base URL: `https://api.openai.com/v1`
- Model: a Responses-compatible OpenAI model available to your account

### Anthropic

- Active profile: `Anthropic`
- Provider type: `Anthropic-compatible Messages API`
- Base URL: `https://api.anthropic.com/v1`
- Model: a Claude model available to your account

## Tips

- If a lookup says the API key is missing, open **AI Dictionary** -> **Edit active profile** and enter the key again.
- If you do not know the exact model name, use **AI Dictionary** -> **Load models from provider** after entering your API key and base URL.
- If a provider gives an error, check the model name, base URL, and whether your account has API access.
- If KOReader's normal dictionary opens too often, you may want to disable the default single-word dictionary action in KOReader's long-press settings.
- API keys are private. Do not share screenshots or files that contain your key.

## Credits

This project is based on the original [AI Dictionary for KOReader](https://github.com/SahandMalaei/ai-dictionary-koreader) by **Sahand Malaei**.

The original project also credits [AskGPT](https://github.com/drewbaumann/AskGPT) by **Drew Baumann** as an important foundation for talking to ChatGPT from inside KOReader.

Open source makes this kind of small, personal reading tool possible. Thank you to the original authors and the KOReader community.

## License

GPLv3, following the upstream project.
