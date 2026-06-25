local SettingsManager = {}

local PROVIDER_OPTIONS = {
    { id = "openai_chat", label = "OpenAI-compatible Chat Completions" },
    { id = "openai_responses", label = "OpenAI-compatible Responses API" },
    { id = "anthropic", label = "Anthropic-compatible Messages API" },
}

local PROFILE_ORDER = {
    "perplexity",
    "openai_chat",
    "openai_responses",
    "anthropic",
}

local DEFAULTS = {
    active_profile = "perplexity",
    profiles = {
        perplexity = {
            name = "Perplexity",
            provider = "openai_chat",
            base_url = "https://api.perplexity.ai",
            model = "sonar",
            api_key = os.getenv("PERPLEXITY_API_KEY") or "",
            max_tokens = "",
            anthropic_version = "2023-06-01",
            additional_parameters = {},
        },
        openai_chat = {
            name = "OpenAI Chat",
            provider = "openai_chat",
            base_url = "https://api.openai.com/v1",
            model = "gpt-4.1-mini",
            api_key = os.getenv("OPENAI_API_KEY") or "",
            max_tokens = "",
            anthropic_version = "2023-06-01",
            additional_parameters = {},
        },
        openai_responses = {
            name = "OpenAI Responses",
            provider = "openai_responses",
            base_url = "https://api.openai.com/v1",
            model = "gpt-4.1-mini",
            api_key = os.getenv("OPENAI_API_KEY") or "",
            max_tokens = "",
            anthropic_version = "2023-06-01",
            additional_parameters = {},
        },
        anthropic = {
            name = "Anthropic",
            provider = "anthropic",
            base_url = "https://api.anthropic.com/v1",
            model = "claude-sonnet-4-5",
            api_key = os.getenv("ANTHROPIC_API_KEY") or "",
            max_tokens = 1024,
            anthropic_version = "2023-06-01",
            additional_parameters = {},
        },
    },
}

local function is_table(value)
    return type(value) == "table"
end

local function deep_copy(value)
    if not is_table(value) then
        return value
    end
    local copy = {}
    for key, child in pairs(value) do
        copy[key] = deep_copy(child)
    end
    return copy
end

local function trim(value)
    if type(value) ~= "string" then
        return value
    end
    return value:match("^%s*(.-)%s*$")
end

local function merge_profile(default_profile, saved_profile)
    local profile = deep_copy(default_profile)
    if is_table(saved_profile) then
        for key, value in pairs(saved_profile) do
            if key == "additional_parameters" and is_table(value) then
                profile.additional_parameters = deep_copy(value)
            elseif key == "available_models" and is_table(value) then
                profile.available_models = deep_copy(value)
            elseif value ~= nil then
                profile[key] = value
            end
        end
    end

    profile.name = trim(profile.name) or default_profile.name
    profile.provider = trim(profile.provider) or default_profile.provider
    profile.base_url = trim(profile.base_url) or default_profile.base_url
    profile.model = trim(profile.model) or default_profile.model
    profile.api_key = profile.api_key or ""
    profile.anthropic_version = trim(profile.anthropic_version) or default_profile.anthropic_version
    if profile.max_tokens == nil then
        profile.max_tokens = default_profile.max_tokens
    end
    if not is_table(profile.additional_parameters) then
        profile.additional_parameters = {}
    end

    return profile
end

function SettingsManager.defaults()
    return deep_copy(DEFAULTS)
end

function SettingsManager.profile_order()
    return deep_copy(PROFILE_ORDER)
end

function SettingsManager.provider_options()
    return deep_copy(PROVIDER_OPTIONS)
end

function SettingsManager.provider_label(provider)
    for _, option in ipairs(PROVIDER_OPTIONS) do
        if option.id == provider then
            return option.label
        end
    end
    return provider or "Unknown"
end

function SettingsManager.normalize(saved_settings)
    local settings = SettingsManager.defaults()

    if is_table(saved_settings) then
        if type(saved_settings.active_profile) == "string" then
            settings.active_profile = saved_settings.active_profile
        end
        if is_table(saved_settings.profiles) then
            for profile_id, default_profile in pairs(DEFAULTS.profiles) do
                settings.profiles[profile_id] = merge_profile(default_profile, saved_settings.profiles[profile_id])
            end
        end
    end

    if not settings.profiles[settings.active_profile] then
        settings.active_profile = DEFAULTS.active_profile
    end

    return settings
end

function SettingsManager.get_active_profile(settings)
    local normalized = SettingsManager.normalize(settings)
    return normalized.profiles[normalized.active_profile], normalized.active_profile, normalized
end

function SettingsManager.set_active_profile(settings, profile_id)
    local normalized = SettingsManager.normalize(settings)
    if normalized.profiles[profile_id] then
        normalized.active_profile = profile_id
    end
    return normalized
end

function SettingsManager.update_profile(settings, profile_id, patch)
    local normalized = SettingsManager.normalize(settings)
    if normalized.profiles[profile_id] and is_table(patch) then
        normalized.profiles[profile_id] = merge_profile(normalized.profiles[profile_id], patch)
    end
    return normalized
end

function SettingsManager.reset_profile(settings, profile_id)
    local normalized = SettingsManager.normalize(settings)
    if DEFAULTS.profiles[profile_id] then
        normalized.profiles[profile_id] = deep_copy(DEFAULTS.profiles[profile_id])
    end
    return normalized
end

function SettingsManager.reset_all()
    return SettingsManager.defaults()
end

function SettingsManager.apply_configuration_defaults(settings, configuration)
    local normalized = SettingsManager.normalize(settings)
    if not is_table(configuration) then
        return normalized
    end

    if type(configuration.api_key) == "string" and configuration.api_key ~= "" then
        if normalized.profiles.perplexity.api_key == "" then
            normalized.profiles.perplexity.api_key = configuration.api_key
        end
    end
    if type(configuration.openai_api_key) == "string" and configuration.openai_api_key ~= "" then
        if normalized.profiles.openai_chat.api_key == "" then
            normalized.profiles.openai_chat.api_key = configuration.openai_api_key
        end
        if normalized.profiles.openai_responses.api_key == "" then
            normalized.profiles.openai_responses.api_key = configuration.openai_api_key
        end
    end
    if type(configuration.anthropic_api_key) == "string" and configuration.anthropic_api_key ~= "" then
        if normalized.profiles.anthropic.api_key == "" then
            normalized.profiles.anthropic.api_key = configuration.anthropic_api_key
        end
    end
    if is_table(configuration.additional_parameters) then
        local active_profile = normalized.profiles[normalized.active_profile]
        if active_profile then
            active_profile.additional_parameters = deep_copy(configuration.additional_parameters)
        end
    end

    return normalized
end

function SettingsManager.summary(settings)
    local profile, profile_id = SettingsManager.get_active_profile(settings)
    return string.format(
        "%s: %s, %s",
        profile.name or profile_id,
        SettingsManager.provider_label(profile.provider),
        profile.model or ""
    )
end

return SettingsManager
