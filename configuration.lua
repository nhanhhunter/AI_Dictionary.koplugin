local CONFIGURATION = {
    -- Used as defaults before users edit settings in KOReader.
    api_key = os.getenv("PERPLEXITY_API_KEY") or "",
    openai_api_key = os.getenv("OPENAI_API_KEY") or "",
    anthropic_api_key = os.getenv("ANTHROPIC_API_KEY") or "",
    additional_parameters = {},
}

return CONFIGURATION
