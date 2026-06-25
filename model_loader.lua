local ModelLoader = {}

local ENDPOINT_SUFFIXES = {
    "/chat/completions",
    "/responses",
    "/messages",
    "/models",
}

local function trim(value)
    if type(value) ~= "string" then
        return value
    end
    return value:match("^%s*(.-)%s*$")
end

local function root_url(base_url)
    local base = trim(base_url or "")
    base = base:gsub("/*$", "")
    for _, suffix in ipairs(ENDPOINT_SUFFIXES) do
        if base:sub(-#suffix) == suffix then
            return base:sub(1, #base - #suffix)
        end
    end
    return base
end

local function append_model_id(model_ids, seen, value)
    if type(value) == "string" and value ~= "" and not seen[value] then
        seen[value] = true
        table.insert(model_ids, value)
    end
end

function ModelLoader.models_url(profile)
    local root = root_url(profile and profile.base_url or "")
    if root == "" then
        return "/models"
    end
    return root .. "/models"
end

function ModelLoader.build_request(profile)
    profile = profile or {}
    local provider = profile.provider or "openai_chat"
    local headers = {
        ["Accept"] = "application/json",
    }

    if provider == "anthropic" then
        headers["x-api-key"] = profile.api_key or ""
        headers["anthropic-version"] = profile.anthropic_version or "2023-06-01"
    else
        headers.Authorization = "Bearer " .. (profile.api_key or "")
    end

    return {
        url = ModelLoader.models_url(profile),
        method = "GET",
        headers = headers,
    }
end

function ModelLoader.extract_model_ids(response)
    local model_ids = {}
    local seen = {}

    local collections = {}
    if type(response) == "table" then
        if type(response.data) == "table" then
            table.insert(collections, response.data)
        end
        if type(response.models) == "table" then
            table.insert(collections, response.models)
        end
        if #response > 0 then
            table.insert(collections, response)
        end
    end

    for _, collection in ipairs(collections) do
        for _, model in ipairs(collection) do
            if type(model) == "table" then
                append_model_id(model_ids, seen, model.id or model.name)
            elseif type(model) == "string" then
                append_model_id(model_ids, seen, model)
            end
        end
    end

    table.sort(model_ids)
    return model_ids
end

function ModelLoader.fetch(profile)
    local https = require("ssl.https")
    local ltn12 = require("ltn12")
    local json = require("json")
    local request = ModelLoader.build_request(profile)
    local response_body = {}

    https.TIMEOUT = tonumber(profile and profile.timeout) or 15

    local _, code = https.request {
        url = request.url,
        method = request.method,
        headers = request.headers,
        sink = ltn12.sink.table(response_body),
    }

    local code_number = tonumber(code)
    local response_text = table.concat(response_body)

    if not code_number or code_number < 200 or code_number >= 300 then
        return nil, "Could not load models from provider: " .. tostring(code)
    end

    local ok, decoded = pcall(function()
        return json.decode(response_text)
    end)
    if not ok or type(decoded) ~= "table" then
        return nil, "Provider returned an unreadable model list."
    end

    local models = ModelLoader.extract_model_ids(decoded)
    if #models == 0 then
        return nil, "Provider did not return any selectable models."
    end

    return models
end

return ModelLoader
