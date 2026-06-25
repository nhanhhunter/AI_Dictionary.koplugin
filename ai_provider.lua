local Provider = {}

local ENDPOINTS = {
    openai_chat = "/chat/completions",
    openai_responses = "/responses",
    anthropic = "/messages",
}

local FULL_ENDPOINT_PATTERNS = {
    openai_chat = "/chat/completions$",
    openai_responses = "/responses$",
    anthropic = "/messages$",
}

local function trim(value)
    if type(value) ~= "string" then
        return value
    end
    return value:match("^%s*(.-)%s*$")
end

local function copy_messages(messages)
    local copied = {}
    for i = 1, #messages do
        copied[i] = {
            role = messages[i].role,
            content = messages[i].content,
        }
    end
    return copied
end

local function copy_parameters(target, source)
    if type(source) ~= "table" then
        return
    end
    for key, value in pairs(source) do
        target[key] = value
    end
end

local function append_endpoint(base_url, provider)
    local base = trim(base_url or "")
    base = base:gsub("/*$", "")
    if base == "" then
        return ENDPOINTS[provider]
    end
    local full_endpoint_pattern = FULL_ENDPOINT_PATTERNS[provider]
    if full_endpoint_pattern and base:match(full_endpoint_pattern) then
        return base
    end
    return base .. ENDPOINTS[provider]
end

local function collect_system_and_messages(messages)
    local system_parts = {}
    local non_system = {}

    for i = 1, #messages do
        local message = messages[i]
        if message.role == "system" then
            table.insert(system_parts, tostring(message.content or ""))
        else
            table.insert(non_system, {
                role = message.role,
                content = message.content,
            })
        end
    end

    return table.concat(system_parts, "\n\n"), non_system
end

local function numeric_or_nil(value)
    if type(value) == "number" then
        return value
    end
    if type(value) == "string" and value ~= "" then
        return tonumber(value)
    end
    return nil
end

function Provider.endpoint_url(profile)
    return append_endpoint(profile.base_url, profile.provider)
end

function Provider.build_request(messages, profile)
    profile = profile or {}
    messages = messages or {}

    local provider = profile.provider or "openai_chat"
    local body = {
        model = profile.model,
    }
    local headers = {
        ["Content-Type"] = "application/json",
    }

    if provider == "anthropic" then
        local system_text, anthropic_messages = collect_system_and_messages(messages)
        body.messages = anthropic_messages
        body.max_tokens = numeric_or_nil(profile.max_tokens) or 1024
        if system_text ~= "" then
            body.system = system_text
        end
        copy_parameters(body, profile.additional_parameters)
        headers["x-api-key"] = profile.api_key or ""
        headers["anthropic-version"] = profile.anthropic_version or "2023-06-01"
    elseif provider == "openai_responses" then
        local instructions, input_messages = collect_system_and_messages(messages)
        body.input = input_messages
        if instructions ~= "" then
            body.instructions = instructions
        end
        local max_tokens = numeric_or_nil(profile.max_tokens)
        if max_tokens then
            body.max_output_tokens = max_tokens
        end
        copy_parameters(body, profile.additional_parameters)
        headers.Authorization = "Bearer " .. (profile.api_key or "")
    else
        body.messages = copy_messages(messages)
        local max_tokens = numeric_or_nil(profile.max_tokens)
        if max_tokens then
            body.max_tokens = max_tokens
        end
        copy_parameters(body, profile.additional_parameters)
        headers.Authorization = "Bearer " .. (profile.api_key or "")
    end

    return {
        url = Provider.endpoint_url(profile),
        method = "POST",
        headers = headers,
        body = body,
    }
end

local function append_text(parts, value)
    if type(value) == "string" and value ~= "" then
        table.insert(parts, value)
    end
end

local function extract_from_output_items(output)
    local parts = {}
    if type(output) ~= "table" then
        return nil
    end

    for _, item in ipairs(output) do
        if type(item) == "table" then
            if type(item.content) == "table" then
                for _, content in ipairs(item.content) do
                    if type(content) == "table" then
                        append_text(parts, content.text)
                    end
                end
            end
            append_text(parts, item.text)
        end
    end

    if #parts > 0 then
        return table.concat(parts)
    end
    return nil
end

function Provider.extract_text(response, profile)
    profile = profile or {}
    local provider = profile.provider or "openai_chat"

    if provider == "anthropic" then
        local parts = {}
        if type(response.content) == "table" then
            for _, block in ipairs(response.content) do
                if type(block) == "table" then
                    append_text(parts, block.text)
                end
            end
        end
        if #parts > 0 then
            return table.concat(parts)
        end
    elseif provider == "openai_responses" then
        if type(response.output_text) == "string" then
            return response.output_text
        end
        local output_text = extract_from_output_items(response.output)
        if output_text then
            return output_text
        end
    else
        if response.choices and response.choices[1] and response.choices[1].message then
            return response.choices[1].message.content
        end
    end

    return nil
end

return Provider
