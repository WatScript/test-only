-- Language: Luau | File: SebutkanSemuaNama.lua | Target: Roblox Client (Luau)
-- FULL LUA: Random VIP Keys with Link Generator Button, 1 Key = 1 Account Lock + Notice, Persistent Save Across Re-Execute, Owner Auto-VIP, Tab Colors & Compact Info Layout

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local VirtualInputManager = game:GetService("VirtualInputManager")
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local parent_gui = (type(gethui)=="function" and (function() local ok,r=pcall(gethui) return ok and r or nil end)()) or (LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")) or (function() local ok,r=pcall(function() return game:GetService("CoreGui") end) return ok and r or nil end)()

-- ==========================================
-- FIRESERVER SYSTEM (Instant Submit)
-- ==========================================
local RS = game:GetService("ReplicatedStorage")
local _submit_remote = nil

pcall(function()
    local Remotes = RS:WaitForChild("Remotes", 10)
    local SubmitWord = Remotes:WaitForChild("SubmitWord", 10)
    _submit_remote = SubmitWord
end)

local old_gui = parent_gui:FindFirstChild("WatHUB_Rebuild_UI")
if old_gui then old_gui:Destroy() end

-- ==========================================
-- KONFIGURASI OWNER, LINK GET KEY, & DISCORD
-- ==========================================
local DISCORD_INVITE_LINK = "https://discord.gg/nb8Jq8EKDG"
local GET_KEY_LINK = "https://work.ink/3cuX/VIPWatHUB" -- Link work.ink (lepas iklan → dapat key)
local WATFREE_MAX_WORDS = 20
local KEY_SAVE_FILE = "WatHUB_VIP_LockData.json"

-- Masukkan username atau UserId Owner di sini agar otomatis akses WatVIP tanpa Key
local OWNER_USERNAMES = {
   -- [""] = true,
}

local OWNER_USER_IDS = {
     [7409549979] = true,
}

-- ==========================================
-- KONFIGURASI SUPABASE
-- ==========================================
local SUPABASE_API_URL        = "https://ppzwnjacebxinjiftjwj.supabase.co/rest/v1"
local SUPABASE_PUBLISHABLE_KEY = "sb_publishable_2KZ-PPJ1uEaJPPQvc_ohuA_FoJ1Ksw4"
local SUPABASE_TABLE          = "wathub_vip_locks"

-- ==========================================
-- KONFIGURASI KEY (SUPABASE f_keys)
-- Key dijana oleh Netlify dan disimpan terus ke Supabase.
-- Script ini verify dari sumber yang sama.
-- ==========================================

local function get_executor_request()
    if type(request)      == "function" then return request end
    if type(http)         == "table" and type(http.request) == "function" then return http.request end
    if type(syn)          == "table" and type(syn.request)  == "function" then return syn.request end
    if type(http_request) == "function" then return http_request end
    return nil
end

-- Semak 1 key ke Supabase melalui RPC check_key (senarai key TIDAK didedahkan).
-- Pulangan: true = sah, false = tak sah/tamat, nil = gagal sambung
local function is_key_valid(k)
    local req_fn = get_executor_request()
    if not req_fn then return nil end

    local ok, resp = pcall(req_fn, {
        Url     = SUPABASE_API_URL .. "/rpc/check_key",
        Method  = "POST",
        Headers = {
            ["apikey"]        = SUPABASE_PUBLISHABLE_KEY,
            ["Authorization"] = "Bearer " .. SUPABASE_PUBLISHABLE_KEY,
            ["Content-Type"]  = "application/json",
            ["Accept"]        = "application/json",
        },
        Body = HttpService:JSONEncode({ p_key = tostring(k or "") }),
    })
    if not ok or type(resp) ~= "table" then return nil end

    local body = tostring(resp.Body or resp.body or "")
    body = string.match(body, "^%s*(.-)%s*$") or ""
    if body == "true" then return true end
    if body == "false" then return false end
    return nil
end

local USER_ICON_ASSET = "rbxassetid://117209290368597"
local CROWN_ICON_ASSET = "rbxassetid://6031075938"
local INFO_TAB_ICON = "rbxassetid://6026568198"
local CHECK_ICON_ASSET = "rbxassetid://6031094667"

local function get_current_game_name()
    local fallback = (game.Name and game.Name ~= "") and game.Name or "Roblox Game"
    local ok, info = pcall(function()
        return MarketplaceService:GetProductInfo(game.PlaceId)
    end)
    if ok and info and type(info.Name) == "string" and info.Name ~= "" then
        return info.Name
    end
    return fallback
end

local CURRENT_GAME_NAME = get_current_game_name()

local function get_player_username()
    if LocalPlayer and type(LocalPlayer.Name) == "string" and LocalPlayer.Name ~= "" then
        return LocalPlayer.Name
    end
    return "GuestPlayer"
end

local function is_owner_player()
    local uname = string.lower(get_player_username())
    if OWNER_USERNAMES[uname] then
        return true
    end
    if LocalPlayer and OWNER_USER_IDS[LocalPlayer.UserId] then
        return true
    end
    return false
end

-- ==========================================
-- PENYIMPANAN DATA LOCK KEY (PERSISTENT ACROSS RE-EXECUTE)
-- ==========================================
local MemoryLockStore = _G.__WatHUB_VIP_LockStore or {
    bindings = {}, -- [KEY] = "UsernameLower"
    unlocked_users = {}, -- ["UsernameLower"] = KEY
}
_G.__WatHUB_VIP_LockStore = MemoryLockStore

local function sanitize_lock_table(raw_tbl)
    local clean = {
        bindings = {},
        unlocked_users = {},
    }
    if type(raw_tbl) == "table" then
        if type(raw_tbl.bindings) == "table" then
            for k, v in pairs(raw_tbl.bindings) do
                if type(k) == "string" and type(v) == "string" then
                    clean.bindings[string.upper(k)] = string.lower(v)
                end
            end
        end
        if type(raw_tbl.unlocked_users) == "table" then
            for u, k in pairs(raw_tbl.unlocked_users) do
                if type(u) == "string" and type(k) == "string" then
                    clean.unlocked_users[string.lower(u)] = string.upper(k)
                end
            end
        end
    end
    return clean
end

local function load_lock_data()
    local loaded = nil
    pcall(function()
        if type(isfile) == "function" and type(readfile) == "function" then
            if isfile(KEY_SAVE_FILE) then
                local content = readfile(KEY_SAVE_FILE)
                if type(content) == "string" and content ~= "" then
                    loaded = HttpService:JSONDecode(content)
                end
            end
        end
    end)
    if type(loaded) == "table" then
        MemoryLockStore = sanitize_lock_table(loaded)
        _G.__WatHUB_VIP_LockStore = MemoryLockStore
    else
        MemoryLockStore = sanitize_lock_table(MemoryLockStore)
        _G.__WatHUB_VIP_LockStore = MemoryLockStore
    end
    return MemoryLockStore
end

local function save_lock_data()
    _G.__WatHUB_VIP_LockStore = MemoryLockStore
    pcall(function()
        if type(writefile) == "function" then
            writefile(KEY_SAVE_FILE, HttpService:JSONEncode(MemoryLockStore))
        end
    end)
end

local function is_valid_generated_key(k, force_refresh)
    local clean_input = string.upper(string.match(tostring(k or ""), "^%s*(.-)%s*$") or "")
    if clean_input == "" then return false end
    return is_key_valid(clean_input) == true
end

load_lock_data()

-- (SUPABASE config dipindahkan ke atas, sebelum is_key_valid)

local function url_encode(str)
    if type(str) ~= "string" then return "" end
    return string.gsub(str, "([^%w%-_%.~])", function(c)
        return string.format("%%%02X", string.byte(c))
    end)
end

local function supabase_request(method, endpoint, body_tbl, prefer_header)
    local base_url = string.gsub(SUPABASE_API_URL, "/+$", "")
    local full_url = base_url .. "/" .. string.gsub(endpoint, "^/+", "")
    local headers = {
        ["apikey"] = SUPABASE_PUBLISHABLE_KEY,
        ["Authorization"] = "Bearer " .. SUPABASE_PUBLISHABLE_KEY,
        ["Content-Type"] = "application/json",
        ["Accept"] = "application/json",
    }
    if prefer_header and prefer_header ~= "" then
        headers["Prefer"] = prefer_header
    end

    local encoded_body = nil
    if body_tbl ~= nil then
        local ok_enc, enc = pcall(function()
            return HttpService:JSONEncode(body_tbl)
        end)
        if ok_enc then
            encoded_body = enc
        end
    end

    local req_fn = get_executor_request()
    if req_fn then
        local ok_req, resp = pcall(function()
            local opts = {
                Url = full_url,
                Method = method,
                Headers = headers,
            }
            if encoded_body ~= nil then
                opts.Body = encoded_body
            end
            return req_fn(opts)
        end)
        if ok_req and type(resp) == "table" then
            local status_code = tonumber(resp.StatusCode or resp.status_code or resp.Status or resp.status) or 200
            local raw_resp = resp.Body or resp.body or ""
            local decoded = nil
            if type(raw_resp) == "string" and raw_resp ~= "" then
                pcall(function()
                    decoded = HttpService:JSONDecode(raw_resp)
                end)
            end
            return true, status_code, decoded, raw_resp
        end
    end

    if method == "GET" then
        local ok_get, res = pcall(function()
            return HttpService:GetAsync(full_url, true, headers)
        end)
        if ok_get and type(res) == "string" then
            local decoded = nil
            if res ~= "" then
                pcall(function()
                    decoded = HttpService:JSONDecode(res)
                end)
            end
            return true, 200, decoded, res
        end
    end

    return false, 0, nil, ""
end

local function supabase_get_lock_by_key(clean_key)
    local endpoint = SUPABASE_TABLE .. "?vip_key=eq." .. url_encode(clean_key) .. "&select=vip_key,roblox_username,user_id"
    local ok, status_code, decoded = supabase_request("GET", endpoint, nil, nil)
    if ok and status_code >= 200 and status_code < 300 and type(decoded) == "table" then
        if #decoded > 0 and type(decoded[1]) == "table" then
            return true, decoded[1]
        end
        return true, nil
    end
    return false, nil
end

local function supabase_claim_key(clean_key, username, user_id)
    local numeric_uid = tonumber(user_id)
    if not numeric_uid or numeric_uid <= 0 then
        numeric_uid = (LocalPlayer and tonumber(LocalPlayer.UserId)) or 0
    end

    local payload = {
        vip_key = tostring(clean_key),
        roblox_username = tostring(username),
        user_id = numeric_uid,
    }

    local ok, status_code, decoded, raw_resp = supabase_request("POST", SUPABASE_TABLE, payload, "return=representation")

    if ok and status_code >= 200 and status_code < 300 then
        if type(decoded) == "table" then
            if #decoded > 0 and type(decoded[1]) == "table" then
                return true, decoded[1], status_code, raw_resp
            elseif decoded.vip_key then
                return true, decoded, status_code, raw_resp
            end
        end
        return true, payload, status_code, raw_resp
    end

    local low_err = string.lower(tostring(raw_resp or ""))
    if status_code == 409 or string.find(low_err, "duplicate", 1, true) or string.find(low_err, "unique", 1, true) then
        local check_ok, existing = supabase_get_lock_by_key(clean_key)
        if check_ok and existing then
            return false, existing, status_code, raw_resp
        end
    end

    return false, nil, status_code, raw_resp
end

local function get_player_user_id()
    if LocalPlayer and tonumber(LocalPlayer.UserId) then
        return tonumber(LocalPlayer.UserId)
    end
    return 0
end

local function check_initial_vip_access()
    if is_owner_player() then
        return true, "OWNER"
    end
    local uname = string.lower(get_player_username())
    local uid = get_player_user_id()
    local bound_key = MemoryLockStore.unlocked_users[uname]

    if bound_key and bound_key ~= "" then
        local clean_bound = string.upper(string.match(bound_key, "^%s*(.-)%s*$") or "")
        if clean_bound ~= "" and is_valid_generated_key(clean_bound, true) then
            local sb_ok, lock_row = supabase_get_lock_by_key(clean_bound)
            if sb_ok and type(lock_row) == "table" then
                local owner_name = string.lower(tostring(lock_row.roblox_username or ""))
                local owner_id = tonumber(lock_row.user_id) or 0
                local matches_user = (owner_name == uname) or (uid > 0 and owner_id == uid)
                if matches_user then
                    MemoryLockStore.bindings[clean_bound] = uname
                    MemoryLockStore.unlocked_users[uname] = clean_bound
                    save_lock_data()
                    return true, clean_bound
                else
                    MemoryLockStore.unlocked_users[uname] = nil
                    save_lock_data()
                    return false, nil
                end
            elseif sb_ok and lock_row == nil then
                local claimed_ok = supabase_claim_key(clean_bound, get_player_username(), uid)
                if claimed_ok then
                    MemoryLockStore.bindings[clean_bound] = uname
                    MemoryLockStore.unlocked_users[uname] = clean_bound
                    save_lock_data()
                    return true, clean_bound
                end
            end
        end
    end

    return false, nil
end

local function activate_vip_key_for_current_user(input_key)
    load_lock_data()
    local exact_name = get_player_username()
    local uname = string.lower(exact_name)
    local uid = get_player_user_id()
    local clean_key = string.upper(string.match(input_key or "", "^%s*(.-)%s*$") or "")

    -- STEP 1: Semak format key
    if clean_key == "" then
        return false, "Key kosong! Sila taip key anda."
    end

    -- STEP 2: Validate key melalui RPC check_key di Supabase
    -- nil = gagal sambung (tiada internet/executor), false = key tak sah/tamat
    local valid = is_key_valid(clean_key)
    if valid == nil then
        return false, "Gagal sambung ke server! Semak internet & cuba lagi."
    end
    if not valid then
        return false, "Key tidak wujud atau sudah tamat tempoh (6 jam). Jana key baru."
    end

    -- STEP 3: Semak lock di wathub_vip_locks
    local sb_ok, existing_lock = supabase_get_lock_by_key(clean_key)
    if not sb_ok then
        -- Supabase lock check gagal — tapi key valid, teruskan dengan local save
        MemoryLockStore.bindings[clean_key] = uname
        MemoryLockStore.unlocked_users[uname] = clean_key
        save_lock_data()
        return true, "Key aktif (mod offline)! WatVIP untuk @" .. exact_name
    end

    if type(existing_lock) == "table" then
        local locked_name = string.lower(tostring(existing_lock.roblox_username or ""))
        local locked_id = tonumber(existing_lock.user_id) or 0
        local same_account = (locked_name == uname) or (uid > 0 and locked_id == uid)

        if not same_account then
            return false, "Key ini sudah digunakan oleh akaun lain!"
        end

        MemoryLockStore.bindings[clean_key] = uname
        MemoryLockStore.unlocked_users[uname] = clean_key
        save_lock_data()
        return true, "Key WatVIP aktif & dikunci ke @" .. exact_name
    end

    -- STEP 4: Claim key (lock ke akaun ini)
    local claim_ok, claimed_row, claim_status, claim_raw = supabase_claim_key(clean_key, exact_name, uid)
    if not claim_ok then
        if type(claimed_row) == "table" then
            local locked_name = string.lower(tostring(claimed_row.roblox_username or ""))
            local locked_id = tonumber(claimed_row.user_id) or 0
            if locked_name ~= uname and not (uid > 0 and locked_id == uid) then
                return false, "Key ini sudah digunakan oleh akaun lain!"
            end
        end
        -- Claim gagal tapi key valid — save local sahaja
        MemoryLockStore.bindings[clean_key] = uname
        MemoryLockStore.unlocked_users[uname] = clean_key
        save_lock_data()
        return true, "Key aktif! (HTTP " .. tostring(claim_status) .. ") WatVIP untuk @" .. exact_name
    end

    MemoryLockStore.bindings[clean_key] = uname
    MemoryLockStore.unlocked_users[uname] = clean_key
    save_lock_data()
    return true, "Key WatVIP aktif & dikunci ke @" .. exact_name
end

-- ==========================================
-- WORDBANK (KATEGORI DAN JAWAPAN TERBAIK)
-- ==========================================
local WordBank = {
        ["Video Game"] = {
        "Mario", "Luigi", "Princess Peach", "Bowser", "Toad", "Yoshi", "Wario", "Waluigi", "Daisy", 
        "Rosalina", "Birdo", "Kamek", "Bowser Jr", "Koopa Troopa", "Goomba", "Boo", "Chain Chomp", 
        "Lakitu", "Bullet Bill", "Thwomp", "Link", "Zelda", "Ganondorf", "Impa", "Midna", "Navi", 
        "Epona", "Revali", "Daruk", "Mipha", "Urbosa", "Sidon", "Riju", "Yunobo", "Tulin", 
        "Samus Aran", "Ridley", "Metroid", "Kraid", "Mother Brain", "Pikachu", "Charizard", 
        "Mewtwo", "Eevee", "Gengar", "Snorlax", "Bulbasaur", "Squirtle", "Charmander", "Lucario", 
        "Greninja", "Rayquaza", "Lugia", "Ho-Oh", "Arceus", "Dialga", "Palkia", "Giratina", "Mew", 
        "Celebi", "Kirby", "King Dedede", "Meta Knight", "Bandana Dee", "Marx", "Magolor", 
        "Galacta Knight", "Taranza", "Susie", "Hyness", "Donkey Kong", "Diddy Kong", "Dixie Kong", 
        "Funky Kong", "Cranky Kong", "King K. Rool", "Lanky Kong", "Tiny Kong", "Chunky Kong", 
        "Rambi", "Fox McCloud", "Falco Lombardi", "Wolf O'Donnell", "Slippy Toad", "Peppy Hare", 
        "Krystal", "Pigma Dengar", "Andrew Oikonny", "Leon Powalski", "Panther Caroso", "Ness", 
        "Lucas", "Paula", "Jeff", "Poo", "Kumatora", "Duster", "Flint", "Claus", "Giygas", 
        "Porky Minch", "Masked Man", "Ninten", "Ana", "Loid", "Teddy", "Earthbound", "Mother 3", 
        "Fire Emblem", "Marth", "Roy", "Ike", "Lucina", "Robin", "Corrin", "Byleth", "Chrom", 
        "Lyndis", "Hector", "Eliwood", "Sonic", "Tails", "Knuckles", "Amy Rose", "Shadow", "Rouge", 
        "Silver", "Blaze", "Cream", "Cheese", "Eggman", "Metal Sonic", "Mephiles", "Infinite", 
        "Zavok", "Zazz", "Zomom", "Master Zik", "Zeena", "Zor", "Mega Man", "Proto Man", "Bass", 
        "Roll", "Dr Light", "Dr Wily", "Cut Man", "Guts Man", "Ice Man", "Fire Man", "Bomb Man", 
        "Elec Man", "Air Man", "Bubble Man", "Quick Man", "Crash Man", "Flash Man", "Heat Man", 
        "Wood Man", "Metal Man", "Ryu", "Ken", "Chun-Li", "Guile", "Blanka", "Zangief", "Dhalsim", 
        "Balrog", "Vega", "Sagat", "M. Bison", "Akuma", "Cammy", "T. Hawk", "Fei Long", "Dee Jay", 
        "E. Honda", "Dan", "Sakura", "Karin", "Pac-Man", "Ms. Pac-Man", "Blinky", "Pinky", "Inky", 
        "Clyde", "Galaga", "Space Invaders", "Asteroids", "Pong", "Tetris", "Frogger", 
        "Donkey Kong Arcade", "Q-Bert", "Centipede", "Missile Command", "Defender", "Zaxxon", 
        "Dig Dug", "Lara Croft", "Master Chief", "Cortana", "Arbiter", "Sergeant Johnson", 
        "Captain Price", "Ghost", "Soap", "Roach", "Shepherd", "Kratos", "Atreus", "Deimos", 
        "Ares", "Athena", "Zeus", "Poseidon", "Hades", "Freya", "Baldur", "Thor", "Odin", "Tyr", 
        "Mimir", "Brok", "Sindri", "Angrboda", "Surtr", "Nidhogg", "Fenrir", "Nathan Drake", 
        "Victor Sullivan", "Elena Fisher", "Chloe Frazer", "Sam Drake", "Rafe Adler", "Avery", 
        "Nadine Ross", "Cassie Drake", "Marisa Chase", "Joel", "Ellie", "Tess", "Bill", "Henry", 
        "Sam", "Tommy", "Maria", "Dina", "Jesse", "Abby", "Owen", "Mel", "Manny", "Nora", "Lev", 
        "Yara", "Isaac", "David", "Riley", "Aloy", "Erend", "Varl", "Sylens", "Avad", "Talanah", 
        "Zo", "Kotallo", "Hekarro", "Beta", "Jin Sakai", "Yuna", "Shimura", "Ryuzo", "Khotun Khan", 
        "Norio", "Sensei Ishikawa", "Lady Masako", "Taka", "Kenji", "Cloud Strife", 
        "Tifa Lockhart", "Aerith Gainsborough", "Sephiroth", "Barret Wallace", "Red XIII", 
        "Cid Highwind", "Yuffie Kisaragi", "Vincent Valentine", "Cait Sith", "Zack Fair", 
        "Genesis Rhapsodos", "Angeal Hewley", "Rufus Shinra", "Tseng", "Elena", "Rude", "Reno", 
        "Hojo", "Lucrecia", "Lightning", "Snow", "Hope", "Fang", "Vanille", "Sazh", "Noctis", 
        "Ignis", "Gladiolus", "Prompto", "Lunafreya", "Ardyn", "Cor", "Aranea", "Iris", "Tidus", 
        "Auron", "Lulu", "Wakka", "Kimahri", "Rikku", "Seymour", "Jecht", "Braska", "Tidus Sr", 
        "Terra Branford", "Locke Cole", "Celes Chere", "Edgar Figaro", "Sabin Figaro", 
        "Cyan Garamonde", "Gau", "Setzer Gabbiani", "Mog", "Umaro", "Gogo", "Relm Arrowny", 
        "Strago Magus", "Kefka Palazzo", "Gestahl", "Bartz Klauser", "Lenna Charlotte", 
        "Galuf Halm", "Faris Scherwiz", "Krile Mayer", "Exdeath", "Gilgamesh", "Enkidu", 
        "Cecil Harvey", "Rosa Joanna", "Kain Highwind", "Rydia", "Yang Fang Leiden", 
        "Edward Chris", "Tellah", "Palom", "Porom", "Golbez", "Zeromus", "Firion", "Guy", "Minwu", 
        "Leon", "Leila", "Ricard", "Emperor Mateus", "Deumion", "Warrior of Light", "Garland", 
        "Onion Knight", "Dark Knight", "Master", "Chaos", "Ezio Auditore", "Altair Ibn-La'Ahad", 
        "Connor Kenway", "Edward Kenway", "Arno Dorian", "Jacob Frye", "Evie Frye", "Bayek", 
        "Kassandra", "Alexios", "Eivor", "Basim", "Desmond Miles", "Lucy Stillman", 
        "Geralt of Rivia", "Ciri", "Yennefer", "Triss Merigold", "Dandelion", "Zoltan", "Vesemir", 
        "Lambert", "Eskel", "Regis", "Arthur Morgan", "John Marston", "Dutch van der Linde", 
        "Hosea Matthews", "Bill Williamson", "Javier Escuella", "Charles Smith", "Lenny Summers", 
        "Sean MacGuire", "Micah Bell", "Niko Bellic", "Roman Bellic", "Little Jacob", 
        "Brucie Kibbutz", "Dwayne Forge", "Luis Lopez", "Gay Tony", "Trevor Philips", 
        "Michael De Santa", "Franklin Clinton", "Lamar Davis", "Amanda De Santa", "Jimmy De Santa", 
        "Tracey De Santa", "Ron Jakowski", "Wade Hebert", "Lester Crest", "Dave Norton", 
        "Steve Haines", "Devin Weston", "CJ", "Sweet", "Big Smoke", "Ryder", "OG Loc", "Catalina", 
        "Zero", "Woozie", "Caesar", "Kendl", "Tommy Vercetti", "Ken Rosenberg", "Lance Vance", 
        "Sonny Forelli", "Ricardo Diaz", "Colonel Cortez", "Avery Carrington", "Mercedes Cortez", 
        "Phil Cassidy", "Umberto Robina", "Doom Slayer", "Samuel Hayden", "Deag Nilox", 
        "Deag Ranak", "Deag Grav", "Khan Maykr", "Icon of Sin", "BJ Blazkowicz", "Anya", 
        "Set Roth", "Sigrun", "Fergus", "Wyatt", "Gordon Freeman", "Alyx Vance", "Eli Vance", 
        "Barney Calhoun", "Wallace Breen", "G-Man", "Chell", "GLaDOS", "Wheatley", "Cave Johnson", 
        "Caroline", "Atlas", "P-Body", "Turret", "Companion Cube", "Aperture", "Commander Shepard", 
        "Garrus Vakarian", "Liara T'Soni", "Urdnot Wrex", "Tali'Zorah", "Ashley Williams", 
        "Kaidan Alenko", "Jack", "Miranda Lawson", "Thane Krios", "Grunt", "Mordin Solus", 
        "Samara", "Legion", "Javik", "James Vega", "EDI", "Admiral Hackett", "The Illusive Man", 
        "Kai Leng", "Solid Snake", "Big Boss", "Raiden", "Ocelot", "Meryl Silverburgh", 
        "Hal Emmerich", "Naomi Hunter", "Liquid Snake", "Vulcan Raven", "Psycho Mantis", 
        "Sniper Wolf", "Decoy Octopus", "Revolver Ocelot", "Gray Fox", "Vamp", "Fortune", "Fatman", 
        "Olga Gurlukovich", "Solidus Snake", "Dead Cell", "Dante", "Vergil", "Nero", "Lady", 
        "Trish", "Nico", "V", "Sparda", "Mundus", "Arkham", "Bayonetta", "Jeanne", "Luka", "Rodin", 
        "Cereza", "Enzo", "Ithavoll", "Balder", "Loptr", "Aesir", "2B", "9S", "A2", "Commander", 
        "Devola", "Popola", "Emil", "Adam", "Eve", "Red Girl", "Shovel Knight", "Shield Knight", 
        "King Knight", "Plague Knight", "Specter Knight", "Mage Knight", "Propeller Knight", 
        "Polar Knight", "Tinker Knight", "Treasure Knight", "Hollow Knight", "Hornet", "Grimm", 
        "Grimmchild", "Zote", "Bretta", "Cornifer", "Iselda", "Lemm", "Millibelle", "Ori", "Naru", 
        "Ku", "Gumo", "Sein", "Shriek", "Will", "Niwen", "Baur", "Cuphead", "Mugman", "Chalice", 
        "King Dice", "The Devil", "Grim Matchstick", "Djimmi", "Beppi", "Wally Warbles", 
        "Werner Werman", "Crash Bandicoot", "Coco Bandicoot", "Aku Aku", "Dr Neo Cortex", 
        "Dr N Gin", "Dingodile", "Tiny Tiger", "Dr Nefarious Tropy", "Nitrus Brio", "Oxide", 
        "Spyro", "Sparx", "Gnasty Gnorc", "Ripto", "Gulp", "Crush", "Hunter", "Elora", "Bianca", 
        "Red", "Ratchet", "Clank", "Jak", "Daxter", "Sackboy", "Ico", "Yorda", "Wander", "Agro", 
        "Dormin", "Sora", "Riku", "Kairi", "Roxas", "Axel", "Namine", "Xemnas", "Ansem", "Terra", 
        "Aqua", "Ventus", "Xehanort", "Master Eraqus", "Luxord", "Larxene", "Marluxia", "Vexen", 
        "Lexaeus", "Zexion", "Saix", "Rayman", "Globox", "Ly the Fairy", "Barbara", "Teensies", 
        "Mr Dark", "Rabbid", "Betilla", "Murfy", "Ting", "Banjo", "Kazooie", "Mumbo Jumbo", 
        "Tooty", "Bottles", "Gruntilda", "Humba Wumba", "Jamjars", "Klungo", "Brentilda", "Conker", 
        "Berri", "The Great Mighty Poo", "Professor Von Kripplespac", "Don Weaso", "Panther King", 
        "Heinrich", "Little Girl", "Buga", "Steve", "Alex", "Creeper", "Enderman", "Skeleton", 
        "Zombie", "Spider", "Villager", "Herobrine", "Notch", "Among Us Crewmate", 
        "Among Us Impostor", "Rocket", "Groot", "Starlord", "Gamora", "Mantis", "Drax", "Nebula", 
        "Thanos", "Halo Master Chief", "Guilty Spark", "Sergeant Avery Johnson", "Miranda Keyes", 
        "Captain Keyes", "Prophet of Truth", "Prophet of Regret", "Prophet of Mercy", "Didact", 
        "Isaac Clarke", "Ellie Langford", "John Carver", "Nicole Brennan", "Stross", 
        "Kendra Daniels", "Chen Hammond", "Daina Le Guin", "Jacob Temple", "Nolan Stross", "Alien", 
        "Predator", "Ellen Ripley", "Dutch", "Billy", "Mac", "Dillon", "Hawkins", "Poncho", "Anna", 
        "Marcus Fenix", "Dom Santiago", "Cole Train", "Baird", "Carmine", "Anya Stroud", 
        "Sam Byrne", "Jace Stratton", "Sofia Hendrick", "Paduk", "Lancer", "Hammerburst", 
        "Gnasher", "Boomshot", "Longshot", "Scorcher", "Torque Bow", "Mortar", "Mulcher", 
        "Booshka", "Agent 47", "Diana Burnwood", "Lucas Grey", "Olivia Hall", "Arthur Edwards", 
        "Providence", "Sam Fisher", "Victor Coste", "Anna Grimsdottir", "Altus", "Snake Pass", 
        "Yooka", "Laylee", "Trowzer", "Kartos", "Dr Puzz", "Capital B", "Dr Quack", "Five Tonics", 
        "Shovel", "Flame Sprite", "Paddle Star", "Chaos Orb", "Relic", "Whetstone", "Heirlooms", 
        "Wraith", "Bloodhound", "Bangalore", "Caustic", "Mirage", "Pathfinder", "Gibraltar", 
        "Lifeline", "Crypto", "Wattson", "Revenant", "Loba", "Rampart", "Horizon", "Fuse", 
        "Valkyrie", "Seer", "Ash", "Mad Maggie", "Newcastle", "Vantage", "Catalyst", "Ballistic", 
        "Conduit", "Alter", "Sparrow", "Titan Hunter", "Warlock", "Destiny Ghost", "Cayde-6", 
        "Zavala", "Ikora Rey", "Eris Morn", "Drifter", "Crow", "Mara Sov", "Uldren Sov", 
        "Ana Bray", "Osiris", "Saint-14", "Mithrax", "Empress Caiatl", "Oryx", "Crota", "Savathun", 
        "Rhulk", "Calus", "Dominus Ghaul", "Riven", "Fikrul", "Taniks", "Quria", "Doom", "Quake", 
        "Unreal Tournament", "Half-Life", "Portal", "Team Fortress 2", "Left 4 Dead", "Payday", 
        "PUBG", "Fortnite", "Apex Legends", "Warzone", "Valorant", "Overwatch", "Halo", 
        "Call of Duty", "Battlefield", "Counter-Strike", "Rainbow Six", "Escape from Tarkov", 
        "Minecraft", "Terraria", "Stardew Valley", "Factorio", "Rimworld", "Dwarf Fortress", 
        "Valheim", "Subnautica", "No Man's Sky", "Astroneer", "Dark Souls", "Elden Ring", 
        "Bloodborne", "Sekiro", "Demon's Souls", "Nioh", "Monster Hunter", "Dragon's Dogma", 
        "Mortal Shell", "Salt and Sanctuary", "Resident Evil", "Silent Hill", "Outlast", "Amnesia", 
        "SOMA", "Alien Isolation", "Five Nights at Freddy's", "Phasmophobia", "Visage", 
        "Layers of Fear", "The Witcher", "Skyrim", "Oblivion", "Morrowind", "Dragon Age", 
        "Mass Effect", "Baldur's Gate", "Divinity", "Pillars of Eternity", "Planescape Torment", 
        "Cyberpunk 2077", "Deus Ex", "Prey", "Dishonored", "Bioshock", "System Shock", "Prey 2017", 
        "Wolfenstein", "Doom Eternal", "Quake Champions", "Super Smash Bros", "Tekken", 
        "Mortal Kombat", "Street Fighter", "Guilty Gear", "BlazBlue", "King of Fighters", 
        "Virtua Fighter", "Dead or Alive", "Soul Calibur", "Gran Turismo", "Forza Horizon", 
        "Need for Speed", "Mario Kart", "F-Zero", "Burnout", "Ridge Racer", "Wipeout", 
        "Daytona USA", "OutRun", "FIFA", "PES", "NBA 2K", "Madden", "NHL", "MLB The Show", 
        "Tony Hawk", "SSX", "Skate", "Punch-Out", "Wii Sports", "Ring Fit", "Just Dance", 
        "Guitar Hero", "Rock Band", "Dance Dance Revolution", "Beatmania", "Taiko no Tatsujin", 
        "Osu", "Cytus", "Nintendo Switch", "PlayStation 5", "Xbox Series X", "Game Boy", 
        "GameCube", "Wii", "Wii U", "PS1", "PS2", "PS3", "PS4", "Xbox", "Xbox 360", "Xbox One", 
        "Dreamcast", "Sega Genesis", "SNES", "NES", "N64", "Atari", "Steam Deck", "PC Gaming", 
        "Arcade Machine", "Pinball Machine", "VR Headset", "Oculus", "PSVR", "HTC Vive", 
        "Meta Quest", "Joy-Con", "DualSense", "Xbox Controller", "GameCube Controller", 
        "N64 Controller", "Keyboard Mouse", "Joystick", "Fight Stick", "Steering Wheel", 
        "Dance Pad", "Light Gun", "Amiibo", "Skylanders", "Disney Infinity", "Loot Box", 
        "Battle Pass", "Season Pass", "DLC", "Expansion Pack", "Microtransaction", "Gacha", "RPG", 
        "FPS", "MOBA", "Battle Royale", "Sandbox", "Survival", "Horror", "Platformer", 
        "Fighting Game", "Racing Game", "Sports Game", "Simulation", "Strategy", "Tower Defense", 
        "Roguelike", "Roguelite", "Metroidvania", "Visual Novel", "Rhythm Game", "Puzzle Game", 
        "Open World", "Linear", "Multiplayer", "Co-op", "PvP", "PvE", "MMO", "MMORPG", "LAN Party", 
        "Esports", "Speedrun", "Noclip", "Glitch", "Easter Egg", "Secret Area", "Boss Fight", 
        "Final Boss", "Side Quest", "Main Quest", "Lore", "Cutscene", "NPC", "Respawn", 
        "Checkpoint", "Save Point", "Game Over", "1UP", "Extra Life", "High Score", "Achievement", 
        "Trophy", "Platinum Trophy", "100 Percent", "New Game Plus", "Hard Mode", "Permadeath", 
        "Roguelike Run", "Leaderboard", "Ranked Match", "Casual Match", "Roblox", "Free Fire", 
        "Mobile Legends", "Among Us", "Genshin Impact", "Honkai: Star Rail", "Grand Theft Auto V", 
        "Red Dead Redemption 2", "God of War", "The Last of Us", "The Witcher 3", "Overwatch 2", 
        "Counter-Strike 2", "Clash Royale", "Clash of Clans", "EA Sports FC", "Super Mario Bros.", 
        "The Legend of Zelda", "Pokemon", "Celeste", "Undertale", "Dead Cells", 
        "Sekiro: Shadows Die Twice", "Devil May Cry", "Subway Surfers", "Temple Run", 
        "Candy Crush Saga", "Angry Birds", "Dota 2", "League of Legends", "Rocket League", 
        "Fall Guys", "It Takes Two", "The Sims 4", "Animal Crossing", "Borderlands", "Fallout", 
        "Persona 5", "Final Fantasy", "Kingdom Hearts", "Baldur's Gate 3", "Starfield", 
        "Hogwarts Legacy", "Uncharted", "Ghost of Tsushima", "Rainbow Six Siege", "Destiny 2", 
        "Warframe", "Diablo", "World of Warcraft", "StarCraft", "Age of Empires", 
        "Super Smash Bros.", "Splatoon", "Sonic the Hedgehog", "Assassin's Creed", "Far Cry", 
        "Watch Dogs", "Palworld", "Lethal Company", "Dead by Daylight", "Rust", 
        "ARK: Survival Evolved", "The Forest", "Sons of the Forest", "DayZ", "Sea of Thieves", 
        "Star Citizen", "Elite Dangerous", "Kerbal Space Program", "Cities: Skylines", 
        "Planet Zoo", "Planet Coaster", "RollerCoaster Tycoon", "Civilization VI", "Total War", 
        "Crusader Kings III", "Europa Universalis IV", "Hearts of Iron IV", "Stellaris", "XCOM 2", 
        "Divinity: Original Sin 2", "Dragon's Dogma 2", "Monster Hunter: World", 
        "Monster Hunter Rise", "Nier: Automata", "Metal Gear Solid", "Death Stranding", "Control", 
        "Alan Wake", "Max Payne", "Halo Infinite", "Gears of War", "Titanfall 2", "Destiny", 
        "Payday 2", "Deep Rock Galactic", "Helldivers 2", "War Thunder", "World of Tanks", "osu!", 
        "Geometry Dash", "Brawl Stars", "Clash Mini", "Hay Day", "Boom Beach", 
        "Plants vs. Zombies", "Bloons TD 6", "Fruit Ninja", "Jetpack Joyride", "Crossy Road", 
        "Cut the Rope", "Where's My Water?", "Monument Valley", "Alto's Adventure", "Plague Inc.", 
        "Honkai Star Rail", "GTA V", "EA FC", "Super Mario Bros"
    },
    ["Makhluk Fiksi"] = {
        "Dragon", "Phoenix", "Unicorn", "Griffin", "Pegasus", "Minotaur", "Kraken", "Leviathan", "Hydra", "Cerberus",
        "Basilisk", "Vampire", "Werewolf", "Medusa", "Centaur", "Banshee", "Golem", "Elf", "Dwarf", "Mermaid",
        "Fairy", "Genie", "Yeti", "Bigfoot", "Dracula", "Zombie", "Ghost", "Troll", "Goblin", "Ogre",
        "Manticore", "Chimera", "Sphinx", "Cyclops", "Titan", "Nymph", "Satyr", "Fenrir", "Ifrit", "Ghoul",
        "Lich", "Siren", "Harpy", "Kelpie", "Wyvern", "Kappa", "Tengu", "Tanuki", "Kirin", "Leprechaun",
        "Pixie", "Garuda", "Wendigo", "Slenderman", "Doppelganger", "Mummy", "Skeleton", "Gargoyle", "Orc", "Hobbit",
        "Imp", "Gremlin", "Angel", "Demon", "Valkyrie", "Kitsune", "Oni", "Yokai", "Sasquatch", "Hippogriff",
        "Dementor", "Slime", "Monster", "Merman", "Boggart", "Chupacabra", "Jersey Devil", "Mothman", "Thunderbird", "Roc",
        "Cockatrice", "Gorgon", "Dryad", "Sylph", "Salamander", "Undine", "Gnome", "Brownie", "Poltergeist", "Wraith",
        "Specter", "Nuckelavee", "Selkie", "Rusalka", "Baba Yaga", "Cthulhu", "Behemoth", "Ziz", "Bahamut", "Quetzalcoatl",
        "Anubis", "Valravn", "Draugr", "Jotunn", "Frost Giant", "Fire Giant", "Sea Serpent", "Loch Ness Monster", "Skinwalker", "Shapeshifter",
        "Changeling", "Fae", "Sprite", "Will-o'-the-Wisp", "Redcap", "Puca", "Dullahan", "Jackalope", "Drop Bear", "Bunyip",
        "Rainbow Serpent", "Qilin", "Nian", "Huli Jing", "Jiangshi", "Yaoguai", "Mogwai", "Bakunawa", "Tikbalang", "Aswang",
        "Manananggal", "Kapre", "Pontianak", "Toyol", "Pocong", "Genderuwo", "Rakshasa", "Naga", "Asura", "Apsara",
        "Gandharva", "Kinnara", "Makara", "Sharabha", "Simurgh", "Ammit", "Serpopard", "Bennu", "Ouroboros", "World Serpent",
        "Jormungandr", "Sleipnir", "Huginn", "Muninn", "Ratatoskr", "Garmr", "Surtr", "Ymir", "Faun", "Maenad",
        "Stymphalian Bird", "Erymanthian Boar", "Nemean Lion", "Lernaean Hydra", "Ceryneian Hind", "Cretan Bull", "Orthrus", "Echidna", "Typhon", "Argus",
        "Talos", "Automaton", "Homunculus", "Familiar", "Hellhound", "Black Dog", "Barghest", "Grim", "Cu Sith", "Cait Sith",
        "Nekomata", "Bakeneko", "Inugami", "Kamaitachi", "Tsukumogami", "Nurarihyon", "Umi Bozu", "Gashadokuro", "Jorogumo", "Yuki-onna"
    
        "Table", "Chair", "Wardrobe", "Bed", "Bench", "Sofa", "Tripod", "Ladder", "Dog", "Cat"
    },
    ["Hal-hal di Laut"] = {
        "Coral Reef", "Ocean Trench", "Submarine", "Cruise Ship", "Cargo Ship", "Fishing Boat", "Lighthouse", "Starfish", "Seahorse", "Jellyfish",
        "Octopus", "Whale", "Shark", "Stingray", "Dolphin", "Sea Turtle", "Seaweed", "Clam", "Crab", "Lobster",
        "Wave", "Ocean Current", "Buoy", "Anchor", "Sea Sand", "Coral", "Plankton", "Algae", "Coral Rock", "Sailboat",
        "Tanker Ship", "Pier", "Harbor", "Tuna", "Salmon", "Squid", "Cuttlefish", "Shrimp", "Oyster", "Sea Snail",
        "Sea Anemone", "Sea Cucumber", "Moray Eel", "Blue Whale", "Great White Shark", "Clownfish", "Dugong", "Sea Lion", "Seal", "Sea Moss",
        "Kelp", "Marlin", "Swordfish", "Barracuda", "Cod", "Mackerel", "Sardine", "Narwhal", "Walrus", "Manatee",
        "Sea Urchin", "Pearl", "Sunken Treasure", "Shipwreck", "Saltwater", "Sea Salt", "Iceberg", "Tsunami", "Whirlpool", "Fishing Net",
        "Fishing Rod", "Scuba Diver", "Boat", "Canoe", "Ferry", "Warship", "Seaport", "Bay", "Strait", "Ocean",
        "Sea Foam", "Tide", "Low Tide", "High Tide", "Rip Current", "Sea Breeze", "Horizon", "Archipelago", "Island", "Atoll",
        "Lagoon", "Reef", "Abyssal Zone", "Deep Sea", "Hydrothermal Vent", "Seamount", "Continental Shelf", "Sandbar", "Shoal", "Cove",
        "Fjord", "Estuary", "Mangrove", "Tide Pool", "Driftwood", "Seashell", "Conch", "Scallop", "Mussel", "Barnacle",
        "Krill", "Copepod", "Pufferfish", "Lionfish", "Anglerfish", "Manta Ray", "Hammerhead Shark", "Whale Shark", "Tiger Shark", "Orca",
        "Humpback Whale", "Sperm Whale", "Beluga Whale", "Porpoise", "Sea Otter", "Marine Iguana", "Sea Snake", "Flying Fish", "Sunfish", "Coelacanth",
        "Nautilus", "Giant Squid", "Colossal Squid", "King Crab", "Horseshoe Crab", "Hermit Crab", "Prawn", "Sea Sponge", "Brittle Star", "Sand Dollar",
        "Diving Mask", "Snorkel", "Flippers", "Wetsuit", "Oxygen Tank", "Submersible", "Sonar", "Radar", "Lifeboat", "Life Jacket",
        "Lifebuoy", "Compass", "Nautical Chart", "Propeller", "Rudder", "Mast", "Sail", "Deck", "Cabin", "Porthole",
        "Yacht", "Catamaran", "Speedboat", "Jet Ski", "Kayak", "Surfboard", "Paddleboard", "Container Ship", "Aircraft Carrier", "Destroyer",
        "Tugboat", "Coast Guard", "Pirate Ship", "Galleon", "Oil Rig", "Offshore Wind Turbine", "Underwater Cable", "Sea Wall", "Breakwater", "Jetty"
    
        "Shirt", "Pants", "Underwear", "Socks", "Shoes", "Sandals", "Towel", "Soap", "Shampoo", "Toothbrush", "Toothpaste", "Perfume", "Deodorant", "Cosmetics", "Glasses", "Book", "Laptop", "Charger", "USB Cable", "Power Adapter"
    },
    ["Hal-hal di Mal"] = {
        "Escalator", "Elevator", "Food Court", "Movie Theater", "Clothing Store", "Shoe Store", "Parking Lot", "ATM", "Cashier", "Chandelier",
        "Directory Sign", "Public Restroom", "Emergency Exit", "Discount", "Loyalty Card", "Shopping Bag", "Mannequin", "Kiosk", "Waiting Bench", "Security Guard",
        "Electronics Store", "Bookstore", "Pharmacy", "Convenience Store", "Toy Store", "Playground", "Prayer Room", "Nursing Room", "Information Desk", "Parking Garage",
        "Watch Store", "Jewelry Store", "Hair Salon", "Barbershop", "Optical Store", "Pet Shop", "Supermarket", "Sporting Goods Store", "Mall Map", "Cosmetics Store",
        "Currency Exchange", "Arcade", "Restaurant", "Cafe", "Bakery", "Coffee Shop", "Pastry Shop", "Handbag Store", "Sunglasses Store", "Phone Store",
        "Shopping Cart", "Shopping Basket", "Checkout Counter", "Cash Register", "Receipt", "Security Camera", "Entrance", "Exit", "Automatic Door", "Trash Can",
        "Fountain", "Indoor Plants", "Balcony", "Floor", "Glass Window", "Mirror", "Fitting Room", "Clothes Hanger", "Clothing Rack", "Price Tag",
        "Sale Sign", "Gift Card", "Credit Card", "Claw Machine", "Massage Chair", "Photo Booth", "Karaoke Booth", "Play Area", "Restroom", "Sink",
        "Department Store", "Boutique", "Perfume Shop", "Furniture Store", "Home Decor Store", "Music Store", "Game Store", "Comic Shop", "Candy Store", "Ice Cream Parlor",
        "Bubble Tea Shop", "Juice Bar", "Fast Food", "Buffet", "Dining Table", "Food Tray", "Napkin Dispenser", "Hand Sanitizer", "Stroller Rental", "Wheelchair",
        "Lost and Found", "Customer Service", "Valet Parking", "Parking Ticket", "Parking Meter", "Speed Bump", "Fire Extinguisher", "Sprinkler", "Air Conditioning", "Skylight",
        "Atrium", "Mezzanine", "Walkway", "Railing", "Benches", "Trash Bin", "Recycling Bin", "Vending Machine", "Water Fountain", "WiFi Hotspot",
        "Charging Station", "Digital Billboard", "Promotional Banner", "Holiday Decorations", "Christmas Tree", "Display Window", "Barcode Scanner", "POS Terminal", "Shopping List", "Coupon",
        "Voucher", "Clearance Rack", "New Arrivals", "Bestseller", "Size Chart", "Dressing Room", "Shoe Horn", "Mirror Stand", "Security Tag", "Sensor Gate"
    
        "House", "Apartment", "Building", "School", "Hospital", "Shopping Mall", "Market", "Train Station", "Airport", "Harbor", "Church", "Mosque", "Temple", "Museum", "Library", "Hotel", "Office", "Factory", "Warehouse", "Prison", "Palace", "Fortress", "Tower", "Bridge", "Tunnel", "Stadium", "Park", "Zoo", "University", "Laboratory", "Bank", "Police Station", "Fire Station", "City Hall", "Embassy", "Military Base", "Bus Terminal", "Traditional Market", "Diner", "Salon", "Spa", "Gym", "Swimming Pool", "Sports Field", "Botanical Garden", "City Forest", "Cemetery", "Eiffel Tower", "Leaning Tower of Pisa", "Great Wall of China", "Taj Mahal", "Pyramid", "Borobudur", "Prambanan", "Monastery", "Shrine", "Clinic", "Health Center", "Post Office", "Repair Shop"
    },
    ["Hal-hal di Peternakan"] = {
        "Cow Barn", "Chicken Coop", "Pasture", "Hay", "Tractor", "Milk Pail", "Wooden Fence", "Barn", "Dairy Cow", "Horse",
        "Goat", "Sheep", "Chicken", "Duck", "Pig", "Farmer", "Shovel", "Wheelbarrow", "Water Trough", "Animal Feed",
        "Field", "Fish Pond", "Pigsty", "Horse Stable", "Wire Fence", "Milking Machine", "Chicken Egg", "Manure", "Well", "Water Pump",
        "Guard Dog", "Bull", "Billy Goat", "Rooster", "Drake", "Goose", "Turkey", "Rabbit", "Pigeon", "Cornfield",
        "Wheat Field", "Rabbit Hutch", "Duck Pond", "Milk Tank", "Veterinary Medicine", "Chicken Feed", "Napier Grass", "Bran", "Fresh Milk", "Wool",
        "Pen", "Rancher", "Cow", "Calf", "Chick", "Kid", "Lamb", "Scarecrow", "Windmill", "Bucket",
        "Hoe", "Pitchfork", "Horse Cart", "Silo", "Haystack", "Seeds", "Fertilizer", "Soil", "Mud", "Compost",
        "Water Hose", "Egg Basket", "Saddle", "Horseshoe", "Feed Sack", "Grains", "Rubber Boots", "Straw Hat", "Storage Shed", "Gate",
        "Farmhouse", "Orchard", "Vineyard", "Greenhouse", "Plow", "Harvester", "Combine", "Seeder", "Sprinkler", "Irrigation",
        "Cistern", "Rain Barrel", "Salt Lick", "Feed Trough", "Hay Bale", "Straw", "Alfalfa", "Clover", "Oats", "Barley",
        "Soybeans", "Cattle", "Ox", "Mule", "Donkey", "Alpaca", "Llama", "Ostrich", "Emu", "Quail",
        "Guinea Fowl", "Peacock", "Barn Cat", "Sheepdog", "Border Collie", "Livestock", "Herd", "Flock", "Shearing", "Branding",
        "Ear Tag", "Halter", "Bridle", "Reins", "Stirrup", "Whip", "Wagon", "Trailer", "Pickup Truck", "Quad Bike",
        "Chainsaw", "Axe", "Rake", "Trowel", "Pruning Shears", "Toolbox", "Workshop", "Generator", "Solar Panel", "Weather Vane",
        "Barbed Wire", "Electric Fence", "Latch", "Padlock", "Lantern", "Flashlight", "Overalls", "Flannel Shirt", "Work Gloves", "Watering Can"
    
        "Mario", "Luigi", "Princess Peach", "Bowser", "Toad", "Yoshi", "Wario", "Waluigi", "Daisy", "Rosalina", "Birdo", "Kamek", "Bowser Jr", "Koopa Troopa", "Goomba", "Boo", "Chain Chomp", "Lakitu", "Bullet Bill", "Thwomp", "Link", "Zelda", "Ganondorf", "Impa", "Midna", "Navi", "Epona", "Revali", "Daruk", "Mipha", "Urbosa", "Sidon", "Riju", "Yunobo", "Tulin", "Samus Aran", "Ridley", "Metroid", "Kraid", "Mother Brain", "Pikachu", "Charizard", "Mewtwo", "Eevee", "Gengar", "Snorlax", "Bulbasaur", "Squirtle", "Charmander", "Lucario"
    },
    ["Hal-hal di Rumah"] = {
        "Living Room", "Bedroom", "Kitchen", "Bathroom", "Sofa", "Bed", "Wardrobe", "Dining Table", "Chair", "Television",
        "Refrigerator", "Lamp", "Window", "Door", "Roof", "Front Yard", "Garage", "Doormat", "Curtains", "Wall Clock",
        "Broom", "Mop", "Garden", "Fence", "Stairs", "Family Room", "Dining Room", "Storage Room", "Porch", "Balcony",
        "Well", "Bathtub", "Sink", "Stove", "Study Desk", "Bookshelf", "Mirror", "Carpet", "Painting", "Pillow",
        "Blanket", "Fan", "Air Conditioner", "Washing Machine", "Iron", "Vacuum Cleaner", "Water Dispenser", "Microwave", "Oven", "Kitchen Sink",
        "Laundry Room", "Clothesline", "Water Pump", "Water Tank", "Doorbell", "Security Camera", "Gate", "Aquarium", "Shoe Rack", "First Aid Kit",
        "Table", "Bolster", "Bedsheet", "Blinds", "Key", "Padlock", "Light Switch", "Power Outlet", "Cable", "TV Remote",
        "Speaker", "Router", "WiFi", "Telephone", "Computer", "Toilet", "Shower", "Bucket", "Dipper", "Trash Can",
        "Clothes Hanger", "Laundry Basket", "Houseplant", "Calendar", "Candle", "Flower Vase", "Photo Frame", "Ceiling", "Floor", "Wall",
        "Hallway", "Attic", "Basement", "Pantry", "Closet", "Dresser", "Nightstand", "Coffee Table", "Armchair", "Recliner",
        "Ottoman", "Bookcase", "Coat Rack", "Umbrella Stand", "Key Holder", "Mail Slot", "Mailbox", "Patio", "Deck", "Backyard",
        "Driveway", "Gutter", "Chimney", "Fireplace", "Mantel", "Thermostat", "Smoke Detector", "Carbon Monoxide Detector", "Fire Extinguisher", "Flashlight",
        "Extension Cord", "Power Strip", "Surge Protector", "Curtain Rod", "Window Sill", "Door Handle", "Door Lock", "Hinge", "Peephole", "Welcome Mat",
        "Rug", "Throw Pillow", "Duvet", "Comforter", "Pillowcase", "Mattress", "Bed Frame", "Headboard", "Alarm Clock", "Table Lamp",
        "Floor Lamp", "Ceiling Fan", "Chandelier", "Dishwasher", "Toaster", "Blender", "Coffee Maker", "Kettle", "Trash Bin", "Recycling Bin"
    
        "Shirt", "Pants", "Underwear", "Socks", "Shoes", "Sandals", "Towel", "Soap", "Shampoo", "Toothbrush", "Toothpaste", "Perfume", "Deodorant", "Cosmetics", "Glasses", "Book", "Laptop", "Charger", "USB Cable", "Power Adapter", "Umbrella", "Jacket", "Hat", "Scarf", "Wallet", "Passport", "Ticket", "Medicine", "Band-Aid", "Nail Clippers", "Comb", "Pocket Mirror", "Sanitary Pad", "Sunscreen", "Lotion", "Face Cream", "Face Mask", "Earphones", "Power Bank", "Camera", "Memory Card", "Pajamas", "Hotel Slippers", "Tissues", "Plastic Bag", "Luggage Tag", "Neck Pillow", "Eye Mask", "Dress Shirt", "T-Shirt"
    },
    ["Hal-hal di Rumah Sakit"] = {
        "Ambulance", "Emergency Room", "Hospital Ward", "Operating Room", "Pharmacy", "Stethoscope", "Syringe", "IV Drip", "Wheelchair", "Stretcher",
        "Surgical Mask", "Medical Gloves", "Thermometer", "Doctor", "Nurse", "Patient", "Prescription", "Examination Table", "Surgical Light", "Queue Board",
        "Blood Pressure Monitor", "Weighing Scale", "X-Ray", "Laboratory", "Ultrasound", "MRI", "CT Scan", "Defibrillator", "Oxygen Tank", "Oxygen Mask",
        "Band-Aid", "Bandage", "Medicine", "Vitamins", "Capsule", "Tablet", "Cough Syrup", "Ointment", "Eye Drops", "Waiting Room",
        "Receptionist", "Patient Card", "Medical Record", "Radiology Room", "ICU", "NICU", "Maternity Ward", "Incubator", "Gurney", "Corridor",
        "Isolation Ward", "Hospital Kitchen", "Medicine Storage", "Helipad", "Nebulizer", "Ventilator", "Scalpel", "Surgical Scissors", "Tweezers", "Cotton",
        "Rubbing Alcohol", "Antiseptic", "Gauze", "Cast", "Crutches", "Walking Cane", "Catheter", "Blood Bag", "Blood", "Microscope",
        "Test Tube", "Hand Sanitizer", "Soap", "Sink", "Privacy Curtain", "Call Button", "Patient Wristband", "Siren", "Blanket", "Pillow",
        "Surgeon", "Pediatrician", "Cardiologist", "Neurologist", "Dentist", "Pharmacist", "Paramedic", "Orderly", "Anesthesiologist", "Radiologist",
        "Lab Technician", "Physical Therapist", "Midwife", "Intern", "Resident", "Chief of Medicine", "Hospital Bed", "Bedpan", "Urine Bag", "IV Stand",
        "Heart Rate Monitor", "ECG", "EEG", "Pulse Oximeter", "Otoscope", "Ophthalmoscope", "Reflex Hammer", "Tongue Depressor", "Specimen Cup", "Petri Dish",
        "Centrifuge", "Autoclave", "Biohazard Bin", "Sharps Container", "Scrubs", "Lab Coat", "Face Shield", "Gown", "Hairnet", "Shoe Covers",
        "Splint", "Neck Brace", "Sling", "Ice Pack", "Heating Pad", "Saline Solution", "Antibiotics", "Painkillers", "Vaccine", "Anesthesia",
        "Stitches", "Sutures", "Staples", "Forceps", "Clamp", "Tourniquet", "First Aid Kit", "Crash Cart", "Morgue", "Chapel",
        "Cafeteria", "Gift Shop", "Elevator", "Ramp", "Handrail", "Visitor Pass", "Discharge Papers", "Medical Bill", "Insurance", "Chart"
    
        "House", "Apartment", "Building", "School", "Hospital", "Shopping Mall", "Market", "Train Station", "Airport", "Harbor", "Church", "Mosque", "Temple", "Museum", "Library", "Hotel", "Restaurant", "Office", "Factory", "Warehouse", "Prison", "Palace", "Fortress", "Tower", "Bridge", "Tunnel", "Stadium", "Movie Theater", "Park", "Zoo", "University", "Bank", "Police Station", "Fire Station", "City Hall", "Embassy", "Military Base", "Bus Terminal", "Traditional Market", "Supermarket", "Convenience Store", "Diner", "Cafe", "Salon", "Spa", "Gym", "Swimming Pool", "Sports Field", "Playground", "Botanical Garden"
    },
    ["Makanan"] = {
        "Fried Rice", "Fried Noodles", "Chicken Satay", "Meatballs", "Chicken Soup", "Beef Rendang", "Gado-Gado", "Padang Rice", "Fried Chicken", "Grilled Chicken",
        "Fried Catfish", "Stir-Fried Vegetables", "Coconut Rice", "Chicken Porridge", "Rice Cake", "Fried Tofu", "Fried Tempeh", "Black Beef Soup", "Jackfruit Stew", "Fish Cake",
        "Stuffed Pancake", "Yellow Rice", "Grilled Fish", "Soup", "Beef Stew", "Oxtail Soup", "Chicken Noodles", "Pizza", "Burger", "Sandwich",
        "Pasta", "Lasagna", "Steak", "Sushi", "Ramen", "Dim Sum", "Tom Yum", "Grilled Rice", "Noodle Soup", "Beef Ribs Soup",
        "Smashed Fried Chicken", "Fried Duck", "Grilled Duck", "Fried Fish", "White Rice", "Salad", "Taco", "Bread", "Cheese", "Omelet",
        "Fried Egg", "Sausage", "Curry", "Biryani", "Samosa", "Flatbread", "Kebab", "Spaghetti", "Macaroni", "French Fries",
        "Chicken Nuggets", "Hot Dog", "Pancake", "Waffle", "Cereal", "Oatmeal", "Yogurt", "Porridge", "Spring Roll", "Kimchi",
        "Bibimbap", "Tempura", "Teriyaki", "Udon", "Burrito", "Quesadilla", "Nachos", "Enchiladas", "Fajitas", "Guacamole",
        "Hummus", "Falafel", "Shawarma", "Gyro", "Pita Bread", "Couscous", "Paella", "Risotto", "Ravioli", "Gnocchi",
        "Fettuccine", "Carbonara", "Bolognese", "Pesto", "Bruschetta", "Garlic Bread", "Croissant", "Bagel", "Muffin", "Toast",
        "Scrambled Eggs", "Poached Egg", "Boiled Egg", "Bacon", "Ham", "Roast Beef", "Pork Chop", "Ribs", "Meatloaf", "Pot Roast",
        "Mashed Potatoes", "Baked Potato", "Hash Browns", "Tater Tots", "Onion Rings", "Mozzarella Sticks", "Chicken Wings", "Fish and Chips", "Clam Chowder", "Lobster Bisque",
        "Grilled Cheese", "BLT", "Club Sandwich", "Submarine Sandwich", "Panini", "Wrap", "Dumplings", "Wonton", "Gyoza", "Pad Thai",
        "Pho", "Banh Mi", "Laksa", "Nasi Lemak", "Char Kway Teow", "Hainanese Chicken Rice", "Peking Duck", "Sweet and Sour Pork", "Kung Pao Chicken", "Mapo Tofu",
        "Fried Calamari", "Grilled Salmon", "Tuna Steak", "Crab Cakes", "Shrimp Scampi", "Jambalaya", "Gumbo", "Chili", "Cornbread", "Beef Wellington"
    
        "Apple", "Banana", "Orange", "Mango", "Watermelon", "Grape", "Strawberry", "Carrot", "Spinach", "Tomato", "Broccoli", "Eggplant", "Cucumber", "Avocado", "Melon", "Rambutan", "Green Beans", "Shallot", "Garlic", "Longan", "Celery", "Cabbage", "Pumpkin", "Pineapple", "Papaya", "Snake Fruit", "Durian", "Coconut", "Water Spinach", "Mustard Greens", "Corn", "Potato", "Chili Pepper", "Pear", "Jackfruit", "Lychee", "Soursop", "Starfruit", "Guava", "Water Apple", "Kiwi", "Lemon", "Lime", "Passion Fruit", "Dragon Fruit", "Mangosteen", "Persimmon", "Cherry", "Blueberry", "Raspberry"
    },
    ["Hal-hal di Luar Angkasa"] = {
        "Black Hole", "Space Station", "Space Shuttle", "Asteroid Belt", "Telescope", "Spacecraft", "Saturn's Rings", "Milky Way", "Supernova", "Nebula",
        "Asteroid", "Comet", "Meteor", "Meteoroid", "Astronaut", "Satellite", "Solar System", "Planet", "Galaxy", "Star",
        "Moon", "Sun", "Rocket", "Mars", "Jupiter", "Saturn", "Venus", "Mercury", "Uranus", "Neptune",
        "Earth", "Pluto", "Eclipse", "Aurora", "Moon Crater", "Cosmic Dust", "Gravity", "Orbit", "Atmosphere", "Neutron Star",
        "Pulsar", "Quasar", "Dark Matter", "Dark Energy", "Big Bang", "ISS", "NASA", "SpaceX", "Andromeda", "Universe",
        "Vacuum", "Light Year", "Solar Eclipse", "Lunar Eclipse", "Solar Storm", "Shooting Star", "Spaceship", "UFO", "Alien", "Spacesuit",
        "Space Helmet", "Space Capsule", "Solar Panel", "Radar", "Constellation", "Orion", "Cosmos", "Full Moon", "Crescent Moon", "Cosmic Rays",
        "Red Giant", "White Dwarf", "Black Dwarf", "Brown Dwarf", "Blue Giant", "Binary Star", "Star Cluster", "Globular Cluster", "Open Cluster", "Exoplanet",
        "Gas Giant", "Ice Giant", "Terrestrial Planet", "Dwarf Planet", "Ceres", "Eris", "Haumea", "Makemake", "Kuiper Belt", "Oort Cloud",
        "Meteorite", "Meteor Shower", "Perseids", "Leonids", "Solar Flare", "Sunspot", "Corona", "Photosphere", "Chromosphere", "Solar Wind",
        "Magnetosphere", "Van Allen Belt", "Lagrange Point", "Event Horizon", "Singularity", "Wormhole", "Spacetime", "Relativity", "Zero Gravity", "Microgravity",
        "Spacewalk", "EVA", "Lunar Lander", "Rover", "Curiosity", "Perseverance", "Voyager", "Hubble Telescope", "James Webb Telescope", "Sputnik",
        "Apollo", "Launchpad", "Booster Rocket", "Thruster", "Heat Shield", "Docking Port", "Airlock", "Module", "Observatory", "Planetarium",
        "Big Dipper", "Little Dipper", "Ursa Major", "Ursa Minor", "Cassiopeia", "Scorpius", "Leo", "Taurus", "Gemini", "Zodiac",
        "North Star", "Polaris", "Sirius", "Alpha Centauri", "Proxima Centauri", "Betelgeuse", "Rigel", "Vega", "Antares", "Aldebaran"
    
        "Shirt", "Pants", "Underwear", "Socks", "Shoes", "Sandals", "Towel", "Soap", "Shampoo", "Toothbrush", "Toothpaste", "Perfume", "Deodorant", "Cosmetics", "Glasses", "Book", "Laptop", "Charger", "USB Cable", "Power Adapter", "Umbrella", "Jacket", "Hat", "Scarf", "Wallet", "Passport", "Ticket", "Medicine", "Band-Aid", "Nail Clippers", "Comb", "Pocket Mirror", "Sanitary Pad", "Sunscreen", "Lotion", "Face Cream", "Face Mask", "Earphones", "Power Bank", "Camera", "Memory Card", "Pajamas", "Hotel Slippers", "Tissues", "Plastic Bag", "Padlock", "Luggage Tag", "Neck Pillow", "Eye Mask", "Dress Shirt"
    },
    ["Kekuatan Super"] = {
        "Telekinesis", "Telepathy", "Flight", "Invisibility", "Regeneration", "Super Speed", "Super Strength", "Time Travel", "Laser Vision", "X-Ray Vision",
        "Super Hearing", "Dimensional Portal", "Fire Manipulation", "Water Manipulation", "Earth Manipulation", "Air Manipulation", "Lightning Manipulation", "Ice Manipulation", "Gravity Manipulation", "Shapeshifting",
        "Cloning", "Invulnerability", "Mind Reading", "Time Stop", "Reality Warping", "Super Leap", "Illusion Creation", "Power Absorption", "Light Manipulation", "Shadow Manipulation",
        "Healing", "Precognition", "Teleportation", "Shrinking", "Size Alteration", "Animal Communication", "Fire Breath", "Steel Skin", "Immortality", "Magnetism",
        "Levitation", "Hypnosis", "Mind Control", "Intangibility", "Elasticity", "Night Vision", "Ice Breath", "Weather Control", "Vanishing", "Camouflage",
        "Energy Shield", "Energy Blast", "Plant Manipulation", "Sound Manipulation", "Supersonic Scream", "Underwater Breathing", "Poison Touch", "Super Intelligence", "Super Reflexes", "Necromancy",
        "Pyrokinesis", "Hydrokinesis", "Geokinesis", "Aerokinesis", "Electrokinesis", "Cryokinesis", "Photokinesis", "Umbrakinesis", "Chronokinesis", "Biokinesis",
        "Technopathy", "Empathy", "Clairvoyance", "Astral Projection", "Possession", "Force Field", "Super Agility", "Super Endurance", "Super Stamina", "Super Balance",
        "Wall Crawling", "Web Shooting", "Acid Spit", "Venom", "Pheromone Control", "Sonic Boom", "Shockwave", "Earthquake Generation", "Tornado Creation", "Tsunami Creation",
        "Lava Manipulation", "Sand Manipulation", "Metal Manipulation", "Wood Manipulation", "Glass Manipulation", "Paper Manipulation", "Bone Manipulation", "Blood Manipulation", "Gravity Defiance", "Density Control",
        "Molecular Manipulation", "Atomic Manipulation", "Matter Transmutation", "Energy Conversion", "Kinetic Energy Absorption", "Thermal Vision", "Microscopic Vision", "Telescopic Vision", "360 Vision", "Echolocation",
        "Super Smell", "Super Taste", "Pain Immunity", "Disease Immunity", "Toxin Immunity", "Radiation Immunity", "Heat Immunity", "Cold Immunity", "Self-Destruction", "Resurrection",
        "Duplication", "Summoning", "Banishment", "Exorcism", "Soul Manipulation", "Dream Manipulation", "Memory Manipulation", "Emotion Manipulation", "Fear Inducement", "Luck Manipulation",
        "Probability Manipulation", "Age Manipulation", "Biological Manipulation", "Size Shifting", "Giant Form", "Miniaturization", "Vampirism", "Lycanthropy", "Dragon Transformation", "Phoenix Rebirth"
    
        "Mario", "Luigi", "Princess Peach", "Bowser", "Toad", "Yoshi", "Wario", "Waluigi", "Daisy", "Rosalina", "Birdo", "Kamek", "Bowser Jr", "Koopa Troopa", "Goomba", "Boo", "Chain Chomp", "Lakitu", "Bullet Bill", "Thwomp", "Link", "Zelda", "Ganondorf", "Impa", "Midna", "Navi", "Epona", "Revali", "Daruk", "Mipha", "Urbosa", "Sidon", "Riju", "Yunobo", "Tulin", "Samus Aran", "Ridley", "Metroid", "Kraid", "Mother Brain", "Pikachu", "Charizard", "Mewtwo", "Eevee", "Gengar", "Snorlax", "Bulbasaur", "Squirtle", "Charmander", "Lucario", "Greninja", "Rayquaza", "Lugia", "Ho-Oh", "Arceus", "Dialga", "Palkia", "Giratina", "Mew", "Celebi"
    },
    ["Reptil"] = {
        "Komodo Dragon", "Crocodile", "Alligator", "Iguana", "Monitor Lizard", "Gecko", "House Gecko", "Chameleon", "Tortoise", "Sea Turtle",
        "Cobra", "Python", "Reticulated Python", "Banded Krait", "Anaconda", "Sea Snake", "Tree Snake", "Lizard", "Snake", "Tokay Gecko",
        "Tuatara", "Gharial", "Saltwater Crocodile", "Nile Crocodile", "Land Tortoise", "Terrapin", "Green Sea Turtle", "Olive Ridley Turtle", "Green Tree Python", "Black Mamba",
        "Boa Constrictor", "King Cobra", "Rattlesnake", "Viper", "Desert Lizard", "Water Monitor", "Leatherback Turtle", "Hawksbill Turtle", "Caiman", "Rat Snake",
        "Indian Cobra", "Pit Viper", "Coral Snake", "Corn Snake", "Milk Snake", "Sailfin Lizard", "Garden Lizard", "Flying Lizard", "Asian Water Monitor", "Tree Monitor",
        "Red-Eared Slider", "Aldabra Giant Tortoise", "Galapagos Tortoise", "Softshell Turtle", "Box Turtle", "Snapping Turtle", "Loggerhead Turtle", "Kemp's Ridley Turtle", "Flatback Turtle", "Matamata",
        "American Alligator", "Chinese Alligator", "Spectacled Caiman", "Black Caiman", "Dwarf Caiman", "Mugger Crocodile", "American Crocodile", "Cuban Crocodile", "Orinoco Crocodile", "Dwarf Crocodile",
        "False Gharial", "Bearded Dragon", "Leopard Gecko", "Crested Gecko", "Day Gecko", "Frilled Lizard", "Thorny Devil", "Horned Lizard", "Blue-Tongued Skink", "Skink",
        "Anole", "Green Anole", "Basilisk Lizard", "Gila Monster", "Mexican Beaded Lizard", "Tegu", "Argentine Black and White Tegu", "Wall Lizard", "Glass Lizard", "Slow Worm",
        "Veiled Chameleon", "Panther Chameleon", "Jackson's Chameleon", "Pygmy Chameleon", "Green Iguana", "Marine Iguana", "Desert Iguana", "Rhinoceros Iguana", "Chuckwalla", "Uromastyx",
        "Garter Snake", "Bullsnake", "Gopher Snake", "Kingsnake", "Hognose Snake", "Ball Python", "Burmese Python", "Emerald Tree Boa", "Rainbow Boa", "Rosy Boa",
        "Copperhead", "Cottonmouth", "Water Moccasin", "Fer-de-Lance", "Bushmaster", "Gaboon Viper", "Puff Adder", "Saw-Scaled Viper", "Horned Viper", "Boomslang",
        "Taipan", "Inland Taipan", "Coastal Taipan", "Tiger Snake", "Brown Snake", "Eastern Brown Snake", "Death Adder", "Yellow-Bellied Sea Snake", "Blind Snake", "Threadsnake"
    
        "Table", "Chair", "Wardrobe", "Bed", "Bench", "Sofa", "Tripod", "Ladder", "Dog", "Cat", "Cow", "Horse", "Chicken", "Duck", "Goose", "Turkey", "Penguin", "Ostrich", "Ant", "Spider", "Cockroach", "Centipede", "Millipede", "Crab", "Shrimp", "Lobster", "Starfish", "Octopus", "Squid", "Ladybug", "Cricket", "Grasshopper", "Beetle", "Scorpion", "Human", "Elephant", "Giraffe", "Lion", "Tiger", "Bear", "Monkey", "Gorilla", "Kangaroo", "Rabbit", "Mouse", "Goat", "Sheep", "Pig", "Deer", "Zebra", "Rhinoceros", "Hippopotamus", "Frog", "Bird", "Eagle", "Pigeon", "Flamingo", "Stork", "Mosquito", "Fly", "Bee", "Butterfly", "Dragonfly", "Dining Table", "Study Desk", "Stool", "Bar Stool", "Footstool", "Ottoman", "Armchair"
    },
    ["Hal-hal di Pesta"] = {
        "Balloon", "Birthday Cake", "Candle", "Confetti", "Party Hat", "Party Horn", "Fireworks", "Decorations", "Photo Booth", "Fairy Lights",
        "Music", "DJ", "Invitation", "Gift", "Present", "Ribbon", "Banner", "Stage", "MC", "Food",
        "Drinks", "Soda", "Tart", "Pinata", "Paper Plate", "Plastic Cup", "Straw", "Foil Balloon", "Helium Balloon", "Blowing Candles",
        "Birthday Song", "Greeting Card", "Goodie Bag", "Gift Envelope", "Tablecloth", "Number Balloon", "Disco Light", "Backdrop", "Ice Cream", "Popcorn",
        "Candy", "Chocolate", "Sound System", "Live Band", "Magic Show", "Clown", "Flowers", "Cake", "Cupcake", "Dance Floor",
        "Disco Ball", "Speaker", "Microphone", "Mask", "Costume", "Camera", "Juice", "Ice Cubes", "Glass", "Plate",
        "Napkin", "Fork", "Spoon", "Chips", "Pizza", "Cookies", "Brownies", "Guests", "Host", "Karaoke",
        "Table", "Chair", "Wrapping Paper", "Envelope", "Crown", "Sash", "Menu", "Muffin", "Cold Drinks", "Lights",
        "Streamers", "Garland", "Bunting", "Centerpiece", "Cake Topper", "Sparklers", "Glow Sticks", "Party Favors", "Gift Box", "Bow",
        "Punch Bowl", "Punch", "Lemonade", "Iced Tea", "Fruit Platter", "Cheese Platter", "Sandwiches", "Nachos", "Dip", "Pretzels",
        "Marshmallows", "Lollipops", "Gummy Bears", "Jelly Beans", "Donuts", "Macarons", "Pie", "Pudding", "Catering", "Buffet",
        "Guestbook", "Polaroid Camera", "Selfie Stick", "Props", "Spotlight", "Fog Machine", "Bubble Machine", "Playlist", "Dance", "Games",
        "Musical Chairs", "Charades", "Limbo", "Trivia", "Raffle", "Prizes", "Trophy", "Medal", "Toast", "Champagne"
    
        "Macet", "Ban Kempes", "Ketiduran", "Alarm Tidak Berbunyi", "Ketinggalan Bus", "Hujan Deras", "Lupa Barang", "Sakit Perut", "Tidak Bisa Parkir", "Kunci Ketinggalan", "HP Mati", "GPS Salah Arah", "Kecelakaan di Jalan", "Antrian Panjang", "Lift Rusak", "Ketinggalan Kereta", "Bensin Habis", "Mogok di Jalan", "Salah Rute", "Kucing Kabur", "Harus Balik ke Rumah", "Terlambat Bangun", "Baju Belum Kering", "Lupa Ada Acara", "Sinyal Merah Terus", "Hewan Menyebrang Jalan", "Jalan Ditutup", "Demonstrasi", "Banjir", "Kabut Tebal", "Sepatu Putus", "Rambut Basah", "Makanan Tumpah ke Baju", "Bertemu Teman Lama", "Antrian ATM Panjang", "Warung Tutup", "Salah Ambil Jalan", "Terlalu Lama di Toilet", "Handphone Hilang", "Harus Jemput Seseorang", "Walking", "Running", "Jogging", "Sprinting", "Jumping", "Hopping", "Skipping", "Leaping", "Crawling", "Creeping", "Climbing", "Swimming", "Diving", "Floating", "Flying", "Gliding", "Soaring", "Hovering", "Slithering", "Sliding", "Skating", "Skiing", "Snowboarding", "Surfing", "Rolling", "Tumbling", "Spinning", "Twirling", "Dancing", "Marching"
    },
    ["Alat Musik"] = {
        "Guitar", "Piano", "Violin", "Drums", "Flute", "Trumpet", "Harmonica", "Saxophone", "Kolintang", "Sasando",
        "Accordion", "Double Bass", "Mandolin", "Xylophone", "Clarinet", "Ukulele", "Tambourine", "Harp", "Keyboard", "Bass Guitar",
        "Cello", "Gong", "Maracas", "Banjo", "Sitar", "Angklung", "Gamelan", "Trombone", "Oboe", "Bassoon",
        "Piccolo", "Timpani", "Cymbals", "Triangle", "Castanets", "Kalimba", "Didgeridoo", "Bagpipes", "Tabla", "Erhu",
        "Koto", "Djembe", "Conga", "Bongo", "Cajon", "Handpan", "Synthesizer", "Electric Guitar", "Acoustic Guitar", "Organ",
        "Viola", "Recorder", "Tuba", "Bell", "Ocarina", "French Horn", "Cornet", "Bugle", "Flugelhorn", "Euphonium",
        "Sousaphone", "Baritone Horn", "English Horn", "Contrabassoon", "Bass Clarinet", "Soprano Saxophone", "Alto Saxophone", "Tenor Saxophone", "Baritone Saxophone", "Pan Flute",
        "Tin Whistle", "Fife", "Shakuhachi", "Dizi", "Bansuri", "Ney", "Duduk", "Zurna", "Shawm", "Melodica",
        "Concertina", "Bandoneon", "Harpsichord", "Clavichord", "Celesta", "Grand Piano", "Upright Piano", "Electric Piano", "Pipe Organ", "Hammond Organ",
        "Classical Guitar", "Twelve-String Guitar", "Resonator Guitar", "Pedal Steel Guitar", "Lap Steel Guitar", "Lute", "Theorbo", "Zither", "Dulcimer", "Hammered Dulcimer",
        "Autoharp", "Psaltery", "Lyre", "Balalaika", "Domra", "Bouzouki", "Oud", "Shamisen", "Biwa", "Pipa",
        "Guzheng", "Guqin", "Yangqin", "Charango", "Cuatro", "Tres", "Berimbau", "Mbira", "Thumb Piano", "Marimba",
        "Vibraphone", "Glockenspiel", "Chimes", "Tubular Bells", "Cowbell", "Woodblock", "Claves", "Guiro", "Cabasa", "Shaker",
        "Rainstick", "Agogo", "Cuica", "Surdo", "Timbales", "Snare Drum", "Bass Drum", "Tom-Tom", "Hi-Hat", "Crash Cymbal",
        "Ride Cymbal", "Tam-Tam", "Steelpan", "Steel Drum", "Bodhran", "Taiko", "Darbuka", "Doumbek", "Frame Drum", "Bells"
    
        "Television", "Laptop", "Smartphone", "Tablet", "Refrigerator", "Washing Machine", "Air Conditioner", "Fan", "Iron", "Microwave", "Speaker", "Camera", "Printer", "Projector", "Smartwatch", "Vacuum Cleaner", "Hair Dryer", "Router", "Power Bank", "Water Dispenser", "Hard Drive", "Flash Drive", "Headset", "Earphones", "LED Light", "Monitor", "Mouse", "Charger", "Radio", "DVD Player", "Security Camera", "Drone", "Action Camera", "Smart TV", "PlayStation", "Xbox", "Nintendo Switch", "Earbuds", "Webcam", "Scanner", "Modem", "Air Purifier", "Humidifier", "Rice Cooker", "Blender", "Headphones", "Joystick", "VR Headset", "Dashcam", "Digital Camera"
    },
    ["Aplikasi"] = {
        "WhatsApp", "Instagram", "TikTok", "Facebook", "YouTube", "Shopee", "Tokopedia", "Gojek", "Grab", "Google",
        "Chrome", "Gmail", "Google Maps", "Spotify", "Netflix", "Discord", "Telegram", "Zoom", "Pinterest", "LinkedIn",
        "Snapchat", "Duolingo", "Messenger", "CapCut", "Canva", "Roblox", "Twitch", "Reddit", "Twitter", "X",
        "Waze", "Lazada", "Traveloka", "OVO", "GoPay", "Dana", "Microsoft Teams", "Notion", "Trello", "Slack",
        "Figma", "Photoshop", "Lightroom", "Shazam", "SoundCloud", "Threads", "Signal", "Viber", "Line", "KakaoTalk",
        "WeChat", "Skype", "FaceTime", "Vimeo", "Bilibili", "Crunchyroll", "Disney+", "Apple TV", "Prime Video", "Tumblr",
        "Apple Music", "Audible", "Kindle", "Kahoot", "Google Classroom", "Google Docs", "Google Sheets", "Google Drive", "Uber", "Amazon",
        "PayPal", "Safari", "Firefox", "Microsoft Edge", "Opera", "Microsoft Word", "Microsoft Excel", "PowerPoint", "Blogger", "Wattpad",
        "Webtoon", "Brave", "DuckDuckGo", "Tor Browser", "Outlook", "Yahoo Mail", "ProtonMail", "Dropbox", "OneDrive", "iCloud",
        "Box", "Mega", "Evernote", "OneNote", "Todoist", "Asana", "Monday", "Jira", "ClickUp", "Airtable",
        "Miro", "Illustrator", "Premiere Pro", "After Effects", "InDesign", "Audacity", "OBS Studio", "Streamlabs", "VLC", "WinRAR",
        "7-Zip", "Steam", "Epic Games", "Origin", "Battle.net", "Ubisoft Connect", "GOG Galaxy", "Xbox App", "PlayStation App", "Nintendo Switch Online",
        "Airbnb", "Booking.com", "Expedia", "Agoda", "TripAdvisor", "Skyscanner", "Uber Eats", "DoorDash", "Grubhub", "Deliveroo",
        "Foodpanda", "Zomato", "Yelp", "Venmo", "Cash App", "Zelle", "Stripe", "Wise", "Revolut", "Coinbase",
        "Binance", "Robinhood", "TradingView", "MetaTrader", "Strava", "MyFitnessPal", "Headspace", "Calm", "Fitbit", "Tinder"
    
        "Blox Fruits", "Brookhaven", "Adopt Me", "Tower of Hell", "Jailbreak", "Doors", "Arsenal", "Piggy", "Royale High", "MeepCity", "Murder Mystery 2", "Bee Swarm Simulator", "Natural Disaster Survival", "Build A Boat For Treasure", "Pet Simulator 99", "Anime Defenders", "Dress to Impress", "Work at a Pizza Place", "Survive the Killer", "BedWars", "Evade", "Fisch", "Rivals", "Blade Ball", "King Legacy", "Mic Up", "Obby Creator", "Escape Room", "Tycoon", "Simulator", "Deepwoken", "Arcane Odyssey", "Fruit Battlegrounds", "Sols RNG", "Funky Friday", "Islands", "Lumber Tycoon 2", "Mining Simulator", "Ninja Legends", "Ghost Simulator", "Shindo Life", "Demonfall", "Ro-Ghoul", "All Star Tower Defense", "Tower Defense Simulator", "The Mimic", "Apeirophobia", "3008", "Breaking Point", "Da Hood"
    },
    ["Bagian Tubuh"] = {
        "Head", "Hair", "Forehead", "Eyebrow", "Eye", "Nose", "Ear", "Cheek", "Lip", "Mouth",
        "Tooth", "Tongue", "Chin", "Neck", "Shoulder", "Chest", "Stomach", "Waist", "Hip", "Back",
        "Arm", "Elbow", "Wrist", "Hand", "Palm", "Finger", "Nail", "Thigh", "Knee", "Calf",
        "Ankle", "Foot", "Sole", "Toe", "Heel", "Eyelash", "Nose Hair", "Adam's Apple", "Rib", "Spine",
        "Buttocks", "Armpit", "Pulse", "Blood Vessel", "Skin", "Muscle", "Bone", "Joint", "Skull", "Brain",
        "Bone Marrow", "Nerve", "Heart", "Lung", "Liver", "Gallbladder", "Pancreas", "Spleen", "Kidney", "Bladder",
        "Large Intestine", "Small Intestine", "Appendix", "Esophagus", "Thyroid", "Tonsil", "Throat", "Tendon", "Ligament", "Eyelid",
        "Eyeball", "Jaw", "Gums", "Palate", "Collarbone", "Shin", "Thumb", "Index Finger", "Middle Finger", "Ring Finger",
        "Pinky Finger", "Knuckle", "Upper Arm", "Forearm", "Bicep", "Tricep", "Femur", "Kneecap", "Blood", "Scalp",
        "Temple", "Nostril", "Earlobe", "Eardrum", "Pupil", "Iris", "Cornea", "Retina", "Optic Nerve", "Tear Duct",
        "Molar", "Canine", "Incisor", "Wisdom Tooth", "Enamel", "Uvula", "Salivary Gland", "Vocal Cords", "Trachea", "Bronchi",
        "Alveoli", "Diaphragm", "Aorta", "Artery", "Vein", "Capillary", "Red Blood Cell", "White Blood Cell", "Platelet", "Plasma",
        "Lymph Node", "Adrenal Gland", "Pituitary Gland", "Hypothalamus", "Cerebellum", "Brainstem", "Spinal Cord", "Vertebra", "Pelvis", "Tailbone",
        "Humerus", "Radius", "Ulna", "Tibia", "Fibula", "Patella", "Tarsal", "Metatarsal", "Carpal", "Metacarpal",
        "Phalanges", "Sternum", "Scapula", "Shoulder Blade", "Abdomen", "Navel", "Belly Button", "Groin", "Hamstring", "Quadriceps",
        "Achilles Tendon", "Arch", "Instep", "Big Toe", "Pinky Toe", "Toenail", "Fingernail", "Cuticle", "Pore", "Sweat Gland"
    
        "Indonesian", "Malay", "English", "Japanese", "Korean", "Mandarin", "Arabic", "Spanish", "French", "German", "Russian", "Hindi", "Thai", "Vietnamese", "Italian", "Portuguese", "Dutch", "Turkish", "Greek", "Swedish", "Norwegian", "Polish", "Tagalog", "Buginese", "Madurese", "Tamil", "Sundanese", "Javanese", "Balinese", "Acehnese", "Batak", "Minangkabau", "Betawi", "Dayak", "Toraja", "Ambonese", "Papuan", "Ukrainian", "Romanian", "Czech"
    },
    ["Bahasa"] = {
        "Indonesian", "Malay", "English", "Japanese", "Korean", "Mandarin", "Arabic", "Spanish", "French", "German",
        "Russian", "Hindi", "Thai", "Vietnamese", "Italian", "Portuguese", "Dutch", "Turkish", "Greek", "Swedish",
        "Norwegian", "Polish", "Tagalog", "Buginese", "Madurese", "Tamil", "Sundanese", "Javanese", "Balinese", "Acehnese",
        "Batak", "Minangkabau", "Betawi", "Dayak", "Toraja", "Ambonese", "Papuan", "Ukrainian", "Romanian", "Czech",
        "Hungarian", "Finnish", "Danish", "Hebrew", "Persian", "Swahili", "Zulu", "Hausa", "Bengali", "Urdu",
        "Cantonese", "Hokkien", "Hakka", "Mongolian", "Kazakh", "Uzbek", "Azerbaijani", "Georgian", "Armenian", "Albanian",
        "Serbian", "Croatian", "Bosnian", "Slovenian", "Slovak", "Bulgarian", "Latvian", "Lithuanian", "Estonian", "Irish",
        "Welsh", "Catalan", "Icelandic", "Punjabi", "Marathi", "Gujarati", "Kannada", "Telugu", "Malayalam", "Burmese",
        "Khmer", "Lao", "Nepali", "Latin", "Afrikaans", "Maori", "Hawaiian", "Banjarese", "Sasak", "Makassarese",
        "Scottish Gaelic", "Basque", "Galician", "Maltese", "Luxembourgish", "Yiddish", "Sanskrit", "Pali", "Tibetan", "Uyghur",
        "Kyrgyz", "Tajik", "Turkmen", "Pashto", "Dari", "Kurdish", "Amharic", "Somali", "Yoruba", "Igbo",
        "Oromo", "Tigrinya", "Shona", "Xhosa", "Sesotho", "Tswana", "Wolof", "Fula", "Akan", "Twi",
        "Malagasy", "Samoan", "Tongan", "Fijian", "Tahitian", "Chamorro", "Cebuano", "Ilocano", "Hiligaynon", "Waray",
        "Bikol", "Kapampangan", "Pangasinan", "Tausug", "Maranao", "Maguindanao", "Sinhala", "Dhivehi", "Dzongkha", "Assamese",
        "Odia", "Maithili", "Bhojpuri", "Sindhi", "Kashmiri", "Konkani", "Manipuri", "Santali", "Dogri", "Bodo"
    
        "Head", "Hair", "Forehead", "Eyebrow", "Eye", "Nose", "Ear", "Cheek", "Lip", "Mouth", "Tooth", "Tongue", "Chin", "Neck", "Shoulder", "Chest", "Stomach", "Waist", "Hip", "Back", "Arm", "Elbow", "Wrist", "Hand", "Palm", "Finger", "Nail", "Thigh", "Knee", "Calf", "Ankle", "Foot", "Sole", "Toe", "Heel", "Eyelash", "Nose Hair", "Adam's Apple", "Rib", "Spine", "Buttocks", "Armpit", "Pulse", "Blood Vessel", "Skin", "Muscle", "Bone", "Joint", "Skull", "Brain"
    },
    ["Barang di Dapur"] = {
        "Stove", "Pot", "Frying Pan", "Spatula", "Spoon", "Fork", "Kitchen Knife", "Cutting Board", "Bowl", "Plate",
        "Glass", "Refrigerator", "Blender", "Mixer", "Oven", "Microwave", "Rice Cooker", "Can Opener", "Measuring Cup", "Ladle",
        "Turner", "Sieve", "Strainer", "Grater", "Baking Pan", "Steamer", "Kettle", "Teapot", "Cup", "Chopsticks",
        "Tray", "Oil Bottle", "Jar", "Mortar", "Pestle", "Pressure Cooker", "Air Fryer", "Juicer", "Toaster", "Baking Mold",
        "Whisk", "Steamer Pot", "Basin", "Mug", "Kitchen Scale", "Ice Cube Tray", "Aluminum Foil", "Sauce Bottle", "Spice Rack", "Kitchen Sink",
        "Faucet", "Knife", "Tongs", "Peeler", "Citrus Squeezer", "Water Dispenser", "Thermos", "Salt Shaker", "Sugar Bowl", "Bread Box",
        "Food Container", "Paper Towels", "Dish Towel", "Apron", "Oven Mitts", "Dish Soap", "Sponge", "Dish Rack", "Kitchen Cabinet", "Countertop",
        "Trash Can", "Gas Cylinder", "Gas Hose", "Lighter", "Teaspoon", "Tablespoon", "Serving Platter", "Soup Bowl", "Drinking Glass", "Funnel",
        "Rolling Pin", "Pastry Brush", "Cookie Cutter", "Muffin Tin", "Cake Pan", "Loaf Pan", "Sheet Pan", "Roasting Pan", "Dutch Oven", "Wok",
        "Skillet", "Saucepan", "Stockpot", "Double Boiler", "Colander", "Salad Spinner", "Garlic Press", "Meat Tenderizer", "Pizza Cutter", "Ice Cream Scoop",
        "Bottle Opener", "Corkscrew", "Potato Masher", "Egg Slicer", "Apple Corer", "Mandoline", "Zester", "Measuring Spoons", "Timer", "Meat Thermometer",
        "Plastic Wrap", "Parchment Paper", "Wax Paper", "Ziploc Bag", "Napkins", "Placemat", "Coaster", "Trivet", "Pot Holder", "Dishwasher",
        "Freezer", "Espresso Machine", "Coffee Grinder", "French Press", "Waffle Maker", "Slow Cooker", "Instant Pot", "Food Processor", "Stand Mixer", "Hand Mixer",
        "Scale", "Spice Jar", "Pepper Mill", "Oil Dispenser", "Vinegar Bottle", "Butter Dish", "Gravy Boat", "Pitcher", "Carafe", "Wine Glass"
    
        "Shirt", "Pants", "Underwear", "Socks", "Shoes", "Sandals", "Towel", "Soap", "Shampoo", "Toothbrush", "Toothpaste", "Perfume", "Deodorant", "Cosmetics", "Glasses", "Book", "Laptop", "Charger", "USB Cable", "Power Adapter", "Umbrella", "Jacket", "Hat", "Scarf", "Wallet", "Passport", "Ticket", "Medicine", "Band-Aid", "Nail Clippers", "Comb", "Pocket Mirror", "Sanitary Pad", "Sunscreen", "Lotion", "Face Cream", "Face Mask", "Earphones", "Power Bank", "Camera", "Memory Card", "Pajamas", "Hotel Slippers", "Tissues", "Plastic Bag", "Padlock", "Luggage Tag", "Neck Pillow", "Eye Mask", "Dress Shirt", "T-Shirt", "Trousers", "Shorts", "Skirt", "Dress", "Raincoat", "Gloves", "Sneakers", "Flip-Flops", "Blanket"
    },
    ["Barang di Kamar Mandi"] = {
        "Soap", "Shampoo", "Conditioner", "Toothbrush", "Toothpaste", "Towel", "Dipper", "Bucket", "Mirror", "Shower",
        "Toilet Brush", "Bath Mat", "Deodorant", "Body Scrub", "Sink", "Faucet", "Flip-Flops", "Floor Cleaner", "Basin", "Scrub Brush",
        "Bathtub", "Toilet Paper", "Facial Cleanser", "Rinse Cup", "Air Freshener", "Liquid Soap", "Soap Dish", "Towel Rack", "Loofah", "Mouthwash",
        "Cotton Pads", "Cotton Swabs", "Razor", "Shaving Cream", "Pomade", "Hair Dryer", "Comb", "Hairbrush", "Hair Clip", "Bathroom Scale",
        "Bathroom Light", "Shower Curtain", "Baby Soap", "Body Powder", "Lotion", "Toner", "Towel Hook", "Laundry Hamper", "Pumice Stone", "Bar Soap",
        "Toilet", "Drain", "Toothbrush Holder", "Dental Floss", "Tweezers", "Nail Clippers", "Nail File", "Hair Straightener", "Hair Oil", "Perfume",
        "Face Wash", "Face Mask", "Moisturizer", "Sunscreen", "First Aid Kit", "Band-Aid", "Bathrobe", "Scented Candle", "Tiles", "Trash Can",
        "Bleach", "Disinfectant", "Wet Wipes", "Face Towel", "Shower Cap", "Bidet", "Stool", "Hand Soap", "Pipe", "Shower Head",
        "Plunger", "Toilet Seat", "Flush Handle", "Toilet Tank", "Medicine Cabinet", "Vanity", "Countertop", "Drain Stopper", "Bath Bomb", "Bath Salts",
        "Bubble Bath", "Shower Gel", "Body Wash", "Exfoliator", "Cleansing Oil", "Micellar Water", "Serum", "Eye Cream", "Lip Balm", "Aftershave",
        "Electric Shaver", "Trimmer", "Curling Iron", "Hair Spray", "Hair Gel", "Hair Mousse", "Dry Shampoo", "Hair Tie", "Bobby Pin", "Headband",
        "Hand Towel", "Bath Sheet", "Washcloth", "Shower Caddy", "Soap Dispenser", "Tissue Box", "Exhaust Fan", "Heated Towel Rail", "Nightlight", "Scale"
    
        "Shirt", "Pants", "Underwear", "Socks", "Shoes", "Sandals", "Cosmetics", "Glasses", "Book", "Laptop", "Charger", "USB Cable", "Power Adapter", "Umbrella", "Jacket", "Hat", "Scarf", "Wallet", "Passport", "Ticket", "Medicine", "Pocket Mirror", "Sanitary Pad", "Face Cream", "Earphones", "Power Bank", "Camera", "Memory Card", "Pajamas", "Hotel Slippers", "Tissues", "Plastic Bag", "Padlock", "Luggage Tag", "Neck Pillow", "Eye Mask", "Dress Shirt", "T-Shirt", "Trousers", "Shorts", "Skirt", "Dress", "Raincoat", "Gloves", "Sneakers", "Blanket", "Makeup Pouch", "ID Card", "Cash", "ATM Card", "Sunglasses", "Swimsuit", "Belt", "Tie", "Sweater", "Hoodie", "Cardigan", "Blazer", "Suit", "Coat", "Jeans", "Leggings", "Tracksuit", "Gym Clothes", "Sports Bra", "Boxers", "Briefs", "Undershirt", "Nightgown", "Beanie", "Sun Hat", "Cap", "Dress Shoes", "Boots", "Heels", "Running Shoes", "Water Shoes", "Hair Ties", "Bobby Pins", "Makeup Remover"
    },
    ["Barang Elektronik"] = {
        "Television", "Laptop", "Smartphone", "Tablet", "Refrigerator", "Washing Machine", "Air Conditioner", "Fan", "Iron", "Microwave",
        "Speaker", "Camera", "Printer", "Projector", "Smartwatch", "Vacuum Cleaner", "Hair Dryer", "Router", "Power Bank", "Water Dispenser",
        "Hard Drive", "Flash Drive", "Headset", "Earphones", "LED Light", "Monitor", "Keyboard", "Mouse", "Charger", "Radio",
        "DVD Player", "Security Camera", "Drone", "Action Camera", "Smart TV", "PlayStation", "Xbox", "Nintendo Switch", "Earbuds", "Webcam",
        "Scanner", "Modem", "Air Purifier", "Humidifier", "Rice Cooker", "Blender", "Headphones", "Joystick", "VR Headset", "Dashcam",
        "Digital Camera", "DSLR Camera", "Tripod", "Ring Light", "Microphone", "Amplifier", "Subwoofer", "Soundbar", "Home Theater", "Mobile Phone",
        "Computer", "HDMI Cable", "USB Cable", "Power Outlet", "Smart Speaker", "Smart Bulb", "Smart Lock", "Thermostat", "Baby Monitor", "E-Reader",
        "Calculator", "Digital Clock", "Alarm Clock", "Electric Oven", "Toaster", "Air Fryer", "Electric Kettle", "Sewing Machine", "Soldering Iron", "Power Strip",
        "Desktop PC", "Motherboard", "Graphics Card", "Processor", "RAM", "SSD", "Power Supply", "Cooling Fan", "Network Switch", "WiFi Extender",
        "Bluetooth Speaker", "Portable Speaker", "Turntable", "Record Player", "CD Player", "MP3 Player", "Walkie-Talkie", "Fax Machine", "Photocopier", "Shredder",
        "Laminator", "Barcode Scanner", "Card Reader", "Cash Register", "GPS Navigator", "Radar Detector", "Metal Detector", "Electric Toothbrush", "Electric Razor", "Curling Iron",
        "Hair Straightener", "Massager", "Heating Pad", "Electric Blanket", "Dehumidifier", "Space Heater", "Ceiling Fan", "Exhaust Fan", "Dishwasher", "Dryer",
        "Freezer", "Wine Cooler", "Coffee Maker", "Espresso Machine", "Food Processor", "Stand Mixer", "Hand Mixer", "Slow Cooker", "Pressure Cooker", "Waffle Maker",
        "Sandwich Maker", "Juicer", "Induction Cooktop", "Range Hood", "Garbage Disposal", "Water Heater", "Smoke Detector", "Doorbell", "Intercom", "Smart Scale"
    
        "Guitar", "Piano", "Violin", "Drums", "Flute", "Trumpet", "Harmonica", "Saxophone", "Kolintang", "Sasando", "Accordion", "Double Bass", "Mandolin", "Xylophone", "Clarinet", "Ukulele", "Tambourine", "Harp", "Bass Guitar", "Cello", "Gong", "Maracas", "Banjo", "Sitar", "Angklung", "Gamelan", "Trombone", "Oboe", "Bassoon", "Piccolo", "Timpani", "Cymbals", "Triangle", "Castanets", "Kalimba", "Didgeridoo", "Bagpipes", "Tabla", "Erhu", "Koto", "Djembe", "Conga", "Bongo", "Cajon", "Handpan", "Synthesizer", "Electric Guitar", "Acoustic Guitar", "Organ", "Viola", "Recorder", "Tuba", "Bell", "Ocarina", "French Horn", "Cornet", "Bugle", "Flugelhorn", "Euphonium", "Sousaphone"
    },
    ["Barang Mahal"] = {
        "Diamond", "Gold Bar", "Luxury Watch", "Sports Car", "Yacht", "Private Jet", "Helicopter", "Private Island", "Penthouse", "Luxury Villa",
        "Rare Painting", "Pearl", "Sapphire", "Ruby", "Emerald", "Rolex Watch", "Hermes Bag", "Louis Vuitton Bag", "Designer Shoes", "Gold Jewelry",
        "Diamond Necklace", "Diamond Ring", "Diamond Bracelet", "Lamborghini", "Ferrari", "Bugatti", "Rolls-Royce", "Cruise Ship", "Palace", "Mansion",
        "Art Collection", "Vintage Wine", "Caviar", "Truffle", "Persian Rug", "Grand Piano", "Crystal", "Fine China", "Meteorite", "Luxury Perfume",
        "Chanel Bag", "Dior Bag", "Prada Bag", "Gucci Bag", "Patek Philippe Watch", "Richard Mille Watch", "Supercar", "Hypercar", "Gold", "Platinum",
        "Crown", "Tiara", "Castle", "Limousine", "Porsche", "Bentley", "Aston Martin", "McLaren", "Antique Statue", "Antiques",
        "Rare Coin", "Rare Stamp", "Champagne", "Wagyu Beef", "Saffron", "Lobster", "Kopi Luwak", "Gaming PC", "Space Ticket", "Five-Star Hotel",
        "Luxury Resort", "Skyscraper", "Racehorse", "Giant Aquarium", "Home Theater", "Swimming Pool", "Sauna", "Private Chef", "Bodyguard", "Chauffeur",
        "Emerald Necklace", "Ruby Ring", "Sapphire Earrings", "Platinum Watch", "Cartier Bracelet", "Tiffany Jewelry", "Haute Couture", "Silk Dress", "Cashmere Coat", "Fur Coat",
        "Designer Sunglasses", "First Class Ticket", "Private Suite", "Golf Club Membership", "Country Club", "Polo Pony", "Sailboat", "Catamaran", "Submarine", "Spacecraft",
        "Satellite", "Gold Coin", "Silver Bar", "Rhodium", "Palladium", "Tanzanite", "Alexandrite", "Opal", "Jade", "Rare Book",
        "First Edition Book", "Manuscript", "Fossil", "Dinosaur Skeleton", "Stradivarius Violin", "Antique Clock", "Faberge Egg", "Chandelier", "Marble Statue", "Bronze Sculpture",
        "Sports Team", "Record Label", "Movie Studio", "Tech Company", "Bank", "Vineyard", "Ranch", "Estate", "Chateau", "Ski Chalet"
    
        "Charcoal", "Ink", "Tire", "Asphalt", "Coal", "Coffee", "Dark Chocolate", "Panther", "Crow", "Bat", "Piano", "Black Marker", "Chalkboard", "Suit", "Black Tie", "Black Shoes", "Leather Bag", "Black Umbrella", "Smartphone", "TV Remote", "Computer Mouse", "Keyboard", "Power Cable", "Pipe", "Scrap Iron", "Carbon", "Graphite", "Obsidian", "Black Stone", "Volcanic Soil", "Black Cat", "Black Dog", "Black Horse", "Black Bear", "Gorilla", "Coffee Beans", "Black Pepper", "Black Sesame", "Blackberry", "Black Grape", "Black Olives", "Black Beans", "Speaker", "Headphones", "Earphones", "Watch", "Black Wallet", "Belt", "Sunglasses", "Black Hat", "Black Hoodie", "Leather Jacket", "Boots", "Boxing Gloves", "Dumbbell", "Yoga Mat", "Crude Oil", "Tar", "Night", "Shadow", "Black Hole", "Black Hair", "8-Ball", "Pot", "Frying Pan", "Wok", "Black Pen", "Pencil", "Squid Ink", "River Stone"
    },
    ["Benda Tajam"] = {
        "Knife", "Scissors", "Razor Blade", "Needle", "Nail", "Sword", "Machete", "Axe", "Spear", "Saw",
        "Dagger", "Sickle", "Box Cutter", "Scythe", "Fishhook", "Syringe", "Barbed Wire", "Pocket Knife", "Kitchen Knife", "Bread Knife",
        "Hacksaw", "Chisel", "Flathead Screwdriver", "Drill Bit", "Broken Glass", "Fishbone", "Thorn", "Thumbtack", "Staple", "Arrowhead",
        "Pencil Tip", "Toothpick", "Skewer", "Fork", "Broken Ceramic", "Scalpel", "Surgical Knife", "Katana", "Hatchet", "Safety Pin",
        "Sewing Needle", "Screw", "Harpoon", "Arrow", "Bayonet", "Butter Knife", "Steak Knife", "Pizza Cutter", "Peeler", "Grater",
        "Chainsaw", "Handsaw", "Hedge Shears", "Porcupine Quill", "Cactus Spine", "Rose Thorn", "Bee Stinger", "Scorpion Stinger", "Snake Fang", "Shark Tooth",
        "Cat Claw", "Eagle Talon", "Crab Claw", "Icicle", "Wood Splinter", "Paper Edge", "Cleaver", "Chef's Knife", "Paring Knife", "Carving Knife",
        "Fillet Knife", "Utility Knife", "Swiss Army Knife", "Hunting Knife", "Bowie Knife", "Switchblade", "Stiletto", "Rapier", "Saber", "Scimitar",
        "Broadsword", "Claymore", "Greatsword", "Halberd", "Pike", "Lance", "Javelin", "Trident", "Battle Axe", "Tomahawk",
        "Pickaxe", "Ice Pick", "Awl", "Gouge", "Plane", "Scraper", "Razor", "Straight Razor", "Hair Shears", "Nail Clippers",
        "Cuticle Nipper", "Tweezers", "Lancet", "Pin", "Pushpin", "Tack", "Spike", "Spur", "Barb", "Splinter",
        "Shard", "Obsidian", "Flint", "Serrated Blade", "Circular Saw", "Jigsaw", "Band Saw", "Miter Saw", "Lawnmower Blade", "Blender Blade"
    
        "Guitar", "Piano", "Violin", "Drums", "Flute", "Trumpet", "Harmonica", "Saxophone", "Kolintang", "Sasando", "Accordion", "Double Bass", "Mandolin", "Xylophone", "Clarinet", "Ukulele", "Tambourine", "Harp", "Keyboard", "Bass Guitar", "Cello", "Gong", "Maracas", "Banjo", "Sitar", "Angklung", "Gamelan", "Trombone", "Oboe", "Bassoon", "Piccolo", "Timpani", "Cymbals", "Triangle", "Castanets", "Kalimba", "Didgeridoo", "Bagpipes", "Tabla", "Erhu", "Koto", "Djembe", "Conga", "Bongo", "Cajon", "Handpan", "Synthesizer", "Electric Guitar", "Acoustic Guitar", "Organ", "Viola", "Recorder", "Tuba", "Bell", "Ocarina", "French Horn", "Cornet", "Bugle", "Flugelhorn", "Euphonium", "Sousaphone", "Baritone Horn", "English Horn", "Contrabassoon", "Bass Clarinet", "Soprano Saxophone", "Alto Saxophone", "Tenor Saxophone", "Baritone Saxophone", "Pan Flute", "Tin Whistle", "Fife", "Shakuhachi", "Dizi", "Bansuri", "Ney", "Duduk", "Zurna", "Shawm", "Melodica"
    },
    ["Benda yang Berputar"] = {
        "Wheel", "Fan", "Propeller", "Spinning Top", "Electric Drill", "Blender", "Ferris Wheel", "Steering Wheel", "Washing Machine", "CD",
        "DVD", "Bicycle Wheel", "Car Wheel", "Mixer", "Windmill", "Merry-Go-Round", "Turbine", "Gear", "Pulley", "Vinyl Record",
        "Helicopter Rotor", "Cable Reel", "Compass Needle", "Cassette Tape", "Boat Propeller", "Hamster Wheel", "Yo-Yo", "Water Wheel", "Generator", "Electric Motor",
        "Sewing Machine", "Fishing Reel", "Spool of Thread", "Spinning Wheel", "Clock", "Clock Hand", "Tire", "Gyroscope", "Cogwheel", "Ceiling Fan",
        "Beyblade", "Fidget Spinner", "Hula Hoop", "Discus", "Frisbee", "Boomerang", "Coin", "Hard Drive", "Bolt", "Nut",
        "Grinding Wheel", "Saw Blade", "Revolving Door", "Swivel Chair", "Planet", "Earth", "Moon", "Sun", "Tornado", "Whirlwind",
        "Whirlpool", "Roulette Wheel", "Ball", "Car Tire", "Motorcycle Tire", "Train Wheel", "Axle", "Roller", "Dynamo", "Airplane Propeller",
        "Wind Turbine", "Jet Engine", "Crankshaft", "Camshaft", "Flywheel", "Bearing", "Ball Bearing", "Caster Wheel", "Skateboard Wheel", "Roller Skate Wheel",
        "Shopping Cart Wheel", "Wheelbarrow Wheel", "Stroller Wheel", "Wheelchair Wheel", "Potter's Wheel", "Lathe", "Drill Press", "Circular Saw", "Angle Grinder", "Sander",
        "Polisher", "Buffer", "Food Processor", "Juicer", "Coffee Grinder", "Pepper Mill", "Can Opener", "Salad Spinner", "Microwave Turntable", "Lazy Susan",
        "Record Player", "Turntable", "Tape Reel", "Film Reel", "Projector", "Kaleidoscope", "Pinwheel", "Weather Vane", "Anemometer", "Turnstile",
        "Carousel", "Tilt-A-Whirl", "Gravitron", "Spinning Chair", "Office Chair", "Bar Stool", "Globe", "Disco Ball", "Radar Dish", "Washing Drum"
    
        "Guitar", "Piano", "Violin", "Drums", "Flute", "Trumpet", "Harmonica", "Saxophone", "Kolintang", "Sasando", "Accordion", "Double Bass", "Mandolin", "Xylophone", "Clarinet", "Ukulele", "Tambourine", "Harp", "Keyboard", "Bass Guitar", "Cello", "Gong", "Maracas", "Banjo", "Sitar", "Angklung", "Gamelan", "Trombone", "Oboe", "Bassoon", "Piccolo", "Timpani", "Cymbals", "Triangle", "Castanets", "Kalimba", "Didgeridoo", "Bagpipes", "Tabla", "Erhu", "Koto", "Djembe", "Conga", "Bongo", "Cajon", "Handpan", "Synthesizer", "Electric Guitar", "Acoustic Guitar", "Organ", "Viola", "Recorder", "Tuba", "Bell", "Ocarina", "French Horn", "Cornet", "Bugle", "Flugelhorn", "Euphonium", "Sousaphone", "Baritone Horn", "English Horn", "Contrabassoon", "Bass Clarinet", "Soprano Saxophone", "Alto Saxophone", "Tenor Saxophone", "Baritone Saxophone", "Pan Flute", "Tin Whistle", "Fife", "Shakuhachi", "Dizi", "Bansuri", "Ney", "Duduk", "Zurna", "Shawm", "Melodica"
    },
    ["Benda yang Bulat"] = {
        "Ball", "Marble", "Coin", "Plate", "Globe", "Watermelon", "Orange", "Apple", "Tomato", "Meatball",
        "Donut", "Egg", "Basketball", "Soccer Ball", "Tennis Ball", "Ping Pong Ball", "Golf Ball", "Car Tire", "Wheel", "Ring",
        "Bracelet", "Wall Clock", "Light Bulb", "Bottle Cap", "Button", "Longan", "Grape", "Cake", "Rambutan", "Lychee",
        "Blueberry", "Cherry", "Passion Fruit", "Dragon Fruit", "Melon", "Billiard Ball", "Bowling Ball", "Planet", "Futsal Ball", "Volleyball",
        "Baseball", "Medal", "Bowl", "Tray", "Pot Lid", "Compass", "Eyeball", "Pizza", "Balloon", "Bubble",
        "Pearl", "Bead", "Can Lid", "Manhole Cover", "Frisbee", "CD", "DVD", "Pie", "Biscuit", "Bagel",
        "Pancake", "Waffle", "Peach", "Plum", "Onion", "Potato", "Pea", "Lemon", "Lime", "Coconut",
        "Egg Yolk", "Sun", "Moon", "Earth", "Lens", "Magnifying Glass", "Round Mirror", "Hula Hoop", "Steering Wheel", "Ferris Wheel",
        "Stopwatch", "Dome", "Hot Air Balloon", "Snowball", "Rubber Ball", "Push Button", "Beach Ball", "Dodgeball", "Kickball", "Softball",
        "Cricket Ball", "Rugby Ball", "Squash Ball", "Racquetball", "Lacrosse Ball", "Polo Ball", "Croquet Ball", "Bocce Ball", "Petanque Ball", "Medicine Ball",
        "Exercise Ball", "Stress Ball", "Bouncy Ball", "Crystal Ball", "Disco Ball", "Ornament", "Bauble", "Snow Globe", "Gumball", "Jawbreaker",
        "Lollipop", "Truffle", "Macaron", "Cookie", "Cracker", "Tortilla", "Pita", "Naan", "Crepe", "Burger Bun",
        "English Muffin", "Cinnamon Roll", "Cupcake", "Tart", "Quiche", "Frittata", "Omelet", "Grapefruit", "Tangerine", "Mandarin",
        "Clementine", "Apricot", "Nectarine", "Fig", "Pomegranate", "Guava", "Mangosteen", "Cantaloupe", "Honeydew", "Pumpkin",
        "Cabbage", "Lettuce", "Radish", "Turnip", "Beet", "Garlic", "Mushroom Cap", "Berry", "Cranberry", "Raspberry"
    
        "Guitar", "Piano", "Violin", "Drums", "Flute", "Trumpet", "Harmonica", "Saxophone", "Kolintang", "Sasando", "Accordion", "Double Bass", "Mandolin", "Xylophone", "Clarinet", "Ukulele", "Tambourine", "Harp", "Keyboard", "Bass Guitar", "Cello", "Gong", "Maracas", "Banjo", "Sitar", "Angklung", "Gamelan", "Trombone", "Oboe", "Bassoon", "Piccolo", "Timpani", "Cymbals", "Triangle", "Castanets", "Kalimba", "Didgeridoo", "Bagpipes", "Tabla", "Erhu", "Koto", "Djembe", "Conga", "Bongo", "Cajon", "Handpan", "Synthesizer", "Electric Guitar", "Acoustic Guitar", "Organ"
    },
    ["Buah dan Sayuran"] = {
        "Apple", "Banana", "Orange", "Mango", "Watermelon", "Grape", "Strawberry", "Carrot", "Spinach", "Tomato",
        "Broccoli", "Eggplant", "Cucumber", "Avocado", "Melon", "Rambutan", "Green Beans", "Shallot", "Garlic", "Longan",
        "Celery", "Cabbage", "Pumpkin", "Pineapple", "Papaya", "Snake Fruit", "Durian", "Coconut", "Water Spinach", "Mustard Greens",
        "Corn", "Potato", "Chili Pepper", "Pear", "Jackfruit", "Lychee", "Soursop", "Starfruit", "Guava", "Water Apple",
        "Kiwi", "Lemon", "Lime", "Passion Fruit", "Dragon Fruit", "Mangosteen", "Persimmon", "Cherry", "Blueberry", "Raspberry",
        "Blackberry", "Peach", "Plum", "Apricot", "Olive", "Date", "Jicama", "Sweet Potato", "Taro", "Chayote",
        "Butternut Squash", "Bitter Melon", "Bell Pepper", "Asparagus", "Radish", "Bamboo Shoot", "Scallion", "Mushroom", "Oyster Mushroom", "Wood Ear Mushroom",
        "Cauliflower", "Lettuce", "Zucchini", "Ginger", "Turmeric", "Galangal", "Pea", "Okra", "Edamame", "Pomegranate",
        "Ambarella", "Sapodilla", "Breadfruit", "Cempedak", "Cassava", "Beet", "Grapefruit", "Tangerine", "Mandarin", "Clementine",
        "Nectarine", "Fig", "Cranberry", "Gooseberry", "Currant", "Boysenberry", "Mulberry", "Elderberry", "Acai Berry", "Goji Berry",
        "Cantaloupe", "Honeydew", "Honeycrisp Apple", "Granny Smith Apple", "Plantain", "Kumquat", "Yuzu", "Pomelo", "Blood Orange", "Key Lime",
        "Quince", "Loquat", "Medlar", "Feijoa", "Tamarind", "Amla", "Salak", "Duku", "Langsat", "Kale",
        "Arugula", "Bok Choy", "Napa Cabbage", "Brussels Sprouts", "Artichoke", "Leek", "Onion", "Red Onion", "White Onion", "Sweet Onion",
        "Chives", "Fennel", "Turnip", "Parsnip", "Rutabaga", "Yam", "Acorn Squash", "Spaghetti Squash", "Yellow Squash", "Jalapeno",
        "Habanero", "Cayenne Pepper", "Serrano Pepper", "Poblano Pepper", "Ghost Pepper", "Carolina Reaper", "Snap Pea", "Snow Pea", "Lima Bean", "Rhubarb"
    
        "Potato Chips", "Cassava Chips", "Popcorn", "Chocolate", "Candy", "Biscuit", "Wafer", "Roasted Peanuts", "Fritters", "Fried Banana", "Stuffed Tofu", "Vegetable Fritters", "Sweet Pancake", "Cookies", "Cheese Sticks", "Churros", "Crackers", "Sponge Cake", "Layer Cake", "Spring Roll", "Pastel", "Donut", "Ice Cream", "Pudding", "Jelly", "Agar-Agar", "Oreo", "Pringles", "Snickers", "KitKat", "Marshmallow", "Pretzel", "Nachos", "Almonds", "Cashews", "Granola Bar", "Mochi", "Takoyaki", "Breadfruit Chips", "Taro Chips", "Spinach Chips", "Banana Chips", "Tempeh Chips", "Tofu Chips", "Pocky", "Chocolate Bar", "Brownies", "Cupcake", "Muffin", "Croissant"
    },
    ["Bunga dan Tanaman"] = {
        "Rose", "Jasmine", "Orchid", "Sunflower", "Tulip", "Cactus", "Rafflesia", "Edelweiss", "Lavender", "Cherry Blossom",
        "Frangipani", "Ylang-Ylang", "Lotus", "Dahlia", "Chrysanthemum", "Aster", "Fern", "Aloe Vera", "Bonsai", "Bougainvillea",
        "Desert Rose", "Banyan Tree", "Bamboo", "Grass", "Coconut Tree", "Mango Tree", "Banana Tree", "Pine Tree", "Oak Tree", "Lily",
        "Iris", "Peony", "Poppy", "Carnation", "Betel", "Pandan", "Ginger", "Turmeric", "Lemongrass", "Guava Tree",
        "Rambutan Tree", "Durian Tree", "Jackfruit Tree", "Papaya Tree", "Four O'Clock Flower", "Flamboyant Tree", "Monstera", "Swiss Cheese Plant", "Snake Plant", "Elephant Ear",
        "Caladium", "Aglaonema", "Hibiscus", "Amaryllis", "Dandelion", "Marigold", "Water Hyacinth", "Violet", "Begonia", "Azalea",
        "Magnolia", "Hydrangea", "Wisteria", "Gladiolus", "Moss", "Clover", "Wheat", "Corn", "Sugarcane", "Reeds",
        "Teak Tree", "Mahogany Tree", "Rubber Tree", "Palm Tree", "Apple Tree", "Daisy", "Daffodil", "Buttercup", "Bluebell", "Foxglove",
        "Snapdragon", "Pansy", "Petunia", "Geranium", "Zinnia", "Cosmos", "Forget-Me-Not", "Lilac", "Camellia", "Gardenia",
        "Honeysuckle", "Morning Glory", "Sweet Pea", "Nasturtium", "Primrose", "Crocus", "Snowdrop", "Hyacinth", "Anemone", "Ranunculus",
        "Freesia", "Calla Lily", "Water Lily", "Bird of Paradise", "Protea", "Anthurium", "Peace Lily", "Spider Plant", "Pothos", "Philodendron",
        "Fiddle Leaf Fig", "Jade Plant", "Succulent", "Echeveria", "Agave", "Yucca", "Venus Flytrap", "Pitcher Plant", "Sundew", "Ivy",
        "Poison Ivy", "Vines", "Grapevine", "Hops", "Mint", "Basil", "Rosemary", "Thyme", "Oregano", "Sage",
        "Parsley", "Cilantro", "Dill", "Chives", "Tarragon", "Bay Laurel", "Eucalyptus", "Willow Tree", "Maple Tree", "Birch Tree",
        "Redwood Tree", "Sequoia", "Cedar Tree", "Cypress Tree", "Spruce Tree", "Fir Tree", "Baobab Tree", "Acacia Tree", "Olive Tree", "Fig Tree"
    
        "Mario", "Luigi", "Princess Peach", "Bowser", "Toad", "Yoshi", "Wario", "Waluigi", "Rosalina", "Birdo", "Kamek", "Bowser Jr", "Koopa Troopa", "Goomba", "Boo", "Chain Chomp", "Lakitu", "Bullet Bill", "Thwomp", "Link", "Zelda", "Ganondorf", "Impa", "Midna", "Navi", "Epona", "Revali", "Daruk", "Mipha", "Urbosa", "Sidon", "Riju", "Yunobo", "Tulin", "Samus Aran", "Ridley", "Metroid", "Kraid", "Mother Brain", "Pikachu", "Charizard", "Mewtwo", "Eevee", "Gengar", "Snorlax", "Bulbasaur", "Squirtle", "Charmander", "Lucario", "Greninja"
    },
    ["Burung"] = {
        "Eagle", "Pigeon", "Peacock", "Flamingo", "Penguin", "Cockatoo", "Bird of Paradise", "Cassowary", "Stork", "Crow",
        "Owl", "Canary", "Lovebird", "Parrot", "Myna", "Dove", "Bulbul", "Sparrow", "Quail", "Chicken",
        "Duck", "Goose", "Turkey", "Seagull", "Albatross", "Kingfisher", "Pelican", "Hummingbird", "Woodpecker", "Magpie",
        "Garuda", "Hawk", "Condor", "Sea Eagle", "Javan Hawk-Eagle", "Toucan", "Macaw", "Kookaburra", "Bali Myna", "Skylark",
        "Swallow", "Ostrich", "Emu", "Kiwi", "Hornbill", "Egret", "Ibis", "Teal", "Mallard", "Rooster",
        "Hen", "Parakeet", "Sulphur-Crested Cockatoo", "Sunbird", "Weaver Bird", "Oriole", "Java Sparrow", "Swiftlet", "Falcon", "Vulture",
        "Bald Eagle", "Golden Eagle", "Peregrine Falcon", "Kestrel", "Osprey", "Kite", "Harrier", "Buzzard", "Raven", "Jay",
        "Blue Jay", "Cardinal", "Robin", "Bluebird", "Finch", "Goldfinch", "Chickadee", "Titmouse", "Nuthatch", "Wren",
        "Mockingbird", "Thrush", "Nightingale", "Starling", "Blackbird", "Grackle", "Cowbird", "Tanager", "Grosbeak", "Bunting",
        "Warbler", "Vireo", "Flycatcher", "Phoebe", "Kingbird", "Martin", "Swift", "Nightjar", "Whip-poor-will", "Cuckoo",
        "Roadrunner", "Puffin", "Auk", "Guillemot", "Murre", "Gannet", "Booby", "Cormorant", "Frigatebird", "Tropicbird",
        "Petrel", "Shearwater", "Fulmar", "Tern", "Skimmer", "Sandpiper", "Plover", "Killdeer", "Curlew", "Godwit",
        "Snipe", "Woodcock", "Avocet", "Stilt", "Oystercatcher", "Turnstone", "Phalarope", "Crane", "Whooping Crane", "Sandhill Crane",
        "Heron", "Great Blue Heron", "Bittern", "Spoonbill", "Bustard", "Rail", "Coot", "Moorhen", "Grebe", "Loon",
        "Pheasant", "Peafowl", "Grouse", "Partridge", "Ptarmigan", "Guinea Fowl", "Budgerigar", "Cockatiel", "Conure", "African Grey Parrot"
    
        "Table", "Chair", "Wardrobe", "Bed", "Bench", "Sofa", "Tripod", "Ladder", "Dog", "Cat", "Cow", "Horse", "Ant", "Spider", "Cockroach", "Centipede", "Millipede", "Crab", "Shrimp", "Lobster", "Starfish", "Octopus", "Squid", "Ladybug", "Cricket", "Grasshopper", "Beetle", "Scorpion", "Human", "Elephant", "Giraffe", "Lion", "Tiger", "Bear", "Monkey", "Gorilla", "Kangaroo", "Rabbit", "Mouse", "Goat", "Sheep", "Pig", "Deer", "Zebra", "Rhinoceros", "Hippopotamus", "Crocodile", "Tortoise", "Sea Turtle", "Lizard"
    },
    ["Camilan"] = {
        "Potato Chips", "Cassava Chips", "Popcorn", "Chocolate", "Candy", "Biscuit", "Wafer", "Roasted Peanuts", "Fritters", "Fried Banana",
        "Stuffed Tofu", "Vegetable Fritters", "Sweet Pancake", "Cookies", "Cheese Sticks", "Churros", "Crackers", "Sponge Cake", "Layer Cake", "Spring Roll",
        "Pastel", "Donut", "Ice Cream", "Pudding", "Jelly", "Agar-Agar", "Oreo", "Pringles", "Snickers", "KitKat",
        "Marshmallow", "Pretzel", "Nachos", "Almonds", "Cashews", "Granola Bar", "Mochi", "Takoyaki", "Breadfruit Chips", "Taro Chips",
        "Spinach Chips", "Banana Chips", "Tempeh Chips", "Tofu Chips", "Pocky", "Chocolate Bar", "Brownies", "Cupcake", "Muffin", "Croissant",
        "Waffle", "Pancake", "Toast", "Yogurt", "Raisins", "Peanuts", "Sunflower Seeds", "Edamame", "Pickles", "Beef Jerky",
        "Grilled Sausage", "Grilled Meatballs", "Egg Roll", "Otak-Otak", "Cream Puff", "Snow White Cookies", "Rice Crackers", "Tortilla Chips", "Corn Chips", "Cheese Puffs",
        "Cheese Balls", "Pork Rinds", "Trail Mix", "Mixed Nuts", "Pistachios", "Walnuts", "Pecans", "Hazelnuts", "Macadamia Nuts", "Brazil Nuts",
        "Pumpkin Seeds", "Chia Seeds", "Dried Mango", "Dried Pineapple", "Dried Apricots", "Dried Cranberries", "Banana Bread", "Zucchini Bread", "Cinnamon Roll", "Danish Pastry",
        "Eclair", "Macaron", "Meringue", "Shortbread", "Gingersnap", "Snickerdoodle", "Chocolate Chip Cookie", "Oatmeal Raisin Cookie", "Peanut Butter Cookie", "Sugar Cookie",
        "Fudge", "Caramel", "Toffee", "Nougat", "Truffle", "Gummy Bears", "Gummy Worms", "Sour Patch Kids", "Jelly Beans", "Licorice",
        "Lollipop", "Cotton Candy", "Popsicle", "Frozen Yogurt", "Sorbet", "Gelato", "Rice Krispies Treats", "Fruit Snacks", "Applesauce", "Hummus and Pita",
        "Guacamole and Chips", "Salsa and Chips", "Cheese and Crackers", "Peanut Butter Crackers", "Deviled Eggs", "Mozzarella Sticks", "Jalapeno Poppers", "Onion Rings", "French Fries", "Tater Tots",
        "Chicken Nuggets", "Chicken Wings", "Mini Hot Dogs", "Pigs in a Blanket", "Bruschetta", "Garlic Knots", "Soft Pretzel", "Bagel Bites", "Pizza Rolls", "Empanada"
    
        "Apple", "Banana", "Orange", "Mango", "Watermelon", "Grape", "Strawberry", "Carrot", "Spinach", "Tomato", "Broccoli", "Eggplant", "Cucumber", "Avocado", "Melon", "Rambutan", "Green Beans", "Shallot", "Garlic", "Longan", "Celery", "Cabbage", "Pumpkin", "Pineapple", "Papaya", "Snake Fruit", "Durian", "Coconut", "Water Spinach", "Mustard Greens", "Corn", "Potato", "Chili Pepper", "Pear", "Jackfruit", "Lychee", "Soursop", "Starfruit", "Guava", "Water Apple", "Kiwi", "Lemon", "Lime", "Passion Fruit", "Dragon Fruit", "Mangosteen", "Persimmon", "Cherry", "Blueberry", "Raspberry", "Blackberry", "Peach", "Plum", "Apricot", "Olive", "Date", "Jicama", "Sweet Potato", "Taro", "Chayote"
    },
    ["Cuaca dan Bencana"] = {
        "Rain", "Storm", "Thunder", "Lightning", "Overcast", "Sunny", "Fog", "Strong Wind", "Drizzle", "Scorching Heat",
        "Cloudy", "Whirlwind", "Tornado", "Blizzard", "Hail", "Typhoon", "Hurricane", "Cyclone", "Sandstorm", "Heatwave",
        "Wildfire", "Flood", "Flash Flood", "Landslide", "Tsunami", "Earthquake", "Volcanic Eruption", "Drought", "Gale", "El Nino",
        "La Nina", "Rainbow", "Dew", "Snow", "Ice", "Meteor Shower", "Solar Eclipse", "Lunar Eclipse", "Aurora", "Thick Fog",
        "Air Pollution", "Smoke", "Heavy Rain", "Acid Rain", "Smog", "Volcanic Ash", "Cold Lava", "Pyroclastic Flow", "Erosion", "Abrasion",
        "Tidal Flood", "High Waves", "Sea Breeze", "Land Breeze", "Rainy Season", "Dry Season", "Winter", "Summer", "Spring", "Autumn",
        "Mudslide", "Aftershock", "Clear Sky", "Humidity", "Frost", "Epidemic", "Pandemic", "Monsoon", "Breeze", "Gust",
        "Squall", "Tempest", "Downpour", "Cloudburst", "Sleet", "Freezing Rain", "Black Ice", "Avalanche", "Sinkhole", "Famine",
        "Dust Storm", "Haboob", "Waterspout", "Microburst", "Derecho", "Cold Wave", "Freeze", "Ice Storm", "Mist", "Haze",
        "Partly Cloudy", "Mostly Cloudy", "Cumulus Cloud", "Cirrus Cloud", "Stratus Cloud", "Cumulonimbus", "Thunderstorm", "Tropical Storm", "Tropical Depression", "Super Typhoon",
        "Storm Surge", "Coastal Flooding", "River Flooding", "Dam Failure", "Rockslide", "Debris Flow", "Lahar", "Lava Flow", "Magma", "Tremor",
        "Seismic Wave", "Fault Line", "Epicenter", "Ring of Fire", "Geyser", "Hot Spring", "Forest Fire", "Bushfire", "Grass Fire", "Infestation",
        "Locust Swarm", "Red Tide", "Algal Bloom", "Oil Spill", "Nuclear Meltdown", "Radiation Leak", "Chemical Spill", "Power Outage", "Blackout", "Solar Flare"
    
        "Shirt", "Pants", "Underwear", "Socks", "Shoes", "Sandals", "Towel", "Soap", "Shampoo", "Toothbrush", "Toothpaste", "Perfume", "Deodorant", "Cosmetics", "Glasses", "Book", "Laptop", "Charger", "USB Cable", "Power Adapter", "Umbrella", "Jacket", "Hat", "Scarf", "Wallet", "Passport", "Ticket", "Medicine", "Band-Aid", "Nail Clippers", "Comb", "Pocket Mirror", "Sanitary Pad", "Sunscreen", "Lotion", "Face Cream", "Face Mask", "Earphones", "Power Bank", "Camera", "Memory Card", "Pajamas", "Hotel Slippers", "Tissues", "Plastic Bag", "Padlock", "Luggage Tag", "Neck Pillow", "Eye Mask", "Dress Shirt", "T-Shirt", "Trousers", "Shorts", "Skirt", "Dress", "Raincoat", "Gloves", "Sneakers", "Flip-Flops", "Blanket", "Makeup Pouch", "ID Card", "Cash", "ATM Card", "Sunglasses", "Swimsuit", "Belt", "Tie", "Wet Wipes", "Sweater"
    },
    ["Emosi"] = {
        "Happy", "Sad", "Angry", "Scared", "Anxious", "Shy", "Love", "Hate", "Bored", "Annoyed",
        "Jealous", "Relaxed", "Joyful", "Blissful", "Nostalgic", "Panicked", "Relieved", "Satisfied", "Proud", "Surprised",
        "Excited", "Disappointed", "Irritated", "Worried", "Offended", "Enthusiastic", "Lonely", "Frustrated", "Nervous", "Confident",
        "Optimistic", "Pessimistic", "Grateful", "Astonished", "Amazed", "Disgusted", "Pity", "Empathy", "Sympathy", "Curious",
        "Confused", "Awkward", "Shocked", "Touched", "Moved", "Heartbroken", "Depressed", "Stressed", "Calm", "Peaceful",
        "Hopeful", "Grief", "Despair", "Terrified", "Furious", "Vengeful", "Envious", "Greedy", "Guilty", "Regretful",
        "Awed", "Doubtful", "Suspicious", "Trusting", "Brave", "Determined", "Motivated", "Inspired", "Impatient", "Indifferent",
        "Affectionate", "Gentle", "Friendly", "Amused", "Cheerful", "Timid", "Restless", "Tense", "Empty", "Elated",
        "Ecstatic", "Euphoric", "Content", "Serene", "Tranquil", "Pleased", "Delighted", "Thrilled", "Overjoyed", "Merry",
        "Jolly", "Playful", "Silly", "Goofy", "Mischievous", "Sarcastic", "Cynical", "Skeptical", "Uncertain", "Hesitant",
        "Insecure", "Vulnerable", "Helpless", "Powerless", "Overwhelmed", "Exhausted", "Fatigued", "Drained", "Burned Out", "Apathetic",
        "Numb", "Detached", "Alienated", "Isolated", "Abandoned", "Rejected", "Betrayed", "Hurt", "Wounded", "Sorrowful",
        "Mournful", "Melancholic", "Gloomy", "Miserable", "Dismal", "Bleak", "Hopeless", "Defeated", "Humiliated", "Embarrassed",
        "Ashamed", "Remorseful", "Contrite", "Apologetic", "Humble", "Modest", "Arrogant", "Smug", "Superior", "Contempt",
        "Scorn", "Disdain", "Loathing", "Resentment", "Bitterness", "Hostility", "Rage", "Wrath", "Outrage", "Exasperated"
    
        "Head", "Hair", "Forehead", "Eyebrow", "Eye", "Nose", "Ear", "Cheek", "Lip", "Mouth", "Tooth", "Tongue", "Chin", "Neck", "Shoulder", "Chest", "Stomach", "Waist", "Hip", "Back", "Arm", "Elbow", "Wrist", "Hand", "Palm", "Finger", "Nail", "Thigh", "Knee", "Calf", "Ankle", "Foot", "Sole", "Toe", "Heel", "Eyelash", "Nose Hair", "Adam's Apple", "Rib", "Spine", "Buttocks", "Armpit", "Pulse", "Blood Vessel", "Skin", "Muscle", "Bone", "Joint", "Skull", "Brain"
    },
        ["Game Roblox"] = {
        "Blox Fruits", "Brookhaven", "Adopt Me", "Tower of Hell", "Jailbreak", "Doors", "Arsenal", 
        "Piggy", "Royale High", "MeepCity", "Murder Mystery 2", "Bee Swarm Simulator", 
        "Natural Disaster Survival", "Build A Boat For Treasure", "Pet Simulator 99", 
        "Anime Defenders", "Dress to Impress", "Work at a Pizza Place", "Survive the Killer", 
        "BedWars", "Evade", "Fisch", "Rivals", "Blade Ball", "King Legacy", "Mic Up", 
        "Obby Creator", "Escape Room", "Tycoon", "Simulator", "Deepwoken", "Arcane Odyssey", 
        "Fruit Battlegrounds", "Sols RNG", "Funky Friday", "Islands", "Lumber Tycoon 2", 
        "Mining Simulator", "Ninja Legends", "Ghost Simulator", "Shindo Life", "Demonfall", 
        "Ro-Ghoul", "All Star Tower Defense", "Tower Defense Simulator", "The Mimic", 
        "Apeirophobia", "3008", "Breaking Point", "Da Hood", "Criminality", "Phantom Forces", 
        "Zombie Attack", "Tower Battles", "Entry Point", "The Strongest Battlegrounds", 
        "Flood Escape 2", "Catalog Avatar Creator", "Welcome to Bloxburg", "Pet Simulator X", 
        "Toilet Tower Defense", "Dandy's World", "Jujutsu Shenanigans", "Counter Blox", 
        "Theme Park Tycoon 2", "Restaurant Tycoon 2", "Vehicle Simulator", "Driving Empire", 
        "Greenville", "Car Dealership Tycoon", "Mad City", "Prison Life", "Flee the Facility", 
        "Rainbow Friends", "Anime Adventures", "Anime Vanguards", "Grand Piece Online", 
        "Your Bizarre Adventure", "Slap Battles", "Combat Warriors", "Livetopia", "Berry Avenue", 
        "Epic Minigames", "Speed Run 4", "Loomian Legacy", "Creatures of Sonaria", 
        "Dragon Adventures", "Hide and Seek Extreme", "KAT", "Dusty Trip", "A Dusty Trip", 
        "Regretevator", "Pressure", "Guts & Blackpowder", "Decaying Winter", "Pilgrammed", 
        "Vesteria", "World Zero", "Dungeon Quest", "Treasure Quest", "Bad Business", "Frontlines", 
        "Rolling Thunder", "Energy Assault", "Aimblox", "Big Paintball", "Strucid", 
        "Island Royale", "Apocalypse Rising 2", "State of Anarchy", "Blackhawk Rescue Mission 5", 
        "Deadline", "Zeppelin Wars", "Naval Warfare", "Airship Assault", "Centaura", "Entrenched", 
        "Blood & Iron", "Rise of Nations", "Emergency Response Liberty County", 
        "Southwest Florida", "Pacifico 2", "Ultimate Driving", "Midnight Racing Tokyo", 
        "Car Crushers 2", "Destruction Simulator", "Super Bomb Survival", 
        "Survive the Disasters 2", "Horrific Housing", "Plates of Fate", "Lab Experiment", 
        "Outlaster", "Total Roblox Drama", "Eviction Notice", "Flicker", "In Plain Sight 2", "Spy", 
        "Assassin", "Knife Ability Test", "Super Striker League"
    
        "WhatsApp", "Instagram", "TikTok", "Facebook", "YouTube", "Shopee", "Tokopedia", "Gojek", "Grab", "Google", "Chrome", "Gmail", "Google Maps", "Spotify", "Netflix", "Discord", "Telegram", "Zoom", "Pinterest", "LinkedIn", "Snapchat", "Duolingo", "Messenger", "CapCut", "Canva", "Roblox", "Twitch", "Reddit", "Twitter", "X", "Waze", "Lazada", "Traveloka", "OVO", "GoPay", "Dana", "Microsoft Teams", "Notion", "Trello", "Slack", "Figma", "Photoshop", "Lightroom", "Shazam", "SoundCloud", "Threads", "Signal", "Viber", "Line", "KakaoTalk", "WeChat", "Skype", "FaceTime", "Vimeo", "Bilibili", "Crunchyroll", "Disney+", "Apple TV", "Prime Video", "Tumblr"
    },
    ["Gaya Rambut"] = {
        "Short", "Long", "Bald", "Bob", "Curly", "Straight", "Wavy", "Braid", "Bun", "Ponytail",
        "Pigtails", "Dreadlocks", "Mohawk", "Undercut", "Fade", "Buzz Cut", "Crew Cut", "Pixie Cut", "Afro", "Layered",
        "Wolf Cut", "Comma Hair", "Middle Part", "Side Part", "Bangs", "Side Bangs", "Mullet", "Top Knot", "Space Buns", "French Braid",
        "Dutch Braid", "Fishtail Braid", "Cornrows", "Messy Bun", "Slicked Back", "Quiff", "Pompadour", "Caesar Cut", "French Crop", "Ivy League",
        "Faux Hawk", "Skin Fade", "High Fade", "Mid Fade", "Low Fade", "Taper Fade", "Drop Fade", "Edgar Cut", "Burst Fade", "Shag",
        "Curtain Bangs", "Ombre", "Balayage", "Box Braids", "Two-Strand Twist", "Chignon", "Long Bob", "Bowl Cut", "Man Bun", "Spiky",
        "Comb Over", "Flat Top", "High and Tight", "Military Cut", "Regulation Cut", "Temple Fade", "Shadow Fade", "Razor Fade", "Bald Fade", "Textured Crop",
        "Fringe", "Wispy Bangs", "Blunt Bangs", "Baby Bangs", "Choppy Bob", "Asymmetrical Bob", "Inverted Bob", "A-Line Bob", "Stacked Bob", "Lob",
        "Pageboy", "Feather Cut", "Hime Cut", "Jellyfish Cut", "Octopus Cut", "Butterfly Cut", "Rattail", "Liberty Spikes", "Frosted Tips", "Perm",
        "Jheri Curl", "Finger Waves", "Pin Curls", "Victory Rolls", "Beehive", "Bouffant", "Updo", "Half-Up Half-Down", "Waterfall Braid", "Crown Braid",
        "Halo Braid", "Milkmaid Braid", "Boxer Braids", "Goddess Braids", "Fulani Braids", "Micro Braids", "Senegalese Twists", "Passion Twists", "Marley Twists", "Bantu Knots",
        "Locs", "Sisterlocks", "Freeform Locs", "Wicks", "Finger Coils", "Wash and Go", "Twist Out", "Braid Out", "Silk Press", "Blowout"
    
        "Head", "Hair", "Forehead", "Eyebrow", "Eye", "Nose", "Ear", "Cheek", "Lip", "Mouth", "Tooth", "Tongue", "Chin", "Neck", "Shoulder", "Chest", "Stomach", "Waist", "Hip", "Back", "Arm", "Elbow", "Wrist", "Hand", "Palm", "Finger", "Nail", "Thigh", "Knee", "Calf", "Ankle", "Foot", "Sole", "Toe", "Heel", "Eyelash", "Nose Hair", "Adam's Apple", "Rib", "Spine", "Buttocks", "Armpit", "Pulse", "Blood Vessel", "Skin", "Muscle", "Bone", "Joint", "Skull", "Brain", "Bone Marrow", "Nerve", "Heart", "Lung", "Liver", "Gallbladder", "Pancreas", "Spleen", "Kidney", "Bladder", "Large Intestine", "Small Intestine", "Appendix", "Esophagus", "Thyroid", "Tonsil", "Throat", "Tendon", "Ligament", "Eyelid", "Eyeball", "Jaw", "Gums", "Palate", "Collarbone", "Shin", "Thumb", "Index Finger", "Middle Finger", "Ring Finger"
    },
        ["Benda yang Bercahaya"] = {
        "Lamp", "Candle", "Fire", "Flashlight", "Match", "Torch", "Lantern", "LED Light", 
        "Streetlight", "Nightlight", "Fireworks", "Neon Light", "Disco Light", "Lighthouse", 
        "Campfire", "Phone Screen", "Traffic Light", "Emergency Light", "Spotlight", 
        "Shooting Star", "Lighter", "Embers", "Camera Flash", "Christmas Lights", "Firefly", 
        "Lava", "Meteor", "Star", "Sun", "Lightning", "Phosphorus", "Incandescent Bulb", "Laser", 
        "Flare", "Desk Lamp", "Car Headlight", "Motorcycle Headlight", "TV Screen", 
        "Laptop Screen", "Monitor Screen", "Chandelier", "Garden Light", "Headlamp", "Mining Lamp", 
        "Oil Lamp", "Gas Stove", "Birthday Candle", "Scented Candle", "Sparkler", "Firecracker", 
        "Magma", "Glowing Charcoal", "Burning Wood", "Burning Paper", "Glowstick", "Anglerfish", 
        "Jellyfish", "Bioluminescent Plankton", "Glowworm", "Aurora", "Supernova", "Comet", 
        "Plasma", "Welding Torch", "Blowtorch", "Bunsen Burner", "Fireplace", "Bonfire", 
        "Wildfire", "Forge", "Neon Sign", "Exit Sign", "Billboard", "Smartwatch Screen", 
        "Tablet Screen", "E-Reader Screen", "Projector", "Hologram", "X-Ray Lightbox", "Lava Lamp", 
        "Salt Lamp", "Fairy Lights", "String Lights", "Floodlight", "Searchlight", "Beacon", 
        "Strobe Light", "Hazard Lights", "Brake Light", "Turn Signal", "Tail Light", 
        "Dashboard Light", "Domelight", "Reading Light", "Book Light", "Ring Light", "Softbox", 
        "Stage Light", "Blacklight", "UV Light", "Infrared Light", "Laser Pointer", "Lightsaber", 
        "Blaster", "Taser", "Electric Arc", "Spark", "Static Electricity", "Hot Iron", 
        "Toaster Coil", "Space Heater Coil", "Stove Burner", "Pilot Light", "Incense", 
        "Tiki Torch", "Jack-o'-Lantern", "Paper Lantern", "Sky Lantern", "Moon", 
        "Glowing Mushroom", "Bioluminescent Mushroom", "Crystal", "Diamond", "Prism", "Red Light", 
        "Light Bulb", "Monitor", "Smartwatch", "Nebula", "Sparks", "Mirror", "Glass", "Gold", 
        "Gemstone", "Lanternfish", "Vampire Squid", "Sea Sparkle", "Krill", "Fluorescent Light", 
        "Halogen Bulb", "Sconce", "Gas Flame", "Welding Arc", "Electric Spark", "Plasma Ball", 
        "Tesla Coil", "Lightning Bug", "Constellation", "Galaxy", "Milky Way", "Quasar", "Pulsar", 
        "White Dwarf", "Red Giant", "Blue Giant", "Corona", "Solar Flare", "Eclipse Ring", 
        "Rainbow", "Sunbeam", "Moonbeam", "Reflector", "Cat's Eye", "High-Visibility Vest", 
        "Glow-in-the-Dark Sticker", "Radium Watch", "Tritium", "Uranium", "Plutonium", "X-Ray", 
        "Incense Ember", "Molten Metal"
    
        "Guitar", "Piano", "Violin", "Drums", "Flute", "Trumpet", "Harmonica", "Saxophone", "Kolintang", "Sasando", "Accordion", "Double Bass", "Mandolin", "Xylophone", "Clarinet", "Ukulele", "Tambourine", "Harp", "Keyboard", "Bass Guitar", "Cello", "Gong", "Maracas", "Banjo", "Sitar", "Angklung", "Gamelan", "Trombone"
    },
    ["Hal yang Bisa Terbang"] = {
        "Airplane", "Helicopter", "Drone", "Kite", "Hot Air Balloon", "Rocket", "Bird", "Butterfly", "Bee", "Dragonfly",
        "Mosquito", "Fly", "Beetle", "Eagle", "Pigeon", "Seagull", "Stork", "Bat", "Flying Squirrel", "Paraglider",
        "Hang Glider", "Fighter Jet", "Helium Balloon", "Paper Airplane", "Jet", "Owl", "Grasshopper", "Wasp", "Moth", "Termite",
        "Flying Ant", "Dandelion Seed", "Parachute", "Jetpack", "Space Shuttle", "Satellite", "Flying Fish", "Flying Snake", "Flying Frog", "Flying Lizard",
        "Dragon", "Pegasus", "Griffin", "Phoenix", "Fairy", "Superhero", "Witch's Broom", "Magic Carpet", "Frisbee", "Boomerang",
        "Shuttlecock", "Arrow", "Bullet", "Missile", "UFO", "Sparrow", "Crow", "Pelican", "Albatross", "Flamingo",
        "Goose", "Duck", "Hummingbird", "Woodpecker", "Parrot", "Peacock", "Firefly", "Ladybug", "Cricket", "Feather",
        "Dry Leaf", "Snowflake", "Bubble", "Smoke", "Dust", "Cloud", "Balloon", "Airship", "Zeppelin", "Blimp",
        "Glider", "Biplane", "Seaplane", "Cargo Plane", "Private Jet", "Bomber", "Stealth Bomber", "Spy Plane", "Crop Duster", "Ultrasonic Jet",
        "Quadcopter", "RC Plane", "RC Helicopter", "Model Rocket", "Firework", "Sky Lantern", "Confetti", "Pollen", "Spore", "Maple Seed",
        "Hawk", "Falcon", "Vulture", "Condor", "Osprey", "Kite Bird", "Raven", "Magpie", "Jay", "Cardinal",
        "Robin", "Swallow", "Swift", "Toucan", "Macaw", "Cockatoo", "Canary", "Finch", "Kingfisher", "Heron",
        "Crane", "Swan", "Puffin", "Hornet", "Bumblebee", "Yellowjacket", "Cicada", "Locust", "Mayfly", "Damselfly",
        "Fruit Fly", "Horsefly", "Gnat", "Flea", "Flying Lemur", "Sugar Glider", "Flying Fox", "Fruit Bat", "Vampire Bat", "Pterodactyl"
    
        "Mario", "Luigi", "Princess Peach", "Bowser", "Toad", "Yoshi", "Wario", "Waluigi", "Daisy", "Rosalina", "Birdo", "Kamek", "Bowser Jr", "Koopa Troopa", "Goomba", "Boo", "Chain Chomp", "Lakitu", "Bullet Bill", "Thwomp", "Link", "Zelda", "Ganondorf", "Impa", "Midna", "Navi", "Epona", "Revali", "Daruk", "Mipha", "Urbosa", "Sidon", "Riju", "Yunobo", "Tulin", "Samus Aran", "Ridley", "Metroid", "Kraid", "Mother Brain", "Pikachu", "Charizard", "Mewtwo", "Eevee", "Gengar", "Snorlax", "Bulbasaur", "Squirtle", "Charmander", "Lucario", "Greninja", "Rayquaza", "Lugia", "Ho-Oh", "Arceus", "Dialga", "Palkia", "Giratina", "Mew", "Celebi"
    },
    ["Hal yang Dingin"] = {
        "Ice Cube", "Snow", "Ice Cream", "Refrigerator", "Freezer", "Cold Water", "Antarctica", "North Pole", "South Pole", "Ice Water",
        "Iced Tea", "Iced Orange Juice", "Shaved Ice", "Popsicle", "Iced Coconut", "Cold Mineral Water", "Night Breeze", "Mountain Wind", "Air-Conditioned Room", "Mint Leaf",
        "Mint Candy", "Menthol", "Iceberg", "Glacier", "Tundra", "Blizzard", "Frost", "Liquid Nitrogen", "Dry Ice", "Frozen Lake",
        "Frozen River", "Ice", "Hail", "Snowflake", "Snowball", "Snowman", "Siberia", "Alaska", "Winter", "Air Conditioner",
        "Ice Box", "Morgue", "Ice Cave", "Gelato", "Sorbet", "Frozen Yogurt", "Milkshake", "Iced Coffee", "Cold Soda", "Cold Juice",
        "Frozen Pizza", "Cold Compress", "Cold Shower", "Swimming Pool", "Mountain Stream", "Deep Ocean", "Winter Wind", "Tile Floor", "Marble Floor", "Igloo",
        "Snow Fort", "Mountain Peak", "Morning Dew", "Cold Fog", "Cold Rain", "Cold Storage", "Walk-In Freezer", "Cooler", "Ice Pack", "Slushie",
        "Smoothie", "Frappe", "Iced Latte", "Iced Matcha", "Cold Brew", "Lemonade", "Root Beer Float", "Banana Split", "Sundae", "Ice Cream Cake",
        "Frozen Fruit", "Frozen Vegetables", "Frozen Meat", "Frozen Fish", "Ice Sculpture", "Icicle", "Black Ice", "Permafrost", "Ice Sheet", "Ice Cap",
        "Arctic Circle", "Greenland", "Iceland", "Canada", "Russia", "Norway", "Finland", "Sweden", "Mount Everest", "Himalayas",
        "Alps", "Andes", "Rockies", "Subzero Temperature", "Wind Chill", "Hypothermia", "Frostbite", "Shivering", "Goosebumps", "Cold Sweat",
        "Metal", "Steel", "Glass", "Stone", "Concrete", "Basement", "Cellar", "Cave", "Shade", "Nighttime",
        "Dawn", "Autumn Breeze", "Sea Breeze", "Fan", "Ceiling Fan", "Mist Fan", "Chiller", "Radiator", "Freon", "Coolant"
    
        "Shirt", "Pants", "Underwear", "Socks", "Shoes", "Sandals", "Towel", "Soap", "Shampoo", "Toothbrush", "Toothpaste", "Perfume", "Deodorant", "Cosmetics", "Glasses", "Book", "Laptop", "Charger", "USB Cable", "Power Adapter", "Umbrella", "Jacket", "Hat", "Scarf", "Wallet", "Passport", "Ticket", "Medicine", "Band-Aid", "Nail Clippers", "Comb", "Pocket Mirror", "Sanitary Pad", "Sunscreen", "Lotion", "Face Cream", "Face Mask", "Earphones", "Power Bank", "Camera", "Memory Card", "Pajamas", "Hotel Slippers", "Tissues", "Plastic Bag", "Padlock", "Luggage Tag", "Neck Pillow", "Eye Mask", "Dress Shirt", "T-Shirt", "Trousers", "Shorts", "Skirt", "Dress", "Raincoat", "Gloves", "Sneakers", "Flip-Flops", "Blanket", "Makeup Pouch", "ID Card", "Cash", "ATM Card", "Sunglasses", "Swimsuit", "Belt", "Tie", "Wet Wipes", "Sweater"
    },
    ["Hal yang Panas"] = {
        "Fire", "Sun", "Lava", "Magma", "Stove", "Iron", "Oven", "Embers", "Hot Water", "Boiling Water",
        "Sunlight", "Desert", "Volcanic Crater", "Exhaust Pipe", "Car Engine", "Steam", "Hot Pan", "Hot Coffee", "Hot Tea", "Hot Soup",
        "Hot Milk", "Campfire", "Hot Iron", "Soldering Iron", "Welding", "Lit Candle", "Space Heater", "Sauna", "Hot Spring", "Geyser",
        "Hot Asphalt", "Hot Beach Sand", "Tin Roof", "Jet Engine", "Nuclear Reactor", "Star", "Lightning", "Plasma", "Furnace", "Fireplace",
        "Volcano", "Sparks", "Wildfire", "Torch", "Match", "Grill", "Barbecue", "Toaster", "Kettle", "Hot Chocolate",
        "Broth", "Chili Pepper", "Hot Sauce", "Wasabi", "Ginger", "Sahara Desert", "Summer", "Heatwave", "Hair Dryer", "Hair Straightener",
        "Radiator", "Chimney", "Muffler", "Disc Brake", "Meteor", "Fever", "Jacuzzi", "Heating Pad", "Charcoal", "Coal",
        "Incense", "Fireworks", "Firecracker", "Curry", "Spicy Food", "Microwave", "Toast", "Molten Steel", "Rocket", "Stuffy Room",
        "Bonfire", "Blowtorch", "Bunsen Burner", "Kiln", "Smelter", "Foundry", "Boiler", "Water Heater", "Electric Blanket", "Hand Warmer",
        "Hot Tub", "Steam Room", "Sunburn", "Heatstroke", "Sweat", "Sahara", "Death Valley", "Equator", "Tropics", "Greenhouse",
        "Attic", "Parked Car", "Asphalt", "Concrete", "Metal Slide", "Seatbelt Buckle", "Steering Wheel", "Light Bulb", "Halogen Lamp", "Laptop Charger",
        "Overheating Phone", "CPU", "Graphics Card", "Exhaust", "Tailpipe", "Brake Pad", "Friction", "Explosion", "Bomb", "Forest Fire",
        "Arson", "Candle Flame", "Gas Burner", "Induction Stove", "Waffle Iron", "Panini Press", "Curling Iron", "Deep Fryer", "Air Fryer", "Pressure Cooker",
        "Rice Cooker", "Steamer", "Hot Dog", "Jalapeno", "Habanero", "Ghost Pepper", "Cayenne", "Mustard", "Horseradish", "Boiling Oil"
    
        "Shirt", "Pants", "Underwear", "Socks", "Shoes", "Sandals", "Towel", "Soap", "Shampoo", "Toothbrush", "Toothpaste", "Perfume", "Deodorant", "Cosmetics", "Glasses", "Book", "Laptop", "Charger", "USB Cable", "Power Adapter", "Umbrella", "Jacket", "Hat", "Scarf", "Wallet", "Passport", "Ticket", "Medicine", "Band-Aid", "Nail Clippers", "Comb", "Pocket Mirror", "Sanitary Pad", "Sunscreen", "Lotion", "Face Cream", "Face Mask", "Earphones", "Power Bank", "Camera", "Memory Card", "Pajamas", "Hotel Slippers", "Tissues", "Plastic Bag", "Padlock", "Luggage Tag", "Neck Pillow", "Eye Mask", "Dress Shirt", "T-Shirt", "Trousers", "Shorts", "Skirt", "Dress", "Raincoat", "Gloves", "Sneakers", "Flip-Flops", "Blanket"
    },
    ["Hal-hal Berwarna Biru"] = {
        "Sky", "Ocean", "Sapphire", "Blue Jeans", "Blue Ball", "Blue Light", "Lavender", "Iris Flower", "Blueberry", "Plum",
        "Blue Grape", "Blue Butterfly", "Swimming Pool", "Seawater", "Blue Topaz", "Blue Ink", "Blue Paint", "Blue Pen", "Blue Book", "Blue Bag",
        "Blue Shoes", "Blue T-Shirt", "Blue Shirt", "Blue Umbrella", "Blue Hat", "Blue Ribbon", "Blue Bottle", "Blue Cup", "Blue Paper", "Blue Door",
        "Blue Wall", "Blue Flag", "Blue Car", "Blue Motorcycle", "Blue Bicycle", "Police Uniform", "Lapis Lazuli", "Turquoise", "Navy Blue", "Light Blue",
        "Dark Blue", "Sky Blue", "Peacock", "Blue Whale", "Blue Tang", "Marlin", "Shark", "Dolphin", "Blue Poison Dart Frog", "Hydrangea",
        "Ice", "Glacier", "Water", "River", "Lake", "Waterfall", "Tears", "Earth", "Neptune", "Uranus",
        "Gas Flame", "Denim", "Blue Crayon", "Blue Marker", "Smurf", "Sonic the Hedgehog", "Doraemon", "Stitch", "Genie", "Captain America's Shield",
        "Facebook Logo", "Twitter Logo", "Telegram Logo", "PayPal Logo", "Discord Logo", "Bluetooth Icon", "WiFi Icon", "Pepsi Can", "Blue Jay", "Bluebird",
        "Kingfisher", "Macaw", "Blue-Footed Booby", "Blue Lobster", "Blue Crab", "Portuguese Man o' War", "Blue Sea Star", "Blue Angel Sea Slug", "Cornflower", "Bluebell",
        "Forget-Me-Not", "Delphinium", "Morning Glory", "Periwinkle", "Lobelia", "Aquamarine", "Cobalt", "Indigo", "Cyan", "Teal",
        "Cerulean", "Azure", "Royal Blue", "Baby Blue", "Midnight Blue", "Electric Blue", "Steel Blue", "Slate Blue", "Powder Blue", "Robin's Egg Blue",
        "Blue Cheese", "Blue Raspberry", "Cotton Candy", "Slushie", "Gatorade", "Powerade", "Windex", "Mouthwash", "Toothpaste", "Blueprints",
        "Blue Screen of Death", "PlayStation Logo", "Intel Logo", "HP Logo", "Dell Logo", "Samsung Logo", "IBM Logo", "Ford Logo", "BMW Logo", "Volkswagen Logo",
        "NASA Logo", "UN Flag", "EU Flag", "Cookie Monster", "Sulley", "Dory", "Cinderella's Dress", "Elsa's Dress", "Avatar"
    
        "Diamond", "Gold Bar", "Luxury Watch", "Sports Car", "Yacht", "Private Jet", "Helicopter", "Private Island", "Penthouse", "Luxury Villa", "Rare Painting", "Pearl", "Ruby", "Emerald", "Rolex Watch", "Hermes Bag", "Louis Vuitton Bag", "Designer Shoes", "Gold Jewelry", "Diamond Necklace", "Diamond Ring", "Diamond Bracelet", "Lamborghini", "Ferrari", "Bugatti", "Rolls-Royce", "Cruise Ship", "Palace", "Mansion", "Art Collection", "Vintage Wine", "Caviar", "Truffle", "Persian Rug", "Grand Piano", "Crystal", "Fine China", "Meteorite", "Luxury Perfume", "Chanel Bag", "Dior Bag", "Prada Bag", "Gucci Bag", "Patek Philippe Watch", "Richard Mille Watch", "Supercar", "Hypercar", "Gold", "Platinum", "Crown", "Tiara", "Castle", "Limousine", "Porsche", "Bentley", "Aston Martin", "McLaren", "Antique Statue", "Antiques", "Rare Coin", "Rare Stamp"
    },
    ["Hal-hal Berwarna Hijau"] = {
        "Leaf", "Grass", "Tree", "Cactus", "Spinach", "Broccoli", "Cucumber", "Avocado", "Kiwi", "Green Apple",
        "Green Grape", "Bush", "Moss", "Forest", "Rice Plant", "Emerald", "Matcha", "Tea Leaf", "Mustard Greens", "Lime",
        "Emerald Stone", "Green Paint", "Green Ink", "Green T-Shirt", "Green Bag", "Green Shoes", "Green Hat", "Green Ball", "Green Paper", "Green Light",
        "Chalkboard", "Soccer Field", "Golf Course", "Pine Forest", "Tea Plantation", "Rice Paddy", "Banana Leaf", "Pandan Leaf", "Lettuce", "Jade",
        "Frog", "Clover", "Pistachio", "Rainforest", "Fern", "Bamboo", "Aloe Vera", "Seaweed", "Algae", "Cabbage",
        "Zucchini", "Celery", "Asparagus", "Peas", "Green Beans", "Green Bell Pepper", "Jalapeno", "Okra", "Edamame", "Pear",
        "Honeydew Melon", "Watermelon Rind", "Green Tea", "Mint Leaf", "Basil", "Parsley", "Cilantro", "Wasabi", "Guacamole", "Pickles",
        "Green Olives", "Tortoise", "Sea Turtle", "Crocodile", "Alligator", "Iguana", "Chameleon", "Gecko", "Green Snake", "Caterpillar",
        "Grasshopper", "Praying Mantis", "Cricket", "Hummingbird", "Parrot", "Parakeet", "US Dollar Bill", "Tennis Ball", "Hulk", "Shrek",
        "Yoda", "Kermit the Frog", "The Grinch", "Mike Wazowski", "Luigi", "Link", "Yoshi", "Creeper", "Teenage Mutant Ninja Turtles", "Green Lantern",
        "Green Arrow", "Beast Boy", "Gamora", "She-Hulk", "Poison Ivy", "Riddler", "Loki", "Peter Pan", "Tinker Bell", "Robin Hood",
        "Four-Leaf Clover", "Shamrock", "Christmas Tree", "Holly", "Mistletoe", "Wreath", "Ivy", "Vine", "Kelp", "Lily Pad",
        "Duckweed", "Artichoke", "Brussels Sprouts", "Kale", "Arugula", "Bok Choy", "Leek", "Scallion", "Chives", "Snow Pea",
        "Snap Pea", "Green Onion", "Tomatillo", "Honeydew", "Key Lime", "Green Mango", "Green Papaya", "Starfruit", "Gooseberry", "Feijoa",
        "Peridot", "Malachite", "Tourmaline", "Aventurine", "Serpentine", "Mint", "Sage", "Olive", "Lime Green", "Forest Green",
        "Neon Green", "Pastel Green", "Seafoam Green", "Hunter Green", "Kelly Green", "Chartreuse", "Pistachio Ice Cream", "Mint Chocolate Chip", "Relish", "Pesto",
        "Spotify Logo", "WhatsApp Logo", "Xbox Logo", "Android Logo", "Starbucks Logo", "Subway Logo", "Heineken Bottle", "Sprite Bottle", "Mountain Dew", "7UP"
    
        "Diamond", "Gold Bar", "Luxury Watch", "Sports Car", "Yacht", "Private Jet", "Helicopter", "Private Island", "Penthouse", "Luxury Villa", "Rare Painting", "Pearl", "Sapphire", "Ruby", "Rolex Watch", "Hermes Bag", "Louis Vuitton Bag", "Designer Shoes", "Gold Jewelry", "Diamond Necklace", "Diamond Ring", "Diamond Bracelet", "Lamborghini", "Ferrari", "Bugatti", "Rolls-Royce", "Cruise Ship", "Palace", "Mansion", "Art Collection"
    },
    ["Hal-hal Berwarna Merah"] = {
        "Red Apple", "Tomato", "Strawberry", "Chili Pepper", "Red Rose", "Blood", "Red Lipstick", "Red Brick", "Red Light", "Red Flag",
        "Cherry", "Pomegranate", "Ruby", "Ruby Stone", "Bird's Eye Chili", "Watermelon", "Red T-Shirt", "Red Shirt", "Red Hat", "Red Bag",
        "Red Shoes", "Red Paint", "Red Ball", "Brake Light", "Red Car", "Ferrari", "Poppy", "Red Tulip", "Cranberry", "Raspberry",
        "Cherry Tomato", "Lobster", "Crab", "Cooked Shrimp", "Chili Sauce", "Ketchup", "Fire Truck", "Stop Sign", "Apple", "Red Bell Pepper",
        "Radish", "Beet", "Ladybug", "Starfish", "Clownfish", "Red Panda", "Fox", "Flamingo", "Phoenix", "Lava",
        "Magma", "Fire", "Embers", "Planet Mars", "Brick", "Santa Suit", "Heart", "Red Carpet", "Boxing Gloves", "Fire Extinguisher",
        "Red Cross", "YouTube Logo", "Netflix Logo", "Coca-Cola Can", "Hot Sauce", "Red Grape", "Hibiscus", "Carnation", "Maple Leaf", "Red Crayon",
        "Red Marker", "Red Balloon", "Red Ribbon", "Red Card", "Poke Ball", "Mario's Hat", "Spider-Man Suit", "Iron Man Armor", "The Flash Suit", "Deadpool",
        "Laser", "Red Nail Polish", "Red Velvet Cake", "Red Onion", "Kidney Beans", "Water Apple", "Dragon Fruit", "Red Date", "Red Envelope", "Red Lantern",
        "Cardinal", "Scarlet Tanager", "Red-Eyed Tree Frog", "Red Ant", "Fire Ant", "Red Fox", "Red Squirrel", "Red Kangaroo", "Octopus", "Salmon",
        "Tuna", "Raw Meat", "Steak", "Bacon", "Pepperoni", "Salami", "Chorizo", "Red Cabbage", "Rhubarb", "Red Potato",
        "Sweet Cherry", "Sour Cherry", "Red Currant", "Lingonberry", "Goji Berry", "Red Pear", "Blood Orange", "Pink Grapefruit", "Cranberry Juice", "Tomato Juice",
        "Red Wine", "Fruit Punch", "Cherry Soda", "Twizzlers", "Red Vines", "Swedish Fish", "Hot Tamales", "Red M&M", "Candy Apple", "Jelly",
        "Strawberry Jam", "Raspberry Jam", "Salsa", "Marinara Sauce", "Tabasco", "Sriracha", "Paprika", "Cayenne", "Saffron", "Sumac",
        "Garnet", "Red Jasper", "Carnelian", "Coral", "Cinnabar", "Crimson", "Scarlet", "Maroon", "Burgundy", "Vermilion",
        "Magenta", "Rose", "Ruby Red", "Cherry Red", "Fire Engine Red", "Brick Red", "Blood Red", "Target Logo", "Nintendo Logo", "KFC Logo",
        "McDonald's Fries Box", "KitKat Wrapper", "Elmo", "Clifford the Big Red Dog", "Lightning McQueen", "Angry Bird Red", "Knuckles", "Hellboy", "Daredevil", "Scarlet Witch"
    
        "Diamond", "Gold Bar", "Luxury Watch", "Sports Car", "Yacht", "Private Jet", "Helicopter", "Private Island", "Penthouse", "Luxury Villa", "Rare Painting", "Pearl", "Sapphire", "Emerald", "Rolex Watch", "Hermes Bag", "Louis Vuitton Bag", "Designer Shoes", "Gold Jewelry", "Diamond Necklace", "Diamond Ring", "Diamond Bracelet", "Lamborghini", "Bugatti", "Rolls-Royce", "Cruise Ship", "Palace", "Mansion", "Art Collection", "Vintage Wine"
    },
    ["Hal-hal di Bandara"] = {
        "Airplane", "Terminal", "Suitcase", "Passport", "Ticket", "Boarding Pass", "Gate", "Luggage", "X-Ray Machine", "Immigration",
        "Customs", "Runway", "Control Tower", "Pilot", "Flight Attendant", "Waiting Lounge", "VIP Lounge", "Security Officer", "Luggage Cart", "Flight Schedule Board",
        "Jet Bridge", "Luggage Tag", "Airport Map", "Check-In Counter", "Duty-Free Shop", "Airport Restaurant", "Cafe", "ATM", "Currency Exchange", "Restroom",
        "Prayer Room", "Baggage Claim", "Conveyor Belt", "Airport Shuttle", "Taxi", "Parking Lot", "Hangar", "Radar", "Jet", "Co-Pilot",
        "Cabin Crew", "Passenger", "Backpack", "Luggage Scale", "Metal Detector", "ID Card", "Visa", "Passport Stamp", "Airstairs", "Fuel Truck",
        "Information Desk", "Charging Station", "WiFi", "Departures Screen", "Arrivals Screen", "Sniffer Dog", "Airport Police", "Wheelchair", "Stroller", "Bookstore",
        "Souvenir Shop", "Vending Machine", "Seatbelt", "Life Vest", "Oxygen Mask", "Airplane Cabin", "Cockpit", "Airplane Wing", "Jet Engine", "Overhead Bin",
        "Tray Table", "Window Seat", "Aisle Seat", "Middle Seat", "First Class", "Business Class", "Economy Class", "Carry-On Bag", "Checked Baggage", "Oversized Baggage",
        "Lost and Found", "Customs Declaration", "Security Checkpoint", "TSA", "Body Scanner", "Boarding Gate", "Tarmac", "Taxiway", "Apron", "Windsock",
        "Landing Gear", "Fuselage", "Tail Fin", "Rudder", "Flaps", "Black Box", "Flight Recorder", "Autopilot", "Air Traffic Controller", "Ground Crew",
        "Baggage Handler", "Marshalling Wands", "Pushback Tug", "De-Icing Truck", "Catering Truck", "Lavatory Truck", "Airport Bus", "Monorail", "People Mover", "Moving Walkway",
        "Escalator", "Elevator", "Revolving Door", "Automatic Door", "PA System", "Loudspeaker", "Boarding Announcement", "Flight Delay", "Cancellation", "Layover",
        "Connecting Flight", "Direct Flight", "International Flight", "Domestic Flight", "Round-Trip Ticket", "One-Way Ticket", "E-Ticket", "Itinerary", "Travel Insurance", "Neck Pillow",
        "Eye Mask", "Earplugs", "Headphones", "Duty-Free Perfume", "Duty-Free Chocolate", "Currency", "Foreign Exchange", "Car Rental", "Hotel Shuttle", "Subway Station"
    
        "House", "Apartment", "Building", "School", "Hospital", "Shopping Mall", "Market", "Train Station", "Airport", "Harbor", "Church", "Mosque", "Temple", "Museum", "Library", "Hotel", "Restaurant", "Office", "Factory", "Warehouse", "Prison", "Palace", "Fortress", "Tower", "Bridge", "Tunnel", "Stadium", "Movie Theater", "Park", "Zoo", "University", "Laboratory", "Pharmacy", "Bank", "Police Station", "Fire Station", "City Hall", "Embassy", "Military Base", "Bus Terminal", "Traditional Market", "Supermarket", "Convenience Store", "Diner", "Salon", "Spa", "Gym", "Swimming Pool", "Sports Field", "Playground", "Botanical Garden", "City Forest", "Cemetery", "Eiffel Tower", "Leaning Tower of Pisa", "Great Wall of China", "Taj Mahal", "Pyramid", "Borobudur", "Prambanan"
    },
    ["Hal-hal di Pantai"] = {
        "Sand", "Waves", "Ocean", "Sun", "Beach Umbrella", "Beach Chair", "Beach Towel", "Sunglasses", "Sunscreen", "Beach Ball",
        "Seashell", "Coral", "Coconut Tree", "Crab", "Starfish", "Jellyfish", "Fish", "Coral Reef", "Fishing Boat", "Boat",
        "Life Buoy", "Beach Mat", "Flip-Flops", "Sun Hat", "Swimsuit", "Snorkel", "Flippers", "Surfboard", "Jet Ski", "Banana Boat",
        "Lighthouse", "Pier", "Beach Shack", "Coconut Water", "Grilled Fish", "Cruise Ship", "Seagull", "Sea Turtle", "Dolphin", "Sandcastle",
        "Bucket", "Shovel", "Driftwood", "Seaweed", "Hermit Crab", "Pelican", "Pebbles", "Lifeguard Tower", "Lifeguard", "Whistle",
        "Binoculars", "Hammock", "Tent", "Blanket", "Frisbee", "Volleyball", "Volleyball Net", "Kite", "Swimming Goggles", "Bikini",
        "Swim Trunks", "Sunblock", "Aloe Vera", "Water Bottle", "Ice Cubes", "Picnic Basket", "Sandwich", "Watermelon", "Ice Cream", "Bluetooth Speaker",
        "Camera", "Sea Breeze", "Sunrise", "Sunset", "Bonfire", "Horizon", "Coastline", "Shoreline", "Tide", "Low Tide",
        "High Tide", "Foam", "Surf", "Swell", "Rip Current", "Sandbar", "Dune", "Sand Dune", "Beach Grass", "Palm Tree",
        "Boardwalk", "Promenade", "Cabana", "Lounge Chair", "Deck Chair", "Cooler", "Ice Chest", "Thermos", "Cold Drink", "Lemonade",
        "Popsicle", "Tropical Fruit", "Pineapple", "Mango", "Sarong", "Cover-Up", "Rash Guard", "Wetsuit", "Boogie Board", "Bodyboard",
        "Paddleboard", "Kayak", "Canoe", "Sailboat", "Catamaran", "Speedboat", "Parasail", "Windsurfer", "Kitesurfer", "Scuba Gear",
        "Diving Mask", "Sand Toys", "Plastic Spade", "Mold", "Conch Shell", "Clam Shell", "Oyster", "Mussel", "Barnacle", "Sand Dollar",
        "Sea Urchin", "Sea Anemone", "Tide Pool", "Rock Pool", "Cliff", "Cove", "Bay", "Lagoon", "Island", "Peninsula",
        "Beach Volleyball", "Beach Soccer", "Paddle Ball", "Spikeball", "Cornhole", "Sunburn", "Tan", "Tanning Oil", "Lip Balm", "After-Sun Lotion"
    
        "Shirt", "Pants", "Underwear", "Socks", "Shoes", "Sandals", "Towel", "Soap", "Shampoo", "Toothbrush", "Toothpaste", "Perfume", "Deodorant", "Cosmetics", "Glasses", "Book", "Laptop", "Charger", "USB Cable", "Power Adapter", "Umbrella", "Jacket", "Hat", "Scarf", "Wallet", "Passport", "Ticket", "Medicine", "Band-Aid", "Nail Clippers", "Comb", "Pocket Mirror", "Sanitary Pad", "Lotion", "Face Cream", "Face Mask", "Earphones", "Power Bank", "Memory Card", "Pajamas", "Hotel Slippers", "Tissues", "Plastic Bag", "Padlock", "Luggage Tag", "Neck Pillow", "Eye Mask", "Dress Shirt", "T-Shirt", "Trousers"
    },
    ["Hal-hal di Restoran"] = {
        "Menu", "Waiter", "Dining Table", "Chair", "Plate", "Spoon", "Fork", "Glass", "Napkin", "Cashier",
        "Kitchen", "Chef", "Food", "Drinks", "Tray", "Receipt", "Sauce Bottle", "Pepper", "Salt", "Toothpick",
        "Menu Book", "Dining Room", "Queue", "Order", "Cup", "Cutlery", "Checkout Counter", "Lamp", "Decorations", "Music",
        "Manager", "Reservation", "Bill", "Tip", "Takeout", "Appetizer", "Main Course", "Dessert", "Knife", "Chopsticks",
        "Bartender", "Bar", "Bar Stool", "High Chair", "Tablecloth", "Coaster", "Salt Shaker", "Pepper Shaker", "Sugar", "Ketchup",
        "Mustard", "Chili Sauce", "Soy Sauce", "Olive Oil", "Vinegar", "Bread Basket", "Butter", "Water Pitcher", "Wine Glass", "Mug",
        "Straw", "Drink Menu", "Cash", "Credit Card", "Mints", "Wet Wipes", "Takeout Box", "Paper Bag", "Candle", "Flower Vase",
        "Restroom", "Sink", "Mirror", "Cash Register", "Pen", "Apron", "Uniform", "Chandelier", "Signboard", "Air Conditioner",
        "Waitress", "Server", "Host", "Hostess", "Busboy", "Sommelier", "Sous Chef", "Line Cook", "Dishwasher", "Customer",
        "Diner", "Patron", "Booth", "Banquette", "Patio", "Outdoor Seating", "Buffet", "Salad Bar", "Dessert Cart", "Wine List",
        "Specials Board", "Placemat", "Table Number", "Reserved Sign", "Soup Spoon", "Dessert Fork", "Steak Knife", "Butter Knife", "Soup Bowl", "Salad Plate",
        "Side Plate", "Saucer", "Teacup", "Coffee Pot", "Teapot", "Carafe", "Decanter", "Champagne Flute", "Beer Mug", "Cocktail Glass",
        "Ice Bucket", "Tongs", "Ladle", "Serving Spoon", "Platter", "Chafing Dish", "Heat Lamp", "Order Ticket", "POS System", "Tip Jar",
        "Check", "Invoice", "Split Bill", "Discount", "Coupon", "Gift Voucher", "Doggy Bag", "Foil Wrap", "Plastic Cutlery", "Delivery Bag"
    
        "House", "Apartment", "Building", "School", "Hospital", "Shopping Mall", "Market", "Train Station", "Airport", "Harbor", "Church", "Mosque", "Temple", "Museum", "Library", "Hotel", "Restaurant", "Office", "Factory", "Warehouse", "Prison", "Palace", "Fortress", "Tower", "Bridge", "Tunnel", "Stadium", "Movie Theater", "Park", "Zoo", "University", "Laboratory", "Pharmacy", "Bank", "Police Station", "Fire Station", "City Hall", "Embassy", "Military Base", "Bus Terminal", "Traditional Market", "Supermarket", "Convenience Store", "Cafe", "Salon", "Spa", "Gym", "Swimming Pool", "Sports Field", "Playground", "Botanical Garden", "City Forest", "Cemetery", "Eiffel Tower", "Leaning Tower of Pisa", "Great Wall of China", "Taj Mahal", "Pyramid", "Borobudur", "Prambanan"
    },
    ["Hari Raya dan Perayaan"] = {
        "Eid al-Fitr", "Eid al-Adha", "Christmas", "New Year", "Chinese New Year", "Vesak", "Nyepi", "Ramadan", "Easter", "Halloween",
        "Valentine's Day", "Birthday", "Wedding", "Graduation", "Mother's Day", "Father's Day", "Teacher's Day", "Children's Day", "Independence Day", "Islamic New Year",
        "Lantern Festival", "Diwali", "Hanukkah", "Thanksgiving", "Labor Day", "Earth Day", "Mawlid", "Isra and Mi'raj", "Laylat al-Qadr", "Day of Arafah",
        "Muharram", "Ashura", "Carnival", "Food Festival", "Music Festival", "Film Festival", "Night Market", "Olympics", "Asian Games", "World Cup",
        "Good Friday", "Palm Sunday", "Party", "Anniversary", "Engagement Party", "Graduation Party", "Reunion", "Harvest Festival", "Boxing Day", "New Year's Eve",
        "New Year's Day", "St. Patrick's Day", "April Fools' Day", "Memorial Day", "Veterans Day", "Columbus Day", "Presidents' Day", "Martin Luther King Jr. Day", "Juneteenth", "Canada Day",
        "Bastille Day", "Guy Fawkes Night", "Oktoberfest", "Mardi Gras", "Cinco de Mayo", "Dia de los Muertos", "Day of the Dead", "Holi", "Navratri", "Raksha Bandhan",
        "Pongal", "Onam", "Baisakhi", "Rosh Hashanah", "Yom Kippur", "Passover", "Purim", "Sukkot", "Kwanzaa", "Winter Solstice",
        "Summer Solstice", "Spring Equinox", "Autumn Equinox", "Mid-Autumn Festival", "Dragon Boat Festival", "Qingming Festival", "Double Seventh Festival", "Chuseok", "Seollal", "Obon",
        "Golden Week", "Tanabata", "Setsubun", "Hanami", "Songkran", "Loy Krathong", "Tet", "Thaipusam", "Deepavali", "Hari Raya Puasa",
        "Hari Raya Haji", "Malaysia Day", "National Day", "Anzac Day", "Waitangi Day", "Australia Day", "Super Bowl Sunday", "Black Friday", "Cyber Monday", "International Women's Day",
        "International Men's Day", "World Environment Day", "World Health Day", "World Book Day", "World Music Day", "Pi Day", "Star Wars Day", "May the Fourth", "Baby Shower", "Bridal Shower",
        "Bachelor Party", "Bachelorette Party", "Housewarming", "Retirement Party", "Farewell Party", "Welcome Party", "Prom", "Homecoming", "Gala", "Masquerade Ball"
    
        "Macet", "Ban Kempes", "Ketiduran", "Alarm Tidak Berbunyi", "Ketinggalan Bus", "Hujan Deras", "Lupa Barang", "Sakit Perut", "Tidak Bisa Parkir", "Kunci Ketinggalan", "HP Mati", "GPS Salah Arah", "Kecelakaan di Jalan", "Antrian Panjang", "Lift Rusak", "Ketinggalan Kereta", "Bensin Habis", "Mogok di Jalan", "Salah Rute", "Kucing Kabur", "Harus Balik ke Rumah", "Terlambat Bangun", "Baju Belum Kering", "Lupa Ada Acara", "Sinyal Merah Terus", "Hewan Menyebrang Jalan", "Jalan Ditutup", "Demonstrasi", "Banjir", "Kabut Tebal", "Sepatu Putus", "Rambut Basah", "Makanan Tumpah ke Baju", "Bertemu Teman Lama", "Antrian ATM Panjang", "Warung Tutup", "Salah Ambil Jalan", "Terlalu Lama di Toilet", "Handphone Hilang", "Harus Jemput Seseorang", "Walking", "Running", "Jogging", "Sprinting", "Jumping", "Hopping", "Skipping", "Leaping", "Crawling", "Creeping", "Climbing", "Swimming", "Diving", "Floating", "Flying", "Gliding", "Soaring", "Hovering", "Slithering", "Sliding", "Skating", "Skiing", "Snowboarding", "Surfing", "Rolling", "Tumbling", "Spinning", "Twirling", "Dancing", "Marching"
    },
    ["Hewan"] = {
        "Cat", "Dog", "Cow", "Buffalo", "Goat", "Sheep", "Horse", "Elephant", "Lion", "Tiger",
        "Leopard", "Bear", "Panda", "Wolf", "Fox", "Zebra", "Giraffe", "Rhinoceros", "Deer", "Kangaroo",
        "Koala", "Monkey", "Gorilla", "Orangutan", "Rabbit", "Crocodile", "Frog", "Snake", "Camel", "Bird of Paradise",
        "Cassowary", "Hedgehog", "Squirrel", "Komodo Dragon", "Cheetah", "Hippopotamus", "Pig", "Chicken", "Duck", "Goose",
        "Tortoise", "Sea Turtle", "Dolphin", "Whale", "Shark", "Stingray", "Octopus", "Jellyfish", "Bat", "Civet",
        "Binturong", "Pangolin", "Tapir", "Jaguar", "Clouded Leopard", "Sun Bear", "Polar Bear", "Red Panda", "Hyena", "Bison",
        "Bull", "Antelope", "Llama", "Alpaca", "Donkey", "Mule", "Wild Boar", "Beaver", "Raccoon", "Armadillo",
        "Sloth", "Platypus", "Chimpanzee", "Baboon", "Lemur", "Meerkat", "Seal", "Sea Lion", "Walrus", "Mouse",
        "Hamster", "Guinea Pig", "Capybara", "Chameleon", "Iguana", "Gecko", "Eagle", "Pigeon", "Owl", "Penguin",
        "Flamingo", "Peacock", "Bee", "Butterfly", "Rat", "Ferret", "Otter", "Badger", "Wolverine", "Skunk",
        "Weasel", "Mink", "Stoat", "Mongoose", "Jackal", "Coyote", "Dingo", "Lynx", "Bobcat", "Cougar",
        "Puma", "Panther", "Snow Leopard", "Ocelot", "Serval", "Caracal", "Grizzly Bear", "Black Bear", "Brown Bear", "Sloth Bear",
        "Spectacled Bear", "Moose", "Elk", "Reindeer", "Caribou", "Gazelle", "Impala", "Wildebeest", "Ibex", "Mountain Goat",
        "Bighorn Sheep", "Musk Ox", "Yak", "Water Buffalo", "Okapi", "Warthog", "Peccary", "Aardvark", "Anteater", "Opossum",
        "Wombat", "Tasmanian Devil", "Wallaby", "Quokka", "Echidna", "Porcupine", "Chipmunk", "Gopher", "Groundhog", "Prairie Dog",
        "Chinchilla", "Gerbil", "Mole", "Shrew", "Vole", "Lemming", "Narwhal", "Beluga", "Orca", "Manatee",
        "Dugong", "Alligator", "Caiman", "Gharial", "Monitor Lizard", "Bearded Dragon", "Skink", "Anole", "Toad", "Salamander",
        "Newt", "Axolotl", "Lobster", "Crab", "Shrimp", "Squid", "Starfish", "Seahorse", "Snail", "Spider"
    
        "Table", "Chair", "Wardrobe", "Bed", "Bench", "Sofa", "Tripod", "Ladder", "Turkey", "Ostrich", "Ant", "Cockroach", "Centipede", "Millipede", "Ladybug", "Cricket", "Grasshopper", "Beetle", "Scorpion", "Human"
    },
    ["Ibu Kota Negara"] = {
        "Jakarta", "Tokyo", "Seoul", "Beijing", "Bangkok", "Singapore", "Kuala Lumpur", "Manila", "Hanoi", "Phnom Penh",
        "Vientiane", "Naypyidaw", "Dhaka", "New Delhi", "Islamabad", "Kabul", "Kathmandu", "Colombo", "Thimphu", "Male",
        "London", "Paris", "Berlin", "Rome", "Madrid", "Lisbon", "Amsterdam", "Brussels", "Vienna", "Bern",
        "Stockholm", "Oslo", "Copenhagen", "Helsinki", "Athens", "Ankara", "Moscow", "Kyiv", "Warsaw", "Prague",
        "Budapest", "Bucharest", "Washington D.C.", "Ottawa", "Mexico City", "Brasilia", "Buenos Aires", "Lima", "Bogota", "Santiago",
        "Canberra", "Wellington", "Cairo", "Pretoria", "Nairobi", "Abuja", "Addis Ababa", "Riyadh", "Doha", "Abu Dhabi",
        "Tehran", "Baghdad", "Amman", "Kigali", "Kampala", "Dodoma", "Maputo", "Lusaka", "Harare", "Luanda",
        "Kinshasa", "Accra", "Dakar", "Khartoum", "Algiers", "Rabat", "Tunis", "Tripoli", "Dublin", "Sofia",
        "Belgrade", "Zagreb", "Minsk", "Reykjavik", "Muscat", "Manama", "Beirut", "Damascus", "Jerusalem", "Bandar Seri Begawan",
        "Dili", "Port Moresby", "Taipei", "Pyongyang", "Ulaanbaatar", "Tashkent", "Astana", "Baku", "Tbilisi", "Yerevan",
        "Kuwait City", "Sana'a", "Bishkek", "Dushanbe", "Ashgabat", "Nicosia", "Valletta", "Luxembourg City", "Monaco", "Vatican City",
        "San Marino", "Andorra la Vella", "Vaduz", "Bratislava", "Ljubljana", "Sarajevo", "Podgorica", "Skopje", "Tirana", "Chisinau",
        "Vilnius", "Riga", "Tallinn", "Havana", "Kingston", "Port-au-Prince", "Santo Domingo", "San Juan", "Nassau", "Bridgetown",
        "Port of Spain", "Panama City", "San Jose", "Managua", "Tegucigalpa", "San Salvador", "Guatemala City", "Belmopan", "Caracas", "Quito",
        "La Paz", "Sucre", "Asuncion", "Montevideo", "Georgetown", "Paramaribo", "Suva", "Apia", "Nuku'alofa", "Port Vila",
        "Honiara", "Tarawa", "Funafuti", "Majuro", "Palikir", "Ngerulmud", "Yaren", "Antananarivo", "Port Louis", "Victoria",
        "Moroni", "Gaborone", "Windhoek", "Maseru", "Mbabane", "Lilongwe", "Bujumbura", "Juba", "Mogadishu", "Djibouti",
        "Asmara", "Bamako", "Ouagadougou", "Niamey", "N'Djamena", "Bangui", "Yaounde", "Libreville", "Brazzaville", "Malabo",
        "Sao Tome", "Conakry", "Freetown", "Monrovia", "Yamoussoukro", "Lome", "Porto-Novo", "Banjul", "Bissau", "Praia"
    
        "Head", "Hair", "Forehead", "Eyebrow", "Eye", "Nose", "Ear", "Cheek", "Lip", "Mouth"
    },
    ["Isi Tas Ransel"] = {
        "Notebook", "Pencil", "Pen", "Eraser", "Ruler", "Laptop", "Charger", "Water Bottle", "Wallet", "Keys",
        "Earphones", "Power Bank", "Marker", "Tissues", "Glasses", "Calculator", "Pencil Sharpener", "Headset", "Binder", "Notepad",
        "Correction Tape", "Hand Sanitizer", "Textbook", "Foldable Umbrella", "Lunch Box", "Jacket", "Spare Clothes", "Document Folder", "Staples", "Sketchbook",
        "Scissors", "Highlighter", "Flash Drive", "Mouse", "Medicine", "Band-Aid", "Sanitary Pad", "Candy", "Snacks", "Coin Purse",
        "Student ID", "ID Card", "Driver's License", "ATM Card", "Planner", "Sticky Notes", "Bookmark", "Mechanical Pencil", "Compass", "Protractor",
        "Dictionary", "Novel", "Comic Book", "Tablet", "Stylus", "Lip Balm", "Sunscreen", "Deodorant", "Perfume", "Wet Wipes",
        "Face Mask", "Neck Pillow", "Data Cable", "Thermos", "Apple", "Banana", "Bread", "Glasses Case", "Hat", "Gloves",
        "Comb", "Pocket Mirror", "Hair Tie", "Cash", "Coins", "Ticket", "Paper", "Colored Pencils", "Crayons", "Glue Stick",
        "Tape", "Stapler", "Paper Clips", "Small Flashlight", "Watch", "Smartphone", "Chewing Gum", "Plastic Bag", "Foldable Shopping Bag", "Socks",
        "Pencil Case", "Index Cards", "Loose Leaf Paper", "Graph Paper", "Folder", "Clipboard", "Hole Punch", "Rubber Bands", "Safety Pin", "Nail Clippers",
        "Tweezers", "Floss", "Toothbrush", "Toothpaste", "Mouthwash", "Lotion", "Hand Cream", "Eye Drops", "Napkins", "Granola Bar",
        "Trail Mix", "Nuts", "Crackers", "Cookies", "Juice Box", "Soda Can", "Coffee Mug", "Utensils", "Straw", "Headphones",
        "Earbuds", "Laptop Sleeve", "Laptop Stand", "Mouse Pad", "External Hard Drive", "SD Card", "USB Hub", "Adapter", "Extension Cord", "Portable Fan",
        "Raincoat", "Poncho", "Scarf", "Beanie", "Sunglasses", "Spare T-Shirt", "Gym Clothes", "Sneakers", "Towel", "Passport",
        "Boarding Pass", "Itinerary", "Map", "Guidebook", "Camera", "Tripod", "Binoculars", "Whistle", "Multi-Tool"
    
        "Shirt", "Pants", "Underwear", "Shoes", "Sandals", "Soap", "Shampoo", "Cosmetics", "Book", "USB Cable", "Power Adapter", "Umbrella", "Face Cream", "Memory Card", "Pajamas", "Hotel Slippers", "Padlock", "Luggage Tag", "Eye Mask", "Dress Shirt", "T-Shirt", "Trousers", "Shorts", "Skirt", "Dress", "Flip-Flops", "Blanket", "Makeup Pouch", "Swimsuit", "Belt", "Tie", "Sweater", "Hoodie", "Cardigan", "Blazer", "Suit", "Coat", "Jeans", "Leggings", "Tracksuit", "Sports Bra", "Boxers", "Briefs", "Undershirt", "Nightgown", "Bathrobe", "Sun Hat", "Cap", "Dress Shoes", "Boots", "Heels"
    },
    ["Item Minecraft"] = {
        "Diamond", "Emerald", "Gold Ingot", "Iron Ingot", "Netherite", "Redstone", "Obsidian", "Crafting Table", "Furnace", "Chest",
        "Bed", "Torch", "Sword", "Pickaxe", "Axe", "Shovel", "Hoe", "Bow", "Arrow", "Shield",
        "Armor", "Helmet", "Bucket", "Water Bucket", "Lava Bucket", "Ender Pearl", "Eye of Ender", "Blaze Rod", "Nether Star", "Beacon",
        "Enchanted Golden Apple", "Golden Apple", "Compass", "Clock", "Anvil", "Brewing Stand", "Potion", "Book", "Enchanting Table", "TNT",
        "Piston", "Sticky Piston", "Lever", "Button", "Pressure Plate", "Repeater", "Comparator", "Hopper", "Dropper", "Dispenser",
        "Saddle", "Lead", "Name Tag", "Copper Ingot", "Deepslate", "Calcite", "Dripstone", "Amethyst Shard", "Spyglass", "Bundle",
        "Candle", "Powder Snow Bucket", "Axolotl Bucket", "Glow Ink Sac", "Glow Item Frame", "Lightning Rod", "Sculk Sensor", "Froglight", "Ancient Debris", "Lodestone",
        "Respawn Anchor", "Crying Obsidian", "Elytra", "Crossbow", "Trident", "Mace", "Chestplate", "Leggings", "Boots", "Totem of Undying",
        "Blaze Powder", "Firework Rocket", "Heart of the Sea", "Nautilus Shell", "Conduit", "Shulker Box", "Ender Chest", "Barrel", "Blast Furnace", "Smoker",
        "Grindstone", "Smithing Table", "Cauldron", "Loom", "Cartography Table", "Fletching Table", "Stonecutter", "Composter", "Lectern", "Jukebox",
        "Note Block", "Bell", "Campfire", "Lantern", "Glowstone", "Sea Lantern", "Redstone Lamp", "Observer", "Minecart", "Boat",
        "Milk Bucket", "Flint and Steel", "Shears", "Fishing Rod", "Brush", "Book and Quill", "Map", "Apple", "Bread", "Cooked Beef",
        "Diamond Sword", "Diamond Pickaxe", "Diamond Axe", "Diamond Shovel", "Diamond Hoe", "Diamond Helmet", "Diamond Chestplate", "Diamond Leggings", "Diamond Boots", "Netherite Ingot",
        "Netherite Scrap", "Netherite Sword", "Netherite Pickaxe", "Netherite Axe", "Netherite Shovel", "Netherite Hoe", "Netherite Helmet", "Netherite Chestplate", "Netherite Leggings", "Netherite Boots",
        "Coal", "Charcoal", "Lapis Lazuli", "Quartz", "Nether Quartz", "Raw Iron", "Raw Gold", "Raw Copper", "Stick", "String",
        "Feather", "Flint", "Leather", "Rabbit Hide", "Rabbit's Foot", "Slimeball", "Magma Cream", "Ghast Tear", "Ender Dragon Egg", "Dragon's Breath",
        "Wither Skeleton Skull", "Skeleton Skull", "Zombie Head", "Creeper Head", "Piglin Head", "Golden Carrot", "Melon Slice", "Glistering Melon Slice", "Sweet Berries", "Glow Berries",
        "Baked Potato", "Cooked Porkchop", "Cooked Chicken", "Cooked Mutton", "Cooked Rabbit", "Cooked Cod", "Cooked Salmon", "Pumpkin Pie", "Cake", "Cookie",
        "Honey Bottle", "Honeycomb", "Sugar", "Egg", "Wheat", "Seeds", "Bone", "Bone Meal", "Gunpowder", "Spider Eye",
        "Fermented Spider Eye", "Rotten Flesh", "Prismarine Shard", "Prismarine Crystals", "Phantom Membrane", "Scute", "Turtle Shell", "Wolf Armor", "Wind Charge", "Breeze Rod"
    },
    ["Jenis Ikan"] = {
        "Catfish", "Tilapia", "Carp", "Gourami", "Tuna", "Salmon", "Shark", "Stingray", "Betta", "Koi",
        "Sardine", "Snapper", "Pomfret", "Pangasius", "Mackerel Tuna", "Guppy", "Eel", "Oscar", "Skipjack Tuna", "Rabbitfish",
        "Spanish Mackerel", "Arowana", "Milkfish", "Mackerel", "Mozambique Tilapia", "Flowerhorn", "Grouper", "Clownfish", "Goldfish", "Discus",
        "Piranha", "Arapaima", "Swordfish", "Sailfish", "Flying Fish", "Pufferfish", "Freshwater Eel", "Snakehead", "Snakeskin Gourami", "Trout",
        "Cod", "Featherback", "Wallago Catfish", "Climbing Perch", "Giant Snakehead", "Asian Redtail Catfish", "Eeltail Catfish", "Hammerhead Shark", "Great White Shark", "Whale Shark",
        "Manta Ray", "Electric Eel", "Moray Eel", "Molly", "Platy", "Tetra", "Neon Tetra", "Zebrafish", "Anchovy", "Herring",
        "Red Snapper", "Marlin", "Barracuda", "Lanternfish", "Pleco", "Parrotfish", "Blue Tang", "Seahorse", "Angelfish", "Anglerfish",
        "Halibut", "Flounder", "Sole", "Turbot", "Haddock", "Pollock", "Whiting", "Hake", "Perch", "Pike",
        "Muskellunge", "Walleye", "Bass", "Largemouth Bass", "Smallmouth Bass", "Striped Bass", "Sea Bass", "Bluegill", "Sunfish", "Crappie",
        "Sturgeon", "Paddlefish", "Gar", "Alligator Gar", "Bowfin", "Coelacanth", "Lungfish", "Bichir", "Knife Fish", "Glass Catfish",
        "Corydoras", "Loach", "Clown Loach", "Kuhli Loach", "Danio", "Rasbora", "Harlequin Rasbora", "Barb", "Tiger Barb", "Cherry Barb",
        "Shark Minnow", "Rainbow Shark", "Red-Tailed Black Shark", "Bala Shark", "Silver Dollar", "Pacu", "Hatchetfish", "Pencilfish", "Killifish", "Endler's Livebearer",
        "Swordtail", "Dwarf Gourami", "Pearl Gourami", "Kissing Gourami", "Giant Gourami", "Paradise Fish", "Ram Cichlid", "Peacock Cichlid", "Frontosa", "Jack Dempsey",
        "Convict Cichlid", "Green Terror", "Firemouth Cichlid", "Severum", "Blood Parrot Cichlid", "Lionfish", "Scorpionfish", "Stonefish", "Triggerfish", "Boxfish",
        "Cowfish", "Porcupinefish", "Wrasse", "Cleaner Wrasse", "Napoleon Wrasse", "Damselfish", "Chromis", "Blenny", "Goby", "Mudskipper",
        "Mandarinfish", "Pipefish", "Leafy Seadragon", "Weedy Seadragon", "Oarfish", "Opah", "Mahi-Mahi", "Wahoo", "Bonito", "Albacore",
        "Bluefin Tuna", "Yellowfin Tuna", "Atlantic Salmon", "Chinook Salmon", "Sockeye Salmon", "Rainbow Trout", "Brook Trout", "Brown Trout", "Char", "Arctic Char"
    
        "Table", "Chair", "Wardrobe", "Bed", "Bench", "Sofa", "Tripod", "Ladder", "Dog", "Cat", "Cow", "Horse", "Chicken", "Duck", "Goose", "Turkey", "Penguin", "Ostrich", "Ant", "Spider", "Cockroach", "Centipede", "Millipede", "Crab", "Shrimp", "Lobster", "Starfish", "Octopus", "Squid", "Ladybug"
    },
    ["Jenis Pakaian"] = {
        "T-Shirt", "Shirt", "Skirt", "Jacket", "Hoodie", "Sweater", "Gown", "Suit", "Vest", "Blouse",
        "Tie", "Belt", "Uniform", "Robe", "Jeans", "Sarong", "Blazer", "Coat", "Trousers", "Shorts",
        "Track Pants", "Pajamas", "Polo Shirt", "Socks", "Cardigan", "Tank Top", "Undershirt", "Miniskirt", "Maxi Skirt", "Dress",
        "Jumpsuit", "Overalls", "Tunic", "Kaftan", "Abaya", "Kimono", "Hanbok", "Cheongsam", "Sari", "Toga",
        "Raincoat", "Swimsuit", "Sportswear", "School Uniform", "Work Uniform", "Traditional Dress", "Kebaya", "Maternity Dress", "Baby Clothes", "Scout Uniform",
        "Police Uniform", "Military Uniform", "Doctor's Coat", "Apron", "Lab Coat", "Jersey", "Wetsuit", "Tuxedo", "Leather Jacket", "Denim Jacket",
        "Business Suit", "Leggings", "Cargo Pants", "Wedding Dress", "Poncho", "Scarf", "Cloak", "Underwear", "Boxer Shorts", "Bathrobe",
        "Bikini", "Corset", "Bow Tie", "Gloves", "Hat", "Turban", "Hijab", "Veil", "Shawl", "Knit Vest",
        "Parka", "Bomber Jacket", "Flannel Shirt", "Dress Shirt", "Button-Down Shirt", "Hawaiian Shirt", "Crop Top", "Tube Top", "Halter Top", "Camisole",
        "Turtleneck", "Sweatshirt", "Pullover", "Fleece Jacket", "Windbreaker", "Trench Coat", "Overcoat", "Peacoat", "Puffer Jacket", "Varsity Jacket",
        "Tracksuit", "Sweatpants", "Joggers", "Chinos", "Khakis", "Slacks", "Dress Pants", "Corduroy Pants", "Capri Pants", "Culottes",
        "Palazzo Pants", "Bell-Bottoms", "Skinny Jeans", "Bootcut Jeans", "Mom Jeans", "Ripped Jeans", "Denim Shorts", "Cargo Shorts", "Board Shorts", "Bermuda Shorts",
        "Cycling Shorts", "Yoga Pants", "Tights", "Stockings", "Pantyhose", "Pencil Skirt", "A-Line Skirt", "Pleated Skirt", "Tutu", "Midi Dress",
        "Mini Dress", "Maxi Dress", "Sundress", "Cocktail Dress", "Evening Gown", "Prom Dress", "Bridesmaid Dress", "Ball Gown", "Romper", "Bodysuit",
        "Lingerie", "Bra", "Sports Bra", "Briefs", "Panties", "Slip", "Nightgown", "Onesie", "Kigurumi", "Cap",
        "Beanie", "Fedora", "Beret", "Sun Hat", "Cowboy Hat", "Mittens", "Bandana", "Suspenders", "Cummerbund", "Cravat"
    
        "Mario", "Luigi", "Princess Peach", "Bowser", "Toad", "Yoshi", "Wario", "Waluigi", "Daisy", "Rosalina", "Birdo", "Kamek", "Bowser Jr", "Koopa Troopa", "Goomba", "Boo", "Chain Chomp", "Lakitu", "Bullet Bill", "Thwomp", "Link", "Zelda", "Ganondorf", "Impa", "Midna", "Navi", "Epona", "Revali", "Daruk", "Mipha", "Urbosa", "Sidon", "Riju", "Yunobo", "Tulin", "Samus Aran", "Ridley", "Metroid", "Kraid", "Mother Brain"
    },
    ["Karakter Anime"] = {
        "Naruto Uzumaki", "Monkey D. Luffy", "Son Goku", "Sasuke Uchiha", "Eren Yeager", "Light Yagami", "Gojo Satoru", "Tanjiro Kamado", "Levi Ackerman", "Itadori Yuji",
        "Killua Zoldyck", "Gon Freecss", "Edward Elric", "Megumi Fushiguro", "Natsuki Subaru", "Rudeus Greyrat", "Kakashi Hatake", "Roronoa Zoro", "Vegeta", "Mikasa Ackerman",
        "Nezuko Kamado", "L Lawliet", "Rem", "Emilia", "Saitama", "Sukuna", "Guts", "Elaina", "Ichigo Kurosaki", "Rukia Kuchiki",
        "Natsu Dragneel", "Erza Scarlet", "Gray Fullbuster", "Lucy Heartfilia", "Kirito", "Asuna", "Lelouch Lamperouge", "Spike Spiegel", "Roy Mustang", "Izuku Midoriya",
        "Katsuki Bakugo", "Shoto Todoroki", "All Might", "Rimuru Tempest", "Ainz Ooal Gown", "Naruto", "Luffy", "Goku", "Sasuke", "Gojo",
        "Tanjiro", "Levi", "Killua", "Ichigo", "Gohan", "Piccolo", "Trunks", "Frieza", "Cell", "Majin Buu",
        "Broly", "Beerus", "Sakura Haruno", "Itachi Uchiha", "Madara Uchiha", "Obito Uchiha", "Minato Namikaze", "Jiraiya", "Tsunade", "Gaara",
        "Hinata Hyuga", "Pain", "Nami", "Usopp", "Sanji", "Tony Tony Chopper", "Nico Robin", "Franky", "Brook", "Jinbe",
        "Portgas D. Ace", "Shanks", "Trafalgar Law", "Nobara Kugisaki", "Yuta Okkotsu", "Zenitsu Agatsuma", "Inosuke Hashibira", "Kyojuro Rengoku", "Giyu Tomioka", "Shinobu Kocho",
        "Muzan Kibutsuji", "Kurapika", "Hisoka", "Armin Arlert", "Ryuk", "Alphonse Elric", "Shinji Ikari", "Asta", "Sung Jin-Woo", "Ken Kaneki",
        "Yuno", "Noelle Silva", "Yami Sukehiro", "Julius Novachrono", "Mereoleona Vermillion", "Denji", "Power", "Aki Hayakawa", "Makima", "Pochita",
        "Anya Forger", "Loid Forger", "Yor Forger", "Bond Forger", "Frieren", "Fern", "Stark", "Himmel", "Thorfinn", "Askeladd",
        "Thorkell", "Canute", "Mob", "Shigeo Kageyama", "Reigen Arataka", "Genos", "Tatsumaki", "King", "Garou", "Boros",
        "Senku Ishigami", "Chrome", "Kohaku", "Tsukasa Shishio", "Gen Asagiri", "Gintoki Sakata", "Kagura", "Shinpachi Shimura", "Hijikata Toshiro", "Okita Sougo",
        "Jotaro Kujo", "Dio Brando", "Joseph Joestar", "Giorno Giovanna", "Josuke Higashikata", "Jolyne Cujoh", "Johnny Joestar", "Simon", "Kamina", "Yoko Littner",
        "Ash Ketchum", "Pikachu", "Yugi Muto", "Seto Kaiba", "Astro Boy", "Doraemon", "Sailor Moon", "Usagi Tsukino", "Inuyasha", "Kagome Higurashi",
        "Sesshomaru", "Kenshin Himura", "Vash the Stampede", "Alucard", "Light", "Misa Amane", "Near", "Mello", "Erwin Smith", "Hange Zoe",
        "Reiner Braun", "Zeke Yeager", "Annie Leonhart", "Historia Reiss", "Sasha Blouse", "Connie Springer", "Jean Kirstein", "Meliodas", "Ban", "Escanor"
    
        "WhatsApp", "Instagram", "TikTok", "Facebook", "YouTube", "Shopee", "Tokopedia", "Gojek", "Grab", "Google", "Gmail", "Google Maps", "Spotify", "Netflix", "Discord", "Telegram", "Zoom", "Pinterest", "LinkedIn", "Snapchat"
    },
    ["Karakter Kartun"] = {
        "SpongeBob SquarePants", "Patrick Star", "Squidward Tentacles", "Sandy Cheeks", "Mr. Krabs", "Plankton", "Doraemon", "Nobita", "Shizuka", "Giant",
        "Suneo", "Tom", "Jerry", "Upin", "Ipin", "BoBoiBoy", "Mickey Mouse", "Minnie Mouse", "Donald Duck", "Daisy Duck",
        "Goofy", "Pluto", "Bugs Bunny", "Daffy Duck", "Tweety", "Sylvester", "Scooby-Doo", "Shaggy", "Shin-chan", "Popeye",
        "Garfield", "Dexter", "Gopal", "Yaya", "Ying", "Fang", "Adu Du", "Probe", "Phineas", "Ferb",
        "Perry the Platypus", "Finn", "Jake", "Ice King", "Mordecai", "Rigby", "Benson", "Pops", "Ash Ketchum", "Misty",
        "Brock", "Pikachu", "Meowth", "SpongeBob", "Patrick", "Squidward", "Scooby", "Mickey", "Homer Simpson", "Bart Simpson",
        "Lisa Simpson", "Peter Griffin", "Stewie Griffin", "Gumball", "Darwin", "Ben 10", "Gwen Tennyson", "Kevin Levin", "Velma", "Daphne",
        "Fred Jones", "Porky Pig", "Road Runner", "Wile E. Coyote", "Timmy Turner", "Cosmo", "Wanda", "Jimmy Neutron", "Danny Phantom", "Kim Possible",
        "Dr. Doofenshmirtz", "Dipper Pines", "Mabel Pines", "Aang", "Katara", "Sokka", "Toph", "Zuko", "Appa", "Korra",
        "Rick Sanchez", "Morty Smith", "Charlie Brown", "Snoopy", "Pink Panther", "Fred Flintstone", "Barney Rubble", "Ejen Ali", "Marge Simpson", "Maggie Simpson",
        "Lois Griffin", "Meg Griffin", "Chris Griffin", "Brian Griffin", "Stan Marsh", "Kyle Broflovski", "Eric Cartman", "Kenny McCormick", "Butters Stotch", "Randy Marsh",
        "Bob Belcher", "Linda Belcher", "Tina Belcher", "Gene Belcher", "Louise Belcher", "BoJack Horseman", "Sterling Archer", "Philip J. Fry", "Bender", "Leela",
        "Professor Farnsworth", "Zoidberg", "Hank Hill", "Bobby Hill", "Dale Gribble", "Boomhauer", "Bill Dauterive", "Beavis", "Butt-Head", "Daria Morgendorffer",
        "Arnold", "Helga Pataki", "Tommy Pickles", "Chuckie Finster", "Angelica Pickles", "Rocko", "Ren", "Stimpy", "CatDog", "Zim",
        "Gir", "Jenny Wakeman", "Samurai Jack", "Aku", "Blossom", "Bubbles", "Buttercup", "Mojo Jojo", "Dee Dee", "Mandark",
        "Johnny Bravo", "Courage the Cowardly Dog", "Eustace Bagge", "Muriel Bagge", "Ed", "Edd", "Eddy", "Numbuh One", "Grim", "Billy",
        "Mandy", "Chowder", "Mung Daal", "Flapjack", "Captain K'nuckles", "Princess Bubblegum", "Marceline", "BMO", "Lumpy Space Princess", "Skips",
        "Muscle Man", "High Five Ghost", "Anais Watterson", "Nicole Watterson", "Richard Watterson", "Steven Universe", "Garnet", "Amethyst", "Pearl", "Peridot",
        "Lapis Lazuli", "Star Butterfly", "Marco Diaz", "Luz Noceda", "Eda Clawthorne", "Amity Blight", "Anne Boonchuy", "Sprig Plantar", "Bluey", "Bingo",
        "Bandit", "Chilli", "Peppa Pig", "George Pig", "Dora", "Boots", "Swiper", "Chase", "Marshall", "Skye"
    },
        ["Karakter Video Game"] = {
        "Mario", "Luigi", "Princess Peach", "Bowser", "Link", "Zelda", "Ganondorf", "Sonic", 
        "Tails", "Knuckles", "Pikachu", "Kratos", "Master Chief", "CJ", "Trevor Philips", 
        "Michael De Santa", "Franklin Clinton", "Arthur Morgan", "John Marston", "Cloud Strife", 
        "Sephiroth", "Tifa Lockhart", "Aerith Gainsborough", "Solid Snake", "Lara Croft", 
        "Jill Valentine", "Leon S. Kennedy", "Chris Redfield", "Sub-Zero", "Scorpion", "Ryu", 
        "Ken", "Chun-Li", "Mega Man", "Pac-Man", "Kirby", "Yoshi", "Samus Aran", "Steve", 
        "Creeper", "Herobrine", "Geralt of Rivia", "Ezio Auditore", "Altair", "Nathan Drake", 
        "Joel Miller", "Ellie", "Aloy", "Jin Sakai", "Niko Bellic", "Tommy Vercetti", 
        "Carl Johnson", "Big Smoke", "Ryder", "Toad", "Wario", "Waluigi", "Donkey Kong", 
        "Diddy Kong", "Fox McCloud", "Captain Falcon", "Ness", "Marth", "Sora", "Riku", "Dante", 
        "Vergil", "Albert Wesker", "Nemesis", "Ciri", "Yennefer", "Crash Bandicoot", "Spyro", 
        "Rayman", "Guile", "Akuma", "Liu Kang", "Raiden", "Johnny Cage", "Doom Slayer", 
        "Gordon Freeman", "Chell", "GLaDOS", "Tracer", "Mercy", "Genji", "Reaper", "Sans", 
        "Papyrus", "Cuphead", "Mugman", "The Devil", "King Dice", "Frisk", "Chara", "Toriel", 
        "Undyne", "Flowey", "Asriel Dreemurr", "Hollow Knight", "Hornet", "Shovel Knight", 
        "Madeline", "Zagreus", "Hades", "Isaac", "Super Meat Boy", "Alex", "Enderman", 
        "Ender Dragon", "Wither", "Villager", "Noob", "Guest 666", "Builderman", "Robloxian", 
        "Peely", "Jonesy", "Fishstick", "Midas", "Drift", "Raven", "Omega", "Brite Bomber", 
        "Cuddle Team Leader", "Ghost", "Captain Price", "Soap MacTavish", "Gaz", "Alex Mason", 
        "Frank Woods", "Viktor Reznov", "Sgt. Johnson", "Arbiter", "Cortana", "Marcus Fenix", 
        "Dom Santiago", "Commander Shepard", "Garrus Vakarian", "Tali'Zorah", "Liara T'Soni", 
        "Dragonborn", "Alduin", "Paarthurnax", "Vault Boy", "Nick Valentine", "Dogmeat", 
        "Big Daddy", "Little Sister", "Booker DeWitt", "Elizabeth", "Jack", "Andrew Ryan", 
        "Max Payne", "Alan Wake", "Jesse Faden", "Agent 47", "Sam Fisher", "Duke Nukem", 
        "BJ Blazkowicz", "Heavy", "Scout", "Soldier", "Pyro", "Demoman", "Engineer", "Medic", 
        "Sniper", "Spy", "D.Va", "Widowmaker", "Hanzo", "Soldier 76", "Reinhardt", "Winston", 
        "Lucio", "Ana", "Jinx", "Vi", "Yasuo", "Ahri", "Lee Sin", "Lux", "Zed", "Thresh", "Teemo", 
        "Pudge", "Invoker", "Juggernaut", "Bayonetta", "2B", "9S", "A2", "Joker", "Morgana", 
        "Noctis", "Lightning", "Squall", "Tidus", "Cloud", "Samus", "Aerith", "Geralt", "Ezio", 
        "Joel", "Trevor", "Michael", "Franklin", "V", "Nero"
    },
    ["Kartun dan Acara TV"] = {
        "SpongeBob SquarePants", "Doraemon", "Tom and Jerry", "Upin & Ipin", "BoBoiBoy", "Naruto", "Dragon Ball Z", "One Piece", "Avatar: The Last Airbender", "Adventure Time",
        "Regular Show", "Gravity Falls", "Steven Universe", "The Amazing World of Gumball", "Teen Titans", "Ben 10", "The Powerpuff Girls", "Dexter's Laboratory", "Phineas and Ferb", "Kim Possible",
        "We Bare Bears", "Clarence", "Uncle Grandpa", "Rick and Morty", "Shaun the Sheep", "Peppa Pig", "Dora the Explorer", "Bluey", "PAW Patrol", "Larva",
        "Pororo", "Pingu", "Oggy and the Cockroaches", "Scooby-Doo", "Crayon Shin-chan", "Ninja Hattori", "Masha and the Bear", "Cocomelon", "Thomas & Friends", "Bob the Builder",
        "Fireman Sam", "The Fairly OddParents", "Danny Phantom", "Invader Zim", "Hey Arnold!", "Rugrats", "CatDog", "iCarly", "Stranger Things", "The Simpsons",
        "Sherlock", "Breaking Bad", "Looney Tunes", "The Flintstones", "The Jetsons", "Jimmy Neutron", "Young Justice", "Justice League", "Batman: The Animated Series", "Pokemon",
        "Attack on Titan", "Death Note", "Demon Slayer", "Jujutsu Kaisen", "My Hero Academia", "Friends", "The Office", "Brooklyn Nine-Nine", "How I Met Your Mother", "The Big Bang Theory",
        "Modern Family", "Game of Thrones", "The Walking Dead", "Lost", "Black Mirror", "The Mandalorian", "The Boys", "Invincible", "Arcane", "South Park",
        "Family Guy", "Futurama", "Peaky Blinders", "Better Call Saul", "Doctor Who", "Top Gear", "Mr. Bean", "Ejen Ali", "BoJack Horseman", "Archer",
        "Bob's Burgers", "King of the Hill", "American Dad!", "The Owl House", "Amphibia", "Star vs. the Forces of Evil", "DuckTales", "Darkwing Duck", "Gargoyles", "Recess",
        "The Proud Family", "That's So Raven", "Hannah Montana", "Wizards of Waverly Place", "The Suite Life of Zack & Cody", "Drake & Josh", "Victorious", "Sam & Cat", "Zoey 101", "Full House",
        "The Fresh Prince of Bel-Air", "Seinfeld", "Parks and Recreation", "Community", "Arrested Development", "30 Rock", "Scrubs", "It's Always Sunny in Philadelphia", "Curb Your Enthusiasm", "Ted Lasso",
        "Severance", "Succession", "The Sopranos", "The Wire", "Mad Men", "Fargo", "True Detective", "Westworld", "House of the Dragon", "The Last of Us",
        "The Witcher", "Bridgerton", "The Crown", "Squid Game", "Money Heist", "Dark", "Lupin", "Alice in Borderland", "All of Us Are Dead", "Wednesday",
        "Cobra Kai", "The Umbrella Academy", "Lucifer", "Supernatural", "The X-Files", "Twin Peaks", "Buffy the Vampire Slayer", "Charmed", "Smallville", "Arrow",
        "The Flash", "Daredevil", "The Punisher", "Loki", "WandaVision", "Moon Knight", "Andor", "The Clone Wars", "Rebels", "SpongeBob"
    
        "WhatsApp", "Instagram", "TikTok", "Facebook", "YouTube", "Shopee", "Tokopedia", "Gojek", "Grab", "Google", "Chrome", "Gmail", "Google Maps", "Spotify", "Netflix", "Discord", "Telegram", "Zoom", "Pinterest", "LinkedIn", "Snapchat", "Duolingo", "Messenger", "CapCut", "Canva", "Roblox", "Twitch", "Reddit", "Twitter", "X", "Waze", "Lazada", "Traveloka", "OVO", "GoPay", "Dana", "Microsoft Teams", "Notion", "Trello", "Slack"
    },
    ["Kegiatan di Dalam Ruangan"] = {
        "Reading a Book", "Watching a Movie", "Playing Video Games", "Cooking", "Studying", "Writing", "Painting", "Sleeping", "Watching TV", "Drawing",
        "Sewing", "Singing", "Meditating", "Organizing Books", "Cleaning the Room", "Listening to Music", "Doing Homework", "Tidying the Desk", "Sweeping the Floor", "Mopping the Floor",
        "Washing Dishes", "Playing Chess", "Playing Piano", "Playing Guitar", "Watching Anime", "Chatting", "Exercising", "Yoga", "Push-Ups", "Sit-Ups",
        "Playing Cards", "Playing Monopoly", "Solving a Puzzle", "Origami", "Knitting", "Embroidering", "Doing Makeup", "Skincare", "Taking a Shower", "Baking",
        "Home Decorating", "Building Lego", "Crafting", "Calligraphy", "Pottery", "Sculpting", "Playing Poker", "Playing Uno", "Playing Scrabble", "Playing Carrom",
        "Playing Dominoes", "Playing Mahjong", "Crossword Puzzle", "Sudoku", "Karaoke", "Dancing", "Listening to a Podcast", "Stretching", "Pilates", "Weightlifting",
        "Running on a Treadmill", "Jump Rope", "Bowling", "Billiards", "Table Tennis", "Ping Pong", "Playing Darts", "Coding", "Blogging", "Journaling",
        "Editing Photos", "Editing Videos", "Learning a Language", "House Cleaning", "Watering Indoor Plants", "Brewing Coffee", "Doing Laundry", "Ironing Clothes", "Resting", "Eating",
        "Reading Comics", "Reading the Newspaper", "Solving a Rubik's Cube", "Playing Board Games", "Playing Dungeons & Dragons", "Playing Checkers", "Playing Jenga", "Playing Twister", "Hide and Seek", "Pillow Fight",
        "Building a Blanket Fort", "Watching YouTube", "Scrolling Social Media", "Video Calling", "Online Shopping", "Daydreaming", "Napping", "Taking a Bath", "Brushing Teeth", "Combing Hair",
        "Trying on Clothes", "Packing a Suitcase", "Decluttering", "Vacuuming", "Dusting", "Washing Windows", "Folding Laundry", "Making the Bed", "Feeding Pets", "Playing with a Cat",
        "Playing with a Dog", "Playing the Violin", "Playing the Drums", "Playing the Flute", "Singing in the Shower", "Beatboxing", "Practicing Magic Tricks", "Juggling", "Shadow Puppetry", "Arm Wrestling",
        "Planking", "Squats", "Lunges", "Jumping Jacks", "Burpees", "Indoor Cycling", "Rowing Machine", "Rock Climbing Gym", "Ice Skating Rink", "Indoor Swimming",
        "Visiting a Museum", "Visiting an Art Gallery", "Visiting a Library", "Shopping at the Mall", "Watching a Play", "Going to a Concert", "Dining at a Restaurant", "Drinking at a Cafe", "Working Out at the Gym", "Boxing Training"
    
        "Macet", "Ban Kempes", "Ketiduran", "Alarm Tidak Berbunyi", "Ketinggalan Bus", "Hujan Deras", "Lupa Barang", "Sakit Perut", "Tidak Bisa Parkir", "Kunci Ketinggalan", "HP Mati", "GPS Salah Arah", "Kecelakaan di Jalan", "Antrian Panjang", "Lift Rusak", "Ketinggalan Kereta", "Bensin Habis", "Mogok di Jalan", "Salah Rute", "Kucing Kabur", "Harus Balik ke Rumah", "Terlambat Bangun", "Baju Belum Kering", "Lupa Ada Acara", "Sinyal Merah Terus", "Hewan Menyebrang Jalan", "Jalan Ditutup", "Demonstrasi", "Banjir", "Kabut Tebal", "Sepatu Putus", "Rambut Basah", "Makanan Tumpah ke Baju", "Bertemu Teman Lama", "Antrian ATM Panjang", "Warung Tutup", "Salah Ambil Jalan", "Terlalu Lama di Toilet", "Handphone Hilang", "Harus Jemput Seseorang", "Shirt", "Pants", "Underwear", "Socks", "Shoes", "Sandals", "Towel", "Soap", "Shampoo", "Toothbrush", "Toothpaste", "Perfume", "Deodorant", "Cosmetics", "Glasses", "Book", "Laptop", "Charger", "USB Cable", "Power Adapter"
    },
    ["Kegiatan di Luar Ruangan"] = {
        "Cycling", "Running", "Picnicking", "Camping", "Fishing", "Playing Ball", "Swimming", "Gardening", "Walking", "Jogging",
        "Playing Basketball", "Playing Volleyball", "Taking Photos", "Playing Soccer", "Sunbathing", "Morning Run", "Flying a Kite", "Playing Badminton", "Nature Exploring", "Beach Swimming",
        "Skateboarding", "City Sightseeing", "Mountain Climbing", "Hiking", "Watering Plants", "Barbecuing", "Whitewater Rafting", "Rock Climbing", "Paragliding", "Bungee Jumping",
        "Skiing", "Snowboarding", "Surfing", "Scuba Diving", "Snorkeling", "Kayaking", "Trekking", "Horseback Riding", "Archery", "Parkour",
        "Roller Skating", "Mountain Biking", "BMX", "Marathon", "Trail Running", "Rowing", "Sailing", "Beach Volleyball", "Playing Frisbee", "Playing Golf",
        "Playing Tennis", "Playing Baseball", "Playing Cricket", "Playing Rugby", "Birdwatching", "Stargazing", "Nature Photography", "Fruit Picking", "Hunting", "Paintball",
        "Airsoft", "Ice Skating", "Sledding", "Ice Fishing", "Jet Skiing", "Parasailing", "Hang Gliding", "Skydiving", "Zip-Lining", "Campfire",
        "Grilling", "Strolling", "Playing at the Park", "Tree Climbing", "Building a Sandcastle", "Morning Exercise", "Relay Race", "Bike Racing", "Attending a Concert", "Canoeing",
        "Paddleboarding", "Windsurfing", "Kitesurfing", "Wakeboarding", "Water Skiing", "Tubing", "Cliff Jumping", "Canyoneering", "Spelunking", "Caving",
        "Geocaching", "Orienteering", "Foraging", "Mushroom Hunting", "Metal Detecting", "Fossil Hunting", "Rockhounding", "Cloud Watching", "Tailgating", "Outdoor Yoga",
        "Tai Chi", "Boot Camp", "Obstacle Course Racing", "Triathlon", "Biathlon", "Cross-Country Skiing", "Snowshoeing", "Dog Sledding", "Snowmobiling", "ATV Riding",
        "Off-Roading", "Motocross", "Go-Karting", "Inline Skating", "Longboarding", "Scootering", "Slacklining", "Tightrope Walking", "Trampolining", "Lawn Bowling",
        "Bocce Ball", "Croquet", "Horseshoes", "Cornhole", "Disc Golf", "Ultimate Frisbee", "Flag Football", "Touch Football", "Street Hockey", "Field Hockey",
        "Lacrosse", "Softball", "Kickball", "Dodgeball", "Capture the Flag", "Tag", "Hopscotch", "Jump Rope", "Chalk Drawing", "Bubble Blowing",
        "Water Balloon Fight", "Squirt Gun Fight", "Dog Walking", "Outdoor Painting", "Plein Air Painting", "Outdoor Dining", "Street Fair", "Farmers Market", "Amusement Park", "Sightseeing"
    
        "Macet", "Ban Kempes", "Ketiduran", "Alarm Tidak Berbunyi", "Ketinggalan Bus", "Hujan Deras", "Lupa Barang", "Sakit Perut", "Tidak Bisa Parkir", "Kunci Ketinggalan", "HP Mati", "GPS Salah Arah", "Kecelakaan di Jalan", "Antrian Panjang", "Lift Rusak", "Ketinggalan Kereta", "Bensin Habis", "Mogok di Jalan", "Salah Rute", "Kucing Kabur", "Harus Balik ke Rumah", "Terlambat Bangun", "Baju Belum Kering", "Lupa Ada Acara", "Sinyal Merah Terus", "Hewan Menyebrang Jalan", "Jalan Ditutup", "Demonstrasi", "Banjir", "Kabut Tebal", "Sepatu Putus", "Rambut Basah", "Makanan Tumpah ke Baju", "Bertemu Teman Lama", "Antrian ATM Panjang", "Warung Tutup", "Salah Ambil Jalan", "Terlalu Lama di Toilet", "Handphone Hilang", "Harus Jemput Seseorang", "Sprinting", "Jumping", "Hopping", "Skipping", "Leaping", "Crawling", "Creeping", "Climbing", "Diving", "Floating"
    },
    ["Kendaraan"] = {
        "Car", "Motorcycle", "Bicycle", "Bus", "Truck", "Train", "Airplane", "Helicopter", "Ship", "Boat",
        "Taxi", "Subway", "Light Rail", "Ferry", "Scooter", "Rickshaw", "Ambulance", "Tractor", "Canoe", "Submarine",
        "Bullet Train", "Semi-Truck", "Pickup Truck", "Fire Truck", "Sedan", "SUV", "Motorbike", "Jet", "Monorail", "Tram",
        "Cable Car", "Gondola", "Hovercraft", "Jet Ski", "Speedboat", "Tanker", "Cargo Ship", "Warship", "Aircraft Carrier", "Rocket",
        "Space Shuttle", "Drone", "ATV", "Forklift", "Crane", "Excavator", "Bulldozer", "Auto Rickshaw", "Minibus", "Tanker Truck",
        "Tow Truck", "Box Truck", "Cement Mixer", "Garbage Truck", "Electric Car", "Double-Decker Bus", "Tour Bus", "Carriage", "Wagon", "Cart",
        "Tricycle", "Folding Bike", "Mountain Bike", "Road Bike", "Electric Bike", "Electric Scooter", "Hoverboard", "Skateboard", "Van", "Limousine",
        "Race Car", "Police Car", "Camper Van", "Vespa", "Segway", "Roller Skates", "Go-Kart", "Formula 1 Car", "Monster Truck", "Sled",
        "Cruise Ship", "Kayak", "Raft", "Sailboat", "Hot Air Balloon", "Hatchback", "Coupe", "Convertible", "Station Wagon", "Minivan",
        "Sports Car", "Supercar", "Muscle Car", "Off-Road Vehicle", "4x4", "Jeep", "Humvee", "Armored Car", "Tank", "APV",
        "Dump Truck", "Flatbed Truck", "Logging Truck", "Refrigerated Truck", "Ice Cream Truck", "Food Truck", "Mail Truck", "Delivery Van", "School Bus", "Shuttle Bus",
        "Trolleybus", "Coach", "Locomotive", "Steam Train", "Freight Train", "Passenger Train", "High-Speed Rail", "Maglev Train", "Funicular", "Ski Lift",
        "Chairlift", "Dirigible", "Blimp", "Zeppelin", "Airship", "Glider", "Biplane", "Seaplane", "Floatplane", "Cargo Plane",
        "Fighter Jet", "Bomber", "Stealth Aircraft", "Spacecraft", "Lunar Rover", "Mars Rover", "Yacht", "Catamaran", "Trimaran", "Pontoon Boat",
        "Houseboat", "Trawler", "Tugboat", "Barge", "Icebreaker", "Destroyer", "Cruiser", "Frigate", "Battleship", "Galleon",
        "Pirate Ship", "Rowboat", "Dinghy", "Lifeboat", "Paddleboat", "Pedalo", "Water Taxi", "Unicycle", "Tandem Bicycle", "BMX Bike",
        "Cruiser Motorcycle", "Sport Bike", "Dirt Bike", "Chopper", "Moped", "Sidecar", "Snowmobile", "Snowcat", "Zamboni", "Golf Cart",
        "Dune Buggy", "Sandrail", "Wheelbarrow", "Wheelchair", "Stroller", "Baby Carriage", "Shopping Cart", "Sleigh", "Toboggan", "Dog Sled"
    
        "Head", "Hair", "Forehead", "Eyebrow", "Eye", "Nose", "Ear", "Cheek", "Lip", "Mouth", "Tooth", "Tongue", "Chin", "Neck", "Shoulder", "Chest", "Stomach", "Waist", "Hip", "Back"
    },
    ["Makanan Penutup"] = {
        "Ice Cream", "Pudding", "Chocolate Cake", "Donut", "Waffle", "Pancake", "Sponge Cake", "Shaved Ice", "Cream Puff", "Tart",
        "Mochi", "Chocolate Pudding", "Mango Pudding", "Vanilla Ice Cream", "Strawberry Ice Cream", "Tiramisu", "Brownies", "Macaron", "Cheesecake", "Apple Pie",
        "Crepe", "Churros", "Profiterole", "Creme Brulee", "Panna Cotta", "Red Velvet Cake", "Lava Cake", "Souffle", "Chocolate Mousse", "Gelato",
        "Sorbet", "Frozen Yogurt", "Bubble Tea", "Boba", "Layer Cake", "Eclair", "Cake", "Cookies", "Cupcake", "Carrot Cake",
        "Meringue", "Pavlova", "Custard", "Flan", "Sundae", "Banana Split", "Milkshake", "Popsicle", "Pumpkin Pie", "Cherry Pie",
        "Strudel", "Baklava", "Cannoli", "French Toast", "Cinnamon Roll", "Croissant", "Muffin", "Scone", "Gingerbread", "Fudge",
        "Truffle", "Caramel", "Nougat", "Marshmallow", "Cotton Candy", "Agar-Agar", "Jelly", "Dorayaki", "Taiyaki", "Mooncake",
        "Bingsu", "Black Forest Cake", "Angel Food Cake", "Pound Cake", "Bundt Cake", "Fruitcake", "Upside-Down Cake", "Tres Leches Cake", "Opera Cake", "Matcha Cake",
        "Lemon Tart", "Egg Tart", "Fruit Tart", "Pecan Pie", "Key Lime Pie", "Blueberry Pie", "Peach Cobbler", "Apple Crisp", "Berry Crumble", "Bread Pudding",
        "Rice Pudding", "Tapioca Pudding", "Banana Pudding", "Butterscotch Pudding", "Chocolate Chip Cookie", "Oatmeal Cookie", "Sugar Cookie", "Snickerdoodle", "Macaroon", "Shortbread",
        "Biscotti", "Madeleine", "Financier", "Canele", "Mille-Feuille", "Napoleon", "Palmier", "Danish", "Brioche", "Beignet",
        "Zeppole", "Funnel Cake", "Fried Ice Cream", "Baked Alaska", "Affogato", "Semifreddo", "Granita", "Snow Cone", "Halo-Halo", "Cendol",
        "Mango Sticky Rice", "Sweet Dumplings", "Sesame Balls", "Egg Waffle", "Castella", "Matcha Ice Cream", "Cookies and Cream", "Mint Chocolate Chip", "Rocky Road", "Neapolitan Ice Cream",
        "Root Beer Float", "Ice Cream Sandwich", "Choco Taco", "Cake Pop", "Blondie", "Lemon Bar", "S'mores", "Candy Apple", "Caramel Apple", "Chocolate Covered Strawberries",
        "Fondue", "Chocolate Fondue", "Ganache", "Praline", "Toffee", "Brittle", "Halva", "Turkish Delight", "Loukoumades", "Gulab Jamun",
        "Jalebi", "Kheer", "Rasmalai", "Alfajores", "Dulce de Leche", "Brigadeiro", "Chocoflan", "Pastel de Nata", "Kouign-Amann", "Galette"
    
        "Apple", "Banana", "Orange", "Mango", "Watermelon", "Grape", "Strawberry", "Carrot", "Spinach", "Tomato", "Broccoli", "Eggplant", "Cucumber", "Avocado", "Melon", "Rambutan", "Green Beans", "Shallot", "Garlic", "Longan", "Celery", "Cabbage", "Pumpkin", "Pineapple", "Papaya", "Snake Fruit", "Durian", "Coconut", "Water Spinach", "Mustard Greens", "Corn", "Potato", "Chili Pepper", "Pear", "Jackfruit", "Lychee", "Soursop", "Starfruit", "Guava", "Water Apple"
    },
    ["Makhluk Laut"] = {
        "Whale", "Dolphin", "Shark", "Stingray", "Octopus", "Jellyfish", "Crab", "Lobster", "Shrimp", "Sea Turtle",
        "Squid", "Clam", "Cuttlefish", "Starfish", "Seahorse", "Sea Anemone", "Clownfish", "Grouper", "Tuna", "Salmon",
        "Moray Eel", "Sea Snail", "Sea Cucumber", "Sea Urchin", "Dugong", "Sea Lion", "Seal", "Orca", "Blue Whale", "Great White Shark",
        "Whale Shark", "Manta Ray", "Pufferfish", "Lionfish", "Barracuda", "Swordfish", "Marlin", "Oyster", "Mussel", "Conch",
        "Plankton", "Krill", "Humpback Whale", "Sperm Whale", "Beluga Whale", "Narwhal", "Giant Squid", "Blue-Ringed Octopus", "Coelacanth", "Walrus",
        "Manatee", "Sea Otter", "Leatherback Turtle", "Green Sea Turtle", "Hawksbill Turtle", "Brittle Star", "Coral", "Sea Sponge", "King Crab", "Hermit Crab",
        "Horseshoe Crab", "Barnacle", "Abalone", "Nautilus", "Mackerel", "Herring", "Sardine", "Anchovy", "Cod", "Flounder",
        "Sea Snake", "Sailfish", "Skipjack Tuna", "Snapper", "Milkfish", "Hammerhead Shark", "Tiger Shark", "Bull Shark", "Mako Shark", "Goblin Shark",
        "Basking Shark", "Thresher Shark", "Nurse Shark", "Leopard Shark", "Sawfish", "Electric Ray", "Eagle Ray", "Fin Whale", "Minke Whale", "Gray Whale",
        "Bowhead Whale", "Right Whale", "Pilot Whale", "False Killer Whale", "Bottlenose Dolphin", "Spinner Dolphin", "Vaquita", "Porpoise", "Harbor Seal", "Elephant Seal",
        "Leopard Seal", "Weddell Seal", "Fur Seal", "Marine Iguana", "Penguin", "Albatross", "Pelican", "Seagull", "Puffin", "Colossal Squid",
        "Vampire Squid", "Dumbo Octopus", "Mimic Octopus", "Bobtail Squid", "Chambered Nautilus", "Snow Crab", "Dungeness Crab", "Blue Crab", "Spider Crab", "Fiddler Crab",
        "Coconut Crab", "Yeti Crab", "Spiny Lobster", "Prawn", "Langoustine", "Mantis Shrimp", "Pistol Shrimp", "Cleaner Shrimp", "Scallop", "Cockle",
        "Geoduck", "Razor Clam", "Giant Clam", "Nudibranch", "Sea Slug", "Sea Hare", "Periwinkle", "Whelk", "Limpet", "Chiton",
        "Sand Dollar", "Feather Star", "Sea Lily", "Basket Star", "Crown-of-Thorns Starfish", "Box Jellyfish", "Portuguese Man o' War", "Moon Jellyfish", "Sea Nettle", "Brain Coral",
        "Staghorn Coral", "Sea Fan", "Sea Pen", "Anglerfish", "Viperfish", "Gulper Eel", "Fangtooth", "Lanternfish", "Hatchetfish", "Oarfish",
        "Sunfish", "Mola Mola", "Flying Fish", "Halibut", "Sea Bass", "Parrotfish", "Surgeonfish", "Blue Tang", "Damselfish", "Wrasse",
        "Triggerfish", "Boxfish", "Stonefish", "Scorpionfish", "Leafy Seadragon", "Pipefish", "Hagfish", "Lamprey", "Tube Worm", "Tardigrade"
    
        "Polar Bear", "Emperor Penguin", "King Penguin", "Adelie Penguin", "Arctic Fox", "Arctic Hare", "Arctic Wolf", "Snowy Owl", "Harp Seal", "Ringed Seal", "Bearded Seal", "Killer Whale", "Reindeer", "Caribou", "Moose", "Musk Ox", "Snow Leopard", "Siberian Tiger", "Siberian Husky", "Alaskan Malamute"
    },
    ["Mamalia"] = {
        "Cat", "Dog", "Cow", "Horse", "Elephant", "Lion", "Tiger", "Whale", "Monkey", "Bear",
        "Deer", "Rhinoceros", "Gorilla", "Rabbit", "Camel", "Goat", "Sheep", "Buffalo", "Wolf", "Fox",
        "Orangutan", "Hippopotamus", "Kangaroo", "Alpaca", "Hedgehog", "Squirrel", "Bat", "Dolphin", "Giraffe", "Zebra",
        "Panda", "Cheetah", "Leopard", "Jaguar", "Polar Bear", "Grizzly Bear", "Coyote", "Raccoon", "Civet", "Beaver",
        "Walrus", "Seal", "Sea Lion", "Narwhal", "Beluga", "Mole", "Mouse", "Lemming", "Hamster", "Chinchilla",
        "Capybara", "Guinea Pig", "Armadillo", "Pangolin", "Opossum", "Wombat", "Quokka", "Wallaby", "Human", "Puma",
        "Lynx", "Hyena", "Black Bear", "Sun Bear", "Red Panda", "Koala", "Platypus", "Donkey", "Tapir", "Okapi",
        "Pig", "Wild Boar", "Reindeer", "Antelope", "Gazelle", "Bison", "Bull", "Chimpanzee", "Baboon", "Lemur",
        "Gibbon", "Sloth", "Hare", "Otter", "Porcupine", "Dugong", "Manatee", "Orca", "Blue Whale", "Humpback Whale",
        "Binturong", "Muntjac", "Mouse-Deer", "Anoa", "Rat", "Gerbil", "Chipmunk", "Groundhog", "Woodchuck", "Marmot",
        "Prairie Dog", "Gopher", "Vole", "Shrew", "Flying Squirrel", "Sugar Glider", "Echidna", "Tasmanian Devil", "Numbat", "Bandicoot",
        "Bilby", "Tree Kangaroo", "Aardvark", "Anteater", "Giant Anteater", "Tamandua", "Tenrec", "Golden Mole", "Elephant Shrew", "Hyrax",
        "Rock Hyrax", "Bonobo", "Macaque", "Mandrill", "Proboscis Monkey", "Howler Monkey", "Spider Monkey", "Capuchin", "Marmoset", "Tamarin",
        "Tarsier", "Loris", "Slow Loris", "Bushbaby", "Aye-Aye", "Colugo", "Flying Lemur", "Fruit Bat", "Flying Fox", "Vampire Bat",
        "Bumblebee Bat", "Cougar", "Mountain Lion", "Panther", "Snow Leopard", "Clouded Leopard", "Ocelot", "Serval", "Caracal", "Bobcat",
        "Jackal", "Dingo", "African Wild Dog", "Red Fox", "Arctic Fox", "Fennec Fox", "Gray Wolf", "Brown Bear", "Sloth Bear", "Spectacled Bear",
        "Badger", "Honey Badger", "Wolverine", "Weasel", "Stoat", "Ferret", "Mink", "Marten", "Fisher", "Sea Otter",
        "River Otter", "Skunk", "Coati", "Kinkajou", "Ringtail", "Mongoose", "Meerkat", "Fossa", "Sperm Whale", "Fin Whale",
        "Minke Whale", "Gray Whale", "Porpoise", "Vaquita", "Elephant Seal", "Leopard Seal", "Moose", "Elk", "Caribou", "Impala",
        "Wildebeest", "Kudu", "Oryx", "Ibex", "Chamois", "Mountain Goat", "Bighorn Sheep", "Musk Ox", "Yak"
    
        "Penguin"
    },
    ["Merek"] = {
        "Nike", "Adidas", "Apple", "Samsung", "Sony", "Toyota", "Honda", "Coca-Cola", "McDonald's", "Google",
        "Microsoft", "Amazon", "Tesla", "Louis Vuitton", "Gucci", "Rolex", "Puma", "Reebok", "New Balance", "Vans",
        "Converse", "H&M", "Zara", "Uniqlo", "Starbucks", "KFC", "Pepsi", "Canon", "Nikon", "LG",
        "Asus", "Lenovo", "Dell", "HP", "Xiaomi", "Oppo", "Vivo", "Realme", "OnePlus", "Huawei",
        "PlayStation", "Nintendo", "IKEA", "Nestle", "Unilever", "BMW", "Mercedes-Benz", "Audi", "Volkswagen", "Dyson",
        "Bosch", "Siemens", "Philips", "Panasonic", "Sharp", "Toshiba", "Hitachi", "Daikin", "Mitsubishi", "Haier",
        "Hisense", "TCL", "Nokia", "Motorola", "Casio", "Citizen", "Seiko", "Tissot", "Omega", "Lego",
        "Meta", "Netflix", "Spotify", "Ford", "Hyundai", "Nissan", "Porsche", "Ferrari", "Lamborghini", "Gap",
        "Levi's", "Under Armour", "Asics", "Fila", "Jordan", "Chanel", "Prada", "Dior", "Hermes", "Versace",
        "Armani", "Burberry", "Balenciaga", "Coach", "Calvin Klein", "Lacoste", "Subway", "Red Bull", "Oreo", "Nutella",
        "Acer", "Intel", "AMD", "Nvidia", "GoPro", "Disney", "Marvel", "Pixar", "Warner Bros", "Universal",
        "Paramount", "HBO", "YouTube", "TikTok", "Instagram", "Facebook", "WhatsApp", "Snapchat", "Twitter", "X",
        "Uber", "Airbnb", "PayPal", "Visa", "Mastercard", "American Express", "JPMorgan", "Goldman Sachs", "Walmart", "Target",
        "Costco", "Home Depot", "Lowe's", "Best Buy", "eBay", "Alibaba", "AliExpress", "Shein", "Temu", "Sephora",
        "L'Oreal", "Maybelline", "MAC", "Estee Lauder", "Clinique", "Nivea", "Dove", "Colgate", "Oral-B", "Gillette",
        "Pampers", "Huggies", "Johnson & Johnson", "Tylenol", "Advil", "Pfizer", "Kraft", "Heinz", "Kellogg's", "General Mills",
        "Hershey's", "Mars", "Snickers", "M&M's", "Cadbury", "Lindt", "Ferrero Rocher", "KitKat", "Pringles", "Lay's",
        "Doritos", "Cheetos", "Sprite", "Fanta", "Monster Energy", "Gatorade", "Nescafe", "Lipton", "Dunkin'", "Burger King",
        "Wendy's", "Taco Bell", "Domino's", "Pizza Hut", "Chick-fil-A", "Popeyes", "Chipotle", "Boeing", "Airbus", "SpaceX",
        "Caterpillar", "John Deere", "3M", "General Electric", "IBM", "Oracle", "Adobe", "Salesforce", "Cisco", "Zoom"
    },
    ["Merek Mobil"] = {
        "Toyota", "Honda", "BMW", "Mercedes-Benz", "Audi", "Ford", "Hyundai", "Kia", "Nissan", "Porsche",
        "Ferrari", "Tesla", "Mazda", "Suzuki", "Lexus", "Subaru", "Jeep", "Jaguar", "Lamborghini", "Rolls-Royce",
        "Aston Martin", "Bugatti", "Bentley", "Maserati", "Alfa Romeo", "Volvo", "Land Rover", "Mitsubishi", "Daihatsu", "Chevrolet",
        "Dodge", "Chrysler", "Cadillac", "Lincoln", "Infiniti", "Acura", "Genesis", "Peugeot", "Renault", "Citroen",
        "Fiat", "Seat", "Skoda", "Wuling", "Chery", "Geely", "BYD", "NIO", "Great Wall", "MG",
        "Rimac", "Koenigsegg", "Pagani", "McLaren", "Mini", "Lotus", "Opel", "Dacia", "Lada", "Tata",
        "Mahindra", "Isuzu", "Hino", "SsangYong", "XPeng", "Haval", "Changan", "Proton", "Perodua", "Holden",
        "DeLorean", "Pontiac", "Hummer", "Volkswagen", "Buick", "GMC", "Ram", "Rivian", "Lucid", "Polestar",
        "Maybach", "Smart", "Cupra", "DS Automobiles", "Alpine", "Lancia", "Abarth", "Pininfarina", "Zenvo", "Spyker",
        "Donkervoort", "Bristol", "Caterham", "Morgan", "TVR", "Vauxhall", "Rover", "Triumph", "Austin", "Saab",
        "Scania", "MAN", "Iveco", "Kenworth", "Peterbilt", "Mack", "Freightliner", "Western Star", "Oshkosh", "Scion",
        "Saturn", "Mercury", "Oldsmobile", "Plymouth", "AMC", "Studebaker", "Packard", "Duesenberg", "Fisker", "Karma",
        "Canoo", "Faraday Future", "Lordstown", "Nikola", "VinFast", "Li Auto", "Zeekr", "Lynk & Co", "Hongqi", "BAIC",
        "FAW", "SAIC", "Dongfeng", "GAC", "JAC", "Foton", "Lifan", "Zotye", "Baojun", "Ora",
        "Tank", "Wey", "Datsun", "Mitsuoka", "Maruti Suzuki", "Force Motors", "Hindustan Motors", "Bajaj", "UAZ", "GAZ",
        "Kamaz", "ZAZ", "Tatra", "Zastava", "Yugo", "FSO", "Trabant", "Wartburg", "Borgward", "Saleen"
    
        "Head", "Hair", "Forehead", "Eyebrow", "Eye", "Nose", "Ear", "Cheek", "Lip", "Mouth", "Tooth", "Tongue", "Chin", "Neck", "Shoulder", "Chest", "Stomach", "Waist", "Hip", "Back", "Arm", "Elbow", "Wrist", "Hand", "Palm", "Finger", "Nail", "Thigh", "Knee", "Calf", "Ankle", "Foot", "Sole", "Toe", "Heel", "Eyelash", "Nose Hair", "Adam's Apple", "Rib", "Spine"
    },
    ["Minuman"] = {
        "Water", "Tea", "Coffee", "Milk", "Orange Juice", "Mango Juice", "Soda", "Sweet Iced Tea", "Milk Coffee", "Green Tea",
        "Cappuccino", "Latte", "Americano", "Espresso", "Matcha Latte", "Lemon Tea", "Pulled Tea", "Coconut Water", "Smoothie", "Apple Juice",
        "Avocado Juice", "Chocolate Milk", "Strawberry Milk", "Iced Orange Juice", "Mineral Water", "Milkshake", "Black Coffee", "Watermelon Juice", "Iced Coffee", "Hot Chocolate",
        "Milo", "Ovaltine", "Yakult", "Pocari Sweat", "Sprite", "Fanta", "Coca-Cola", "Root Beer", "Ginger Ale", "Bottled Tea",
        "Instant Coffee", "Boba", "Bubble Tea", "Milk Tea", "Fruit Punch", "Guava Juice", "Tomato Juice", "Carrot Juice", "Ginger Tea", "Soursop Juice",
        "Pineapple Juice", "Soy Milk", "Almond Milk", "Oat Milk", "Goat Milk", "Kefir", "Kombucha", "Lassi", "Lemon Water", "Black Tea",
        "Jasmine Tea", "Chamomile Tea", "Grape Juice", "Melon Juice", "Pomegranate Juice", "Sparkling Water", "Syrup", "Thai Tea", "Oolong Tea", "Mocha",
        "Macchiato", "Unsweetened Iced Tea", "Lemonade", "Limeade", "Cranberry Juice", "Prune Juice", "Grapefruit Juice", "Peach Juice", "Pear Juice", "Cherry Juice",
        "Blueberry Juice", "Acai Juice", "Vegetable Juice", "Wheatgrass Juice", "Celery Juice", "Beet Juice", "Aloe Vera Drink", "Sugarcane Juice", "Tamarind Juice", "Hibiscus Tea",
        "Peppermint Tea", "Earl Grey Tea", "English Breakfast Tea", "Matcha", "White Tea", "Rooibos Tea", "Yerba Mate", "Chai Latte", "Dirty Chai", "Flat White",
        "Cortado", "Ristretto", "Lungo", "Affogato", "Cold Brew", "Nitro Cold Brew", "Frappuccino", "Dalgona Coffee", "Turkish Coffee", "Irish Coffee",
        "Eggnog", "Hot Apple Cider", "Sparkling Cider", "Tonic Water", "Club Soda", "Seltzer", "Cola", "Diet Coke", "Pepsi", "Mountain Dew",
        "7UP", "Dr Pepper", "Cream Soda", "Orange Soda", "Grape Soda", "Ginger Beer", "Energy Drink", "Red Bull", "Monster Energy", "Sports Drink",
        "Gatorade", "Powerade", "Electrolyte Water", "Coconut Milk", "Rice Milk", "Cashew Milk", "Hemp Milk", "Buttermilk", "Chocolate Shake", "Vanilla Shake",
        "Strawberry Shake", "Oreo Milkshake", "Malted Milk", "Horchata", "Agua Fresca", "Kvass", "Barley Water", "Slushie", "Icee", "Virgin Mojito"
    
        "Apple", "Banana", "Orange", "Mango", "Watermelon", "Grape", "Strawberry", "Carrot", "Spinach", "Tomato", "Broccoli", "Eggplant", "Cucumber", "Avocado", "Melon", "Rambutan", "Green Beans", "Shallot", "Garlic", "Longan", "Celery", "Cabbage", "Pumpkin", "Pineapple", "Papaya", "Snake Fruit", "Durian", "Coconut", "Water Spinach", "Mustard Greens", "Corn", "Potato", "Chili Pepper", "Pear", "Jackfruit", "Lychee", "Soursop", "Starfruit", "Guava", "Water Apple", "Kiwi", "Lemon", "Lime", "Passion Fruit", "Dragon Fruit", "Mangosteen", "Persimmon", "Cherry", "Blueberry", "Raspberry"
    },
    ["Nama Anak Laki-laki"] = {
        "Muhammad", "Ahmad", "Rizky", "Farhan", "Daffa", "Rafi", "Bagas", "Ilham", "Hafiz", "Naufal",
        "Satria", "Taufik", "Ardian", "Gilang", "Hakim", "Iqbal", "Arief", "Dimas", "Fajar", "Danu",
        "Bima", "Reza", "Kevin", "Adrian", "Zaki", "Aldi", "Raka", "Bayu", "Yoga", "Fikri",
        "Hendra", "Rian", "Dani", "Eko", "Fauzi", "Hadi", "Ivan", "Joko", "Lukman", "Nanda",
        "Omar", "Putra", "Raihan", "Sandi", "Teguh", "Umar", "Vino", "Wahyu", "Yusuf", "Zainal",
        "Alif", "Bilal", "Khalid", "Zayyan", "Rayyan", "Rizal", "Rasyid", "Raden", "Damar", "Galih",
        "Panji", "Arya", "Agung", "Agus", "Andre", "Andreas", "Andrew", "Angelo", "Angga", "Doni",
        "Faris", "Faruq", "Fathur", "Fauzan", "Febrian", "Fernando", "Ferdi", "Ghifari", "Gibran", "Liam",
        "Noah", "Oliver", "Ethan", "Lucas", "Leo", "Mason", "Daniel", "James", "William", "Benjamin",
        "Henry", "Alexander", "Michael", "Sebastian", "Jack", "Owen", "Samuel", "Matthew", "Joseph", "David",
        "John", "Julian", "Luke", "Isaac", "Gabriel", "Anthony", "Dylan", "Joshua", "Christopher", "Caleb",
        "Ryan", "Nathan", "Thomas", "Charles", "Christian", "Hunter", "Connor", "Aaron", "Jonathan", "Adam",
        "Ian", "Austin", "Jordan", "Xavier", "Leonardo", "Axel", "Evan", "Jason", "Elijah", "Logan",
        "Aiden", "Jackson", "Mateo", "Grayson", "Ezra", "Levi", "Asher", "Wyatt", "Carter", "Hudson",
        "Maverick", "Ezekiel", "Miles", "Kai", "Lincoln", "Theodore", "Rowan", "Jaxon", "Eli", "Cooper",
        "Nolan", "Roman", "Easton", "Landon", "Brooks", "Jace", "Wesley", "Declan", "Silas", "Sawyer",
        "Bennett", "Everett", "Greyson", "Harrison", "Micah", "Ryder", "Theo", "Emmett", "Beau", "Damian",
        "Luca", "Atlas", "Jasper", "Cole", "Zion", "Malachi", "Abel", "George", "Edward", "Arthur",
        "Oscar", "Archie", "Freddie", "Alfie", "Charlie", "Harry", "Max", "Toby", "Felix", "Hugo",
        "Louis", "Jude", "Seb", "Finn", "Rory", "Callum", "Lachlan", "Hamish", "Angus", "Ewan"
    },
    ["Nama Anak Perempuan"] = {
        "Siti", "Aisyah", "Fatimah", "Zahra", "Nabila", "Aulia", "Kirana", "Jasmine", "Clarissa", "Laras",
        "Tasya", "Ayu", "Putri", "Nadia", "Dina", "Rina", "Salsa", "Maya", "Citra", "Nisa",
        "Bella", "Dewi", "Fitri", "Hana", "Intan", "Laila", "Salma", "Anisa", "Dian", "Elsa",
        "Ratna", "Aliya", "Bunga", "Cantika", "Dinda", "Elina", "Fara", "Ghina", "Hesty", "Indah",
        "Julia", "Kayla", "Lina", "Mira", "Naila", "Olivia", "Priska", "Queen", "Riana", "Sarah",
        "Tiara", "Ulfa", "Vina", "Wulan", "Yasmin", "Zafira", "Zara", "Zaskia", "Zulfa", "Adinda",
        "Adelia", "Adriana", "Afifah", "Aida", "Aisha", "Alicia", "Alika", "Alina", "Alisa", "Almira",
        "Alya", "Alyssa", "Amalia", "Amara", "Amelia", "Amina", "Amira", "Ana", "Ananda", "Anastasia",
        "Andini", "Anggi", "Emma", "Sophia", "Mia", "Aria", "Chloe", "Zoe", "Hannah", "Charlotte",
        "Ava", "Isabella", "Evelyn", "Harper", "Luna", "Camila", "Elizabeth", "Eleanor", "Ella", "Abigail",
        "Sofia", "Scarlett", "Emily", "Penelope", "Layla", "Mila", "Nora", "Hazel", "Madison", "Ellie",
        "Lily", "Grace", "Violet", "Aurora", "Riley", "Willow", "Stella", "Victoria", "Leah", "Lucy",
        "Elena", "Naomi", "Ruby", "Alice", "Eva", "Claire", "Audrey", "Samantha", "Maria", "Serena",
        "Gianna", "Nova", "Genesis", "Emilia", "Kennedy", "Kinsley", "Delilah", "Ariana", "Allison", "Gabriella",
        "Madelyn", "Cora", "Autumn", "Nevaeh", "Valentina", "Sadie", "Piper", "Lydia", "Alexa", "Josephine",
        "Emery", "Adeline", "Paisley", "Ivy", "Everly", "Quinn", "Natalia", "Kylie", "Brielle", "Sophie",
        "Clara", "Vivian", "Reagan", "Mackenzie", "Madeline", "Peyton", "Rylee", "Hadley", "Melody", "Jade",
        "Eden", "Eliza", "Rose", "Daisy", "Iris", "Sienna", "Freya", "Phoebe", "Florence", "Poppy",
        "Matilda", "Rosie", "Millie", "Evie", "Maisie", "Isla", "Esme", "Imogen", "Harriet", "Beatrice",
        "Eloise", "Genevieve", "Margot", "Gemma", "Tessa", "Vera", "Celine", "Celeste", "Camille", "Daphne"
    },
    ["Negara"] = {
        "Indonesia", "Malaysia", "Japan", "South Korea", "China", "India", "Thailand", "Singapore", "Philippines", "Vietnam",
        "United States", "United Kingdom", "France", "Germany", "Italy", "Spain", "Brazil", "Australia", "Canada", "Russia",
        "Turkey", "Egypt", "Saudi Arabia", "United Arab Emirates", "Pakistan", "Bangladesh", "Myanmar", "Cambodia", "Laos", "Brunei",
        "Timor-Leste", "Papua New Guinea", "New Zealand", "Mexico", "Argentina", "Colombia", "Peru", "Chile", "Switzerland", "Sweden",
        "Norway", "Denmark", "Finland", "Netherlands", "Belgium", "Austria", "Poland", "Greece", "Portugal", "Ukraine",
        "Iran", "Iraq", "Afghanistan", "Israel", "Jordan", "Lebanon", "Syria", "Kenya", "Nigeria", "South Africa",
        "Ethiopia", "Ghana", "Zimbabwe", "Zambia", "Uganda", "Tanzania", "Sudan", "Somalia", "Rwanda", "Niger",
        "Mozambique", "Mali", "Madagascar", "Liberia", "Ivory Coast", "Congo", "Cameroon", "Botswana", "Angola", "Algeria",
        "Iceland", "Luxembourg", "Monaco", "Vatican City", "Montenegro", "Serbia", "Moldova", "Belarus", "Kyrgyzstan", "Tajikistan",
        "Turkmenistan", "Azerbaijan", "Georgia", "Armenia", "Kazakhstan", "Mongolia", "North Korea", "Taiwan", "Maldives", "Bhutan",
        "Sri Lanka", "Nepal", "Venezuela", "Ecuador", "Bolivia", "Paraguay", "Uruguay", "Cuba", "Jamaica", "Panama",
        "Costa Rica", "Guatemala", "Morocco", "Tunisia", "Libya", "Namibia", "Senegal", "Ireland", "Qatar", "Kuwait",
        "Oman", "Yemen", "Croatia", "Hungary", "Romania", "Czech Republic", "Slovakia", "Bulgaria", "Slovenia", "Estonia",
        "Latvia", "Lithuania", "Albania", "Bosnia and Herzegovina", "North Macedonia", "Malta", "Cyprus", "Andorra", "San Marino", "Liechtenstein",
        "Bahamas", "Barbados", "Belize", "Dominica", "Dominican Republic", "El Salvador", "Grenada", "Haiti", "Honduras", "Nicaragua",
        "Saint Lucia", "Trinidad and Tobago", "Guyana", "Suriname", "Fiji", "Kiribati", "Marshall Islands", "Micronesia", "Nauru", "Palau",
        "Samoa", "Solomon Islands", "Tonga", "Tuvalu", "Vanuatu", "Bahrain", "Uzbekistan", "Benin", "Burkina Faso", "Burundi",
        "Cape Verde", "Central African Republic", "Chad", "Comoros", "Djibouti", "Equatorial Guinea", "Eritrea", "Eswatini", "Gabon", "Gambia",
        "Guinea", "Guinea-Bissau", "Lesotho", "Malawi", "Mauritania", "Mauritius", "Sao Tome and Principe", "Seychelles", "Sierra Leone", "South Sudan"
    
        "Head", "Hair", "Forehead", "Eyebrow", "Eye", "Nose", "Ear", "Cheek", "Lip", "Mouth"
    },
    ["Olahraga"] = {
        "Soccer", "Basketball", "Volleyball", "Badminton", "Tennis", "Swimming", "Running", "Boxing", "Chess", "Golf",
        "Archery", "Gymnastics", "Cycling", "Skiing", "Hockey", "Rugby", "Karate", "Taekwondo", "Judo", "Futsal",
        "Rowing", "Table Tennis", "Long Jump", "Relay Race", "Weightlifting", "Water Polo", "Billiards", "Surfing", "Canoeing", "Handball",
        "Triathlon", "Marathon", "Sprinting", "High Jump", "Javelin Throw", "Discus Throw", "Shot Put", "Rock Climbing", "BMX", "Skateboarding",
        "Diving", "Equestrian", "Fencing", "Wrestling", "Kickboxing", "Mixed Martial Arts", "Squash", "Sepak Takraw", "Polo", "Ice Skating",
        "Ice Hockey", "Windsurfing", "Auto Racing", "Formula 1", "MotoGP", "Rallying", "Motocross", "Cricket", "Baseball", "Softball",
        "Ping Pong", "Athletics", "Hurdles", "Pole Vault", "Hammer Throw", "Kung Fu", "Shooting", "Mountain Biking", "Sailing", "Snowboarding",
        "Decathlon", "Powerlifting", "Bodybuilding", "CrossFit", "Horse Racing", "Bowling", "Snooker", "Esports", "Sumo", "Parkour",
        "Floor Exercise", "Rhythmic Gymnastics", "Aerobics", "Yoga", "Pilates", "American Football", "Australian Rules Football", "Lacrosse", "Field Hockey", "Netball",
        "Dodgeball", "Ultimate Frisbee", "Disc Golf", "Racquetball", "Pickleball", "Padel", "Beach Volleyball", "Synchronized Swimming", "Kayaking", "Rafting",
        "Paddleboarding", "Kitesurfing", "Wakeboarding", "Water Skiing", "Bobsleigh", "Luge", "Skeleton", "Curling", "Speed Skating", "Figure Skating",
        "Cross-Country Skiing", "Biathlon", "Ski Jumping", "Freestyle Skiing", "Muay Thai", "Jiu-Jitsu", "Brazilian Jiu-Jitsu", "Aikido", "Kendo", "Capoeira",
        "Krav Maga", "Sambo", "Greco-Roman Wrestling", "Freestyle Wrestling", "NASCAR", "IndyCar", "Karting", "Drifting", "Drag Racing", "Superbike Racing",
        "Track Cycling", "Road Cycling", "Cyclocross", "Triple Jump", "Racewalking", "Steeplechase", "Heptathlon", "Pentathlon", "Modern Pentathlon", "Darts",
        "Croquet", "Bocce", "Lawn Bowls", "Arm Wrestling", "Tug of War", "Cheerleading", "DanceSport", "Breakdancing", "Bouldering"
    
        "Macet", "Ban Kempes", "Ketiduran", "Alarm Tidak Berbunyi", "Ketinggalan Bus", "Hujan Deras", "Lupa Barang", "Sakit Perut", "Tidak Bisa Parkir", "Kunci Ketinggalan", "HP Mati", "GPS Salah Arah", "Kecelakaan di Jalan", "Antrian Panjang", "Lift Rusak", "Ketinggalan Kereta", "Bensin Habis", "Mogok di Jalan", "Salah Rute", "Kucing Kabur", "Harus Balik ke Rumah", "Terlambat Bangun", "Baju Belum Kering", "Lupa Ada Acara", "Sinyal Merah Terus", "Hewan Menyebrang Jalan", "Jalan Ditutup", "Demonstrasi", "Banjir", "Kabut Tebal", "Sepatu Putus", "Rambut Basah", "Makanan Tumpah ke Baju", "Bertemu Teman Lama", "Antrian ATM Panjang", "Warung Tutup", "Salah Ambil Jalan", "Terlalu Lama di Toilet", "Handphone Hilang", "Harus Jemput Seseorang", "Walking", "Jogging", "Jumping", "Hopping", "Skipping", "Leaping", "Crawling", "Creeping", "Climbing", "Floating", "Flying"
    },
    ["Pahlawan Super dan Penjahat"] = {
        "Spider-Man", "Batman", "Superman", "Iron Man", "Thor", "Captain America", "Wonder Woman", "Hulk", "Black Widow", "Doctor Strange",
        "Joker", "Thanos", "Loki", "Magneto", "Venom", "Green Goblin", "Scarlet Witch", "Harley Quinn", "Lex Luthor", "Darkseid",
        "Ultron", "Wolverine", "Ant-Man", "Hawkeye", "Vision", "Penguin", "Riddler", "The Flash", "Aquaman", "Catwoman",
        "Black Panther", "Captain Marvel", "Shazam", "Green Lantern", "Green Arrow", "Nightwing", "Robin", "Deadpool", "Daredevil", "Punisher",
        "Ghost Rider", "Silver Surfer", "Galactus", "Doctor Doom", "Carnage", "Electro", "Vulture", "Mysterio", "Sandman", "Doctor Octopus",
        "Professor X", "Storm", "Cyclops", "Jean Grey", "Beast", "Iceman", "Colossus", "Gambit", "Rogue", "Mystique",
        "Sabretooth", "Juggernaut", "Apocalypse", "Cable", "Psylocke", "Wasp", "Star-Lord", "Gamora", "Drax", "Rocket Raccoon",
        "Groot", "Nightcrawler", "Cyborg", "Supergirl", "Batgirl", "Red Hood", "Two-Face", "Scarecrow", "Bane", "Poison Ivy",
        "Mr. Freeze", "Deathstroke", "Brainiac", "General Zod", "Doomsday", "Reverse-Flash", "Sinestro", "Black Adam", "Lizard", "Kingpin",
        "Bullseye", "Red Skull", "Hela", "Gorr", "Kang the Conqueror", "Luke Cage", "Iron Fist", "Jessica Jones", "Moon Knight", "Blade",
        "Hawkgirl", "Hawkman", "Martian Manhunter", "Zatanna", "John Constantine", "Raven", "Starfire", "Beast Boy", "Blue Beetle", "Booster Gold",
        "Plastic Man", "The Atom", "Firestorm", "Black Canary", "Huntress", "Batwoman", "Oracle", "Commissioner Gordon", "Alfred Pennyworth", "Ra's al Ghul",
        "Talia al Ghul", "Clayface", "Killer Croc", "Man-Bat", "Mad Hatter", "Hugo Strange", "Black Mask", "Hush", "Court of Owls", "Solomon Grundy",
        "Bizarro", "Metallo", "Parasite", "Steppenwolf", "Ares", "Cheetah", "Circe", "Black Manta", "Ocean Master", "Captain Cold",
        "Heat Wave", "Gorilla Grodd", "Zoom", "Savitar", "Mister Fantastic", "Invisible Woman", "Human Torch", "The Thing", "Annihilus", "Super-Skrull",
        "Mole Man", "Namor", "Falcon", "Winter Soldier", "War Machine", "Quicksilver", "Nick Fury", "Maria Hill", "Phil Coulson", "Shang-Chi",
        "Mandarin", "Ms. Marvel", "She-Hulk", "Abomination", "The Leader", "Red Hulk", "Modok", "Taskmaster", "Baron Zemo", "Crossbones",
        "Killmonger", "Ulysses Klaue", "Mantis", "Nebula", "Yondu", "Ronan the Accuser", "Ego", "Dormammu", "Baron Mordo", "Mephisto",
        "Black Cat", "Kraven the Hunter", "Rhino", "Scorpion", "Shocker", "Hobgoblin", "Morbius", "Miles Morales", "Spider-Gwen", "Invincible",
        "Omni-Man", "Homelander", "Billy Butcher", "Starlight", "Spawn", "Hellboy", "Rorschach", "Doctor Manhattan", "Ozymandias", "Peacemaker"
    },
    ["Pekerjaan"] = {
        "Doctor", "Nurse", "Teacher", "Pilot", "Chef", "Police Officer", "Farmer", "Fisherman", "Judge", "Designer",
        "Firefighter", "Photographer", "Pharmacist", "Dentist", "Accountant", "Lawyer", "Journalist", "Architect", "Engineer", "Programmer",
        "Train Driver", "Ship Captain", "Tailor", "Carpenter", "Cashier", "Security Guard", "Driver", "Flight Attendant", "Soldier", "Professor",
        "Psychologist", "Midwife", "Veterinarian", "Nutritionist", "Physiotherapist", "Surgeon", "Researcher", "Scientist", "Astronaut", "Athlete",
        "Coach", "Musician", "Actor", "Director", "Writer", "Reporter", "Barista", "Food Critic", "Fitness Trainer", "Content Creator",
        "Streamer", "YouTuber", "Digital Marketer", "Composer", "Music Producer", "DJ", "Actress", "Mechanic", "Banker", "Manager",
        "CEO", "Secretary", "Receptionist", "Editor", "Poet", "Artist", "Painter", "Sculptor", "Graphic Designer", "Fashion Designer",
        "Singer", "Dancer", "Chemist", "Physicist", "Biologist", "Astronomer", "Geologist", "Archaeologist", "Historian", "Economist",
        "Therapist", "Plumber", "Electrician", "Welder", "Mason", "Janitor", "Gardener", "Barber", "Makeup Artist", "Baker",
        "Butcher", "Waiter", "Bartender", "Courier", "Sailor", "Captain", "Miner", "Librarian", "Software Developer", "Web Developer",
        "Data Scientist", "Data Analyst", "Cybersecurity Analyst", "Network Administrator", "IT Support", "Systems Engineer", "UX Designer", "Product Manager", "Project Manager", "Business Analyst",
        "Financial Advisor", "Investment Banker", "Stockbroker", "Auditor", "Tax Consultant", "Actuary", "Statistician", "Mathematician", "Civil Engineer", "Mechanical Engineer",
        "Electrical Engineer", "Chemical Engineer", "Aerospace Engineer", "Biomedical Engineer", "Environmental Engineer", "Industrial Engineer", "Surveyor", "Urban Planner", "Interior Designer", "Landscape Architect",
        "Construction Worker", "Roofer", "Glazier", "HVAC Technician", "Locksmith", "Blacksmith", "Jeweler", "Watchmaker", "Optometrist", "Ophthalmologist",
        "Cardiologist", "Pediatrician", "Dermatologist", "Neurologist", "Psychiatrist", "Anesthesiologist", "Radiologist", "Paramedic", "EMT", "Chiropractor",
        "Acupuncturist", "Dental Hygienist", "Optician", "Medical Assistant", "Lab Technician", "Phlebotomist", "Social Worker", "Counselor", "Translator", "Interpreter",
        "Linguist", "Anthropologist", "Sociologist", "Political Scientist", "Diplomat", "Ambassador", "Politician", "Mayor", "Governor", "Senator",
        "President", "Prime Minister", "Paralegal", "Notary", "Detective", "Private Investigator", "Forensic Scientist", "Criminologist", "Corrections Officer", "Border Patrol Agent",
        "Customs Officer", "Lifeguard", "Park Ranger", "Zookeeper", "Marine Biologist", "Zoologist", "Botanist", "Meteorologist", "Seismologist", "Oceanographer",
        "Ecologist", "Conservationist", "Florist", "Event Planner", "Travel Agent", "Tour Guide", "Real Estate Agent", "Insurance Agent", "Bank Teller"
    
        "Head"
    },
    ["Peralatan Olahraga"] = {
        "Soccer Ball", "Basketball", "Volleyball", "Boxing Gloves", "Badminton Racket", "Shuttlecock", "Tennis Racket", "Tennis Ball", "Golf Club", "Golf Ball",
        "Yoga Mat", "Dumbbell", "Barbell", "Treadmill", "Running Shoes", "Futsal Shoes", "Basketball Shoes", "Bike Helmet", "Bicycle", "Jump Rope",
        "Swimming Goggles", "Swim Cap", "Swimsuit", "Life Buoy", "Surfboard", "Skateboard", "Chessboard", "Ping Pong Ball", "Ping Pong Table", "Volleyball Net",
        "Goalpost", "Rugby Ball", "Roller Skates", "Bow", "Arrow", "Bowling Ball", "Knee Pads", "Elbow Pads", "Golf Glove", "Kettlebell",
        "Baseball Bat", "Hockey Stick", "Whistle", "Soccer Cleats", "Net", "Baseball", "Cricket Ball", "Squash Racket", "Paddle", "Ping Pong Paddle",
        "Snowboard", "Skis", "Ski Poles", "Ice Skates", "Punching Bag", "Mouthguard", "Shin Guards", "Snorkel", "Flippers", "Life Jacket",
        "Climbing Rope", "Gymnastics Mat", "Discus", "Javelin", "Shot Put", "Archery Target", "Golf Bag", "Stopwatch", "Scoreboard", "Corner Flag",
        "Football", "American Football", "Shoulder Pads", "Football Helmet", "Baseball Glove", "Catcher's Mitt", "Batting Helmet", "Home Plate", "Cricket Bat", "Wicket",
        "Stumps", "Bails", "Hockey Puck", "Goalie Mask", "Ice Hockey Stick", "Field Hockey Stick", "Lacrosse Stick", "Lacrosse Ball", "Tennis Net", "Sweatband",
        "Headband", "Wristband", "Golf Tee", "Ball Marker", "Divot Tool", "Bowling Pins", "Bowling Shoes", "Billiard Cue", "Chalk", "Cue Ball",
        "8-Ball", "Pool Table", "Dartboard", "Darts", "Frisbee", "Disc Golf Basket", "Pickleball Paddle", "Pickleball", "Padel Racket", "Table Tennis Net",
        "Balance Beam", "Pommel Horse", "Uneven Bars", "Parallel Bars", "Gymnastics Rings", "Vault", "Springboard", "Trampoline", "Hula Hoop", "Ribbon",
        "Medicine Ball", "Exercise Ball", "Stability Ball", "Foam Roller", "Resistance Band", "Pull-Up Bar", "Push-Up Bars", "Weight Plate", "Squat Rack", "Bench Press",
        "Rowing Machine", "Stationary Bike", "Elliptical", "Stair Climber", "Ab Wheel", "Agility Ladder", "Training Cones", "Hurdles", "Starting Block", "Baton",
        "Vaulting Pole", "Hammer", "Fencing Foil", "Epee", "Saber", "Fencing Mask", "Karate Belt", "Sparring Gear", "Headgear", "Speed Bag"
    
        "Macet", "Ban Kempes", "Ketiduran", "Alarm Tidak Berbunyi", "Ketinggalan Bus", "Hujan Deras", "Lupa Barang", "Sakit Perut", "Tidak Bisa Parkir", "Kunci Ketinggalan", "HP Mati", "GPS Salah Arah", "Kecelakaan di Jalan", "Antrian Panjang", "Lift Rusak", "Ketinggalan Kereta", "Bensin Habis", "Mogok di Jalan", "Salah Rute", "Kucing Kabur", "Harus Balik ke Rumah", "Terlambat Bangun", "Baju Belum Kering", "Lupa Ada Acara", "Sinyal Merah Terus", "Hewan Menyebrang Jalan", "Jalan Ditutup", "Demonstrasi", "Banjir", "Kabut Tebal", "Sepatu Putus", "Rambut Basah", "Makanan Tumpah ke Baju", "Bertemu Teman Lama", "Antrian ATM Panjang", "Warung Tutup", "Salah Ambil Jalan", "Terlalu Lama di Toilet", "Handphone Hilang", "Harus Jemput Seseorang", "Guitar", "Piano", "Violin", "Drums", "Flute", "Trumpet", "Harmonica", "Saxophone", "Kolintang", "Sasando"
    },
    ["Perlengkapan Sekolah"] = {
        "Pencil", "Pen", "Eraser", "Ruler", "Pencil Sharpener", "Marker", "Notebook", "Notepad", "Backpack", "Printer Paper",
        "Stapler", "Highlighter", "Whiteboard", "Chalk", "Crayons", "Glue Stick", "Tape", "Compass", "Calculator", "Correction Tape",
        "Pencil Case", "Colored Pencils", "Scissors", "Sketchbook", "Staples", "Folder", "Binder", "Envelope", "Poster Board", "Watercolor Paint",
        "Paintbrush", "Set Square", "Protractor", "Yardstick", "Globe", "Map", "Atlas", "Dictionary", "Encyclopedia", "Clipboard",
        "Whiteboard Eraser", "Mechanical Pencil", "Pencil Lead", "Textbook", "Workbook", "Class Schedule", "Report Card", "School Uniform", "School Tie", "School Cap",
        "School Shoes", "Socks", "Lunch Box", "Water Bottle", "Thermos", "Paper Clips", "Rubber Band", "Hole Punch", "Bookmark", "Student ID",
        "Name Tag", "Stickers", "Stamp", "Ink", "Magnifying Glass", "Microscope", "Lab Coat", "Safety Goggles", "Origami Paper", "Index Cards",
        "Loose-Leaf Paper", "Graph Paper", "Construction Paper", "Cardstock", "Fountain Pen", "Ballpoint Pen", "Gel Pen", "Felt-Tip Pen", "Dry Erase Marker", "Permanent Marker",
        "Chalkboard", "Chalkboard Eraser", "Pencil Grip", "Liquid Glue", "White Glue", "Masking Tape", "Scotch Tape", "Double-Sided Tape", "Binder Clips", "Pushpins",
        "Thumbtacks", "Dividers", "Sheet Protectors", "File Folder", "Expanding File", "Planner", "Agenda", "Assignment Book", "Thesaurus", "Periodic Table",
        "Abacus", "Slide Rule", "Scientific Calculator", "Graphing Calculator", "Flashcards", "Test Tube", "Beaker", "Petri Dish", "Bunsen Burner", "Dissection Kit",
        "Acrylic Paint", "Tempera Paint", "Oil Pastels", "Chalk Pastels", "Charcoal Pencils", "Palette", "Easel", "Canvas", "Modeling Clay", "Play-Doh",
        "Yarn", "Pipe Cleaners", "Popsicle Sticks", "Googly Eyes", "Glitter", "Sequins", "Gym Bag", "Gym Uniform", "Sneakers", "Padlock",
        "Combination Lock", "Locker Mirror", "Locker Shelf", "Hand Sanitizer", "Tissues", "Wet Wipes", "Band-Aids", "Umbrella", "Raincoat", "USB Flash Drive"
    
        "Rice", "Cooking Oil", "Sugar", "Salt", "Flour", "Eggs", "Milk", "Bread", "Butter", "Cheese", "Yogurt", "Cereal", "Oatmeal", "Pasta", "Noodles", "Instant Noodles", "Canned Tuna", "Canned Soup", "Canned Beans", "Tomato Sauce", "Ketchup", "Mayonnaise", "Mustard", "Soy Sauce", "Vinegar", "Olive Oil", "Coffee", "Tea", "Juice", "Soda", "Bottled Water", "Chips", "Cookies", "Crackers", "Chocolate", "Candy", "Ice Cream", "Frozen Pizza", "Frozen Vegetables", "Chicken", "Beef", "Pork", "Fish", "Shrimp", "Sausage", "Bacon", "Ham", "Tofu", "Tempeh", "Apples", "Bananas", "Oranges", "Grapes", "Strawberries", "Watermelon", "Tomatoes", "Potatoes", "Onions", "Garlic", "Carrots"
    },
    ["Permata, Batu, dan Logam"] = {
        "Diamond", "Gold", "Silver", "Copper", "Iron", "Platinum", "Sapphire", "Ruby", "Emerald", "Jade",
        "Pearl", "Agate", "Opal", "Brass", "Bronze", "Aluminum", "Amethyst", "Turquoise", "Marble", "Granite",
        "Tin", "Zinc", "Nickel", "Titanium", "Steel", "Limestone", "Pumice", "Sandstone", "Obsidian", "Basalt",
        "Onyx", "Jasper", "Topaz", "Zircon", "Moonstone", "Malachite", "Lapis Lazuli", "Mercury", "Lithium", "Cobalt",
        "Manganese", "Chromium", "Tungsten", "Quartz", "Coal", "River Stone", "Coral", "Gravel", "Cat's Eye", "Lead",
        "Uranium", "Plutonium", "Sodium", "Potassium", "Calcium", "Silicon", "Magnesium", "Stainless Steel", "Cast Iron", "White Gold",
        "Pure Gold", "Iron Ore", "Garnet", "Aquamarine", "Peridot", "Tourmaline", "Citrine", "Tanzanite", "Alexandrite", "Spinel",
        "Morganite", "Kunzite", "Beryl", "Chrysoberyl", "Sunstone", "Labradorite", "Amazonite", "Sodalite", "Rhodonite", "Rhodochrosite",
        "Chrysocolla", "Azurite", "Carnelian", "Chalcedony", "Bloodstone", "Heliotrope", "Sardonyx", "Tiger's Eye", "Hawk's Eye", "Smoky Quartz",
        "Rose Quartz", "Milky Quartz", "Ametrine", "Howlite", "Magnesite", "Serpentine", "Nephrite", "Jadeite", "Amber", "Jet",
        "Ivory", "Mother of Pearl", "Slate", "Shale", "Gneiss", "Schist", "Quartzite", "Travertine", "Alabaster", "Soapstone",
        "Flint", "Chert", "Chalk", "Gypsum", "Calcite", "Dolomite", "Feldspar", "Mica", "Pyrite", "Fool's Gold",
        "Galena", "Hematite", "Magnetite", "Bauxite", "Cinnabar", "Palladium", "Rhodium", "Iridium", "Osmium", "Ruthenium",
        "Pewter", "Sterling Silver", "Rose Gold", "Electrum", "Damascus Steel", "Carbon Steel", "Galvanized Steel", "Wrought Iron", "Pig Iron", "Beryllium",
        "Boron", "Strontium", "Barium", "Radium", "Thorium", "Neodymium", "Cerium", "Lanthanum", "Gallium", "Indium",
        "Bismuth", "Antimony", "Tellurium", "Selenium", "Arsenic", "Germanium", "Cadmium", "Vanadium", "Molybdenum", "Zirconium"
    
        "Gold Bar", "Luxury Watch", "Sports Car", "Yacht", "Private Jet", "Helicopter", "Private Island", "Penthouse", "Luxury Villa", "Rare Painting", "Rolex Watch", "Hermes Bag", "Louis Vuitton Bag", "Designer Shoes", "Gold Jewelry", "Diamond Necklace", "Diamond Ring", "Diamond Bracelet", "Lamborghini", "Ferrari", "Bugatti", "Rolls-Royce", "Cruise Ship", "Palace", "Mansion", "Art Collection", "Vintage Wine", "Caviar", "Truffle", "Persian Rug", "Grand Piano", "Crystal", "Fine China", "Meteorite", "Luxury Perfume", "Chanel Bag", "Dior Bag", "Prada Bag", "Gucci Bag", "Patek Philippe Watch"
    },
    ["Restoran Cepat Saji"] = {
        "McDonald's", "KFC", "Burger King", "Pizza Hut", "Domino's Pizza", "Subway", "A&W", "Wendy's", "Popeyes", "Jollibee",
        "Taco Bell", "Wingstop", "Dairy Queen", "Texas Chicken", "Carl's Jr.", "Shake Shack", "Five Guys", "Hardee's", "Panda Express", "Yoshinoya",
        "Starbucks", "Chatime", "Gong Cha", "Tiger Sugar", "Xing Fu Tang", "Ichiran Ramen", "Sukiya", "Matsuya", "Lotteria", "MOS Burger",
        "Mister Donut", "Krispy Kreme", "Baskin-Robbins", "Cold Stone Creamery", "OldTown White Coffee", "Marrybrown", "Secret Recipe", "Nando's", "Kenny Rogers Roasters", "Chipotle",
        "Chick-fil-A", "In-N-Out Burger", "Sonic Drive-In", "Arby's", "Jack in the Box", "White Castle", "Jimmy John's", "Panera Bread", "Little Caesars", "Papa John's",
        "Raising Cane's", "Dunkin'", "Tim Hortons", "Cinnabon", "Auntie Anne's", "Greggs", "Sbarro", "Whataburger", "Culver's", "Zaxby's",
        "Bojangles", "Church's Chicken", "El Pollo Loco", "Del Taco", "Qdoba", "Moe's Southwest Grill", "Baja Fresh", "Rubio's", "Jersey Mike's", "Firehouse Subs",
        "Potbelly", "Quiznos", "Which Wich", "Blaze Pizza", "MOD Pizza", "Pieology", "Papa Murphy's", "Marco's Pizza", "Hungry Howie's", "Cici's Pizza",
        "Smashburger", "Steak 'n Shake", "Checkers", "Rally's", "Krystal", "Fatburger", "Habit Burger Grill", "Freddy's", "Portillo's", "Wienerschnitzel",
        "Nathan's Famous", "Hot Dog on a Stick", "Long John Silver's", "Captain D's", "Red Lobster", "Applebee's", "Chili's", "TGI Fridays", "Olive Garden", "Outback Steakhouse",
        "Texas Roadhouse", "Cheesecake Factory", "Buffalo Wild Wings", "Hooters", "IHOP", "Denny's", "Waffle House", "Cracker Barrel", "Bob Evans", "Perkins",
        "Golden Corral", "Sweetgreen", "Cava", "Noodles & Company", "Boston Market", "Fazoli's", "Schlotzsky's", "McAlister's Deli", "Jason's Deli", "Einstein Bros. Bagels",
        "Bruegger's Bagels", "Jamba Juice", "Smoothie King", "Tropical Smoothie Cafe", "Orange Julius", "Cold Stone", "Marble Slab Creamery", "Carvel", "Rita's Italian Ice", "Menchie's",
        "Pinkberry", "Sweet Frog", "TCBY", "Yogurtland", "Boba Guys", "Kung Fu Tea", "CoCo Fresh Tea", "Sharetea", "The Alley", "Bonchon"
    
        "House", "Apartment", "Building", "School", "Hospital", "Shopping Mall", "Market", "Train Station", "Airport", "Harbor", "Church", "Mosque", "Temple", "Museum", "Library", "Hotel", "Restaurant", "Office", "Factory", "Warehouse", "Prison", "Palace", "Fortress", "Tower", "Bridge", "Tunnel", "Stadium", "Movie Theater", "Park", "Zoo", "University", "Laboratory", "Pharmacy", "Bank", "Police Station", "Fire Station", "City Hall", "Embassy", "Military Base", "Bus Terminal", "Traditional Market", "Supermarket", "Convenience Store", "Diner", "Cafe", "Salon", "Spa", "Gym", "Swimming Pool", "Sports Field", "Playground", "Botanical Garden", "City Forest", "Cemetery", "Eiffel Tower", "Leaning Tower of Pisa", "Great Wall of China", "Taj Mahal", "Pyramid", "Borobudur"
    },
    ["Rutinitas Pagi"] = {
        "Waking Up", "Washing Face", "Brushing Teeth", "Taking a Shower", "Eating Breakfast", "Drinking Coffee", "Drinking Tea", "Drinking Water", "Making the Bed", "Getting Dressed",
        "Putting on Shoes", "Praying", "Warming Up", "Morning Exercise", "Jogging", "Checking Phone", "Reading the News", "Checking the Weather", "Packing a Bag", "Going to Work",
        "Going to School", "Preparing Breakfast", "Putting on Uniform", "Combing Hair", "Opening the Window", "Saying Goodbye", "Turning on Lights", "Stretching", "Cooking", "Washing Dishes",
        "Sweeping", "Mopping", "Watering Plants", "Feeding Pets", "Reading the Newspaper", "Warming Up the Car", "Refueling", "Taking the Bus", "Taking the Train", "Jump Rope",
        "Push-Ups", "Sit-Ups", "Yoga", "Meditating", "Turning Off the Alarm", "Opening the Curtains", "Skincare", "Applying Deodorant", "Putting on Perfume", "Tying Shoelaces",
        "Putting on a Watch", "Grabbing Keys", "Grabbing Wallet", "Checking Messages", "Checking Emails", "Taking Vitamins", "Taking Medicine", "Brewing Coffee", "Making Tea", "Eating Bread",
        "Frying Eggs", "Eating Fruit", "Taking Out the Trash", "Locking the Door", "Fastening Seatbelt", "Walking to School", "Filling Water Bottle", "Putting on a Jacket", "Grabbing an Umbrella", "Smiling",
        "Snoozing Alarm", "Yawning", "Sitting Up", "Putting on Slippers", "Going to the Bathroom", "Flushing the Toilet", "Washing Hands", "Shaving", "Applying Moisturizer", "Applying Sunscreen",
        "Doing Makeup", "Blow-Drying Hair", "Styling Hair", "Ironing Clothes", "Choosing an Outfit", "Putting on Socks", "Putting on Glasses", "Putting in Contact Lenses", "Drinking Orange Juice", "Eating Cereal",
        "Making Toast", "Flipping Pancakes", "Making a Smoothie", "Packing Lunch", "Cleaning the Kitchen", "Wiping the Counter", "Checking the Calendar", "Making a To-Do List", "Listening to Music", "Listening to a Podcast",
        "Watching Morning TV", "Reading a Book", "Journaling", "Walking the Dog", "Cleaning the Litter Box", "Checking Traffic", "Starting the Engine", "Driving to Work", "Riding a Bike", "Commuting",
        "Greeting Coworkers", "Greeting Classmates", "Clocking In", "Opening Laptop", "Starting the Day", "Taking Deep Breaths", "Sun Salutation", "Drinking Warm Lemon Water", "Taking Probiotics", "Rinsing Mouth"
    
        "Taking a Bath", "Putting on Pajamas", "Turning Off Lights", "Setting an Alarm", "Charging Phone", "Drinking Warm Milk", "Drinking Herbal Tea", "Locking Doors", "Closing Curtains", "Closing Windows", "Turning on the Fan", "Turning on the Air Conditioner", "Fluffing Pillows", "Getting Under the Covers", "Listening to White Noise", "Writing a Diary", "Checking Tomorrow's Schedule", "Packing Bag for Tomorrow", "Choosing Clothes for Tomorrow", "Taking off Makeup", "Moisturizing", "Applying Lip Balm", "Applying Hand Cream", "Braiding Hair", "Putting on a Hair Bonnet", "Taking off Glasses", "Taking out Contact Lenses", "Taking off Jewelry", "Taking off Watch", "Flossing", "Using Mouthwash", "Washing Feet", "Using the Restroom", "Checking Social Media", "Watching YouTube", "Watching TV", "Watching a Movie", "Chatting with Family", "Saying Goodnight", "Kissing Goodnight", "Hugging a Pillow", "Cuddling a Stuffed Animal", "Cuddling Pets", "Letting the Dog Out", "Turning on Nightlight", "Lighting a Scented Candle", "Turning on Diffuser", "Spraying Lavender Mist", "Putting on Eye Mask", "Putting in Earplugs", "Turning on Humidifier", "Closing the Bedroom Door", "Checking the Thermostat", "Turning off the TV", "Turning off the Computer", "Dimming the Lights", "Deep Breathing", "Progressive Muscle Relaxation", "Counting Sheep", "Daydreaming", "Reflecting on the Day", "Practicing Gratitude", "Closing Eyes", "Macet", "Ban Kempes", "Ketiduran", "Alarm Tidak Berbunyi", "Ketinggalan Bus", "Hujan Deras", "Lupa Barang", "Sakit Perut", "Tidak Bisa Parkir", "Kunci Ketinggalan", "HP Mati", "GPS Salah Arah", "Kecelakaan di Jalan", "Antrian Panjang", "Lift Rusak", "Ketinggalan Kereta", "Bensin Habis"
    },
    ["Senjata"] = {
        "Sword", "Spear", "Bow and Arrow", "Dagger", "Pistol", "Rifle", "Axe", "Arrow", "Machete", "Katana",
        "Shield", "Landmine", "Grenade", "Boomerang", "Nunchucks", "Battle Axe", "Whip", "Wooden Sword", "Machine Gun", "Nuclear Weapon",
        "Bomb", "Missile", "Torpedo", "Cannon", "Artillery", "Bazooka", "Sniper Rifle", "Shotgun", "Water Gun", "Sickle",
        "Club", "Crossbow", "Slingshot", "Scythe", "Knife", "Pocket Knife", "Throwing Spear", "Harpoon", "Baton", "Staff",
        "Sai", "Kunai", "Shuriken", "Chain", "Revolver", "Assault Rifle", "Air Rifle", "Mortar", "Rocket Launcher", "Smoke Grenade",
        "Dynamite", "C4", "Laser Gun", "Lightsaber", "Taser", "Pepper Spray", "Catapult", "Net", "Mace", "Morning Star",
        "Flail", "War Hammer", "Halberd", "Pike", "Lance", "Trident", "Rapier", "Saber", "Scimitar", "Cutlass",
        "Broadsword", "Longsword", "Greatsword", "Claymore", "Gladius", "Kukri", "Bowie Knife", "Switchblade", "Bayonet", "Stiletto",
        "Tomahawk", "Hatchet", "Brass Knuckles", "Bo Staff", "Tonfa", "Kama", "Kusarigama", "Blowgun", "Dart", "Poison Dart",
        "Bolas", "Javelin", "Atlatl", "Trebuchet", "Ballista", "Battering Ram", "Musket", "Flintlock", "Blunderbuss", "Submachine Gun",
        "Carbine", "Marksman Rifle", "Anti-Materiel Rifle", "Gatling Gun", "Minigun", "Flamethrower", "Grenade Launcher", "Railgun", "Coilgun", "Plasma Rifle",
        "Phaser", "Blaster", "Ray Gun", "EMP", "Flashbang", "Tear Gas", "Molotov Cocktail", "Pipe Bomb", "Time Bomb", "Cluster Bomb",
        "Atomic Bomb", "Hydrogen Bomb", "ICBM", "Cruise Missile", "Guided Missile", "Depth Charge", "Sea Mine", "Anti-Aircraft Gun", "Howitzer", "Tank Gun"
    
        "Head", "Hair", "Forehead", "Eyebrow", "Eye", "Nose", "Ear", "Cheek", "Lip", "Mouth", "Tooth", "Tongue", "Chin", "Neck", "Shoulder", "Chest", "Stomach", "Waist", "Hip", "Back", "Arm", "Elbow", "Wrist", "Hand", "Palm", "Finger", "Nail", "Thigh", "Knee", "Calf", "Ankle", "Foot", "Sole", "Toe", "Heel", "Eyelash", "Nose Hair", "Adam's Apple", "Rib", "Spine", "Buttocks", "Armpit", "Pulse", "Blood Vessel", "Skin", "Muscle", "Bone", "Joint", "Skull", "Brain", "Bone Marrow", "Nerve", "Heart", "Lung", "Liver", "Gallbladder", "Pancreas", "Spleen", "Kidney", "Bladder", "Large Intestine", "Small Intestine", "Appendix", "Esophagus", "Thyroid", "Tonsil", "Throat", "Tendon", "Ligament", "Eyelid"
    },
    ["Serangga"] = {
        "Butterfly", "Bee", "Ant", "Mosquito", "Fly", "Cockroach", "Grasshopper", "Dragonfly", "Beetle", "Caterpillar",
        "Termite", "Wasp", "Flea", "Moth", "Ladybug", "Flying Termite", "Praying Mantis", "Damselfly", "Rhinoceros Beetle", "Weaver Ant",
        "Red Ant", "Black Ant", "Honeybee", "Bedbug", "Woolly Bear Caterpillar", "Cricket", "Aphid", "Dung Beetle", "Stink Bug", "Cicada",
        "Head Louse", "Mite", "Planthopper", "Borer", "Coconut Beetle", "Fruit Fly", "Firefly", "Leaf Insect", "Stick Insect", "Stag Beetle",
        "Hercules Beetle", "Golden Tortoise Beetle", "Water Beetle", "Housefly", "Maggot", "Cocoon", "Fire Ant", "Antlion", "Silverfish", "Horsefly",
        "Silkworm", "Monarch Butterfly", "Swallowtail Butterfly", "Blue Morpho", "Atlas Moth", "Luna Moth", "Hawk Moth", "Bumblebee", "Carpenter Bee", "Killer Bee",
        "Hornet", "Asian Giant Hornet", "Yellowjacket", "Mud Dauber", "Paper Wasp", "Carpenter Ant", "Bullet Ant", "Army Ant", "Leafcutter Ant", "Pharaoh Ant",
        "Locust", "Katydid", "Mole Cricket", "Camel Cricket", "Jerusalem Cricket", "June Bug", "Japanese Beetle", "Colorado Potato Beetle", "Boll Weevil", "Weevil",
        "Click Beetle", "Tiger Beetle", "Ground Beetle", "Blister Beetle", "Scarab Beetle", "Goliath Beetle", "Jewel Beetle", "Ladybird", "Lightning Bug", "Glowworm",
        "Mayfly", "Stonefly", "Caddisfly", "Dobsonfly", "Lacewing", "Earwig", "Walking Stick", "Giant Water Bug", "Water Strider", "Backswimmer",
        "Water Boatman", "Assassin Bug", "Kissing Bug", "Wheel Bug", "Boxelder Bug", "Shield Bug", "Chinch Bug", "Spittlebug", "Treehopper", "Leafhopper",
        "Whitefly", "Mealybug", "Scale Insect", "Thrips", "Springtail", "Bristletail", "Booklice", "Barklice", "Botfly", "Tsetse Fly",
        "Black Fly", "Sandfly", "Crane Fly", "Hoverfly", "Robber Fly", "Blowfly", "Green Bottle Fly", "Blue Bottle Fly", "Gnat", "Midge",
        "No-See-Um", "Chigger", "Chrysalis", "Pupa", "Larva", "Nymph", "Grub", "Mealworm", "Waxworm", "Superworm"
    
        "Table", "Chair", "Wardrobe", "Bed", "Bench", "Sofa", "Tripod", "Ladder", "Dog", "Cat", "Cow", "Horse", "Chicken", "Duck", "Goose", "Turkey", "Penguin", "Ostrich", "Spider", "Centipede", "Millipede", "Crab", "Shrimp", "Lobster", "Starfish", "Octopus", "Squid", "Scorpion", "Human", "Elephant", "Giraffe", "Lion", "Tiger", "Bear", "Monkey", "Gorilla", "Kangaroo", "Rabbit", "Mouse", "Goat", "Sheep", "Pig", "Deer", "Zebra", "Rhinoceros", "Hippopotamus", "Crocodile", "Tortoise", "Sea Turtle", "Lizard", "Komodo Dragon", "Frog", "Bird", "Eagle", "Pigeon", "Flamingo", "Stork", "Dining Table", "Study Desk", "Stool"
    },
    ["Tempat di Alam"] = {
        "Forest", "Mountain", "Beach", "River", "Lake", "Desert", "Valley", "Cave", "Island", "Swamp",
        "Hill", "Sea", "Ocean", "Cliff", "Canyon", "Estuary", "Bay", "Strait", "Savanna", "Grassland",
        "Rainforest", "Mangrove Forest", "Waterfall", "Volcanic Crater", "Sand Desert", "Snowfield", "Polar Region", "Tundra", "Taiga", "Steppe",
        "Fjord", "Delta", "Lagoon", "Atoll", "Coral Reef", "Ocean Trench", "Archipelago", "Peninsula", "Plateau", "Lowland",
        "Hills", "Mountain Range", "Oasis", "Peat Swamp", "Underwater Cave", "Glacier", "Volcano", "Summit", "Ridge", "Plain",
        "Jungle", "Pine Forest", "Bamboo Forest", "Sand Dune", "Coast", "Cape", "Pond", "Stream", "Rapids", "Gorge",
        "Hot Spring", "Geyser", "Crater", "Iceberg", "Salt Flat", "Tide Pool", "Wilderness", "Horizon", "Rice Field", "Meadow",
        "Prairie", "Moor", "Heath", "Bog", "Marsh", "Wetland", "Bayou", "Creek", "Brook", "Tributary",
        "Riverbank", "Riverbed", "Sandbar", "Shoal", "Reef", "Cove", "Inlet", "Sound", "Channel", "Gulf",
        "Open Ocean", "Deep Sea", "Abyss", "Ice Sheet", "Ice Cap", "Permafrost", "Alpine Tundra", "Cloud Forest", "Deciduous Forest", "Coniferous Forest",
        "Redwood Forest", "Kelp Forest", "Chaparral", "Scrubland", "Outback", "Badlands", "Mesa", "Butte", "Escarpment", "Ravine",
        "Chasm", "Sinkhole", "Cavern", "Grotto", "Cenote", "Lava Tube", "Caldera", "Fumarole", "Mud Pot", "Thermal Pool",
        "Sea Stack", "Sea Arch", "Headland", "Promontory", "Isthmus", "Sandspit", "Barrier Island", "Volcanic Island", "Key", "Cay",
        "Moraine", "Cirque", "Crevasse", "Ice Cave", "Snowbank", "Drift", "Clearing", "Glade", "Grove", "Woodland"
    
        "Roller Coaster", "Ferris Wheel", "Merry-Go-Round", "Bumper Car", "Wahana Air", "Rumah Hantu", "Terowongan Cinta", "Drop Tower", "Viking", "Kora-Kora", "Flying Fox", "Trampolin", "Balon Udara", "Kereta Mini", "Peta Taman", "Antrian Panjang", "Tiket Masuk", "Penjual Balon", "Cotton Candy", "Popcorn", "Hot Dog", "Suvenir", "Foto Booth", "Karakter Maskot", "Pertunjukan Air Mancur", "Atraksi Sirkus", "Parade", "Kembang Api", "Lampu Warna-Warni", "Musik Keras", "Anak Kecil Menangis", "Grup Keluarga", "Topi Lucu", "Kaca Mata Hitam", "Sepatu Nyaman", "Loker Penitipan", "Peta Lokasi", "Toilet Umum", "Tempat Makan", "Toko Suvenir", "Polar Bear", "Penguin", "Emperor Penguin", "King Penguin", "Adelie Penguin", "Arctic Fox", "Arctic Hare", "Arctic Wolf", "Snowy Owl", "Walrus", "Seal", "Harp Seal", "Weddell Seal", "Leopard Seal", "Elephant Seal", "Ringed Seal", "Bearded Seal", "Sea Lion", "Narwhal", "Beluga Whale"
    },
    ["Benda di Alam"] = {
        "Rock", "Soil", "Sand", "Water", "Mud", "Gravel", "Coral", "Moss", "Dry Leaf", "Twig",
        "Wood", "Root", "Seed", "Wildflower", "Grass", "Reeds", "Fern", "Mushroom", "Thorn", "Tree Bark",
        "Bird's Nest", "Anthill", "Beehive", "Bird Egg", "Feather", "Snail Shell", "Seashell", "River Stone", "Beach Sand", "Sea Rock",
        "Seaweed", "Driftwood", "Lily Pad", "Clay", "Obsidian", "Crystal", "Fossil", "Meteorite", "Ice", "Snow",
        "Dew", "Frost", "Fog", "Dust", "Boulder", "Granite", "Marble", "Limestone", "Mineral", "Quartz Crystal",
        "Leaf", "Wild Berry", "Tree Sap", "Pollen", "Mistletoe", "Algae", "Volcanic Ash", "Sulfur", "Flint", "Sandstone",
        "Stalactite", "Stalagmite", "Pearl", "Coal", "Waterfall", "Cloud", "Pumice", "Pebble", "Cobblestone", "Slate",
        "Shale", "Basalt", "Lava Rock", "Magma", "Lava", "Silt", "Loam", "Peat", "Humus", "Compost",
        "Acorn", "Pinecone", "Chestnut", "Walnut", "Dandelion Seed", "Maple Seed", "Spore", "Lichen", "Fungus", "Toadstool",
        "Truffle", "Kelp", "Pond Scum", "Duckweed", "Cattail", "Bamboo", "Vine", "Ivy", "Bracken", "Heather",
        "Tumbleweed", "Cactus Spine", "Rosehip", "Gourd", "Log", "Stump", "Branch", "Bough", "Hollow Log", "Resin",
        "Amber", "Nectar", "Honeycomb", "Spiderweb", "Cocoon", "Chrysalis", "Eggshell", "Bone", "Antler", "Horn",
        "Tusk", "Shark Tooth", "Snake Skin", "Porcupine Quill", "Turtle Shell", "Crab Shell", "Starfish", "Sand Dollar", "Sea Glass", "Icicle",
        "Snowflake", "Hailstone", "Raindrop", "Puddle", "Stream", "Spring Water", "Salt", "Sea Salt", "Geode", "Gold Nugget"
    
        "Shirt", "Pants", "Underwear", "Socks", "Shoes", "Sandals", "Towel", "Soap", "Shampoo", "Toothbrush", "Toothpaste", "Perfume", "Deodorant", "Cosmetics", "Glasses", "Book", "Laptop", "Charger", "USB Cable", "Power Adapter", "Umbrella", "Jacket", "Hat", "Scarf", "Wallet", "Passport", "Ticket", "Medicine", "Band-Aid", "Nail Clippers", "Comb", "Pocket Mirror", "Sanitary Pad", "Sunscreen", "Lotion", "Face Cream", "Face Mask", "Earphones", "Power Bank", "Camera", "Memory Card", "Pajamas", "Hotel Slippers", "Tissues", "Plastic Bag", "Padlock", "Luggage Tag", "Neck Pillow", "Eye Mask", "Dress Shirt", "T-Shirt", "Trousers", "Shorts", "Skirt", "Dress", "Raincoat", "Gloves", "Sneakers", "Flip-Flops", "Blanket"
    },
        ["Warna"] = {
        "Red", "Blue", "Yellow", "Green", "Black", "White", "Orange", "Purple", "Brown", "Gray",
        "Gold", "Silver", "Pink", "Light Blue", "Dark Blue", "Light Green", "Dark Green", "Dark Red", "Bright Yellow", "Dark Gray",
        "Off-White", "Teal", "Sky Blue", "Turquoise", "Magenta", "Cyan", "Violet", "Indigo", "Maroon", "Cream",
        "Lavender", "Salmon", "Coral", "Aqua", "Lime", "Olive", "Navy", "Burgundy", "Beige", "Khaki",
        "Ivory", "Mustard", "Amber", "Mint Green", "Moss Green", "Forest Green", "Brick Red", "Rose", "Dark Brown", "Light Brown",
        "Golden Yellow", "Light Purple", "Dark Purple", "Bronze", "Copper", "Rust", "Sand", "Vanilla", "Snow White", "Clear",
        "Transparent", "Jet Black", "Pure White", "Crimson", "Scarlet", "Ruby", "Vermilion", "Carmine", "Cherry", "Rosewood",
        "Blush", "Fuchsia", "Hot Pink", "Pastel Pink", "Bubblegum Pink", "Peach", "Apricot", "Tangerine", "Mandarin", "Burnt Orange",
        "Terracotta", "Ochre", "Saffron", "Lemon Yellow", "Canary Yellow", "Chartreuse", "Emerald", "Jade", "Sage", "Seafoam",
        "Pine Green", "Hunter Green", "Kelly Green", "Neon Green", "Pastel Green", "Cerulean", "Azure", "Cobalt", "Royal Blue", "Baby Blue",
        "Powder Blue", "Steel Blue", "Slate Blue", "Midnight Blue", "Electric Blue", "Periwinkle", "Lilac", "Mauve", "Plum", "Orchid",
        "Amethyst", "Eggplant", "Aubergine", "Mulberry", "Chocolate", "Coffee", "Mocha", "Caramel", "Tan", "Taupe",
        "Mahogany", "Chestnut", "Umber", "Sienna", "Sepia", "Charcoal", "Slate", "Ash", "Pewter", "Platinum",
        "Pearl", "Champagne", "Alabaster", "Eggshell", "Ecru", "Onyx", "Obsidian", "Ebony", "Sable", "Raven"
    
        "Head", "Hair", "Forehead", "Eyebrow", "Eye", "Nose", "Ear", "Cheek", "Lip", "Mouth", "Tooth", "Tongue", "Chin", "Neck", "Shoulder", "Chest", "Stomach", "Waist", "Hip", "Back", "Arm", "Elbow", "Wrist", "Hand", "Palm", "Finger", "Nail", "Thigh", "Knee", "Calf", "Ankle", "Foot", "Sole", "Toe", "Heel", "Eyelash", "Nose Hair", "Adam's Apple", "Rib", "Spine", "Buttocks", "Armpit", "Pulse", "Blood Vessel", "Skin", "Muscle", "Bone", "Joint", "Skull", "Brain", "Bone Marrow", "Nerve", "Heart", "Lung", "Liver", "Gallbladder", "Pancreas", "Spleen", "Kidney", "Bladder"
    },
    ["Bangunan dan Tempat"] = {
        "House", "Apartment", "Building", "School", "Hospital", "Shopping Mall", "Market", "Train Station", "Airport", "Harbor",
        "Church", "Mosque", "Temple", "Museum", "Library", "Hotel", "Restaurant", "Office", "Factory", "Warehouse",
        "Prison", "Palace", "Fortress", "Tower", "Bridge", "Tunnel", "Stadium", "Movie Theater", "Park", "Zoo",
        "University", "Laboratory", "Pharmacy", "Bank", "Police Station", "Fire Station", "City Hall", "Embassy", "Military Base", "Bus Terminal",
        "Traditional Market", "Supermarket", "Convenience Store", "Diner", "Cafe", "Salon", "Spa", "Gym", "Swimming Pool", "Sports Field",
        "Playground", "Botanical Garden", "City Forest", "Cemetery", "Eiffel Tower", "Leaning Tower of Pisa", "Great Wall of China", "Taj Mahal", "Pyramid", "Borobudur",
        "Prambanan", "Monastery", "Shrine", "Clinic", "Health Center", "Post Office", "Bookstore", "Bakery", "Repair Shop", "Gas Station",
        "Bus Stop", "Pier", "Lighthouse", "Castle", "Hut", "Skyscraper", "Condominium", "Townhouse", "Duplex", "Bungalow",
        "Cottage", "Cabin", "Mansion", "Villa", "Chateau", "Manor", "Dormitory", "Hostel", "Motel", "Resort",
        "Bed and Breakfast", "Inn", "Tavern", "Pub", "Bar", "Nightclub", "Casino", "Theater", "Opera House", "Concert Hall",
        "Auditorium", "Arena", "Colosseum", "Aquarium", "Planetarium", "Observatory", "Art Gallery", "Exhibition Center", "Convention Center", "Courthouse",
        "Capitol Building", "Parliament", "White House", "Pentagon", "Kremlin", "Buckingham Palace", "Louvre", "Statue of Liberty", "Big Ben", "Sydney Opera House",
        "Burj Khalifa", "Empire State Building", "Golden Gate Bridge", "Stonehenge", "Parthenon", "Acropolis", "Machu Picchu", "Chichen Itza", "Petra", "Angkor Wat",
        "Cathedral", "Chapel", "Synagogue", "Pagoda", "Pantheon", "Mausoleum", "Tomb", "Bunker", "Silo", "Barn",
        "Greenhouse", "Mill", "Windmill", "Watermill", "Power Plant", "Refinery", "Foundry", "Sawmill", "Brewery", "Winery",
        "Distillery", "Slaughterhouse", "Hangar", "Depot", "Subway Station", "Tollbooth", "Border Checkpoint", "Rest Stop", "Parking Garage", "Car Wash"
    
        "Rice", "Cooking Oil", "Sugar", "Salt", "Flour", "Eggs", "Milk", "Bread", "Butter", "Cheese", "Yogurt", "Cereal", "Oatmeal", "Pasta", "Noodles", "Instant Noodles", "Canned Tuna", "Canned Soup", "Canned Beans", "Tomato Sauce", "Ketchup", "Mayonnaise", "Mustard", "Soy Sauce", "Vinegar", "Olive Oil", "Coffee", "Tea", "Juice", "Soda", "Bottled Water", "Chips", "Cookies", "Crackers", "Chocolate", "Candy", "Ice Cream", "Frozen Pizza", "Frozen Vegetables", "Chicken"
    },
    ["Barang di Dalam Koper"] = {
        "Shirt", "Pants", "Underwear", "Socks", "Shoes", "Sandals", "Towel", "Soap", "Shampoo", "Toothbrush",
        "Toothpaste", "Perfume", "Deodorant", "Cosmetics", "Glasses", "Book", "Laptop", "Charger", "USB Cable", "Power Adapter",
        "Umbrella", "Jacket", "Hat", "Scarf", "Wallet", "Passport", "Ticket", "Medicine", "Band-Aid", "Nail Clippers",
        "Comb", "Pocket Mirror", "Sanitary Pad", "Sunscreen", "Lotion", "Face Cream", "Face Mask", "Earphones", "Power Bank", "Camera",
        "Memory Card", "Pajamas", "Hotel Slippers", "Tissues", "Plastic Bag", "Padlock", "Luggage Tag", "Neck Pillow", "Eye Mask", "Dress Shirt",
        "T-Shirt", "Trousers", "Shorts", "Skirt", "Dress", "Raincoat", "Gloves", "Sneakers", "Flip-Flops", "Blanket",
        "Makeup Pouch", "ID Card", "Cash", "ATM Card", "Sunglasses", "Swimsuit", "Belt", "Tie", "Wet Wipes", "Sweater",
        "Hoodie", "Cardigan", "Blazer", "Suit", "Coat", "Jeans", "Leggings", "Tracksuit", "Gym Clothes", "Sports Bra",
        "Boxers", "Briefs", "Undershirt", "Nightgown", "Bathrobe", "Beanie", "Sun Hat", "Cap", "Dress Shoes", "Boots",
        "Heels", "Running Shoes", "Water Shoes", "Hairbrush", "Hair Dryer", "Hair Straightener", "Curling Iron", "Hair Gel", "Hair Spray", "Hair Ties",
        "Bobby Pins", "Razor", "Shaving Cream", "Aftershave", "Tweezers", "Nail File", "Cotton Swabs", "Cotton Pads", "Makeup Remover", "Lipstick",
        "Mascara", "Foundation", "Concealer", "Blush", "Eyeshadow", "Lip Balm", "Hand Sanitizer", "Contact Lenses", "Contact Lens Solution", "Glasses Case",
        "Vitamins", "Painkillers", "First Aid Kit", "Insect Repellent", "Aloe Vera", "Earplugs", "Headphones", "Tablet", "E-Reader", "Smartwatch",
        "Camera Lens", "Tripod", "SD Card", "Extension Cord", "Universal Adapter", "Laundry Bag", "Packing Cubes", "Ziploc Bags", "Reusable Water Bottle", "Snacks",
        "Travel Guide", "Map", "Itinerary", "Boarding Pass", "Visa", "Driver's License", "Credit Card", "Foreign Currency", "Notebook", "Pen"
    
        "Stove", "Pot", "Frying Pan", "Spatula", "Spoon", "Fork", "Kitchen Knife", "Cutting Board", "Bowl", "Plate", "Glass", "Refrigerator", "Blender", "Mixer", "Oven", "Microwave", "Rice Cooker", "Can Opener", "Measuring Cup", "Ladle", "Turner", "Sieve", "Strainer", "Grater", "Baking Pan", "Steamer", "Kettle", "Teapot", "Cup", "Chopsticks", "Tray", "Oil Bottle", "Jar", "Mortar", "Pestle", "Pressure Cooker", "Air Fryer", "Juicer", "Toaster", "Baking Mold", "Whisk", "Steamer Pot", "Basin", "Mug", "Kitchen Scale", "Ice Cube Tray", "Aluminum Foil", "Sauce Bottle", "Spice Rack", "Kitchen Sink"
    },
    ["Benda berwarna hitam"] = {
        "Charcoal", "Ink", "Tire", "Asphalt", "Coal", "Coffee", "Dark Chocolate", "Panther", "Crow", "Bat",
        "Piano", "Black Marker", "Chalkboard", "Suit", "Black Tie", "Black Shoes", "Leather Bag", "Black Umbrella", "Smartphone", "TV Remote",
        "Computer Mouse", "Keyboard", "Power Cable", "Pipe", "Scrap Iron", "Carbon", "Graphite", "Obsidian", "Black Stone", "Volcanic Soil",
        "Black Cat", "Black Dog", "Black Horse", "Black Bear", "Gorilla", "Coffee Beans", "Black Pepper", "Black Sesame", "Blackberry", "Black Grape",
        "Black Olives", "Black Beans", "Speaker", "Headphones", "Earphones", "Watch", "Black Wallet", "Belt", "Sunglasses", "Black Hat",
        "Black Hoodie", "Leather Jacket", "Boots", "Boxing Gloves", "Dumbbell", "Yoga Mat", "Crude Oil", "Tar", "Night", "Shadow",
        "Black Hole", "Black Hair", "8-Ball", "Pot", "Frying Pan", "Wok", "Black Pen", "Pencil", "Squid Ink", "River Stone",
        "Raven", "Blackbird", "Magpie", "Cormorant", "Black Swan", "Orca", "Black Widow Spider", "Scorpion", "Ant", "Beetle",
        "Black Mamba", "Black Panther", "Jaguar", "Tapir", "Skunk", "Badger", "Wolverine", "Tasmanian Devil", "Black Rhino", "Buffalo",
        "Black Caviar", "Black Truffle", "Black Tea", "Soy Sauce", "Balsamic Vinegar", "Licorice", "Black Pudding", "Burnt Toast", "Raisin", "Prune",
        "Fig", "Elderberry", "Black Currant", "Chia Seeds", "Poppy Seeds", "Nori", "Seaweed", "Onyx", "Jet", "Black Tourmaline",
        "Black Pearl", "Basalt", "Slate", "Soot", "Ash", "Smoke", "Outer Space", "Night Sky", "Pupil", "Eyeliner",
        "Mascara", "Nail Polish", "Tuxedo", "Graduation Gown", "Judge's Robe", "Ninja Suit", "Darth Vader's Armor", "Batman's Suit", "Venom", "Spider-Man's Black Suit",
        "PlayStation 2", "Xbox", "GameCube", "VHS Tape", "Cassette Tape", "Vinyl Record", "Camera", "Tripod", "Microphone", "Guitar Case",
        "Steering Wheel", "Dashboard", "Wiper Blade", "Umbrella", "Briefcase", "Backpack", "Trash Bag", "Electrical Tape", "Binoculars", "Telescope"
    
        "Diamond", "Gold Bar", "Luxury Watch", "Sports Car", "Yacht", "Private Jet", "Helicopter", "Private Island", "Penthouse", "Luxury Villa", "Rare Painting", "Pearl", "Sapphire", "Ruby", "Emerald", "Rolex Watch", "Hermes Bag", "Louis Vuitton Bag", "Designer Shoes", "Gold Jewelry", "Diamond Necklace", "Diamond Ring", "Diamond Bracelet", "Lamborghini", "Ferrari", "Bugatti", "Rolls-Royce", "Cruise Ship", "Palace", "Mansion", "Art Collection", "Vintage Wine", "Caviar", "Truffle", "Persian Rug", "Grand Piano", "Crystal", "Fine China", "Meteorite", "Luxury Perfume", "Chanel Bag", "Dior Bag", "Prada Bag", "Gucci Bag", "Patek Philippe Watch", "Richard Mille Watch", "Supercar", "Hypercar", "Gold", "Platinum"
    },
    ["Benda berwarna kuning"] = {
        "Sun", "Banana", "Lemon", "Lime", "Corn", "Butter", "Omelet", "Cheese", "Pineapple", "Mango",
        "Papaya", "Sunflower", "Marigold", "Dandelion", "Traffic Light", "Taxi", "School Bus", "Pencil", "Sticky Notes", "Yellow Marker",
        "Highlighter", "Hard Hat", "Safety Vest", "Warning Sign", "Gold", "Topaz", "Citrine", "Sulfur", "Turmeric", "Ginger",
        "Saffron", "Melon", "Starfruit", "Pear", "Cheetah", "Lion", "Tiger", "Canary", "Yellow Butterfly", "Bee",
        "Wasp", "Full Moon", "Star", "Lightning", "Sand", "Mustard", "Honey", "Maple Syrup", "Cooking Oil", "Egg Yolk",
        "Pasta", "Yellow Noodles", "Durian", "Pumpkin", "SpongeBob", "Pikachu", "Minion", "Rubber Duck", "Yellow Card", "Tennis Ball",
        "Giraffe", "Orange", "Sponge Cake", "Mango Pudding", "Mango Ice Cream", "Mango Juice", "Pineapple Juice", "Yellow Crayon", "Yellow Paint", "Yellow Paper",
        "Goldfish", "Yellow Tang", "Clownfish", "Seahorse", "Poison Dart Frog", "Python", "Anaconda", "Chick", "Duckling", "Goldfinch",
        "Oriole", "Yellow Warbler", "Toucan Beak", "Hornet", "Yellowjacket", "Bumblebee", "Firefly", "Daffodil", "Buttercup", "Tulip",
        "Daisy", "Chrysanthemum", "Forsythia", "Mimosa", "Ylang-Ylang", "Goldenrod", "Canola Flower", "Wheat", "Hay", "Straw",
        "Squash", "Butternut Squash", "Yellow Bell Pepper", "Potato", "Sweet Potato", "Chickpea", "Lentil", "Soybean", "Popcorn", "Potato Chips",
        "Tortilla Chips", "French Fries", "Hash Browns", "Pancake", "Waffle", "Croissant", "Macaroni and Cheese", "Custard", "Pudding", "Lemon Pie",
        "Lemonade", "Beer", "Champagne", "White Wine", "Olive Oil", "Margarine", "Mayonnaise", "Hollandaise Sauce", "Curry", "Amber",
        "Pyrite", "Gold Bar", "Gold Coin", "Gold Medal", "Trophy", "Crown", "Pac-Man", "Wolverine's Suit", "The Flash's Boots", "Bart Simpson",
        "Homer Simpson", "Big Bird", "Winnie the Pooh", "Tweety Bird", "Pluto", "Woodstock", "Charmander", "Jolteon", "Zapdos", "Psyduck",
        "Raincoat", "Rubber Gloves", "Sponge", "Post-it Note", "Yellow Pages", "Hazard Tape", "Caution Cone", "Bulldozer", "Excavator", "Crane"
    
        "Diamond", "Luxury Watch", "Sports Car", "Yacht", "Private Jet", "Helicopter", "Private Island", "Penthouse", "Luxury Villa", "Rare Painting", "Pearl", "Sapphire", "Ruby", "Emerald", "Rolex Watch", "Hermes Bag", "Louis Vuitton Bag", "Designer Shoes", "Gold Jewelry", "Diamond Necklace", "Diamond Ring", "Diamond Bracelet", "Lamborghini", "Ferrari", "Bugatti", "Rolls-Royce", "Cruise Ship", "Palace", "Mansion", "Art Collection", "Vintage Wine", "Caviar", "Truffle", "Persian Rug", "Grand Piano", "Crystal", "Fine China", "Meteorite", "Luxury Perfume", "Chanel Bag"
    },
    ["Benda dari kayu"] = {
        "Table", "Chair", "Wardrobe", "Door", "Window", "Wooden Floor", "Stairs", "Bed Frame", "Bookshelf", "Chalkboard",
        "Pencil", "Chopsticks", "Wooden Spoon", "Wooden Spatula", "Wooden Bowl", "Wooden Tray", "Wooden Pallet", "Photo Frame", "Picture Frame", "Wooden Statue",
        "Wooden Mask", "Puppet", "Chessboard", "Wooden Toy", "Wooden Block", "Stick", "Walking Stick", "Baseball Bat", "Bow", "Arrow",
        "Wooden Spear", "Axe Handle", "Knife Handle", "Hammer Handle", "Wooden Coop", "Hut", "Wooden House", "Wooden Bridge", "Wooden Fence", "Surfboard",
        "Ship Deck", "Wooden Barrel", "Wooden Crate", "Music Box", "Guitar", "Violin", "Cello", "Drum", "Marimba", "Xylophone",
        "Canoe", "Boat", "Rowboat", "Sailboat", "Dining Table", "Study Desk", "Closet", "Rocking Chair", "Bench", "Cutting Board",
        "Wooden Mortar", "Toothpick", "Skewer", "Matchstick", "Paper", "Plank", "Plywood", "Guardhouse", "Angklung", "Kolintang",
        "Log", "Lumber", "Timber", "Board", "Beam", "Post", "Pole", "Railing", "Banister", "Mantel",
        "Cabinet", "Cupboard", "Dresser", "Nightstand", "Coffee Table", "End Table", "Bar Stool", "Step Stool", "Crib", "Cradle",
        "Toy Chest", "Jewelry Box", "Cigar Box", "Coffin", "Casket", "Cross", "Crucifix", "Rosary", "Beads", "Abacus",
        "Ruler", "Yardstick", "Clipboard", "Easel", "Canvas Frame", "Paintbrush Handle", "Rolling Pin", "Meat Tenderizer", "Salad Tongs", "Honey Dipper",
        "Pepper Mill", "Salt Mill", "Nutcracker", "Cork", "Wine Rack", "Coaster", "Trivet", "Bread Box", "Spice Rack", "Knife Block",
        "Clothes Hanger", "Clothespin", "Shoe Tree", "Clog", "Crutch", "Cane", "Oar", "Paddle", "Raft", "Pier",
        "Dock", "Boardwalk", "Deck", "Patio", "Pergola", "Gazebo", "Treehouse", "Doghouse", "Birdhouse", "Barn",
        "Shed", "Cabin", "Chalet", "Shingle", "Siding", "Panelling", "Veneer", "Sawdust", "Wood Chips", "Firewood",
        "Charcoal", "Totem Pole", "Boomerang", "Slingshot", "Yo-Yo", "Spinning Top", "Jenga Blocks", "Checkers", "Dominoes", "Ukulele",
        "Banjo", "Mandolin", "Lute", "Harp", "Piano", "Harpsichord", "Clarinet", "Oboe", "Bassoon", "Recorder",
        "Drumstick", "Mallet", "Claves", "Castanets", "Guiro", "Maracas", "Woodblock", "Skateboard Deck", "Hockey Stick", "Lacrosse Stick",
        "Golf Club Head", "Pool Cue", "Ping Pong Paddle", "Croquet Mallet", "Bowling Lane", "Bowling Pin", "Fence Post", "Telephone Pole", "Railroad Tie", "Wheelbarrow"
    
        "Drums", "Flute", "Trumpet", "Harmonica", "Saxophone", "Sasando", "Accordion", "Double Bass", "Tambourine", "Keyboard"
    },
    ["Benda dari Logam"] = {
        "Nail", "Bolt", "Nut", "Screw", "Hammer", "Screwdriver", "Pliers", "Wrench", "Scissors", "Knife",
        "Fork", "Spoon", "Frying Pan", "Pot", "Pot Lid", "Refrigerator", "Washing Machine", "Air Conditioner", "Fan", "Gas Stove",
        "Gas Cylinder", "Key", "Padlock", "Chain", "Wire", "Copper", "Aluminum", "Iron", "Steel", "Nickel",
        "Zinc", "Tin", "Silver", "Gold", "Platinum", "Titanium", "Coin", "Medal", "Trophy", "Train Track",
        "Airplane", "Ship", "Tank", "Iron Pipe", "Utility Pole", "Iron Door", "Safe", "Helmet", "Armor", "Sword",
        "Pistol", "Cannon", "Iron Bridge", "Rivet", "Anchor", "Needle", "Safety Pin", "Paper Clip", "Staple", "Tin Can",
        "Saw", "Axe", "Crowbar", "Hoe", "Shovel", "Iron Fence", "Trellis", "Gear", "Spring", "Coil",
        "Anvil", "Horseshoe", "Barbell", "Dumbbell", "Kettlebell", "Weight Plate", "Bicycle Frame", "Car Body", "Engine Block", "Exhaust Pipe",
        "Muffler", "Rim", "Hubcap", "Spoke", "Axle", "Bearing", "Piston", "Valve", "Crankshaft", "Spark Plug",
        "Battery Terminal", "Jumper Cables", "Zipper", "Belt Buckle", "Button", "Thimble", "Crochet Hook", "Knitting Needle", "Tweezers", "Nail Clippers",
        "Razor Blade", "Scalpel", "Stethoscope", "Surgical Scissors", "Forceps", "Syringe Needle", "Braces", "Dental Filling", "Crutches", "Wheelchair",
        "Walker", "Shopping Cart", "Filing Cabinet", "Locker", "Desk Lamp", "Chandelier", "Candelabra", "Faucet", "Showerhead", "Drain",
        "Sink", "Bathtub", "Toaster", "Blender Blade", "Mixer Beater", "Whisk", "Grater", "Colander", "Strainer", "Baking Sheet",
        "Muffin Tin", "Cake Pan", "Wok", "Kettle", "Thermos", "Water Bottle", "Flask", "Lunchbox", "Spatula", "Ladle",
        "Tongs", "Can Opener", "Bottle Opener", "Corkscrew", "Pizza Cutter", "Cleaver", "Machete", "Dagger", "Spearhead", "Arrowhead",
        "Bullet", "Shell Casing", "Grenade", "Landmine", "Shield", "Chainmail", "Crown", "Ring", "Bracelet", "Necklace",
        "Earring", "Watch", "Handcuffs", "Cage", "Birdcage", "Manhole Cover", "Fire Hydrant", "Streetlight", "Traffic Sign", "Guardrail",
        "Scaffolding", "Rebar", "Girder", "I-Beam", "Sheet Metal", "Foil", "Aluminum Foil", "Tin Foil", "Barbed Wire", "Chicken Wire",
        "Mesh", "Screen", "Sieve", "Hinge", "Doorknob", "Door Handle", "Deadbolt", "Latch", "Hook"
    
        "Diamond", "Gold Bar", "Luxury Watch", "Sports Car", "Yacht", "Private Jet", "Helicopter", "Private Island", "Penthouse", "Luxury Villa", "Rare Painting"
    },
    ["Benda di Kamar Tidur"] = {
        "Bed", "Pillow", "Bolster", "Blanket", "Bedsheet", "Wardrobe", "Dressing Table", "Mirror", "Nightlight", "Alarm Clock",
        "Fan", "Air Conditioner", "TV", "Remote", "Book", "Bookshelf", "Study Desk", "Chair", "Computer", "Laptop",
        "Charger", "Smartphone", "Earphones", "Stuffed Animal", "Toys", "Poster", "Photo Frame", "Carpet", "Curtains", "Blinds",
        "Shoe Rack", "Drawer", "Jewelry Box", "Wallet", "Bag", "Glasses", "Pajamas", "Bedroom Slippers", "Mosquito Repellent", "Humidifier",
        "Diffuser", "Pillowcase", "Duvet", "Bed Frame", "Nightstand", "Power Outlet", "Cable", "Wall Clock", "Trash Can", "Laundry Basket",
        "Clothes Hanger", "Comb", "Perfume", "Lotion", "Tissues", "Water Bottle", "Window", "Door", "Mattress", "Box Spring",
        "Headboard", "Footboard", "Canopy", "Comforter", "Quilt", "Throw Blanket", "Throw Pillow", "Body Pillow", "Mattress Pad", "Fitted Sheet",
        "Flat Sheet", "Dresser", "Chest of Drawers", "Closet", "Hanger", "Tie Rack", "Belt Rack", "Vanity", "Stool", "Bench",
        "Ottoman", "Bean Bag", "Armchair", "Rocking Chair", "Desk Lamp", "Table Lamp", "Floor Lamp", "Ceiling Fan", "Chandelier", "Fairy Lights",
        "LED Strip Lights", "Light Switch", "Dimmer", "Extension Cord", "Power Strip", "Surge Protector", "Phone Charger", "Watch", "Jewelry", "Sunglasses",
        "Keys", "Backpack", "Purse", "Hamper", "Full-Length Mirror", "Rug", "Curtain Rod", "Window Sill", "Door Lock", "Doorknob",
        "Heating Vent", "Radiator", "Space Heater", "Air Purifier", "White Noise Machine", "Speaker", "Radio", "Clock Radio", "Tablet", "E-Reader",
        "Gaming Console", "Controller", "Headset", "Journal", "Diary", "Pen", "Notebook", "Calendar", "Bulletin Board", "Tapestry",
        "Painting", "Wall Art", "Trophy", "Medal", "Action Figure", "Doll", "Teddy Bear", "Board Game", "Playing Cards", "Guitar",
        "Skateboard", "Yoga Mat", "Dumbbells", "Hairbrush", "Hair Dryer", "Deodorant", "Lip Balm", "Hand Cream", "Eye Mask", "Earplugs",
        "Heating Pad", "First Aid Kit", "Flashlight", "Umbrella", "Coat", "Jacket", "Sweater", "Socks", "Underwear", "Slippers"
    
        "Shirt", "Pants", "Shoes", "Sandals", "Towel", "Soap", "Shampoo", "Toothbrush", "Toothpaste", "Cosmetics", "USB Cable", "Power Adapter", "Hat", "Scarf", "Passport", "Ticket", "Medicine", "Band-Aid", "Nail Clippers", "Pocket Mirror", "Sanitary Pad", "Sunscreen", "Face Cream", "Face Mask", "Power Bank", "Camera", "Memory Card", "Hotel Slippers", "Plastic Bag", "Padlock", "Luggage Tag", "Neck Pillow", "Dress Shirt", "T-Shirt", "Trousers", "Shorts", "Skirt", "Dress", "Raincoat", "Gloves"
    },
    ["Benda di Kebun"] = {
        "Soil", "Flower Pot", "Fertilizer", "Hoe", "Shovel", "Garden Fork", "Pruning Shears", "Water Hose", "Sprinkler", "Bucket",
        "Wheelbarrow", "Gardening Gloves", "Sun Hat", "Rubber Boots", "Seeds", "Seedlings", "Compost", "Pesticide", "Herbicide", "Watering Can",
        "Well", "Hedge", "Trellis", "Greenhouse", "Garden Light", "Decorative Stones", "Gravel", "Fish Pond", "Garden Statue", "Garden Bench",
        "Garden Table", "Swing", "Hammock", "Trash Can", "Broom", "Lawnmower", "Saw", "Machete", "Sickle", "Flowers",
        "Tree", "Grass", "Plants", "Leaves", "Twigs", "Roots", "Faucet", "Pipe", "Coop", "Manure",
        "Trowel", "Hand Fork", "Rake", "Leaf Rake", "Pitchfork", "Spade", "Edger", "Post Hole Digger", "Mattock", "Pickaxe",
        "Axe", "Hatchet", "Chainsaw", "Hedge Trimmer", "String Trimmer", "Weed Whacker", "Leaf Blower", "Pressure Washer", "Rototiller", "Cultivator",
        "Hose Reel", "Nozzle", "Spray Bottle", "Drip Irrigation", "Rain Barrel", "Birdbath", "Bird Feeder", "Birdhouse", "Gnome", "Garden Gnome",
        "Wind Chime", "Sundial", "Weather Vane", "Stepping Stones", "Pavers", "Brick", "Mulch", "Wood Chips", "Peat Moss", "Topsoil",
        "Potting Soil", "Planter", "Window Box", "Hanging Basket", "Raised Bed", "Cold Frame", "Compost Bin", "Fence", "Gate", "Arbor",
        "Pergola", "Gazebo", "Patio", "Deck", "Patio Umbrella", "Lawn Chair", "Lounge Chair", "Fire Pit", "Barbecue Grill", "Solar Lights",
        "Path Lights", "Torches", "Bug Zapper", "Citronella Candle", "Scarecrow", "Netting", "Plant Stakes", "Tomato Cage", "Twine", "Plant Labels",
        "Kneeling Pad", "Apron", "Straw Hat", "Sunglasses", "Sunscreen", "Shed", "Tool Shed", "Workbench", "Worms", "Earthworms",
        "Ladybugs", "Bees", "Butterflies", "Snails", "Slugs", "Weeds", "Dandelions", "Clover", "Moss", "Ferns",
        "Shrubs", "Bushes", "Vines", "Ivy", "Roses", "Tulips", "Sunflowers", "Vegetables", "Herbs", "Fruit Trees"
    
        "Shirt", "Pants", "Underwear", "Socks", "Shoes", "Sandals", "Towel", "Soap", "Shampoo", "Toothbrush", "Toothpaste", "Perfume", "Deodorant", "Cosmetics", "Glasses", "Book", "Laptop", "Charger", "USB Cable", "Power Adapter", "Umbrella", "Jacket", "Hat", "Scarf", "Wallet", "Passport", "Ticket", "Medicine", "Band-Aid", "Nail Clippers", "Comb", "Pocket Mirror", "Sanitary Pad", "Lotion", "Face Cream", "Face Mask", "Earphones", "Power Bank", "Camera", "Memory Card", "Pajamas", "Hotel Slippers", "Tissues", "Plastic Bag", "Padlock", "Luggage Tag", "Neck Pillow", "Eye Mask", "Dress Shirt", "T-Shirt"
    },
    ["Benda di kota"] = {
        "Skyscraper", "Highway", "Sidewalk", "Crosswalk", "Traffic Light", "Road Sign", "Bridge", "Tunnel", "Bus Stop", "Train Station",
        "Bus Terminal", "City Park", "Playground", "Town Square", "Monument", "Statue", "Fountain", "Trash Can", "Park Bench", "Streetlight",
        "Security Camera", "Billboard", "Banner", "Utility Pole", "Power Line", "Drain", "Storm Drain", "Garbage Truck", "City Bus", "Taxi",
        "Bicycle", "Parking Lot", "ATM", "Street Stall", "Kiosk", "Market", "Shopping Mall", "Supermarket", "Pharmacy", "Clinic",
        "Post Office", "Bank", "Police Station", "Overpass", "Toll Road", "Roundabout", "Speed Camera", "Car", "Motorcycle", "Pedestrian",
        "Street Name Sign", "Fire Hydrant", "Manhole Cover", "Tree", "Apartment", "Hotel", "Office", "School", "Hospital", "Subway",
        "Subway Entrance", "Tram", "Trolley", "Police Car", "Fire Truck", "Ambulance", "Delivery Truck", "Food Truck", "Street Vendor", "Newsstand",
        "Phone Booth", "Mailbox", "Parking Meter", "Parking Garage", "Bike Lane", "Bike Rack", "Scooter", "Pedestrian Bridge", "Underpass", "Alley",
        "Avenue", "Boulevard", "Street", "Intersection", "Curb", "Gutter", "Pavement", "Asphalt", "Concrete", "Guardrail",
        "Bollard", "Traffic Cone", "Barricade", "Construction Site", "Crane", "Scaffolding", "Office Building", "Bank Building", "Courthouse", "City Hall",
        "Library", "Museum", "Theater", "Cinema", "Stadium", "Arena", "Convention Center", "University", "Church", "Cathedral",
        "Mosque", "Temple", "Restaurant", "Cafe", "Coffee Shop", "Bakery", "Bar", "Pub", "Nightclub", "Grocery Store",
        "Convenience Store", "Department Store", "Boutique", "Barbershop", "Hair Salon", "Gym", "Laundromat", "Dry Cleaner", "Gas Station", "Auto Repair Shop",
        "Clock Tower", "Water Tower", "Radio Tower", "Cell Tower", "Satellite Dish", "Neon Sign", "Storefront", "Awning", "Window Display", "Graffiti",
        "Mural", "Pigeon", "Stray Cat", "Dog Walker", "Crowd", "Commuter", "Tourist", "Police Officer", "Street Sweeper", "Recycling Bin"
    
        "Rice", "Cooking Oil", "Sugar", "Salt", "Flour", "Eggs", "Milk", "Bread", "Butter", "Cheese", "Yogurt", "Cereal", "Oatmeal", "Pasta", "Noodles", "Instant Noodles", "Canned Tuna", "Canned Soup", "Canned Beans", "Tomato Sauce", "Ketchup", "Mayonnaise", "Mustard", "Soy Sauce", "Vinegar", "Olive Oil", "Coffee", "Tea", "Juice", "Soda", "Bottled Water", "Chips", "Cookies", "Crackers", "Chocolate", "Candy", "Ice Cream", "Frozen Pizza", "Frozen Vegetables", "Chicken", "Beef", "Pork", "Fish", "Shrimp", "Sausage", "Bacon", "Ham", "Tofu", "Tempeh", "Apples"
    },
    ["Benda di Ruang Kelas"] = {
        "Desk", "Chair", "Whiteboard", "Marker", "Whiteboard Eraser", "Textbook", "Notebook", "Pencil", "Pen", "Ruler",
        "Eraser", "Pencil Sharpener", "Compass", "Protractor", "Calculator", "Globe", "World Map", "Projector", "Projector Screen", "Computer",
        "Laptop", "Printer", "Bookcase", "Bookshelf", "Backpack", "Pencil Case", "Trash Can", "Wall Clock", "Calendar", "Flag",
        "Bulletin Board", "Poster", "Attendance Sheet", "Report Card", "Exam Paper", "Stapler", "Scissors", "Tape", "Glue", "Paper",
        "Envelope", "Fan", "Air Conditioner", "Chalk", "Broom", "Duster", "Window", "Door", "Lamp", "Teacher's Desk",
        "Teacher's Chair", "Tablecloth", "Flower Vase", "Water Bottle", "Yardstick", "Locker", "Chalkboard", "Chalkboard Eraser", "Smart Board", "Interactive Whiteboard",
        "Document Camera", "Overhead Projector", "Speakers", "Microphone", "Pointer", "Laser Pointer", "Bell", "Intercom", "PA System", "Fire Extinguisher",
        "First Aid Kit", "Hand Sanitizer", "Tissue Box", "Paper Towels", "Sink", "Water Fountain", "Recycling Bin", "Electric Pencil Sharpener", "Hole Punch", "Paper Clips",
        "Binder Clips", "Rubber Bands", "Pushpins", "Thumbtacks", "Magnets", "Dry Erase Spray", "Highlighter", "Colored Pencils", "Crayons", "Markers",
        "Glue Stick", "Construction Paper", "Printer Paper", "Lined Paper", "Graph Paper", "Index Cards", "Sticky Notes", "Folder", "Binder", "Clipboard",
        "Worksheet", "Syllabus", "Lesson Plan", "Gradebook", "Red Pen", "Sticker", "Stamp", "Dictionary", "Thesaurus", "Encyclopedia",
        "Atlas", "Novel", "Reading Corner", "Bean Bag", "Rug", "Alphabet Chart", "Number Line", "Periodic Table", "Multiplication Chart", "Anatomy Model",
        "Skeleton Model", "Microscope", "Beaker", "Test Tube", "Safety Goggles", "Art Supplies", "Paint", "Paintbrush", "Clay", "Abacus",
        "Counting Blocks", "Flashcards", "Puzzle", "Board Game", "Timer", "Stopwatch", "Lunchbox", "Coat Hook", "Cubby", "Blinds",
        "Curtains", "Light Switch", "Power Outlet", "Extension Cord", "WiFi Router", "Tablet", "iPad", "Headphones", "Teacher", "Student"
    
        "Rice", "Cooking Oil", "Sugar", "Salt", "Flour", "Eggs", "Milk", "Bread", "Butter", "Cheese", "Yogurt", "Cereal", "Oatmeal", "Pasta", "Noodles", "Instant Noodles", "Canned Tuna", "Canned Soup", "Canned Beans", "Tomato Sauce", "Ketchup", "Mayonnaise", "Mustard", "Soy Sauce", "Vinegar", "Olive Oil", "Coffee", "Tea", "Juice", "Soda", "Bottled Water", "Chips", "Cookies", "Crackers", "Chocolate", "Candy", "Ice Cream", "Frozen Pizza", "Frozen Vegetables", "Chicken", "Beef", "Pork", "Fish", "Shrimp", "Sausage", "Bacon", "Ham", "Tofu", "Tempeh", "Apples"
    },
    ["Benda yang berat"] = {
        "Boulder", "Concrete", "Iron", "Steel", "Truck", "Tank", "Ship", "Airplane", "Locomotive", "Shipping Container",
        "Safe", "Iron Cabinet", "Piano", "Pipe Organ", "Engine", "Generator", "Tractor", "Bulldozer", "Crane", "Excavator",
        "Forklift", "Anchor", "Ship Propeller", "Giant Wheel", "Engine Block", "Turbine", "Transformer", "Nuclear Reactor", "Concrete Pillar", "Marble",
        "Granite", "Lead", "Uranium", "Platinum", "Fire Truck", "Ambulance", "Dump Truck", "Elephant", "Whale", "Rhinoceros",
        "Hippopotamus", "Giraffe", "Train", "Bus", "Car", "Refrigerator", "Washing Machine", "Barbell", "Rock", "Wall",
        "Mountain", "Planet", "Earth", "Sun", "Stone Statue", "Cannon", "Brick", "Cement", "Water Tank", "Anvil",
        "Grand Piano", "Upright Piano", "Vending Machine", "ATM", "Pool Table", "Treadmill", "Bathtub", "Cast Iron Tub", "Jacuzzi", "Hot Tub",
        "Water Heater", "Boiler", "Furnace", "Air Conditioner Unit", "Dryer", "Dishwasher", "Oven", "Stove", "Freezer", "Chest Freezer",
        "Bookshelf Full of Books", "Filing Cabinet", "Sofa", "Sectional Sofa", "Mattress", "King Bed", "Dining Table", "Marble Table", "Oak Table", "Statue",
        "Monument", "Bumper", "Transmission", "Car Battery", "Tractor Tire", "Monster Truck Tire", "Cement Mixer", "Steamroller", "Backhoe", "Submarine",
        "Aircraft Carrier", "Cruise Ship", "Cargo Ship", "Yacht", "Space Shuttle", "Rocket", "Satellite", "Bridge", "Dam", "Skyscraper",
        "Pyramid", "Castle", "Cathedral", "Iceberg", "Glacier", "Meteorite", "Moon", "Jupiter", "Black Hole", "Neutron Star",
        "Blue Whale", "Sperm Whale", "Humpback Whale", "Orca", "Whale Shark", "Great White Shark", "Manta Ray", "Walrus", "Elephant Seal", "Polar Bear",
        "Grizzly Bear", "Bison", "Buffalo", "Moose", "Camel", "Horse", "Cow", "Bull", "Ox", "Gorilla",
        "Ostrich", "Crocodile", "Alligator", "Komodo Dragon", "Galapagos Tortoise", "Anaconda", "Dumbbell", "Kettlebell", "Weight Plate", "Wrecking Ball",
        "Shot Put", "Hammer", "Sledgehammer", "Jackhammer", "Manhole Cover", "Fire Hydrant", "Steel Beam", "Girder", "Railroad Track", "Chain"
    
        "Guitar", "Violin", "Drums", "Flute", "Trumpet", "Harmonica", "Saxophone", "Kolintang", "Sasando", "Accordion", "Double Bass", "Mandolin", "Xylophone", "Clarinet", "Ukulele", "Tambourine", "Harp", "Keyboard", "Bass Guitar", "Cello", "Gong", "Maracas", "Banjo", "Sitar", "Angklung", "Gamelan", "Trombone", "Oboe", "Bassoon", "Piccolo", "Timpani", "Cymbals", "Triangle", "Castanets", "Kalimba", "Didgeridoo", "Bagpipes", "Tabla", "Erhu", "Koto"
    },
        ["Benda yang Berisik"] = {
        "Bomb", "Firecracker", "Fireworks", "Thunder", "Jet Engine", "Factory Machine", "Drill", "Chainsaw", "Air Compressor", "Generator",
        "Car Horn", "Siren", "Alarm", "School Bell", "Drums", "Gong", "Trumpet", "Megaphone", "Speaker", "Subwoofer",
        "Helicopter", "Truck", "Train", "Motorcycle", "Lawnmower", "Blender", "Mixer", "Vacuum Cleaner", "Hair Dryer", "Hammer",
        "Explosion", "Cannon", "Pistol", "Rifle", "Bazooka", "Mortar", "Artillery", "Diesel Engine", "Electric Drill", "Welding Machine",
        "Airplane", "Race Car", "Whistle", "Cymbals", "Electric Guitar", "Lightning", "Crashing Waves", "Waterfall", "Hurricane", "Earthquake",
        "Crying Baby", "Barking Dog", "Crowing Rooster", "Roaring Lion", "Elephant", "TV", "Radio", "Microphone", "Alarm Clock", "Doorbell",
        "Jackhammer", "Bulldozer", "Excavator", "Garbage Truck", "Fire Truck", "Ambulance", "Police Car", "Subway Train", "Freight Train", "Train Horn",
        "Ship Horn", "Foghorn", "Air Horn", "Vuvuzela", "Trombone", "Tuba", "Saxophone", "Bagpipes", "Snare Drum", "Bass Drum",
        "Crash Cymbal", "Church Bell", "Amplifier", "Stereo", "Boombox", "Concert", "Crowd", "Cheering", "Screaming", "Shouting",
        "Snoring", "Sneezing", "Coughing", "Barking", "Howling", "Meowing", "Chirping", "Cicada", "Parrot", "Peacock",
        "Howler Monkey", "Hyena", "Donkey", "Pig", "Cow", "Horse", "Sea Lion", "Whale", "Leaf Blower", "Weed Whacker",
        "Pressure Washer", "Circular Saw", "Angle Grinder", "Nail Gun", "Staple Gun", "Coffee Grinder", "Food Processor", "Juicer", "Garbage Disposal", "Dishwasher",
        "Washing Machine", "Dryer", "Toilet Flushing", "Smoke Detector", "Car Alarm", "Burglar Alarm", "Tornado Siren", "Air Raid Siren", "Sonic Boom", "Rocket Launch",
        "Space Shuttle", "Volcanic Eruption", "Avalanche", "Landslide", "Tornado", "Hailstorm", "Heavy Rain", "Wind", "Buzzer"
    
        "Guitar", "Piano", "Violin", "Flute", "Harmonica", "Kolintang", "Sasando", "Accordion", "Double Bass", "Mandolin", "Xylophone", "Clarinet", "Ukulele", "Tambourine", "Harp", "Keyboard", "Bass Guitar", "Cello", "Maracas", "Banjo", "Sitar", "Angklung", "Gamelan", "Oboe", "Bassoon", "Piccolo", "Timpani", "Triangle", "Castanets", "Kalimba", "Didgeridoo", "Tabla", "Erhu", "Koto", "Djembe", "Conga", "Bongo", "Cajon", "Handpan", "Synthesizer", "Acoustic Guitar", "Organ", "Viola", "Recorder", "Bell", "Ocarina", "French Horn", "Cornet", "Bugle", "Flugelhorn", "Euphonium", "Sousaphone", "Baritone Horn", "English Horn", "Contrabassoon", "Bass Clarinet", "Soprano Saxophone", "Alto Saxophone", "Tenor Saxophone", "Baritone Saxophone", "Pan Flute"
    },
    ["Benda yang Berpasangan"] = {
        "Shoes", "Sandals", "Socks", "Gloves", "Earrings", "Cufflinks", "Shoelaces", "Chopsticks", "Glasses", "Skis",
        "Ski Poles", "Crutches", "Dumbbells", "Roller Skates", "Oars", "Rackets", "Hands", "Feet", "Eyes", "Ears",
        "Wings", "Wheels", "Train Tracks", "Headphones", "Earphones", "Binoculars", "Soccer Cleats", "Tennis Shoes", "Basketball Shoes", "Running Shoes",
        "Boots", "High Heels", "Flip-Flops", "Ice Skates", "Contact Lenses", "Eyelashes", "Eyebrows", "Lungs", "Kidneys", "Horns",
        "Tusks", "Claws", "Bicycle Pedals", "Side Mirrors", "Headlights", "Windshield Wipers", "Curtains", "Pillows", "Boxing Gloves", "Knee Pads",
        "Elbow Pads", "Shin Guards", "Wristbands", "Sweatbands", "Mittens", "Slippers", "Loafers", "Sneakers", "Crocs", "Clogs",
        "Leggings", "Pants", "Jeans", "Shorts", "Pajamas", "Overalls", "Suspenders", "Swim Trunks", "Bikini", "Trunks",
        "Scissors", "Shears", "Pliers", "Tweezers", "Tongs", "Nutcracker", "Forceps", "Hemostats", "Clippers", "Nail Clippers",
        "Handcuffs", "Shackles", "Stirrups", "Reins", "Bridle", "Bookends", "Salt and Pepper Shakers", "Fork and Knife", "Cup and Saucer", "Mortar and Pestle",
        "Bow and Arrow", "Hammer and Nail", "Lock and Key", "Nut and Bolt", "Plug and Socket", "Yin and Yang", "Arms", "Legs", "Shoulders", "Elbows",
        "Wrists", "Thumbs", "Knees", "Ankles", "Heels", "Cheeks", "Lips", "Nostrils", "Eardrums", "Eyeballs",
        "Ovaries", "Testicles", "Fallopian Tubes", "Cerebral Hemispheres", "Antennae", "Pincers", "Mandibles", "Fangs", "Gills", "Fins",
        "Tail Lights", "Turn Signals", "Brake Pads", "Tires", "Speakers", "Earbuds", "Joy-Cons", "Drumsticks", "Cymbals", "Maracas",
        "Castanets", "Dice", "Dominoes", "Playing Cards", "Twins", "Bride and Groom", "Husband and Wife", "Parents", "Grandparents", "Paddles"
    
        "Guitar", "Piano", "Violin", "Drums", "Flute", "Trumpet", "Harmonica", "Saxophone", "Kolintang", "Sasando", "Accordion", "Double Bass", "Mandolin", "Xylophone", "Clarinet", "Ukulele", "Tambourine", "Harp", "Keyboard", "Bass Guitar", "Cello", "Gong", "Banjo", "Sitar", "Angklung", "Gamelan", "Trombone", "Oboe", "Bassoon", "Piccolo", "Timpani", "Triangle", "Kalimba", "Didgeridoo", "Bagpipes", "Tabla", "Erhu", "Koto", "Djembe", "Conga", "Bongo", "Cajon", "Handpan", "Synthesizer", "Electric Guitar", "Acoustic Guitar", "Organ", "Viola", "Recorder", "Tuba", "Bell", "Ocarina", "French Horn", "Cornet", "Bugle", "Flugelhorn", "Euphonium", "Sousaphone", "Baritone Horn", "English Horn"
    },
    ["Benda yang Berwarna Putih"] = {
        "Snow", "Ice", "Milk", "Rice", "Flour", "Sugar", "Salt", "Cotton", "Clouds", "Paper",
        "Notebook", "Wall", "White Paint", "Chalk", "Marble", "Pearl", "Teeth", "Bone", "Egg", "Egg White",
        "Tofu", "Yogurt", "Cheese", "Mayonnaise", "Cream", "Condensed Milk", "Porridge", "Garlic", "Radish", "Cabbage",
        "Cauliflower", "Bandage", "White Cloth", "White Shirt", "Doctor's Coat", "Wedding Dress", "Jasmine", "White Lily", "White Rose", "White Orchid",
        "Tissues", "Plate", "Bowl", "Glass", "Pillow", "Bedsheet", "Towel", "Soap", "Toothpaste", "Foam",
        "Smoke", "Fog", "White Rabbit", "White Dove", "Swan", "Polar Bear", "Sheep", "White Cat", "Coconut Milk", "Rice Noodles",
        "Marshmallow", "Vanilla Ice Cream", "Limestone", "Ivory", "Porcelain", "Ceramic", "Toilet", "Sink", "Bathtub", "Refrigerator",
        "Washing Machine", "Dryer", "Air Conditioner", "Fan", "Keyboard", "Mouse", "Earphones", "AirPods", "Charger", "USB Cable",
        "PlayStation 5", "Xbox Series S", "Wii", "Oculus Quest", "Ping Pong Ball", "Golf Ball", "Baseball", "Soccer Ball", "Volleyball", "Shuttlecock",
        "Cue Ball", "Dice", "Chess Pawn", "Piano Keys", "Guitar Pick", "Envelope", "Index Card", "Receipt", "Toilet Paper", "Paper Towel",
        "Napkin", "Coffee Filter", "Cotton Ball", "Cotton Swab", "Gauze", "Cast", "Pills", "Aspirin", "Baking Soda", "Baking Powder",
        "Cornstarch", "Powdered Sugar", "Vanilla Frosting", "Whipped Cream", "Sour Cream", "Cream Cheese", "Mozzarella", "Feta Cheese", "Ricotta", "Brie",
        "Butter", "Lard", "Margarine", "White Chocolate", "Meringue", "Pavlova", "Coconut Meat", "Lychee", "Longan", "Dragon Fruit Flesh",
        "Mushroom", "Onion", "Turnip", "Parsnip", "Jicama", "Potato Flesh", "White Bread", "Bagel", "Dumpling", "Steamed Bun",
        "Poodle", "Samoyed", "Arctic Fox", "Arctic Hare", "Beluga Whale", "Snowy Owl", "Seagull", "Pelican", "Egret", "Cockatoo",
        "Albatross", "Goose", "White Tiger", "Albino", "Ghost", "Skeleton", "Skull", "Moon", "Stars", "Milky Way"
    
        "Diamond", "Gold Bar", "Luxury Watch", "Sports Car", "Yacht", "Private Jet", "Helicopter", "Private Island", "Penthouse", "Luxury Villa", "Rare Painting", "Sapphire", "Ruby", "Emerald", "Rolex Watch", "Hermes Bag", "Louis Vuitton Bag", "Designer Shoes", "Gold Jewelry", "Diamond Necklace", "Diamond Ring", "Diamond Bracelet", "Lamborghini", "Ferrari", "Bugatti", "Rolls-Royce", "Cruise Ship", "Palace", "Mansion", "Art Collection", "Vintage Wine", "Caviar", "Truffle", "Persian Rug", "Grand Piano", "Crystal", "Fine China", "Meteorite", "Luxury Perfume", "Chanel Bag"
    },
    ["Benda yang Bisa Dilempar"] = {
        "Ball", "Rock", "Spear", "Arrow", "Boomerang", "Grenade", "Bomb", "Throwing Knife", "Shuriken", "Frisbee",
        "Discus", "Javelin", "Hammer", "Shot Put", "Basketball", "Soccer Ball", "Tennis Ball", "Golf Ball", "Baseball", "Bowling Ball",
        "Paper", "Sponge", "Pillow", "Doll", "Dice", "Coin", "Bottle Cap", "Marble", "Pebble", "Brick",
        "Can", "Plastic Bottle", "Sandal", "Shoe", "Hat", "Helmet", "Keys", "Egg", "Tomato", "Snowball",
        "Water Balloon", "Paper Ball", "Paper Airplane", "Dart", "Volleyball", "Ping Pong Ball", "Rugby Ball", "Net", "Rope", "Lasso",
        "Stick", "Twig", "Fruit", "Apple", "Orange", "Nut", "Candy", "Towel", "Football", "Softball",
        "Cricket Ball", "Squash Ball", "Lacrosse Ball", "Dodgeball", "Kickball", "Beach Ball", "Stress Ball", "Bouncy Ball", "Yarn Ball", "Mudball",
        "Slime", "Pie", "Cream Pie", "Cake", "Cupcake", "Cookie", "Bread", "Banana Peel", "Grape", "Berry",
        "Popcorn", "Marshmallow", "Ice Cube", "Acorn", "Pinecone", "Chestnut", "Walnut", "Seed", "Confetti", "Rice",
        "Flower Petals", "Bouquet", "Garter", "Ring", "Horseshoe", "Beanbag", "Cornhole Bag", "Lawn Dart", "Ring Toss", "Bolas",
        "Harpoon", "Trident", "Axe", "Tomahawk", "Hatchet", "Kunai", "Throwing Star", "Card", "Playing Card", "Poker Chip",
        "Pogs", "Tazos", "Bottle", "Glass Bottle", "Molotov Cocktail", "Smoke Bomb", "Flashbang", "Firecracker", "Snap Pop", "Glowstick",
        "Flashlight", "Remote", "Phone", "Book", "Notebook", "Pen", "Pencil", "Eraser", "Chalk", "Crayon",
        "Marker", "Flip-Flop", "Sock", "Shirt", "Jacket", "Blanket", "Stuffed Animal", "Teddy Bear", "Action Figure", "Toy Car",
        "Lego Brick", "Block", "Aerobie", "Chakram", "Baton", "Pom-Pom", "Life Preserver", "Anchor", "Shuttlecock"
    
        "Guitar", "Piano", "Violin", "Drums", "Flute", "Trumpet", "Harmonica", "Saxophone", "Kolintang", "Sasando", "Accordion", "Double Bass", "Mandolin", "Xylophone", "Clarinet", "Ukulele", "Tambourine", "Harp", "Keyboard", "Bass Guitar", "Cello", "Gong", "Maracas", "Banjo", "Sitar", "Angklung", "Gamelan", "Trombone", "Oboe", "Bassoon", "Piccolo", "Timpani", "Cymbals", "Triangle", "Castanets", "Kalimba", "Didgeridoo", "Bagpipes", "Tabla", "Erhu", "Koto", "Djembe", "Conga", "Bongo", "Cajon", "Handpan", "Synthesizer", "Electric Guitar", "Acoustic Guitar", "Organ", "Viola"
    },
    ["Benda yang Lebih Besar dari Mobil"] = {
        "Truck", "Bus", "Train", "Airplane", "Ship", "Submarine", "Helicopter", "Crane", "Excavator", "Bulldozer",
        "Tractor", "Tank", "Rocket", "Space Shuttle", "Space Station", "Aircraft Carrier", "Tanker Ship", "Ferry", "Cruise Ship", "Zeppelin",
        "Hot Air Balloon", "Building", "House", "Warehouse", "Factory", "Stadium", "Whale", "Elephant", "Giraffe", "Dinosaur",
        "Blue Whale", "Whale Shark", "Large Tree", "Cliff", "Mountain", "Crater", "Bridge", "Tunnel", "School", "Hospital",
        "Shopping Mall", "Mosque", "Church", "Palace", "Castle", "Tower", "Pyramid", "Temple", "Apartment Building", "Hotel",
        "Airport", "Harbor", "Train Station", "Office Building", "Semi-Truck", "Container Ship", "Ferris Wheel", "Windmill", "Dam", "Island",
        "Fire Truck", "Garbage Truck", "Dump Truck", "Cement Mixer", "RV", "Camper", "Motorhome", "Double-Decker Bus", "Tour Bus", "School Bus",
        "Limousine", "Monster Truck", "Combine Harvester", "Steamroller", "Backhoe", "Grader", "Barge", "Tugboat", "Yacht", "Catamaran",
        "Sailboat", "Galleon", "Pirate Ship", "Destroyer", "Battleship", "Hovercraft", "Blimp", "Airship", "Fighter Jet", "Cargo Plane",
        "Commercial Airliner", "Boeing 747", "Airbus A380", "Glider", "Biplane", "Sperm Whale", "Humpback Whale", "Fin Whale", "Orca", "Basking Shark",
        "Great White Shark", "Giant Squid", "Colossal Squid", "Manta Ray", "Hippopotamus", "Rhinoceros", "Bison", "Moose", "Camel", "Saltwater Crocodile",
        "Anaconda", "Tyrannosaurus Rex", "Brachiosaurus", "Diplodocus", "Triceratops", "Stegosaurus", "Woolly Mammoth", "Redwood Tree", "Sequoia Tree", "Banyan Tree",
        "Baobab Tree", "Oak Tree", "Pine Tree", "Barn", "Silo", "Greenhouse", "Hangar", "Lighthouse", "Water Tower", "Clock Tower",
        "Skyscraper", "Eiffel Tower", "Statue of Liberty", "Great Wall", "Colosseum", "Library", "Museum", "Theater", "Cinema", "Supermarket",
        "Parking Garage", "Iceberg", "Glacier", "Volcano", "Hill", "Canyon", "Valley", "Lake", "Ocean", "Planet"
    
        "Diamond", "Gold Bar", "Luxury Watch", "Sports Car", "Private Jet", "Private Island", "Penthouse", "Luxury Villa", "Rare Painting", "Pearl", "Sapphire", "Ruby", "Emerald", "Rolex Watch", "Hermes Bag", "Louis Vuitton Bag", "Designer Shoes", "Gold Jewelry", "Diamond Necklace", "Diamond Ring", "Diamond Bracelet", "Lamborghini", "Ferrari", "Bugatti", "Rolls-Royce", "Mansion", "Art Collection", "Vintage Wine", "Caviar", "Truffle", "Persian Rug", "Grand Piano", "Crystal", "Fine China", "Meteorite", "Luxury Perfume", "Chanel Bag", "Dior Bag", "Prada Bag", "Gucci Bag", "Patek Philippe Watch", "Richard Mille Watch", "Supercar", "Hypercar", "Gold", "Platinum", "Crown", "Tiara", "Porsche", "Bentley"
    },
    ["Benda yang lebih kecil dari sepatu"] = {
        "Marble", "Coin", "Ring", "Earring", "Safety Pin", "Paper Clip", "Staple", "Battery", "Button", "Needle",
        "Eraser", "Pencil Sharpener", "Cotton", "Tissue", "Candy", "Chocolate", "Nut", "Seed", "Ant", "Beetle",
        "Flea", "Mosquito", "Caterpillar", "Ladybug", "Cricket", "Snail", "Sticker", "Stamp", "Business Card", "SIM Card",
        "Memory Card", "Microchip", "Screw", "Nail", "Hair Clip", "Key", "Dice", "Pen", "Pencil", "Spoon",
        "Fork", "Match", "Bottle Cap", "Watch", "Bracelet", "Necklace", "Brooch", "Nail Clippers", "Tweezers", "Toothpick",
        "Cotton Swab", "Flash Drive", "Earphones", "Mouse", "Wallet", "Smartphone", "Glasses", "Egg", "Grape", "Strawberry",
        "Cherry", "Tomato", "Onion", "Chili Pepper", "Ping Pong Ball", "Golf Ball", "Shuttlecock", "Thumbtack", "Pushpin", "Bobby Pin",
        "Hair Tie", "Scrunchie", "Contact Lens", "Cufflink", "Nose Ring", "Toe Ring", "Anklet", "Charm", "Bead", "Pearl",
        "Diamond", "Ruby", "Emerald", "Sapphire", "Gold Nugget", "Pebble", "Gravel", "Sand Grain", "Dust Bunny", "Crumb",
        "Rice Grain", "Sugar Cube", "Salt Crystal", "Peppercorn", "Bean", "Pea", "Corn Kernel", "Peanut", "Almond", "Cashew",
        "Walnut", "Pistachio", "Raisin", "Blueberry", "Raspberry", "Blackberry", "Cranberry", "Olive", "Mushroom", "Garlic Clove",
        "Ginger Piece", "Teabag", "Coffee Bean", "Pill", "Capsule", "Tablet", "Band-Aid", "Guitar Pick", "Poker Chip", "Chess Pawn",
        "Domino", "Lego Brick", "Jenga Block", "Bouncy Ball", "Gumball", "Lollipop", "Jelly Bean", "Gummy Bear", "Mint", "Chewing Gum",
        "Crayon", "Chalk", "Highlighter", "Marker", "Glue Stick", "Correction Tape", "USB Drive", "SD Card", "Earbud", "Charging Brick",
        "Keychain", "Padlock", "Lighter", "Lip Balm", "Lipstick", "Mascara", "Eye Drops", "Perfume Sample", "Credit Card", "ID Card",
        "Driver's License", "Ticket", "Receipt", "Banknote", "Postage Stamp", "Bee", "Fly", "Spider", "Acorn"
    
        "Guitar", "Piano", "Violin", "Drums", "Flute", "Trumpet", "Harmonica", "Saxophone", "Kolintang", "Sasando", "Accordion", "Double Bass", "Mandolin", "Xylophone", "Clarinet", "Ukulele", "Tambourine", "Harp", "Keyboard", "Bass Guitar", "Cello", "Gong", "Maracas", "Banjo", "Sitar", "Angklung", "Gamelan", "Trombone", "Oboe", "Bassoon", "Piccolo", "Timpani", "Cymbals", "Triangle", "Castanets", "Kalimba", "Didgeridoo", "Bagpipes", "Tabla", "Erhu", "Koto"
    },
    ["Benda yang Lembut"] = {
        "Cotton", "Feather", "Sponge", "Pillow", "Bolster", "Blanket", "Stuffed Animal", "Teddy Bear", "Marshmallow", "Jelly",
        "Tofu", "White Bread", "Sponge Cake", "Cotton Candy", "Ice Cream", "Pudding", "Agar-Agar", "Porridge", "Rice", "Banana",
        "Avocado", "Mango", "Foam", "Silk", "Velvet", "Wool", "Clay", "Play-Doh", "Tissues", "Wet Wipes",
        "Mud", "Fine Sand", "Soap Foam", "Cream", "Mayonnaise", "Cashmere", "Cotton Fabric", "Towel", "Mattress", "Sofa",
        "Carpet", "Socks", "Scarf", "Sweater", "Fur Coat", "Snow", "Cloud", "Cat Fur", "Rabbit Fur", "Sheep Wool",
        "Chicken Feathers", "Cake", "Donut", "Butter", "Soft Cheese", "Yogurt", "Melted Chocolate", "Honey", "Plush Toy", "Fleece",
        "Flannel", "Satin", "Chiffon", "Lace", "Chenille", "Microfiber", "Terry Cloth", "Felt", "Suede", "Sheepskin",
        "Down Feathers", "Duvet", "Comforter", "Quilt", "Throw Pillow", "Cushion", "Bean Bag", "Bathrobe", "Pajamas", "Slippers",
        "Mittens", "Beanie", "Ear Muffs", "Dog Fur", "Puppy", "Kitten", "Bunny", "Chinchilla", "Hamster", "Guinea Pig",
        "Alpaca Wool", "Lambswool", "Angora", "Mohair", "Moss", "Dandelion Puff", "Cattail Fluff", "Milkweed Fluff", "Pollen", "Petal",
        "Rose Petal", "Tulip Petal", "Peat Moss", "Silt", "Dough", "Bread Dough", "Cookie Dough", "Frosting", "Whipped Cream", "Meringue",
        "Mousse", "Custard", "Mashed Potatoes", "Scrambled Eggs", "Omelet", "Pancake", "Waffle", "Croissant", "Brioche", "Muffin",
        "Cupcake", "Brownie", "Ripe Peach", "Ripe Pear", "Ripe Plum", "Ripe Fig", "Watermelon Flesh", "Papaya", "Kiwi", "Ripe Tomato",
        "Slime", "Putty", "Kinetic Sand", "Memory Foam", "Gel", "Silicone", "Bubble Bath", "Shaving Cream", "Lotion", "Lip Balm"
    
        "Guitar", "Piano", "Violin", "Drums", "Flute", "Trumpet", "Harmonica", "Saxophone", "Kolintang", "Sasando", "Accordion", "Double Bass", "Mandolin", "Xylophone", "Clarinet", "Ukulele", "Tambourine", "Harp", "Keyboard", "Bass Guitar", "Cello", "Gong", "Maracas", "Banjo", "Sitar", "Angklung", "Gamelan", "Trombone", "Oboe", "Bassoon", "Piccolo", "Timpani", "Cymbals", "Triangle", "Castanets", "Kalimba", "Didgeridoo", "Bagpipes", "Tabla", "Erhu", "Koto", "Djembe", "Conga", "Bongo", "Cajon", "Handpan", "Synthesizer", "Electric Guitar", "Acoustic Guitar", "Organ", "Viola", "Recorder", "Tuba", "Bell", "Ocarina", "French Horn", "Cornet", "Bugle", "Flugelhorn", "Euphonium"
    },
    ["Benda yang Manis"] = {
        "Sugar", "Honey", "Chocolate", "Candy", "Marshmallow", "Ice Cream", "Cake", "Sponge Cake", "Donut", "Wafer",
        "Biscuit", "Cookies", "Brownies", "Cheesecake", "Tiramisu", "Macaron", "Lollipop", "Caramel", "Nougat", "Fudge",
        "Jelly", "Agar-Agar", "Pudding", "Fried Banana", "Sweet Pancake", "Syrup", "Soda", "Fruit Juice", "Condensed Milk", "Mochi",
        "Dorayaki", "Taiyaki", "Brown Sugar", "Rock Candy", "Powdered Sugar", "Jam", "Nutella", "Dates", "Raisins", "Mango",
        "Watermelon", "Melon", "Grape", "Banana", "Strawberry", "Apple", "Pineapple", "Longan", "Lychee", "Rambutan",
        "Durian", "Cotton Candy", "Chewing Gum", "Tart", "Cupcake", "Maple Syrup", "Agave Nectar", "Molasses", "Corn Syrup", "Stevia",
        "Sweet Tea", "Hot Chocolate", "Milkshake", "Smoothie", "Lemonade", "Fruit Punch", "Bubble Tea", "Boba", "Sweet Wine", "Apple Cider",
        "Gummy Bears", "Jelly Beans", "Licorice", "Taffy", "Toffee", "Butterscotch", "Truffle", "Praline", "White Chocolate", "Milk Chocolate",
        "Dark Chocolate", "Chocolate Chip Cookie", "Sugar Cookie", "Snickerdoodle", "Oreo", "Macaroon", "Eclair", "Cream Puff", "Profiterole", "Cannoli",
        "Baklava", "Churros", "Crepe", "Waffle", "Pancake", "French Toast", "Cinnamon Roll", "Danish", "Croissant", "Muffin",
        "Pie", "Apple Pie", "Cherry Pie", "Pumpkin Pie", "Pecan Pie", "Key Lime Pie", "Peach Cobbler", "Berry Crumble", "Custard", "Flan",
        "Creme Brulee", "Panna Cotta", "Mousse", "Gelato", "Sorbet", "Frozen Yogurt", "Popsicle", "Snow Cone", "Shaved Ice", "Sundae",
        "Banana Split", "S'mores", "Candy Apple", "Caramel Apple", "Peanut Butter", "Marzipan", "Fondant", "Frosting", "Icing", "Whipped Cream",
        "Sweet Potato", "Sweet Corn", "Peas", "Carrots", "Beets", "Peach", "Pear", "Plum", "Cherry", "Blueberry",
        "Raspberry", "Blackberry", "Fig", "Papaya", "Guava", "Passion Fruit", "Dragon Fruit", "Persimmon", "Pomegranate", "Orange"
    
        "Guitar", "Piano", "Violin", "Drums", "Flute", "Trumpet", "Harmonica", "Saxophone", "Kolintang", "Sasando", "Accordion", "Double Bass", "Mandolin", "Xylophone", "Clarinet", "Ukulele", "Tambourine", "Harp", "Keyboard", "Bass Guitar", "Cello", "Gong", "Maracas", "Banjo", "Sitar", "Angklung", "Gamelan", "Trombone", "Oboe", "Bassoon", "Piccolo", "Timpani", "Cymbals", "Triangle", "Castanets", "Kalimba", "Didgeridoo", "Bagpipes", "Tabla", "Erhu", "Koto", "Djembe", "Conga", "Bongo", "Cajon", "Handpan", "Synthesizer", "Electric Guitar", "Acoustic Guitar", "Organ"
    },
    ["Benda yang Menggunakan Listrik"] = {
        "Lamp", "TV", "Refrigerator", "Washing Machine", "Air Conditioner", "Fan", "Computer", "Laptop", "Smartphone", "Charger",
        "Printer", "Scanner", "Blender", "Mixer", "Rice Cooker", "Microwave", "Electric Oven", "Toaster", "Iron", "Hair Dryer",
        "Vacuum Cleaner", "Sewing Machine", "Dishwasher", "Water Dispenser", "Water Heater", "Water Pump", "Electric Drill", "Grinder", "Welding Machine", "Elevator",
        "Escalator", "Treadmill", "Security Camera", "Intercom", "Doorbell", "Alarm", "Radio", "Speaker", "Home Theater", "Projector",
        "Camera", "Drone", "Coffee Maker", "Juicer", "Electric Stove", "Air Fryer", "Space Heater", "Television", "Monitor", "Router",
        "Modem", "PlayStation", "Xbox", "Nintendo Switch", "Smartwatch", "Tablet", "Electric Train", "Electric Car", "Electric Motorcycle", "Electric Bicycle",
        "Traffic Light", "Streetlight", "Freezer", "Desk Lamp", "Flashlight", "Digital Scale", "Digital Clock", "Calculator", "Power Outlet", "Dryer",
        "Ceiling Fan", "Exhaust Fan", "Air Purifier", "Humidifier", "Dehumidifier", "Electric Blanket", "Heating Pad", "Curling Iron", "Hair Straightener", "Electric Razor",
        "Electric Toothbrush", "Massager", "Desktop PC", "Server", "Network Switch", "Hard Drive", "Soundbar", "Amplifier", "Turntable", "DVD Player",
        "Blu-ray Player", "VR Headset", "E-Reader", "Smart Speaker", "Smart Bulb", "Smart Lock", "Thermostat", "Smoke Detector", "Baby Monitor", "Garage Door Opener",
        "Electric Kettle", "Espresso Machine", "Coffee Grinder", "Food Processor", "Stand Mixer", "Hand Mixer", "Slow Cooker", "Instant Pot", "Waffle Maker", "Sandwich Maker",
        "Deep Fryer", "Induction Cooktop", "Range Hood", "Garbage Disposal", "Wine Cooler", "Ice Maker", "Electric Skillet", "Electric Can Opener", "Soldering Iron", "Circular Saw",
        "Jigsaw", "Sander", "Lathe", "3D Printer", "Laser Cutter", "Photocopier", "Fax Machine", "Shredder", "Laminator", "Cash Register",
        "ATM", "Vending Machine", "Arcade Machine", "Jukebox", "Neon Sign", "Billboard", "Subway", "Tram", "Trolleybus", "Golf Cart",
        "Electric Scooter", "Hoverboard", "Segway", "Forklift", "Crane", "X-Ray Machine", "MRI Machine", "Ultrasound Machine", "Defibrillator", "Ventilator"
    
        "Guitar", "Piano", "Violin", "Drums", "Flute", "Trumpet", "Harmonica", "Saxophone", "Kolintang", "Sasando", "Accordion", "Double Bass", "Mandolin", "Xylophone", "Clarinet", "Ukulele", "Tambourine", "Harp", "Keyboard", "Bass Guitar", "Cello", "Gong", "Maracas", "Banjo", "Sitar", "Angklung", "Gamelan", "Trombone", "Oboe", "Bassoon", "Piccolo", "Timpani", "Cymbals", "Triangle", "Castanets", "Kalimba", "Didgeridoo", "Bagpipes", "Tabla", "Erhu", "Koto", "Djembe", "Conga", "Bongo", "Cajon", "Handpan", "Synthesizer", "Electric Guitar", "Acoustic Guitar", "Organ"
    },
    ["Benda yang punya ekor"] = {
        "Dog", "Cat", "Cow", "Horse", "Pig", "Goat", "Sheep", "Rabbit", "Mouse", "Squirrel",
        "Fox", "Wolf", "Lion", "Tiger", "Cheetah", "Jaguar", "Leopard", "Elephant", "Giraffe", "Zebra",
        "Deer", "Monkey", "Bear", "Panda", "Kangaroo", "Crocodile", "Monitor Lizard", "Iguana", "Lizard", "House Gecko",
        "Chameleon", "Komodo Dragon", "Snake", "Scorpion", "Shrimp", "Lobster", "Fish", "Dolphin", "Whale", "Shark",
        "Seal", "Beaver", "Bird", "Peacock", "Chicken", "Duck", "Goose", "Eagle", "Pigeon", "Kite",
        "Comet", "Airplane", "Helicopter", "Raccoon", "Civet", "Lemur", "Pangolin", "Armadillo", "Gecko", "Stingray",
        "Seahorse", "Eel", "Donkey", "Buffalo", "Bull", "Camel", "Llama", "Rat", "Ferret", "Otter",
        "Badger", "Wolverine", "Skunk", "Weasel", "Mink", "Mongoose", "Meerkat", "Hyena", "Coyote", "Jackal",
        "Dingo", "Lynx", "Bobcat", "Cougar", "Puma", "Panther", "Snow Leopard", "Ocelot", "Serval", "Caracal",
        "Red Panda", "Coati", "Kinkajou", "Opossum", "Wallaby", "Tasmanian Devil", "Numbat", "Bandicoot", "Platypus", "Echidna",
        "Anteater", "Aardvark", "Sloth", "Baboon", "Macaque", "Mandrill", "Spider Monkey", "Howler Monkey", "Capuchin", "Tarsier",
        "Gerbil", "Hamster", "Chipmunk", "Groundhog", "Prairie Dog", "Chinchilla", "Porcupine", "Moose", "Elk", "Reindeer",
        "Antelope", "Gazelle", "Impala", "Wildebeest", "Bison", "Yak", "Alpaca", "Mule", "Hippopotamus", "Rhinoceros",
        "Manatee", "Dugong", "Walrus", "Sea Lion", "Orca", "Narwhal", "Beluga", "Alligator", "Caiman", "Gharial",
        "Turtle", "Tortoise", "Tadpole", "Salamander", "Newt", "Axolotl", "Horseshoe Crab", "Springtail", "Whip Scorpion", "Pheasant",
        "Turkey", "Rooster", "Swallow", "Lyrebird", "Bird of Paradise", "Quetzal", "Toucan", "Macaw", "Parrot", "Coat"
    
        "Table", "Chair", "Wardrobe", "Bed", "Bench", "Sofa", "Tripod", "Ladder", "Penguin", "Ostrich", "Ant", "Spider", "Cockroach", "Centipede", "Millipede", "Crab", "Starfish", "Octopus", "Squid", "Ladybug", "Cricket", "Grasshopper", "Beetle", "Human", "Gorilla", "Sea Turtle", "Frog", "Flamingo", "Stork", "Mosquito", "Fly", "Bee", "Butterfly", "Dragonfly", "Dining Table", "Study Desk", "Stool", "Bar Stool", "Footstool", "Ottoman"
    },
    ["Benda yang Punya Kaki"] = {
        "Table", "Chair", "Wardrobe", "Bed", "Bench", "Sofa", "Tripod", "Ladder", "Dog", "Cat",
        "Cow", "Horse", "Chicken", "Duck", "Goose", "Turkey", "Penguin", "Ostrich", "Ant", "Spider",
        "Cockroach", "Centipede", "Millipede", "Crab", "Shrimp", "Lobster", "Starfish", "Octopus", "Squid", "Ladybug",
        "Cricket", "Grasshopper", "Beetle", "Scorpion", "Human", "Elephant", "Giraffe", "Lion", "Tiger", "Bear",
        "Monkey", "Gorilla", "Kangaroo", "Rabbit", "Mouse", "Goat", "Sheep", "Pig", "Deer", "Zebra",
        "Rhinoceros", "Hippopotamus", "Crocodile", "Tortoise", "Sea Turtle", "Lizard", "Komodo Dragon", "Frog", "Bird", "Eagle",
        "Pigeon", "Flamingo", "Stork", "Mosquito", "Fly", "Bee", "Butterfly", "Dragonfly", "Dining Table", "Study Desk",
        "Stool", "Bar Stool", "Footstool", "Ottoman", "Armchair", "Recliner", "Rocking Chair", "Folding Chair", "High Chair", "Wheelchair",
        "Nightstand", "Coffee Table", "End Table", "Dresser", "Desk", "Easel", "Music Stand", "Microphone Stand", "Camera Tripod", "Telescope Tripod",
        "Step Ladder", "Sawhorse", "Workbench", "Grill", "Barbecue", "Bathtub", "Piano", "Grand Piano", "Wolf", "Fox",
        "Coyote", "Hyena", "Cheetah", "Leopard", "Jaguar", "Panther", "Cougar", "Lynx", "Bobcat", "Panda",
        "Red Panda", "Koala", "Wombat", "Wolverine", "Badger", "Otter", "Beaver", "Raccoon", "Skunk", "Squirrel",
        "Chipmunk", "Hamster", "Guinea Pig", "Rat", "Ferret", "Hedgehog", "Porcupine", "Armadillo", "Pangolin", "Anteater",
        "Sloth", "Chimpanzee", "Orangutan", "Baboon", "Lemur", "Camel", "Llama", "Alpaca", "Donkey", "Mule",
        "Buffalo", "Bison", "Bull", "Moose", "Elk", "Reindeer", "Antelope", "Gazelle", "Alligator", "Iguana",
        "Chameleon", "Gecko", "Toad", "Salamander", "Newt", "Axolotl", "Owl", "Hawk", "Parrot", "Peacock",
        "Swan", "Pelican", "Seagull", "Crow", "Sparrow", "Woodpecker", "Hummingbird", "Wasp", "Moth", "Termite",
        "Flea", "Tick", "Mite", "Praying Mantis", "Caterpillar", "Hermit Crab", "Horseshoe Crab", "Tarantula", "Robot", "Android"
    
        "Monitor Lizard", "House Gecko", "Snake", "Fish", "Dolphin", "Whale", "Shark", "Seal", "Kite", "Comet", "Airplane", "Helicopter", "Civet", "Stingray", "Seahorse", "Eel", "Weasel", "Mink", "Mongoose", "Meerkat"
    },
    ["Benda yang terbuat dari plastik"] = {
        "Water Bottle", "Plastic Bag", "Straw", "Plastic Plate", "Plastic Cup", "Plastic Spoon", "Plastic Fork", "Jar", "Bucket", "Basin",
        "Dipper", "Comb", "Toothbrush", "Ruler", "Pen", "Marker", "Pencil Case", "Flip-Flops", "Helmet", "Toy",
        "Lego", "Doll", "Action Figure", "TV Remote", "Phone Case", "Keyboard", "Mouse", "Joystick", "ATM Card", "ID Card",
        "Playing Cards", "Pipe", "Hose", "Tape", "Bubble Wrap", "Styrofoam", "Food Container", "Lunch Box", "Basket", "Clothes Hanger",
        "Trash Can", "Flower Pot", "Plastic Chair", "Plastic Table", "Raincoat", "Tarp", "Glasses", "Watch", "Water Jug", "Bottle Cap",
        "Broom", "Mop", "Dustpan", "Toilet Brush", "Soap Dish", "Shampoo Bottle", "Soap Bottle", "Plastic Folder", "Binder", "Pencil Sharpener",
        "Calculator", "Flash Drive", "Charger", "Cable", "Power Outlet", "Light Switch", "Lamp", "Tupperware", "Ziploc Bag", "Trash Bag",
        "Grocery Bag", "Milk Jug", "Soda Bottle", "Detergent Bottle", "Pill Bottle", "Spray Bottle", "Toothpaste Tube", "Lip Balm Tube", "Deodorant Stick", "Razor",
        "Hairbrush", "Hair Clip", "Headband", "Sunglasses", "Safety Goggles", "Contact Lens Case", "Syringe", "IV Bag", "Band-Aid", "Credit Card",
        "Driver's License", "Gift Card", "Keycard", "Guitar Pick", "Poker Chip", "Dice", "Chess Piece", "Frisbee", "Hula Hoop", "Beach Ball",
        "Traffic Cone", "Hard Hat", "Megaphone", "Whistle", "Binoculars", "Camera", "Headphones", "Earbuds", "Game Controller", "Printer",
        "Monitor", "Laptop", "Router", "Modem", "Smoke Detector", "Clock", "Alarm Clock", "Picture Frame", "Shower Curtain", "Blinds",
        "Laundry Basket", "Storage Bin", "Crate", "Pallet", "Cooler", "Thermos", "Ice Cube Tray", "Cutting Board", "Colander", "Measuring Cup",
        "Spatula", "Ladle", "Tongs", "Funnel", "Dish Rack", "Sponge", "Pacifier", "Baby Bottle", "Sippy Cup", "High Chair",
        "Stroller", "Car Seat", "Bicycle Helmet", "Kayak", "Surfboard", "Snowboard", "Ski Boots", "Fishing Lure", "Tackle Box", "Tent"
    
        "Guitar", "Piano", "Violin", "Drums", "Flute", "Trumpet", "Harmonica", "Saxophone", "Kolintang", "Sasando", "Accordion", "Double Bass", "Mandolin", "Xylophone", "Clarinet", "Ukulele", "Tambourine", "Harp", "Bass Guitar", "Cello", "Gong", "Maracas", "Banjo", "Sitar", "Angklung", "Gamelan", "Trombone", "Oboe", "Bassoon", "Piccolo", "Timpani", "Cymbals", "Triangle", "Castanets", "Kalimba", "Didgeridoo", "Bagpipes", "Tabla", "Erhu", "Koto", "Djembe", "Conga", "Bongo", "Cajon", "Handpan", "Synthesizer", "Electric Guitar", "Acoustic Guitar", "Organ", "Viola"
    },
    ["Benda yang Wangi"] = {
        "Perfume", "Deodorant", "Soap", "Shampoo", "Conditioner", "Lotion", "Face Cream", "Lip Balm", "Body Scrub", "Essential Oil",
        "Diffuser", "Scented Candle", "Incense", "Rose", "Jasmine", "Lavender", "Ylang-Ylang", "Sandalwood", "Agarwood", "Cinnamon",
        "Vanilla", "Chocolate", "Coffee", "Toast", "Cake", "Orange", "Lemon", "Mint Leaf", "Basil", "Rosemary",
        "Camphor", "Eucalyptus Oil", "Fabric Softener", "Air Freshener", "Car Freshener", "Body Powder", "Hair Oil", "Pomade", "Floor Cleaner", "Dish Soap",
        "Detergent", "Cherry Blossom", "Frangipani", "Tuberose", "Pandan Leaf", "Lemongrass", "Ginger", "Clove", "Cardamom", "Jasmine Tea",
        "Milk Coffee", "Strawberry", "Mango", "Pineapple", "Melon", "Apple", "Olive Oil", "Coconut Oil", "Body Wash", "Cologne",
        "Body Spray", "Aftershave", "Hand Soap", "Hand Sanitizer", "Hand Cream", "Sunscreen", "Face Wash", "Facial Toner", "Face Mask", "Hair Spray",
        "Hair Gel", "Dry Shampoo", "Bath Bomb", "Bath Salts", "Bubble Bath", "Potpourri", "Wax Melt", "Reed Diffuser", "Room Spray", "Linen Spray",
        "Drawer Liner", "Mothballs", "Cedarwood", "Pine", "Peppermint", "Spearmint", "Eucalyptus", "Tea Tree Oil", "Patchouli", "Bergamot",
        "Frankincense", "Myrrh", "Musk", "Amber", "Honeysuckle", "Gardenia", "Lilac", "Lily", "Peony", "Magnolia",
        "Hyacinth", "Freesia", "Sweet Pea", "Carnation", "Hibiscus", "Lotus", "Orchid", "Freshly Cut Grass", "Rain", "Petrichor",
        "Fresh Bread", "Cinnamon Roll", "Cookies", "Brownies", "Apple Pie", "Popcorn", "Bacon", "Barbecue", "Roasted Garlic", "Herbs",
        "Thyme", "Oregano", "Sage", "Nutmeg", "Allspice", "Star Anise", "Saffron", "Peach", "Banana", "Watermelon",
        "Grape", "Cherry", "Lime", "Grapefruit", "Tangerine", "Coconut", "Honey", "Maple Syrup", "Caramel", "New Car",
        "New Book", "Crayons", "Play-Doh", "Clean Laundry", "Dryer Sheets", "Toothpaste", "Mouthwash", "Scented Eraser", "Scented Marker", "Bouquet"
    
        "Guitar", "Piano", "Violin", "Drums", "Flute", "Trumpet", "Harmonica", "Saxophone", "Kolintang", "Sasando", "Accordion", "Double Bass", "Mandolin", "Xylophone", "Clarinet", "Ukulele", "Tambourine", "Harp", "Keyboard", "Bass Guitar", "Cello", "Gong", "Maracas", "Banjo", "Sitar", "Angklung", "Gamelan", "Trombone", "Oboe", "Bassoon", "Piccolo", "Timpani", "Cymbals", "Triangle", "Castanets", "Kalimba", "Didgeridoo", "Bagpipes", "Tabla", "Erhu", "Koto", "Djembe", "Conga", "Bongo", "Cajon", "Handpan", "Synthesizer", "Electric Guitar", "Acoustic Guitar", "Organ"
    },
    ["Film"] = {
        "Avengers: Endgame", "Avatar", "Titanic", "Star Wars", "The Dark Knight", "Inception", "Interstellar", "The Matrix", "The Lord of the Rings", "Harry Potter",
        "Jurassic Park", "The Lion King", "Toy Story", "Finding Nemo", "Up", "WALL-E", "Frozen", "Moana", "Coco", "Soul",
        "Spider-Man", "Iron Man", "Thor", "Captain America", "Black Panther", "Wonder Woman", "Aquaman", "Doctor Strange", "Guardians of the Galaxy", "Deadpool",
        "Joker", "The Godfather", "Pulp Fiction", "Forrest Gump", "Schindler's List", "Gladiator", "Braveheart", "The Shawshank Redemption", "Fight Club", "Goodfellas",
        "Parasite", "Spirited Away", "Princess Mononoke", "My Neighbor Totoro", "Howl's Moving Castle", "Grave of the Fireflies", "One Piece Film: Red", "Demon Slayer: Mugen Train", "Top Gun: Maverick", "The Batman",
        "Oppenheimer", "Barbie", "Wonka", "Fast X", "Transformers", "Indiana Jones", "Mission: Impossible", "Zootopia", "Big Hero 6", "Tangled",
        "Brave", "Wreck-It Ralph", "Maleficent", "Cinderella", "Beauty and the Beast", "The Little Mermaid", "Aladdin", "Despicable Me", "Minions", "Kung Fu Panda",
        "Shrek", "Madagascar", "Ice Age", "Cars", "Monsters, Inc.", "The Incredibles", "Ratatouille", "Inside Out", "Turning Red", "Encanto",
        "Dune", "Dune: Part Two", "Blade Runner 2049", "Arrival", "Mad Max: Fury Road", "John Wick", "The Avengers", "Avengers: Infinity War", "Spider-Man: No Way Home", "Spider-Man: Into the Spider-Verse",
        "Logan", "The Wolverine", "X-Men", "Man of Steel", "Batman Begins", "The Dark Knight Rises", "Justice League", "Suicide Squad", "The Suicide Squad", "Shazam!",
        "The Terminator", "Terminator 2: Judgment Day", "Alien", "Aliens", "Predator", "RoboCop", "Back to the Future", "E.T. the Extra-Terrestrial", "Jaws", "Jurassic World",
        "King Kong", "Godzilla", "Pacific Rim", "The Hobbit", "The Chronicles of Narnia", "Pirates of the Caribbean", "The Hunger Games", "Twilight", "The Maze Runner", "Divergent",
        "The Sixth Sense", "Se7en", "The Silence of the Lambs", "Psycho", "The Shining", "It", "Get Out", "Us", "A Quiet Place", "The Conjuring",
        "Hereditary", "Midsommar", "Scream", "Halloween", "A Nightmare on Elm Street", "Friday the 13th", "The Exorcist", "Saw", "Final Destination", "Zombieland",
        "Shaun of the Dead", "Hot Fuzz", "Superbad", "The Hangover", "Step Brothers", "Anchorman", "Mean Girls", "Clueless", "Legally Blonde", "The Devil Wears Prada",
        "La La Land", "Whiplash", "The Social Network", "The Wolf of Wall Street", "Catch Me If You Can", "Shutter Island", "The Departed", "Django Unchained", "Inglourious Basterds", "Kill Bill",
        "Reservoir Dogs", "No Country for Old Men", "There Will Be Blood", "Fargo", "The Big Lebowski", "1917", "Dunkirk", "Saving Private Ryan", "Hacksaw Ridge", "Full Metal Jacket",
        "Apocalypse Now", "Rocky", "Creed", "The Karate Kid", "Remember the Titans", "Moneyball", "Ford v Ferrari", "Rush", "Gran Turismo", "The Super Mario Bros. Movie",
        "Sonic the Hedgehog", "Detective Pikachu", "Mortal Kombat", "Uncharted", "Tomb Raider", "Resident Evil", "Silent Hill", "Your Name", "Weathering with You", "Suzume",
        "Akira", "Ghost in the Shell", "A Silent Voice", "Ponyo", "Kiki's Delivery Service", "Castle in the Sky", "Nausicaa", "The Boy and the Heron", "Luca", "Cars 2"
    },
    ["Furnitur"] = {
        "Sofa", "Chair", "Dining Table", "Office Desk", "Study Desk", "Wardrobe", "Bookcase", "Bookshelf", "Bed Frame", "Mattress",
        "Nightstand", "Dressing Table", "Standing Mirror", "TV Stand", "Media Console", "Cabinet", "Sideboard", "Bench", "Recliner", "Coffee Table",
        "End Table", "Bar Table", "Bar Stool", "Bean Bag", "Hammock", "Shoe Rack", "Kitchen Island", "Kitchen Cabinet", "Ironing Board", "Towel Rack",
        "Rocking Chair", "Office Chair", "Gaming Chair", "Computer Desk", "Bed", "Bunk Bed", "Daybed", "Entertainment Center", "Display Cabinet", "Pantry Cabinet",
        "Dish Rack", "Living Room Table", "Armchair", "Park Bench", "Folding Table", "Folding Chair", "Coat Rack", "Drawer", "Filing Cabinet", "Podium",
        "Couch", "Sectional Sofa", "Loveseat", "Futon", "Sofa Bed", "Chaise Lounge", "Ottoman", "Footstool", "Pouf", "Accent Chair",
        "Club Chair", "Wingback Chair", "Swivel Chair", "Task Chair", "Ergonomic Chair", "Dining Chair", "Folding Stool", "Step Stool", "Vanity", "Vanity Stool",
        "Dresser", "Chest of Drawers", "Tallboy", "Armoire", "Closet Organizer", "Clothing Rack", "Valet Stand", "Hat Stand", "Umbrella Stand", "Hall Tree",
        "Entryway Bench", "Storage Bench", "Toy Box", "Blanket Chest", "Hope Chest", "Trunk", "Credenza", "Buffet", "Hutch", "China Cabinet",
        "Curio Cabinet", "Liquor Cabinet", "Bar Cart", "Wine Rack", "Baker's Rack", "Console Table", "Accent Table", "Nesting Tables", "Pedestal Table", "Drop-Leaf Table",
        "Card Table", "Picnic Table", "Patio Table", "Patio Chair", "Lounge Chair", "Adirondack Chair", "Porch Swing", "Glider", "Director's Chair", "Bean Bag Chair",
        "King Bed", "Queen Bed", "Twin Bed", "Double Bed", "Crib", "Bassinet", "Cradle", "Toddler Bed", "Canopy Bed", "Four-Poster Bed",
        "Murphy Bed", "Loft Bed", "Trundle Bed", "Waterbed", "Headboard", "Footboard", "Box Spring", "Bedside Table", "Room Divider", "Folding Screen",
        "Coat Hanger", "Magazine Rack", "Newspaper Stand", "Plant Stand", "Telephone Table", "Writing Desk", "Secretary Desk", "Drafting Table", "Standing Desk", "Corner Desk",
        "Reception Desk", "Cubicle", "Locker", "Safe", "Gun Safe", "Storage Cabinet", "Utility Cart", "Rolling Cart", "Shelving Unit", "Wall Shelf"
    
        "Shirt", "Pants", "Underwear", "Socks", "Shoes", "Sandals", "Towel", "Soap", "Shampoo", "Toothbrush", "Toothpaste", "Perfume", "Deodorant", "Cosmetics", "Glasses", "Book", "Laptop", "Charger", "USB Cable", "Power Adapter", "Umbrella", "Jacket", "Hat", "Scarf", "Wallet", "Passport", "Ticket", "Medicine", "Band-Aid", "Nail Clippers", "Comb", "Pocket Mirror", "Sanitary Pad", "Sunscreen", "Lotion", "Face Cream", "Face Mask", "Earphones", "Power Bank", "Camera", "Memory Card", "Pajamas", "Hotel Slippers", "Tissues", "Plastic Bag", "Padlock", "Luggage Tag", "Neck Pillow", "Eye Mask", "Dress Shirt"
    },
    ["Hal yang Tumbuh"] = {
        "Tree", "Flower", "Grass", "Moss", "Mushroom", "Rice Plant", "Corn", "Cassava", "Sweet Potato", "Potato",
        "Carrot", "Radish", "Onion", "Cabbage", "Spinach", "Water Spinach", "Tomato", "Chili Pepper", "Eggplant", "Cucumber",
        "Watermelon", "Melon", "Banana", "Mango", "Papaya", "Pineapple", "Rambutan", "Durian", "Avocado", "Orange",
        "Grape", "Strawberry", "Crystal", "Stalactite", "Stalagmite", "Coral Reef", "Baby", "Child", "Hair", "Nails",
        "Teeth", "Bone", "Muscle", "Plant", "Bush", "Bamboo", "Cactus", "Fern", "Seed", "Sprout",
        "Root", "Leaf", "Stem", "Twig", "Fruit", "Vegetable", "Wheat", "Sugarcane", "Coconut", "Banyan Tree",
        "Rose", "Jasmine", "Orchid", "Beard", "Mustache", "Fur", "Animal", "Cat", "Dog", "Fish",
        "Seedling", "Sapling", "Shrub", "Vine", "Weed", "Dandelion", "Clover", "Algae", "Seaweed", "Kelp",
        "Lichen", "Mold", "Yeast", "Bacteria", "Fungus", "Toadstool", "Truffle", "Sunflower", "Tulip", "Daisy",
        "Lily", "Lavender", "Lotus", "Oak Tree", "Pine Tree", "Maple Tree", "Palm Tree", "Apple Tree", "Cherry Tree", "Willow Tree",
        "Aloe Vera", "Succulent", "Ivy", "Pothos", "Monstera", "Mint", "Basil", "Rosemary", "Thyme", "Oregano",
        "Lettuce", "Broccoli", "Cauliflower", "Peas", "Beans", "Garlic", "Ginger", "Turmeric", "Pumpkin", "Squash",
        "Zucchini", "Blueberry", "Raspberry", "Blackberry", "Cherry", "Peach", "Pear", "Plum", "Lemon", "Lime",
        "Puppy", "Kitten", "Calf", "Foal", "Lamb", "Kid", "Piglet", "Chick", "Duckling", "Tadpole",
        "Caterpillar", "Fingernail", "Toenail", "Eyelash", "Eyebrow", "Skin", "Cell", "Tissue", "Organ", "Tumor",
        "Scab", "Callus", "Horn", "Antler", "Hoof", "Claw", "Feather", "Scale", "Shell", "Pearl",
        "Coral", "Salt Crystal", "Sugar Crystal", "Icicle", "Snowflake", "Sand Dune", "Glacier", "Mountain", "Volcano", "City",
        "Population", "Economy", "Business", "Company", "Account", "Savings", "Interest", "Debt", "Knowledge", "Skill"
    
        "Mario", "Luigi", "Princess Peach", "Bowser", "Toad", "Yoshi", "Wario", "Waluigi", "Rosalina", "Birdo", "Kamek", "Bowser Jr", "Koopa Troopa", "Goomba", "Boo", "Chain Chomp", "Lakitu", "Bullet Bill", "Thwomp", "Link"
    },
    ["Hal-hal Musim Panas"] = {
        "Beach", "Sun", "Heat", "Ice Cream", "Swimming Pool", "Swimsuit", "Sunglasses", "Sun Hat", "Beach Umbrella", "Flip-Flops",
        "Sunscreen", "Surfing", "Snorkeling", "Scuba Diving", "Jet Ski", "Banana Boat", "Parasailing", "Beach Volleyball", "Frisbee", "Water Balloon",
        "Water Gun", "Barbecue", "Picnic", "Fresh Juice", "Young Coconut", "Iced Coconut", "Lemonade", "Watermelon", "Mango", "Pineapple",
        "Sunflower", "Butterfly", "Dragonfly", "Mosquito", "Fan", "Air Conditioner", "Refrigerator", "Vacation", "Camping", "Music Festival",
        "Carnival", "Beach Sand", "Waves", "Ocean", "Ice Cubes", "Iced Tea", "Iced Orange Juice", "T-Shirt", "Shorts", "Bikini",
        "Sunblock", "Sandcastle", "Seashell", "Crab", "Starfish", "Boat", "Cruise Ship", "Water Park", "Summer Camp", "Road Trip",
        "Hammock", "Lawn Chair", "Sprinkler", "Slip 'N Slide", "Kiddie Pool", "Floatie", "Pool Noodle", "Beach Ball", "Beach Towel", "Boardwalk",
        "Pier", "Lighthouse", "Sailboat", "Kayak", "Canoe", "Paddleboard", "Fishing", "Hiking", "Stargazing", "Bonfire",
        "Campfire", "S'mores", "Fireworks", "Sparklers", "Fireflies", "Cicadas", "Bees", "Wasps", "Ants", "Sunburn",
        "Tan", "Tanning Lotion", "Aloe Vera", "Sweat", "Heatwave", "Humidity", "Thunderstorm", "Rainbow", "Clear Sky", "Blue Sky",
        "Long Days", "Summer Solstice", "School Break", "Summer Vacation", "Garden", "Fresh Fruit", "Berries", "Strawberries", "Blueberries", "Raspberries",
        "Cherries", "Peaches", "Corn on the Cob", "Hot Dogs", "Hamburgers", "Potato Salad", "Coleslaw", "Iced Coffee", "Cold Brew", "Smoothie",
        "Milkshake", "Popsicle", "Snow Cone", "Slushie", "Frozen Yogurt", "Gelato", "Sorbet", "Sundae", "Tank Top", "Sundress",
        "Sandals", "Visor", "Baseball Cap", "Trunks", "Rash Guard", "Goggles", "Snorkel Mask", "Flippers", "Life Jacket", "Cooler",
        "Ice Chest", "Thermos", "Water Bottle", "Lawnmower", "Gardening", "Outdoor Concert", "Drive-In Movie", "Fair", "Amusement Park", "Roller Coaster",
        "Ferris Wheel", "Cotton Candy", "Funnel Cake", "Lemonade Stand", "Car Wash", "Convertible", "Bicycle", "Skateboard", "Rollerblades", "Splash Pad"
    
        "Shirt", "Pants", "Underwear", "Socks", "Shoes", "Towel", "Soap", "Shampoo", "Toothbrush", "Toothpaste", "Perfume", "Deodorant", "Cosmetics", "Glasses", "Book", "Laptop", "Charger", "USB Cable", "Power Adapter", "Umbrella", "Jacket", "Hat", "Scarf", "Wallet", "Passport", "Ticket", "Medicine", "Band-Aid", "Nail Clippers", "Comb", "Pocket Mirror", "Sanitary Pad", "Lotion", "Face Cream", "Face Mask", "Earphones", "Power Bank", "Camera", "Memory Card", "Pajamas"
    },
    ["Hobi"] = {
        "Reading", "Writing", "Painting", "Drawing", "Photography", "Videography", "Music", "Singing", "Dancing", "Cooking",
        "Gardening", "Fishing", "Hiking", "Camping", "Traveling", "Cycling", "Swimming", "Running", "Yoga", "Meditation",
        "Chess", "Gaming", "Stamp Collecting", "Coin Collecting", "Action Figure Collecting", "Book Collecting", "Origami", "Crafting", "Sewing", "Knitting",
        "Crocheting", "Baking", "Fishkeeping", "Birdwatching", "Astronomy", "Coding", "Robotics", "Graphic Design", "Sports", "Soccer",
        "Basketball", "Badminton", "Tennis", "Golf", "Archery", "Horseback Riding", "Scuba Diving", "Surfing", "Skateboarding", "Playing Guitar",
        "Playing Piano", "Playing Drums", "Watching Movies", "Watching Anime", "Card Collecting", "Building Lego", "Calligraphy", "Sculpting", "Pottery", "Language Learning",
        "Poetry", "Blogging", "Video Editing", "Cosplay", "Karaoke", "Billiards", "Bowling", "Jogging", "Weightlifting", "Bodybuilding",
        "CrossFit", "Pilates", "Martial Arts", "Karate", "Judo", "Taekwondo", "Boxing", "Kickboxing", "Fencing", "Rock Climbing",
        "Bouldering", "Parkour", "Kayaking", "Canoeing", "Sailing", "Paddleboarding", "Skiing", "Snowboarding", "Ice Skating", "Roller Skating",
        "Snorkeling", "Hunting", "Foraging", "Mushroom Hunting", "Geocaching", "Metal Detecting", "Woodworking", "Carpentry", "Metalworking", "Blacksmithing",
        "Jewelry Making", "Candle Making", "Soap Making", "Scrapbooking", "Journaling", "Bullet Journaling", "Sketching", "Digital Art", "Animation", "3D Modeling",
        "3D Printing", "Electronics", "Arduino", "Drone Flying", "RC Cars", "Model Building", "Model Trains", "Puzzles", "Crossword Puzzles", "Sudoku",
        "Rubik's Cube", "Board Games", "Card Games", "Poker", "Magic Tricks", "Juggling", "Stand-Up Comedy", "Acting", "Theater", "Improv",
        "Playing Violin", "Playing Flute", "Playing Saxophone", "Playing Ukulele", "DJing", "Music Production", "Beatboxing", "Podcasting", "Streaming", "Vlogging",
        "Photo Editing", "Grilling", "Barbecuing", "Mixology", "Coffee Brewing", "Tea Tasting", "Wine Tasting", "Homebrewing", "Beekeeping", "Aquascaping",
        "Bonsai", "Flower Arranging", "Interior Design", "Fashion Design", "Thrifting", "Antiquing", "Volunteering", "Genealogy", "Stargazing", "Birding"
    
        "Macet", "Ban Kempes", "Ketiduran", "Alarm Tidak Berbunyi", "Ketinggalan Bus", "Hujan Deras", "Lupa Barang", "Sakit Perut", "Tidak Bisa Parkir", "Kunci Ketinggalan", "HP Mati", "GPS Salah Arah", "Kecelakaan di Jalan", "Antrian Panjang", "Lift Rusak", "Ketinggalan Kereta", "Bensin Habis", "Mogok di Jalan", "Salah Rute", "Kucing Kabur", "Harus Balik ke Rumah", "Terlambat Bangun", "Baju Belum Kering", "Lupa Ada Acara", "Sinyal Merah Terus", "Hewan Menyebrang Jalan", "Jalan Ditutup", "Demonstrasi", "Banjir", "Kabut Tebal", "Sepatu Putus", "Rambut Basah", "Makanan Tumpah ke Baju", "Bertemu Teman Lama", "Antrian ATM Panjang", "Warung Tutup", "Salah Ambil Jalan", "Terlalu Lama di Toilet", "Handphone Hilang", "Harus Jemput Seseorang"
    },
    ["Pekerjaan Rumah"] = {
        "Doing Laundry", "Ironing Clothes", "Sweeping", "Mopping", "Washing Dishes", "Cooking", "Grocery Shopping", "Cleaning the Bathroom", "Cleaning the Kitchen", "Taking Out the Trash",
        "Watering Plants", "Mowing the Lawn", "Weeding", "Cleaning Windows", "Cleaning Mirrors", "Making the Bed", "Folding Clothes", "Putting Away Clothes", "Organizing the Closet", "Cleaning the Refrigerator",
        "Cleaning the Air Conditioner", "Cleaning the Fan", "Cleaning the Sofa", "Vacuuming the Carpet", "Vacuuming", "Dusting", "Scrubbing the Bathtub", "Cleaning the Toilet", "Changing a Light Bulb", "Paying Bills",
        "Feeding Pets", "Painting Walls", "Cleaning the Roof", "Cleaning Gutters", "Cleaning the Pool", "Hanging Laundry", "Taking Down Laundry", "Tidying Toys", "Organizing Books", "Washing Shoes",
        "Washing the Motorcycle", "Washing the Car", "Removing Cobwebs", "Wiping the Table", "Refilling Water Jug", "Cooking Rice", "Preparing Breakfast", "Cleaning the Stove", "Cleaning the Sink", "Locking Doors",
        "Unloading the Dishwasher", "Loading the Dishwasher", "Drying Dishes", "Wiping Counters", "Sanitizing Surfaces", "Scrubbing the Floor", "Polishing Furniture", "Cleaning the Oven", "Cleaning the Microwave", "Defrosting the Freezer",
        "Organizing the Pantry", "Meal Prepping", "Baking", "Setting the Table", "Clearing the Table", "Composting", "Recycling", "Sorting Mail", "Shredding Paper", "Filing Documents",
        "Budgeting", "Changing Bedsheets", "Washing Pillows", "Fluffing Pillows", "Washing Curtains", "Dusting Blinds", "Sweeping the Porch", "Raking Leaves", "Shoveling Snow", "Salting the Driveway",
        "Trimming Hedges", "Pruning Trees", "Planting Flowers", "Fertilizing the Lawn", "Walking the Dog", "Cleaning the Litter Box", "Bathing the Dog", "Brushing Pets", "Cleaning the Fish Tank", "Cleaning Birdcages",
        "Decluttering", "Donating Old Clothes", "Repairing Faucets", "Unclogging Drains", "Testing Smoke Detectors", "Replacing Air Filters", "Sweeping the Garage", "Organizing Tools", "Polishing Silver", "Washing Windowsills"
    
        "Head", "Hair", "Forehead", "Eyebrow", "Eye", "Nose", "Ear", "Cheek", "Lip", "Mouth", "Tooth", "Tongue", "Chin", "Neck", "Shoulder", "Chest", "Stomach", "Waist", "Hip", "Back", "Arm", "Elbow", "Wrist", "Hand", "Palm", "Finger", "Nail", "Thigh", "Knee", "Calf", "Ankle", "Foot", "Sole", "Toe", "Heel", "Eyelash", "Nose Hair", "Adam's Apple", "Rib", "Spine", "Buttocks", "Armpit", "Pulse", "Blood Vessel", "Skin", "Muscle", "Bone", "Joint", "Skull", "Brain", "Bone Marrow", "Nerve", "Heart", "Lung", "Liver", "Gallbladder", "Pancreas", "Spleen", "Kidney", "Bladder", "Large Intestine", "Small Intestine", "Appendix", "Esophagus", "Thyroid", "Tonsil", "Throat", "Tendon", "Ligament", "Eyelid", "Eyeball", "Jaw", "Gums", "Palate", "Collarbone", "Shin", "Thumb", "Index Finger", "Middle Finger", "Ring Finger", "Pinky Finger", "Knuckle", "Upper Arm", "Forearm", "Bicep", "Tricep", "Femur", "Kneecap", "Blood", "Scalp", "Temple", "Nostril", "Earlobe", "Eardrum", "Pupil", "Iris", "Cornea", "Retina", "Optic Nerve", "Tear Duct"
    },
    ["Rasa Es Krim"] = {
        "Chocolate", "Vanilla", "Strawberry", "Mint Chocolate Chip", "Cookies and Cream", "Butterscotch", "Caramel", "Peanut", "Almond", "Pistachio",
        "Hazelnut", "Tiramisu", "Matcha", "Taro", "Ube", "Durian", "Mango", "Pineapple", "Coconut", "Pandan",
        "Melon", "Watermelon", "Lychee", "Rambutan", "Avocado", "Rocky Road", "Neapolitan", "Lemon", "Blueberry", "Raspberry",
        "Blackberry", "Cherry", "Peach", "Apricot", "Bubblegum", "Cotton Candy", "Red Velvet", "Cheesecake", "Brownie", "KitKat",
        "Oreo", "Nutella", "Salted Caramel", "Lavender", "Rose", "Jasmine", "Coffee", "Mocha", "Green Tea", "Orange",
        "Banana", "Grape", "Passion Fruit", "Guava", "Soursop", "Mung Bean", "Red Bean", "Palm Sugar", "White Chocolate", "Dark Chocolate",
        "French Vanilla", "Vanilla Bean", "Dutch Chocolate", "Fudge Brownie", "Chocolate Chip", "Double Chocolate", "Triple Chocolate", "Cookie Dough", "Chocolate Chip Cookie Dough", "Peanut Butter Cup",
        "Peanut Butter", "Reese's", "Snickers", "Twix", "Butter Pecan", "Pralines and Cream", "Maple Walnut", "Black Walnut", "Macadamia Nut", "Toasted Almond",
        "Rum Raisin", "Eggnog", "Cinnamon", "Pumpkin Spice", "Gingerbread", "Peppermint", "Peppermint Bark", "Candy Cane", "Birthday Cake", "Cake Batter",
        "Funfetti", "Carrot Cake", "Apple Pie", "Key Lime Pie", "Lemon Meringue", "Banana Split", "Banana Pudding", "Strawberry Cheesecake", "Blueberry Cheesecake", "Cherry Garcia",
        "Black Cherry", "Amaretto Cherry", "Toasted Coconut", "Pina Colada", "Tropical", "Papaya", "Kiwi", "Lime", "Key Lime", "Grapefruit",
        "Blood Orange", "Orange Creamsicle", "Dreamsicle", "Root Beer Float", "Cola", "Blue Raspberry", "Sour Apple", "Tutti Frutti", "Rainbow Sherbet", "Superman",
        "Moon Mist", "Tiger Tail", "Spumoni", "Stracciatella", "Pistachio Almond", "Espresso", "Cappuccino", "Irish Cream", "Kahlua", "Honey",
        "Honey Lavender", "Earl Grey", "Chai", "Thai Tea", "Hojicha", "Black Sesame", "Sweet Corn", "Avocado Chocolate", "Olive Oil", "Dulce de Leche"
    
        "Apple", "Carrot", "Spinach", "Tomato", "Broccoli", "Eggplant", "Cucumber", "Green Beans", "Shallot", "Garlic", "Longan", "Celery", "Cabbage", "Pumpkin", "Snake Fruit", "Water Spinach", "Mustard Greens", "Corn", "Potato", "Chili Pepper", "Pear", "Jackfruit", "Starfruit", "Water Apple", "Dragon Fruit", "Mangosteen", "Persimmon", "Plum", "Olive", "Date", "Jicama", "Sweet Potato", "Chayote", "Butternut Squash", "Bitter Melon", "Bell Pepper", "Asparagus", "Radish", "Bamboo Shoot", "Scallion", "Mushroom", "Oyster Mushroom", "Wood Ear Mushroom", "Cauliflower", "Lettuce", "Zucchini", "Ginger", "Turmeric", "Galangal", "Pea", "Okra", "Edamame", "Pomegranate", "Ambarella", "Sapodilla", "Breadfruit", "Cempedak", "Cassava", "Beet", "Tangerine"
    },
        ["Hal yang Menjijikkan"] = {
        "Poop", "Feces", "Animal Waste", "Cat Poop", "Dog Poop", "Bird Poop", "Vomit", "Mucus", 
        "Snot", "Phlegm", "Spit", "Saliva", "Sweat", "Earwax", "Urine", "Pee", "Pus", "Blood", 
        "Mold", "Rotten Food", "Spoiled Milk", "Rotten Eggs", "Rotten Meat", "Garbage", "Trash", 
        "Sewage", "Raw Sewage", "Clogged Toilet", "Dirty Diaper", "Cockroach", "Maggot", "Fly", 
        "Mosquito", "Rat", "Sewer Rat", "Worm", "Leech", "Slug", "Dung Beetle", "Flea", "Tick", 
        "Head Lice", "Bedbug", "Hairball", "Clogged Drain", "Slime", "Pond Scum", "Dirty Socks", 
        "Smelly Feet", "Bad Breath", "Body Odor", "Fart", "Flatulence", "Burp", "Booger", "Scab", 
        "Blister", "Pimple", "Blackhead", "Dandruff", "Toe Jam", "Dirty Underwear", "Stinky Shoes", 
        "Mildew", "Algae", "Rotten Fish", "Roadkill", "Dead Animal", "Carcass", "Compost", 
        "Manure", "Fertilizer", "Mud", "Swamp Water", "Stagnant Water", "Greasy Sink", 
        "Dirty Dishes", "Moldy Bread", "Sour Milk", "Curdled Milk", "Rotten Fruit", 
        "Rotten Vegetables", "Slimy Lettuce", "Bruised Banana", "Old Grease", "Hair in Food", 
        "Bug in Food", "Spitball", "Chewed Gum", "Used Tissue", "Used Band-Aid", "Dirty Sponge", 
        "Stinky Rag", "Moldy Shower", "Rusty Water", "Port-a-Potty", "Public Restroom", "Landfill", 
        "Dumpster", "Sludge", "Sampah", "Kotoran", "Muntah", "Ingus", "Lendir", "Lumpur", 
        "Cairan Busuk", "Bau Kaki", "Bau Ketiak", "Telur Busuk", "Daging Busuk", "Susu Basi", 
        "Jamur pada Makanan", "Kecoa", "Lalat", "Belatung", "Cacing", "Lintah", "Laba-Laba Besar", 
        "Lipan", "Kutu", "Tungau", "Kotoran Hewan", "Bau Selokan", "Air Kotor", "Toilet Kotor", 
        "Comberan", "Bangkai", "Nanah", "Darah Beku", "Kotoran Hidung", "Kotoran Telinga", 
        "Kulit Mengelupas", "Luka Bernanah", "Siput Lendir", "Katak Berbisa", "Ular Berbisa", 
        "Sampah Organik", "Minyak Jelantah", "Limbah Pabrik"
    
        "WhatsApp", "Instagram", "TikTok", "Facebook", "YouTube", "Shopee", "Tokopedia", "Gojek", "Grab", "Google", "Chrome", "Gmail", "Google Maps", "Spotify", "Netflix", "Discord", "Telegram", "Zoom", "Pinterest", "LinkedIn", "Snapchat", "Duolingo", "Messenger", "CapCut", "Canva", "Roblox", "Twitch", "Reddit", "Twitter", "X", "Waze", "Lazada", "Traveloka", "OVO", "GoPay", "Dana", "Microsoft Teams", "Notion", "Trello", "Slack", "Figma", "Photoshop", "Lightroom", "Shazam", "SoundCloud", "Threads", "Signal", "Viber", "Line", "KakaoTalk", "WeChat", "Skype", "FaceTime", "Vimeo", "Bilibili", "Crunchyroll", "Disney+", "Apple TV", "Prime Video", "Tumblr"
    },
    ["Barang di Supermarket"] = {
        "Rice", "Cooking Oil", "Sugar", "Salt", "Flour", "Eggs", "Milk", "Bread", "Butter", "Cheese",
        "Yogurt", "Cereal", "Oatmeal", "Pasta", "Noodles", "Instant Noodles", "Canned Tuna", "Canned Soup", "Canned Beans", "Tomato Sauce",
        "Ketchup", "Mayonnaise", "Mustard", "Soy Sauce", "Vinegar", "Olive Oil", "Coffee", "Tea", "Juice", "Soda",
        "Bottled Water", "Chips", "Cookies", "Crackers", "Chocolate", "Candy", "Ice Cream", "Frozen Pizza", "Frozen Vegetables", "Chicken",
        "Beef", "Pork", "Fish", "Shrimp", "Sausage", "Bacon", "Ham", "Tofu", "Tempeh", "Apples",
        "Bananas", "Oranges", "Grapes", "Strawberries", "Watermelon", "Tomatoes", "Potatoes", "Onions", "Garlic", "Carrots",
        "Broccoli", "Spinach", "Lettuce", "Cucumbers", "Bell Peppers", "Mushrooms", "Soap", "Shampoo", "Conditioner", "Toothpaste",
        "Toothbrush", "Deodorant", "Lotion", "Toilet Paper", "Paper Towels", "Tissues", "Napkins", "Laundry Detergent", "Fabric Softener", "Dish Soap",
        "Sponges", "Trash Bags", "Aluminum Foil", "Plastic Wrap", "Ziploc Bags", "Bleach", "All-Purpose Cleaner", "Glass Cleaner", "Floor Cleaner", "Air Freshener",
        "Batteries", "Light Bulbs", "Pet Food", "Dog Food", "Cat Food", "Cat Litter", "Baby Diapers", "Baby Wipes", "Baby Formula", "Sanitary Pads",
        "Razor", "Shaving Cream", "Mouthwash", "Dental Floss", "Hand Sanitizer", "Band-Aids", "Vitamins", "Painkillers", "Peanut Butter", "Jam",
        "Honey", "Maple Syrup", "Pancake Mix", "Baking Powder", "Baking Soda", "Yeast", "Vanilla Extract", "Spices", "Black Pepper", "Cinnamon",
        "Chili Powder", "Curry Powder", "Bouillon Cubes", "Broth", "Stock", "Nuts", "Almonds", "Peanuts", "Raisins", "Popcorn",
        "Pretzels", "Granola Bars", "Energy Drinks", "Sports Drinks", "Sparkling Water", "Ice Cubes", "Frozen Fries", "Chicken Nuggets", "Waffles", "Bagels",
        "Muffins", "Donuts", "Cake", "Pie", "Deli Meat", "Sliced Cheese", "Cream Cheese", "Sour Cream", "Heavy Cream", "Condensed Milk"
    
        "Desk", "Chair", "Whiteboard", "Marker", "Whiteboard Eraser", "Textbook", "Notebook", "Pencil", "Pen", "Ruler", "Eraser", "Pencil Sharpener", "Compass", "Protractor", "Calculator", "Globe", "World Map", "Projector", "Projector Screen", "Computer", "Laptop", "Printer", "Bookcase", "Bookshelf", "Backpack", "Pencil Case", "Trash Can", "Wall Clock", "Calendar", "Flag", "Bulletin Board", "Poster", "Attendance Sheet", "Report Card", "Exam Paper", "Stapler", "Scissors", "Tape", "Glue", "Paper", "Envelope", "Fan", "Air Conditioner", "Chalk", "Broom", "Duster", "Window", "Door", "Lamp", "Teacher's Desk"
    },
    ["Benda di Kulkas"] = {
        "Milk", "Eggs", "Butter", "Cheese", "Yogurt", "Juice", "Water Bottle", "Soda", "Leftovers", "Chicken",
        "Beef", "Fish", "Vegetables", "Fruits", "Apples", "Oranges", "Grapes", "Strawberries", "Carrots", "Lettuce",
        "Spinach", "Broccoli", "Tomatoes", "Cucumbers", "Bell Peppers", "Mushrooms", "Ketchup", "Mayonnaise", "Mustard", "Salad Dressing",
        "Jam", "Jelly", "Pickles", "Olives", "Tofu", "Bacon", "Sausage", "Ham", "Deli Meat", "Cream Cheese",
        "Sour Cream", "Heavy Cream", "Whipped Cream", "Coffee Creamer", "Soy Milk", "Almond Milk", "Oat Milk", "Lemon", "Lime", "Herbs",
        "Cilantro", "Parsley", "Green Onions", "Ginger", "Garlic", "Chili Peppers", "Soy Sauce", "Hot Sauce", "BBQ Sauce", "Maple Syrup",
        "Chocolate Syrup", "Hummus", "Salsa", "Guacamole", "Pesto", "Cookie Dough", "Pudding", "Jell-O", "Cake", "Pie",
        "Cheesecake", "Chocolate", "Fresh Pasta", "Tortillas", "Bread", "Bagels", "Yeast", "Baking Soda", "Ice Cubes", "Ice Cream",
        "Frozen Pizza", "Frozen Vegetables", "Frozen Fruit", "Frozen Meat", "Frozen Fish", "Chicken Nuggets", "French Fries", "Waffles", "Popsicles", "Sorbet",
        "Gelato", "Ice Pack", "Medicine", "Eye Drops", "Face Mask", "Skincare", "Aloe Vera", "Nail Polish", "Film Roll", "Batteries",
        "Water Pitcher", "Brita Filter", "Beer", "Wine", "Champagne", "Iced Tea", "Iced Coffee", "Cold Brew", "Smoothie", "Coconut Water",
        "Kombucha", "Probiotics", "Yakult", "Tupperware", "Glass Container", "Plastic Wrap", "Aluminum Foil", "Ziploc Bag", "Egg Carton", "Crisper Drawer",
        "Shelves", "Door Rack", "Light Bulb", "Thermometer", "Water Filter", "Ice Maker", "Ice Tray", "Coleslaw", "Potato Salad", "Macaroni Salad",
        "Soup", "Stew", "Curry", "Rice", "Noodles", "Pizza", "Sandwich", "Wrap", "Burrito", "Sushi"
    
        "Shirt", "Pants", "Underwear", "Socks", "Shoes", "Sandals", "Towel", "Soap", "Shampoo", "Toothbrush", "Toothpaste", "Perfume", "Deodorant", "Cosmetics", "Glasses", "Book", "Laptop", "Charger", "USB Cable", "Power Adapter", "Umbrella", "Jacket", "Hat", "Scarf", "Wallet", "Passport", "Ticket", "Band-Aid", "Nail Clippers", "Comb", "Pocket Mirror", "Sanitary Pad", "Sunscreen", "Lotion", "Face Cream", "Earphones", "Power Bank", "Camera", "Memory Card", "Pajamas", "Hotel Slippers", "Tissues", "Plastic Bag", "Padlock", "Luggage Tag", "Neck Pillow", "Eye Mask", "Dress Shirt", "T-Shirt", "Trousers", "Shorts", "Skirt", "Dress", "Raincoat", "Gloves", "Sneakers", "Flip-Flops", "Blanket", "Makeup Pouch", "ID Card"
    },
    ["Benda di Mobil"] = {
        "Steering Wheel", "Seatbelt", "Seat", "Dashboard", "Speedometer", "Fuel Gauge", "Gear Shift", "Handbrake", "Gas Pedal", "Brake Pedal",
        "Clutch Pedal", "Rearview Mirror", "Side Mirror", "Windshield", "Windshield Wipers", "Headlights", "Taillights", "Turn Signals", "Horn", "Airbag",
        "Radio", "Stereo", "Speaker", "Air Conditioner", "Heater", "Vent", "Glove Compartment", "Center Console", "Cup Holder", "Sun Visor",
        "Door Handle", "Window Switch", "Door Lock", "Floor Mat", "Trunk", "Spare Tire", "Jack", "Lug Wrench", "Jumper Cables", "First Aid Kit",
        "Flashlight", "Car Charger", "USB Cable", "Phone Mount", "GPS", "Dashcam", "Air Freshener", "Tissues", "Trash Can", "Umbrella",
        "Sunglasses", "Driver's License", "Registration", "Insurance Card", "Owner's Manual", "Coins", "Parking Pass", "Toll Tag", "Key", "Key Fob",
        "Ignition", "Push Start Button", "Odometer", "Tachometer", "Hazard Button", "Defroster", "Cruise Control", "Headrest", "Armrest", "Child Seat",
        "Booster Seat", "Seat Cover", "Steering Wheel Cover", "Shift Knob", "Pedals", "Carpet", "Roof", "Sunroof", "Moonroof", "Door",
        "Window", "Tire", "Wheel", "Rim", "Hubcap", "Brake", "Engine", "Battery", "Radiator", "Alternator",
        "Spark Plug", "Oil Filter", "Air Filter", "Fuel Tank", "Fuel Cap", "Exhaust Pipe", "Muffler", "Catalytic Converter", "Bumper", "Hood",
        "Fender", "Grille", "License Plate", "Antenna", "Spoiler", "Roof Rack", "Tow Hitch", "Ice Scraper", "Snow Brush", "Blanket",
        "Water Bottle", "Snacks", "Hand Sanitizer", "Wet Wipes", "Napkins", "Pen", "Notebook", "Map", "Tire Pressure Gauge", "Emergency Triangle",
        "Fire Extinguisher", "Tow Rope", "Tool Kit", "Screwdriver", "Pliers", "Duct Tape", "Fuses", "Motor Oil", "Coolant", "Windshield Washer Fluid",
        "Aux Cable", "Bluetooth Adapter", "CD", "Pillows", "Shopping Bags", "Luggage", "Backpack", "Gym Bag", "Stroller", "Pet Carrier"
    
        "Diamond", "Gold Bar", "Luxury Watch", "Sports Car", "Yacht", "Private Jet", "Helicopter", "Private Island", "Penthouse", "Luxury Villa", "Rare Painting", "Pearl", "Sapphire", "Ruby", "Emerald", "Rolex Watch", "Hermes Bag", "Louis Vuitton Bag", "Designer Shoes", "Gold Jewelry", "Diamond Necklace", "Diamond Ring", "Diamond Bracelet", "Lamborghini", "Ferrari", "Bugatti", "Rolls-Royce", "Cruise Ship", "Palace", "Mansion", "Art Collection", "Vintage Wine", "Caviar", "Truffle", "Persian Rug", "Grand Piano", "Crystal", "Fine China", "Meteorite", "Luxury Perfume", "Chanel Bag", "Dior Bag", "Prada Bag", "Gucci Bag", "Patek Philippe Watch", "Richard Mille Watch", "Supercar", "Hypercar", "Gold", "Platinum", "Crown", "Tiara", "Castle", "Limousine", "Porsche", "Bentley", "Aston Martin", "McLaren", "Antique Statue", "Antiques"
    },
    ["Pujian"] = {
        "Smart", "Beautiful", "Handsome", "Kind", "Friendly", "Generous", "Honest", "Brave", "Strong", "Funny",
        "Creative", "Talented", "Hardworking", "Diligent", "Polite", "Respectful", "Thoughtful", "Caring", "Compassionate", "Empathetic",
        "Patient", "Calm", "Cheerful", "Optimistic", "Positive", "Confident", "Charming", "Charismatic", "Elegant", "Graceful",
        "Stylish", "Cool", "Awesome", "Amazing", "Incredible", "Fantastic", "Wonderful", "Brilliant", "Genius", "Clever",
        "Wise", "Insightful", "Knowledgeable", "Skilled", "Capable", "Competent", "Efficient", "Organized", "Reliable", "Trustworthy",
        "Loyal", "Dedicated", "Passionate", "Enthusiastic", "Energetic", "Inspiring", "Motivating", "Supportive", "Helpful", "Understanding",
        "Forgiving", "Humble", "Modest", "Sincere", "Genuine", "Authentic", "Unique", "Special", "Extraordinary", "Remarkable",
        "Outstanding", "Exceptional", "Phenomenal", "Magnificent", "Splendid", "Superb", "Terrific", "Marvelous", "Fabulous", "Gorgeous",
        "Stunning", "Radiant", "Lovely", "Cute", "Adorable", "Sweet", "Warm", "Welcoming", "Hospitable", "Courteous",
        "Tactful", "Diplomatic", "Articulate", "Eloquent", "Persuasive", "Witty", "Hilarious", "Entertaining", "Adventurous", "Bold",
        "Courageous", "Fearless", "Resilient", "Determined", "Ambitious", "Driven", "Focused", "Disciplined", "Punctual", "Responsible",
        "Mature", "Fair", "Just", "Open-Minded", "Tolerant", "Accepting", "Encouraging", "Uplifting", "Refreshing", "Innovative",
        "Imaginative", "Artistic", "Musical", "Athletic", "Agile", "Quick-Witted", "Sharp", "Observant", "Perceptive", "Intuitive",
        "Resourceful", "Versatile", "Adaptable", "Flexible", "Cooperative", "Team Player", "Leader", "Role Model", "Hero", "Legend"
    
        "Head", "Hair", "Forehead", "Eyebrow", "Eye", "Nose", "Ear", "Cheek", "Lip", "Mouth", "Tooth", "Tongue", "Chin", "Neck", "Shoulder", "Chest", "Stomach", "Waist", "Hip", "Back", "Arm", "Elbow", "Wrist", "Hand", "Palm", "Finger", "Nail", "Thigh", "Knee", "Calf", "Ankle", "Foot", "Sole", "Toe", "Heel", "Eyelash", "Nose Hair", "Adam's Apple", "Rib", "Spine", "Buttocks", "Armpit", "Pulse", "Blood Vessel", "Skin", "Muscle", "Bone", "Joint", "Skull", "Brain", "Bone Marrow", "Nerve", "Heart", "Lung", "Liver", "Gallbladder", "Pancreas", "Spleen", "Kidney", "Bladder"
    },
    ["Rutinitas Sebelum Tidur"] = {
        "Brushing Teeth", "Washing Face", "Taking a Shower", "Taking a Bath", "Skincare", "Putting on Pajamas", "Turning Off Lights", "Setting an Alarm", "Charging Phone", "Reading a Book",
        "Praying", "Meditating", "Stretching", "Drinking Water", "Drinking Warm Milk", "Drinking Herbal Tea", "Locking Doors", "Closing Curtains", "Closing Windows", "Turning on the Fan",
        "Turning on the Air Conditioner", "Fluffing Pillows", "Getting Under the Covers", "Listening to Music", "Listening to a Podcast", "Listening to White Noise", "Journaling", "Writing a Diary", "Checking Tomorrow's Schedule", "Packing Bag for Tomorrow",
        "Choosing Clothes for Tomorrow", "Taking off Makeup", "Moisturizing", "Applying Lip Balm", "Applying Hand Cream", "Combing Hair", "Braiding Hair", "Putting on a Hair Bonnet", "Taking off Glasses", "Taking out Contact Lenses",
        "Taking off Jewelry", "Taking off Watch", "Taking Medicine", "Taking Vitamins", "Flossing", "Using Mouthwash", "Washing Feet", "Using the Restroom", "Checking Social Media", "Watching YouTube",
        "Watching TV", "Watching a Movie", "Chatting with Family", "Saying Goodnight", "Kissing Goodnight", "Hugging a Pillow", "Cuddling a Stuffed Animal", "Cuddling Pets", "Feeding Pets", "Letting the Dog Out",
        "Turning on Nightlight", "Lighting a Scented Candle", "Turning on Diffuser", "Spraying Lavender Mist", "Putting on Eye Mask", "Putting in Earplugs", "Turning on Humidifier", "Closing the Bedroom Door", "Checking the Thermostat", "Turning off the TV",
        "Turning off the Computer", "Dimming the Lights", "Deep Breathing", "Progressive Muscle Relaxation", "Counting Sheep", "Daydreaming", "Reflecting on the Day", "Practicing Gratitude", "Yawning", "Closing Eyes"
    
        "Waking Up", "Eating Breakfast", "Drinking Coffee", "Drinking Tea", "Making the Bed", "Getting Dressed", "Putting on Shoes", "Warming Up", "Morning Exercise", "Jogging", "Checking Phone", "Reading the News", "Checking the Weather", "Packing a Bag", "Going to Work", "Going to School", "Preparing Breakfast", "Putting on Uniform", "Opening the Window", "Saying Goodbye", "Turning on Lights", "Cooking", "Washing Dishes", "Sweeping", "Mopping", "Watering Plants", "Reading the Newspaper", "Warming Up the Car", "Refueling", "Taking the Bus", "Taking the Train", "Jump Rope", "Push-Ups", "Sit-Ups", "Yoga", "Turning Off the Alarm", "Opening the Curtains", "Applying Deodorant", "Putting on Perfume", "Tying Shoelaces", "Putting on a Watch", "Grabbing Keys", "Grabbing Wallet", "Checking Messages", "Checking Emails", "Brewing Coffee", "Making Tea", "Eating Bread", "Frying Eggs", "Eating Fruit", "Taking Out the Trash", "Locking the Door", "Fastening Seatbelt", "Walking to School", "Filling Water Bottle", "Putting on a Jacket", "Grabbing an Umbrella", "Smiling", "Snoozing Alarm", "Sitting Up", "Putting on Slippers", "Going to the Bathroom", "Flushing the Toilet", "Washing Hands", "Shaving", "Applying Moisturizer", "Applying Sunscreen", "Doing Makeup", "Blow-Drying Hair", "Styling Hair", "Ironing Clothes", "Choosing an Outfit", "Putting on Socks", "Putting on Glasses", "Putting in Contact Lenses", "Drinking Orange Juice", "Eating Cereal", "Making Toast", "Flipping Pancakes", "Making a Smoothie", "Packing Lunch", "Cleaning the Kitchen", "Wiping the Counter", "Checking the Calendar", "Making a To-Do List", "Watching Morning TV", "Walking the Dog", "Cleaning the Litter Box", "Checking Traffic", "Starting the Engine", "Driving to Work", "Riding a Bike", "Commuting", "Greeting Coworkers", "Greeting Classmates", "Clocking In", "Opening Laptop", "Starting the Day", "Taking Deep Breaths", "Sun Salutation", "Drinking Warm Lemon Water", "Taking Probiotics", "Rinsing Mouth", "Macet", "Ban Kempes", "Ketiduran", "Alarm Tidak Berbunyi", "Ketinggalan Bus", "Hujan Deras", "Lupa Barang", "Sakit Perut", "Tidak Bisa Parkir", "Kunci Ketinggalan", "HP Mati", "GPS Salah Arah", "Kecelakaan di Jalan", "Antrian Panjang", "Lift Rusak", "Ketinggalan Kereta", "Bensin Habis"
    },
    ["Makanan yang Dimakan Pakai Tangan"] = {
        "Burger", "Pizza", "French Fries", "Fried Chicken", "Chicken Wings", "Chicken Nuggets", "Sandwich", "Hot Dog", "Taco", "Burrito",
        "Quesadilla", "Nachos", "Chips", "Popcorn", "Cookies", "Donut", "Cupcake", "Muffin", "Brownie", "Croissant",
        "Bagel", "Toast", "Pretzel", "Crackers", "Bread", "Flatbread", "Naan", "Pita", "Roti", "Spring Roll",
        "Egg Roll", "Dumplings", "Samosa", "Empanada", "Falafel", "Kebab", "Shawarma", "Gyro", "Sushi", "Onigiri",
        "Satay", "Corn on the Cob", "Ribs", "Pork Chops", "Steak Bites", "Meatballs on a Stick", "Corndog", "Mozzarella Sticks", "Onion Rings", "Jalapeno Poppers",
        "Tater Tots", "Hash Browns", "Apple", "Banana", "Orange", "Grapes", "Strawberries", "Blueberries", "Raspberries", "Blackberries",
        "Cherries", "Watermelon Slice", "Pineapple Chunks", "Mango Slices", "Peach", "Pear", "Plum", "Carrots", "Celery", "Cucumber Slices",
        "Bell Pepper Strips", "Cherry Tomatoes", "Edamame", "Nuts", "Peanuts", "Almonds", "Cashews", "Pistachios", "Sunflower Seeds", "Pumpkin Seeds",
        "Raisins", "Dates", "Dried Fruit", "Candy", "Chocolate", "Marshmallow", "Lollipop", "Popsicle", "Ice Cream Cone", "Ice Cream Sandwich",
        "Waffle", "Pancake", "Crepe", "Churros", "Macaron", "Eclair", "Cream Puff", "Cannoli", "Baklava", "Mochi",
        "Dorayaki", "Taiyaki", "Takoyaki", "Bun", "Steamed Bun", "Bao", "Banh Mi", "Panini", "Sub", "Wrap",
        "Sliders", "Garlic Bread", "Breadsticks", "Bruschetta", "Croquette", "Fritter", "Fried Banana", "Tofu", "Tempeh", "Boiled Egg",
        "Deviled Eggs", "Cheese Cubes", "String Cheese", "Jerky", "Beef Jerky", "Bacon", "Sausage", "Shrimp", "Crab Legs", "Lobster Tail"
    
        "Mango", "Watermelon", "Grape", "Strawberry", "Carrot", "Spinach", "Tomato", "Broccoli", "Eggplant", "Cucumber", "Avocado", "Melon", "Rambutan", "Green Beans", "Shallot", "Garlic", "Longan", "Cabbage", "Pumpkin", "Pineapple", "Papaya", "Snake Fruit", "Durian", "Coconut", "Water Spinach", "Mustard Greens", "Corn", "Potato", "Chili Pepper", "Jackfruit", "Lychee", "Soursop", "Starfruit", "Guava", "Water Apple", "Kiwi", "Lemon", "Lime", "Passion Fruit", "Dragon Fruit", "Mangosteen", "Persimmon", "Cherry", "Blueberry", "Raspberry", "Blackberry", "Apricot", "Olive", "Date", "Jicama", "Sweet Potato", "Taro", "Chayote", "Butternut Squash", "Bitter Melon", "Bell Pepper", "Asparagus", "Radish", "Bamboo Shoot", "Scallion", "Mushroom", "Oyster Mushroom", "Wood Ear Mushroom", "Cauliflower", "Lettuce", "Zucchini", "Ginger", "Turmeric", "Galangal", "Pea"
    },
        ["Makanan Asin"] = {
        "Potato Chips", "French Fries", "Pretzels", "Salted Peanuts", "Popcorn", "Bacon", "Ham", 
        "Sausage", "Pepperoni", "Salami", "Beef Jerky", "Anchovies", "Salted Fish", "Caviar", 
        "Smoked Salmon", "Tuna", "Sardines", "Pickles", "Olives", "Capers", "Cheese", 
        "Feta Cheese", "Parmesan", "Cheddar", "Blue Cheese", "Halloumi", "Salted Butter", 
        "Soy Sauce", "Fish Sauce", "Oyster Sauce", "Teriyaki Sauce", "Worcestershire Sauce", 
        "Miso Soup", "Ramen", "Instant Noodles", "Chicken Broth", "Beef Broth", "Bouillon", 
        "Crackers", "Saltines", "Tortilla Chips", "Corn Chips", "Cheese Puffs", "Nachos", 
        "Salted Almonds", "Salted Cashews", "Pistachios", "Sunflower Seeds", "Pumpkin Seeds", 
        "Salted Caramel", "Salted Egg", "Gravy", "Ketchup", "Mustard", "Mayonnaise", 
        "Barbecue Sauce", "Hot Sauce", "Salsa", "Hummus", "Kimchi", "Sauerkraut", "Seaweed", 
        "Nori", "Kelp", "Spam", "Corned Beef", "Hot Dog", "Burger", "Pizza", "Fried Chicken", 
        "Chicken Nuggets", "Chicken Wings", "Fish and Chips", "Tater Tots", "Hash Browns", 
        "Onion Rings", "Mozzarella Sticks", "Garlic Bread", "Focaccia", "Bagel", "Croissant", 
        "Biscuit", "Grits", "Mashed Potatoes", "Baked Potato", "Macaroni and Cheese", "Lasagna", 
        "Spaghetti", "Pad Thai", "Fried Rice", "Dim Sum", "Dumplings", "Gyoza", "Wonton", 
        "Spring Roll", "Tempura", "Edamame", "Tofu", "Tempeh", "Steak", "Roast Beef", "Pork Belly", 
        "Ribs", "Meatballs", "Meatloaf", "Chili", "Stew", "Curry", "Canned Soup", "Canned Beans", 
        "Canned Vegetables", "Tomato Juice", "V8 Juice", "Sports Drink", "Gatorade", 
        "Salted Crackers", "Ritz Crackers", "Cheez-Its", "Goldfish Crackers", "Trail Mix", 
        "Keripik", "Popcorn Asin", "Pretzel", "Kacang Asin", "Kerupuk", "Olive", "Acar", 
        "Ikan Asin", "Telur Asin", "Tempe Goreng Asin", "Anchovy", "Keju Asin", "Mie Instan", 
        "Sosis", "Dendeng", "Pindang", "Ikan Teri", "Udang Kering", "Ebi", "Terasi", "Petis", 
        "Kecap Asin", "Saus Tiram", "Kripik Singkong Asin", "Kripik Tempe Asin", "Rempeyek", 
        "Emping", "Saltine", "Peanut Butter Asin", "Miso"
    
        "Apple", "Banana", "Orange", "Mango", "Watermelon", "Grape", "Strawberry", "Carrot", "Spinach", "Tomato", "Broccoli", "Eggplant", "Cucumber", "Avocado", "Melon", "Rambutan", "Green Beans", "Shallot", "Garlic", "Longan", "Celery", "Cabbage", "Pumpkin", "Pineapple", "Papaya", "Snake Fruit", "Durian", "Coconut", "Water Spinach", "Mustard Greens", "Corn", "Potato", "Chili Pepper", "Pear", "Jackfruit", "Lychee", "Soursop", "Starfruit", "Guava", "Water Apple", "Kiwi", "Lemon", "Lime", "Passion Fruit", "Dragon Fruit", "Mangosteen", "Persimmon", "Cherry", "Blueberry", "Raspberry"
    },
    ["Olahraga dan Latihan"] = {
        "Running", "Jogging", "Sprinting", "Walking", "Swimming", "Cycling", "Weightlifting", "Push-Ups", "Sit-Ups", "Pull-Ups",
        "Squats", "Lunges", "Plank", "Burpees", "Jumping Jacks", "Jump Rope", "Yoga", "Pilates", "Stretching", "Aerobics",
        "Zumba", "Dancing", "Boxing", "Kickboxing", "Muay Thai", "Karate", "Taekwondo", "Judo", "Jiu-Jitsu", "Wrestling",
        "Mixed Martial Arts", "Soccer", "Basketball", "Volleyball", "Tennis", "Badminton", "Table Tennis", "Golf", "Baseball", "Softball",
        "Football", "Rugby", "Hockey", "Ice Hockey", "Field Hockey", "Lacrosse", "Cricket", "Handball", "Water Polo", "Rowing",
        "Kayaking", "Canoeing", "Surfing", "Paddleboarding", "Skiing", "Snowboarding", "Ice Skating", "Roller Skating", "Skateboarding", "Rock Climbing",
        "Bouldering", "Hiking", "Trekking", "Mountaineering", "Trail Running", "Marathon", "Triathlon", "CrossFit", "Calisthenics", "Gymnastics",
        "Tumbling", "Parkour", "Cheerleading", "Fencing", "Archery", "Shooting", "Equestrian", "Horseback Riding", "Bowling", "Billiards",
        "Darts", "Curling", "Bobsleigh", "Luge", "Skeleton", "Speed Skating", "Figure Skating", "Diving", "Synchronized Swimming", "Snorkeling",
        "Scuba Diving", "Windsurfing", "Kitesurfing", "Wakeboarding", "Water Skiing", "Sailing", "Mountain Biking", "BMX", "Track Cycling", "Spinning",
        "Indoor Cycling", "Elliptical", "Stair Climber", "Treadmill", "Rowing Machine", "Bench Press", "Deadlift", "Overhead Press", "Bicep Curls", "Tricep Dips",
        "Leg Press", "Calf Raises", "Crunches", "Russian Twists", "Leg Raises", "Mountain Climbers", "High Knees", "Butt Kicks", "Box Jumps", "Kettlebell Swings",
        "Battle Ropes", "Medicine Ball Slams", "Farmer's Walk", "Sled Push", "Tire Flips", "Shadow Boxing", "Heavy Bag Training", "Speed Bag", "Tai Chi", "Qigong",
        "Barre", "Step Aerobics", "Kickball", "Dodgeball", "Ultimate Frisbee", "Disc Golf", "Pickleball", "Padel", "Squash", "Racquetball"
    
        "Macet", "Ban Kempes", "Ketiduran", "Alarm Tidak Berbunyi", "Ketinggalan Bus", "Hujan Deras", "Lupa Barang", "Sakit Perut", "Tidak Bisa Parkir", "Kunci Ketinggalan", "HP Mati", "GPS Salah Arah", "Kecelakaan di Jalan", "Antrian Panjang", "Lift Rusak", "Ketinggalan Kereta", "Bensin Habis", "Mogok di Jalan", "Salah Rute", "Kucing Kabur", "Harus Balik ke Rumah", "Terlambat Bangun", "Baju Belum Kering", "Lupa Ada Acara", "Sinyal Merah Terus", "Hewan Menyebrang Jalan", "Jalan Ditutup", "Demonstrasi", "Banjir", "Kabut Tebal", "Sepatu Putus", "Rambut Basah", "Makanan Tumpah ke Baju", "Bertemu Teman Lama", "Antrian ATM Panjang", "Warung Tutup", "Salah Ambil Jalan", "Terlalu Lama di Toilet", "Handphone Hilang", "Harus Jemput Seseorang", "Jumping", "Hopping", "Skipping", "Leaping", "Crawling", "Creeping", "Climbing", "Floating", "Flying", "Gliding", "Soaring", "Hovering", "Slithering", "Sliding", "Skating", "Rolling", "Twirling", "Marching", "Stomping", "Tiptoeing"
    },
    ["Kebiasaan Buruk"] = {
        "Procrastination", "Nail Biting", "Smoking", "Vaping", "Oversleeping", "Staying Up Late", "Skipping Breakfast", "Eating Junk Food", "Overeating", "Binge Watching",
        "Doomscrolling", "Phone Addiction", "Gaming Addiction", "Gambling", "Lying", "Cheating", "Stealing", "Gossiping", "Complaining", "Interrupting Others",
        "Being Late", "Tardiness", "Laziness", "Slouching", "Poor Posture", "Cracking Knuckles", "Pen Clicking", "Foot Tapping", "Hair Twirling", "Skin Picking",
        "Teeth Grinding", "Snoring", "Mouth Breathing", "Chewing with Mouth Open", "Slurping", "Burping Loudly", "Picking Nose", "Spitting", "Littering", "Jaywalking",
        "Speeding", "Texting While Driving", "Road Rage", "Tailgating", "Not Using Turn Signals", "Overspending", "Impulse Buying", "Hoarding", "Cluttering", "Not Cleaning Up",
        "Leaving Dishes in the Sink", "Leaving Lights On", "Wasting Water", "Wasting Food", "Forgetting Names", "Losing Keys", "Misplacing Things", "Multitasking", "Overthinking", "Worrying Too Much",
        "Negative Self-Talk", "Self-Doubt", "Comparing Yourself to Others", "Holding Grudges", "Being Stubborn", "Being Impatient", "Losing Temper", "Yelling", "Swearing", "Cursing",
        "Being Sarcastic", "Being Judgmental", "Being Selfish", "Being Arrogant", "Boasting", "Bragging", "People Pleasing", "Not Saying No", "Avoiding Conflict", "Ghosting",
        "Ignoring Messages", "Flaking on Plans", "Breaking Promises", "Making Excuses", "Blaming Others", "Not Listening", "Checking Phone During Conversations", "Drinking Too Much Coffee", "Drinking Too Much Soda", "Eating Too Much Sugar",
        "Snacking at Night", "Not Drinking Enough Water", "Not Exercising", "Sitting Too Long", "Not Wearing Sunscreen", "Sleeping with Makeup On", "Not Flossing", "Skipping Brushing Teeth", "Biting Lips", "Rubbing Eyes"
    
        "Macet", "Ban Kempes", "Ketiduran", "Alarm Tidak Berbunyi", "Ketinggalan Bus", "Hujan Deras", "Lupa Barang", "Sakit Perut", "Tidak Bisa Parkir", "Kunci Ketinggalan", "HP Mati", "GPS Salah Arah", "Kecelakaan di Jalan", "Antrian Panjang", "Lift Rusak", "Ketinggalan Kereta", "Bensin Habis", "Mogok di Jalan", "Salah Rute", "Kucing Kabur", "Harus Balik ke Rumah", "Terlambat Bangun", "Baju Belum Kering", "Lupa Ada Acara", "Sinyal Merah Terus", "Hewan Menyebrang Jalan", "Jalan Ditutup", "Demonstrasi", "Banjir", "Kabut Tebal", "Sepatu Putus", "Rambut Basah", "Makanan Tumpah ke Baju", "Bertemu Teman Lama", "Antrian ATM Panjang", "Warung Tutup", "Salah Ambil Jalan", "Terlalu Lama di Toilet", "Handphone Hilang", "Harus Jemput Seseorang", "Walking", "Running", "Jogging", "Sprinting", "Jumping", "Hopping", "Skipping", "Leaping", "Crawling", "Creeping", "Climbing", "Swimming", "Diving", "Floating", "Flying", "Gliding", "Soaring", "Hovering", "Slithering", "Sliding", "Skating", "Skiing", "Snowboarding", "Surfing", "Rolling", "Tumbling", "Spinning", "Twirling", "Dancing", "Marching", "Stomping", "Tiptoeing", "Sneaking", "Stalking", "Strutting", "Swaggering", "Strolling", "Sauntering", "Wandering", "Hiking", "Trekking", "Pacing", "Limping", "Hobbling", "Staggering", "Stumbling", "Tripping", "Falling", "Dropping", "Sinking", "Rising", "Ascending", "Descending", "Swinging", "Swaying", "Rocking", "Bouncing", "Springing", "Vaulting", "Hurdling"
    },
    ["Makanan Cepat Saji dan Jajanan"] = {
        "Burger", "Cheeseburger", "Hamburger", "French Fries", "Pizza", "Hot Dog", "Fried Chicken", "Chicken Nuggets", "Chicken Wings", "Chicken Tenders",
        "Taco", "Burrito", "Quesadilla", "Nachos", "Sandwich", "Sub", "Wrap", "Panini", "Grilled Cheese", "BLT",
        "Fish and Chips", "Corndog", "Onion Rings", "Mozzarella Sticks", "Tater Tots", "Hash Browns", "Curly Fries", "Waffle Fries", "Potato Wedges", "Popcorn Chicken",
        "Churros", "Donut", "Pretzel", "Soft Pretzel", "Bagel", "Croissant", "Muffin", "Cookie", "Brownie", "Ice Cream",
        "Milkshake", "Smoothie", "Slushie", "Soda", "Lemonade", "Iced Coffee", "Bubble Tea", "Boba", "Popcorn", "Potato Chips",
        "Tortilla Chips", "Corn Chips", "Cheese Puffs", "Crackers", "Candy", "Chocolate Bar", "Gummy Bears", "Lollipop", "Cotton Candy", "Funnel Cake",
        "Crepe", "Waffle", "Pancake", "Takoyaki", "Okonomiyaki", "Taiyaki", "Dorayaki", "Onigiri", "Sushi Roll", "Tempura",
        "Gyoza", "Dumplings", "Spring Roll", "Egg Roll", "Wonton", "Steamed Bun", "Bao", "Samosa", "Pakora", "Kebab",
        "Shawarma", "Gyro", "Falafel", "Pita", "Empanada", "Arepa", "Tamale", "Elote", "Street Corn", "Poutine",
        "Currywurst", "Bratwurst", "Meat Pie", "Sausage Roll", "Pastie", "Fish Tacos", "Pulled Pork Sandwich", "Sloppy Joe", "Philly Cheesesteak", "Club Sandwich",
        "Macaroni and Cheese", "Mashed Potatoes", "Coleslaw", "Biscuit", "Garlic Knots", "Breadsticks", "Pizza Rolls", "Bagel Bites", "Hot Pocket", "Instant Noodles",
        "Ramen", "Satay", "Fried Banana", "Fritters", "Tofu", "Meatballs", "Skewer", "Grilled Sausage", "Beef Jerky", "Trail Mix"
    
        "Apple", "Banana", "Orange", "Mango", "Watermelon", "Grape", "Strawberry", "Carrot", "Spinach", "Tomato", "Broccoli", "Eggplant", "Cucumber", "Avocado", "Melon", "Rambutan", "Green Beans", "Shallot", "Garlic", "Longan", "Celery", "Cabbage", "Pumpkin", "Pineapple", "Papaya", "Snake Fruit", "Durian", "Coconut", "Water Spinach", "Mustard Greens", "Corn", "Potato", "Chili Pepper", "Pear", "Jackfruit", "Lychee", "Soursop", "Starfruit", "Guava", "Water Apple", "Kiwi", "Lemon", "Lime", "Passion Fruit", "Dragon Fruit", "Mangosteen", "Persimmon", "Cherry", "Blueberry", "Raspberry", "Blackberry", "Peach", "Plum", "Apricot", "Olive", "Date", "Jicama", "Sweet Potato", "Taro", "Chayote", "Butternut Squash", "Bitter Melon", "Bell Pepper", "Asparagus", "Radish", "Bamboo Shoot", "Scallion", "Mushroom", "Oyster Mushroom", "Wood Ear Mushroom", "Cauliflower", "Lettuce", "Zucchini", "Ginger", "Turmeric", "Galangal", "Pea", "Okra", "Edamame", "Pomegranate"
    },
    ["Makanan Renyah"] = {
        "Potato Chips", "Tortilla Chips", "Corn Chips", "Crackers", "Pretzels", "Popcorn", "French Fries", "Fried Chicken", "Chicken Nuggets", "Onion Rings",
        "Mozzarella Sticks", "Tempura", "Spring Roll", "Egg Roll", "Wonton", "Samosa", "Taco Shell", "Nachos", "Croutons", "Toast",
        "Biscotti", "Wafer", "Cookies", "Chocolate Chip Cookie", "Shortbread", "Graham Crackers", "Rice Krispies", "Cereal", "Granola", "Muesli",
        "Almonds", "Peanuts", "Cashews", "Walnuts", "Pistachios", "Hazelnuts", "Pecans", "Sunflower Seeds", "Pumpkin Seeds", "Apple",
        "Carrot", "Celery", "Cucumber", "Bell Pepper", "Radish", "Lettuce", "Cabbage", "Snap Peas", "Pickles", "Water Chestnut",
        "Jicama", "Pear", "Nori", "Seaweed Snacks", "Pork Rinds", "Bacon", "Crispy Bacon", "Hash Browns", "Tater Tots", "Waffle",
        "Baguette Crust", "Breadsticks", "Matzo", "Pita Chips", "Bagel Chips", "Banana Chips", "Plantain Chips", "Apple Chips", "Kale Chips", "Sweet Potato Chips",
        "Veggie Straws", "Cheese Puffs", "Cheetos", "Doritos", "Pringles", "Ritz Crackers", "Saltines", "Goldfish Crackers", "Cheez-Its", "Oreo",
        "KitKat", "Butterfinger", "Heath Bar", "Crunch Bar", "Ferrero Rocher", "Brittle", "Peanut Brittle", "Toffee", "Hard Candy", "Candy Cane",
        "Rock Candy", "Ice", "Crushed Ice", "Phyllo Pastry", "Baklava", "Cannoli Shell", "Strudel", "Puff Pastry", "Churros", "Funnel Cake",
        "Fried Fish", "Fish Sticks", "Calamari", "Fried Shrimp", "Soft-Shell Crab", "Crispy Tofu", "Fried Shallots", "Fried Garlic", "Crispy Duck", "Roast Pork Skin"
    
        "Banana", "Orange", "Mango", "Watermelon", "Grape", "Strawberry", "Spinach", "Tomato", "Broccoli", "Eggplant", "Avocado", "Melon", "Rambutan", "Green Beans", "Shallot", "Garlic", "Longan", "Pumpkin", "Pineapple", "Papaya", "Snake Fruit", "Durian", "Coconut", "Water Spinach", "Mustard Greens", "Corn", "Potato", "Chili Pepper", "Jackfruit", "Lychee", "Soursop", "Starfruit", "Guava", "Water Apple", "Kiwi", "Lemon", "Lime", "Passion Fruit", "Dragon Fruit", "Mangosteen", "Persimmon", "Cherry", "Blueberry", "Raspberry", "Blackberry", "Peach", "Plum", "Apricot", "Olive", "Date", "Sweet Potato", "Taro", "Chayote", "Butternut Squash", "Bitter Melon", "Asparagus", "Bamboo Shoot", "Scallion", "Mushroom", "Oyster Mushroom", "Wood Ear Mushroom", "Cauliflower", "Zucchini", "Ginger", "Turmeric", "Galangal", "Pea", "Okra", "Edamame", "Pomegranate", "Ambarella", "Sapodilla", "Breadfruit", "Cempedak", "Cassava", "Beet", "Grapefruit", "Tangerine", "Mandarin", "Clementine", "Nectarine", "Fig", "Cranberry", "Gooseberry", "Currant", "Boysenberry", "Mulberry", "Elderberry", "Acai Berry", "Goji Berry"
    },
    ["Makanan yang Dimakan Pakai Sendok"] = {
        "Soup", "Chicken Soup", "Tomato Soup", "Vegetable Soup", "Miso Soup", "Clam Chowder", "Stew", "Beef Stew", "Chili", "Curry",
        "Porridge", "Oatmeal", "Cereal", "Yogurt", "Ice Cream", "Pudding", "Jell-O", "Custard", "Mousse", "Gelato",
        "Sorbet", "Frozen Yogurt", "Applesauce", "Mashed Potatoes", "Grits", "Polenta", "Risotto", "Fried Rice", "White Rice", "Biryani",
        "Paella", "Jambalaya", "Gumbo", "Macaroni and Cheese", "Casserole", "Shepherd's Pie", "Pot Pie", "Cobbler", "Crisp", "Bread Pudding",
        "Rice Pudding", "Tapioca Pudding", "Creme Brulee", "Panna Cotta", "Tiramisu", "Trifle", "Parfait", "Sundae", "Banana Split", "Affogato",
        "Bingsu", "Shaved Ice", "Halo-Halo", "Cendol", "Fruit Salad", "Ambrosia", "Coleslaw", "Potato Salad", "Macaroni Salad", "Egg Salad",
        "Tuna Salad", "Chicken Salad", "Hummus", "Guacamole", "Salsa", "Dip", "Gravy", "Sauce", "Broth", "Consomme",
        "Bisque", "Gazpacho", "Minestrone", "Ramen", "Pho", "Laksa", "Udon", "Noodle Soup", "Wonton Soup", "Egg Drop Soup",
        "Hot and Sour Soup", "Lentil Soup", "Split Pea Soup", "Black Bean Soup", "French Onion Soup", "Potato Soup", "Broccoli Cheddar Soup", "Butternut Squash Soup", "Pumpkin Soup", "Corn Chowder",
        "Goulash", "Stroganoff", "Ratatouille", "Shakshuka", "Dahl", "Korma", "Tikka Masala", "Vindaloo", "Congee", "Soft-Boiled Egg",
        "Scrambled Eggs", "Cottage Cheese", "Ricotta", "Sour Cream", "Whipped Cream", "Peanut Butter", "Nutella", "Honey", "Jam", "Baby Food"
    
        "Apple", "Banana", "Orange", "Mango", "Watermelon", "Grape", "Strawberry", "Carrot", "Spinach", "Tomato", "Broccoli", "Eggplant", "Cucumber", "Avocado", "Melon", "Rambutan", "Green Beans", "Shallot", "Garlic", "Longan", "Celery", "Cabbage", "Pumpkin", "Pineapple", "Papaya", "Snake Fruit", "Durian", "Coconut", "Water Spinach", "Mustard Greens", "Corn", "Potato", "Chili Pepper", "Pear", "Jackfruit", "Lychee", "Soursop", "Starfruit", "Guava", "Water Apple", "Kiwi", "Lemon", "Lime", "Passion Fruit", "Dragon Fruit", "Mangosteen", "Persimmon", "Cherry", "Blueberry", "Raspberry", "Blackberry", "Peach", "Plum", "Apricot", "Olive", "Date", "Jicama", "Sweet Potato", "Taro", "Chayote", "Butternut Squash", "Bitter Melon", "Bell Pepper", "Asparagus", "Radish", "Bamboo Shoot", "Scallion", "Mushroom", "Oyster Mushroom", "Wood Ear Mushroom", "Cauliflower", "Lettuce", "Zucchini", "Ginger", "Turmeric", "Galangal", "Pea", "Okra", "Edamame", "Pomegranate", "Ambarella", "Sapodilla", "Breadfruit", "Cempedak", "Cassava", "Beet", "Grapefruit", "Tangerine", "Mandarin", "Clementine"
    },
    ["Hewan Berbulu"] = {
        "Cat", "Dog", "Rabbit", "Bear", "Lion", "Tiger", "Wolf", "Fox", "Squirrel", "Hamster",
        "Guinea Pig", "Mouse", "Rat", "Ferret", "Chinchilla", "Sheep", "Goat", "Horse", "Cow", "Alpaca",
        "Llama", "Camel", "Monkey", "Gorilla", "Orangutan", "Chimpanzee", "Baboon", "Lemur", "Koala", "Kangaroo",
        "Wallaby", "Wombat", "Quokka", "Panda", "Red Panda", "Polar Bear", "Grizzly Bear", "Black Bear", "Sun Bear", "Raccoon",
        "Skunk", "Badger", "Otter", "Beaver", "Mink", "Weasel", "Stoat", "Wolverine", "Mongoose", "Meerkat",
        "Hyena", "Coyote", "Jackal", "Dingo", "Cheetah", "Leopard", "Jaguar", "Panther", "Snow Leopard", "Lynx",
        "Bobcat", "Cougar", "Puma", "Ocelot", "Deer", "Moose", "Elk", "Reindeer", "Caribou", "Antelope",
        "Gazelle", "Bison", "Buffalo", "Yak", "Donkey", "Mule", "Zebra", "Giraffe", "Bat", "Flying Fox",
        "Hedgehog", "Porcupine", "Sloth", "Anteater", "Platypus", "Opossum", "Tasmanian Devil", "Seal", "Sea Lion", "Walrus",
        "Chicken", "Duck", "Goose", "Turkey", "Penguin", "Owl", "Eagle", "Hawk", "Falcon", "Parrot",
        "Cockatoo", "Peacock", "Flamingo", "Swan", "Pigeon", "Dove", "Sparrow", "Crow", "Raven", "Magpie",
        "Hummingbird", "Woodpecker", "Kingfisher", "Toucan", "Pelican", "Seagull", "Albatross", "Ostrich", "Emu", "Kiwi",
        "Canary", "Lovebird", "Budgerigar", "Cockatiel", "Macaw", "Bumblebee", "Tarantula", "Woolly Bear Caterpillar", "Moth", "Poodle"
    
        "Table", "Chair", "Wardrobe", "Bed", "Bench", "Sofa", "Tripod", "Ladder", "Ant", "Spider", "Cockroach", "Centipede", "Millipede", "Crab", "Shrimp", "Lobster", "Starfish", "Octopus", "Squid", "Ladybug", "Cricket", "Grasshopper", "Beetle", "Scorpion", "Human", "Elephant", "Pig", "Rhinoceros", "Hippopotamus", "Crocodile", "Tortoise", "Sea Turtle", "Lizard", "Komodo Dragon", "Frog", "Bird", "Stork", "Mosquito", "Fly", "Bee", "Butterfly", "Dragonfly", "Dining Table", "Study Desk", "Stool", "Bar Stool", "Footstool", "Ottoman", "Armchair", "Recliner", "Rocking Chair", "Folding Chair", "High Chair", "Wheelchair", "Nightstand", "Coffee Table", "End Table", "Dresser", "Desk", "Easel", "Music Stand", "Microphone Stand", "Camera Tripod", "Telescope Tripod", "Step Ladder", "Sawhorse", "Workbench", "Grill", "Barbecue", "Bathtub"
    },
    ["Hewan Pemakan Daging"] = {
        "Lion", "Tiger", "Leopard", "Jaguar", "Cheetah", "Panther", "Snow Leopard", "Cougar", "Puma", "Lynx",
        "Bobcat", "Ocelot", "Cat", "Wolf", "Gray Wolf", "Arctic Wolf", "Coyote", "Jackal", "Fox", "Red Fox",
        "Arctic Fox", "Dingo", "African Wild Dog", "Hyena", "Dog", "Polar Bear", "Grizzly Bear", "Shark", "Great White Shark", "Tiger Shark",
        "Hammerhead Shark", "Bull Shark", "Orca", "Killer Whale", "Sperm Whale", "Dolphin", "Seal", "Sea Lion", "Walrus", "Sea Otter",
        "Crocodile", "Saltwater Crocodile", "Nile Crocodile", "Alligator", "Caiman", "Gharial", "Komodo Dragon", "Monitor Lizard", "Snake", "Cobra",
        "King Cobra", "Python", "Anaconda", "Viper", "Rattlesnake", "Black Mamba", "Boa Constrictor", "Eagle", "Bald Eagle", "Golden Eagle",
        "Hawk", "Falcon", "Peregrine Falcon", "Owl", "Vulture", "Condor", "Osprey", "Pelican", "Penguin", "Albatross",
        "Seagull", "Kingfisher", "Heron", "Stork", "Frog", "Toad", "Salamander", "Spider", "Black Widow", "Tarantula",
        "Scorpion", "Praying Mantis", "Dragonfly", "Ladybug", "Centipede", "Octopus", "Squid", "Giant Squid", "Jellyfish", "Piranha",
        "Barracuda", "Moray Eel", "Electric Eel", "Stingray", "Anglerfish", "Lionfish", "Tuna", "Marlin", "Swordfish", "Pike",
        "Ferret", "Weasel", "Stoat", "Mink", "Marten", "Wolverine", "Badger", "Honey Badger", "Mongoose", "Meerkat",
        "Tasmanian Devil", "Quoll", "Platypus", "Bat", "Vampire Bat", "Anteater", "Aardvark", "Mole", "Shrew", "Tyrannosaurus Rex",
        "Velociraptor", "Spinosaurus", "Allosaurus", "Pterodactyl", "Mosasaurus", "Megalodon", "Saber-Toothed Tiger", "Dire Wolf", "Goliath Birdeater", "Venus Flytrap"
    
        "Table", "Chair", "Wardrobe", "Bed", "Bench", "Sofa", "Tripod", "Ladder", "Cow", "Horse", "Chicken", "Duck", "Goose", "Turkey", "Ostrich", "Ant", "Cockroach", "Millipede", "Crab", "Shrimp", "Lobster", "Starfish", "Cricket", "Grasshopper", "Beetle", "Human", "Elephant", "Giraffe", "Bear", "Monkey", "Gorilla", "Kangaroo", "Rabbit", "Mouse", "Goat", "Sheep", "Pig", "Deer", "Zebra", "Rhinoceros", "Hippopotamus", "Tortoise", "Sea Turtle", "Lizard", "Bird", "Pigeon", "Flamingo", "Mosquito", "Fly", "Bee", "Butterfly", "Dining Table", "Study Desk", "Stool", "Bar Stool", "Footstool", "Ottoman", "Armchair", "Recliner", "Rocking Chair", "Folding Chair", "High Chair", "Wheelchair", "Nightstand", "Coffee Table", "End Table", "Dresser", "Desk", "Easel", "Music Stand"
    },
    ["Hewan Pemakan Tumbuhan"] = {
        "Cow", "Sheep", "Goat", "Horse", "Donkey", "Mule", "Zebra", "Giraffe", "Elephant", "Rhinoceros",
        "Hippopotamus", "Deer", "Moose", "Elk", "Reindeer", "Caribou", "Antelope", "Gazelle", "Impala", "Wildebeest",
        "Bison", "Buffalo", "Water Buffalo", "Yak", "Ox", "Bull", "Camel", "Llama", "Alpaca", "Rabbit",
        "Hare", "Guinea Pig", "Hamster", "Chinchilla", "Capybara", "Beaver", "Porcupine", "Squirrel", "Chipmunk", "Groundhog",
        "Prairie Dog", "Kangaroo", "Wallaby", "Koala", "Wombat", "Quokka", "Panda", "Giant Panda", "Sloth", "Gorilla",
        "Orangutan", "Howler Monkey", "Colobus Monkey", "Manatee", "Dugong", "Green Sea Turtle", "Tortoise", "Galapagos Tortoise", "Iguana", "Green Iguana",
        "Marine Iguana", "Uromastyx", "Parrot", "Macaw", "Cockatoo", "Toucan", "Hummingbird", "Goose", "Swan", "Canada Goose",
        "Caterpillar", "Butterfly", "Bee", "Honeybee", "Bumblebee", "Grasshopper", "Locust", "Cricket", "Stick Insect", "Leaf Insect",
        "Aphid", "Cicada", "Termite", "Leafcutter Ant", "Snail", "Garden Snail", "Slug", "Parrotfish", "Surgeonfish", "Blue Tang",
        "Pleco", "Grass Carp", "Milkfish", "Okapi", "Tapir", "Bongo", "Kudu", "Oryx", "Ibex", "Mountain Goat",
        "Bighorn Sheep", "Musk Ox", "Vicuna", "Guanaco", "Proboscis Monkey", "Gelada", "Indri", "Sifaka", "Flying Fox", "Fruit Bat",
        "Triceratops", "Stegosaurus", "Brachiosaurus", "Diplodocus", "Brontosaurus", "Ankylosaurus", "Parasaurolophus", "Iguanodon", "Woolly Mammoth", "Mastodon"
    
        "Table", "Chair", "Wardrobe", "Bed", "Bench", "Sofa", "Tripod", "Ladder", "Dog", "Cat", "Chicken", "Duck", "Turkey", "Penguin", "Ostrich", "Ant", "Spider", "Cockroach", "Centipede", "Millipede", "Crab", "Shrimp", "Lobster", "Starfish", "Octopus", "Squid", "Ladybug", "Beetle", "Scorpion", "Human", "Lion", "Tiger", "Bear", "Monkey", "Mouse", "Pig", "Crocodile", "Sea Turtle", "Lizard", "Komodo Dragon", "Frog", "Bird", "Eagle", "Pigeon", "Flamingo", "Stork", "Mosquito", "Fly", "Dragonfly", "Dining Table", "Study Desk", "Stool", "Bar Stool", "Footstool", "Ottoman", "Armchair", "Recliner", "Rocking Chair", "Folding Chair", "High Chair", "Wheelchair", "Nightstand", "Coffee Table", "End Table", "Dresser", "Desk", "Easel", "Music Stand", "Microphone Stand", "Camera Tripod", "Telescope Tripod", "Step Ladder", "Sawhorse", "Workbench", "Grill", "Barbecue", "Bathtub", "Piano", "Grand Piano", "Wolf"
    },
    ["Hewan yang Hidup di Tempat Dingin"] = {
        "Polar Bear", "Penguin", "Emperor Penguin", "King Penguin", "Adelie Penguin", "Arctic Fox", "Arctic Hare", "Arctic Wolf", "Snowy Owl", "Walrus",
        "Seal", "Harp Seal", "Weddell Seal", "Leopard Seal", "Elephant Seal", "Ringed Seal", "Bearded Seal", "Sea Lion", "Narwhal", "Beluga Whale",
        "Bowhead Whale", "Orca", "Killer Whale", "Humpback Whale", "Blue Whale", "Reindeer", "Caribou", "Moose", "Musk Ox", "Snow Leopard",
        "Siberian Tiger", "Siberian Husky", "Alaskan Malamute", "Samoyed", "St. Bernard", "Yak", "Mountain Goat", "Bighorn Sheep", "Dall Sheep", "Ibex",
        "Chamois", "Pika", "Marmot", "Alpine Marmot", "Lemming", "Vole", "Stoat", "Ermine", "Wolverine", "Lynx",
        "Canada Lynx", "Eurasian Lynx", "Grizzly Bear", "Kodiak Bear", "Brown Bear", "Bald Eagle", "Gyrfalcon", "Ptarmigan", "Willow Ptarmigan", "Rock Ptarmigan",
        "Puffin", "Atlantic Puffin", "Albatross", "Wandering Albatross", "Petrel", "Snow Petrel", "Skua", "Tern", "Arctic Tern", "Guillemot",
        "Auk", "Cormorant", "King Crab", "Red King Crab", "Snow Crab", "Greenland Shark", "Arctic Char", "Cod", "Atlantic Cod", "Halibut",
        "Icefish", "Antarctic Krill", "Sea Otter", "Beaver", "Mink", "Otter", "River Otter", "Porcupine", "Snowshoe Hare", "Red Fox",
        "Gray Wolf", "Elk", "Bison", "Wood Bison", "Chinchilla", "Andean Condor", "Llama", "Alpaca", "Vicuna", "Guanaco",
        "Snow Monkey", "Japanese Macaque", "Red-Crowned Crane", "Steller's Sea Eagle", "Woolly Mammoth", "Woolly Rhinoceros", "Tardigrade", "Ice Worm", "Springtail", "Bumblebee"
    
        "Roller Coaster", "Ferris Wheel", "Merry-Go-Round", "Bumper Car", "Wahana Air", "Rumah Hantu", "Terowongan Cinta", "Drop Tower", "Viking", "Kora-Kora", "Flying Fox", "Trampolin", "Balon Udara", "Kereta Mini", "Peta Taman", "Antrian Panjang", "Tiket Masuk", "Penjual Balon", "Cotton Candy", "Popcorn", "Hot Dog", "Suvenir", "Foto Booth", "Karakter Maskot", "Pertunjukan Air Mancur", "Atraksi Sirkus", "Parade", "Kembang Api", "Lampu Warna-Warni", "Musik Keras", "Anak Kecil Menangis", "Grup Keluarga", "Topi Lucu", "Kaca Mata Hitam", "Sepatu Nyaman", "Loker Penitipan", "Peta Lokasi", "Toilet Umum", "Tempat Makan", "Toko Suvenir", "Whale", "Dolphin", "Shark", "Stingray", "Octopus", "Jellyfish", "Crab", "Lobster", "Shrimp", "Sea Turtle", "Squid", "Clam", "Cuttlefish", "Starfish", "Seahorse", "Sea Anemone", "Clownfish", "Grouper", "Tuna", "Salmon", "Moray Eel", "Sea Snail", "Sea Cucumber", "Sea Urchin", "Dugong", "Great White Shark", "Whale Shark", "Manta Ray", "Pufferfish", "Lionfish", "Barracuda", "Swordfish", "Marlin", "Oyster", "Mussel", "Conch", "Plankton", "Krill", "Sperm Whale", "Giant Squid", "Blue-Ringed Octopus", "Coelacanth", "Manatee", "Leatherback Turtle", "Green Sea Turtle", "Hawksbill Turtle", "Brittle Star", "Coral", "Sea Sponge", "Hermit Crab"
    },
    ["Cara Bergerak"] = {
        "Walking", "Running", "Jogging", "Sprinting", "Jumping", "Hopping", "Skipping", "Leaping", "Crawling", "Creeping",
        "Climbing", "Swimming", "Diving", "Floating", "Flying", "Gliding", "Soaring", "Hovering", "Slithering", "Sliding",
        "Skating", "Skiing", "Snowboarding", "Surfing", "Rolling", "Tumbling", "Spinning", "Twirling", "Dancing", "Marching",
        "Stomping", "Tiptoeing", "Sneaking", "Stalking", "Strutting", "Swaggering", "Strolling", "Sauntering", "Wandering", "Hiking",
        "Trekking", "Pacing", "Limping", "Hobbling", "Staggering", "Stumbling", "Tripping", "Falling", "Dropping", "Sinking",
        "Rising", "Ascending", "Descending", "Swinging", "Swaying", "Rocking", "Bouncing", "Springing", "Vaulting", "Hurdling",
        "Cartwheeling", "Somersaulting", "Flipping", "Backflipping", "Frontflipping", "Handstanding", "Galloping", "Trotting", "Cantering", "Prowling",
        "Pouncing", "Lunging", "Charging", "Dashing", "Rushing", "Hurrying", "Speeding", "Zooming", "Darting", "Bolting",
        "Fleeing", "Escaping", "Chasing", "Pursuing", "Following", "Leading", "Guiding", "Steering", "Driving", "Riding",
        "Cycling", "Pedaling", "Rowing", "Paddling", "Sailing", "Drifting", "Cruising", "Coasting", "Freefalling", "Parachuting",
        "Rappelling", "Zip-Lining", "Bungee Jumping", "Paragliding", "Hang Gliding", "Teleporting", "Levitating", "Moonwalking", "Shuffling", "Waddling",
        "Scuttling", "Scurrying", "Scampering", "Writhing", "Wiggling", "Squirming", "Inchworming", "Burrowing", "Digging"
    
        "Macet", "Ban Kempes", "Ketiduran", "Alarm Tidak Berbunyi", "Ketinggalan Bus", "Hujan Deras", "Lupa Barang", "Sakit Perut", "Tidak Bisa Parkir", "Kunci Ketinggalan", "HP Mati", "GPS Salah Arah", "Kecelakaan di Jalan", "Antrian Panjang", "Lift Rusak", "Ketinggalan Kereta", "Bensin Habis", "Mogok di Jalan", "Salah Rute", "Kucing Kabur", "Harus Balik ke Rumah", "Terlambat Bangun", "Baju Belum Kering", "Lupa Ada Acara", "Sinyal Merah Terus", "Hewan Menyebrang Jalan", "Jalan Ditutup", "Demonstrasi", "Banjir", "Kabut Tebal", "Sepatu Putus", "Rambut Basah", "Makanan Tumpah ke Baju", "Bertemu Teman Lama", "Antrian ATM Panjang", "Warung Tutup", "Salah Ambil Jalan", "Terlalu Lama di Toilet", "Handphone Hilang", "Harus Jemput Seseorang", "Gaun Pengantin", "Jas Pengantin", "Cincin Kawin", "Buket Bunga", "Kue Pengantin", "Dekorasi Bunga", "Undangan", "Meja Resepsi", "Kursi Tamu", "DJ atau Band", "Foto Booth", "Fotografer", "Videografer", "Bridesmaid", "Groomsmen", "Orang Tua Pengantin", "Lampu Fairy", "Balon", "Pita", "Meja Makanan", "Catering", "MC", "Pemberkatan", "Akad Nikah", "Mas Kawin", "Seserahan", "Hiasan Meja", "Tamu Undangan", "Amplop", "Souvenir Tamu", "Angpao", "Musik Romantis", "Tari Pembuka", "Pidato", "Toast", "Lempar Buket", "Mobil Pengantin", "Dansa", "Lampu Sorot", "Pesta Bujang", "Calling"
    },
        ["Hal yang Bikin Nangis"] = {
        "Chopping Onions", "Sad Movie", "Heartbreak", "Breakup", "Loss of a Loved One", "Funeral", "Goodbye", "Moving Away", "Loneliness", "Homesickness",
        "Failure", "Failing an Exam", "Losing a Job", "Betrayal", "Getting Lied To", "Bullying", "Rejection", "Disappointment", "Regret", "Guilt",
        "Physical Pain", "Stubbing Your Toe", "Stepping on a Lego", "Paper Cut", "Toothache", "Headache", "Broken Bone", "Getting an Injection", "Bee Sting", "Spicy Food",
        "Smoke in Eyes", "Dust in Eyes", "Pepper Spray", "Tear Gas", "Allergies", "Yawning", "Laughing Too Hard", "Tears of Joy", "Wedding", "Graduation",
        "Birth of a Baby", "Reunion", "Surprise Party", "Winning an Award", "Achieving a Dream", "Nostalgia", "Sad Song", "Emotional Book", "Pet Passing Away", "Lost Pet",
        "Broken Heart", "Unrequited Love", "Divorce", "Argument", "Fight with a Friend", "Family Conflict", "Stress", "Burnout", "Overwhelmed", "Anxiety",
        "Depression", "Grief", "Mourning", "Trauma", "Nightmare", "Fear", "Panic", "Helplessness", "Poverty", "Hunger",
        "War", "Natural Disaster", "Injustice", "Animal Cruelty", "Abandoned Puppy", "Sad Ending", "Titanic Ending", "Mufasa's Death", "Toy Story 3 Ending", "Up Opening Scene",
        "Coco Ending", "Hachiko", "Marley & Me", "The Lion King", "Grave of the Fireflies", "Losing Money", "Broken Phone", "Car Accident", "Getting Lost", "Being Scolded"
    
        "Mario", "Luigi", "Princess Peach", "Bowser", "Toad", "Yoshi", "Wario", "Waluigi", "Daisy", "Rosalina", "Birdo", "Kamek", "Bowser Jr", "Koopa Troopa", "Goomba", "Boo", "Chain Chomp", "Lakitu", "Bullet Bill", "Thwomp", "Link", "Zelda", "Ganondorf", "Impa", "Midna", "Navi", "Epona", "Revali", "Daruk", "Mipha", "Urbosa", "Sidon", "Riju", "Yunobo", "Tulin", "Samus Aran", "Ridley", "Metroid", "Kraid", "Mother Brain", "Pikachu", "Charizard", "Mewtwo", "Eevee", "Gengar", "Snorlax", "Bulbasaur", "Squirtle", "Charmander", "Lucario", "Greninja", "Rayquaza", "Lugia", "Ho-Oh", "Arceus", "Dialga", "Palkia", "Giratina", "Mew", "Celebi", "Kirby", "King Dedede", "Meta Knight", "Bandana Dee", "Marx", "Magolor", "Galacta Knight", "Taranza", "Susie", "Hyness", "Donkey Kong", "Diddy Kong", "Dixie Kong", "Funky Kong", "Cranky Kong", "King K. Rool", "Lanky Kong", "Tiny Kong", "Chunky Kong", "Rambi", "Fox McCloud", "Falco Lombardi", "Wolf O'Donnell", "Slippy Toad", "Peppy Hare", "Krystal", "Pigma Dengar", "Andrew Oikonny", "Leon Powalski", "Panther Caroso", "Ness", "Lucas", "Paula", "Jeff", "Poo", "Kumatora", "Duster", "Flint", "Claus", "Giygas", "Porky Minch", "Masked Man", "Ninten", "Ana", "Loid", "Teddy", "Earthbound", "Mother 3", "Fire Emblem", "Marth"
    },
    ["Hal yang Bisa Dilakukan di HP"] = {
        "Calling", "Texting", "Chatting", "Video Calling", "Taking Photos", "Recording Videos", "Scrolling Social Media", "Watching YouTube", "Watching TikTok", "Watching Movies",
        "Listening to Music", "Listening to Podcasts", "Playing Games", "Browsing the Internet", "Reading News", "Reading E-Books", "Reading Comics", "Online Shopping", "Ordering Food", "Booking a Ride",
        "Mobile Banking", "Transferring Money", "Paying Bills", "Checking Emails", "Sending Emails", "Setting Alarms", "Checking the Weather", "Using GPS", "Navigation", "Using Maps",
        "Taking Notes", "Making To-Do Lists", "Setting Reminders", "Checking the Calendar", "Using a Calculator", "Using a Flashlight", "Scanning QR Codes", "Editing Photos", "Editing Videos", "Drawing",
        "Translating Languages", "Learning a Language", "Studying", "Attending Online Classes", "Joining Video Meetings", "Checking Stocks", "Trading Crypto", "Tracking Fitness", "Counting Steps", "Tracking Sleep",
        "Meditating", "Playing Chess", "Solving Puzzles", "Recording Voice Memos", "Shazaming Songs", "Setting a Timer", "Using a Stopwatch", "Checking the Time", "Customizing Wallpapers", "Downloading Apps",
        "Updating Software", "Backing Up Photos", "Sharing Files", "AirDropping", "Hotspotting", "Connecting to Bluetooth", "Controlling Smart Home Devices", "Casting to TV", "Booking Flights", "Booking Hotels",
        "Checking Bus Schedules", "Ordering Groceries", "Tracking Packages", "Reading Reviews", "Writing Reviews", "Posting Stories", "Going Live", "Streaming", "Vlogging", "Podcasting"
    
        "Macet", "Ban Kempes", "Ketiduran", "Alarm Tidak Berbunyi", "Ketinggalan Bus", "Hujan Deras", "Lupa Barang", "Sakit Perut", "Tidak Bisa Parkir", "Kunci Ketinggalan", "HP Mati", "GPS Salah Arah", "Kecelakaan di Jalan", "Antrian Panjang", "Lift Rusak", "Ketinggalan Kereta", "Bensin Habis", "Mogok di Jalan", "Salah Rute", "Kucing Kabur", "Harus Balik ke Rumah", "Terlambat Bangun", "Baju Belum Kering", "Lupa Ada Acara", "Sinyal Merah Terus", "Hewan Menyebrang Jalan", "Jalan Ditutup", "Demonstrasi", "Banjir", "Kabut Tebal", "Sepatu Putus", "Rambut Basah", "Makanan Tumpah ke Baju", "Bertemu Teman Lama", "Antrian ATM Panjang", "Warung Tutup", "Salah Ambil Jalan", "Terlalu Lama di Toilet", "Handphone Hilang", "Harus Jemput Seseorang", "WhatsApp", "Instagram", "TikTok", "Facebook", "YouTube", "Shopee", "Tokopedia", "Gojek", "Grab", "Google", "Chrome", "Gmail", "Google Maps", "Spotify", "Netflix", "Discord", "Telegram", "Zoom", "Pinterest", "LinkedIn", "Snapchat", "Duolingo", "Messenger", "CapCut", "Canva", "Roblox", "Twitch", "Reddit", "Twitter", "X", "Waze", "Lazada", "Traveloka", "OVO", "GoPay", "Dana", "Microsoft Teams", "Notion", "Trello", "Slack", "Figma", "Photoshop", "Lightroom", "Shazam", "SoundCloud", "Threads", "Signal", "Viber", "Line", "KakaoTalk", "WeChat", "Skype", "FaceTime", "Vimeo", "Bilibili", "Crunchyroll", "Disney+", "Apple TV", "Prime Video", "Tumblr", "Apple Music", "Audible", "Kindle", "Kahoot", "Google Classroom", "Google Docs", "Google Sheets", "Google Drive", "Uber", "Amazon", "PayPal", "Safari", "Firefox", "Microsoft Edge", "Opera", "Microsoft Word", "Microsoft Excel", "PowerPoint", "Blogger", "Wattpad"
    },
    ["Hal yang Lucu"] = {
        "Joke", "Meme", "Comedy", "Stand-Up Comedy", "Sitcom", "Parody", "Satire", "Pun", "Dad Joke", "Knock-Knock Joke",
        "Prank", "Practical Joke", "Bloopers", "Outtakes", "Fail Video", "Cat Video", "Dog Video", "Funny Animal", "Silly Face", "Tickling",
        "Laughter", "Giggling", "Clown", "Jester", "Comedian", "Cartoon", "Comic Strip", "Caricature", "Impression", "Mimicry",
        "Sarcasm", "Irony", "Slapstick", "Pie in the Face", "Slipping on a Banana Peel", "Whoopee Cushion", "Fake Spider", "April Fools' Prank", "Photobomb", "Autocorrect Fail",
        "Typo", "Misheard Lyrics", "Tongue Twister", "Riddle", "Silly Dance", "Goofy Walk", "Funny Voice", "Helium Voice", "Belly Laugh", "Snort Laugh",
        "Inside Joke", "Roast", "Banter", "Witty Comeback", "Funny Story", "Embarrassing Moment", "Wardrobe Malfunction", "Baby Laughing", "Puppy Playing", "Kitten Jumping",
        "Squirrel Falling", "Panda Rolling", "Penguin Waddling", "Monkey Stealing", "Parrot Talking", "Goat Screaming", "Mr. Bean", "Tom and Jerry", "SpongeBob SquarePants", "Minions",
        "The Simpsons", "The Office", "Friends", "Brooklyn Nine-Nine", "Looney Tunes", "Charlie Chaplin", "Jim Carrey", "Kevin Hart", "Dave Chappelle", "Rowan Atkinson",
        "Funny Face Filter", "Face Swap", "Stickers", "GIFs", "Emojis", "Satirical News", "Comedy Movie", "Comedy Club", "Improv Show", "Sketch Comedy"
    
        "WhatsApp", "Instagram", "TikTok", "Facebook", "YouTube", "Shopee", "Tokopedia", "Gojek", "Grab", "Google", "Chrome", "Gmail", "Google Maps", "Spotify", "Netflix", "Discord", "Telegram", "Zoom", "Pinterest", "LinkedIn", "Snapchat", "Duolingo", "Messenger", "CapCut", "Canva", "Roblox", "Twitch", "Reddit", "Twitter", "X", "Waze", "Lazada", "Traveloka", "OVO", "GoPay", "Dana", "Microsoft Teams", "Notion", "Trello", "Slack", "Figma", "Photoshop", "Lightroom", "Shazam", "SoundCloud", "Threads", "Signal", "Viber", "Line", "KakaoTalk", "WeChat", "Skype", "FaceTime", "Vimeo", "Bilibili", "Crunchyroll", "Disney+", "Apple TV", "Prime Video", "Tumblr", "Apple Music", "Audible", "Kindle", "Kahoot", "Google Classroom", "Google Docs", "Google Sheets", "Google Drive", "Uber", "Amazon", "PayPal", "Safari", "Firefox", "Microsoft Edge", "Opera", "Microsoft Word", "Microsoft Excel", "PowerPoint", "Blogger", "Wattpad", "Webtoon", "Brave", "DuckDuckGo", "Tor Browser", "Outlook", "Yahoo Mail", "ProtonMail", "Dropbox", "OneDrive", "iCloud", "Box", "Mega", "Evernote", "OneNote", "Todoist", "Asana", "Monday", "Jira", "ClickUp", "Airtable", "Miro", "Illustrator", "Premiere Pro", "After Effects", "InDesign", "Audacity", "OBS Studio", "Streamlabs", "VLC", "WinRAR"
    },

    ["Hewan yang Lebih Besar dari Kamu"] = {"Gajah", "Jerapah", "Badak", "Hipopotamus", "Gorila", "Paus", "Hiu Paus", "Buaya", "Anaconda", "Unta", "Bison", "Rusa Besar", "Beruang Grizzly", "Beruang Kutub", "Singa", "Harimau", "Kuda Nil", "Walrus", "Gajah Laut", "Manta Ray", "Pari", "Hiu Putih Besar", "Paus Biru", "Paus Sperma", "Lumba-lumba Hidung Botol", "Kuda", "Sapi", "Kerbau", "Rusa Kutub", "Beruang Hitam", "Jaguar", "Macan Tutul", "Cheetah", "Zebra", "Wildebeest", "Yak", "Lembu Jantan", "Babi Hutan", "Tapir", "Babirusa", "Okapi", "Naga Komodo", "Penyu Raksasa", "Albatros", "Elang Botak", "Merak", "Bangau", "Flamingo", "Pelikan"
        "Table", "Chair", "Wardrobe", "Bed", "Bench", "Sofa", "Tripod", "Ladder", "Dog", "Cat", "Cow", "Horse", "Chicken", "Duck", "Goose", "Turkey", "Penguin", "Ostrich", "Ant", "Spider", "Cockroach", "Centipede", "Millipede", "Crab", "Shrimp", "Lobster", "Starfish", "Octopus", "Squid", "Ladybug", "Cricket", "Grasshopper", "Beetle", "Scorpion", "Human", "Elephant", "Giraffe", "Lion", "Tiger", "Bear", "Monkey", "Gorilla", "Kangaroo", "Rabbit", "Mouse", "Goat", "Sheep", "Pig", "Deer", "Rhinoceros", "Hippopotamus", "Crocodile", "Tortoise", "Sea Turtle", "Lizard", "Komodo Dragon", "Frog", "Bird", "Eagle", "Pigeon", "Stork", "Mosquito", "Fly", "Bee", "Butterfly", "Dragonfly", "Dining Table", "Study Desk", "Stool", "Bar Stool", "Footstool", "Ottoman", "Armchair", "Recliner", "Rocking Chair", "Folding Chair", "High Chair", "Wheelchair", "Nightstand", "Coffee Table", "End Table", "Dresser", "Desk", "Easel", "Music Stand", "Microphone Stand", "Camera Tripod", "Telescope Tripod", "Step Ladder", "Sawhorse", "Workbench", "Grill", "Barbecue", "Bathtub", "Piano", "Grand Piano", "Wolf", "Fox", "Coyote", "Hyena", "Leopard", "Panther", "Cougar", "Lynx", "Bobcat", "Panda", "Red Panda", "Koala", "Wombat", "Wolverine", "Badger", "Otter", "Beaver", "Raccoon", "Skunk", "Squirrel", "Chipmunk", "Hamster", "Guinea Pig", "Rat", "Ferret", "Hedgehog", "Porcupine", "Armadillo", "Pangolin", "Anteater", "Sloth", "Chimpanzee", "Orangutan", "Baboon", "Lemur", "Camel", "Llama", "Alpaca", "Donkey", "Mule", "Buffalo", "Bull", "Moose", "Elk", "Reindeer", "Antelope", "Gazelle", "Alligator", "Iguana", "Chameleon", "Gecko", "Toad", "Salamander", "Newt", "Axolotl"
    },
    ["Hewan Belang atau Bertotol"] = {"Zebra", "Harimau", "Cheetah", "Macan Tutul", "Jaguar", "Sapi Holstein", "Jerapah", "Kuda Laut Bintik", "Ular Bintik", "Katak Beracun", "Kupu-Kupu Belang", "Ladybug", "Bintang Laut", "Gurita Bintik Biru", "Salamander Belang", "Rubah Bintik", "Anjing Belang", "Kucing Belang", "Harimau Siberia", "Harimau Bengal", "Capung Belang", "Kumbang Totol", "Laba-Laba Bintik", "Ikan Badut", "Ikan Zebra", "Ikan Belang", "Ular Coral", "Biawak Belang", "Kuda Belang", "Rusa Bintik", "Tupai Belang", "Panda Raksasa", "Skunk", "Tapir", "Badger", "Kucing Ocelot", "Serval", "Cheetah Raja", "Harimau Putih", "Kucing Macan Tutul"
        "Table", "Chair", "Wardrobe", "Bed", "Bench", "Sofa", "Tripod", "Ladder", "Dog", "Cat", "Cow", "Horse", "Chicken", "Duck", "Goose", "Turkey", "Penguin", "Ostrich", "Ant", "Spider", "Cockroach", "Centipede", "Millipede", "Crab", "Shrimp", "Lobster", "Starfish", "Octopus", "Squid", "Cricket", "Grasshopper", "Beetle", "Scorpion", "Human", "Elephant", "Giraffe", "Lion", "Tiger", "Bear", "Monkey", "Gorilla", "Kangaroo", "Rabbit", "Mouse", "Goat", "Sheep", "Pig", "Deer", "Rhinoceros", "Hippopotamus", "Crocodile", "Tortoise", "Sea Turtle", "Lizard", "Komodo Dragon", "Frog", "Bird", "Eagle", "Pigeon", "Flamingo", "Stork", "Mosquito", "Fly", "Bee", "Butterfly", "Dragonfly", "Dining Table", "Study Desk", "Stool", "Bar Stool", "Footstool", "Ottoman", "Armchair", "Recliner", "Rocking Chair", "Folding Chair", "High Chair", "Wheelchair", "Nightstand", "Coffee Table", "End Table", "Dresser", "Desk", "Easel", "Music Stand", "Microphone Stand", "Camera Tripod", "Telescope Tripod", "Step Ladder", "Sawhorse", "Workbench", "Grill", "Barbecue", "Bathtub", "Piano", "Grand Piano", "Wolf", "Fox", "Coyote", "Hyena", "Leopard", "Panther", "Cougar", "Lynx", "Bobcat", "Panda", "Red Panda", "Koala", "Wombat", "Wolverine", "Otter", "Beaver", "Raccoon", "Squirrel", "Chipmunk", "Hamster", "Guinea Pig", "Rat", "Ferret", "Hedgehog", "Porcupine", "Armadillo", "Pangolin", "Anteater", "Sloth", "Chimpanzee", "Orangutan", "Baboon", "Lemur", "Camel", "Llama", "Alpaca", "Donkey", "Mule", "Buffalo", "Bison", "Bull", "Moose", "Elk", "Reindeer", "Antelope", "Gazelle", "Alligator", "Iguana", "Chameleon", "Gecko", "Toad", "Salamander", "Newt", "Axolotl", "Owl", "Hawk", "Parrot", "Peacock", "Swan", "Pelican", "Seagull", "Crow", "Sparrow", "Woodpecker"
    },
    ["Alasan Datang Terlambat"] = {"Macet", "Ban Kempes", "Ketiduran", "Alarm Tidak Berbunyi", "Ketinggalan Bus", "Hujan Deras", "Lupa Barang", "Sakit Perut", "Tidak Bisa Parkir", "Kunci Ketinggalan", "HP Mati", "GPS Salah Arah", "Kecelakaan di Jalan", "Antrian Panjang", "Lift Rusak", "Ketinggalan Kereta", "Bensin Habis", "Mogok di Jalan", "Salah Rute", "Kucing Kabur", "Harus Balik ke Rumah", "Terlambat Bangun", "Baju Belum Kering", "Lupa Ada Acara", "Sinyal Merah Terus", "Hewan Menyebrang Jalan", "Jalan Ditutup", "Demonstrasi", "Banjir", "Kabut Tebal", "Sepatu Putus", "Rambut Basah", "Makanan Tumpah ke Baju", "Bertemu Teman Lama", "Antrian ATM Panjang", "Warung Tutup", "Salah Ambil Jalan", "Terlalu Lama di Toilet", "Handphone Hilang", "Harus Jemput Seseorang"
        "Walking", "Running", "Jogging", "Sprinting", "Jumping", "Hopping", "Skipping", "Leaping", "Crawling", "Creeping", "Climbing", "Swimming", "Diving", "Floating", "Flying", "Gliding", "Soaring", "Hovering", "Slithering", "Sliding", "Skating", "Skiing", "Snowboarding", "Surfing", "Rolling", "Tumbling", "Spinning", "Twirling", "Dancing", "Marching", "Stomping", "Tiptoeing", "Sneaking", "Stalking", "Strutting", "Swaggering", "Strolling", "Sauntering", "Wandering", "Hiking", "Trekking", "Pacing", "Limping", "Hobbling", "Staggering", "Stumbling", "Tripping", "Falling", "Dropping", "Sinking", "Rising", "Ascending", "Descending", "Swinging", "Swaying", "Rocking", "Bouncing", "Springing", "Vaulting", "Hurdling", "Cartwheeling", "Somersaulting", "Flipping", "Backflipping", "Frontflipping", "Handstanding", "Galloping", "Trotting", "Cantering", "Prowling", "Pouncing", "Lunging", "Charging", "Dashing", "Rushing", "Hurrying", "Speeding", "Zooming", "Darting", "Bolting", "Fleeing", "Escaping", "Chasing", "Pursuing", "Following", "Leading", "Guiding", "Steering", "Driving", "Riding", "Cycling", "Pedaling", "Rowing", "Paddling", "Sailing", "Drifting", "Cruising", "Coasting", "Freefalling", "Parachuting", "Rappelling", "Zip-Lining", "Bungee Jumping", "Paragliding", "Hang Gliding", "Teleporting", "Levitating", "Moonwalking", "Shuffling", "Waddling", "Scuttling", "Scurrying", "Scampering", "Writhing", "Wiggling", "Squirming", "Inchworming", "Burrowing", "Digging", "Gaun Pengantin", "Jas Pengantin", "Cincin Kawin", "Buket Bunga", "Kue Pengantin", "Dekorasi Bunga", "Undangan", "Meja Resepsi", "Kursi Tamu", "DJ atau Band", "Foto Booth", "Fotografer", "Videografer", "Bridesmaid", "Groomsmen", "Orang Tua Pengantin", "Lampu Fairy", "Balon", "Pita", "Meja Makanan", "Catering", "MC", "Pemberkatan", "Akad Nikah", "Mas Kawin", "Seserahan", "Hiasan Meja", "Tamu Undangan", "Amplop", "Souvenir Tamu", "Angpao", "Musik Romantis", "Tari Pembuka", "Pidato", "Toast", "Lempar Buket", "Mobil Pengantin", "Dansa", "Lampu Sorot", "Pesta Bujang", "Calling"
    },
    ["Makanan Kaleng"] = {"Sarden", "Tuna Kaleng", "Kornet Sapi", "Kacang Merah", "Jagung Manis", "Tomat Kaleng", "Sup Kaleng", "Ayam Kaleng", "Udang Kaleng", "Kepiting Kaleng", "Tiram Kaleng", "Salmon Kaleng", "Makarel", "Buncis Kaleng", "Kacang Polong", "Jamur Kaleng", "Buah Persik Kaleng", "Nanas Kaleng", "Leci Kaleng", "Mangga Kaleng", "Susu Kaleng", "Susu Kental Manis", "Santan Kaleng", "Kari Kaleng", "Chili Kaleng", "Baked Beans", "Pasta Tomat", "Saus Tomat Kaleng", "Bayam Kaleng", "Asparagus Kaleng", "Artichoke Kaleng", "Rebung Kaleng", "Hati Ayam Kaleng", "Daging Olahan Kaleng", "Lentil Kaleng", "Chickpea Kaleng", "Cumi Kaleng", "Belut Kaleng", "Anchovy Kaleng", "Foie Gras Kaleng"
        "Apple", "Banana", "Orange", "Mango", "Watermelon", "Grape", "Strawberry", "Carrot", "Spinach", "Tomato", "Broccoli", "Eggplant", "Cucumber", "Avocado", "Melon", "Rambutan", "Green Beans", "Shallot", "Garlic", "Longan", "Celery", "Cabbage", "Pumpkin", "Pineapple", "Papaya", "Snake Fruit", "Durian", "Coconut", "Water Spinach", "Mustard Greens", "Corn", "Potato", "Chili Pepper", "Pear", "Jackfruit", "Lychee", "Soursop", "Starfruit", "Guava", "Water Apple", "Kiwi", "Lemon", "Lime", "Passion Fruit", "Dragon Fruit", "Mangosteen", "Persimmon", "Cherry", "Blueberry", "Raspberry", "Blackberry", "Peach", "Plum", "Apricot", "Olive", "Date", "Jicama", "Sweet Potato", "Taro", "Chayote", "Butternut Squash", "Bitter Melon", "Bell Pepper", "Asparagus", "Radish", "Bamboo Shoot", "Scallion", "Mushroom", "Oyster Mushroom", "Wood Ear Mushroom", "Cauliflower", "Lettuce", "Zucchini", "Ginger", "Turmeric", "Galangal", "Pea", "Okra", "Edamame", "Pomegranate", "Ambarella", "Sapodilla", "Breadfruit", "Cempedak", "Cassava", "Beet", "Grapefruit", "Tangerine", "Mandarin", "Clementine", "Nectarine", "Fig", "Cranberry", "Gooseberry", "Currant", "Boysenberry", "Mulberry", "Elderberry", "Acai Berry", "Goji Berry", "Cantaloupe", "Honeydew", "Honeycrisp Apple", "Granny Smith Apple", "Plantain", "Kumquat", "Yuzu", "Pomelo", "Blood Orange", "Key Lime", "Quince", "Loquat", "Medlar", "Feijoa", "Tamarind", "Amla", "Salak", "Duku", "Langsat", "Kale", "Arugula", "Bok Choy", "Napa Cabbage", "Brussels Sprouts", "Artichoke", "Leek", "Onion", "Red Onion", "White Onion", "Sweet Onion", "Chives", "Fennel", "Turnip", "Parsnip", "Rutabaga", "Yam", "Acorn Squash", "Spaghetti Squash", "Yellow Squash", "Jalapeno", "Habanero", "Cayenne Pepper", "Serrano Pepper", "Poblano Pepper", "Ghost Pepper", "Carolina Reaper", "Snap Pea", "Snow Pea", "Lima Bean", "Rhubarb", "Potato Chips", "Cassava Chips", "Popcorn", "Chocolate", "Candy", "Biscuit", "Wafer", "Roasted Peanuts", "Fritters", "Fried Banana"
    },
    ["Makanan yang Bisa Digoreng"] = {"Ayam Goreng", "Tempe Goreng", "Tahu Goreng", "Pisang Goreng", "Ubi Goreng", "Singkong Goreng", "Kentang Goreng", "Telur Goreng", "Ikan Goreng", "Udang Goreng", "Bakwan", "Risoles", "Lumpia", "Martabak", "Donat", "Churros", "Mozzarella Sticks", "Onion Ring", "Calamari", "Spring Roll", "Samosa", "Falafel", "Corn Dog", "Fish and Chips", "Schnitzel", "Katsu", "Gyoza Goreng", "Wonton Goreng", "Kroket", "Pastel", "Cireng", "Cilor", "Batagor", "Siomay Goreng", "Nugget", "Sosis Goreng", "Perkedel", "Tahu Isi", "Bakpao Goreng", "Onde-Onde"
        "Apple", "Banana", "Orange", "Mango", "Watermelon", "Grape", "Strawberry", "Carrot", "Spinach", "Tomato", "Broccoli", "Eggplant", "Cucumber", "Avocado", "Melon", "Rambutan", "Green Beans", "Shallot", "Garlic", "Longan", "Celery", "Cabbage", "Pumpkin", "Pineapple", "Papaya", "Snake Fruit", "Durian", "Coconut", "Water Spinach", "Mustard Greens", "Corn", "Potato", "Chili Pepper", "Pear", "Jackfruit", "Lychee", "Soursop", "Starfruit", "Guava", "Water Apple", "Kiwi", "Lemon", "Lime", "Passion Fruit", "Dragon Fruit", "Mangosteen", "Persimmon", "Cherry", "Blueberry", "Raspberry", "Blackberry", "Peach", "Plum", "Apricot", "Olive", "Date", "Jicama", "Sweet Potato", "Taro", "Chayote", "Butternut Squash", "Bitter Melon", "Bell Pepper", "Asparagus", "Radish", "Bamboo Shoot", "Scallion", "Mushroom", "Oyster Mushroom", "Wood Ear Mushroom", "Cauliflower", "Lettuce", "Zucchini", "Ginger", "Turmeric", "Galangal", "Pea", "Okra", "Edamame", "Pomegranate", "Ambarella", "Sapodilla", "Breadfruit", "Cempedak", "Cassava", "Beet", "Grapefruit", "Tangerine", "Mandarin", "Clementine", "Nectarine", "Fig", "Cranberry", "Gooseberry", "Currant", "Boysenberry", "Mulberry", "Elderberry", "Acai Berry", "Goji Berry", "Cantaloupe", "Honeydew", "Honeycrisp Apple", "Granny Smith Apple", "Plantain", "Kumquat", "Yuzu", "Pomelo", "Blood Orange", "Key Lime", "Quince", "Loquat", "Medlar", "Feijoa", "Tamarind", "Amla", "Salak", "Duku", "Langsat", "Kale", "Arugula", "Bok Choy", "Napa Cabbage", "Brussels Sprouts", "Artichoke", "Leek", "Onion", "Red Onion", "White Onion", "Sweet Onion", "Chives", "Fennel", "Turnip", "Parsnip", "Rutabaga", "Yam", "Acorn Squash", "Spaghetti Squash", "Yellow Squash", "Jalapeno", "Habanero", "Cayenne Pepper", "Serrano Pepper", "Poblano Pepper", "Ghost Pepper", "Carolina Reaper", "Snap Pea", "Snow Pea", "Lima Bean", "Rhubarb", "Potato Chips", "Cassava Chips", "Popcorn", "Chocolate", "Candy", "Biscuit", "Wafer", "Roasted Peanuts", "Fritters", "Fried Banana"
    },
    ["Bahasa Gaul dan Singkatan Internet"] = {"LOL", "OMG", "BRB", "AFK", "GG", "WTF", "IDK", "IMO", "IMHO", "FYI", "TBH", "LMAO", "ROFL", "SMH", "NGL", "IRL", "DM", "PM", "TBT", "FOMO", "YOLO", "GOAT", "Slay", "Vibe", "Lowkey", "Highkey", "No Cap", "Cap", "Bet", "Sus", "Simp", "Karen", "Boomer", "Flex", "Clout", "Mood", "Salty", "Stan", "Ship", "OTP", "Cringe", "Based", "Ratio", "W", "L", "Hit Different", "Bussin", "Fire", "Lit", "Woke", "Ghost", "Situationship", "Rizz", "NPC", "Main Character", "Red Flag", "Green Flag", "Touch Grass", "Skill Issue"
        "Head", "Hair", "Forehead", "Eyebrow", "Eye", "Nose", "Ear", "Cheek", "Lip", "Mouth", "Tooth", "Tongue", "Chin", "Neck", "Shoulder", "Chest", "Stomach", "Waist", "Hip", "Back", "Arm", "Elbow", "Wrist", "Hand", "Palm", "Finger", "Nail", "Thigh", "Knee", "Calf", "Ankle", "Foot", "Sole", "Toe", "Heel", "Eyelash", "Nose Hair", "Adam's Apple", "Rib", "Spine", "Buttocks", "Armpit", "Pulse", "Blood Vessel", "Skin", "Muscle", "Bone", "Joint", "Skull", "Brain", "Bone Marrow", "Nerve", "Heart", "Lung", "Liver", "Gallbladder", "Pancreas", "Spleen", "Kidney", "Bladder", "Large Intestine", "Small Intestine", "Appendix", "Esophagus", "Thyroid", "Tonsil", "Throat", "Tendon", "Ligament", "Eyelid", "Eyeball", "Jaw", "Gums", "Palate", "Collarbone", "Shin", "Thumb", "Index Finger", "Middle Finger", "Ring Finger", "Pinky Finger", "Knuckle", "Upper Arm", "Forearm", "Bicep", "Tricep", "Femur", "Kneecap", "Blood", "Scalp", "Temple", "Nostril", "Earlobe", "Eardrum", "Pupil", "Iris", "Cornea", "Retina", "Optic Nerve", "Tear Duct", "Molar", "Canine", "Incisor", "Wisdom Tooth", "Enamel", "Uvula", "Salivary Gland", "Vocal Cords", "Trachea", "Bronchi", "Alveoli", "Diaphragm", "Aorta", "Artery", "Vein", "Capillary", "Red Blood Cell", "White Blood Cell", "Platelet", "Plasma", "Lymph Node", "Adrenal Gland", "Pituitary Gland", "Hypothalamus", "Cerebellum", "Brainstem", "Spinal Cord", "Vertebra", "Pelvis", "Tailbone", "Humerus", "Radius", "Ulna", "Tibia", "Fibula", "Patella", "Tarsal", "Metatarsal", "Carpal", "Metacarpal", "Phalanges"
    },
        ["Saus dan Bumbu Pelengkap"] = {"Saus Tomat", "Mayones", "Mustard", "Saus Cabai", "Kecap Manis", "Kecap Asin", "Sambal", "Saus BBQ", "Ranch", "Thousand Island", "Caesar", "Vinaigrette", "Saus Teriyaki", "Saus Tiram", "Saus Ikan", "Saus Hoisin", "Sriracha", "Tabasco", "Wasabi", "Soy Sauce", "Worcestershire", "Hollandaise", "Bechamel", "Pesto", "Hummus", "Guacamole", "Salsa", "Tzatziki", "Aioli", "Tartar Sauce", "Cocktail Sauce", "Saus Asam Manis", "Saus Padang", "Bumbu Kacang", "Saus Rendang", "Saus Gulai", "Saus Kari", "Buffalo Sauce", "Honey Mustard", "Blue Cheese"
        "Apple", "Banana", "Orange", "Mango", "Watermelon", "Grape", "Strawberry", "Carrot", "Spinach", "Tomato", "Broccoli", "Eggplant", "Cucumber", "Avocado", "Melon", "Rambutan", "Green Beans", "Shallot", "Garlic", "Longan", "Celery", "Cabbage", "Pumpkin", "Pineapple", "Papaya", "Snake Fruit", "Durian", "Coconut", "Water Spinach", "Mustard Greens", "Corn", "Potato", "Chili Pepper", "Pear", "Jackfruit", "Lychee", "Soursop", "Starfruit", "Guava", "Water Apple", "Kiwi", "Lemon", "Lime", "Passion Fruit", "Dragon Fruit", "Mangosteen", "Persimmon", "Cherry", "Blueberry", "Raspberry", "Blackberry", "Peach", "Plum", "Apricot", "Olive", "Date", "Jicama", "Sweet Potato", "Taro", "Chayote", "Butternut Squash", "Bitter Melon", "Bell Pepper", "Asparagus", "Radish", "Bamboo Shoot", "Scallion", "Mushroom", "Oyster Mushroom", "Wood Ear Mushroom", "Cauliflower", "Lettuce", "Zucchini", "Ginger", "Turmeric", "Galangal", "Pea", "Okra", "Edamame", "Pomegranate", "Ambarella", "Sapodilla", "Breadfruit", "Cempedak", "Cassava", "Beet", "Grapefruit", "Tangerine", "Mandarin", "Clementine", "Nectarine", "Fig", "Cranberry", "Gooseberry", "Currant", "Boysenberry", "Mulberry", "Elderberry", "Acai Berry", "Goji Berry", "Cantaloupe", "Honeydew", "Honeycrisp Apple", "Granny Smith Apple", "Plantain", "Kumquat", "Yuzu", "Pomelo", "Blood Orange", "Key Lime", "Quince", "Loquat", "Medlar", "Feijoa", "Tamarind", "Amla", "Salak", "Duku", "Langsat", "Kale", "Arugula", "Bok Choy", "Napa Cabbage", "Brussels Sprouts", "Artichoke", "Leek", "Onion", "Red Onion", "White Onion", "Sweet Onion", "Chives", "Fennel", "Turnip", "Parsnip", "Rutabaga", "Yam", "Acorn Squash", "Spaghetti Squash", "Yellow Squash", "Jalapeno", "Habanero", "Cayenne Pepper", "Serrano Pepper", "Poblano Pepper", "Ghost Pepper", "Carolina Reaper", "Snap Pea", "Snow Pea", "Lima Bean", "Rhubarb", "Potato Chips", "Cassava Chips", "Popcorn", "Chocolate", "Candy", "Biscuit", "Wafer", "Roasted Peanuts", "Fritters", "Fried Banana"
    },
    ["Hal di Taman Hiburan"] = {"Roller Coaster", "Ferris Wheel", "Merry-Go-Round", "Bumper Car", "Wahana Air", "Rumah Hantu", "Terowongan Cinta", "Drop Tower", "Viking", "Kora-Kora", "Flying Fox", "Trampolin", "Balon Udara", "Kereta Mini", "Peta Taman", "Antrian Panjang", "Tiket Masuk", "Penjual Balon", "Cotton Candy", "Popcorn", "Hot Dog", "Suvenir", "Foto Booth", "Karakter Maskot", "Pertunjukan Air Mancur", "Atraksi Sirkus", "Parade", "Kembang Api", "Lampu Warna-Warni", "Musik Keras", "Anak Kecil Menangis", "Grup Keluarga", "Topi Lucu", "Kaca Mata Hitam", "Sepatu Nyaman", "Loker Penitipan", "Peta Lokasi", "Toilet Umum", "Tempat Makan", "Toko Suvenir"
        "Polar Bear", "Penguin", "Emperor Penguin", "King Penguin", "Adelie Penguin", "Arctic Fox", "Arctic Hare", "Arctic Wolf", "Snowy Owl", "Walrus", "Seal", "Harp Seal", "Weddell Seal", "Leopard Seal", "Elephant Seal", "Ringed Seal", "Bearded Seal", "Sea Lion", "Narwhal", "Beluga Whale", "Bowhead Whale", "Orca", "Killer Whale", "Humpback Whale", "Blue Whale", "Reindeer", "Caribou", "Moose", "Musk Ox", "Snow Leopard", "Siberian Tiger", "Siberian Husky", "Alaskan Malamute", "Samoyed", "St. Bernard", "Yak", "Mountain Goat", "Bighorn Sheep", "Dall Sheep", "Ibex", "Chamois", "Pika", "Marmot", "Alpine Marmot", "Lemming", "Vole", "Stoat", "Ermine", "Wolverine", "Lynx", "Canada Lynx", "Eurasian Lynx", "Grizzly Bear", "Kodiak Bear", "Brown Bear", "Bald Eagle", "Gyrfalcon", "Ptarmigan", "Willow Ptarmigan", "Rock Ptarmigan", "Puffin", "Atlantic Puffin", "Albatross", "Wandering Albatross", "Petrel", "Snow Petrel", "Skua", "Tern", "Arctic Tern", "Guillemot", "Auk", "Cormorant", "King Crab", "Red King Crab", "Snow Crab", "Greenland Shark", "Arctic Char", "Cod", "Atlantic Cod", "Halibut", "Icefish", "Antarctic Krill", "Sea Otter", "Beaver", "Mink", "Otter", "River Otter", "Porcupine", "Snowshoe Hare", "Red Fox", "Gray Wolf", "Elk", "Bison", "Wood Bison", "Chinchilla", "Andean Condor", "Llama", "Alpaca", "Vicuna", "Guanaco", "Snow Monkey", "Japanese Macaque", "Red-Crowned Crane", "Steller's Sea Eagle", "Woolly Mammoth", "Woolly Rhinoceros", "Tardigrade", "Ice Worm", "Springtail", "Bumblebee", "Forest", "Mountain", "Beach", "River", "Lake", "Desert", "Valley", "Cave", "Island", "Swamp", "Hill", "Sea", "Ocean", "Cliff", "Canyon", "Estuary", "Bay", "Strait", "Savanna", "Grassland", "Rainforest", "Mangrove Forest", "Waterfall", "Volcanic Crater", "Sand Desert", "Snowfield", "Polar Region", "Tundra", "Taiga", "Steppe", "Fjord", "Delta", "Lagoon", "Atoll", "Coral Reef", "Ocean Trench", "Archipelago", "Peninsula", "Plateau", "Lowland", "Hills", "Mountain Range", "Oasis", "Peat Swamp", "Underwater Cave", "Glacier", "Volcano", "Summit", "Ridge", "Plain"
    },
    ["Hal di Pesta Pernikahan"] = {"Gaun Pengantin", "Jas Pengantin", "Cincin Kawin", "Buket Bunga", "Kue Pengantin", "Dekorasi Bunga", "Undangan", "Meja Resepsi", "Kursi Tamu", "DJ atau Band", "Foto Booth", "Fotografer", "Videografer", "Bridesmaid", "Groomsmen", "Orang Tua Pengantin", "Lampu Fairy", "Balon", "Pita", "Meja Makanan", "Catering", "MC", "Pemberkatan", "Akad Nikah", "Mas Kawin", "Seserahan", "Hiasan Meja", "Tamu Undangan", "Amplop", "Souvenir Tamu", "Angpao", "Musik Romantis", "Tari Pembuka", "Pidato", "Toast", "Lempar Buket", "Mobil Pengantin", "Dansa", "Lampu Sorot", "Pesta Bujang"
        "Macet", "Ban Kempes", "Ketiduran", "Alarm Tidak Berbunyi", "Ketinggalan Bus", "Hujan Deras", "Lupa Barang", "Sakit Perut", "Tidak Bisa Parkir", "Kunci Ketinggalan", "HP Mati", "GPS Salah Arah", "Kecelakaan di Jalan", "Antrian Panjang", "Lift Rusak", "Ketinggalan Kereta", "Bensin Habis", "Mogok di Jalan", "Salah Rute", "Kucing Kabur", "Harus Balik ke Rumah", "Terlambat Bangun", "Baju Belum Kering", "Lupa Ada Acara", "Sinyal Merah Terus", "Hewan Menyebrang Jalan", "Jalan Ditutup", "Demonstrasi", "Banjir", "Kabut Tebal", "Sepatu Putus", "Rambut Basah", "Makanan Tumpah ke Baju", "Bertemu Teman Lama", "Antrian ATM Panjang", "Warung Tutup", "Salah Ambil Jalan", "Terlalu Lama di Toilet", "Handphone Hilang", "Harus Jemput Seseorang", "Walking", "Running", "Jogging", "Sprinting", "Jumping", "Hopping", "Skipping", "Leaping", "Crawling", "Creeping", "Climbing", "Swimming", "Diving", "Floating", "Flying", "Gliding", "Soaring", "Hovering", "Slithering", "Sliding", "Skating", "Skiing", "Snowboarding", "Surfing", "Rolling", "Tumbling", "Spinning", "Twirling", "Dancing", "Marching", "Stomping", "Tiptoeing", "Sneaking", "Stalking", "Strutting", "Swaggering", "Strolling", "Sauntering", "Wandering", "Hiking", "Trekking", "Pacing", "Limping", "Hobbling", "Staggering", "Stumbling", "Tripping", "Falling", "Dropping", "Sinking", "Rising", "Ascending", "Descending", "Swinging", "Swaying", "Rocking", "Bouncing", "Springing", "Vaulting", "Hurdling", "Cartwheeling", "Somersaulting", "Flipping", "Backflipping", "Frontflipping", "Handstanding", "Galloping", "Trotting", "Cantering", "Prowling", "Pouncing", "Lunging", "Charging", "Dashing", "Rushing", "Hurrying", "Speeding", "Zooming", "Darting", "Bolting", "Fleeing", "Escaping", "Chasing", "Pursuing", "Following", "Leading", "Guiding", "Steering", "Driving", "Riding", "Cycling", "Pedaling", "Rowing", "Paddling", "Sailing", "Drifting", "Cruising", "Coasting", "Freefalling", "Parachuting", "Rappelling", "Zip-Lining", "Bungee Jumping", "Paragliding", "Hang Gliding", "Teleporting", "Levitating", "Moonwalking", "Shuffling", "Waddling", "Scuttling", "Scurrying", "Scampering", "Writhing", "Wiggling", "Squirming", "Inchworming", "Burrowing", "Digging", "Calling"
    },
    ["Hal yang Lucu dan Bikin Ketawa"] = {"Meme", "Stand-Up Comedy", "Kartun Lucu", "Video Kucing", "Fail Compilation", "Prank", "Dad Joke", "Pun", "Parodi", "Tiktoker Lucu", "Reels Lucu", "Orang Terpeleset", "Bayi Tertawa", "Hewan Bertingkah Lucu", "Sulap Gagal", "Autocorrect Error", "Typo Lucu", "Ekspresi Wajah Lucu", "Kostum Konyol", "Tarian Konyol", "Suara Aneh", "Lagu Parodi", "Film Komedi", "Serial Komedi", "Rowan Atkinson", "Charlie Chaplin", "Kevin Hart", "Mr. Bean", "Monty Python", "SpongeBob", "Tom and Jerry", "Momen Canggung", "Orang Tersandung", "Ketawa Menular", "Joke Receh", "Bapak Bapak Jokes", "Teman yang Konyol", "Situasi Absurd", "Reaksi Lebay", "Ekspresi Kaget"
        "WhatsApp", "Instagram", "TikTok", "Facebook", "YouTube", "Shopee", "Tokopedia", "Gojek", "Grab", "Google", "Chrome", "Gmail", "Google Maps", "Spotify", "Netflix", "Discord", "Telegram", "Zoom", "Pinterest", "LinkedIn", "Snapchat", "Duolingo", "Messenger", "CapCut", "Canva", "Roblox", "Twitch", "Reddit", "Twitter", "X", "Waze", "Lazada", "Traveloka", "OVO", "GoPay", "Dana", "Microsoft Teams", "Notion", "Trello", "Slack", "Figma", "Photoshop", "Lightroom", "Shazam", "SoundCloud", "Threads", "Signal", "Viber", "Line", "KakaoTalk", "WeChat", "Skype", "FaceTime", "Vimeo", "Bilibili", "Crunchyroll", "Disney+", "Apple TV", "Prime Video", "Tumblr", "Apple Music", "Audible", "Kindle", "Kahoot", "Google Classroom", "Google Docs", "Google Sheets", "Google Drive", "Uber", "Amazon", "PayPal", "Safari", "Firefox", "Microsoft Edge", "Opera", "Microsoft Word", "Microsoft Excel", "PowerPoint", "Blogger", "Wattpad", "Webtoon", "Brave", "DuckDuckGo", "Tor Browser", "Outlook", "Yahoo Mail", "ProtonMail", "Dropbox", "OneDrive", "iCloud", "Box", "Mega", "Evernote", "OneNote", "Todoist", "Asana", "Monday", "Jira", "ClickUp", "Airtable", "Miro", "Illustrator", "Premiere Pro", "After Effects", "InDesign", "Audacity", "OBS Studio", "Streamlabs", "VLC", "WinRAR", "7-Zip", "Steam", "Epic Games", "Origin", "Battle.net", "Ubisoft Connect", "GOG Galaxy", "Xbox App", "PlayStation App", "Nintendo Switch Online", "Airbnb", "Booking.com", "Expedia", "Agoda", "TripAdvisor", "Skyscanner", "Uber Eats", "DoorDash", "Grubhub", "Deliveroo", "Foodpanda", "Zomato", "Yelp", "Venmo", "Cash App", "Zelle", "Stripe", "Wise", "Revolut", "Coinbase", "Binance", "Robinhood", "TradingView", "MetaTrader", "Strava", "MyFitnessPal", "Headspace", "Calm", "Fitbit", "Tinder", "Blox Fruits", "Brookhaven", "Adopt Me", "Tower of Hell", "Jailbreak", "Doors", "Arsenal", "Piggy", "Royale High", "MeepCity"
    },
        ["Hal yang Menggigit atau Menyengat"] = {"Nyamuk", "Lebah", "Tawon", "Semut Api", "Laba-Laba", "Kalajengking", "Kelabang", "Lipan", "Kutu", "Tungau", "Kutu Busuk", "Kutu Rambut", "Kepiting", "Udang", "Lobster", "Ular", "Buaya", "Piranha", "Belut Listrik", "Ubur-Ubur", "Bulu Babi", "Lionfish", "Hiu", "Anjing", "Kucing", "Harimau", "Singa", "Serigala", "Rubah", "Monyet", "Hamster", "Kelinci", "Tupai", "Semut Hitam", "Kumbang Tanduk", "Capung", "Belalang", "Jangkrik", "Kecoa", "Rayap"
        "Table", "Chair", "Wardrobe", "Bed", "Bench", "Sofa", "Tripod", "Ladder", "Dog", "Cat", "Cow", "Horse", "Chicken", "Duck", "Goose", "Turkey", "Penguin", "Ostrich", "Ant", "Spider", "Cockroach", "Centipede", "Millipede", "Crab", "Shrimp", "Starfish", "Octopus", "Squid", "Ladybug", "Cricket", "Grasshopper", "Beetle", "Scorpion", "Human", "Elephant", "Giraffe", "Lion", "Tiger", "Bear", "Monkey", "Gorilla", "Kangaroo", "Rabbit", "Mouse", "Goat", "Sheep", "Pig", "Deer", "Zebra", "Rhinoceros", "Hippopotamus", "Crocodile", "Tortoise", "Sea Turtle", "Lizard", "Komodo Dragon", "Frog", "Bird", "Eagle", "Pigeon", "Flamingo", "Stork", "Mosquito", "Fly", "Bee", "Butterfly", "Dragonfly", "Dining Table", "Study Desk", "Stool", "Bar Stool", "Footstool", "Ottoman", "Armchair", "Recliner", "Rocking Chair", "Folding Chair", "High Chair", "Wheelchair", "Nightstand", "Coffee Table", "End Table", "Dresser", "Desk", "Easel", "Music Stand", "Microphone Stand", "Camera Tripod", "Telescope Tripod", "Step Ladder", "Sawhorse", "Workbench", "Grill", "Barbecue", "Bathtub", "Piano", "Grand Piano", "Wolf", "Fox", "Coyote", "Hyena", "Cheetah", "Leopard", "Jaguar", "Panther", "Cougar", "Lynx", "Bobcat", "Panda", "Red Panda", "Koala", "Wombat", "Wolverine", "Badger", "Otter", "Beaver", "Raccoon", "Skunk", "Squirrel", "Chipmunk", "Guinea Pig", "Rat", "Ferret", "Hedgehog", "Porcupine", "Armadillo", "Pangolin", "Anteater", "Sloth", "Chimpanzee", "Orangutan", "Baboon", "Lemur", "Camel", "Llama", "Alpaca", "Donkey", "Mule", "Buffalo", "Bison", "Bull", "Moose", "Elk", "Reindeer", "Antelope", "Gazelle", "Alligator", "Iguana", "Chameleon", "Gecko", "Toad", "Salamander", "Newt", "Axolotl", "Owl", "Hawk", "Parrot", "Peacock", "Swan", "Pelican"
    },
    ["Hal yang Bisa Dipanggang"] = {"Roti", "Pizza", "Kue", "Cookies", "Brownies", "Muffin", "Croissant", "Bagel", "Pretzel", "Lasagna", "Macaroni Cheese", "Chicken Pie", "Apple Pie", "Cheesecake", "Banana Bread", "Carrot Cake", "Cinnamon Roll", "Puff Pastry", "Quiche", "Frittata", "Roast Chicken", "Daging Panggang", "Salmon Panggang", "Kentang Panggang", "Ubi Panggang", "Jagung Panggang", "Paprika Panggang", "Zucchini Panggang", "Terong Panggang", "Jamur Panggang", "Bawang Panggang", "Tiramisu Panggang", "Soufflé", "Pavlova", "Tart", "Galette", "Focaccia", "Calzone", "Stromboli", "Empanada"
        "Apple", "Banana", "Orange", "Mango", "Watermelon", "Grape", "Strawberry", "Carrot", "Spinach", "Tomato", "Broccoli", "Eggplant", "Cucumber", "Avocado", "Melon", "Rambutan", "Green Beans", "Shallot", "Garlic", "Longan", "Celery", "Cabbage", "Pumpkin", "Pineapple", "Papaya", "Snake Fruit", "Durian", "Coconut", "Water Spinach", "Mustard Greens", "Corn", "Potato", "Chili Pepper", "Pear", "Jackfruit", "Lychee", "Soursop", "Starfruit", "Guava", "Water Apple", "Kiwi", "Lemon", "Lime", "Passion Fruit", "Dragon Fruit", "Mangosteen", "Persimmon", "Cherry", "Blueberry", "Raspberry", "Blackberry", "Peach", "Plum", "Apricot", "Olive", "Date", "Jicama", "Sweet Potato", "Taro", "Chayote", "Butternut Squash", "Bitter Melon", "Bell Pepper", "Asparagus", "Radish", "Bamboo Shoot", "Scallion", "Mushroom", "Oyster Mushroom", "Wood Ear Mushroom", "Cauliflower", "Lettuce", "Zucchini", "Ginger", "Turmeric", "Galangal", "Pea", "Okra", "Edamame", "Pomegranate", "Ambarella", "Sapodilla", "Breadfruit", "Cempedak", "Cassava", "Beet", "Grapefruit", "Tangerine", "Mandarin", "Clementine", "Nectarine", "Fig", "Cranberry", "Gooseberry", "Currant", "Boysenberry", "Mulberry", "Elderberry", "Acai Berry", "Goji Berry", "Cantaloupe", "Honeydew", "Honeycrisp Apple", "Granny Smith Apple", "Plantain", "Kumquat", "Yuzu", "Pomelo", "Blood Orange", "Key Lime", "Quince", "Loquat", "Medlar", "Feijoa", "Tamarind", "Amla", "Salak", "Duku", "Langsat", "Kale", "Arugula", "Bok Choy", "Napa Cabbage", "Brussels Sprouts", "Artichoke", "Leek", "Onion", "Red Onion", "White Onion", "Sweet Onion", "Chives", "Fennel", "Turnip", "Parsnip", "Rutabaga", "Yam", "Acorn Squash", "Spaghetti Squash", "Yellow Squash", "Jalapeno", "Habanero", "Cayenne Pepper", "Serrano Pepper", "Poblano Pepper", "Ghost Pepper", "Carolina Reaper", "Snap Pea", "Snow Pea", "Lima Bean", "Rhubarb", "Potato Chips", "Cassava Chips", "Popcorn", "Chocolate", "Candy", "Biscuit", "Wafer", "Roasted Peanuts", "Fritters", "Fried Banana"
    },
            ["Hal tentang Musim Dingin"] = {"Salju", "Mantel Tebal", "Syal", "Sarung Tangan", "Topi Kupluk", "Sepatu Bot Salju", "Ski", "Snowboard", "Seluncuran Salju", "Perosotan Es", "Boneka Salju", "Perang Bola Salju", "Perapian", "Cokelat Panas", "Sup Hangat", "Jaket Tebal", "Selimut", "Kaus Kaki Tebal", "Embun Beku", "Es Batu di Jalan", "Pohon Natal", "Lampu Natal", "Kado Natal", "Rusa Kutub", "Santa Claus", "Salju Turun", "Kabut Dingin", "Hari Pendek", "Malam Panjang", "Bintang Salju", "Kartu Tahun Baru", "Kembang Api Malam Tahun Baru", "Sup Jagung", "Wedang Jahe", "Kolak", "Jaket Bulu", "Heater", "Selimut Elektrik", "Tahun Baru", "Liburan Sekolah"
        "Shirt", "Pants", "Underwear", "Socks", "Shoes", "Sandals", "Towel", "Soap", "Shampoo", "Toothbrush", "Toothpaste", "Perfume", "Deodorant", "Cosmetics", "Glasses", "Book", "Laptop", "Charger", "USB Cable", "Power Adapter", "Umbrella", "Jacket", "Hat", "Scarf", "Wallet", "Passport", "Ticket", "Medicine", "Band-Aid", "Nail Clippers", "Comb", "Pocket Mirror", "Sanitary Pad", "Sunscreen", "Lotion", "Face Cream", "Face Mask", "Earphones", "Power Bank", "Camera", "Memory Card", "Pajamas", "Hotel Slippers", "Tissues", "Plastic Bag", "Padlock", "Luggage Tag", "Neck Pillow", "Eye Mask", "Dress Shirt", "T-Shirt", "Trousers", "Shorts", "Skirt", "Dress", "Raincoat", "Gloves", "Sneakers", "Flip-Flops", "Blanket", "Makeup Pouch", "ID Card", "Cash", "ATM Card", "Sunglasses", "Swimsuit", "Belt", "Tie", "Wet Wipes", "Sweater", "Hoodie", "Cardigan", "Blazer", "Suit", "Coat", "Jeans", "Leggings", "Tracksuit", "Gym Clothes", "Sports Bra", "Boxers", "Briefs", "Undershirt", "Nightgown", "Bathrobe", "Beanie", "Sun Hat", "Cap", "Dress Shoes", "Boots", "Heels", "Running Shoes", "Water Shoes", "Hairbrush", "Hair Dryer", "Hair Straightener", "Curling Iron", "Hair Gel", "Hair Spray", "Hair Ties", "Bobby Pins", "Razor", "Shaving Cream", "Aftershave", "Tweezers", "Nail File", "Cotton Swabs", "Cotton Pads", "Makeup Remover", "Lipstick", "Mascara", "Foundation", "Concealer", "Blush", "Eyeshadow", "Lip Balm", "Hand Sanitizer", "Contact Lenses", "Contact Lens Solution", "Glasses Case", "Vitamins", "Painkillers", "First Aid Kit", "Insect Repellent", "Aloe Vera", "Earplugs", "Headphones", "Tablet", "E-Reader", "Smartwatch", "Camera Lens", "Tripod", "SD Card", "Extension Cord", "Universal Adapter", "Laundry Bag", "Packing Cubes", "Ziploc Bags", "Reusable Water Bottle", "Snacks", "Travel Guide", "Map", "Itinerary", "Boarding Pass", "Visa", "Driver's License", "Credit Card", "Foreign Currency", "Notebook", "Pen", "Rock", "Soil", "Sand", "Water", "Mud", "Gravel", "Coral", "Moss", "Dry Leaf", "Twig"
    },
}

-- ==========================================
-- CATEGORY ALIAS (English → Indonesia)
-- ==========================================
local CategoryAlias = {
    -- ==========================================
    -- ENGLISH → INDONESIA
    -- ==========================================
    ["Animals"] = "Hewan",
    ["Animals Bigger Than You"] = "Hewan yang Lebih Besar dari Kamu",
    ["Animals That Eat Meat"] = "Hewan Pemakan Daging",
    ["Animals That Eat Plants"] = "Hewan Pemakan Tumbuhan",
    ["Animals That Live in Cold Places"] = "Hewan yang Hidup di Tempat Dingin",
    ["Animals With Fur"] = "Hewan Berbulu",
    ["Animals With Stripes or Spots"] = "Hewan Belang atau Bertotol",
    ["Anime Characters"] = "Karakter Anime",
    ["Apps"] = "Aplikasi",
    ["Bad Habits"] = "Kebiasaan Buruk",
    ["Bedtime Routine"] = "Rutinitas Sebelum Tidur",
    ["Birds"] = "Burung",
    ["Body Parts"] = "Bagian Tubuh",
    ["Boys' Names"] = "Nama Anak Laki-laki",
    ["Brands"] = "Merek",
    ["Buildings and Places"] = "Bangunan dan Tempat",
    ["Capital Cities"] = "Ibu Kota Negara",
    ["Car Brands"] = "Merek Mobil",
    ["Cartoon Characters"] = "Karakter Kartun",
    ["Cartoons and TV Shows"] = "Kartun dan Acara TV",
    ["Chores"] = "Pekerjaan Rumah",
    ["Clothing Types"] = "Jenis Pakaian",
    ["Colors"] = "Warna",
    ["Compliments"] = "Pujian",
    ["Countries"] = "Negara",
    ["Crunchy Foods"] = "Makanan Renyah",
    ["Desserts"] = "Makanan Penutup",
    ["Drinks"] = "Minuman",
    ["Electronics"] = "Barang Elektronik",
    ["Emotions"] = "Emosi",
    ["Excuses for Being Late"] = "Alasan Datang Terlambat",
    ["Physical Exercises"] = "Olahraga dan Latihan",
    ["Expensive Things"] = "Barang Mahal",
    ["Fast Food Restaurants"] = "Restoran Cepat Saji",
    ["Fictional Creatures"] = "Makhluk Fiksi",
    ["Flowers and Plants"] = "Bunga dan Tanaman",
    ["Foods"] = "Makanan",
    ["Canned Foods"] = "Makanan Kaleng",
    ["Foods You Can Fry"] = "Makanan yang Bisa Digoreng",
    ["Foods You Eat With a Spoon"] = "Makanan yang Dimakan Pakai Sendok",
    ["Foods You Eat With Your Hands"] = "Makanan yang Dimakan Pakai Tangan",
    ["Fruits and Vegetables"] = "Buah dan Sayuran",
    ["Furniture"] = "Furnitur",
    ["Gems, Rocks and Metals"] = "Permata, Batu, dan Logam",
    ["Girls' Names"] = "Nama Anak Perempuan",
    ["Hairstyles"] = "Gaya Rambut",
    ["Hobbies"] = "Hobi",
    ["Holidays and Celebrations"] = "Hari Raya dan Perayaan",
    ["Ice Cream Flavors"] = "Rasa Es Krim",
    ["Indoor Activities"] = "Kegiatan di Dalam Ruangan",
    ["Insects and Bugs"] = "Serangga",
    ["Internet Slang and Acronyms"] = "Bahasa Gaul dan Singkatan Internet",
    ["Jobs"] = "Pekerjaan",
    ["Junk Food"] = "Makanan Cepat Saji dan Jajanan",
    ["Languages"] = "Bahasa",
    ["Mammals"] = "Mamalia",
    ["Minecraft Items"] = "Item Minecraft",
    ["Movies"] = "Film",
    ["Musical Instruments"] = "Alat Musik",
    ["Outdoor Activities"] = "Kegiatan di Luar Ruangan",
    ["Reptiles"] = "Reptil",
    ["Roblox Games"] = "Game Roblox",
    ["Salty Foods"] = "Makanan Asin",
    ["Sauces and Condiments"] = "Saus dan Bumbu Pelengkap",
    ["School Supplies"] = "Perlengkapan Sekolah",
    ["Sea Creatures"] = "Makhluk Laut",
    ["Snacks"] = "Camilan",
    ["Sports"] = "Olahraga",
    ["Sports Equipment"] = "Peralatan Olahraga",
    ["Steps in a Morning Routine"] = "Rutinitas Pagi",
    ["Summer Things"] = "Hal-hal Musim Panas",
    ["Superheroes and Villains"] = "Pahlawan Super dan Penjahat",
    ["Superpowers"] = "Kekuatan Super",
    ["Things at a Beach"] = "Hal-hal di Pantai",
    ["Things at a Grocery Store"] = "Barang di Supermarket",
    ["Things at a Party"] = "Hal-hal di Pesta",
    ["Things at a Restaurant"] = "Hal-hal di Restoran",
    ["Things at a Theme Park"] = "Hal di Taman Hiburan",
    ["Things at a Wedding"] = "Hal di Pesta Pernikahan",
    ["Things at an Airport"] = "Hal-hal di Bandara",
    ["Things at the Mall"] = "Hal-hal di Mal",
    ["Things Bigger Than a Car"] = "Benda yang Lebih Besar dari Mobil",
    ["Things in a Backpack"] = "Isi Tas Ransel",
    ["Things in a Bathroom"] = "Barang di Kamar Mandi",
    ["Things in a Bedroom"] = "Benda di Kamar Tidur",
    ["Things in a Car"] = "Benda di Mobil",
    ["Things in a City"] = "Benda di kota",
    ["Things in a Classroom"] = "Benda di Ruang Kelas",
    ["Things in a Fridge"] = "Benda di Kulkas",
    ["Things in a Garden"] = "Benda di Kebun",
    ["Things in a Hospital"] = "Hal-hal di Rumah Sakit",
    ["Things in a House"] = "Hal-hal di Rumah",
    ["Things in a Kitchen"] = "Barang di Dapur",
    ["Things in a Suitcase"] = "Barang di Dalam Koper",
    ["Things in Nature"] = "Benda di Alam",
    ["Things in Space"] = "Hal-hal di Luar Angkasa",
    ["Things in the Ocean"] = "Hal-hal di Laut",
    ["Things Made of Metal"] = "Benda dari Logam",
    ["Things Made of Plastic"] = "Benda yang terbuat dari plastik",
    ["Things Made of Wood"] = "Benda dari kayu",
    ["Things on a Farm"] = "Hal-hal di Peternakan",
    ["Things Smaller Than a Shoe"] = "Benda yang lebih kecil dari sepatu",
    ["Things That Are Black"] = "Benda berwarna hitam",
    ["Things That Are Blue"] = "Hal-hal Berwarna Biru",
    ["Things That Are Cold"] = "Hal yang Dingin",
    ["Things That Are Cute and Adorable"] = "Hal yang Lucu dan Bikin Ketawa",
    ["Things That Are Funny"] = "Hal yang Lucu",
    ["Things That Are Green"] = "Hal-hal Berwarna Hijau",
    ["Things That Are Gross"] = "Hal yang Menjijikkan",
    ["Things That Are Heavy"] = "Benda yang berat",
    ["Things That Are Hot"] = "Hal yang Panas",
    ["Things That Are Red"] = "Hal-hal Berwarna Merah",
    ["Things That Are Round"] = "Benda yang Bulat",
    ["Things That Are Sharp"] = "Benda Tajam",
    ["Things That Are Soft"] = "Benda yang Lembut",
    ["Things That Are Sweet"] = "Benda yang Manis",
    ["Things That Are White"] = "Benda yang Berwarna Putih",
    ["Things That Are Yellow"] = "Benda berwarna kuning",
    ["Things That Bite or Sting"] = "Hal yang Menggigit atau Menyengat",
    ["Things That Come in Pairs"] = "Benda yang Berpasangan",
    ["Things That Can Fly"] = "Hal yang Bisa Terbang",
    ["Things That Glow"] = "Benda yang Bercahaya",
    ["Things That Grow"] = "Hal yang Tumbuh",
    ["Things That Have a Tail"] = "Benda yang punya ekor",
    ["Things That Make Noise"] = "Benda yang Berisik",
    ["Things That Make You Cry"] = "Hal yang Bikin Nangis",
    ["Things That Smell Good"] = "Benda yang Wangi",
    ["Things That Spin"] = "Benda yang Berputar",
    ["Things That Use Electricity"] = "Benda yang Menggunakan Listrik",
    ["Things That Have Legs"] = "Benda yang Punya Kaki",
    ["Foods You Can Bake"] = "Hal yang Bisa Dipanggang",
    ["Things You Can Do on a Phone"] = "Hal yang Bisa Dilakukan di HP",
    ["Things You Can Throw"] = "Benda yang Bisa Dilempar",
    ["Types of Fish"] = "Jenis Ikan",
    ["Vehicles"] = "Kendaraan",
    ["Video Game Characters"] = "Karakter Video Game",
    ["Video Games"] = "Video Game",
    ["Ways to Move"] = "Cara Bergerak",
    ["Weapons"] = "Senjata",
    ["Weather and Disasters"] = "Cuaca dan Bencana",
    ["Winter Things"] = "Hal tentang Musim Dingin",
}

-- Lowercase lookup untuk case-insensitive alias matching (semua bahasa)
local CategoryAliasLower = {}
for k, v in pairs(CategoryAlias) do
    CategoryAliasLower[string.lower(k)] = v
end


local Theme = {
    Bg = Color3.fromRGB(14, 17, 26),
    Card = Color3.fromRGB(22, 27, 40),
    Row = Color3.fromRGB(32, 39, 58),
    Accent = Color3.fromRGB(64, 196, 255),
    Orange = Color3.fromRGB(255, 140, 36),
    Gold = Color3.fromRGB(245, 196, 48),
    Green = Color3.fromRGB(46, 196, 112),
    Red = Color3.fromRGB(235, 92, 92),
    Text = Color3.fromRGB(255, 255, 255),
    Muted = Color3.fromRGB(156, 168, 190),
}

local rainbow_sequence = ColorSequence.new({
    ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 75, 110)),
    ColorSequenceKeypoint.new(0.20, Color3.fromRGB(255, 195, 50)),
    ColorSequenceKeypoint.new(0.40, Color3.fromRGB(65, 225, 130)),
    ColorSequenceKeypoint.new(0.60, Color3.fromRGB(64, 196, 255)),
    ColorSequenceKeypoint.new(0.80, Color3.fromRGB(165, 105, 255)),
    ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 75, 110)),
})

local rainbow_gradients = {}

local function attach_moving_rainbow_outline(target_inst, thickness)
    local stroke = Instance.new("UIStroke")
    stroke.Thickness = thickness or 1.8
    stroke.Color = Color3.fromRGB(255, 255, 255)
    stroke.Parent = target_inst

    local grad = Instance.new("UIGradient")
    grad.Color = rainbow_sequence
    grad.Rotation = 0
    grad.Parent = stroke

    table.insert(rainbow_gradients, grad)
    return stroke, grad
end

RunService.RenderStepped:Connect(function(dt)
    for _, grad in ipairs(rainbow_gradients) do
        if grad and grad.Parent then
            grad.Rotation = (grad.Rotation + (dt * 120)) % 360
        end
    end
end)

local is_running = true
local is_vip_unlocked = check_initial_vip_access()
local active_tab = "vip"

-- State WatVIP
local vip_auto_check = true
local vip_auto_answer = true
local vip_current_cat = nil
local vip_candidate_cat = nil
local vip_stable_ticks = 0
local vip_switch_ticks = 0
local vip_used_words = {}
local vip_word_index = {}
local vip_finished_cats = {}

-- State WatFREE (Auto Cat + Max 10 Kata + Next Kata Tulis & Kirim Manual)
local free_auto_check = true
local free_current_cat = nil
local free_candidate_cat = nil
local free_stable_ticks = 0
local free_switch_ticks = 0
local free_copied_words = {}
local free_word_index = {}
local free_copied_count = {}

local SETTLE_TICKS_REQUIRED = 1
local SWITCH_TICKS_REQUIRED = 1

local function add_corner(inst, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius)
    c.Parent = inst
end

local function copy_to_clipboard(text)
    local ok = pcall(function()
        if type(setclipboard) == "function" then
            setclipboard(text)
        elseif type(toclipboard) == "function" then
            toclipboard(text)
        elseif type(set_clipboard) == "function" then
            set_clipboard(text)
        elseif UserInputService then
            UserInputService:SetClipboard(text)
        end
    end)
    return ok
end

local gui = Instance.new("ScreenGui")
gui.Name = "WatHUB_Rebuild_UI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = parent_gui

local main = Instance.new("Frame")
main.Size = UDim2.fromOffset(308, 334)
main.Position = UDim2.new(0.5, -154, 0.11, 0)
main.BackgroundColor3 = Theme.Bg
main.Active = true
main.Parent = gui
add_corner(main, 10)
attach_moving_rainbow_outline(main, 1.8)

local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 32)
header.BackgroundColor3 = Theme.Card
header.Parent = main
add_corner(header, 10)

local user_icon_holder = Instance.new("Frame")
user_icon_holder.Size = UDim2.fromOffset(22, 22)
user_icon_holder.Position = UDim2.fromOffset(7, 5)
user_icon_holder.BackgroundColor3 = Theme.Row
user_icon_holder.Parent = header
add_corner(user_icon_holder, 999)
attach_moving_rainbow_outline(user_icon_holder, 1.6)

local header_user_icon = Instance.new("ImageLabel")
header_user_icon.Size = UDim2.fromScale(1, 1)
header_user_icon.BackgroundTransparency = 1
header_user_icon.Image = USER_ICON_ASSET
header_user_icon.ScaleType = Enum.ScaleType.Crop
header_user_icon.Parent = user_icon_holder
add_corner(header_user_icon, 999)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -86, 1, 0)
title.Position = UDim2.fromOffset(35, 0)
title.BackgroundTransparency = 1
title.RichText = true
title.Text = '<font color="#2EC470">W</font><font color="#FFFFFF">atHUB | </font><font color="#F5C430">' .. CURRENT_GAME_NAME .. '</font>'
title.TextColor3 = Theme.Text
title.Font = Enum.Font.GothamBold
title.TextSize = 10
title.TextTruncate = Enum.TextTruncate.AtEnd
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = header

local min_btn = Instance.new("TextButton")
min_btn.Size = UDim2.fromOffset(22, 18)
min_btn.Position = UDim2.new(1, -48, 0.5, -9)
min_btn.BackgroundColor3 = Theme.Row
min_btn.Text = "-"
min_btn.TextColor3 = Theme.Text
min_btn.Font = Enum.Font.GothamBold
min_btn.TextSize = 11
min_btn.Parent = header
add_corner(min_btn, 4)

local close_btn = Instance.new("TextButton")
close_btn.Size = UDim2.fromOffset(22, 18)
close_btn.Position = UDim2.new(1, -24, 0.5, -9)
close_btn.BackgroundColor3 = Theme.Row
close_btn.Text = "X"
close_btn.TextColor3 = Theme.Red
close_btn.Font = Enum.Font.GothamBold
close_btn.TextSize = 10
close_btn.Parent = header
add_corner(close_btn, 4)

-- Tab Bar: 👑WatVIP | 🎖️WatFREE | ℹ️WatINFO
local tab_bar = Instance.new("Frame")
tab_bar.Size = UDim2.new(1, -16, 0, 28)
tab_bar.Position = UDim2.fromOffset(8, 37)
tab_bar.BackgroundColor3 = Theme.Card
tab_bar.Parent = main
add_corner(tab_bar, 7)

local function create_tab_button(index, total, icon_id, text_val, use_rich)
    local btn = Instance.new("TextButton")
    local width_scale = 1 / total
    btn.Size = UDim2.new(width_scale, -3, 1, -4)
    btn.Position = UDim2.new(width_scale * (index - 1), 2, 0, 2)
    btn.BackgroundColor3 = Theme.Card
    btn.Text = ""
    btn.Parent = tab_bar
    add_corner(btn, 5)

    local text_x = 7
    if icon_id then
        local ic = Instance.new("ImageLabel")
        ic.Size = UDim2.fromOffset(12, 12)
        ic.Position = UDim2.new(0, 6, 0.5, -6)
        ic.BackgroundTransparency = 1
        ic.Image = icon_id
        ic.Parent = btn
        text_x = 20
    end

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -(text_x + 3), 1, 0)
    lbl.Position = UDim2.fromOffset(text_x, 0)
    lbl.BackgroundTransparency = 1
    lbl.RichText = use_rich == true
    lbl.Text = text_val
    lbl.TextColor3 = Theme.Muted
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 8
    lbl.TextTruncate = Enum.TextTruncate.AtEnd
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = btn

    return btn, lbl
end

local vip_tab_btn, vip_tab_label = create_tab_button(
    1,
    3,
    nil,
    '👑<font color="#2EC470">W</font><font color="#FFFFFF">at</font><font color="#F5C430">VIP</font>',
    true
)

local free_tab_btn, free_tab_label = create_tab_button(
    2,
    3,
    nil,
    '⚡<font color="#2EC470">W</font><font color="#FFFFFF">at</font><font color="#FF8C24">FREE</font>',
    true
)

local info_tab_btn, info_tab_label = create_tab_button(
    3,
    3,
    nil,
    'ℹ️<font color="#2EC470">W</font><font color="#FFFFFF">at</font><font color="#40C4FF">INFO</font>',
    true
)

-- ==========================================
-- PAGE 1: TAB 👑WatVIP + KEY GATE & BLUR OVERLAY
-- ==========================================
local vip_page = Instance.new("Frame")
vip_page.Size = UDim2.new(1, -16, 1, -74)
vip_page.Position = UDim2.fromOffset(8, 70)
vip_page.BackgroundTransparency = 1
vip_page.Visible = true
vip_page.Parent = main

local vip_cat_card = Instance.new("Frame")
vip_cat_card.Size = UDim2.new(1, 0, 0, 50)
vip_cat_card.Position = UDim2.fromOffset(0, 0)
vip_cat_card.BackgroundColor3 = Theme.Card
vip_cat_card.Parent = vip_page
add_corner(vip_cat_card, 8)

local vip_cat_caption = Instance.new("TextLabel")
vip_cat_caption.Size = UDim2.new(1, -12, 0, 14)
vip_cat_caption.Position = UDim2.fromOffset(6, 4)
vip_cat_caption.BackgroundTransparency = 1
vip_cat_caption.Text = "Locked Category: (👑WATVIP)"
vip_cat_caption.TextColor3 = Theme.Gold
vip_cat_caption.Font = Enum.Font.GothamBold
vip_cat_caption.TextSize = 8
vip_cat_caption.TextXAlignment = Enum.TextXAlignment.Left
vip_cat_caption.Parent = vip_cat_card

local vip_cat_value = Instance.new("TextLabel")
vip_cat_value.Size = UDim2.new(1, -12, 0, 22)
vip_cat_value.Position = UDim2.fromOffset(6, 20)
vip_cat_value.BackgroundTransparency = 1
vip_cat_value.Text = "Waiting..."
vip_cat_value.TextColor3 = Theme.Gold
vip_cat_value.Font = Enum.Font.GothamBold
vip_cat_value.TextSize = 12
vip_cat_value.TextTruncate = Enum.TextTruncate.AtEnd
vip_cat_value.TextXAlignment = Enum.TextXAlignment.Left
vip_cat_value.Parent = vip_cat_card

local vip_ans_btn = Instance.new("TextButton")
vip_ans_btn.Size = UDim2.new(1, 0, 0, 30)
vip_ans_btn.Position = UDim2.fromOffset(0, 58)
vip_ans_btn.BackgroundColor3 = Theme.Green
vip_ans_btn.Text = "Auto Answer: ON"
vip_ans_btn.TextColor3 = Theme.Text
vip_ans_btn.Font = Enum.Font.GothamBold
vip_ans_btn.TextSize = 10
vip_ans_btn.Parent = vip_page
add_corner(vip_ans_btn, 7)

local vip_cat_btn = Instance.new("TextButton")
vip_cat_btn.Size = UDim2.new(1, 0, 0, 28)
vip_cat_btn.Position = UDim2.fromOffset(0, 96)
vip_cat_btn.BackgroundColor3 = Theme.Row
vip_cat_btn.Text = "Auto Check Category: ON"
vip_cat_btn.TextColor3 = Theme.Accent
vip_cat_btn.Font = Enum.Font.GothamBold
vip_cat_btn.TextSize = 9
vip_cat_btn.Parent = vip_page
add_corner(vip_cat_btn, 6)

local vip_status_bar = Instance.new("TextLabel")
vip_status_bar.Size = UDim2.new(1, 0, 0, 28)
vip_status_bar.Position = UDim2.fromOffset(0, 194)
vip_status_bar.BackgroundColor3 = Theme.Row
vip_status_bar.Text = "Status: Locked (WatVIP Key Required)"
vip_status_bar.TextColor3 = Theme.Muted
vip_status_bar.Font = Enum.Font.Gotham
vip_status_bar.TextSize = 9
vip_status_bar.TextTruncate = Enum.TextTruncate.AtEnd
vip_status_bar.Parent = vip_page
add_corner(vip_status_bar, 6)

-- Overlay kabur/gelap + form input Key & Tombol Get Key Link
local vip_blur_overlay = Instance.new("Frame")
vip_blur_overlay.Size = UDim2.fromScale(1, 1)
vip_blur_overlay.BackgroundColor3 = Color3.fromRGB(9, 12, 20)
vip_blur_overlay.BackgroundTransparency = 0.22
vip_blur_overlay.ZIndex = 10
vip_blur_overlay.Visible = true
vip_blur_overlay.Parent = vip_page
add_corner(vip_blur_overlay, 8)

local key_box_card = Instance.new("Frame")
key_box_card.Size = UDim2.new(1, -16, 0, 156)
key_box_card.Position = UDim2.new(0, 8, 0.5, -78)
key_box_card.BackgroundColor3 = Theme.Card
key_box_card.ZIndex = 12
key_box_card.Parent = vip_blur_overlay
add_corner(key_box_card, 8)
attach_moving_rainbow_outline(key_box_card, 1.4)

local key_title_lbl = Instance.new("TextLabel")
key_title_lbl.Size = UDim2.new(1, -12, 0, 15)
key_title_lbl.Position = UDim2.fromOffset(6, 5)
key_title_lbl.BackgroundTransparency = 1
key_title_lbl.Text = "AKSES WATVIP • INPUT KEY (1 KEY = 1 AKUN)"
key_title_lbl.TextColor3 = Theme.Gold
key_title_lbl.Font = Enum.Font.GothamBold
key_title_lbl.TextSize = 8
key_title_lbl.ZIndex = 13
key_title_lbl.TextXAlignment = Enum.TextXAlignment.Left
key_title_lbl.Parent = key_box_card

local key_feedback_lbl = Instance.new("TextLabel")
key_feedback_lbl.Size = UDim2.new(1, -12, 0, 24)
key_feedback_lbl.Position = UDim2.fromOffset(6, 20)
key_feedback_lbl.BackgroundTransparency = 1
key_feedback_lbl.Text = "Masukkan Key WatVIP. Ambil key melalui tombol di bawah."
key_feedback_lbl.TextColor3 = Theme.Muted
key_feedback_lbl.Font = Enum.Font.Gotham
key_feedback_lbl.TextSize = 8
key_feedback_lbl.LineHeight = 0.95
key_feedback_lbl.TextWrapped = true
key_feedback_lbl.ZIndex = 13
key_feedback_lbl.TextXAlignment = Enum.TextXAlignment.Left
key_feedback_lbl.Parent = key_box_card

local key_input = Instance.new("TextBox")
key_input.Size = UDim2.new(1, -12, 0, 26)
key_input.Position = UDim2.fromOffset(6, 48)
key_input.BackgroundColor3 = Theme.Row
key_input.Text = ""
key_input.PlaceholderText = "Contoh: FREE-3AKS-XICF-7AMH"
key_input.PlaceholderColor3 = Theme.Muted
key_input.TextColor3 = Theme.Text
key_input.Font = Enum.Font.GothamBold
key_input.TextSize = 9
key_input.ClearTextOnFocus = false
key_input.ZIndex = 13
key_input.Parent = key_box_card
add_corner(key_input, 6)

local unlock_key_btn = Instance.new("TextButton")
unlock_key_btn.Size = UDim2.new(1, -12, 0, 26)
unlock_key_btn.Position = UDim2.fromOffset(6, 80)
unlock_key_btn.BackgroundColor3 = Theme.Green
unlock_key_btn.Text = "Activate WatVIP Key"
unlock_key_btn.TextColor3 = Theme.Text
unlock_key_btn.Font = Enum.Font.GothamBold
unlock_key_btn.TextSize = 9
unlock_key_btn.ZIndex = 13
unlock_key_btn.Parent = key_box_card
add_corner(unlock_key_btn, 6)

local get_key_btn = Instance.new("TextButton")
get_key_btn.Size = UDim2.new(1, -12, 0, 26)
get_key_btn.Position = UDim2.fromOffset(6, 112)
get_key_btn.BackgroundColor3 = Theme.Accent
get_key_btn.Text = "🔗 Copy Link Get Key"
get_key_btn.TextColor3 = Theme.Bg
get_key_btn.Font = Enum.Font.GothamBold
get_key_btn.TextSize = 9
get_key_btn.ZIndex = 13
get_key_btn.Parent = key_box_card
add_corner(get_key_btn, 6)

local function set_vip_status(msg, color)
    vip_status_bar.Text = "Status: " .. msg
    vip_status_bar.TextColor3 = color or Theme.Muted
end

-- ==========================================
-- PAGE 2: TAB 🎖️WatFREE (Next Kata 0/20 • Tulis dan Kirim Manual)
-- ==========================================
local free_page = Instance.new("Frame")
free_page.Size = UDim2.new(1, -16, 1, -74)
free_page.Position = UDim2.fromOffset(8, 70)
free_page.BackgroundTransparency = 1
free_page.Visible = false
free_page.Parent = main

local free_cat_card = Instance.new("Frame")
free_cat_card.Size = UDim2.new(1, 0, 0, 50)
free_cat_card.Position = UDim2.fromOffset(0, 0)
free_cat_card.BackgroundColor3 = Theme.Card
free_cat_card.Parent = free_page
add_corner(free_cat_card, 8)

local free_cat_caption = Instance.new("TextLabel")
free_cat_caption.Size = UDim2.new(1, -12, 0, 14)
free_cat_caption.Position = UDim2.fromOffset(6, 4)
free_cat_caption.BackgroundTransparency = 1
free_cat_caption.Text = "Locked Category: (🎖️WATFREE • MAKS 20 WORD)"
free_cat_caption.TextColor3 = Theme.Orange
free_cat_caption.Font = Enum.Font.GothamBold
free_cat_caption.TextSize = 8
free_cat_caption.TextXAlignment = Enum.TextXAlignment.Left
free_cat_caption.Parent = free_cat_card

local free_cat_value = Instance.new("TextLabel")
free_cat_value.Size = UDim2.new(1, -12, 0, 22)
free_cat_value.Position = UDim2.fromOffset(6, 20)
free_cat_value.BackgroundTransparency = 1
free_cat_value.Text = "Waiting..."
free_cat_value.TextColor3 = Theme.Gold
free_cat_value.Font = Enum.Font.GothamBold
free_cat_value.TextSize = 12
free_cat_value.TextTruncate = Enum.TextTruncate.AtEnd
free_cat_value.TextXAlignment = Enum.TextXAlignment.Left
free_cat_value.Parent = free_cat_card

local free_preview_card = Instance.new("Frame")
free_preview_card.Size = UDim2.new(1, 0, 0, 42)
free_preview_card.Position = UDim2.fromOffset(0, 55)
free_preview_card.BackgroundColor3 = Theme.Card
free_preview_card.Parent = free_page
add_corner(free_preview_card, 8)

local free_preview_label = Instance.new("TextLabel")
free_preview_label.Size = UDim2.new(1, -12, 1, 0)
free_preview_label.Position = UDim2.fromOffset(6, 0)
free_preview_label.BackgroundTransparency = 1
free_preview_label.Text = "Next Word: -"
free_preview_label.TextColor3 = Theme.Text
free_preview_label.Font = Enum.Font.GothamBold
free_preview_label.TextSize = 10
free_preview_label.TextTruncate = Enum.TextTruncate.AtEnd
free_preview_label.TextXAlignment = Enum.TextXAlignment.Left
free_preview_label.Parent = free_preview_card

local free_next_btn = Instance.new("TextButton")
free_next_btn.Size = UDim2.new(1, 0, 0, 30)
free_next_btn.Position = UDim2.fromOffset(0, 102)
free_next_btn.BackgroundColor3 = Theme.Orange
free_next_btn.Text = "Next Word (0/20) • Write and Send Manually"
free_next_btn.TextColor3 = Theme.Text
free_next_btn.Font = Enum.Font.GothamBold
free_next_btn.TextSize = 8
free_next_btn.Parent = free_page
add_corner(free_next_btn, 7)

local free_cat_btn = Instance.new("TextButton")
free_cat_btn.Size = UDim2.new(1, 0, 0, 26)
free_cat_btn.Position = UDim2.fromOffset(0, 137)
free_cat_btn.BackgroundColor3 = Theme.Row
free_cat_btn.Text = "Auto Check Category: ON"
free_cat_btn.TextColor3 = Theme.Accent
free_cat_btn.Font = Enum.Font.GothamBold
free_cat_btn.TextSize = 9
free_cat_btn.Parent = free_page
add_corner(free_cat_btn, 6)

local free_status_bar = Instance.new("TextLabel")
free_status_bar.Size = UDim2.new(1, 0, 0, 28)
free_status_bar.Position = UDim2.fromOffset(0, 194)
free_status_bar.BackgroundColor3 = Theme.Row
free_status_bar.Text = "Status: Click Next Word, then write and send manually"
free_status_bar.TextColor3 = Theme.Muted
free_status_bar.Font = Enum.Font.Gotham
free_status_bar.TextSize = 8
free_status_bar.TextTruncate = Enum.TextTruncate.AtEnd
free_status_bar.Parent = free_page
add_corner(free_status_bar, 6)

local function set_free_status(msg, color)
    free_status_bar.Text = "Status: " .. msg
    free_status_bar.TextColor3 = color or Theme.Muted
end

-- ==========================================
-- PAGE 3: TAB ℹ️WatINFO
-- ==========================================
local info_page = Instance.new("ScrollingFrame")
info_page.Size = UDim2.new(1, -16, 1, -74)
info_page.Position = UDim2.fromOffset(8, 70)
info_page.BackgroundTransparency = 1
info_page.ScrollBarThickness = 2
info_page.CanvasSize = UDim2.fromOffset(0, 246)
info_page.Visible = false
info_page.Parent = main

local profile_card = Instance.new("Frame")
profile_card.Size = UDim2.new(1, 0, 0, 50)
profile_card.Position = UDim2.fromOffset(0, 0)
profile_card.BackgroundColor3 = Theme.Card
profile_card.Parent = info_page
add_corner(profile_card, 8)

local avatar_frame = Instance.new("Frame")
avatar_frame.Size = UDim2.fromOffset(38, 38)
avatar_frame.Position = UDim2.fromOffset(6, 6)
avatar_frame.BackgroundColor3 = Theme.Row
avatar_frame.Parent = profile_card
add_corner(avatar_frame, 999)
attach_moving_rainbow_outline(avatar_frame, 2)

local avatar_img = Instance.new("ImageLabel")
avatar_img.Size = UDim2.fromScale(1, 1)
avatar_img.BackgroundTransparency = 1
avatar_img.Image = USER_ICON_ASSET
avatar_img.ScaleType = Enum.ScaleType.Crop
avatar_img.Parent = avatar_frame
add_corner(avatar_img, 999)

local status_header_lbl = Instance.new("TextLabel")
status_header_lbl.Size = UDim2.new(1, -52, 0, 16)
status_header_lbl.Position = UDim2.fromOffset(50, 6)
status_header_lbl.BackgroundTransparency = 1
status_header_lbl.RichText = true
status_header_lbl.Text = 'STATUS : 🎖️<font color="#2EC470">W</font><font color="#FFFFFF">at</font><font color="#FF8C24">FREE</font>'
status_header_lbl.TextColor3 = Theme.Text
status_header_lbl.Font = Enum.Font.GothamBold
status_header_lbl.TextSize = 10
status_header_lbl.TextXAlignment = Enum.TextXAlignment.Left
status_header_lbl.Parent = profile_card

local player_sub_lbl = Instance.new("TextLabel")
player_sub_lbl.Size = UDim2.new(1, -52, 0, 16)
player_sub_lbl.Position = UDim2.fromOffset(50, 24)
player_sub_lbl.BackgroundTransparency = 1
player_sub_lbl.Text = "@" .. get_player_username()
player_sub_lbl.TextColor3 = Theme.Muted
player_sub_lbl.Font = Enum.Font.Gotham
player_sub_lbl.TextSize = 9
player_sub_lbl.TextTruncate = Enum.TextTruncate.AtEnd
player_sub_lbl.TextXAlignment = Enum.TextXAlignment.Left
player_sub_lbl.Parent = profile_card

if LocalPlayer then
    task.spawn(function()
        local ok, content = pcall(function()
            return Players:GetUserThumbnailAsync(LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
        end)
        if ok and content and avatar_img and avatar_img.Parent then
            avatar_img.Image = content
        end
    end)
end

local info_card = Instance.new("Frame")
info_card.Size = UDim2.new(1, 0, 0, 108)
info_card.Position = UDim2.fromOffset(0, 54)
info_card.BackgroundColor3 = Theme.Card
info_card.Parent = info_page
add_corner(info_card, 8)

local info_body = Instance.new("TextLabel")
info_body.Size = UDim2.new(1, -12, 1, -8)
info_body.Position = UDim2.fromOffset(6, 4)
info_body.BackgroundTransparency = 1
info_body.Text = [[
WatFREE: Automatically checks categories, 20-word limit, manual writing & sending.
Want unlimited access to WatVIP? Get a free key through the Get Key link or purchase one!
WatVIP Benefits: Automatic filling & sending with no 20-word limit, faster responses, and access to all categories.
]]
info_body.TextColor3 = Theme.Text
info_body.Font = Enum.Font.Gotham
info_body.TextSize = 8
info_body.LineHeight = 0.94
info_body.TextWrapped = true
info_body.TextXAlignment = Enum.TextXAlignment.Left
info_body.TextYAlignment = Enum.TextYAlignment.Top
info_body.Parent = info_card

local discord_card = Instance.new("Frame")
discord_card.Size = UDim2.new(1, 0, 0, 74)
discord_card.Position = UDim2.fromOffset(0, 166)
discord_card.BackgroundColor3 = Theme.Card
discord_card.Parent = info_page
add_corner(discord_card, 8)

local check_icon = Instance.new("ImageLabel")
check_icon.Size = UDim2.fromOffset(13, 13)
check_icon.Position = UDim2.fromOffset(6, 7)
check_icon.BackgroundTransparency = 1
check_icon.Image = CHECK_ICON_ASSET
check_icon.ImageColor3 = Theme.Accent
check_icon.Parent = discord_card

local dc_text = Instance.new("TextLabel")
dc_text.Size = UDim2.new(1, -28, 0, 34)
dc_text.Position = UDim2.fromOffset(22, 5)
dc_text.BackgroundTransparency = 1
dc_text.Text = "Need help, want to report a bug, or found a missing category? Join our Discord:"
dc_text.TextColor3 = Theme.Text
dc_text.Font = Enum.Font.Gotham
dc_text.TextSize = 8
dc_text.LineHeight = 0.95
dc_text.TextWrapped = true
dc_text.TextXAlignment = Enum.TextXAlignment.Left
dc_text.TextYAlignment = Enum.TextYAlignment.Top
dc_text.Parent = discord_card

local copy_dc_btn = Instance.new("TextButton")
copy_dc_btn.Size = UDim2.new(1, -12, 0, 25)
copy_dc_btn.Position = UDim2.fromOffset(6, 43)
copy_dc_btn.BackgroundColor3 = Theme.Accent
copy_dc_btn.Text = "Copy Link Discord"
copy_dc_btn.TextColor3 = Theme.Bg
copy_dc_btn.Font = Enum.Font.GothamBold
copy_dc_btn.TextSize = 9
copy_dc_btn.Parent = discord_card
add_corner(copy_dc_btn, 6)

-- ==========================================
-- TAB SWITCHER, KEY UNLOCK & BUTTON ACTIONS
-- ==========================================
local function refresh_vip_lock_state()
    vip_blur_overlay.Visible = not is_vip_unlocked
    vip_ans_btn.Active = is_vip_unlocked
    vip_cat_btn.Active = is_vip_unlocked

    if is_vip_unlocked then
        status_header_lbl.Text = 'STATUS : 👑<font color="#2EC470">W</font><font color="#FFFFFF">at</font><font color="#F5C430">VIP</font>'
        set_vip_status(vip_current_cat and ("Locked Category: " .. vip_current_cat) or "Waiting for category...", Theme.Green)
    else
        status_header_lbl.Text = 'STATUS : 🎖️<font color="#2EC470">W</font><font color="#FFFFFF">at</font><font color="#FF8C24">FREE</font>'
        set_vip_status("Locked (WatVIP Key Required)", Theme.Muted)
    end
end

local function switch_tab(tab_name)
    active_tab = tab_name
    vip_page.Visible = (tab_name == "vip")
    free_page.Visible = (tab_name == "free")
    info_page.Visible = (tab_name == "info")

    vip_tab_btn.BackgroundColor3 = (tab_name == "vip") and Theme.Row or Theme.Card
    vip_tab_label.TextColor3 = (tab_name == "vip") and Theme.Text or Theme.Muted

    free_tab_btn.BackgroundColor3 = (tab_name == "free") and Theme.Row or Theme.Card
    free_tab_label.TextColor3 = (tab_name == "free") and Theme.Text or Theme.Muted

    info_tab_btn.BackgroundColor3 = (tab_name == "info") and Theme.Row or Theme.Card
    info_tab_label.TextColor3 = (tab_name == "info") and Theme.Text or Theme.Muted

    if tab_name == "vip" then
        refresh_vip_lock_state()
    end
end

unlock_key_btn.Activated:Connect(function()
    local ok, msg = activate_vip_key_for_current_user(key_input.Text)
    if ok then
        is_vip_unlocked = true
        refresh_vip_lock_state()
        key_feedback_lbl.Text = msg
        key_feedback_lbl.TextColor3 = Theme.Green
        unlock_key_btn.Text = "WatVIP Aktif!"
        unlock_key_btn.BackgroundColor3 = Theme.Green
    else
        is_vip_unlocked = false
        refresh_vip_lock_state()
        key_feedback_lbl.Text = msg
        key_feedback_lbl.TextColor3 = Theme.Red
        unlock_key_btn.Text = "Coba Key Lain"
        unlock_key_btn.BackgroundColor3 = Theme.Red
        task.delay(1.5, function()
            if unlock_key_btn and unlock_key_btn.Parent and not is_vip_unlocked then
                unlock_key_btn.Text = "Activate WatVIP Key"
                unlock_key_btn.BackgroundColor3 = Theme.Green
            end
        end)
    end
end)

get_key_btn.Activated:Connect(function()
    local copied = copy_to_clipboard(GET_KEY_LINK)
    if copied then
        get_key_btn.Text = "Get Key Link Copied Successfully!"
        get_key_btn.BackgroundColor3 = Theme.Green
        get_key_btn.TextColor3 = Theme.Text
    else
        get_key_btn.Text = "Salin Gagal (Cek Executor)"
        get_key_btn.BackgroundColor3 = Theme.Red
        get_key_btn.TextColor3 = Theme.Text
    end
    task.delay(2.0, function()
        if get_key_btn and get_key_btn.Parent then
            get_key_btn.Text = "🔗 Copy Link Get Key"
            get_key_btn.BackgroundColor3 = Theme.Accent
            get_key_btn.TextColor3 = Theme.Bg
        end
    end)
end)

vip_tab_btn.Activated:Connect(function() switch_tab("vip") end)
free_tab_btn.Activated:Connect(function() switch_tab("free") end)
info_tab_btn.Activated:Connect(function() switch_tab("info") end)

copy_dc_btn.Activated:Connect(function()
    local copied = copy_to_clipboard(DISCORD_INVITE_LINK)
    if copied then
        copy_dc_btn.Text = "Link Discord Disalin!"
        copy_dc_btn.BackgroundColor3 = Theme.Green
        copy_dc_btn.TextColor3 = Theme.Text
    else
        copy_dc_btn.Text = "Salin Gagal (Cek Executor)"
        copy_dc_btn.BackgroundColor3 = Theme.Red
        copy_dc_btn.TextColor3 = Theme.Text
    end
    task.delay(1.5, function()
        if copy_dc_btn and copy_dc_btn.Parent then
            copy_dc_btn.Text = "Copy Link Discord"
            copy_dc_btn.BackgroundColor3 = Theme.Accent
            copy_dc_btn.TextColor3 = Theme.Bg
        end
    end)
end)

local restore_btn = Instance.new("ImageButton")
restore_btn.Size = UDim2.fromOffset(48, 48)
restore_btn.Position = UDim2.new(0, 16, 0.25, 0)
restore_btn.BackgroundColor3 = Theme.Card
restore_btn.Image = USER_ICON_ASSET
restore_btn.ScaleType = Enum.ScaleType.Crop
restore_btn.Visible = false
restore_btn.Parent = gui
add_corner(restore_btn, 999)
attach_moving_rainbow_outline(restore_btn, 2.2)

local function make_draggable(frame_to_drag, handle)
    local dragging, dragInput, dragStart, startPos
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame_to_drag.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)
    handle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            frame_to_drag.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

make_draggable(main, header)
make_draggable(restore_btn, restore_btn)

min_btn.Activated:Connect(function()
    main.Visible = false
    restore_btn.Visible = true
end)

restore_btn.Activated:Connect(function()
    main.Visible = true
    restore_btn.Visible = false
end)

close_btn.Activated:Connect(function()
    is_running = false
    gui:Destroy()
end)

-- ==========================================
-- GAME UI SCANNER & HELPER FUNCTIONS
-- ==========================================
local function clean_text(str)
    if not str then return "" end
    local s = string.gsub(str, "<[^>]+>", "")
    s = string.gsub(s, "%s+", " ")
    return string.lower(string.match(s, "^%s*(.-)%s*$") or "")
end

local function is_actually_visible(obj)
    local cur = obj
    while cur do
        if cur:IsA("ScreenGui") and not cur.Enabled then
            return false
        end
        if cur:IsA("GuiObject") and not cur.Visible then
            return false
        end
        cur = cur.Parent
    end
    return true
end

local function get_game_ui_roots()
    local roots = {}
    if LocalPlayer then
        local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if pg then table.insert(roots, pg) end
    end
    if type(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and hui then table.insert(roots, hui) end
    end
    return roots
end

local function score_roll_or_banner(obj, cat_label)
    local pos = obj.AbsolutePosition
    local size = obj.AbsoluteSize
    local cam = workspace.CurrentCamera
    local vp_x = (cam and cam.ViewportSize.X) or 800

    if size.X < 40 or size.Y < 12 then
        return -999
    end

    if obj:FindFirstAncestorWhichIsA("ScrollingFrame") or obj:FindFirstAncestorWhichIsA("BillboardGui") or obj:FindFirstAncestorWhichIsA("SurfaceGui") then
        return -999
    end

    local score = 0
    local cleaned = clean_text(obj.Text)
    local low_cat = string.lower(cat_label)

    if cleaned == low_cat then
        score += 100
    elseif string.find(cleaned, low_cat, 1, true) then
        score += 35
    else
        return -999
    end

    if pos.Y >= 0 and pos.Y <= 140 then
        score += 90
    elseif pos.Y > 140 and pos.Y <= 265 then
        score += 55
    else
        score -= 120
    end

    local center_x = pos.X + (size.X * 0.5)
    local dist_center = math.abs(center_x - (vp_x * 0.5))
    if dist_center <= (vp_x * 0.35) then
        score += 60
    elseif dist_center > (vp_x * 0.48) then
        score -= 90
    end

    if size.X >= 100 then
        score += 25
    end

    return score
end

local function scan_raw_category()
    local best_cat = nil
    local best_score = 100

    for _, root in ipairs(get_game_ui_roots()) do
        for _, v in ipairs(root:GetDescendants()) do
            if not v:IsDescendantOf(gui) and v:IsA("TextLabel") and is_actually_visible(v) then
                local path = v:GetFullName()
                if not string.find(path, "CoreGui") and not string.find(path, "Console") then
                    local txt = clean_text(v.Text)
                    if txt ~= "" and #txt <= 60 then
                        -- Resolve alias: kalau English, tukar ke Indonesia
                        local resolved = CategoryAlias[v.Text] or CategoryAliasLower[txt] or nil
                        local search_txt = txt

                        for cat, _ in pairs(WordBank) do
                            local low_cat = string.lower(cat)
                            -- Match terus (Indonesia) atau via alias (English)
                            local direct_match = search_txt == low_cat or string.find(search_txt, low_cat, 1, true)
                            local alias_match = resolved and string.lower(resolved) == low_cat
                            if direct_match or alias_match then
                                local target_cat = alias_match and resolved or cat
                                -- Kalau alias (English), score guna text asal dari screen
                                -- supaya score_roll_or_banner boleh match cleaned text dengan betul
                                local score_label = alias_match and txt or target_cat
                                local s = score_roll_or_banner(v, score_label)
                                if s > best_score then
                                    best_score = s
                                    best_cat = target_cat
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    return best_cat
end

local function score_answer_textbox(tb)
    local sz = tb.AbsoluteSize
    if sz.X < 50 or sz.Y < 12 then
        return -999
    end

    local score = 20
    local ph = clean_text(tb.PlaceholderText)
    local nm = clean_text(tb.Name)
    local tx = clean_text(tb.Text)

    if string.find(ph, "jawab", 1, true) or string.find(nm, "jawab", 1, true) or string.find(tx, "jawab", 1, true) then
        score += 90
    end
    if string.find(nm, "input", 1, true) or string.find(nm, "answer", 1, true) or string.find(nm, "box", 1, true) then
        score += 40
    end
    if tb.TextEditable then
        score += 15
    end
    if sz.X >= 120 then
        score += 20
    end

    return score
end

local function find_answer_textbox()
    local best_box = nil
    local best_score = 0

    for _, root in ipairs(get_game_ui_roots()) do
        for _, v in ipairs(root:GetDescendants()) do
            if not v:IsDescendantOf(gui) and v:IsA("TextBox") and is_actually_visible(v) then
                local path = v:GetFullName()
                if not string.find(path, "CoreGui") and not string.find(path, "Console") then
                    local s = score_answer_textbox(v) + 25
                    if s > best_score then
                        best_score = s
                        best_box = v
                    end
                end
            end
        end
    end

    return best_box
end

local function find_masukkan_target()
    local keywords = {"masukkan", "kirim", "submit", "enter", "send", "jawab"}
    local best_obj = nil
    local best_score = 0

    for _, root in ipairs(get_game_ui_roots()) do
        for _, v in ipairs(root:GetDescendants()) do
            if not v:IsDescendantOf(gui) and v:IsA("GuiObject") and is_actually_visible(v) then
                local bag = clean_text(v:IsA("TextLabel") and v.Text or (v:IsA("TextButton") and v.Text or "")) .. " " .. clean_text(v.Name)
                for _, d in ipairs(v:GetDescendants()) do
                    if d:IsA("TextLabel") or d:IsA("TextButton") then
                        bag = bag .. " " .. clean_text(d.Text)
                    end
                end

                local matched = false
                for _, kw in ipairs(keywords) do
                    if string.find(bag, kw, 1, true) then
                        matched = true
                        break
                    end
                end

                if matched and v.AbsoluteSize.X >= 24 and v.AbsoluteSize.Y >= 16 then
                    local score = 50
                    if v:IsA("TextButton") or v:IsA("ImageButton") then
                        score += 55
                    end
                    if string.find(bag, "masukkan", 1, true) then
                        score += 50
                    end
                    if score > best_score then
                        best_score = score
                        best_obj = v
                    end
                end
            end
        end
    end

    return best_obj
end

local function tap_screen_point(x, y)
    pcall(function()
        VirtualInputManager:SendTouchEvent(1, Enum.UserInputState.Begin.Value, x, y)
        task.wait(0.05)
        VirtualInputManager:SendTouchEvent(1, Enum.UserInputState.End.Value, x, y)
    end)
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 1)
        task.wait(0.05)
        VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 1)
    end)
end

local function trigger_masukkan()
    local target = find_masukkan_target()
    local fired = false

    if target and target.Parent then
        local absPos = target.AbsolutePosition
        local absSize = target.AbsoluteSize
        local inset = GuiService:GetGuiInset()
        local x = absPos.X + (absSize.X * 0.5) + inset.X
        local y = absPos.Y + (absSize.Y * 0.5) + inset.Y

        pcall(function()
            if type(firesignal) == "function" then
                if target:IsA("TextButton") or target:IsA("ImageButton") then
                    firesignal(target.Activated)
                    firesignal(target.MouseButton1Click)
                    fired = true
                end
            end
        end)

        tap_screen_point(x, y)
        return true
    end

    local cam = workspace.CurrentCamera
    if cam then
        local vp = cam.ViewportSize
        tap_screen_point(vp.X * 0.84, vp.Y * 0.915)
        return true
    end
    return fired
end

local function sync_board_used_words(cat, target_set)
    if not cat or not target_set then return end
    local cam = workspace.CurrentCamera
    local vp_x = (cam and cam.ViewportSize.X) or 800
    local vp_y = (cam and cam.ViewportSize.Y) or 600

    for _, root in ipairs(get_game_ui_roots()) do
        for _, v in ipairs(root:GetDescendants()) do
            if not v:IsDescendantOf(gui) and v:IsA("TextLabel") and is_actually_visible(v) then
                local pos = v.AbsolutePosition
                local sz = v.AbsoluteSize
                if pos.X > vp_x * 0.25 and pos.X < vp_x * 0.72 and pos.Y > vp_y * 0.16 and pos.Y < vp_y * 0.82 and sz.X >= 40 and sz.Y >= 12 then
                    local cleaned = clean_text(v.Text)
                    if cleaned ~= "" and not string.find(cleaned, "^%+%d+$") then
                        target_set[cleaned] = true
                    end
                end
            end
        end
    end
end

-- ==========================================
-- LOGIKA WatVIP
-- ==========================================
local function vip_pick_next_word(cat)
    local pool = WordBank[cat]
    if not pool or #pool == 0 then
        vip_finished_cats[cat] = true
        return nil
    end

    vip_used_words[cat] = vip_used_words[cat] or {}
    sync_board_used_words(cat, vip_used_words[cat])

    local start_idx = (vip_word_index[cat] or 0) + 1
    for offset = 0, #pool - 1 do
        local idx = ((start_idx + offset - 1) % #pool) + 1
        local candidate = pool[idx]
        local low_c = clean_text(candidate)
        if not vip_used_words[cat][low_c] then
            vip_word_index[cat] = idx
            vip_used_words[cat][low_c] = true
            return candidate
        end
    end

    vip_finished_cats[cat] = true
    return nil
end

local vip_submitting = false

local function vip_submit_answer(word)
    if not is_vip_unlocked or vip_submitting then return false end

    -- Semak fasa isi jawapan (tunggu TextBox jawapan muncul & kelihatan)
    local box = find_answer_textbox()
    if not box or not box.Parent then
        set_vip_status("Waiting for the answer-filling phase...", Theme.Muted)
        return false
    end

    vip_submitting = true

    -- FireServer (primary — works on mobile & PC, bypass UI terus ke server)
    if _submit_remote then
        pcall(function() _submit_remote:FireServer(word) end)
        set_vip_status("Send: " .. word, Theme.Green)
        task.delay(0.12, function() vip_submitting = false end)
        return true
    end

    -- Fallback: re-attempt find remote then fire
    pcall(function()
        local Remotes = RS:WaitForChild("Remotes", 5)
        local SubmitWord = Remotes:WaitForChild("SubmitWord", 5)
        _submit_remote = SubmitWord
        SubmitWord:FireServer(word)
    end)

    set_vip_status("Kirim (retry): " .. word, Theme.Green)
    task.delay(0.18, function() vip_submitting = false end)
    return true
end

local function on_vip_category_settled(cat)
    local is_new = (vip_current_cat ~= cat)
    vip_current_cat = cat
    if is_new then
        vip_used_words[vip_current_cat] = {}
        vip_word_index[vip_current_cat] = 0
        vip_finished_cats[vip_current_cat] = nil
        sync_board_used_words(vip_current_cat, vip_used_words[vip_current_cat])
    end
    vip_switch_ticks = 0
    vip_cat_value.Text = vip_current_cat
    vip_cat_value.TextColor3 = Theme.Green
    if is_vip_unlocked then
        set_vip_status("Locked Category: " .. vip_current_cat, Theme.Green)
    end
end

vip_ans_btn.Activated:Connect(function()
    if not is_vip_unlocked then return end
    vip_auto_answer = not vip_auto_answer
    if vip_auto_answer then
        vip_ans_btn.BackgroundColor3 = Theme.Green
        vip_ans_btn.Text = "Auto Answe: ON"
        if vip_current_cat and vip_finished_cats[vip_current_cat] then
            set_vip_status("Completed: All words in this category have been used", Theme.Muted)
        else
            set_vip_status("Auto Answer ON", Theme.Green)
        end
    else
        vip_ans_btn.BackgroundColor3 = Theme.Red
        vip_ans_btn.Text = "Auto Answer: OFF"
        set_vip_status("Auto Answer OFF", Theme.Muted)
    end
end)

vip_cat_btn.Activated:Connect(function()
    if not is_vip_unlocked then return end
    vip_auto_check = not vip_auto_check
    vip_stable_ticks = 0
    vip_switch_ticks = 0
    vip_candidate_cat = nil
    if vip_auto_check then
        vip_cat_btn.Text = "Auto Check Category: ON"
        vip_cat_btn.TextColor3 = Theme.Accent
    else
        vip_cat_btn.Text = "Auto Check Category: OFF"
        vip_cat_btn.TextColor3 = Theme.Muted
    end
end)

-- ==========================================
-- LOGIKA WatFREE
-- ==========================================
local function refresh_free_ui()
    if not free_current_cat then
        free_cat_value.Text = "Waiting..."
        free_cat_value.TextColor3 = Theme.Gold
        free_preview_label.Text = "Next Word: -"
        free_next_btn.Text = "Next Word (0/" .. WATFREE_MAX_WORDS .. ") • Write and Send Manually"
        return
    end

    free_cat_value.Text = free_current_cat
    free_cat_value.TextColor3 = Theme.Orange

    local count = free_copied_count[free_current_cat] or 0
    free_next_btn.Text = "Next Word (" .. count .. "/" .. WATFREE_MAX_WORDS .. ") • Write and Send Manually"

    if count >= WATFREE_MAX_WORDS then
        free_preview_label.Text = "20-Word Limit Reached"
        free_preview_label.TextColor3 = Theme.Gold
        set_free_status("WatFREE 20-Word Limit Reached", Theme.Gold)
        return
    end

    local pool = WordBank[free_current_cat]
    free_copied_words[free_current_cat] = free_copied_words[free_current_cat] or {}
    local start_idx = (free_word_index[free_current_cat] or 0) + 1
    local preview_word = nil

    if pool and #pool > 0 then
        for offset = 0, #pool - 1 do
            local idx = ((start_idx + offset - 1) % #pool) + 1
            local cand = pool[idx]
            if not free_copied_words[free_current_cat][clean_text(cand)] then
                preview_word = cand
                break
            end
        end
    end

    if preview_word then
        free_preview_label.Text = "Next Word: " .. preview_word
        free_preview_label.TextColor3 = Theme.Text
    else
        free_preview_label.Text = "Category Words Exhausted"
        free_preview_label.TextColor3 = Theme.Muted
    end
end

local function on_free_category_settled(cat)
    local is_new = (free_current_cat ~= cat)
    free_current_cat = cat
    if is_new then
        free_copied_words[free_current_cat] = {}
        free_word_index[free_current_cat] = 0
        free_copied_count[free_current_cat] = 0
    end
    free_switch_ticks = 0
    refresh_free_ui()
    set_free_status("Locked Category: " .. free_current_cat, Theme.Green)
end

free_cat_btn.Activated:Connect(function()
    free_auto_check = not free_auto_check
    free_stable_ticks = 0
    free_switch_ticks = 0
    free_candidate_cat = nil
    if free_auto_check then
        free_cat_btn.Text = "Auto Check Category: ON"
        free_cat_btn.TextColor3 = Theme.Accent
    else
        free_cat_btn.Text = "Auto Check Category: OFF"
        free_cat_btn.TextColor3 = Theme.Muted
    end
end)

free_next_btn.Activated:Connect(function()
    if not free_current_cat then
        set_free_status("Waiting for category detection...", Theme.Gold)
        return
    end

    local count = free_copied_count[free_current_cat] or 0
    if count >= WATFREE_MAX_WORDS then
        set_free_status("Maximum of 20 words per category for WatFREE", Theme.Gold)
        return
    end

    local pool = WordBank[free_current_cat]
    if not pool or #pool == 0 then
        set_free_status("Category Words Unavailable", Theme.Muted)
        return
    end

    free_copied_words[free_current_cat] = free_copied_words[free_current_cat] or {}
    local start_idx = (free_word_index[free_current_cat] or 0) + 1
    local picked_word = nil
    local picked_idx = nil

    for offset = 0, #pool - 1 do
        local idx = ((start_idx + offset - 1) % #pool) + 1
        local cand = pool[idx]
        if not free_copied_words[free_current_cat][clean_text(cand)] then
            picked_word = cand
            picked_idx = idx
            break
        end
    end

    if not picked_word then
        set_free_status("All words in this category have already been used", Theme.Muted)
        return
    end

    free_word_index[free_current_cat] = picked_idx
    free_copied_words[free_current_cat][clean_text(picked_word)] = true
    free_copied_count[free_current_cat] = count + 1
    free_preview_label.Text = "Kata Dipilih: " .. picked_word
    set_free_status("Kata: " .. picked_word .. " (Write & Send Manually)", Theme.Green)
    free_next_btn.Text = "Next Word (" .. free_copied_count[free_current_cat] .. "/" .. WATFREE_MAX_WORDS .. ") • Write and Send Manually"
end)

-- ==========================================
-- BACKGROUND LOOPS
-- ==========================================
task.spawn(function()
    while is_running do
        task.wait(0.15)
        local raw = scan_raw_category()

        if vip_auto_check then
            if raw then
                if not vip_current_cat then
                    if raw == vip_candidate_cat then
                        vip_stable_ticks += 1
                    else
                        vip_candidate_cat = raw
                        vip_stable_ticks = 1
                    end
                    if vip_stable_ticks >= SETTLE_TICKS_REQUIRED then
                        on_vip_category_settled(vip_candidate_cat)
                    elseif active_tab == "vip" and is_vip_unlocked then
                        vip_cat_value.Text = vip_candidate_cat
                        vip_cat_value.TextColor3 = Theme.Gold
                        set_vip_status("Shuffling: " .. vip_candidate_cat, Theme.Gold)
                    end
                elseif raw == vip_current_cat then
                    vip_switch_ticks = 0
                    vip_candidate_cat = raw
                    vip_cat_value.Text = vip_current_cat
                    vip_cat_value.TextColor3 = Theme.Green
                else
                    if raw == vip_candidate_cat then
                        vip_switch_ticks += 1
                    else
                        vip_candidate_cat = raw
                        vip_switch_ticks = 1
                    end
                    if vip_switch_ticks >= SWITCH_TICKS_REQUIRED then
                        on_vip_category_settled(vip_candidate_cat)
                    end
                end
            else
                if not vip_current_cat then
                    vip_stable_ticks = 0
                    vip_candidate_cat = nil
                end
                vip_switch_ticks = 0
            end
        end

        if free_auto_check then
            if raw then
                if not free_current_cat then
                    if raw == free_candidate_cat then
                        free_stable_ticks += 1
                    else
                        free_candidate_cat = raw
                        free_stable_ticks = 1
                    end
                    if free_stable_ticks >= SETTLE_TICKS_REQUIRED then
                        on_free_category_settled(free_candidate_cat)
                    elseif active_tab == "free" then
                        free_cat_value.Text = free_candidate_cat
                        free_cat_value.TextColor3 = Theme.Gold
                        set_free_status("Shuffling: " .. free_candidate_cat, Theme.Gold)
                    end
                elseif raw == free_current_cat then
                    free_switch_ticks = 0
                    free_candidate_cat = raw
                    refresh_free_ui()
                else
                    if raw == free_candidate_cat then
                        free_switch_ticks += 1
                    else
                        free_candidate_cat = raw
                        free_switch_ticks = 1
                    end
                    if free_switch_ticks >= SWITCH_TICKS_REQUIRED then
                        on_free_category_settled(free_candidate_cat)
                    end
                end
            else
                if not free_current_cat then
                    free_stable_ticks = 0
                    free_candidate_cat = nil
                end
                free_switch_ticks = 0
            end
        end
    end
end)

task.spawn(function()
    while is_running do
        task.wait(0.18)
        if is_vip_unlocked and vip_auto_answer and not vip_submitting then
            if vip_auto_check then
                local immediate_cat = scan_raw_category()
                if immediate_cat and immediate_cat ~= vip_current_cat then
                    on_vip_category_settled(immediate_cat)
                end
            end

            if vip_current_cat then
                if vip_finished_cats[vip_current_cat] then
                    set_vip_status("Completed: Category words exhausted.", Theme.Muted)
                else
                    local word = vip_pick_next_word(vip_current_cat)
                    if word then
                        vip_submit_answer(word)
                    else
                        set_vip_status("Completed: Category words exhausted.", Theme.Muted)
                    end
                end
            end
        end
    end
end)

refresh_vip_lock_state()