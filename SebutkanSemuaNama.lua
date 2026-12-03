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
    ["Makhluk Fiksi"] = {"Naga", "Phoenix", "Unicorn", "Griffin", "Pegasus", "Minotaur", "Kraken", "Leviathan", "Hydra", "Cerberus", "Basilisk", "Vampir", "Werewolf", "Medusa", "Centaur", "Banshee", "Golem", "Elf", "Kurcaci", "Putri Duyung", "Peri", "Genie", "Yeti", "Bigfoot", "Drakula", "Zombie", "Momok", "Hantu", "Siluman", "Troll", "Goblin", "Ogre", "Manticore", "Chimera", "Sphinx", "Cyclops", "Titan", "Nymph", "Satyr", "Fenrir", "Jinn", "Ifrit", "Ghoul", "Lich", "Siren", "Harpy", "Kelpie", "Wyvern", "Drake", "Lamia", "Kappa", "Tengu", "Tanuki", "Kirin", "Qilin", "Fenghuang", "Bakunawa", "Manananggal", "Aswang", "Penanggal", "Toyol", "Orang Bunian", "Jelmaan", "Polong", "Tuyul", "Wewe Gombel", "Kuntilanak", "Sundel Bolong", "Pocong", "Genderuwo", "Jin", "Setan", "Iblis", "Dajjal", "Raksasa", "Peri Hutan", "Peri Air", "Leprechaun", "Brownie", "Pixie", "Faerie", "Djinn", "Marid", "Shaitan", "Bakunawa", "Naga Bawang", "Garuda", "Simurgh", "Roc", "Mothman", "Chupacabra", "Wendigo", "Skinwalker", "Slenderman", "Mimic", "Doppelganger", "Incubus", "Succubus", "Fallen Angel", "Nephilim", "Cambion", "Dragon", "Mermaid", "Gorgon", "Behemoth", "Cockatrice", "Vampire", "Ghost", "Poltergeist", "Wraith", "Specter", "Mummy", "Skeleton", "Gargoyle", "Hobgoblin", "Orc", "UrukHai", "DarkElf", "HighElf", "Dwarf", "Gnome", "Halfling", "Hobbit", "Fairy", "Sprite", "Dryad", "Faun", "Imp", "Gremlin", "Angel", "Demon", "Devil", "Valkyrie", "Kitsune", "Oni", "Yokai", "Sasquatch", "LochNessMonster", "Jackalope", "Bunyip", "Selkie", "Boggart", "HouseElf", "Hippogriff", "Thestral", "Dementor", "Niffler", "Bowtruckle", "Ent", "Balrog", "Nazgul", "Xenomorph", "Predator", "Demogorgon", "Cthulhu", "Godzilla", "KingKong", "Slime"},
    ["Hal-hal di Laut"] = {"Terumbu Karang", "Palung Laut", "Kapal Selam", "Kapal Pesiar", "Kapal Kargo", "Kapal Nelayan", "Mercusuar", "Bintang Laut", "Kuda Laut", "Ubur-Ubur", "Gurita", "Ikan Paus", "Ikan Hiu", "Ikan Pari", "Lumba-Lumba", "Penyu", "Rumput Laut", "Kerang", "Kepiting", "Lobster", "Ombak", "Arus Laut", "Pelampung", "Jangkar", "Pasir Bawah Laut", "Karang", "Plankton", "Alga", "Batu Karang", "Perahu Layar", "Kapal Tanker", "Dermaga", "Pelabuhan", "Ikan Tuna", "Ikan Salmon", "Cumi-Cumi", "Sotong", "Udang", "Tiram", "Keong", "Anemon Laut", "Teripang", "Belut Laut", "Paus Biru", "Hiu Putih", "Ikan Badut", "Dugong", "Singa Laut", "Anjing Laut", "Lumut Laut", "Ganggang Laut", "Fitoplankton", "Zooplankton", "Karang Lunak", "Karang Keras", "Ikan Pari Manta", "Ikan Layaran", "Ikan Marlin", "Ikan Pedang", "Ikan Barakuda", "Ikan Kod", "Ikan Trout", "Ikan Makarel", "Ikan Hering", "Ikan Anchovy", "Ikan Sardin", "Ikan Duri", "Ikan Sidat", "Ikan Arapaima", "Ikan Piranha", "Ikan Arapaima", "Belut Laut Dalam", "Ikan Viper", "Ikan Anglerfish", "Ikan Oarfish", "Paus Sperma", "Paus Sirip", "Narwhal", "Lumba-Lumba Spinner", "Lumba-Lumba Hidung Botol", "Anjing Laut Berbulu", "Berang-Berang Laut", "Walrus", "Manatee", "Obor Laut", "Siput Kerucut", "Bulu Babi", "Bintang Rapuh", "Kepiting Yeti", "Udang Mantis", "Lobster Duri", "Coral", "Whale", "Shark", "Kelp", "Dolphin", "Octopus", "Jellyfish", "Anchor", "Submarine", "Starfish", "Seaweed", "Krill", "Squid", "Crab", "Shrimp", "Clam", "Oyster", "Mussel", "Scallop", "Urchin", "Anemone", "Sponge", "Seahorse", "Stingray", "MantaRay", "Eel", "Tuna", "Salmon", "Cod", "Marlin", "Swordfish", "Barracuda", "Clownfish", "Pufferfish", "Anglerfish", "Turtle", "Seal", "Beluga", "Orca", "Shipwreck", "Treasure", "Chest", "Pearl", "Shell", "Conch", "SandDollar", "Trench", "Reef", "Atoll", "Lagoon", "Wave", "Current", "Tide", "Foam", "Saltwater", "Iceberg", "Buoy", "Lighthouse", "Harpoon", "Net", "Submersible", "Sonar", "Periscope", "Torpedo", "Mine", "OilRig", "Pipeline", "Cable", "Volcano", "Vent", "Basalt", "Sand", "Silt", "Abyss", "Depths", "Horizon", "Surf", "Swell", "Whirlpool", "Tsunami", "Algae", "Diatom", "Barnacle", "Limpet", "Nudibranch", "Cuttlefish", "Nautilus", "Coelacanth", "Kraken", "Leviathan", "Mermaid", "Trident", "Diver", "Scuba"},
    ["Hal-hal di Mal"] = {"Eskalator", "Lift", "Food Court", "Bioskop", "Toko Baju", "Toko Sepatu", "Area Parkir", "ATM", "Kasir", "Lampu Gantung", "Papan Petunjuk", "Toilet Umum", "Tangga Darurat", "Promosi Diskon", "Kartu Member", "Tas Belanja", "Manekin", "Kios", "Kursi Tunggu", "Petugas Keamanan", "Toko Elektronik", "Toko Buku", "Apotek", "Minimarket", "Toko Mainan", "Playground Anak", "Mushola", "Ruang Laktasi", "Information Center", "Parkir Motor", "Toko Jam", "Toko Perhiasan", "Salon", "Barbershop", "Toko Optik", "Pet Shop", "Supermarket", "Foodcourt", "Bioskop XXI", "Toko Olahraga", "Peta Mal", "Toko Kosmetik", "Fotokopi", "Money Changer", "Ruang Bermain Anak", "Ice Skating Rink", "Cinema XXI", "CGV Cinemas", "Cinepolis", "Timezone", "Amazone", "Lido Fun Center", "Magic Kingdom", "Burger King", "J.Co Donuts", "Starbucks", "Kebab Turki", "KFC Mall", "McDonalds Mall", "Tokyo Connection", "Yoshinoya", "HokBen", "Pepper Lunch", "Yoshinoya", "Toko Jam Casio", "Erigo", "H&M", "Zara", "Uniqlo", "Cotton On", "Pull and Bear", "Stradivarius", "Massimo Dutti", "Marks and Spencer", "New Look", "Vincci", "Charles and Keith", "Nine West", "Guess", "Calvin Klein", "Levi's Store", "Adidas Store", "Nike Store", "Puma Store", "Reebok Store", "New Balance Store", "Foot Locker", "Sport Station", "Planet Sports", "Escalator", "Boutique", "Cinema", "Kiosk", "Fountain", "Bench", "Storefront", "Elevator", "Map", "Directory", "Mannequin", "DisplayWindow", "CashRegister", "PriceTag", "Barcode", "Scanner", "ShoppingBag", "ShoppingCart", "Basket", "FittingRoom", "DressingRoom", "Mirror", "Hanger", "Rack", "Shelf", "Aisle", "Counter", "Receipt", "CreditCard", "Wallet", "SecurityGuard", "SecurityCamera", "Entrance", "Exit", "ParkingLot", "ParkingGarage", "Valet", "Restroom", "BabyChangingStation", "Stroller", "Wheelchair", "Arcade", "PlayArea", "Carousel", "PhotoBooth", "VendingMachine", "TrashCan", "RecyclingBin", "Planter", "IndoorTree", "Skylight", "Atrium", "Balcony", "Railing", "TileFloor", "Music", "Announcements", "SaleSign", "ClearanceRack", "Coupon", "GiftCard", "LoyaltyCard", "CustomerService", "InformationDesk", "LostAndFound", "FirstAid", "ClawMachine", "MassageChair", "ShoeStore", "ClothingStore", "JewelryStore", "ElectronicsStore", "Bookstore", "ToyStore", "DepartmentStore", "Pharmacy", "Optician", "Spa", "Cafe", "Bakery", "IceCreamShop", "SmoothieBar", "PizzaPlace", "BurgerJoint", "PretzelStand", "CandyStore", "PhoneRepair", "WatchRepair", "Tailor", "KeyMaker", "Florist", "CardShop", "SportsStore", "HomeGoodsStore", "PerfumeShop", "CosmeticsStore"},
    ["Hal-hal di Peternakan"] = {"Kandang Sapi", "Kandang Ayam", "Padang Rumput", "Jerami", "Traktor", "Ember Susu", "Pagar Kayu", "Lumbung", "Sapi Perah", "Kuda", "Kambing", "Domba", "Ayam", "Bebek", "Babi", "Petani", "Sekop", "Gerobak", "Palung Air", "Pakan Ternak", "Ladang", "Kolam Ikan", "Kandang Babi", "Kandang Kuda", "Pagar Kawat", "Mesin Pemerah Susu", "Telur Ayam", "Pupuk Kandang", "Sumur", "Pompa Air", "Anjing Penjaga", "Kucing Liar", "Sapi Jantan", "Kambing Jantan", "Ayam Jago", "Itik", "Angsa", "Kalkun", "Kelinci", "Merpati", "Ladang Tebu", "Ladang Padi", "Ladang Jagung", "Ladang Gandum", "Ladang Kedelai", "Ladang Wortel", "Ladang Kentang", "Kolam Lele", "Kolam Nila", "Kolam Mas", "Kandang Kelinci", "Kandang Itik", "Kandang Angsa", "Kandang Merpati", "Mesin Pemberi Pakan", "Alat Pemerah", "Tangki Susu", "Mesin Telur", "Alat Vaksin Ternak", "Obat Hewan", "Pakan Ayam", "Konsentrat Sapi", "Mineral Blok", "Rumput Gajah", "Rumput Raja", "Silase", "Hay", "Jerami Padi", "Ampas Tahu", "Dedak", "Tractor", "Barn", "Cow", "Pig", "Chicken", "Fence", "Plow", "Silo", "Sheep", "Horse", "Goat", "Duck", "Goose", "Turkey", "Rooster", "Hen", "Chick", "Calf", "Piglet", "Lamb", "Foal", "Farmer", "Scarecrow", "Windmill", "Well", "Trough", "Bucket", "Shovel", "Pitchfork", "Rake", "Hoe", "Wheelbarrow", "Harvester", "Combine", "Baler", "Trailer", "Wagon", "Cart", "Shed", "Coop", "Stable", "Pen", "Pasture", "Field", "Crop", "Corn", "Wheat", "Barley", "Oats", "Soybean", "Haystack", "Straw", "Seed", "Fertilizer", "Soil", "Mud", "Manure", "Compost", "Orchard", "AppleTree", "BarnDoor", "Gate", "Latch", "Wire", "Post", "Hose", "Sprinkler", "Irrigation", "Greenhouse", "MilkingMachine", "MilkCan", "EggBasket", "Wool", "Shears", "Saddle", "Bridle", "Horseshoe", "Halter", "FeedBag", "Grain", "Silage", "Weathervane", "Dog", "Sheepdog", "Cat", "BarnOwl", "Mouse", "Crow", "Beehive", "Honey", "Pickaxe", "Axe", "Chainsaw", "Toolbox", "OilCan", "FuelTank", "Boots", "Overalls", "StrawHat"},
    ["Hal-hal di Rumah"] = {"Ruang Tamu", "Kamar Tidur", "Dapur", "Kamar Mandi", "Sofa", "Kasur", "Lemari", "Meja Makan", "Kursi", "Televisi", "Kulkas", "Lampu", "Jendela", "Pintu", "Atap", "Halaman Rumah", "Garasi", "Keset", "Gorden", "Jam Dinding", "Sapu", "Pel Lantai", "Taman", "Pagar Rumah", "Tangga", "Ruang Keluarga", "Ruang Makan", "Gudang", "Teras", "Balkon", "Sumur", "Bak Mandi", "Wastafel", "Kompor", "Meja Belajar", "Rak Buku", "Cermin", "Karpet", "Lukisan Dinding", "Bantal", "Selimut", "Kipas Angin", "AC", "Mesin Cuci", "Setrika", "Vacuum Cleaner", "Dispenser", "Kulkas", "Microwave", "Oven", "Bak Cuci", "Meja Dapur", "Kabinet Dapur", "Island Dapur", "Ruang Penyimpanan", "Gudang Belakang", "Ruang Cuci", "Area Jemur", "Pompa Air", "Tandon Air", "Panel Listrik", "Bel Pintu", "Interkom", "CCTV Rumah", "Pagar Besi", "Pintu Pagar", "Carport", "Kolam Hias", "Lampu Taman", "Kursi Taman", "Meja Teras", "Hammock", "Ayunan Anak", "Perosotan", "Sandpit", "Kandang Hewan Peliharaan", "Akuarium", "Terrarium", "Lemari Sepatu", "Rak Sepatu", "Laci Pakaian", "Lemari Obat", "Kotak P3K", "Table", "Lamp", "Bed", "Chair", "Curtain", "Carpet", "Wardrobe", "Clock", "Couch", "Armchair", "Recliner", "Ottoman", "CoffeeTable", "DiningTable", "Desk", "Bookshelf", "Nightstand", "Dresser", "ChestOfDrawers", "Closet", "Cabinet", "Cupboard", "Pantry", "Mirror", "Painting", "Poster", "PhotoFrame", "Vase", "Rug", "Doormat", "Blinds", "Drapes", "Window", "Door", "Doorknob", "Lock", "Key", "Stairs", "Banister", "Railing", "Hallway", "Attic", "Basement", "Garage", "Porch", "Balcony", "Patio", "Roof", "Chimney", "Fireplace", "Mantel", "CeilingFan", "AirConditioner", "Heater", "Radiator", "Thermostat", "LightSwitch", "Outlet", "ExtensionCord", "Chandelier", "CeilingLight", "FloorLamp", "TableLamp", "Television", "Remote", "Speaker", "Router", "Modem", "Phone", "Computer", "Refrigerator", "Stove", "Sink", "Faucet", "Bathtub", "Shower", "Toilet", "WashingMachine", "Dryer", "Iron", "IroningBoard", "VacuumCleaner", "Broom", "Mop", "Bucket", "TrashCan", "Pillow", "Blanket", "Duvet", "Sheets", "Mattress", "Hanger", "LaundryBasket", "Plant", "Calendar", "Candle"},
    ["Hal-hal di Rumah Sakit"] = {"Ambulans", "Ruang IGD", "Ruang Rawat Inap", "Ruang Operasi", "Apotek", "Stetoskop", "Jarum Suntik", "Infus", "Kursi Roda", "Brankar", "Masker Medis", "Sarung Tangan Medis", "Termometer", "Dokter", "Perawat", "Pasien", "Resep Obat", "Meja Periksa", "Lampu Operasi", "Papan Antrean", "Tensimeter", "Timbangan", "Rontgen", "Laboratorium", "USG", "MRI", "CT Scan", "Defibrillator", "Tabung Oksigen", "Masker Oksigen", "Plester", "Perban", "Obat", "Vitamin", "Kapsul", "Tablet", "Sirup Obat", "Salep", "Tetes Mata", "Ruang Tunggu", "Resepsionis", "Kartu Pasien", "Rekam Medis", "Ruang Radiologi", "ICU", "NICU", "Ruang Bersalin", "Inkubator Bayi", "Tandu", "Koridor Rumah Sakit", "Ruang Triase", "Ruang Isolasi", "Ruang Pemulihan", "Dapur Rumah Sakit", "Ruang Farmasi", "Gudang Obat", "Ruang Sterilisasi", "Ruang Rekam Medis", "Ruang Administrasi", "Ruang Ganti Petugas", "Ruang Ibadah", "Parkir Ambulans", "Helipad", "Alat USG", "Alat EKG", "Tensimeter Digital", "Pulse Oximeter", "Glucometer", "Nebulizer", "Suction Pump", "Infusion Pump", "Syringe Pump", "Ventilator", "CPAP", "Inkubator", "Lampu Fototerapi", "Alat Hemodialisis", "Mesin Anestesi", "Meja Operasi", "Lampu Operasi Khusus", "C-Arm", "Fluoroskopi", "Mammografi", "Densitometri", "Stethoscope", "Ambulance", "Syringe", "Bandage", "Stretcher", "Thermometer", "Xray", "Scalpel", "Wheelchair", "IV", "Bed", "Monitor", "Mask", "Gloves", "Gown", "Scrubs", "Chart", "Clipboard", "Prescription", "Medicine", "Pill", "Capsule", "Ointment", "Antiseptic", "Alcohol", "Gauze", "Cotton", "Splint", "Cast", "Crutches", "Walker", "Brace", "Tourniquet", "Forceps", "Tweezers", "Scissors", "Needle", "Suture", "Catheter", "Cannula", "Drip", "Saline", "BloodBag", "Plasma", "OxygenTank", "Inhaler", "Otoscope", "Ophthalmoscope", "ReflexHammer", "BloodPressureCuff", "PulseOximeter", "EKG", "CTScanner", "Ultrasound", "Incubator", "Bassinet", "Pharmacy", "Reception", "WaitingRoom", "EmergencyRoom", "OperatingRoom", "Ward", "Nurse", "Doctor", "Surgeon", "Patient", "Orderly", "Paramedic", "Lab", "Microscope", "TestTube", "PetriDish", "Specimen", "BiohazardBin", "SharpsContainer", "HandSanitizer", "Soap", "Sink", "Curtain", "CallButton", "IDBracelet", "File", "InsuranceForm", "Badge", "Pager", "Siren", "Gurney", "Blanket", "Pillow", "Tray", "Bedpan", "Urinal", "Scale"},
    ["Makanan"] = {"Nasi Goreng", "Mie Goreng", "Sate Ayam", "Bakso", "Soto Ayam", "Rendang", "Gado-Gado", "Nasi Padang", "Ayam Goreng", "Ayam Bakar", "Pecel Lele", "Capcay", "Nasi Uduk", "Bubur Ayam", "Lontong Sayur", "Tahu Tempe", "Rawon", "Gudeg", "Pempek", "Martabak", "Nasi Kuning", "Ikan Bakar", "Sup Ayam", "Semur", "Opor Ayam", "Sop Buntut", "Mie Ayam", "Ketoprak", "Lotek", "Pecel", "Nasi Lemak", "Mie Rebus", "Nasi Tim", "Bubur Kacang Hijau", "Batagor", "Siomay", "Cilok", "Cireng", "Fried Chicken", "Pizza", "Burger", "Sandwich", "Pasta", "Lasagna", "Steak", "Sushi", "Ramen", "Dim Sum", "Tom Yam", "Nasi Bakar", "Nasi Liwet", "Ketupat", "Lontong", "Mie Kuah", "Soto Betawi", "Sop Iga", "Nasi Goreng Seafood", "Nasi Goreng Kambing", "Mie Goreng Seafood", "Ayam Geprek", "Ayam Penyet", "Ayam Rica-Rica", "Bebek Goreng", "Bebek Bakar", "Ikan Gurame Goreng", "Ikan Gurame Bakar", "Ikan Bawal Goreng", "Sup Konro", "Pindang Ikan", "Arsik Ikan", "Tangkap Ikan Bakar", "Nasi Kapau", "Nasi Ampera", "Soto Madura", "Soto Kudus", "Soto Lamongan", "Soto Makassar", "Coto Makassar", "Konro Bakar", "Pallu Basa", "Kapurung", "Papeda", "Ikan Kuah Kuning", "Ayam Woku", "Tinutuan", "Ayam Taliwang", "Plecing Kangkung", "Sate Lilit", "Nasi Jinggo", "Babi Guling", "Be Tutu", "Ayam Betutu", "Nasi Tepeng", "Rujak Kuah Pindang", "Lawar", "Jukut Ares", "Urutan Babi", "Nasi Campur Bali", "Rice", "Soup", "Noodles", "Salad", "Tacos", "Chicken", "Fish", "Bread", "Cheese", "Eggs", "Bacon", "Sausage", "Ham", "Turkey", "Beef", "Pork", "Lamb", "Curry", "Biryani", "Dosa", "Idli", "Samosa", "Naan", "Roti", "Dal", "Paneer", "Tandoori", "Kebab", "Falafel", "Hummus", "Pita", "Shawarma", "Burrito", "Quesadilla", "Nachos", "Enchilada", "Fajita", "Paella", "Risotto", "Spaghetti", "Macaroni", "Ravioli", "Gnocchi", "Carbonara", "Alfredo", "Pesto", "Meatballs", "FriedChicken", "ChickenWings", "Nuggets", "HotDog", "Corndog", "Fries", "OnionRings", "MashedPotatoes", "BakedPotato", "HashBrowns", "Pancakes", "Waffles", "Omelette", "ScrambledEggs", "Toast", "Bagel", "Croissant", "Muffin", "Cereal", "Oatmeal", "Yogurt", "Granola", "Porridge", "Stew", "Chili", "Gumbo", "Chowder", "Broth", "Dumplings", "DimSum", "SpringRolls", "FriedRice", "ChowMein", "PadThai", "Pho", "Kimchi", "Bibimbap", "Bulgogi", "Tempura", "Teriyaki", "Udon", "Soba", "Ceviche", "Empanada", "Tamale", "Croquette"},
    ["Makanan asin"] = {
        -- Camilan asin
        "Keripik Kentang", "Keripik Singkong", "Keripik Tempe", "Keripik Pisang Asin", "Kerupuk", "Kerupuk Udang", "Kerupuk Ikan", "Kerupuk Kulit", "Kerupuk Bawang", "Kerupuk Melarat", "Emping", "Emping Melinjo", "Kacang Asin", "Kacang Kulit Asin", "Kacang Kapri Asin", "Kacang Atom", "Kuaci Asin", "Popcorn Asin", "Pretzel", "Crackers", "Biskuit Asin", "Roti Asin", "Roti Bakar Asin", "Usus Goreng Asin", "Kulit Ayam Goreng Asin", "Sukro",
        -- Lauk asin khas Indonesia
        "Ikan Asin", "Ikan Asin Teri", "Ikan Asin Peda", "Ikan Asin Gabus", "Ikan Asin Jambal Roti", "Ikan Asin Belah", "Ikan Asin Sepat", "Ikan Asin Kembung", "Ikan Asin Tongkol", "Ikan Asin Cucut", "Ikan Asin Kakap", "Ikan Asin Bawal", "Teri Nasi", "Teri Medan", "Teri Goreng", "Teri Balado", "Telur Asin", "Telur Asin Bakar", "Telur Pindang", "Cumi Asin", "Udang Asin", "Ebi Asin", "Trasi", "Terasi", "Petis Udang", "Petis Ikan",
        -- Acar & Fermentasi asin
        "Acar Timun", "Acar Bawang", "Acar Kuning", "Acar Kubis", "Kimchi", "Sauerkraut", "Pickle", "Olives", "Acar Wortel", "Asinan Betawi", "Asinan Bogor", "Asinan Sayur", "Tape Asin", "Fermentasi Asin",
        -- Produk olahan asin
        "Kornet", "Sosis Asin", "Ham", "Bacon", "Dendeng Sapi", "Dendeng Ragi", "Abon Asin", "Daging Asap", "Smoked Beef", "Smoked Salmon", "Ikan Asap", "Ikan Bandeng Presto", "Ikan Makarel Kaleng", "Ikan Sarden Kaleng", "Ikan Tuna Kaleng", "Anchovy",
        -- Makanan asin dunia
        "Keju Asin", "Feta Cheese", "Blue Cheese", "Parmesan", "Miso", "Kecap Asin", "Soy Sauce", "Fish Sauce", "Oyster Sauce", "Marmite", "Vegemite", "Salted Butter", "Salted Caramel Asin", "Pretzel Asin", "Ritz Cracker", "Chips", "Pringles", "Doritos", "Cheetos",
        -- Jajanan pasar asin
        "Tahu Asin", "Tahu Goreng Asin", "Tempe Goreng Asin", "Mendoan", "Bakwan Asin", "Comro", "Misro", "Cireng Asin", "Pastel Asin", "Risoles Asin", "Lumpia Asin", "Martabak Telur", "Pempek Kapal Selam", "Mie Goreng Asin", "Nasi Goreng Asin",
    },
    ["Hal-hal di Luar Angkasa"] = {"Lubang Hitam", "Stasiun Luar Angkasa", "Pesawat Ulang-Alik", "Sabuk Asteroid", "Teleskop", "Wahana Antariksa", "Cincin Saturnus", "Bima Sakti", "Supernova", "Nebula", "Asteroid", "Komet", "Meteor", "Meteoroid", "Astronot", "Satelit", "Tata Surya", "Planet", "Galaksi", "Bintang", "Bulan", "Matahari", "Roket", "Mars", "Jupiter", "Saturnus", "Venus", "Merkurius", "Uranus", "Neptunus", "Gerhana", "Aurora", "Kawah Bulan", "Debu Kosmik", "Gravitasi", "Orbit", "Atmosfer", "Magnetosfer", "Bintang Neutron", "Pulsar", "Quasar", "Materi Gelap", "Energi Gelap", "Big Bang", "ISS", "NASA", "SpaceX", "Roket Falcon", "Bulan Saturnus", "Europa", "Titan", "Teleskop Hubble", "Teleskop James Webb", "Teleskop Keppler", "Cassini", "Voyager 1", "Voyager 2", "New Horizons", "Mars Rover", "Curiosity", "Perseverance", "Ingenuity", "Tianwen", "Luna", "Apollo", "Sputnik", "Vostok", "Mir", "Tiangong", "Gateway", "Artemis", "Exoplanet", "Zona Layak Huni", "Planet Katai", "Pluto", "Eris", "Ceres", "Makemake", "Haumea", "Sabuk Kuiper", "Awan Oort", "Matahari Terbit di Mars", "Phobos", "Deimos", "Io", "Ganymede", "Callisto", "Enceladus", "Miranda", "Triton", "Charon", "Ruang Hampa", "Sinar Kosmik", "Gelombang Gravitasi", "Radiasi Latar Kosmik", "Comet", "Galaxy", "Moon", "Sun", "Satellite", "Star", "Constellation", "BlackHole", "WhiteDwarf", "RedGiant", "NeutronStar", "SolarSystem", "MilkyWay", "Andromeda", "Universe", "Cosmos", "Vacuum", "Gravity", "ZeroGravity", "DarkMatter", "DarkEnergy", "LightYear", "Parsec", "Eclipse", "SolarEclipse", "LunarEclipse", "Equinox", "Solstice", "SolarFlare", "Sunspot", "Corona", "AsteroidBelt", "KuiperBelt", "OortCloud", "Meteorite", "ShootingStar", "SpaceStation", "Rocket", "Spacecraft", "SpaceShuttle", "Probe", "Rover", "Lander", "Telescope", "Hubble", "JamesWebb", "Astronaut", "Cosmonaut", "Spacesuit", "Helmet", "Airlock", "Thruster", "Booster", "Capsule", "Module", "DockingPort", "SolarPanel", "Antenna", "Radar", "Telemetry", "Launchpad", "MissionControl", "Mercury", "Earth", "Saturn", "Neptune", "AlphaCentauri", "Sirius", "Betelgeuse", "Polaris", "Vega", "Orion", "BigDipper"},
    ["Kekuatan Super"] = {"Telekinesis", "Telepati", "Terbang", "Invisibilitas", "Regenerasi", "Kecepatan Super", "Kekuatan Super", "Perjalanan Waktu", "Penglihatan Laser", "Penglihatan X-Ray", "Pendengaran Super", "Portal Dimensi", "Mengendalikan Api", "Mengendalikan Air", "Mengendalikan Tanah", "Mengendalikan Angin", "Mengendalikan Petir", "Mengendalikan Es", "Mengendalikan Gravitasi", "Berubah Wujud", "Kloning Diri", "Kekebalan Tubuh", "Membaca Pikiran", "Memanipulasi Waktu", "Memanipulasi Realita", "Lompatan Super", "Ilusi", "Menyerap Kekuatan", "Manipulasi Cahaya", "Manipulasi Bayangan", "Penyembuhan Super", "Precognition", "Teleportasi", "Mengecilkan Tubuh", "Memperbesar Tubuh", "Menghidupkan Benda", "Berbicara dengan Hewan", "Napas Api", "Kulit Baja", "Abadi", "Magnetisme", "Psikokinesis", "Pyrokinesis", "Hidrokinesis", "Aerokinesis", "Geokinesis", "Elektrokinesis", "Kriogenesis", "Fotokinesis", "Umbrakinesis", "Precognisi", "Retrocognisi", "Mediumship", "Clairvoyance", "Clairaudience", "Levitasi", "Astral Projection", "Menyembuhkan Diri", "Menyembuhkan Orang Lain", "Keabadian", "Regenerasi Organ", "Mimikri", "Adaptasi", "Penyerapan Energi", "Penyerapan Memori", "Duplikasi", "Pembuatan Klon", "Pengendalian Waktu", "Penghentian Waktu", "Pembalikan Waktu", "Perjalanan Dimensi", "Pembukaan Portal", "Dinding Energi", "Perisai Protektif", "Kekuatan Fisik Tanpa Batas", "Kecepatan Cahaya", "Melihat Masa Depan", "Melihat Masa Lalu", "Berbicara dengan Orang Mati", "Menghidupkan Benda Mati", "Flight", "Invisibility", "SuperSpeed", "Teleportation", "XRayVision", "Healing", "TimeTravel", "ForceField", "SuperStrength", "Invulnerability", "Immortality", "Regeneration", "Shapeshifting", "Elasticity", "SizeManipulation", "Intangibility", "WallCrawling", "WebSlinging", "LaserVision", "HeatVision", "FreezeBreath", "SuperBreath", "SuperHearing", "NightVision", "TelescopicVision", "MicroscopicVision", "MindReading", "Telepathy", "MindControl", "Hypnosis", "IllusionCasting", "MemoryManipulation", "Empathy", "AstralProjection", "Possession", "Necromancy", "Summoning", "PortalCreation", "DimensionHopping", "GravityManipulation", "Magnetism", "Electrokinesis", "Hydrokinesis", "Cryokinesis", "Chlorokinesis", "Photokinesis", "SoundManipulation", "SonicScream", "WeatherControl", "TimeStop", "TimeLoop", "AgeManipulation", "Duplication", "Cloning", "Absorption", "PowerMimicry", "PowerNullification", "EnergyProjection", "EnergyAbsorption", "ForceBlast", "Technopathy", "Cyberpathy", "AnimalControl", "AnimalMorphing", "UnderwaterBreathing", "AcidSpit", "PoisonTouch", "PheromoneControl", "LuckManipulation", "ProbabilityControl", "RealityWarping", "MatterTransmutation", "MolecularControl", "DensityControl", "PhaseShifting", "InvisibilityField", "ShadowBlend", "Camouflage", "SuperAgility", "SuperReflexes", "SuperBalance", "SuperIntelligence", "Omniscience"},
    ["Reptil"] = {"Komodo", "Buaya", "Aligator", "Iguana", "Biawak", "Tokek", "Cicak", "Bunglon", "Chameleon", "Kura-kura", "Penyu", "Ular Kobra", "Ular Piton", "Ular Sanca", "Ular Welang", "Anakonda", "Ular Laut", "Ular Pohon", "Kadal", "Kadal Gurun", "Kadal Pohon", "Gecko", "Skink", "Tuatara", "Gharial", "Buaya Muara", "Buaya Nil", "Kura-kura Darat", "Kura-kura Air", "Penyu Hijau", "Penyu Lekang", "Ular Hijau", "Ular Merah", "Ular Hitam", "Boa Constrictor", "King Cobra", "Mamba Hitam", "Rattlesnake", "Viper", "Gecko Leopard", "Bearded Dragon", "Blue-tongued Skink", "Agama Darah", "Agama Jawa", "Siamang", "Kadal Air", "Kadal Rusa", "Tupai Tanah", "Bunglon Daun", "Bunglon Jackson", "Bunglon Veiled", "Bunglon Panther", "Gecko Tokek", "Gecko Crested", "Gecko Mourning", "Skink Berekor Biru", "Skink Mabouya", "Ular Susu", "Ular Raja", "Ular Jagung", "Ular Pelangi", "Ular Terbang", "Ular Laut Banded", "Ular Laut Olive", "Ular Mamba Hijau", "Ular Mamba Hitam", "Ular Black Mamba", "Ular Boomslang", "Ular Taipan", "Ular Inland Taipan", "Viper Gaboon", "Viper Saw-scaled", "Rattlesnake Derik", "Viper Eyelash", "Buaya Siam", "Buaya Kuba", "Buaya Filipina", "Buaya Orinoco", "Gharial Palsu", "Kaiman Hitam", "Kaiman Kacamata", "Penyu Belimbing", "Penyu Sisik", "Penyu Ridley", "Snake", "Lizard", "Crocodile", "Turtle", "KomodoDragon", "Tortoise", "Alligator", "Python", "Boa", "Cobra", "Anaconda", "Mamba", "BlackMamba", "KingCobra", "Copperhead", "Cottonmouth", "WaterMoccasin", "GarterSnake", "CornSnake", "MilkSnake", "BallPython", "ReticulatedPython", "BurmesePython", "GreenAnaconda", "BoaConstrictor", "SeaSnake", "CoralSnake", "Taipan", "InlandTaipan", "Adder", "PuffAdder", "GaboonViper", "Bushmaster", "FerDeLance", "Sidewinder", "HognoseSnake", "RatSnake", "KingSnake", "Bullsnake", "GopherSnake", "IndigoSnake", "TreeBoa", "EmeraldTreeBoa", "MonitorLizard", "NileMonitor", "WaterMonitor", "SavannahMonitor", "GilaMonster", "BeadedLizard", "BeardedDragon", "BlueTonguedSkink", "Anole", "GreenAnole", "BrownAnole", "LeopardGecko", "CrestedGecko", "TokayGecko", "DayGecko", "HouseGecko", "VeiledChameleon", "PantherChameleon", "JacksonsChameleon", "PygmyChameleon", "GreenIguana", "MarineIguana", "DesertIguana", "Chuckwalla", "HornedLizard", "ThornyDevil", "FrilledLizard", "BasiliskLizard", "JesusLizard", "GlassLizard", "LeglessLizard", "SlowWorm", "Caiman", "SpectacledCaiman", "BlackCaiman", "FalseGharial", "SaltwaterCrocodile", "NileCrocodile", "AmericanAlligator", "ChineseAlligator", "SnappingTurtle", "AlligatorSnappingTurtle", "BoxTurtle", "PaintedTurtle", "RedEaredSlider", "SeaTurtle", "LeatherbackTurtle", "GalapagosTortoise", "SulcataTortoise"},
    ["Hal-hal di Pesta"] = {"Balon", "Kue Ulang Tahun", "Lilin", "Konfeti", "Topi Pesta", "Terompet Pesta", "Kembang Api", "Dekorasi", "Foto Booth", "Lampu Kelap-Kelip", "Musik", "DJ", "Undangan", "Hadiah", "Kado", "Pita", "Banner", "Panggung", "MC", "Makanan", "Minuman", "Soda", "Kue Tart", "Pinata", "Piring Kertas", "Gelas Plastik", "Sedotan", "Balon Foil", "Balon Helium", "Tiup Lilin", "Lagu Ulang Tahun", "Kipas Kertas", "Kartu Ucapan", "Bingkisan", "Angpao", "Dekorasi Meja", "Taplak Meja Pesta", "Balon Angka", "Streamer", "Lampu Disko", "Photo Props", "Backdrop Foto", "Es Krim", "Popcorn", "Permen", "Cokelat", "Photo Booth Interaktif", "Layar LED", "Lighting Setup", "Sound System", "Live Music", "Band Live", "Stand Up Comedy", "Magic Show", "Clown Show", "Bubble Show", "Sulap Panggung", "Pesta Api", "Fire Dance", "Belly Dance", "Angklung", "Gamelan", "Wayang", "Dekorasi Balon Besar", "Balon Karakter", "Balon Hati", "Bunga Tangan", "Bunga Meja", "Ice Carving", "Cokelat Fountain", "Candy Bar", "Dessert Table", "Birthday Banner", "Neon Sign", "LED Sign", "Photo Wall", "Instax Corner", "Selfie Station", "Kissing Booth", "Candy Floss", "Cotton Candy Machine", "Popcorn Machine", "Snow Machine", "Foam Party", "Disco Ball", "Balloon", "Confetti", "Cake", "Candle", "Streamers", "Gift", "Music", "Cupcake", "DanceFloor", "DiscoBall", "Speakers", "Microphone", "Lights", "StrobeLight", "Glowsticks", "PartyHat", "Mask", "Costume", "PhotoBooth", "Props", "Camera", "PunchBowl", "Drinks", "Juice", "Ice", "Cups", "Plates", "Napkins", "Forks", "Spoons", "Tablecloth", "Centerpiece", "Flowers", "Snacks", "Chips", "Dip", "Pizza", "Wings", "Nachos", "Candy", "Cookies", "Brownies", "IceCream", "Punch", "Invitations", "GuestList", "RSVP", "Host", "Guests", "Games", "Charades", "Karaoke", "BoardGames", "CardGames", "MusicPlaylist", "Bass", "Table", "Chairs", "Sofa", "Patio", "Backyard", "Pool", "Barbecue", "Grill", "Cooler", "TrashBag", "Broom", "Favors", "GoodieBag", "Ribbons", "WrappingPaper", "Card", "Envelope", "Sparklers", "Fireworks", "FogMachine", "BubbleMachine", "Trampoline", "BouncyCastle", "Clown", "Magician", "FacePaint", "Stickers", "TemporaryTattoo", "NoiseMaker", "Whistle", "Horn", "Kazoo", "Crown", "Sash", "Trophy", "Medal", "Sign", "Menu"},
    ["Alat Musik"] = {"Gitar", "Piano", "Biola", "Drum", "Suling", "Terompet", "Harmonika", "Saksofon", "Kolintang", "Sasando", "Akordeon", "Kontrabas", "Mandolin", "Xylophone", "Klarinet", "Ukulele", "Rebana", "Kecapi", "Gendang", "Harpa", "Keyboard", "Bass Gitar", "Cello", "Flute", "Gong", "Tifa", "Marakas", "Tamborin", "Banjo", "Sitar", "Gambus", "Angklung", "Gamelan", "Kendang", "Serunai", "Trombon", "Obo", "Bassoon", "Piccolo", "Timpani", "Simbal", "Triangle", "Kastanyet", "Kalimba", "Didgeridoo", "Bagpipe", "Sitar", "Tabla", "Erhu", "Koto", "Rebab", "Saluang", "Talempong", "Kulintang", "Garantung", "Hasapi", "Gondang", "Ketipung", "Bonang", "Saron", "Demung", "Slenthem", "Gender", "Gambang", "Suling Bambu", "Tarompet", "Suling Sunda", "Kecapi Sunda", "Rinding", "Karinding", "Celempung", "Siter", "Bende", "Canang", "Kendang Sunda", "Terbang", "Tifa Maluku", "Tifa Papua", "Atowo", "Fuu", "Idiokordo", "Sasando Rote", "Rebana Ubi", "Kompang", "Hadrah", "Gendang Melayu", "Marwas", "Tar", "Mridangam", "Djembe", "Conga", "Bongo", "Cajon", "Handpan", "Tongue Drum", "Crystal Singing Bowl", "Theremin", "Mellotron", "Synthesizer", "Theremin", "Guitar", "Drums", "Violin", "Saxophone", "Trumpet", "Harp", "ElectricGuitar", "BassGuitar", "AcousticGuitar", "Organ", "Harpsichord", "Accordion", "Harmonica", "Dholak", "Veena", "Sarangi", "Santoor", "Bansuri", "Shehnai", "Ghatam", "Harmonium", "Viola", "DoubleBass", "Clarinet", "Oboe", "Recorder", "PanFlute", "Bagpipes", "FrenchHorn", "Trombone", "Tuba", "Cornet", "Bugle", "Euphonium", "SnareDrum", "BassDrum", "Bongos", "Congas", "Cymbals", "Tambourine", "Maracas", "Castanets", "Cowbell", "Bell", "Chimes", "Marimba", "Vibraphone", "Glockenspiel", "SteelDrum", "Ocarina", "Kazoo", "Lute", "Lyre", "Zither", "Dulcimer", "Shamisen", "Pipa", "Guzheng", "Balalaika", "Bouzouki", "Charango", "Cuatro", "Tres", "Vihuela", "HurdyGurdy", "Melodica", "Concertina", "Sousaphone", "Flugelhorn", "Alphorn", "Vuvuzela", "Woodblock", "Clave", "Guiro", "Cabasa", "Agogo"},
    ["Aplikasi"] = {"WhatsApp", "Instagram", "TikTok", "Facebook", "YouTube", "Shopee", "Tokopedia", "Gojek", "Grab", "Google", "Chrome", "Gmail", "Maps", "Spotify", "Netflix", "Discord", "Telegram", "Zoom", "Pinterest", "LinkedIn", "Snapchat", "Duolingo", "Messenger", "CapCut", "Canva", "Roblox", "Twitch", "Reddit", "Twitter", "X", "Waze", "Lazada", "Traveloka", "Tiket", "OVO", "GoPay", "Dana", "LinkAja", "BCA Mobile", "Mandiri Online", "Flip", "Zoom", "Google Meet", "Microsoft Teams", "Notion", "Trello", "Slack", "Figma", "Photoshop", "Lightroom", "Shazam", "Soundcloud", "BeReal", "Clubhouse", "Lemon8", "Threads", "Mastodon", "Bluesky", "Signal", "Viber", "Line", "KakaoTalk", "WeChat", "Kik", "Skype", "FaceTime", "Google Duo", "Rumble", "Odysee", "Vimeo", "Dailymotion", "Bilibili", "Niconico", "Crunchyroll", "Funimation", "Disney+", "Apple TV+", "Hulu", "HBO Max", "Amazon Prime", "Peacock", "Paramount+", "Vidio", "WeTV", "iQIYI", "Viu", "GoPlay", "Disney Hotstar", "Mola TV", "RCTI+", "Kompas TV", "Indosiar Live", "SCTV Online", "tvOne", "MetroTV Live", "CNN Indonesia", "Detik.com", "Tribunnews", "Kompas.com", "Liputan6", "Kumparan", "Tempo", "Republika", "Tumblr", "Kick", "DisneyPlus", "PrimeVideo", "Max", "AppleMusic", "Pandora", "Audible", "Kindle", "Goodreads", "Quizlet", "Kahoot", "Canvas", "GoogleClassroom", "GoogleDocs", "GoogleSheets", "GoogleSlides", "GoogleDrive", "GoogleMaps", "Uber", "Lyft", "DoorDash", "UberEats", "Grubhub", "Zomato", "Swiggy", "Instacart", "Amazon", "eBay", "Etsy", "Temu", "Shein", "Flipkart", "Myntra", "PayPal", "Venmo", "CashApp", "Zelle", "GooglePay", "PhonePe", "Paytm", "Robinhood", "Coinbase", "Binance", "Revolut", "Wise", "Outlook", "YahooMail", "ProtonMail", "Safari", "Firefox", "Edge", "Brave", "Opera", "MicrosoftWord", "Excel", "PowerPoint", "Teams", "Meet", "Procreate", "Asana", "Evernote", "Todoist"},
    ["Bagian Tubuh"] = {"Kepala", "Rambut", "Dahi", "Alis", "Mata", "Hidung", "Telinga", "Pipi", "Bibir", "Mulut", "Gigi", "Lidah", "Dagu", "Leher", "Bahu", "Dada", "Perut", "Pinggang", "Pinggul", "Punggung", "Lengan", "Siku", "Pergelangan Tangan", "Tangan", "Telapak Tangan", "Jari Tangan", "Kuku Tangan", "Paha", "Lutut", "Betis", "Pergelangan Kaki", "Kaki", "Telapak Kaki", "Jari Kaki", "Kuku Kaki", "Tumit", "Bulu Mata", "Bulu Hidung", "Jakun", "Rusuk", "Tulang Belakang", "Pantat", "Ketiak", "Siku", "Nadi", "Pembuluh Darah", "Kulit", "Otot", "Tulang", "Sendi", "Ubun-Ubun", "Tengkorak", "Otak", "Otak Kecil", "Batang Otak", "Sumsum Tulang", "Sumsum Belakang", "Saraf", "Pembuluh Darah Arteri", "Pembuluh Darah Vena", "Kapiler", "Jantung", "Paru-Paru", "Hati", "Kandung Empedu", "Pankreas", "Limpa", "Ginjal", "Ureter", "Kandung Kemih", "Usus Besar", "Usus Kecil", "Usus Buntu", "Rektum", "Anus", "Kerongkongan", "Lambung", "Diaframga", "Tiroid", "Paratiroid", "Adrenal", "Hipofisis", "Hipotalamus", "Timus", "Amandel", "Adenoid", "Laring", "Faring", "Trakea", "Bronkus", "Alveolus", "Pleura", "Perikardium", "Endokardium", "Miokardium", "Epikardium", "Tendon", "Ligamen", "Kartilago", "Hand", "Foot", "Heart", "Brain", "Eye", "Ear", "Nose", "Shoulder", "Knee", "Finger", "Head", "Hair", "Scalp", "Forehead", "Eyebrow", "Eyelash", "Eyelid", "Iris", "Pupil", "Cheek", "Jaw", "Chin", "Mouth", "Lip", "Tooth", "Tongue", "Gum", "Palate", "Throat", "Neck", "Nape", "Collarbone", "Chest", "Rib", "Sternum", "Breast", "Back", "Spine", "Vertebra", "Waist", "Hip", "Pelvis", "Buttock", "Groin", "Thigh", "Hamstring", "Kneecap", "Shin", "Calf", "Ankle", "Heel", "Sole", "Arch", "Toe", "BigToe", "Thumb", "IndexFinger", "MiddleFinger", "RingFinger", "Pinky", "Knuckle", "Palm", "Wrist", "Forearm", "Elbow", "Bicep", "Tricep", "Armpit", "Lung", "Liver", "Kidney", "Stomach", "Intestine", "Pancreas", "Spleen", "Gallbladder", "Bladder", "Esophagus", "Trachea", "Diaphragm", "Appendix", "Skin", "Muscle", "Bone", "Skeleton", "Skull", "Femur", "Tibia", "Fibula", "Humerus", "Radius", "Ulna", "Scapula", "Vein", "Artery", "Capillary", "Nerve", "Ligament"},
    ["Bahasa"] = {"Indonesia", "Melayu", "Inggris", "Jepang", "Korea", "Mandarin", "Arab", "Spanyol", "Prancis", "Jerman", "Rusia", "Hindi", "Thailand", "Vietnam", "Italia", "Portugis", "Belanda", "Turki", "Yunani", "Swedia", "Norwegia", "Polandia", "Tagalog", "Bugis", "Madura", "Tamil", "Sunda", "Jawa", "Bali", "Aceh", "Batak", "Minangkabau", "Betawi", "Madura", "Dayak", "Toraja", "Ambon", "Papua", "Ukraina", "Rumania", "Ceko", "Hungaria", "Finlandia", "Denmark", "Ibrani", "Persia", "Swahili", "Zulu", "Hausa", "Bengali", "Urdu", "Kanton", "Hokkien", "Hakka", "Wu", "Min Nan", "Shanghainese", "Sichuanese", "Tibetan", "Uyghur", "Mongolian", "Kazakh", "Kyrgyz", "Uzbek", "Tajik", "Turkmen", "Azerbaijani", "Georgian", "Armenian", "Albanian", "Macedonian", "Serbian", "Croatian", "Bosnian", "Slovenian", "Slovak", "Bulgarian", "Latvian", "Lithuanian", "Estonian", "Maltese", "Irish", "Welsh", "Basque", "Catalan", "Galician", "Occitan", "Breton", "Cornish", "Faroese", "Icelandic", "Yiddish", "Ladino", "Romani", "Sindhi", "Punjabi", "Marathi", "Gujarati", "Kannada", "Telugu", "Malayalam", "Oriya", "Assamese", "Sinhala", "Burmese", "Khmer", "Lao", "English", "Spanish", "French", "Japanese", "German", "Korean", "Arabic", "Portuguese", "Italian", "Russian", "Cantonese", "Odia", "Persian", "Turkish", "Vietnamese", "Thai", "Indonesian", "Malay", "Nepali", "Hebrew", "Greek", "Latin", "Polish", "Ukrainian", "Czech", "Hungarian", "Romanian", "Finnish", "Swedish", "Norwegian", "Danish", "Dutch", "Flemish", "Afrikaans", "ScottishGaelic", "Yoruba", "Igbo", "Amharic", "Somali", "Xhosa", "Shona", "Malagasy", "Maori", "Samoan", "Tongan", "Hawaiian", "Fijian", "Quechua", "Guarani", "Aymara", "Nahuatl", "Esperanto"},
    ["Barang di Dapur"] = {"Kompor", "Panci", "Wajan", "Spatula", "Sendok", "Garpu", "Pisau Dapur", "Talenan", "Mangkuk", "Piring", "Gelas", "Kulkas", "Blender", "Mixer", "Oven", "Microwave", "Penanak Nasi", "Pembuka Kaleng", "Gelas Ukur", "Sendok Sayur", "Sutil", "Ayakan", "Saringan", "Parutan", "Loyang", "Kukusan", "Ketel", "Teko", "Cangkir", "Sumpit", "Nampan", "Botol Minyak", "Toples", "Cobek", "Ulekan", "Wajan Anti Lengket", "Panci Presto", "Steamer", "Air Fryer", "Rice Cooker", "Slow Cooker", "Food Processor", "Juicer", "Toaster", "Waffle Maker", "Cetakan Kue", "Rolling Pin", "Whisker", "Spatula Karet", "Termometer Masak", "Dandang", "Presto", "Panci Enamel", "Wajan Besi Cor", "Wajan Carbon Steel", "Kuali Tanah", "Belanga", "Kendil", "Periuk", "Bejana", "Baskom Stainless", "Mangkok Salad", "Piring Saji", "Piring Dessert", "Cangkir Espresso", "Mug Besar", "Teko Kopi", "French Press", "Moka Pot", "Aeropress", "Dripper", "V60", "Chemex", "Portafilter", "Tamper", "Milk Frother", "Kettle Gooseneck", "Termometer Digital", "Timbangan Dapur", "Pengaduk Kayu", "Pengaduk Silikon", "Pengocok Telur", "Cetakan Silikon", "Cetakan Cokelat", "Cetakan Es Batu", "Penutup Mangkok", "Plastic Wrap", "Foil Aluminium", "Kantong Zipper", "Wadah Kedap Udara", "Jar Mason", "Stoples Kaca", "Botol Saus", "Dispenser Minyak", "Tempat Bumbu", "Stove", "Fridge", "Pan", "Kettle", "Sink", "Knife", "Spoon", "Fork", "Plate", "Bowl", "Cup", "Mug", "Glass", "Pot", "Saucepan", "Skillet", "Wok", "CuttingBoard", "Colander", "Strainer", "Grater", "Peeler", "Whisk", "Ladle", "Tongs", "RollingPin", "MeasuringCup", "MeasuringSpoon", "MixingBowl", "BakingSheet", "CakePan", "MuffinTin", "CasseroleDish", "Dishwasher", "Freezer", "RangeHood", "Countertop", "Cabinet", "Drawer", "Pantry", "TrashCan", "RecyclingBin", "DishSoap", "Sponge", "DishTowel", "OvenMitt", "Apron", "Timer", "Scale", "Thermometer", "CanOpener", "BottleOpener", "Corkscrew", "GarlicPress", "LemonSqueezer", "Mortar", "Pestle", "FoodProcessor", "StandMixer", "HandMixer", "CoffeeMaker", "EspressoMachine", "AirFryer", "SlowCooker", "PressureCooker", "RiceCooker", "WaffleMaker", "SandwichMaker", "IceTray", "Pitcher", "Carafe", "Teapot", "SaltShaker", "PepperMill", "SpiceRack", "OilBottle", "VinegarBottle", "SugarBowl", "ButterDish", "BreadBox", "CookieJar", "Tupperware", "PlasticWrap", "AluminumFoil", "ParchmentPaper", "PaperTowels", "Napkins", "Placemat", "Trivet", "Broiler", "Roaster", "Funnel"},
    ["Barang di Kamar Mandi"] = {"Sabun", "Shampo", "Kondisioner", "Sikat Gigi", "Pasta Gigi", "Handuk", "Gayung", "Ember", "Cermin", "Shower", "Sikat WC", "Keset", "Deodoran", "Lulur", "Wastafel", "Kran Air", "Sandal Jepit", "Pembersih Lantai", "Baskom", "Sikat Lantai", "Bathub", "Tisu Toilet", "Sabun Cuci Muka", "Gelas Kumur", "Pewangi Ruangan", "Sikat Punggung", "Sabun Cair", "Tempat Sabun", "Rak Handuk", "Spons Mandi", "Obat Kumur", "Kapas", "Cotton Bud", "Silet Cukur", "Krim Cukur", "Pomade", "Hair Dryer", "Sisir", "Sikat Rambut", "Jepit Rambut", "Timbangan Badan", "Lampu Kamar Mandi", "Tirai Shower", "Shower Head", "Sabun Bayi", "Bedak", "Lotion", "Toner", "Bak Rendam", "Shower Curtain Rod", "Shower Filter", "Cermin Anti Kabut", "Cermin LED", "Almari Cermin", "Rak Dinding", "Gantungan Handuk", "Gantungan Baju", "Keranjang Pakaian Kotor", "Mesin Cuci Mini", "Sikat Exfoliating", "Pumice Stone", "Foot Scrub", "Bath Bomb", "Bath Salt", "Bubble Bath", "Shower Gel", "Body Butter", "Scrub Tubuh", "Masker Rambut", "Conditioner Rambut", "Serum Rambut", "Hair Mask", "Hair Oil", "Keratin Treatment", "Hair Straightener", "Hair Curler", "Catok Rambut", "Blow Dryer Ionic", "Diffuser Rambut", "Trimmer", "Alat Cukur Elektrik", "Pembersih Wajah", "Toner Wajah", "Serum Wajah", "Pelembab Wajah", "Sunscreen", "Eye Cream", "Lip Scrub", "Micellar Water", "Kapas Makeup", "Spons Makeup", "Brush Makeup", "Toothbrush", "Towel", "Soap", "Shampoo", "Mirror", "Razor", "Sink", "Comb", "Toothpaste", "Conditioner", "BodyWash", "Loofah", "Sponge", "Washcloth", "BathMat", "ShowerCurtain", "Toilet", "ToiletPaper", "Plunger", "ToiletBrush", "TrashCan", "Faucet", "Drain", "Bathtub", "Jacuzzi", "SoapDispenser", "ToothbrushHolder", "Mouthwash", "DentalFloss", "QTip", "CottonBall", "CottonPad", "Tweezers", "NailClipper", "NailFile", "Scissors", "Hairbrush", "HairDryer", "CurlingIron", "Straightener", "HairGel", "Hairspray", "Mousse", "ShavingCream", "Aftershave", "Moisturizer", "Deodorant", "Perfume", "Cologne", "FaceWash", "Cleanser", "Serum", "FaceMask", "LipBalm", "FirstAidKit", "BandAid", "MedicineCabinet", "Scale", "Hamper", "LaundryBasket", "Bathrobe", "Slippers", "AirFreshener", "Candle", "ExhaustFan", "Tile", "Grout", "TowelRack", "Hook", "Shelf", "Drawer", "Cup", "Squeegee", "Bleach", "Cleaner", "Disinfectant", "Wipes", "TissueBox", "HandTowel", "FaceTowel", "BathSheet", "PumiceStone", "BackScrubber", "ShowerCap", "Earplugs", "Thermometer", "Nightlight", "Rug", "Mat", "Plug", "Stopper", "Bidet", "Urinal", "SteppingStool", "StepLadder"},
    ["Barang Elektronik"] = {"Televisi", "Laptop", "Smartphone", "Tablet", "Kulkas", "Mesin Cuci", "AC", "Kipas Angin", "Setrika", "Microwave", "Speaker", "Kamera", "Printer", "Proyektor", "Smartwatch", "Vacuum Cleaner", "Hair Dryer", "Router", "Powerbank", "Dispenser", "Harddisk", "Flashdisk", "Headset", "Earphone", "Lampu LED", "Monitor", "Keyboard", "Mouse", "Charger", "Radio", "DVD Player", "CCTV", "Drone", "Action Camera", "Smart TV", "Gaming Console", "PS5", "Xbox", "Nintendo Switch", "Smart Speaker", "Earbuds", "Webcam", "Scanner", "Modem", "Smart Bulb", "Robot Vacuum", "Air Purifier", "Humidifier", "Rice Cooker", "Blender", "Earbuds TWS", "Noise Cancelling Headphone", "Gaming Headset", "Mechanical Keyboard", "Gaming Mouse", "Gaming Monitor", "Curved Monitor", "4K Monitor", "Gaming Chair", "Racing Wheel", "Flight Stick", "VR Headset", "AR Glasses", "Smart Ring", "Smart Band", "GPS Tracker", "Digital Camera", "Mirrorless Camera", "DSLR Camera", "Action Cam GoPro", "360 Camera", "Gimbal", "Tripod", "Ring Light", "LED Panel Light", "Microphone Condenser", "Microphone Dynamic", "Audio Interface", "Mixer Audio", "Preamplifier", "Digital Piano", "MIDI Controller", "Synthesizer", "Drum Machine", "Sampler", "Loop Station", "Digital Recorder", "DAC Audio", "Amplifier", "Subwoofer", "Soundbar", "Home Theater System", "Projector 4K", "Short Throw Projector", "Phone", "Television", "Camera", "Headphones", "Desktop", "Microphone", "Projector", "Console", "Controller", "Joystick", "VRHeadset", "SmartTV", "Receiver", "Turntable", "WalkieTalkie", "GPS", "Dashcam", "ActionCamera", "DSLR", "Camcorder", "FlashDrive", "HardDrive", "SSD", "MemoryCard", "Adapter", "Cable", "HDMI", "USBCable", "SurgeProtector", "SmartSpeaker", "SmartLight", "SmartPlug", "SmartLock", "Thermostat", "SecurityCamera", "DoorbellCamera", "BabyMonitor", "Kindle", "EReader", "Calculator", "DigitalClock", "AlarmClock", "Refrigerator", "WashingMachine", "Dryer", "Dishwasher", "VacuumRobot", "AirPurifier", "Dehumidifier", "Fan", "AirConditioner", "Heater", "HairDryer", "ElectricToothbrush", "Shaver", "Trimmer", "Toaster", "CoffeeMaker", "AirFryer", "RiceCooker", "ElectricKettle", "SewingMachine", "SolderingIron", "Multimeter", "Oscilloscope", "RaspberryPi", "Arduino", "Motherboard", "GraphicsCard", "Processor", "RAM", "PowerSupply", "Switch", "Hub", "Server"},
    ["Barang Mahal"] = {"Berlian", "Emas Batangan", "Jam Tangan Mewah", "Mobil Sport", "Yacht", "Jet Pribadi", "Helikopter", "Pulau Pribadi", "Penthouse", "Villa Mewah", "Lukisan Langka", "Mutiara", "Safir", "Ruby", "Zamrud", "Jam Rolex", "Tas Hermes", "Tas Louis Vuitton", "Sepatu Mewah", "Perhiasan Emas", "Kalung Berlian", "Cincin Berlian", "Gelang Berlian", "Mobil Lamborghini", "Mobil Ferrari", "Mobil Bugatti", "Rolls-Royce", "Kapal Pesiar", "Istana", "Rumah Mewah", "Koleksi Seni", "Anggur Langka", "Kaviar", "Truffle", "Karpet Persia", "Piano Grand", "Kristal Baccarat", "Porselen Langka", "Batu Meteorit", "Parfum Mewah", "Tas Chanel", "Tas Dior", "Tas Fendi", "Tas Prada", "Tas Celine", "Tas Givenchy", "Tas Balenciaga", "Tas YSL", "Tas Bottega Veneta", "Tas Valentino", "Jam Patek Philippe", "Jam Audemars Piguet", "Jam Richard Mille", "Jam Jaeger-LeCoultre", "Jam Omega", "Jam Tag Heuer", "Jam Breitling", "Jam IWC", "Jam Panerai", "Jam Hublot", "Berlian Merah", "Berlian Biru", "Alexandrite", "Paraiba Tourmaline", "Padparadscha Sapphire", "Kashmir Sapphire", "Burmese Ruby", "Colombia Emerald", "Karya Picasso", "Karya Warhol", "Karya Basquiat", "Karya Hirst", "Karya Banksy", "Karya Koons", "Truk Bugatti", "Supercar McLaren", "Hypercar Koenigsegg", "Bugatti Veyron", "Bugatti Chiron", "Pagani Zonda", "Pagani Huayra", "SSC Tuatara", "Hennessey Venom", "Rimac Nevera", "PrivateJet", "DiamondRing", "Supercar", "FineArt", "LuxuryWatch", "Mansion", "Caviar", "GoldBar", "Platinum", "EmeraldNecklace", "SapphireEarrings", "RubyBracelet", "PearlNecklace", "Crown", "Tiara", "RoyalPalace", "Castle", "PrivateIsland", "Helicopter", "Limousine", "SportsCar", "Hypercar", "Ferrari", "Lamborghini", "Bugatti", "RollsRoyce", "Bentley", "AstonMartin", "Porsche", "Rolex", "PatekPhilippe", "AudemarsPiguet", "RichardMille", "Cartier", "TiffanyJewelry", "DesignerHandbag", "BirkinBag", "ChanelBag", "LouisVuittonLuggage", "HauteCouture", "Tuxedo", "FurCoat", "DesignerShoes", "Louboutin", "RarePainting", "Picasso", "VanGogh", "MonaLisa", "Sculpture", "Antique", "RareCoin", "RareStamp", "VintageWine", "Champagne", "DomPerignon", "KobeBeef", "WagyuSteak", "Saffron", "Oysters", "Lobster", "FoieGras", "KopiLuwak", "GoldLeaf", "iPhoneProMax", "GamingPC", "GrandPiano", "StradivariusViolin", "SpaceTourism", "RocketTicket", "CountryClubMembership", "FirstClassTicket", "Suite", "FiveStarHotel", "Resort", "Villa", "Estate", "Vineyard", "Ranch", "Skyscraper", "CommercialBuilding", "Racehorse", "Thoroughbred", "PurebredDog", "ExoticPet", "Aquarium", "HomeTheater", "WineCellar", "InfinityPool", "Sauna", "Spa", "PersonalChef", "Bodyguard", "Butler", "Chauffeur", "Lawyer", "HospitalBill", "CollegeTuition"},
    ["Benda Tajam"] = {"Pisau", "Gunting", "Silet", "Jarum", "Paku", "Pedang", "Golok", "Parang", "Kapak", "Tombak", "Gergaji", "Keris", "Sabit", "Belati", "Cutter", "Celurit", "Rencong", "Badik", "Kail Pancing", "Jarum Suntik", "Kawat Berduri", "Pisau Lipat", "Pisau Dapur", "Pisau Roti", "Pisau Fillet", "Gergaji Besi", "Pahat", "Obeng Minus", "Mata Bor", "Pecahan Kaca", "Duri Ikan", "Duri Tanaman", "Paku Payung", "Staples", "Mata Panah", "Ujung Pensil", "Tusuk Gigi", "Tusuk Sate", "Garpu", "Pecahan Keramik", "Lancet", "Skalpel", "Trokar", "Curette", "Bone Saw", "Circular Saw", "Jig Saw", "Band Saw", "Chain Saw", "Plasma Cutter", "Laser Cutter", "Water Jet Cutter", "Angle Grinder", "Dremel", "Router", "Planer", "Drawknife", "Spokeshave", "Card Scraper", "Cabinet Scraper", "Firmer Chisel", "Mortise Chisel", "Cranked Chisel", "V-Parting Tool", "Lino Cutter", "Engraving Tool", "Swivel Knife", "Stitch Groover", "Edge Beveler", "Wing Divider", "Oyster Knife", "Clam Knife", "Cheese Knife", "Bread Lame", "Pizza Cutter", "Mezzaluna", "Cleaver", "Boning Knife", "Fillet Knife", "Carving Knife", "Santoku", "Nakiri", "Usuba", "Yanagiba", "Deba", "Kiritsuke", "Sujihiki", "Blade", "Needle", "Razor", "Knife", "Saw", "Scalpel", "Thorn", "GlassShard", "SpearTip", "Scissors", "Sword", "Dagger", "Katana", "Machete", "Axe", "Hatchet", "Chisel", "Awl", "Pin", "SafetyPin", "SewingNeedle", "Syringe", "HypodermicNeedle", "Tack", "Thumbtack", "Pushpin", "Nail", "Screw", "Staple", "Fishhook", "Harpoon", "Arrowhead", "Dart", "Spear", "Lance", "Pike", "Bayonet", "BoxCutter", "UtilityKnife", "XActoKnife", "PocketKnife", "Switchblade", "SwissArmyKnife", "ButterKnife", "SteakKnife", "ChefKnife", "FilletKnife", "ParingKnife", "SerratedKnife", "BreadKnife", "PizzaCutter", "CanOpener", "Peeler", "Grater", "CheeseGrater", "Mandoline", "LawnmowerBlade", "BlenderBlade", "Chainsaw", "CircularSaw", "Hacksaw", "Handsaw", "Jigsaw", "DrillBit", "RouterBit", "Scythe", "Sickle", "PruningShears", "HedgeTrimmers", "BarbedWire", "RazorWire", "Spikes", "Caltrops", "PorcupineQuill", "HedgehogSpine", "CactusSpine", "RoseThorn", "Bramble", "Nettle", "BeeStinger", "WaspStinger", "ScorpionStinger", "SnakeFang", "SharkTooth", "VampireFang", "CatClaw", "EagleTalon", "HawkBeak", "CrabClaw", "LobsterClaw", "SwordfishBill", "NarwhalTusk", "Icicle", "Splinter", "PaperEdge", "TinCanLid", "FoilEdge", "Coral"},
    ["Benda yang Berputar"] = {"Roda", "Kipas Angin", "Baling-Baling", "Gasing", "Bor Listrik", "Blender", "Bianglala", "Setir Mobil", "Mesin Cuci", "CD", "DVD", "Roda Sepeda", "Roda Mobil", "Mixer", "Kincir Angin", "Komidi Putar", "Turbin", "Gear", "Katrol", "Piringan Hitam", "Gasing Kayu", "Baling Helikopter", "Rol Kabel", "Kompas Jarum", "Kaset", "Propeler Kapal", "Roda Hamster", "Yoyo", "Spinning Top", "Roda Pottery", "Roda Ferris", "Gilingan Angin", "Turbin Angin", "Generator Listrik", "Motor Listrik", "Mesin Jahit", "Reel Pancing", "Gulungan Benang", "Roda Pemintal", "Jam Mekanik", "Mesin Turbo", "Turbocharger", "Supercharger", "Kompressor Roots", "Kompressor Lysholm", "Kompressor Centrifugal", "Mesin Wankel", "Mesin Rotary", "Mesin Atkinson", "Mesin Miller", "Mesin Stirling", "Mesin Sterling", "Mesin Rankine", "Mesin Brayton", "Mesin Carnot", "Turbine Pelton", "Turbine Francis", "Turbine Kaplan", "Turbine Bulb", "Turbine Propeller", "Turbine Straflo", "Turbine Tubular", "Turbine Deriaz", "Turbine Diagonal", "Turbine Mixed Flow", "Turbine Axial", "Turbine Radial", "Turbine Crossflow", "Turbine Banki", "Turbine Michell", "Turbine Ossberger", "Turbine Turgo", "Turbine Jonval", "Turbine Fourneyron", "Turbine Henschel", "Turbine Girard", "Turbine Schwamkrug", "Turbine Replogle", "Turbine Zuppinger", "Turbine Sagebien", "Turbine Poncelet", "Top", "Windmill", "Propeller", "Carousel", "Pinwheel", "Turbine", "Gyroscope", "FerrisWheel", "Wheel", "Tire", "BicycleWheel", "CarWheel", "SteeringWheel", "Cog", "Flywheel", "Pulley", "Bearing", "Fan", "CeilingFan", "DeskFan", "ExhaustFan", "SpinningTop", "Beyblade", "Dreidel", "FidgetSpinner", "HulaHoop", "Discus", "Frisbee", "Boomerang", "Coin", "Record", "VinylRecord", "Turntable", "BluRay", "HardDrivePlatter", "WashingMachineDrum", "DryerDrum", "Centrifuge", "FoodProcessor", "Drill", "DrillBit", "Screwdriver", "Screw", "Bolt", "Nut", "Lathe", "PottersWheel", "Grindstone", "SawBlade", "CircularSaw", "LawnmowerBlade", "HelicopterRotor", "WindTurbine", "WaterWheel", "PaddleWheel", "RevolvingDoor", "Turnstile", "LazySusan", "OfficeChair", "SwivelChair", "BarberChair", "MerryGoRound", "TeacupRide", "TiltAWhirl", "RollerCoasterLoop", "Planet", "Earth", "Moon", "Sun", "Star", "Galaxy", "BlackHole", "Tornado", "Hurricane", "Whirlpool", "Eddy", "Vortex", "DustDevil", "Waterspout", "Ballerina", "IceSkater", "Dancer", "Gymnast", "Cartwheel", "Somersault", "Tumbleweed", "RouletteWheel", "WheelOfFortune", "SlotMachineReel", "PinballSpinner", "ClockHands", "CompassNeedle"},
    ["Benda yang Bulat"] = {"Bola", "Kelereng", "Koin", "Piring", "Globe", "Semangka", "Jeruk", "Apel", "Tomat", "Bakso", "Donat", "Telur", "Bola Basket", "Bola Sepak", "Bola Tenis", "Bola Pingpong", "Bola Golf", "Ban Mobil", "Roda", "Cincin", "Gelang", "Jam Dinding Bulat", "Lampu Bohlam", "Tutup Botol", "Kancing Baju", "Kelengkeng", "Anggur", "Kue Tar", "Rambutan", "Duku", "Leci", "Blueberry", "Ceri", "Buah Markisa", "Buah Naga", "Melon", "Semangka Mini", "Bola Biliar", "Bola Bowling", "Planet", "Bola Biliar Merah", "Bola Biliar Hitam", "Bola Biliar Putih", "Bola Squash", "Bola Sepak Takraw", "Bola Futsal", "Bola Polo", "Bola Kasti", "Bola Karet", "Bola Bekel", "Kelereng Kaca", "Kelereng Batu", "Kelereng Baja", "Kepala Pin Bowling", "Cap Lensa", "Tutup Bensin", "Tutup Kaleng", "Tombol Beli", "Tombol Doorbell", "Saklar Bulat", "Setir Kapal", "Roda Kemudi Pesawat", "Lubang Kunci Bulat", "Koin Emas", "Koin Kuno", "Koin Perak", "Medali Olimpiade", "Piring Antik", "Piring Keramik", "Mangkuk Porselen", "Nampan Bulat", "Tutup Panci", "Saringan Bulat", "Wajan Bulat", "Steamer Bambu", "Kompas Bulat", "Lensa Kontak", "Bola Mata", "Ball", "Coin", "Wheel", "Pizza", "Orange", "Clock", "Marble", "Ring", "Plate", "SoccerBall", "Basketball", "Baseball", "TennisBall", "GolfBall", "Volleyball", "BowlingBall", "BeachBall", "PingPongBall", "PoolBall", "BilliardBall", "CrystalBall", "SnowGlobe", "Ornament", "Balloon", "Bubble", "SoapBubble", "Pearl", "Bead", "Button", "BottleCap", "Lid", "JarLid", "CanLid", "ManholeCover", "Frisbee", "Disc", "CD", "DVD", "VinylRecord", "Pie", "Tart", "Cookie", "Donut", "Bagel", "Pancake", "Waffle", "Tortilla", "BurgerBun", "Meatball", "Apple", "Cherry", "Grape", "Peach", "Plum", "Watermelon", "Cantaloupe", "Tomato", "Onion", "Potato", "Pea", "Lemon", "Lime", "Grapefruit", "Coconut", "EggYolk", "Sun", "Moon", "FullMoon", "Earth", "Mars", "Jupiter", "Saturn", "Eye", "Pupil", "Iris", "Lens", "MagnifyingGlass", "Mirror", "TelescopeLens", "CameraLens", "Tire", "HulaHoop", "Bracelet", "Bangle", "Earring", "Hoop", "SteeringWheel", "FerrisWheel", "Carousel", "ClockFace", "Compass", "Stopwatch", "Medallion", "Medal", "Token"},
    ["Buah dan Sayuran"] = {"Apel", "Pisang", "Jeruk", "Mangga", "Semangka", "Anggur", "Stroberi", "Wortel", "Bayam", "Tomat", "Brokoli", "Terong", "Mentimun", "Alpukat", "Melon", "Rambutan", "Kacang Panjang", "Bawang Merah", "Bawang Putih", "Kelengkeng", "Seledri", "Kubis", "Labu", "Nanas", "Pepaya", "Salak", "Durian", "Kelapa", "Kangkung", "Sawi", "Buncis", "Jagung", "Kentang", "Cabai", "Pir", "Nangka", "Leci", "Sirsak", "Belimbing", "Jambu Biji", "Jambu Air", "Kiwi", "Lemon", "Jeruk Nipis", "Markisa", "Buah Naga", "Manggis", "Duku", "Kesemek", "Ceri", "Blueberry", "Raspberry", "Blackberry", "Persik", "Plum", "Aprikot", "Zaitun", "Tin", "Kurma", "Jicama", "Ubi Ungu", "Ubi Jalar", "Talas", "Gadung", "Suweg", "Porang", "Walur", "Oyong", "Gambas", "Labu Siam", "Labu Kuning", "Labu Botol", "Pare", "Terung Belanda", "Terung Ungu", "Terung Hijau", "Tomat Hijau", "Tomat Kuning", "Tomat Beef", "Cherry Tomato", "Paprika Merah", "Paprika Kuning", "Paprika Hijau", "Paprika Oranye", "Jalapeno", "Habanero", "Scotch Bonnet", "Bird Eye Chili", "Cabai Keriting", "Asparagus", "Artichoke", "Fiddlehead Fern", "Daikon", "Jicama", "Lotus Root", "Water Chestnut", "Bamboo Shoot", "Baby Corn", "Corn Cob", "Leek", "Shallot", "Chive", "Scallion", "Enoki Mushroom", "Shiitake", "Oyster Mushroom", "King Oyster", "Portobello", "Truffle Hitam", "Truffle Putih", "Apple", "Banana", "Mango", "Carrot", "Potato", "Tomato", "Orange", "Grape", "Onion", "Spinach", "Strawberry", "Cherry", "Peach", "Apricot", "Nectarine", "Pear", "Pineapple", "Watermelon", "Cantaloupe", "Honeydew", "Papaya", "Guava", "Lychee", "Pomegranate", "Fig", "Date", "Coconut", "Avocado", "Lime", "Grapefruit", "Tangerine", "Clementine", "Mandarin", "PassionFruit", "DragonFruit", "Starfruit", "Jackfruit", "Persimmon", "Cranberry", "Gooseberry", "Mulberry", "Elderberry", "Broccoli", "Cauliflower", "Cabbage", "Lettuce", "Kale", "Arugula", "Celery", "Cucumber", "Zucchini", "Squash", "Pumpkin", "Eggplant", "BellPepper", "ChiliPepper", "Garlic", "Ginger", "Radish", "Turnip", "Beetroot", "SweetPotato", "Yam", "Corn", "Peas", "GreenBeans", "BrusselsSprouts", "Okra", "BitterGourd", "BottleGourd", "RidgeGourd", "Mushroom", "BokChoy", "SwissChard", "CollardGreens", "Watercress", "Endive", "Fennel", "Parsnip", "Rutabaga", "Cassava", "Taro", "Plantain", "Olive", "Rhubarb", "Horseradish"},
    ["Bunga dan Tanaman"] = {"Mawar", "Melati", "Anggrek", "Bunga Matahari", "Tulip", "Kaktus", "Raflesia", "Edelweis", "Lavender", "Sakura", "Kamboja", "Kenanga", "Teratai", "Dahlia", "Krisan", "Aster", "Pakis", "Lidah Buaya", "Bonsai", "Bugenvil", "Adenium", "Pohon Beringin", "Pohon Bambu", "Rumput", "Pohon Kelapa", "Pohon Mangga", "Pohon Pisang", "Pohon Cemara", "Pohon Pinus", "Pohon Oak", "Bambu", "Pohon Willow", "Pohon Cherry", "Bunga Lili", "Bunga Iris", "Bunga Peoni", "Bunga Poppy", "Carnation", "Bunga Gardenia", "Bunga Jasmine", "Tanaman Sirih", "Tanaman Pandan", "Tanaman Jahe", "Tanaman Kunyit", "Tanaman Serai", "Pohon Jambu", "Pohon Rambutan", "Pohon Durian", "Pohon Nangka", "Pohon Papaya", "Bunga Kertas", "Bunga Pukul Empat", "Bunga Kemboja Jepang", "Bunga Flamboyan", "Bunga Tabebuia", "Bunga Jakaranda", "Bunga Bauhinia", "Bunga Bouvardia", "Bunga Stephanotis", "Bunga Lisianthus", "Bunga Anemone", "Bunga Ranunculus", "Bunga Freesia", "Bunga Hyacinth", "Bunga Daffodil", "Bunga Narcissus", "Bunga Galanthus", "Bunga Allium", "Bunga Agapanthus", "Bunga Statice", "Bunga Gypsophila", "Bunga Baby's Breath", "Tanaman Monstera", "Tanaman Philodendron", "Tanaman Pothos", "Tanaman Syngonium", "Tanaman Calathea", "Tanaman Maranta", "Tanaman Alocasia", "Tanaman Colocasia", "Tanaman Caladium", "Tanaman Anthurium", "Tanaman Spathiphyllum", "Tanaman Dracaena", "Tanaman Sansevieria", "Tanaman ZZ", "Tanaman Rubber Plant", "Tanaman Fiddle Leaf", "Tanaman Umbrella", "Tanaman Schefflera", "Tanaman Croton", "Tanaman Cordyline", "Tanaman Ti Plant", "Tanaman Yucca", "Tanaman Agave", "Rose", "Sunflower", "Fern", "Cactus", "Orchid", "Bamboo", "Daisy", "Maple", "Lily", "Daffodil", "Dandelion", "Marigold", "Hibiscus", "Jasmine", "Lotus", "WaterLily", "Iris", "Peony", "Poppy", "Violet", "Pansy", "Petunia", "Geranium", "Begonia", "Azalea", "Rhododendron", "Camellia", "Magnolia", "Hydrangea", "Lilac", "Wisteria", "Bougainvillea", "Chrysanthemum", "Zinnia", "Cosmos", "Gladiolus", "Freesia", "Hyacinth", "Crocus", "Snowdrop", "Bluebell", "Buttercup", "ForgetMeNot", "Snapdragon", "Foxglove", "Hollyhock", "MorningGlory", "SweetPea", "Honeysuckle", "Clematis", "Ivy", "EnglishIvy", "PoisonIvy", "Philodendron", "Monstera", "Pothos", "SnakePlant", "SpiderPlant", "PeaceLily", "AloeVera", "JadePlant", "Succulent", "Agave", "Yucca", "PalmTree", "CoconutPalm", "Oak", "Pine", "Birch", "Willow", "WeepingWillow", "Redwood", "Sequoia", "Cedar", "Spruce", "Fir", "Cypress", "Eucalyptus", "Banyan", "Neem", "MangoTree", "AppleTree", "CherryBlossom", "Moss", "Lichen", "Clover", "Shamrock", "Grass", "Wheat", "Corn", "Sugarcane", "Reed", "Cattail"},
    ["Burung"] = {"Elang", "Merpati", "Merak", "Flamingo", "Penguin", "Kakatua", "Cendrawasih", "Kasuari", "Bangau", "Gagak", "Burung Hantu", "Kenari", "Lovebird", "Nuri", "Beo", "Jalak", "Perkutut", "Kutilang", "Pipit", "Puyuh", "Ayam", "Bebek", "Angsa", "Kalkun", "Camar", "Albatros", "Raja Udang", "Pelikan", "Kolibri", "Pelatuk", "Robin", "Swallow", "Murai", "Cucak Rawa", "Kacer", "Pleci", "Prenjak", "Ciblek", "Anis Merah", "Trucukan", "Garuda", "Rajawali", "Kondor", "Elang Laut", "Elang Jawa", "Burung Surga", "Toucan", "Macaw", "Cockatoo", "Kookaburra", "Jalak Bali", "Jalak Putih", "Jalak Suren", "Jalak Hitam", "Murai Batu", "Murai Air", "Kacer Poci", "Cucak Hijau", "Cucak Jenggot", "Branjangan", "Anis Kembang", "Pleci Dada Kuning", "Prenjak Jawa", "Ciblek Gunung", "Ciblek Sawah", "Sirtu", "Tledekan", "Kapas Tembak", "Perkutut Jawa", "Derkuku", "Tekukur", "Puter", "Merpati Pos", "Merpati Balap", "Dara Mahkota", "Dara Nicobar", "Merpati Kipas", "Kakatua Jambul Kuning", "Kakatua Molukkan", "Kakatua Hitam", "Nuri Merah", "Nuri Pelangi", "Nuri Kepala Hitam", "Beo Palawan", "Beo Nias", "Jalak Mynah", "Jalak Eropa", "Jalak India", "Poksai", "Hwamei", "Sibia", "Shama", "Bulbul", "Eagle", "Sparrow", "Owl", "Parrot", "Falcon", "Peacock", "Crow", "Swan", "Pigeon", "Dove", "Hawk", "Osprey", "Vulture", "Condor", "Kite", "Harrier", "Buzzard", "Raven", "Magpie", "Jay", "BlueJay", "Cardinal", "Bluebird", "Swift", "Martin", "Finch", "Goldfinch", "Canary", "Starling", "Thrush", "Blackbird", "Mockingbird", "Nightingale", "Lark", "Wren", "Warbler", "Chickadee", "Nuthatch", "Woodpecker", "Hornbill", "Kingfisher", "Hummingbird", "Pelican", "Seagull", "Albatross", "Puffin", "Tern", "Gannet", "Cormorant", "Heron", "Egret", "Stork", "Crane", "Ibis", "Spoonbill", "Duck", "Mallard", "Goose", "Teal", "Grebe", "Loon", "Coot", "Moorhen", "Pheasant", "Quail", "Partridge", "Grouse", "Turkey", "Chicken", "Rooster", "Ostrich", "Emu", "Cassowary", "Kiwi", "Rhea", "Parakeet", "Budgie", "Cockatiel", "Lorikeet", "Lyrebird", "Bowerbird", "BirdOfParadise", "SecretaryBird", "Roadrunner", "Cuckoo", "Nightjar", "Whippoorwill", "Sandpiper", "Plover", "Curlew", "Snipe"},
    ["Camilan"] = {"Keripik Kentang", "Keripik Singkong", "Popcorn", "Cokelat", "Permen", "Biskuit", "Wafer", "Kacang Goreng", "Gorengan", "Pisang Goreng", "Tahu Isi", "Bakwan", "Martabak Manis", "Kue Cubit", "Kue Nastar", "Kue Kastengel", "Makaroni Goreng", "Churros", "Basreng", "Cilok", "Cireng", "Kerupuk", "Kue Bolu", "Kue Lapis", "Risol", "Pastel", "Donat", "Es Krim", "Puding", "Jelly", "Agar-Agar", "Chiki", "Oreo", "Ritz", "Pringles", "Snickers", "KitKat", "M&M", "Gummy Bear", "Marshmallow", "Pretzel", "Nachos", "Tortilla Chips", "Kacang Almond", "Kacang Mete", "Granola Bar", "Mochi", "Daifuku", "Takoyaki", "Keripik Sukun", "Keripik Talas", "Keripik Bayam", "Keripik Pare", "Keripik Nangka", "Keripik Rambutan", "Keripik Durian", "Keripik Pisang Cokelat", "Keripik Pisang Susu", "Keripik Tempe", "Keripik Tahu", "Keripik Melinjo", "Keripik Ubi Ungu", "Keripik Ubi Madu", "Cassava Chips", "Tortilla Corn Chips", "Pita Chips", "Rice Cake", "Beras Jagung", "Popcorn Karamel", "Popcorn Keju", "Popcorn Truffle", "Ramen Snack", "Mi Chitato", "Chiki Balls", "Taro Snack", "Pretz", "Pocky", "Yan Yan", "Hello Panda", "Koala March", "Meiji Mushroom", "Papero", "Kinoko No Yama", "Toppo", "Collon", "Lotte Ghana", "Meiji Meltykiss", "Royce Chocolate", "Ferrero Rocher", "Toblerone", "Cadbury", "Lindt", "Godiva", "Hershey's", "M&M Peanut", "Skittles", "Starburst", "Nerds", "Sour Patch Kids", "Swedish Fish", "Chips", "TrailMix", "Crackers", "Granola", "Peanuts", "Samosa", "Biscuit", "Cookies", "Brownie", "Cupcake", "Donut", "Muffin", "Pastry", "Croissant", "CinnamonRoll", "Waffle", "Pancake", "Toast", "Bagel", "CheeseStick", "StringCheese", "Yogurt", "Pudding", "Jello", "AppleSlices", "Banana", "Grapes", "Berries", "Strawberries", "Raisins", "DriedMango", "BananaChips", "Almonds", "Cashews", "Walnuts", "Pistachios", "SunflowerSeeds", "PumpkinSeeds", "Edamame", "Hummus", "Guacamole", "Salsa", "Dip", "CarrotSticks", "CelerySticks", "CucumberSlices", "CherryTomatoes", "Olives", "Pickles", "Jerky", "BeefJerky", "SlimJim", "Pepperoni", "Salami", "Nuts", "MixedNuts", "HoneyRoastedPeanuts", "CornNuts", "CheezIts", "GoldfishCrackers", "Saltines", "GrahamCrackers", "AnimalCrackers", "TeddyGrahams", "Oreos", "ChipsAhoy", "Twix", "Reeses", "MMs", "GummyBears", "GummyWorms", "SourPatchKids", "Twizzlers", "Licorice", "JellyBeans", "Marshmallows", "RiceKrispiesTreat", "GranolaBar", "ProteinBar", "CerealBar", "FruitSnacks", "FruitRollUp", "Applesauce", "IceCream", "Popsicle", "Slushie", "Smoothie", "Milkshake", "HotDog", "Corndog", "Fries", "OnionRings", "ChickenNuggets"},
    ["Cuaca dan Bencana"] = {"Hujan", "Badai", "Petir", "Kilat", "Mendung", "Cerah", "Kabut", "Angin Kencang", "Gerimis", "Panas Terik", "Berawan", "Puting Beliung", "Tornado", "Badai Salju", "Hujan Es", "Angin Topan", "Topan", "Siklon", "Badai Pasir", "Gelombang Panas", "Kebakaran Hutan", "Banjir", "Banjir Bandang", "Tanah Longsor", "Tsunami", "Gempa Bumi", "Gunung Meletus", "Kekeringan", "Angin Ribut", "El Nino", "La Nina", "Pelangi", "Embun", "Salju", "Es", "Frost", "Heatwave", "Blizzard", "Hujan Meteor", "Gerhana Matahari", "Gerhana Bulan", "Aurora", "Kabut Tebal", "Polusi Udara", "Asap Kebakaran", "Hujan Lebat", "Hujan Ringan", "Hujan Asam", "Hujan Lumpur", "Kabut Radiasi", "Kabut Laut", "Kabut Pagi", "Kabut Polutan", "Smog", "Haze", "Debu Vulkanik", "Abu Letusan", "Aliran Lahar", "Lahar Dingin", "Lahar Panas", "Luncuran Piroklastik", "Awan Panas", "Letusan Freatomagmatik", "Letusan Plinian", "Letusan Vulkanian", "Letusan Strombolian", "Letusan Hawaiian", "Letusan Effusive", "Intrusi Magma", "Subsidensi", "Erosi", "Abrasi Pantai", "Sedimentasi", "Likuifaksi", "Longsor Rotasi", "Longsor Translasi", "Aliran Debris", "Jatuhan Batu", "Toppling", "Banjir Rob", "Banjir Kiriman", "Banjir Genangan", "Storm Surge", "Gelombang Tinggi", "Angin Laut", "Angin Darat", "Monsoon", "Harmattan", "Sirocco", "Mistral", "Foehn", "Chinook", "Earthquake", "Hurricane", "Flood", "Drought", "Thunderstorm", "Wildfire", "Hailstorm", "Typhoon", "Cyclone", "Rain", "Drizzle", "Downpour", "Snow", "Sleet", "Hail", "IceStorm", "FreezingRain", "Fog", "Mist", "Wind", "Gale", "Gust", "Breeze", "Squall", "DustStorm", "Sandstorm", "Haboob", "Avalanche", "Landslide", "Mudslide", "Rockslide", "Sinkhole", "VolcanicEruption", "LavaFlow", "AshCloud", "PyroclasticFlow", "Tremor", "Aftershock", "FaultLine", "SeismicWave", "FlashFlood", "StormSurge", "Waterspout", "DustDevil", "Microburst", "Derecho", "ColdSnap", "PolarVortex", "ElNino", "LaNina", "Lightning", "Thunder", "Bolt", "Cloudburst", "Overcast", "Sunny", "ClearSky", "Humidity", "Dew", "Rainbow", "DoubleRainbow", "Sunshower", "Supercell", "FunnelCloud", "EyeOfTheStorm", "GaleForce", "BlackIce", "Permafrost", "Erosion", "Deforestation", "Famine", "Epidemic", "Pandemic", "Infestation", "LocustSwarm", "MeteorStrike", "SolarStorm", "GeomagneticStorm", "AcidRain", "OzoneDepletion", "GlobalWarming", "SeaLevelRise", "TidalWave", "Whirlwind", "Tempest", "Deluge", "Torrent", "Whiteout", "Blackout", "Frostbite", "Sunburn", "Barometer"},
    ["Emosi"] = {"Senang", "Sedih", "Marah", "Takut", "Cemas", "Malu", "Cinta", "Benci", "Bosan", "Kesal", "Iri", "Santai", "Gembira", "Bahagia", "Rindu", "Panik", "Lega", "Puas", "Bangga", "Terkejut", "Semangat", "Kecewa", "Jengkel", "Khawatir", "Tersinggung", "Antusias", "Nostalgia", "Kesepian", "Frustasi", "Gugup", "Malu-Malu", "Percaya Diri", "Optimis", "Pesimis", "Bersyukur", "Heran", "Kagum", "Jijik", "Kasihan", "Empati", "Simpati", "Penasaran", "Bingung", "Canggung", "Kaget", "Terharu", "Haru", "Galau", "Overthinking", "Excited", "Ambivalen", "Apatis", "Acedia", "Euforik", "Manic", "Depresi", "Dysphoria", "Anhedonia", "Alexithymia", "Ennui", "Weltschmerz", "Saudade", "Mono no Aware", "Tsundoku", "Hygge", "Fjaka", "Aware", "Shiawase", "Ikigai", "Wabi-Sabi", "Komorebi", "Yugen", "Kintsukuroi", "Amae", "Oime", "Natsukashii", "Han", "Nunchi", "Moritas", "Fremdschamen", "Schadenfreude", "Weltschmerz", "Angst", "Fernweh", "Wanderlust", "Sehnsucht", "Torschlusspanik", "Drachenfutter", "Verschlimmbessern", "Kummerspeck", "Innigkeit", "Gemutlichkeit", "Deja Vu", "Jamais Vu", "Presque Vu", "Capgras", "Joy", "Anger", "Fear", "Surprise", "Sadness", "Calm", "Pride", "Curiosity", "Hope", "Excitement", "Love", "Hate", "Happiness", "Sorrow", "Grief", "Despair", "Anxiety", "Nervousness", "Panic", "Terror", "Dread", "Horror", "Rage", "Fury", "Frustration", "Irritation", "Annoyance", "Resentment", "Bitterness", "Envy", "Jealousy", "Greed", "Guilt", "Shame", "Embarrassment", "Humiliation", "Regret", "Remorse", "Disgust", "Contempt", "Revulsion", "Awe", "Wonder", "Amazement", "Astonishment", "Shock", "Confusion", "Bewilderment", "Doubt", "Skepticism", "Trust", "Faith", "Confidence", "Courage", "Bravery", "Determination", "Ambition", "Motivation", "Inspiration", "Enthusiasm", "Eagerness", "Anticipation", "Impatience", "Boredom", "Apathy", "Indifference", "Loneliness", "Isolation", "Homesickness", "Longing", "Yearning", "Desire", "Passion", "Affection", "Tenderness", "Compassion", "Empathy", "Sympathy", "Kindness", "Gratitude", "Appreciation", "Relief", "Contentment", "Satisfaction", "Serenity", "Peace", "Tranquility", "Bliss", "Euphoria", "Elation", "Ecstasy", "Amusement", "Glee", "Playfulness", "Silliness", "Shyness", "Timidity", "Vulnerability", "Optimism"},
    ["Game Roblox"] = {"Blox Fruits", "Brookhaven", "Adopt Me", "Tower of Hell", "Jailbreak", "Doors", "Arsenal", "Piggy", "Royale High", "MeepCity", "Murder Mystery 2", "Bee Swarm Simulator", "Natural Disaster Survival", "Build A Boat For Treasure", "Pet Simulator 99", "Anime Defenders", "Dress to Impress", "Work at a Pizza Place", "Survive the Killer", "BedWars", "Evade", "Fisch", "Rivals", "Blade Ball", "King Legacy", "Mic Up", "Obby Creator", "Escape Room", "Tycoon", "Simulator", "DeepWoken", "Arcane Odyssey", "Fruit Battlegrounds", "Anime Champions", "Super Evolution", "Sols RNG", "Funky Friday", "Friday Night Bloxxin", "Islands", "Lumber Tycoon 2", "Mining Simulator", "Weight Lifting Simulator", "Ninja Legends", "Ghost Simulator", "Shindo Life", "Deepwoken", "Project Mugetsu", "Dragon Soul", "Dragon Blox Ultimate", "Reaper 2", "Demonfall", "Ro-Ghoul", "Anime Fighters", "All Star Tower Defense", "Tower Defense Simulator", "Plant vs Zombies", "Roblox Doors Hard Mode", "The Mimic", "Apeirophobia", "Six Feet Under", "3008", "Breaking Point", "Da Hood", "Criminality", "Arsenal Ultimate", "Phantom Forces", "Zombie Attack", "Tower Battles", "Entry Point", "Shank", "Ragdoll Universe", "Strongest Battlegrounds", "BedWars Duos", "Capture the Flag", "Classic Roblox", "Catalog Heaven", "Sword Fight on the Heights", "Flood Escape 2", "Escape Room 2", "Murder Mystery 1", "Fart Attack", "Catalog Avatar Creator", "Bloxburg", "Welcome to Bloxburg", "Brookhaven RP", "Club Roblox", "Royale High Campus", "Royale High Enchantix", "AdoptMe", "BloxFruits", "MurderMystery2", "TowerOfHell", "BeeSwarmSimulator", "RoyaleHigh", "WorkAtAPizzaPlace", "NaturalDisasterSurvival", "WelcomeToBloxburg", "PetSimulatorX", "PetSimulator99", "AnimeDefenders", "ToiletTowerDefense", "BladeBall", "SolRNG", "DressToImpress", "DandysWorld", "StrongestBattlegrounds", "JujutsuShenanigans", "PhantomForces", "CounterBlox", "BadBusiness", "Frontlines", "BuildABoatForTreasure", "ThemeParkTycoon2", "RestaurantTycoon2", "RetailTycoon2", "LumberTycoon2", "MinerHaven", "VehicleSimulator", "DrivingEmpire", "Greenville", "SouthwestFlorida", "CarDealershipTycoon", "EmergencyResponseLibertyCounty", "MadCity", "PrisonLife", "RedwoodPrison", "FleeTheFacility", "NicoNextbots", "TheMimic", "Specter", "Blair", "RainbowFriends", "GartenOfBanban", "PoppyPlaytime", "SkibidiToilet", "ShindoLife", "KingLegacy", "AllStarTowerDefense", "AnimeAdventures", "AnimeVanguards", "GrandPieceOnline", "YourBizarreAdventure", "ProjectSlayers", "SlapBattles", "AbilityWars", "CombatWarriors", "DaHood", "BrookhavenRP", "Livetopia", "BerryAvenue", "ClubRoblox", "Rocitizens", "SuperBombSurvival", "EpicMinigames", "FloodEscape2", "SpeedRun4", "ObbyCreator", "TowerDefenseSimulator", "TowerBlitz", "ZombieAttack", "ZombieUprising", "ThoseWhoRemain", "LoomianLegacy", "DoodleWorld", "CreaturesOfSonaria", "DragonAdventures", "HorseLife", "WildHorseIslands", "SurviveTheKiller", "HideAndSeekExtreme", "MurderParty", "KAT", "Skyblock"},
    ["Gaya Rambut"] = {"Pendek", "Panjang", "Botak", "Bob", "Keriting", "Lurus", "Ikal", "Kepang", "Sanggul", "Ponytail", "Kuncir Kuda", "Dreadlocks", "Mohawk", "Undercut", "Fade", "Buzz Cut", "Crew Cut", "Pixie", "Afro", "Layer", "Wolfcut", "Comma Hair", "Belah Tengah", "Belah Pinggir", "Poni Depan", "Poni Samping", "Mullet", "Cepol", "Bun", "Half Up Half Down", "Space Buns", "French Braid", "Dutch Braid", "Fishtail Braid", "Cornrows", "Locs", "Twist", "Updo", "Messy Bun", "Low Bun", "High Bun", "Slicked Back", "Quiff", "Pompadour", "Side Part", "Caesar Cut", "Textured Crop", "French Crop", "Ivy League", "Harvard Clip", "Princeton Clip", "Faux Hawk", "Fohawk", "Pompadour Tinggi", "Low Pompadour", "Disconnected Undercut", "Skin Fade", "High Fade", "Mid Fade", "Low Fade", "Taper Fade", "Drop Fade", "Temple Fade", "Blurry Fade", "Shadow Fade", "Line Up", "Edgar Cut", "Burst Fade", "Shag", "Rachel Cut", "Curtain Bangs", "Money Piece", "Highlights Balayage", "Ombre", "Sombre", "Color Melt", "Babylights", "Foilyage", "Fantasy Color", "Pastel Hair", "Neon Hair", "Rainbow Hair", "Hidden Color", "Split Dye", "Two Tone", "Shadow Root", "Glossy Hair", "Blowout Style", "Silk Press", "Lace Front", "Protective Style", "Box Braids", "Senegalese Twist", "Havana Twist", "Marley Twist", "Passion Twist", "Braids", "Buzzcut", "BoxBraids", "FrenchBraid", "DutchBraid", "FishtailBraid", "WaterfallBraid", "CrownBraid", "Pigtails", "TwinTails", "SpaceBuns", "MessyBun", "TopKnot", "Chignon", "FrenchTwist", "HalfUpHalfDown", "LowPonytail", "HighPonytail", "SidePonytail", "SideBraid", "Perm", "Curls", "Ringlets", "Waves", "BeachWaves", "Straight", "Layered", "Feathered", "CurtainBangs", "Bangs", "Fringe", "SideSweptBangs", "BluntBangs", "WispyBangs", "Lob", "LongBob", "AsymmetricalBob", "InvertedBob", "A-LineBob", "Pageboy", "BowlCut", "CrewCut", "HighFade", "MidFade", "LowFade", "TaperFade", "SkinFade", "FauxHawk", "Spiky", "SlickedBack", "SidePart", "MiddlePart", "CombOver", "CaesarCut", "IvyLeague", "FlatTop", "HighAndTight", "ManBun", "TopFade", "JheriCurl", "FingerWaves", "PinCurls", "VictoryRolls", "Beehive", "Bouffant", "LibertySpikes", "Rattail", "Dreads", "Sisterlocks", "Twists", "TwoStrandTwists", "BantuKnots", "SilkPress", "Blowout", "Taper", "EdgeUp", "LineUp", "TempleFade", "DropFade", "BurstFade", "Bald", "ShavedHead"},
    ["Hal yang Bisa Menyala"] = {"Lampu", "Lilin", "Api", "Senter", "Korek Api", "Obor", "Lentera", "Lampu LED", "Lampu Jalan", "Lampu Tidur", "Kembang Api", "Neon", "Lampu Disko", "Mercusuar", "Api Unggun", "Layar HP", "Lampu Lalu Lintas", "Lampu Emergency", "Lampu Sorot", "Bintang Jatuh", "Korek Gas", "Bara Api", "Lampu Kilat", "Lampu Natal", "Bioluminesensi", "Kunang-Kunang", "Lava", "Meteor", "Bintang", "Matahari", "Petir", "Lava", "Fosfor", "Lampu Neon", "Lampu Halogen", "Lampu Pijar", "Lampu Fluorescent", "Laser", "Suar", "Flare", "Flint and Steel", "Manganese Strip", "White Phosphorus", "Thermite", "Magnesium Ribbon", "Potassium Permanganate", "Calcium Carbide", "Lithium Metal", "Sodium Metal", "Cesium Metal", "Rubidium Metal", "Fuse", "Detonator", "Flash Powder", "Sparkler Wire", "Steel Wool", "Fine Sawdust", "Lycopodium Powder", "Corn Starch Cloud", "Coal Dust", "Grain Dust", "Lamp Oil", "Kerosene", "Naphtha", "Benzene", "Acetone", "Ethanol", "Isopropanol", "Turpentine", "Rubber Cement", "Paint Thinner", "Lacquer", "Shellac", "Varnish", "Resin", "Camphor", "Mothball", "Naphthalene", "Paraffin Wax", "Stearic Acid", "Glycerin", "Linseed Oil", "Tung Oil", "Sunflower Oil", "Peanut Oil"},
    ["Hal yang Bisa Terbang"] = {"Pesawat", "Helikopter", "Drone", "Layang-Layang", "Balon Udara", "Roket", "Burung", "Kupu-Kupu", "Lebah", "Capung", "Nyamuk", "Lalat", "Kumbang", "Elang", "Merpati", "Camar", "Bangau", "Kelelawar", "Tupai Terbang", "Paralayang", "Gantole", "Pesawat Tempur", "Balon Gas", "Kertas Pesawat", "Pesawat Jet", "Capung Jarum", "Burung Hantu", "Belalang", "Tawon", "Ngengat", "Laron", "Semut Bersayap", "Biji Maple", "Biji Dandelion", "Parasut", "Jet Pack", "Hovercraft", "Flying Car", "Space Shuttle", "Satelit", "Kelalawar Rubah", "Kelalawar Tapal Kuda", "Kelalawar Vampir", "Tupai Terbang Raksasa", "Tupai Terbang Kecil", "Kolago Melayu", "Kolago Filipina", "Lemur Terbang", "Ikan Terbang", "Cumi Terbang", "Belut Terbang", "Ular Terbang", "Katak Terbang", "Kadal Terbang", "Naga Terbang Mitos", "Pegasus Mitos", "Hippogriff Mitos", "Griffon Mitos", "Roc Mitos", "Thunderbird Mitos", "Pterodaktil Purba", "Rhamphorhynchus", "Quetzalcoatlus", "Pteranodon", "Dimorphodon", "Dsungaripterus", "Anchiornis", "Archaeopteryx", "Microraptor", "Rahonavis", "Yi Qi", "Ambopteryx", "Mecoptera", "Mayfly", "Stonefly", "Lacewing", "Alderfly", "Dobsonfly", "Caddisfly", "Scorpionfly", "Froghopper", "Leafhopper", "Planthopper", "Cicada", "Airplane", "Helicopter", "Eagle", "Rocket", "Butterfly", "Kite", "Bat", "Balloon", "Paraglider", "Jet", "FighterJet", "Biplane", "Glider", "Seaplane", "Airship", "Blimp", "Zeppelin", "HotAirBalloon", "Parachute", "HangGlider", "Wingsuit", "Spaceship", "SpaceShuttle", "UFO", "Satellite", "Sparrow", "Hawk", "Falcon", "Owl", "Pigeon", "Dove", "Crow", "Raven", "Seagull", "Pelican", "Albatross", "Flamingo", "Swan", "Duck", "Goose", "Heron", "Stork", "Hummingbird", "Woodpecker", "Parrot", "Toucan", "Peacock", "Bee", "Wasp", "Hornet", "Fly", "Mosquito", "Dragonfly", "Damselfly", "Moth", "Ladybug", "Beetle", "Grasshopper", "Locust", "Firefly", "FlyingFish", "FlyingSquirrel", "SugarGlider", "Pterodactyl", "Dragon", "Pegasus", "Griffin", "Phoenix", "Fairy", "Superhero", "Superman", "IronMan", "WitchBroom", "MagicCarpet", "PaperAirplane", "Frisbee", "Boomerang", "Shuttlecock", "Arrow", "Dart", "Bullet", "Missile", "Cannonball", "Confetti", "DandelionSeed", "MapleSeed", "Pollen", "Dust", "Feather", "Leaf", "Snowflake", "Bubble", "Spark", "Smoke", "Ash", "Cloud", "Hat"},
    ["Hal yang Dingin"] = {"Es Batu", "Salju", "Es Krim", "Kulkas", "Freezer", "Air Dingin", "Antartika", "Kutub Utara", "Kutub Selatan", "Air Es", "Es Teh", "Es Jeruk", "Es Campur", "Es Serut", "Es Loli", "Es Kelapa", "Es Buah", "Air Mineral Dingin", "Angin Malam", "Angin Gunung", "Ruang Ber-AC", "Daun Mint", "Permen Mint", "Mentol", "Gunung Es", "Iceberg", "Gletser", "Permafrost", "Tundra", "Blizzard", "Frost", "Embun Beku", "Nitrogen Cair", "Dry Ice", "Ruang Pendingin", "Cold Storage", "Es Batu Kering", "Colosseum Beku", "Danau Beku", "Sungai Beku", "Cryonics", "Cryosurgery", "Cryotherapy", "Cold Laser Therapy", "Cyrogenics", "Cryopreservation", "Liquid Nitrogen Ice Cream", "Flash Freezing", "Blast Chilling", "Individual Quick Freezing", "Tunnel Freezing", "Plate Freezing", "Spiral Freezing", "Fluidized Bed Freezing", "Immersion Freezing", "Cryogenic Freezing", "Supercooling", "Undercooling", "Metastable Supercooling", "Ice Nucleation", "Homogeneous Nucleation", "Heterogeneous Nucleation", "Frazil Ice", "Grease Ice", "Nilas Ice", "Young Ice", "First Year Ice", "Multi Year Ice", "Ice Island", "Ice Shelf", "Ice Cap", "Ice Stream", "Outlet Glacier", "Surging Glacier", "Tidewater Glacier", "Calving Glacier", "Piedmont Glacier", "Valley Glacier", "Cirque Glacier", "Rock Glacier", "Polar Ice", "Sea Ice", "Ice", "Snow", "Glacier", "Icicle", "Hail", "Snowflake", "DryIce", "ChilledWater", "IceCube", "IceSheet", "IceCap", "Snowball", "Snowman", "Snowdrift", "Sleet", "FreezingRain", "BlackIce", "Hoarfrost", "Rime", "Antarctica", "Arctic", "NorthPole", "SouthPole", "Siberia", "Alaska", "Winter", "ColdSnap", "PolarVortex", "WindChill", "Refrigerator", "Fridge", "Cooler", "IceBox", "IceChest", "AirConditioner", "AC", "ColdStorage", "Morgue", "IceRink", "SkiSlope", "IceCave", "Cryogenics", "LiquidNitrogen", "LiquidOxygen", "LiquidHelium", "AbsoluteZero", "IceCream", "Gelato", "Sorbet", "Sherbet", "Popsicle", "FrozenYogurt", "Slushie", "SnowCone", "Milkshake", "IcedCoffee", "IcedTea", "ColdBrew", "ColdSoda", "IceWater", "ChilledJuice", "FrozenPizza", "FrozenPeas", "FrozenBerries", "ColdCut", "ColdMeat", "Gazpacho", "ColdSoup", "IcePack", "ColdCompress", "IceBath", "ColdShower", "ColdPool", "MountainStream", "GlacialLake", "DeepOcean", "SubzeroAir", "Draft", "Breeze", "NightAir", "AutumnMorning", "WinterWind", "Frostbite", "Hypothermia", "Shiver", "Goosebumps", "ColdMetal", "ColdTile", "MarbleFloor", "ColdHands", "ColdFeet", "IceSculpture", "Igloo", "SnowFort"},
    ["Hal yang Panas"] = {"Api", "Matahari", "Lava", "Magma", "Kompor", "Setrika", "Oven", "Bara", "Air Panas", "Air Mendidih", "Sinar Matahari", "Gurun Pasir", "Kawah", "Knalpot Motor", "Mesin Mobil", "Uap Panas", "Wajan Panas", "Kopi Panas", "Teh Panas", "Sup Panas", "Susu Panas", "Api Unggun", "Besi Panas", "Solder", "Las", "Lilin Menyala", "Pemanas Ruangan", "Sauna", "Hot Spring", "Geyser", "Aspal Panas", "Pasir Pantai Siang", "Atap Seng Siang", "Mesin Jet", "Reaktor Nuklir", "Bintang", "Kilat", "Plasma", "Tungku", "Perapian", "Plasma Jet", "Plasma Arc", "Electric Arc", "Arc Flash", "Electrical Discharge", "Corona Discharge", "Saint Elmo's Fire", "Ball Lightning", "Sprites Lightning", "Elves Lightning", "Blue Jets", "Red Sprites", "Green Elves", "Gamma Ray Burst", "Solar Flare", "Coronal Mass Ejection", "Magnetar", "Pulsar Radiation", "Neutron Star Surface", "White Dwarf Surface", "Brown Dwarf", "Protostar", "T Tauri Star", "Pre-Main Sequence", "Zero Age Main Sequence", "Main Sequence Star", "Subgiant Star", "Giant Star", "Bright Giant", "Supergiant", "Hypergiant", "Luminous Blue Variable", "Wolf-Rayet Star", "OH/IR Star", "Mira Variable", "Cepheid Variable", "RR Lyrae Variable", "Delta Scuti Variable", "Beta Cephei Variable", "ZZ Ceti Variable", "Am Star", "Ap Star", "Lambda Boötis", "Blue Straggler", "Extreme Horizontal Branch", "Sun", "Fire", "Volcano", "Ember", "Furnace", "Spark", "Steam", "Bonfire", "Flame", "Campfire", "Wildfire", "ForestFire", "Torch", "Candle", "Match", "Lighter", "Stove", "Burner", "Grill", "Barbecue", "Toaster", "Kettle", "BoilingWater", "HotTea", "HotCoffee", "HotChocolate", "Soup", "Broth", "Chili", "HotSauce", "Jalapeno", "Habanero", "GhostPepper", "CarolinaReaper", "Wasabi", "Mustard", "Ginger", "Cinnamon", "Desert", "Sahara", "DeathValley", "Summer", "Heatwave", "SteamRoom", "HotSpring", "ThermalVent", "Forge", "Kiln", "Smelter", "Blowtorch", "WeldingTorch", "SolderingIron", "Iron", "CurlingIron", "HairStraightener", "HairDryer", "Radiator", "SpaceHeater", "Fireplace", "Chimney", "ExhaustPipe", "Engine", "Muffler", "BrakeDisc", "Asphalt", "SandInSummer", "MetalInSun", "Lightning", "Star", "RedGiant", "Supernova", "Meteor", "ReentryHeat", "Friction", "Fever", "HotTub", "Jacuzzi", "HeatingPad", "ElectricBlanket", "HotStone", "Charcoal", "Coal", "Briquette", "Incense", "Sparkler", "Fireworks", "Exhaust", "Boiler", "WaterHeater", "GeyserWater", "Curry", "SpicyFood", "Sriracha", "Cayenne"},
    ["Hal-hal Berwarna Biru"] = {"Langit", "Laut", "Safir", "Jeans", "Bola Biru", "Lampu Biru", "Bunga Lavender", "Bunga Iris", "Blueberry", "Plum", "Anggur Biru", "Kupu-Kupu Biru", "Kolam Renang", "Air Laut", "Batu Safir", "Topaz Biru", "Tinta Biru", "Cat Biru", "Pena Biru", "Buku Biru", "Tas Biru", "Sepatu Biru", "Kaos Biru", "Kemeja Biru", "Celana Jeans", "Awan Biru", "Payung Biru", "Topi Biru", "Pita Biru", "Botol Biru", "Cangkir Biru", "Kertas Biru", "Pintu Biru", "Dinding Biru", "Bendera Biru", "Mobil Biru", "Motor Biru", "Sepeda Biru", "Superman Cape", "Police Uniform", "Batu Lapis Lazuli", "Batu Azurite", "Batu Hawk's Eye", "Batu Blue Tiger Eye", "Batu Blue Kyanite", "Batu Larimar", "Batu Blue Chalcedony", "Batu Blue Agate", "Batu Blue Calcite", "Batu Blue Fluorite", "Batu Blue Tourmaline", "Batu Indicolite", "Batu Blue Zircon", "Batu Blue Spinel", "Batu Tanzanite", "Batu Blue Diamond", "Batu Cobalt Blue Spinel", "Batu Cobalt Spinel", "Batu Blue Garnet", "Batu Color Change Sapphire", "Batu Parti Sapphire", "Batu Star Sapphire", "Batu Cabochon Sapphire", "Batu Faceted Sapphire", "Batu Unheated Sapphire", "Batu Heated Sapphire", "Batu Beryllium Sapphire", "Batu GIA Certified Sapphire", "Batu AGL Certified Sapphire", "Batu Lotus Certified", "Batu SSEF Certified", "Batu Gübelin Certified", "Batu GRS Certified", "Batu Gemmological Institute", "Batu Classic Burma", "Batu Classic Ceylon", "Batu Australian Sapphire", "Batu Montana Sapphire", "Batu Madagascar Sapphire", "Batu Chinese Sapphire", "Sapphire", "Ocean", "Sky", "Cobalt", "Denim", "Indigo", "Turquoise", "Lagoon", "Cyan", "Navy", "Azure", "Teal", "Aquamarine", "Cerulean", "Periwinkle", "Ultramarine", "BlueJay", "Bluebird", "Peacock", "Kingfisher", "BlueWhale", "BlueTang", "Marlin", "Shark", "Dolphin", "Jellyfish", "PoisonDartFrog", "BlueMorphoButterfly", "Hydrangea", "Bluebell", "Cornflower", "ForgetMeNot", "Iris", "Lavender", "LapisLazuli", "Topaz", "TurquoiseStone", "Ice", "Glacier", "Iceberg", "Water", "River", "Lake", "Waterfall", "Pool", "Raindrop", "Tear", "Earth", "Neptune", "Uranus", "BlueMoon", "BlueStar", "BlueFlame", "GasFlame", "BlueJeans", "PoliceUniform", "Scrubs", "BlueRibbon", "BluejayFeather", "BlueCrayon", "BlueMarker", "BlueInk", "BluePen", "Smurf", "Sonic", "Doraemon", "Stitch", "Genie", "CookieMonster", "AvatarNavi", "Megamind", "Mystique", "Beast", "Nightcrawler", "SupermanSuit", "CaptainAmericaShield", "SubZero", "BlueLightsaber", "TARDIS", "FacebookLogo", "TwitterBird", "LinkedInLogo", "TelegramLogo", "PayPalLogo", "DiscordLogo", "BluetoothIcon", "WiFiIcon", "BlueScreen", "Hyperlink", "BlueCheese", "BlueRaspberry", "CottonCandy", "Slushie", "Gatorade", "PepsiCan", "BlueHeron", "BluefinTuna"},
    ["Hal-hal Berwarna Hijau"] = {"Daun", "Rumput", "Pohon", "Kaktus", "Bayam", "Brokoli", "Timun", "Alpukat", "Kiwi", "Apel Hijau", "Anggur Hijau", "Semak", "Lumut", "Hutan", "Padi", "Zamrud", "Matcha", "Daun Teh", "Sawi Hijau", "Jeruk Nipis", "Batu Zamrud", "Cat Hijau", "Tinta Hijau", "Kaos Hijau", "Tas Hijau", "Sepatu Hijau", "Topi Hijau", "Bola Hijau", "Kertas Hijau", "Lampu Hijau", "Papan Tulis", "Trampolin", "Lapangan Bola", "Lapangan Golf", "Hutan Pinus", "Kebun Teh", "Sawah", "Daun Pisang", "Daun Pandan", "Selada", "Peridot Batu", "Epidote", "Prehnite", "Hiddenite", "Grossular Garnet Tsavorite", "Demantoid Garnet", "Uvarovite Garnet", "Heliodor Green", "Verdelite", "Uvite", "Dravite", "Elbaite Green", "Paraiba Green", "Chrome Tourmaline", "Chrome Diopside", "Fuchsite", "Mariposite", "Zoisite Green", "Aventurine", "Nephrite", "Jadeite", "Imperial Jade", "Feicui", "Mutton Fat Jade", "Lavender Jade", "Chicken Bone Jade", "Qinghai Jade", "Russian Jade", "New Zealand Jade", "Wyoming Jade", "British Columbia Jade", "Polar Jade", "Alaska Jade", "Guatemalan Jade", "Myanmar Jade", "California Jade", "Korea Jade", "Australia Jade", "Taiwan Jade", "Serpentine Jade", "Bowenite Jade", "Williamsite Jade", "Antigorite Jade", "Lizardite Jade", "Chrysotile Jade", "Emerald", "Leaf", "Lime", "Frog", "Moss", "Avocado", "Jade", "Clover", "Pistachio", "Grass", "Lawn", "Forest", "Jungle", "Tree", "Bush", "Shrub", "Fern", "Cactus", "Bamboo", "AloeVera", "Ivy", "Vine", "Seaweed", "Kelp", "Algae", "Broccoli", "Spinach", "Lettuce", "Kale", "Cabbage", "Cucumber", "Zucchini", "Celery", "Asparagus", "Peas", "GreenBeans", "GreenPepper", "Jalapeno", "BrusselsSprouts", "Artichoke", "Okra", "Edamame", "GreenApple", "GreenGrape", "Pear", "Honeydew", "WatermelonRind", "GreenTea", "Mint", "Basil", "Parsley", "Cilantro", "Oregano", "Rosemary", "Thyme", "Wasabi", "Guacamole", "Pesto", "Relish", "Pickle", "Olive", "Turtle", "Tortoise", "Crocodile", "Alligator", "Iguana", "Chameleon", "Gecko", "Snake", "Python", "TreeFrog", "Toad", "Caterpillar", "Grasshopper", "PrayingMantis", "Katydid", "Cricket", "GreenBeetle", "LunaMoth", "Hummingbird", "Parrot", "Parakeet", "Peacock", "MallardDuck", "Peridot", "Malachite", "Serpentine", "DollarBill", "Money", "TrafficLightGreen", "ExitSign", "Chalkboard", "Chalk", "PoolTable", "TennisBall", "GolfCourse", "SoccerField"},
    ["Hal-hal Berwarna Merah"] = {"Apel Merah", "Tomat", "Stroberi", "Cabai", "Mawar Merah", "Darah", "Lipstik Merah", "Bata Merah", "Lampu Merah", "Bendera Merah", "Ceri", "Delima", "Ruby", "Batu Ruby", "Cabai Rawit", "Semangka", "Kaos Merah", "Baju Merah", "Topi Merah", "Tas Merah", "Sepatu Merah", "Cat Merah", "Bola Merah", "Lampu Rem", "Lampu Stop", "Mobil Merah", "Ferrari Merah", "Kardinal", "Robin", "Bunga Poppy", "Tulip Merah", "Cranberry", "Raspberry", "Tomat Cherry", "Lobster", "Kepiting", "Udang Merah", "Kecap", "Sambal", "Saus Tomat", "Batu Carnelian", "Batu Red Jasper", "Batu Red Agate", "Batu Sardonyx", "Batu Red Garnet", "Batu Pyrope", "Batu Almandine", "Batu Spessartine", "Batu Hessonite", "Batu Mali Garnet", "Batu Color Change Garnet", "Batu Star Garnet", "Batu Cat's Eye Garnet", "Batu Demantoid Red", "Batu Red Zircon", "Batu Red Spinel", "Batu Mahenge Spinel", "Batu Jedi Spinel", "Batu Red Diamond", "Batu Red Beryl", "Batu Bixbite", "Batu Red Tourmaline", "Batu Rubellite", "Batu Red Sapphire", "Batu Padparadscha", "Batu Red Topaz", "Batu Red Fluorite", "Batu Red Obsidian", "Batu Mahogany Obsidian", "Batu Snowflake Obsidian", "Batu Rainbow Obsidian", "Batu Apache Tear", "Batu Tektite", "Batu Moldavite Red", "Batu Libyan Desert Glass", "Batu Darwin Glass", "Batu Irghizite", "Batu Indochinite", "Batu Philippinite", "Batu Georgiaite", "Rose", "Cherry", "Firetruck", "Strawberry", "StopSign", "Cardinal", "Tomato", "Crimson", "Poppy", "Blood", "Apple", "Watermelon", "Pomegranate", "RedPepper", "Chili", "Radish", "Beetroot", "Ladybug", "Crab", "Starfish", "Clownfish", "RedPanda", "Fox", "Flamingo", "ScarletMacaw", "Phoenix", "Lava", "Magma", "Fire", "Ember", "Mars", "RedGiant", "Brick", "Barn", "TelephoneBooth", "DoubleDeckerBus", "SantaSuit", "RudolphNose", "ValentineHeart", "RedCarpet", "BoxingGloves", "FireExtinguisher", "FireHydrant", "FirstAidCross", "TargetLogo", "YouTubeLogo", "NetflixLogo", "CocaColaCan", "Ketchup", "Sriracha", "Tabasco", "Marinara", "Salsa", "RedWine", "Hibiscus", "Tulip", "Carnation", "Poinsettia", "MapleLeaf", "AutumnLeaf", "Garnet", "Jasper", "Coral", "RedVelvet", "RedCrayon", "RedMarker", "RedBalloon", "RedRibbon", "RedCard", "CheckersPiece", "PokeBall", "MarioHat", "SpiderManSuit", "IronManArmor", "FlashSuit", "DeadpoolSuit", "Lightsaber", "Lasers", "StopLight", "BrakeLight", "TailLight", "ExitSign", "NoEntrySign", "AlertIcon", "ErrorMessage", "Sunburn", "Blush", "Lipstick", "NailPolish", "RedVelvetCake", "Twizzlers", "SwedishFish", "HotTamales", "RedOnion", "RedCabbage", "KidneyBean"},
    ["Hal-hal di Bandara"] = {"Pesawat", "Terminal", "Koper", "Paspor", "Tiket", "Boarding Pass", "Gate", "Bagasi", "X-Ray", "Imigrasi", "Bea Cukai", "Landasan Pacu", "Menara Kontrol", "Pilot", "Pramugari", "Ruang Tunggu", "Lounge", "Petugas Keamanan", "Troli Barang", "Papan Jadwal", "Garbarata", "Label Bagasi", "Peta Bandara", "Antrean Check-In", "Konter Check-In", "Duty Free", "Restoran Bandara", "Kafe Bandara", "ATM Bandara", "Money Changer", "Toilet Bandara", "Mushola Bandara", "Ruang VIP", "Baggage Claim", "Conveyor Belt", "Bus Bandara", "Taksi Bandara", "Parkir Bandara", "Hotel Bandara", "Ambulans Bandara", "Fire Truck Bandara", "Area Drop Off", "Curbside Check In", "Kiosk Self Check In", "Common Use Terminal Equipment", "Baggage Tag Printer", "Bag Drop", "Oversized Baggage Counter", "Fragile Luggage Counter", "Sports Equipment Counter", "Live Animal Counter", "Unaccompanied Minor Desk", "Special Assistance Counter", "Lost and Found Counter", "Airline Customer Service", "Ground Handling Team", "Aircraft Pushback", "Ground Power Unit", "Pre-Conditioned Air", "Potable Water Truck", "Lavatory Service Truck", "Fuel Truck", "Catering Truck", "Baggage Cart", "Baggage Tug", "Aircraft Steps", "Passenger Boarding Bridge", "Jetway", "Loading Bridge", "Aerobridge", "Passenger Stair Truck", "Ground Transportation Center", "Taxi Dispatch", "Rideshare Zone", "Shuttle Bus", "Airport Train", "People Mover", "Automated Transit", "Sterile Area", "Sterile Zone", "Secure Zone", "International Zone", "Domestic Zone", "Restricted Area", "Aircraft Movement Area", "Maneuvering Area", "Movement Area", "Runway", "Passport", "BoardingPass", "Luggage", "Customs", "Hangar", "Radar", "Tarmac", "Airplane", "Jet", "CoPilot", "FlightAttendant", "Crew", "Passenger", "Traveler", "Ticket", "Itinerary", "CheckIn", "BaggageClaim", "Carousel", "ConveyorBelt", "Suitcase", "CarryOn", "Backpack", "DuffelBag", "LuggageTag", "Scale", "Security", "TSA", "MetalDetector", "XRayMachine", "BodyScanner", "Tray", "IDCard", "Visa", "Immigration", "BorderControl", "Stamps", "DutyFree", "VIP", "BoardingGroup", "JetBridge", "Stairs", "ShuttleBus", "Tram", "ControlTower", "AirTrafficController", "Windsock", "Beacon", "LandingGear", "Wing", "Engine", "Cockpit", "Cabin", "OverheadBin", "Seatbelt", "LifeVest", "OxygenMask", "TrayTable", "WindowShade", "Aisle", "EmergencyExit", "FuelTruck", "BaggageCart", "TowTractor", "DeIcer", "LostAndFound", "InformationDesk", "CurrencyExchange", "ATM", "Restroom", "ChargingStation", "WiFi", "FlightBoard", "DepartureScreen", "ArrivalScreen", "Delay", "Cancellation", "Layover", "ConnectingFlight", "CustomsForm", "Declaration", "SnifferDog", "SecurityGuard", "Police", "FirstAid", "Wheelchair", "Stroller", "Cafe", "Newsstand", "Bookstore", "SouvenirShop", "GiftShop", "VendingMachine", "DrinkingFountain"},
    ["Hal-hal di Pantai"] = {"Pasir", "Ombak", "Laut", "Matahari", "Payung Pantai", "Kursi Pantai", "Handuk Pantai", "Kacamata Hitam", "Tabir Surya", "Bola Pantai", "Kerang", "Batu Karang", "Pohon Kelapa", "Kepiting", "Bintang Laut", "Ubur-Ubur", "Ikan", "Terumbu Karang", "Kapal Nelayan", "Perahu", "Pelampung", "Tikar Pantai", "Sandal Pantai", "Topi Pantai", "Baju Renang", "Snorkel", "Fin Renang", "Papan Selancar", "Jet Ski", "Banana Boat", "Mercusuar", "Dermaga", "Warung Pantai", "Es Kelapa", "Air Kelapa", "Ikan Bakar", "Kapal Pesiar", "Burung Camar", "Penyu", "Lumba-Lumba", "Spot Surfing", "Break Surfing", "Point Break", "Beach Break", "Reef Break", "River Mouth Break", "Swell", "Ground Swell", "Wind Swell", "Wave Period", "Wave Frequency", "Wave Height", "Wave Face", "Wave Lip", "Wave Barrel", "Tube Ride", "Wave Pipeline", "Backdoor", "Off The Wall", "Sunset Beach", "Jaws Peahi", "Nazare", "Praia do Norte", "Puerto Escondido", "Superbank", "Gold Coast", "Bells Beach", "Snapper Rocks", "Kirra", "Burleigh Heads", "Coolangatta", "Noosa Heads", "Margaret River", "The Box", "Shipstern Bluff", "Banzai Pipeline", "Rocky Point", "Log Cabins", "Velzyland", "Haleiwa", "Waimea Bay", "Shark Cove", "Kawela Bay", "Turtle Bay", "Kuilima", "Sunset", "Laniakea", "Chun's Reef", "Leftovers", "Laniakea Lefts", "Sand", "Surfboard", "Towel", "Sunscreen", "Umbrella", "Seashell", "Wave", "Cooler", "FlipFlops", "Lifeguard", "Ocean", "Sea", "Water", "Tide", "Shore", "Coast", "Dune", "Sandcastle", "Bucket", "Shovel", "Spade", "Rake", "Driftwood", "Seaweed", "Kelp", "Crab", "HermitCrab", "Seagull", "Pelican", "Starfish", "Jellyfish", "Coral", "Pebble", "Rock", "TidePool", "Pier", "Boardwalk", "Dock", "Lighthouse", "LifeguardTower", "LifePreserver", "Whistle", "Binoculars", "BeachChair", "Lounger", "Hammock", "Cabana", "Tent", "Blanket", "Mat", "BeachBall", "Frisbee", "Volleyball", "Net", "PaddleBall", "Kite", "Mask", "Fins", "Flippers", "Goggles", "Swimsuit", "Bikini", "Trunks", "RashGuard", "SunHat", "Visor", "Sunglasses", "Sunblock", "AloeVera", "LipBalm", "WaterBottle", "Ice", "Soda", "Snacks", "PicnicBasket", "Sandwiches", "Fruit", "Watermelon", "IceCream", "Popsicle", "Radio", "BluetoothSpeaker", "Book", "Magazine", "Camera", "Phone", "WaterproofPouch", "Sandals", "Barefoot", "Sunburn", "Tan", "Breeze", "Horizon", "Sunrise", "Bonfire", "Marshmallows", "Boat"},
    ["Hal-hal di Restoran"] = {"Menu", "Pelayan", "Meja Makan", "Kursi", "Piring", "Sendok", "Garpu", "Gelas", "Serbet", "Kasir", "Dapur", "Koki", "Makanan", "Minuman", "Nampan", "Struk", "Botol Saus", "Lada", "Garam", "Tusuk Gigi", "Buku Menu", "Ruang Makan", "Antrean", "Pesanan", "Cangkir", "Peralatan Makan", "Meja Kasir", "Lampu Restoran", "Dekorasi Restoran", "Musik Restoran", "Waiter", "Waitress", "Chef", "Sous Chef", "Manajer Restoran", "Reservasi", "Meja Reservasi", "Bill", "Tip", "Doggy Bag", "Take Away", "Delivery", "Drive Through", "Prix Fixe Menu", "Tasting Menu", "Omakase Menu", "Chef's Table", "Bar Seating", "Counter Seating", "Patio Seating", "Garden Seating", "Private Dining Room", "Semi-Private Booth", "Banquet Room", "Event Space", "Cocktail Lounge", "Wine Cellar", "Sake Selection", "Cocktail Menu", "Mocktail Menu", "Beverage Pairing", "Food Pairing", "Cheese Course", "Charcuterie Course", "Amuse Bouche", "Bread Service", "Appetizer", "Entree", "Main Course", "Side Dish", "Dessert Course", "Petit Fours", "Mignardises", "Pre-Dessert", "Intermezzo Sorbet", "Palate Cleanser", "Cheese Board", "Fruit Plate", "Chocolate Truffle", "Madeleine", "Financier Small", "Canele Small", "Macaron Petit", "Eclair Petit", "Profiterole Petit", "Cookie Mignardise", "Candy Mignardise", "Nougat Mignardise", "Table", "Plate", "Napkin", "Fork", "Booth", "Spoon", "Glass", "Knife", "Chopsticks", "Server", "Host", "Hostess", "Cook", "Busboy", "Manager", "Bartender", "Sommelier", "Kitchen", "DiningRoom", "Patio", "Bar", "Counter", "Stool", "Chair", "HighChair", "BoosterSeat", "Tablecloth", "Placemat", "Coaster", "SaltShaker", "PepperShaker", "SugarPacket", "KetchupBottle", "Mustard", "HotSauce", "SoySauce", "OliveOil", "Vinegar", "BreadBasket", "Butter", "WaterPitcher", "WineGlass", "Mug", "Cup", "Saucer", "Straw", "Tray", "MainCourse", "SideDish", "Dessert", "Beverage", "Specials", "WineList", "KidsMenu", "Reservation", "Waitlist", "Pagers", "Receipt", "Check", "Gratuity", "CreditCard", "Cash", "Mint", "Toothpick", "WetWipe", "TakeoutBox", "DoggyBag", "PaperBag", "PlasticFork", "Condiments", "Candle", "Centerpiece", "Vase", "Sign", "Restroom", "Washroom", "HandDryer", "SoapDispenser", "Mirror", "CashRegister", "POS", "OrderPad", "Pen", "Apron", "Uniform", "NameTag", "HealthGrade", "ExitSign", "FireExtinguisher", "Music", "Lighting", "Chandelier"},
    ["Hari Raya dan Perayaan"] = {"Idulfitri", "Iduladha", "Natal", "Tahun Baru", "Imlek", "Waisak", "Nyepi", "Ramadan", "Paskah", "Halloween", "Valentine", "Ulang Tahun", "Pernikahan", "Wisuda", "Hari Ibu", "Hari Ayah", "Hari Guru", "Hari Anak", "Kemerdekaan", "Tahun Baru Islam", "Cap Go Meh", "Festival Lentera", "Diwali", "Hanukkah", "Thanksgiving", "St Patricks Day", "Hari Kartini", "Hari Sumpah Pemuda", "Hari Pahlawan", "Hari Pendidikan", "Hari Buruh", "Hari Lingkungan Hidup", "Hari Bumi", "Hari Jadi Kota", "Kenduri", "Syukuran", "Akikah", "Khitanan", "Perayaan Panen", "Eid al Fitr", "Eid al Adha", "Maulid Nabi", "Isra Miraj", "Nuzulul Quran", "Lailatul Qadr", "Hari Arafah", "Hari Tasyriq", "Muharram", "Ashura", "Zulhijjah", "Rajab", "Sya'ban", "Ramadan Kareem", "Lebaran Topat", "Lebaran Ketupat", "Hari Raya Kuih", "Eid Celebration", "Malam Takbiran", "Takbiran Keliling", "Pawai Obor", "Karnaval Kemerdekaan", "Pawai Budaya", "Festival Kuliner", "Festival Musik", "Festival Film", "Festival Wayang", "Festival Batik", "Festival Songket", "Festival Tenun", "Festival Seni", "Festival Keraton", "Festival Panen", "Pesta Rakyat", "Pasar Malam", "Pameran Budaya", "Expo", "World Expo", "Asian Games", "SEA Games", "Olimpiade", "Paralimpiade", "Universiade", "Commonwealth Games", "Asian Winter Games", "Youth Olympics", "Deaflympics", "Special Olympics", "Christmas", "Holi", "NewYear", "Eid", "Easter", "Carnival", "ValentinesDay", "StPatricksDay", "MothersDay", "FathersDay", "IndependenceDay", "RepublicDay", "LaborDay", "MemorialDay", "VeteransDay", "ColumbusDay", "MLKDay", "Juneteenth", "PresidentsDay", "EarthDay", "AprilFoolsDay", "NewYearsEve", "ChristmasEve", "GoodFriday", "PalmSunday", "AshWednesday", "Lent", "Advent", "Pentecost", "AscensionDay", "EidAlFitr", "EidAlAdha", "Mawlid", "Passover", "RoshHashanah", "YomKippur", "Purim", "Sukkot", "Kwanzaa", "ChineseNewYear", "LunarNewYear", "MidAutumnFestival", "DragonBoatFestival", "LanternFestival", "SinglesDay", "Navratri", "DurgaPuja", "Dussehra", "GaneshChaturthi", "RakshaBandhan", "Janmashtami", "MahaShivaratri", "Pongal", "Onam", "Baisakhi", "Lohri", "MakarSankranti", "Ugadi", "GudiPadwa", "ChhathPuja", "KarvaChauth", "Oktoberfest", "MardiGras", "BastilleDay", "CincoDeMayo", "DayOfTheDead", "DiaDeLosMuertos", "BoxingDay", "GuyFawkesNight", "BonfireNight", "CanadaDay", "AustraliaDay", "AnzacDay", "WaitangiDay", "Songkran", "Vesak", "Obon", "GoldenWeek", "Tanabata", "Chuseok", "Seollal", "Birthday", "Anniversary", "Wedding", "Graduation", "BabyShower", "BridalShower", "Housewarming", "Retirement", "Prom", "Homecoming"},
    ["Hewan"] = {"Kucing", "Anjing", "Sapi", "Kerbau", "Kambing", "Domba", "Kuda", "Gajah", "Singa", "Harimau", "Macan", "Beruang", "Panda", "Serigala", "Rubah", "Zebra", "Jerapah", "Badak", "Rusa", "Kanguru", "Koala", "Monyet", "Gorila", "Orangutan", "Kelinci", "Buaya", "Katak", "Ular", "Unta", "Cendrawasih", "Kasuari", "Landak", "Tupai", "Komodo", "Citah", "Kuda Nil", "Babi", "Ayam", "Bebek", "Angsa", "Kura-Kura", "Penyu", "Lumba-Lumba", "Paus", "Hiu", "Pari", "Gurita", "Ubur-Ubur", "Kelelawar", "Musang", "Binturong", "Trenggiling", "Tapir Asia", "Tapir Amerika", "Tapir Baird", "Tapir Gunung", "Linsang", "Luwak", "Musang Binturong", "Musang Akar", "Musang Besar", "Musang Merah", "Kucing Hutan", "Kucing Pasir", "Kucing Batu", "Kucing Pallas", "Serval", "Caracal", "Ocelot", "Margay", "Oncilla", "Kucing Merah Kalimantan", "Macan Dahan", "Macan Dahan Borneo", "Harimau Sumatra", "Harimau Jawa", "Harimau Bali", "Singa Asia", "Cheetah Afrika", "Cheetah Asia", "Gepard", "Anjing Liar Afrika", "Anjing Dingo", "Anjing Dhole", "Dingo Australia", "Serigala Merah", "Serigala Laut", "Panda Merah", "Panda Raksasa", "Panda Merah", "Beruang Madu", "Beruang Hitam Asia", "Beruang Hitam Amerika", "Beruang Kutub", "Beruang Grizzly", "Beruang Cokelat", "Beruang Matahari", "Beruang Andean", "Beruang Panda", "Lion", "Tiger", "Elephant", "Wolf", "Bear", "Horse", "Giraffe", "Fox", "Deer", "Cheetah", "Leopard", "Jaguar", "Panther", "Cougar", "Lynx", "Hyena", "Jackal", "Coyote", "Bison", "Buffalo", "Moose", "Elk", "Reindeer", "Caribou", "Antelope", "Gazelle", "Impala", "Wildebeest", "Rhino", "Hippo", "Camel", "Llama", "Alpaca", "Donkey", "Mule", "Cow", "Bull", "Ox", "Sheep", "Goat", "Pig", "Boar", "Rabbit", "Hare", "Squirrel", "Chipmunk", "Beaver", "Otter", "Badger", "Weasel", "Ferret", "Mink", "Skunk", "Raccoon", "Opossum", "Hedgehog", "Porcupine", "Armadillo", "Sloth", "Anteater", "Kangaroo", "Wallaby", "Wombat", "Platypus", "Echidna", "Monkey", "Chimpanzee", "Gorilla", "Baboon", "Lemur", "Meerkat", "Mongoose", "Seal", "SeaLion", "Walrus", "Whale", "Dolphin", "Porpoise", "Manatee", "Bat", "Mole", "Shrew", "Mouse", "Rat", "Hamster", "Gerbil", "GuineaPig", "Chinchilla", "Capybara", "Tapir", "Okapi", "Chameleon", "Iguana", "Gecko", "Crocodile", "Alligator", "Tortoise"},
    ["Ibu Kota Negara"] = {"Jakarta", "Tokyo", "Seoul", "Beijing", "Bangkok", "Singapura", "Kuala Lumpur", "Manila", "Hanoi", "Phnom Penh", "Vientiane", "Naypyidaw", "Dhaka", "New Delhi", "Islamabad", "Kabul", "Kathmandu", "Colombo", "Thimphu", "Male", "London", "Paris", "Berlin", "Roma", "Madrid", "Lisbon", "Amsterdam", "Brussels", "Vienna", "Bern", "Stockholm", "Oslo", "Copenhagen", "Helsinki", "Athena", "Ankara", "Moskow", "Kyiv", "Warsaw", "Praha", "Budapest", "Bucharest", "Washington DC", "Ottawa", "Mexico City", "Brasilia", "Buenos Aires", "Lima", "Bogota", "Santiago", "Canberra", "Wellington", "Kairo", "Pretoria", "Nairobi", "Lagos", "Addis Ababa", "Riyadh", "Doha", "Abu Dhabi", "Teheran", "Baghdad", "Amman", "Kigali", "Kampala", "Dar es Salaam", "Dodoma", "Maputo", "Lusaka", "Harare", "Lilongwe", "Blantyre", "Luanda", "Kinshasa", "Brazzaville", "Libreville", "Yaounde", "Abuja", "Accra", "Dakar", "Bamako", "Ouagadougou", "Niamey", "Ndjamena", "Bangui", "Khartoum", "Juba", "Mogadishu", "Djibouti", "Asmara", "Monrovia", "Freetown", "Conakry", "Bissau", "Banjul", "Praia", "Malabo", "Sao Tome", "Maseru", "Mbabane", "Gaborone", "Windhoek", "Antananarivo", "Port Louis", "Moroni", "Victoria", "Lome", "Cotonou", "Porto-Novo", "Niamey", "Ndjamena", "Bangui", "Delhi", "Rome", "Washington", "Moscow", "BuenosAires", "Cairo", "Algiers", "Rabat", "Tunis", "Tripoli", "AddisAbaba", "Athens", "Dublin", "Luxembourg", "Prague", "Sofia", "Belgrade", "Zagreb", "Ljubljana", "Bratislava", "Sarajevo", "Podgorica", "Skopje", "Tirana", "Chisinau", "Kiev", "Minsk", "Vilnius", "Riga", "Tallinn", "Reykjavik", "Tehran", "AbuDhabi", "KuwaitCity", "Muscat", "Manama", "Beirut", "Damascus", "Jerusalem"},
    ["Isi Tas Ransel"] = {"Buku Tulis", "Pensil", "Pulpen", "Penghapus", "Penggaris", "Laptop", "Charger", "Botol Minum", "Dompet", "Kunci", "Earphone", "Powerbank", "Spidol", "Tisu", "Kacamata", "Kalkulator", "Rautan", "Headset", "Binder", "Buku Catatan", "Correction Tape", "Hand Sanitizer", "Buku Pelajaran", "Payung Lipat", "Kotak Makan", "Jaket Lipat", "Baju Ganti", "Map Dokumen", "Isi Stapler", "Buku Gambar", "Gunting Kertas", "Stabilo", "Flashdisk", "Mouse", "Obat", "Plester", "Pembalut", "Permen", "Snack", "Dompet Koin", "Kartu", "KTP", "SIM", "ATM", "Foto", "Buku Agenda", "Sticky Notes", "Agenda Harian", "Planner", "Bullet Journal", "Sticky Note", "Washi Tape", "Klip Kertas Lucu", "Pembatas Buku", "Highlighter Set", "Pulpen Tinta Gel", "Pulpen Pastel", "Pensil Mekanik", "Isi Pensil 0.3", "Isi Pensil 0.5", "Compass Set", "Set Penggaris", "Protractor", "Calculator Scientific", "Dictionary Mini", "Phrasebook", "Peta Lipat", "Panduan Wisata", "Novel", "Manga", "Komik", "E-Reader Kindle", "iPad", "Stylus Pen", "Keyboard Portable", "Mouse Portable", "Stand Laptop Portable", "Hub USB", "SD Card Reader", "Card Case", "Badge Holder", "Lanyard", "Dompet Kartu", "Wallet Slim", "Coin Pouch", "Lip Balm", "Sunscreen Mini", "Deodoran Mini", "Parfum Mini", "Wet Tissue", "Mask", "Earplug", "Eye Mask", "Bantal Leher Travel", "Selimut Travel", "Notebook", "Pencil", "WaterBottle", "Book", "Wallet", "Keys", "Umbrella", "Calculator", "Pen", "Eraser", "Sharpener", "Ruler", "Highlighter", "Marker", "Folder", "Homework", "Textbook", "Tablet", "Headphones", "Earbuds", "Cable", "USBDrive", "Lunchbox", "Apple", "Banana", "GranolaBar", "Chips", "Sandwich", "Thermos", "Tissues", "WetWipes", "HandSanitizer", "LipBalm", "Lotion", "Sunscreen", "Sunglasses", "Glasses", "GlassesCase", "Hat", "Cap", "Beanie", "Gloves", "Scarf", "Jacket", "Sweater", "ExtraSocks", "Deodorant", "Perfume", "Hairbrush", "Comb", "HairTie", "Mirror", "BandAid", "FirstAidKit", "PainReliever", "Inhaler", "IDCard", "StudentID", "Passport", "Cash", "Coins", "CreditCard", "BusPass", "TrainTicket", "NotebookPaper", "StickyNotes", "IndexCards", "Diary", "Sketchbook", "Crayons", "ColoredPencils", "Scissors", "GlueStick", "Tape", "Stapler", "PaperClips", "Flashlight", "Whistle", "Compass", "Map", "MultiTool", "Lock", "Watch", "Phone", "Case", "ScreenCleaner", "MicrofiberCloth", "Bookmarker", "Gum", "Mints", "Candy", "TrashBag", "ToteBag"},
    ["Item Minecraft"] = {"Diamond", "Emerald", "Gold Ingot", "Iron Ingot", "Netherite", "Redstone", "Obsidian", "Crafting Table", "Furnace", "Chest", "Bed", "Torch", "Sword", "Pickaxe", "Axe", "Shovel", "Hoe", "Bow", "Arrow", "Shield", "Armor", "Helmet", "Bucket", "Water Bucket", "Lava Bucket", "Ender Pearl", "Eye of Ender", "Blaze Rod", "Nether Star", "Beacon", "Enchanted Golden Apple", "Golden Apple", "Compass", "Clock", "Anvil", "Brewing Stand", "Potion", "Book", "Enchanting Table", "TNT", "Piston", "Sticky Piston", "Lever", "Button", "Pressure Plate", "Repeater", "Comparator", "Hopper", "Dropper", "Dispenser", "Saddle", "Lead", "Name Tag", "Copper Ingot", "Deepslate", "Calcite", "Dripstone", "Amethyst Shard", "Spyglass", "Bundle", "Candle", "Powder Snow Bucket", "Axolotl Bucket", "Glow Ink Sac", "Glow Item Frame", "Glow Sign", "Lightning Rod", "Dripstone Block", "Pointed Dripstone", "Sculk Block", "Sculk Vein", "Sculk Sensor", "Sculk Shrieker", "Sculk Catalyst", "Froglight", "Mangrove Log", "Mud Block", "Packed Mud", "Mud Bricks", "Ancient Debris", "Lodestone", "Respawn Anchor", "Crying Obsidian", "Chiseled Nether Brick", "Blackstone", "Basalt", "Crimson Stem", "Warped Stem", "Nether Sprouts", "Weeping Vines", "Twisting Vines", "Hoglin", "Zoglin", "Piglin", "Piglin Brute", "Strider", "Enderman", "Endermite", "Shulker", "Elder Guardian", "Warden", "Allay", "Sniffer", "Camel", "Armadillo", "Creeper", "Elytra", "CraftingTable", "Crossbow", "Trident", "Mace", "Chestplate", "Leggings", "Boots", "TotemOfUndying", "GoldenApple", "EnchantedGoldenApple", "EnderPearl", "EyeOfEnder", "BlazeRod", "BlazePowder", "NetherStar", "FireworkRocket", "HeartOfTheSea", "NautilusShell", "Conduit", "ShulkerBox", "EnderChest", "Barrel", "BlastFurnace", "Smoker", "Grindstone", "SmithingTable", "EnchantingTable", "BrewingStand", "Cauldron", "Loom", "CartographyTable", "FletchingTable", "Stonecutter", "Composter", "Lectern", "Jukebox", "NoteBlock", "Bell", "Campfire", "Lantern", "SoulLantern", "Glowstone", "SeaLantern", "RedstoneLamp", "RedstoneTorch", "StickyPiston", "Observer", "PressurePlate", "TripwireHook", "Minecart", "Boat", "NameTag", "WaterBucket", "LavaBucket", "MilkBucket", "FlintAndSteel", "Shears", "FishingRod", "Brush", "BookAndQuill", "Map", "EmptyMap", "SplashPotion"},
    ["Jenis Ikan"] = {"Lele", "Nila", "Mas", "Gurame", "Tuna", "Salmon", "Hiu", "Pari", "Cupang", "Koi", "Sarden", "Kakap", "Bawal", "Patin", "Tongkol", "Guppy", "Belut", "Betta", "Oscar", "Cakalang", "Baronang", "Tenggiri", "Arwana", "Bandeng", "Kembung", "Mujair", "Louhan", "Kerapu", "Ikan Badut", "Ikan Mas Koki", "Discus", "Flowerhorn", "Piranha", "Arapaima", "Ikan Paus", "Ikan Pedang", "Ikan Layaran", "Ikan Terbang", "Ikan Lantern", "Ikan Nemo", "Ikan Dori", "Ikan Puffer", "Ikan Balon", "Ikan Sidat", "Ikan Gabus", "Ikan Sepat", "Ikan Mujair", "Ikan Trout", "Ikan Cod", "Ikan Makarel", "Ikan Sungai Belida", "Ikan Tapah", "Ikan Tapa", "Ikan Patin Siam", "Ikan Patin Pasupati", "Ikan Mas Mantap", "Ikan Mas Punten", "Ikan Mas Majalaya", "Ikan Mas Wildan", "Ikan Nila Gift", "Ikan Nila Nirwana", "Ikan Nila Gesit", "Ikan Lele Sangkuriang", "Ikan Lele Mutiara", "Ikan Lele Phyton", "Ikan Bawal Bintang", "Ikan Bawal Air Tawar", "Ikan Sidat Tropis", "Ikan Sidat Jawa", "Ikan Ringan", "Ikan Tambakan", "Ikan Tembakang", "Ikan Betok", "Ikan Papuyu", "Ikan Sepat Rawa", "Ikan Sepat Siam", "Ikan Gabus Haruan", "Ikan Toman", "Ikan Kutuk", "Ikan Nilem", "Ikan Lalawak", "Ikan Brek", "Ikan Semah", "Ikan Mahseer", "Ikan Kelah", "Ikan Temoleh", "Ikan Juaro", "Ikan Baung", "Ikan Lundu", "Ikan Sembilang", "Ikan Pari Air Tawar", "Ikan Pari Raksasa", "Ikan Pari Sungai", "Ikan Hiu Gergaji", "Ikan Hiu Martil", "Trout", "Cod", "Goldfish", "Catfish", "Mackerel", "Halibut", "Barracuda", "Shark", "Stingray", "MantaRay", "Eel", "MorayEel", "ElectricEel", "Clownfish", "Angelfish", "Molly", "Platy", "Swordtail", "Tetra", "NeonTetra", "Zebrafish", "Carp", "Minnow", "Perch", "Pike", "Walleye", "Bass", "LargemouthBass", "SmallmouthBass", "StripedBass", "Sunfish", "Bluegill", "Crappie", "Tilapia", "Sardine", "Anchovy", "Herring", "Sprat", "Haddock", "Pollock", "Hake", "Whiting", "Flounder", "Sole", "Plaice", "Turbot", "Snapper", "RedSnapper", "Grouper", "SeaBass", "MahiMahi", "Wahoo", "Marlin", "Swordfish", "Sailfish", "Bonito", "Skipjack", "Albacore", "BluefinTuna", "YellowfinTuna", "Pufferfish", "Blowfish", "Boxfish", "Porcupinefish", "Lionfish", "Scorpionfish", "Stonefish", "Anglerfish", "Lanternfish", "Viperfish", "Hatchetfish", "Oarfish", "Coelacanth", "Lungfish", "Sturgeon", "Paddlefish", "Gar", "Bowfin", "Arowana", "Cichlid", "Loach", "Pleco", "Corydoras", "Gourami", "SiameseFightingFish", "Parrotfish", "Wrasse", "Butterflyfish", "Surgeonfish", "BlueTang", "Seahorse", "Pipefish"},
    ["Jenis Pakaian"] = {"Kaos", "Kemeja", "Rok", "Jaket", "Hoodie", "Sweater", "Gaun", "Jas", "Rompi", "Blouse", "Dasi", "Sabuk", "Seragam", "Gamis", "Celana Jeans", "Sarung", "Blazer", "Mantel", "Celana Panjang", "Celana Pendek", "Celana Training", "Baju Tidur", "Polo Shirt", "Kaus Kaki", "Cardigan", "Baju Koko", "Tank Top", "Kaos Dalam", "Rok Mini", "Rok Maxi", "Dress", "Jumpsuit", "Overall", "Tunik", "Kaftan", "Abaya", "Kimono", "Hanbok", "Cheongsam", "Sari", "Toga", "Jas Hujan", "Pakaian Renang", "Baju Olahraga", "Seragam Sekolah", "Seragam Kerja", "Pakaian Adat", "Baju Kebaya", "Baju Hamil", "Baju Menyusui", "Baju Tidur Bayi", "Baju Onesie", "Romper Bayi", "Sleepsuit", "Baju Renang Anak", "Baju Pramuka", "Baju Palang Merah", "Baju TNI", "Baju Polisi", "Baju Pemadam", "Baju Dokter", "Baju Perawat", "Baju Lab", "Baju Farmasi", "Baju Chef", "Baju Montir", "Baju Pilot", "Baju Pramugari", "Baju Satpam", "Baju Kasir", "Baju Waiter", "Baju Barista", "Uniform Hotel", "Baju Olah Raga Renang", "Baju Triathlon", "Baju Selam Neoprene", "Wetsuit Surfing", "Rash Guard", "Baju Berkuda", "Baju Bela Diri", "Gi Judo", "Gi BJJ", "Gi Taekwondo", "Dobak", "Kimono Aikido", "Baju Tinju", "Baju MMA", "Baju Gulat", "Leotard Senam", "Tutu Ballet", "Baju Flamenco", "Baju Hiphop", "Baju Tari Tradisional", "Baju Kebaya Modern", "Baju Batik Tulis", "Baju Batik Cap", "Baju Batik Printing", "Baju Songket", "Shirt", "Trousers", "Jacket", "Shorts", "Coat", "Skirt", "Socks", "Jeans", "TShirt", "PoloShirt", "TankTop", "CropTop", "Pullover", "Vest", "Waistcoat", "Suit", "Tuxedo", "Overcoat", "TrenchCoat", "Raincoat", "Parka", "Windbreaker", "BomberJacket", "LeatherJacket", "DenimJacket", "PufferJacket", "Sweatshirt", "Tracksuit", "Joggers", "Leggings", "Sweatpants", "Chinos", "Khakis", "Slacks", "CargoPants", "Overalls", "Romper", "Gown", "Sundress", "MaxiDress", "MiniDress", "CocktailDress", "WeddingDress", "Kurta", "Lehenga", "Salwar", "Dhoti", "Lungi", "Kilt", "Poncho", "Shawl", "Scarf", "Wrap", "Cape", "Cloak", "Underwear", "Boxers", "Briefs", "Bra", "Lingerie", "Pajamas", "Nightgown", "Bathrobe", "Swimsuit", "Bikini", "Trunks", "Wetsuit", "Uniform", "Apron", "LabCoat", "Scrubs", "Jersey", "Leotard", "Tutu", "Corset", "Belt", "Tie", "BowTie", "Gloves", "Mittens", "Hat", "Cap", "Beanie", "Beret", "Fedora", "Turban", "Hijab", "Shoes", "Boots", "Sandals"},
    ["Karakter Anime"] = {"Naruto Uzumaki", "Monkey D. Luffy", "Son Goku", "Sasuke Uchiha", "Eren Yeager", "Light Yagami", "Gojo Satoru", "Tanjiro Kamado", "Levi Ackerman", "Itadori Yuji", "Killua Zoldyck", "Gon Freecss", "Edward Elric", "Megumi Fushiguro", "Natsuki Subaru", "Rudeus Greyrat", "Kakashi Hatake", "Roronoa Zoro", "Vegeta", "Mikasa Ackerman", "Nezuko Kamado", "L Lawliet", "Rem", "Emilia", "Saitama", "Sukuna", "Guts", "Elaina", "Ichigo Kurosaki", "Rukia Kuchiki", "Natsu Dragneel", "Erza Scarlet", "Gray Fullbuster", "Lucy Heartfilia", "Kirito", "Asuna", "Lelouch", "Spike Spiegel", "Edward Elric", "Roy Mustang", "Izuku Midoriya", "Katsuki Bakugo", "Shouto Todoroki", "All Might", "Rimuru Tempest", "Ainz Ooal Gown", "Kazuto Kirigaya", "Shirogane", "Ryomen Sukuna", "Tobirama Senju", "Hashirama Senju", "Minato Namikaze", "Obito Uchiha", "Madara Uchiha", "Kaguya Otsutsuki", "Pain Nagato", "Konan", "Kisame Hoshigaki", "Itachi Uchiha", "Deidara", "Tobi", "Hidan", "Kakuzu", "Zetsu", "Shanks", "Blackbeard", "Whitebeard", "Rayleigh", "Boa Hancock", "Law Trafalgar", "Kid Eustass", "Nami", "Robin", "Chopper", "Franky", "Brook", "Jinbe", "Yamato", "Carrot", "Nefertari Vivi", "Coby", "Smoker", "Kuzan", "Aokiji", "Sakazuki", "Akainu", "Borsalino", "Kizaru", "Fujitora", "Ryokugyu", "Sengoku", "Garp", "Dragon Monkey D", "Ivankov", "Crocodile", "Doflamingo", "Katakuri", "Kaido", "Big Mom", "Linlin Charlotte", "Goku", "Naruto", "Luffy", "Gojo", "Levi", "Tanjiro", "Killua", "Ichigo", "Gohan", "Piccolo", "Trunks", "Frieza", "Cell", "MajinBuu", "Broly", "Beerus", "Sasuke", "Sakura", "Kakashi", "Itachi", "Madara", "Obito", "Minato", "Jiraiya", "Tsunade", "Gaara", "Hinata", "Pain", "Zoro", "Usopp", "Sanji", "Ace", "Law", "Megumi", "Nobara", "Yuji", "Toji", "Yuta", "Maki", "Nezuko", "Zenitsu", "Inosuke", "Rengoku", "Giyu", "Shinobu", "Tengen", "Muichiro", "Muzan", "Akaza", "Gon", "Kurapika", "Leorio", "Hisoka", "Chrollo", "Meruem", "Eren", "Mikasa", "Armin", "Erwin", "Hange", "Reiner", "Zeke", "Light", "L", "Ryuk", "Misa", "Near", "Mello", "EdwardElric", "AlphonseElric", "RoyMustang", "SpikeSpiegel", "FayeValentine", "JetBlack", "Shinji", "Asuka", "Rei", "Deku", "Bakugo", "Todoroki", "AllMight", "Shigaraki", "Dabi", "Asta", "Yuno", "Yami", "SungJinWoo", "KenKaneki", "Griffith"},
    ["Karakter Kartun"] = {"SpongeBob SquarePants", "Patrick Star", "Squidward Tentacles", "Sandy Cheeks", "Mr. Krabs", "Plankton", "Doraemon", "Nobita", "Shizuka", "Giant", "Suneo", "Tom", "Jerry", "Upin", "Ipin", "Boboiboy", "Mickey Mouse", "Minnie Mouse", "Donald Duck", "Daisy Duck", "Goofy", "Pluto", "Bugs Bunny", "Daffy Duck", "Tweety", "Sylvester", "Scooby-Doo", "Shaggy", "Shin-chan", "Popeye", "Garfield", "Dexter", "Gopal", "Yaya", "Ying", "Fang", "Adu Du", "Probe", "Phineas", "Ferb", "Perry", "Finn", "Jake", "Ice King", "Mordecai", "Rigby", "Benson", "Pops", "Ash Ketchum", "Misty", "Brock", "Professor Oak", "Team Rocket", "Jessie", "James", "Meowth", "Gary Oak", "May", "Dawn", "Serena", "Cilan", "Clemont", "Bonnie", "Lillie", "Kiawe", "Mallow", "Lana", "Sophocles", "Zipp", "Hop", "Gloria", "Victor", "Nessa", "Bede", "Marnie", "Raihan", "Leon", "Sonia", "Magnus", "Keith", "Alain", "Mairin", "Alan", "Sawyer", "Tierno", "Shauna", "Trevor", "Korrina", "Grant", "Ramos", "Clemont", "Valerie", "Olympia", "Wulfric", "Diantha", "SpongeBob", "Scooby", "Bugs", "Mickey", "Homer", "Bart", "Lisa", "Stewie", "Peter", "Gumball", "Darwin", "Ben", "Gwen", "Kevin", "Patrick", "Squidward", "MrKrabs", "Sandy", "Velma", "Daphne", "Fred", "Daffy", "Porky", "RoadRunner", "Coyote", "Donald", "Minnie", "Daisy", "Timmy", "Cosmo", "Wanda", "Jimmy", "Carl", "Sheen", "Danny", "Sam", "Tucker", "Kim", "Ron", "Rufus", "Candace", "Doofenshmirtz", "Dipper", "Mabel", "Stan", "Soos", "Wendy", "Bill", "Aang", "Katara", "Sokka", "Toph", "Zuko", "Iroh", "Appa", "Momo", "Korra", "Bolin", "Mako", "Asami", "Rick", "Morty", "BoJack", "Archer", "Sterling", "Bob", "Tina", "Gene", "Louise", "Linda", "CharlieBrown", "Snoopy", "Linus", "Lucy", "Woodstock", "PinkPanther", "Inspector", "Flintstone", "Barney", "George", "Jetson", "Astro"},
    ["Karakter Permainan Video"] = {"Mario", "Luigi", "Princess Peach", "Bowser", "Link", "Zelda", "Ganondorf", "Sonic", "Tails", "Knuckles", "Pikachu", "Ash", "Kratos", "Master Chief", "CJ", "Trevor", "Michael", "Franklin", "Arthur Morgan", "John Marston", "Cloud Strife", "Sephiroth", "Tifa Lockhart", "Aerith", "Solid Snake", "Lara Croft", "Jill Valentine", "Leon Kennedy", "Chris Redfield", "Sub-Zero", "Scorpion", "Ryu", "Ken", "Chun-Li", "Mega Man", "Pac-Man", "Kirby", "Yoshi", "Samus", "Steve", "Creeper", "Herobrine", "Geralt", "Ezio", "Altair", "Nathan Drake", "Joel", "Ellie", "Aloy", "Jin Sakai", "Niko Bellic", "Luis Lopez", "Johnny Klebitz", "Claude Speed", "Tommy Vercetti", "Victor Vance", "Huang Lee", "Toni Cipriani", "Carl Johnson", "Sweet Johnson", "Big Smoke", "Ryder", "OG Loc", "Caesar Vialpando", "The Truth", "Zero", "Woozie", "Mike Toreno", "T-Bone Mendez", "Jizzy", "Madd Dogg", "Ken Rosenberg", "Lance Vance", "Ricardo Diaz", "Avery Carrington", "Love Fist", "Phil Cassidy", "Umberto Robina", "Auntie Poulet", "Bryan Forbes", "Mercedes Cortez", "Juan Garcia Cortez", "Sonny Forelli", "Lazlow", "Cris Formage", "Fernando Martinez", "Billy Grey", "Brian Jeremy", "Jim Fitzgerald", "Clay Simons", "Terry Thorpe", "Ray Boccino", "Dwayne Forge", "Manny Escuela", "Bernie Crane", "Florian Cravic", "Vlad Glebov", "Mikhail Faustin", "Dimitri Rascalov", "Roman Bellic", "MasterChief", "LaraCroft", "PacMan", "Peach", "Toad", "Wario", "Waluigi", "DonkeyKong", "DiddyKong", "MetaKnight", "KingDedede", "FoxMcCloud", "Falco", "CaptainFalcon", "Ness", "Lucas", "Marth", "Ike", "Roy", "Cloud", "Tifa", "Sora", "Riku", "Kairi", "SolidSnake", "BigBoss", "Raiden", "Dante", "Vergil", "Nero", "LeonKennedy", "JillValentine", "ChrisRedfield", "AlbertWesker", "Nemesis", "Ciri", "Yennefer", "ArthurMorgan", "JohnMarston", "TommyVercetti", "NikoBellic", "TrevorPhilips", "FranklinClinton", "MichaelDeSanta", "NathanDrake", "JinSakai", "Ratchet", "Clank", "Jak", "Daxter", "SlyCooper", "CrashBandicoot", "Spyro", "Rayman", "MegaMan", "ChunLi", "Guile", "Akuma", "SubZero", "LiuKang", "RaidenMK", "JohnnyCage", "DoomSlayer", "GordonFreeman", "AlyxVance", "Chell", "GLaDOS", "Tracer", "Mercy", "Genji", "Reaper", "DVa", "Sans", "Papyrus", "Frisk", "Cuphead", "Mugman"},
    ["Kartun dan Acara TV"] = {"SpongeBob SquarePants", "Doraemon", "Tom and Jerry", "Upin dan Ipin", "Boboiboy", "Naruto", "Dragon Ball Z", "One Piece", "Avatar The Last Airbender", "Adventure Time", "Regular Show", "Gravity Falls", "Steven Universe", "The Amazing World of Gumball", "Teen Titans", "Ben 10", "Powerpuff Girls", "Dexters Laboratory", "Phineas and Ferb", "Kim Possible", "We Bare Bears", "Clarence", "Uncle Grandpa", "OK K.O.", "Rick and Morty", "Shaun the Sheep", "Peppa Pig", "Dora the Explorer", "Bluey", "Paw Patrol", "Frozen", "Toy Story", "Cars", "Finding Nemo", "The Lion King", "Larva", "Pororo", "Pingu", "Kiko", "Oggy and the Cockroaches", "Scooby-Doo", "Shin-chan", "Ninja Hattori", "Masha and the Bear", "Cocomelon", "Little Baby Bum", "Super Simple Songs", "Blippi", "Ms Rachel", "Hi-5", "Hi-5 Australia", "Bananas in Pyjamas", "Fireman Sam", "Bob the Builder", "Postman Pat", "Thomas the Tank Engine", "Balamory", "Raven's Home", "Good Luck Charlie", "Lizzie McGuire", "Hannah Montana", "Wizards of Waverly Place", "That's So Raven", "Even Stevens", "Phil of the Future", "American Dragon", "Lilo and Stitch The Series", "The Proud Family", "My Life as a Teenage Robot", "Fairly OddParents", "Danny Phantom", "Invader Zim", "Hey Arnold", "As Told by Ginger", "Rocket Power", "Rugrats", "All Grown Up", "Wild Thornberrys", "Angry Beavers", "Cat Dog", "Hey Dude", "Clarissa Explains It All", "Kenan and Kel", "All That", "The Amanda Show", "Drake and Josh", "Zoey 101", "iCarly", "Sam and Cat", "Victorious", "Tori Vega", "Avatar", "StrangerThings", "Simpsons", "AdventureTime", "Sherlock", "RickAndMorty", "GravityFalls", "BreakingBad", "Dexter", "Ben10", "SpongeBobSquarePants", "TomAndJerry", "LooneyTunes", "ScoobyDoo", "TheFlintstones", "TheJetsons", "HeyArnold", "FairlyOddParents", "DannyPhantom", "JimmyNeutron", "KimPossible", "PhineasAndFerb", "RegularShow", "AmazingWorldOfGumball", "StevenUniverse", "TeenTitans", "YoungJustice", "JusticeLeague", "BatmanAnimatedSeries", "XMenAnimatedSeries", "SpiderManAnimatedSeries", "Pokemon", "DragonBallZ", "OnePiece", "AttackOnTitan", "DeathNote", "DemonSlayer", "JujutsuKaisen", "MyHeroAcademia", "Friends", "TheOffice", "ParksAndRecreation", "BrooklynNineNine", "HowIMetYourMother", "BigBangTheory", "Seinfeld", "ModernFamily", "GameOfThrones", "TheWalkingDead", "Lost", "TheXFiles", "TwinPeaks", "BlackMirror", "Westworld", "TheMandalorian", "TheBoys", "Invincible", "Arcane", "BoJackHorseman", "SouthPark", "FamilyGuy", "AmericanDad", "Futurama", "BobsBurgers", "Archer", "PeakyBlinders", "BetterCallSaul", "TheSopranos", "TheWire", "Fargo", "TrueDetective", "House", "GreysAnatomy", "Suits", "Supernatural", "DoctorWho", "TopGear", "MythBusters", "PlanetEarth", "PeppaPig", "PAWPatrol", "DoraTheExplorer", "PokemonJourneys", "MiraculousLadybug", "WinxClub", "PowerpuffGirls", "DextersLaboratory", "CourageTheCowardlyDog"},
    ["Kegiatan di Dalam Ruangan"] = {"Membaca Buku", "Menonton Film", "Bermain Game", "Memasak", "Belajar", "Menulis", "Melukis", "Tidur", "Menonton TV", "Menggambar", "Menjahit", "Menyanyi", "Meditasi", "Menata Buku", "Beres-Beres Kamar", "Mendengarkan Musik", "Mengerjakan PR", "Merapikan Meja", "Menyapu Lantai", "Mengepel Lantai", "Mencuci Piring", "Bermain Catur", "Bermain Piano", "Bermain Gitar", "Menonton Anime", "Berbincang", "Olahraga Indoor", "Yoga", "Push Up", "Sit Up", "Main Kartu", "Main Monopoli", "Puzzle", "Origami", "Merajut", "Menyulam", "Fotografi Indoor", "Makeup", "Skincare", "Mandi", "Masak Kue", "Dekorasi Rumah", "Berkebun Indoor", "Merakit Furnitur", "Memperbaiki Elektronik", "Memperbaiki Jam", "Koleksi Perangko", "Koleksi Koin Kuno", "Koleksi Action Figure", "Koleksi Lego", "Membangun Model Kit", "Merakit Gundam", "Merakit Scale Model", "Diorama", "Terrarium Building", "Aquascape", "Memelihara Ikan Hias", "Memelihara Hamster", "Memelihara Kelinci", "Memelihara Burung", "Memelihara Kura-Kura", "Memelihara Reptil", "Brewing Kopi", "Roasting Kopi", "Cupping Kopi", "Fermentasi Makanan", "Membuat Kimchi", "Membuat Yogurt", "Membuat Roti Sourdough", "Membuat Keju", "Membuat Cokelat", "Candy Making", "Soap Making", "Candle Making", "Resin Art", "Epoxy Art", "Pour Painting", "Fluid Art", "Dot Painting", "String Art", "Diamond Painting", "Embroidery", "Cross Stitch", "Needle Felting", "Chess", "Reading", "Cooking", "Gaming", "Painting", "Puzzles", "Baking", "BoardGames", "Drawing", "Sketching", "Coloring", "Calligraphy", "Knitting", "Crocheting", "Sewing", "Quilting", "Weaving", "Pottery", "Sculpting", "ModelBuilding", "LegoBuilding", "CardGames", "Poker", "Solitaire", "Uno", "Monopoly", "Scrabble", "Checkers", "Dominoes", "Mahjong", "Crossword", "Sudoku", "WordSearch", "Trivia", "Charades", "Pictionary", "Karaoke", "Dancing", "Singing", "PlayingGuitar", "PlayingPiano", "ListeningToMusic", "WatchingMovies", "BingeWatching", "WatchingTV", "PodcastListening", "Audiobooks", "Meditation", "Stretching", "Pilates", "HomeWorkout", "Weightlifting", "Treadmill", "StationaryBike", "JumpRope", "IndoorSwimming", "Bowling", "Billiards", "Pool", "Snooker", "TableTennis", "PingPong", "Darts", "Foosball", "AirHockey", "ArcadeGames", "VideoGames", "VRGaming", "Streaming", "Coding", "Programming", "Blogging", "Journaling", "CreativeWriting", "Scrapbooking", "PhotoEditing", "VideoEditing", "LanguageLearning", "OnlineCourses", "Studying", "Researching", "Organizing", "Decluttering", "Cleaning", "Redecorating", "IndoorGardening", "PlantCare", "AquariumKeeping", "TerrariumMaking", "CoffeeBrewing", "TeaTasting", "Mixology", "IndoorCamping", "FortBuilding", "HideAndSeek", "IndoorBasketball"},
    ["Kegiatan di Luar Ruangan"] = {"Bersepeda", "Berlari", "Piknik", "Berkemah", "Memancing", "Bermain Bola", "Berenang", "Berkebun", "Jalan Santai", "Jogging", "Bermain Basket", "Bermain Voli", "Berfoto", "Bermain Sepak Bola", "Berjemur", "Lari Pagi", "Bermain Layang-Layang", "Bermain Bulu Tangkis", "Menjelajah Alam", "Berenang di Pantai", "Bermain Skateboard", "Berkeliling Kota", "Mendaki Gunung", "Mendaki Bukit", "Menyiram Tanaman", "BBQ", "Piknik", "Rafting", "Panjat Tebing", "Paralayang", "Bungee Jumping", "Ski", "Snowboard", "Surfing", "Diving", "Snorkeling", "Kayaking", "Hiking", "Trekking", "Berkuda", "Memanah", "Trampolin", "Plogging", "Obstacle Course", "Ninja Warrior Training", "Parkour", "Free Running", "Skateboarding", "Longboarding", "Penny Boarding", "Inline Skating", "Ice Skating", "Roller Derby", "Downhill Mountain Biking", "BMX Freestyle", "BMX Racing", "Cyclocross", "Gravel Biking", "Bikepacking", "Adventure Cycling", "Velodrome Racing", "Track Cycling", "Criterium Racing", "Road Cycling", "Triathlon Sprint", "Triathlon Olympic", "Ironman Triathlon", "Marathon Running", "Ultra Marathon", "Trail Running", "Orienteering", "Adventure Racing", "Rogaining", "Stand Up Paddleboarding", "Kitesurfing", "Windsurfing", "Foil Surfing", "Bodyboarding", "Bodysurfing", "Skimboarding", "Wakeboarding", "Wakeskating", "Waterskiing", "Cable Wakeboarding", "Flyboarding", "Hydrofoiling", "Freediving", "Spearfishing", "Caving", "Rappelling", "Via Ferrata", "Camping", "Cycling", "Fishing", "Running", "Climbing", "Birdwatching", "Picnicking", "Walking", "TrailRunning", "Backpacking", "Mountaineering", "RockClimbing", "Bouldering", "Spelunking", "Canoeing", "WhitewaterRafting", "Paddleboarding", "Rowing", "Sailing", "Boating", "Swimming", "ScubaDiving", "CliffDiving", "Sunbathing", "BeachVolleyball", "Frisbee", "DiscGolf", "Golf", "MiniGolf", "Tennis", "Badminton", "Soccer", "Football", "Baseball", "Softball", "Basketball", "Cricket", "Rugby", "Lacrosse", "HorsebackRiding", "MountainBiking", "BMX", "Rollerblading", "RollerSkating", "Scootering", "Geocaching", "Stargazing", "CloudWatching", "Photography", "NaturePainting", "Gardening", "Foraging", "BerryPicking", "MushroomHunting", "Hunting", "Archery", "TargetShooting", "Paintball", "Airsoft", "Skiing", "Snowboarding", "Snowshoeing", "IceSkating", "Sledding", "Tubing", "IceFishing", "Snowmobiling", "CrossCountrySkiing", "KiteFlying", "JetSkiing", "Parasailing", "Paragliding", "HangGliding", "Skydiving", "BungeeJumping", "ZipLining", "Bonfire", "Barbecuing", "Grilling", "DogWalking", "Playground", "TreeClimbing", "SandcastleBuilding"},
    ["Kendaraan"] = {"Mobil", "Motor", "Sepeda", "Bus", "Truk", "Kereta Api", "Pesawat", "Helikopter", "Kapal Laut", "Perahu", "Taksi", "MRT", "LRT", "Feri", "Skuter", "Becak", "Ambulans", "Traktor", "Sampan", "Kapal Selam", "Kereta Cepat", "Truk Gandeng", "Mobil Pick-Up", "Mobil Pemadam", "Mobil Sedan", "Mobil SUV", "Sepeda Motor", "Pesawat Jet", "Monorail", "Tram", "Cable Car", "Gondola", "Hovercraft", "Jet Ski", "Speedboat", "Kapal Tanker", "Kapal Kargo", "Kapal Perang", "Kapal Induk", "Roket", "Shuttle", "Drone", "ATV", "Forklift", "Crane", "Excavator", "Bulldozer", "Bajaj", "Angkot", "Ojek", "Truk Semi", "Truk Tangki", "Truk Pemadam Kebakaran", "Truk Derek", "Truk Box", "Truk Refrigerator", "Truk Mixer Semen", "Truk Angkut Sampah", "Truk Pengangkut Hewan", "Truk Logging", "Truk Ekspedisi", "Mobil Listrik", "Mobil Hybrid", "Mobil Hidrogen", "Mobil Otonom", "Mobil Self-Driving", "Bus Listrik", "Bus Tingkat", "Bus Pariwisata", "Bus Trans", "Bus Antarkota", "Bus Malam", "Minibus", "Mikrolet", "Angkutan Kota", "Pete-Pete", "Bemo", "Dokar", "Andong", "Delman", "Cikar", "Gerobak Sapi", "Gerobak Kuda", "Roda Tiga Listrik", "Sepeda Roda Tiga", "Sepeda Tandem", "Sepeda Lipat", "Sepeda Gunung", "Sepeda Balap", "Sepeda Cruiser", "Fatbike", "E-Bike", "E-Scooter", "Hoverboard", "Monopod", "Skate Listrik", "Kick Scooter", "Kickbike", "Recumbent Bike", "Car", "Train", "Bicycle", "Motorcycle", "Truck", "Van", "Scooter", "Tractor", "Subway", "Trolley", "BulletTrain", "Locomotive", "FreightTrain", "Taxi", "Cab", "Limousine", "SUV", "Sedan", "Coupe", "Convertible", "Hatchback", "Minivan", "PickupTruck", "DumpTruck", "FireTruck", "Ambulance", "PoliceCar", "GarbageTruck", "TowTruck", "CementMixer", "Tanker", "SemiTruck", "Trailer", "Camper", "RV", "Motorhome", "QuadBike", "DirtBike", "Moped", "Vespa", "Segway", "Skateboard", "Rollerblades", "Tricycle", "Unicycle", "Rickshaw", "AutoRickshaw", "TukTuk", "GolfCart", "GoKart", "RaceCar", "FormulaCar", "MonsterTruck", "Snowplow", "Snowmobile", "Sleigh", "Carriage", "Wagon", "Chariot", "Boat", "Ship", "Yacht", "Ferry", "CruiseShip", "CargoShip", "Submarine", "Canoe", "Kayak", "Raft", "JetSki", "Sailboat", "Airplane", "Jet", "Helicopter", "Glider", "Blimp", "HotAirBalloon", "Rocket", "SpaceShuttle"},
    ["Makanan Penutup"] = {"Es Krim", "Puding", "Kue Cokelat", "Donat", "Wafel", "Pancake", "Kue Bolu", "Es Serut", "Kue Sus", "Kue Tart", "Mochi", "Kue Cubit", "Kue Putu", "Puding Cokelat", "Puding Mangga", "Es Krim Vanila", "Es Krim Stroberi", "Dadar Gulung", "Tiramisu", "Brownies", "Macaron", "Kue Keju", "Es Campur", "Klepon", "Pai Apel", "Crepe", "Churros", "Profiterole", "Creme Brulee", "Panna Cotta", "Cheesecake", "Red Velvet", "Lava Cake", "Souffle", "Mousse Cokelat", "Gelato", "Sorbet", "Frozen Yogurt", "Bubble Tea", "Boba", "Kue Lapis", "Bika Ambon", "Serabi", "Onde-Onde", "Lupis", "Cenil", "Getuk", "Crème Caramel", "Charlotte Russe", "Baked Alaska", "Dobos Torte", "Schwarzwalder Kirschtorte", "Opera Cake", "Millefeuille", "Paris-Brest", "Saint-Honore", "Eclair Cokelat", "Eclair Vanilla", "Profiterole Cokelat", "Religieuse", "Mont Blanc", "Buche de Noel", "Galette des Rois", "Kouign-Amann", "Canele Bordeaux", "Madeleines", "Financiers", "Clafoutis", "Tarte Tatin", "Tarte Citron", "Quiche Lorraine Dessert", "Crepe Suzette", "Flambe Banana", "Bananas Foster", "Cherries Jubilee", "Peach Melba", "Poire Belle-Helene", "Pavlova Australia", "Lamington", "Tim Tam Slam", "Fairy Bread", "Anzac Biscuit", "Sticky Date Pudding", "Golden Syrup Dumpling", "Steamed Suet Pudding", "Treacle Tart", "Spotted Dick", "Eton Mess", "Flapjack", "Battenberg Cake", "Victoria Sponge", "Scones", "Clotted Cream", "Jam Roly-Poly", "Bread and Butter Pudding", "Cake", "IceCream", "Brownie", "Pie", "Cookie", "Donut", "Pudding", "Cupcake", "Tart", "ChocolateCake", "RedVelvet", "CarrotCake", "SpongeCake", "PoundCake", "Fruitcake", "AngelFoodCake", "LavaCake", "BundtCake", "Shortcake", "Eclair", "Meringue", "Pavlova", "Mousse", "Custard", "CremeBrulee", "Flan", "PannaCotta", "Sherbet", "FrozenYogurt", "Sundae", "BananaSplit", "Milkshake", "Popsicle", "ApplePie", "PumpkinPie", "PecanPie", "CherryPie", "KeyLimePie", "LemonMeringuePie", "BanoffeePie", "Strudel", "Baklava", "Cannoli", "Waffles", "Pancakes", "Crepes", "FrenchToast", "CinnamonRoll", "Danish", "Croissant", "Muffin", "Scone", "Biscotti", "Shortbread", "Gingerbread", "OatmealCookie", "ChocolateChipCookie", "Snickerdoodle", "SugarCookie", "Macaroon", "Fudge", "Truffle", "Caramel", "Toffee", "Nougat", "Marshmallow", "CottonCandy", "CandyApple", "Jelly", "Jello", "Trifle", "Parfait", "Cobbler", "Crisp", "Crumble", "BreadPudding", "RicePudding", "Tapioca", "GulabJamun", "Jalebi", "Rasgulla", "Kheer", "Barfi", "Ladoo", "Halwa", "Dorayaki", "Taiyaki", "Mooncake", "Bingsu"},
    ["Makhluk Laut"] = {"Ikan Paus", "Lumba-Lumba", "Hiu", "Pari", "Gurita", "Ubur-Ubur", "Kepiting", "Lobster", "Udang", "Penyu", "Cumi-Cumi", "Kerang", "Sotong", "Bintang Laut", "Kuda Laut", "Anemon Laut", "Ikan Badut", "Ikan Kerapu", "Ikan Tuna", "Ikan Salmon", "Belut Laut", "Siput Laut", "Teripang", "Landak Laut", "Dugong", "Singa Laut", "Anjing Laut", "Orca", "Paus Biru", "Hiu Putih", "Hiu Paus", "Manta Ray", "Ikan Lele Laut", "Ikan Puffer", "Ikan Balon", "Lionfish", "Seahorse", "Clownfish", "Mooray Eel", "Barracuda", "Swordfish", "Marlin", "Tarpon", "Tiram", "Remis", "Keong", "Kepiting Tapal Kuda", "Plankton", "Krill", "Paus Minke", "Paus Bongkok", "Paus Sei", "Paus Bryde", "Paus Omura", "Paus Fin", "Paus Biru Pigmi", "Paus Sei", "Lumba-Lumba Orca", "Lumba-Lumba Paus Pilot", "Lumba-Lumba Melon", "Lumba-Lumba Irrawaddy", "Lumba-Lumba Pantropical", "Lumba-Lumba Spinner", "Lumba-Lumba Totol", "Paus Beluga", "Paus Narwhal", "Paus Kepala Busur", "Paus Kepala Melon", "Paus Bergigi", "Paus Baiji", "Paus Sungai Amazon", "Lumba-Lumba Sungai Gangga", "Kepiting Tapal Kuda Trilobita", "Siput Raksasa", "Cumi Koloss", "Cumi Raksasa", "Gurita Mimic", "Gurita Cincin Biru", "Ikan Duri Ayam", "Ikan Pita", "Ikan Oarfish Raksasa", "Coelacanth", "Lancetfish", "Ikan Pemancing Laut Dalam", "Ikan Viperfis", "Ikan Dragonfish", "Ikan Barreleye", "Ikan Blobfish", "Ikan Fangtooth", "Ikan Stoplight Loosejaw", "Dolphin", "Octopus", "Narwhal", "Stingray", "Kraken", "Walrus", "MantaRay", "Eel", "Squid", "Whale", "BlueWhale", "HumpbackWhale", "KillerWhale", "SpermWhale", "Beluga", "Shark", "GreatWhiteShark", "HammerheadShark", "TigerShark", "WhaleShark", "GoblinShark", "BullShark", "MakoShark", "Seal", "SeaLion", "LeopardSeal", "ElephantSeal", "Manatee", "SeaOtter", "PolarBear", "SeaTurtle", "LeatherbackTurtle", "GreenSeaTurtle", "LoggerheadTurtle", "Jellyfish", "BoxJellyfish", "PortugueseManOWar", "MoonJellyfish", "Starfish", "BrittleStar", "SeaUrchin", "SandDollar", "SeaCucumber", "SeaAnemone", "Coral", "BrainCoral", "Sponge", "Crab", "KingCrab", "HermitCrab", "HorseshoeCrab", "SpiderCrab", "SpinyLobster", "Shrimp", "Prawn", "Barnacle", "Clam", "Oyster", "Mussel", "Scallop", "Abalone", "Conch", "Nautilus", "Cuttlefish", "GiantSquid", "ColossalSquid", "VampireSquid", "Angelfish", "Butterflyfish", "Surgeonfish", "BlueTang", "Pufferfish", "Stonefish", "Scorpionfish", "Sailfish", "Tuna", "Mackerel", "Herring", "Sardine", "Anchovy", "Cod", "Halibut", "Flounder", "Sole", "Anglerfish", "Oarfish", "MorayEel", "ElectricEel", "SeaSnake"},
    ["Mamalia"] = {"Kucing", "Anjing", "Sapi", "Kuda", "Gajah", "Singa", "Harimau", "Paus", "Monyet", "Beruang", "Rusa", "Badak", "Gorila", "Kelinci", "Unta", "Kambing", "Domba", "Kerbau", "Serigala", "Rubah", "Orangutan", "Kuda Nil", "Kanguru", "Alpaka", "Landak", "Tupai", "Kelelawar", "Lumba-Lumba", "Jerapah", "Zebra", "Panda", "Citah", "Cheetah", "Leopard", "Jaguar", "Macan Tutul", "Beruang Kutub", "Beruang Grizzly", "Serigala Abu", "Coyote", "Raksoon", "Musang", "Berang-Berang", "Otter", "Walrus", "Anjing Laut", "Singa Laut", "Lumba-Lumba Hidung Botol", "Narwhal", "Beluga", "Mole Berbintang", "Mole Eropa", "Tikus Tanah", "Tikus Mondok", "Tikus Raksasa", "Tikus Rumah", "Tikus Ladang", "Lemming", "Hamster Kerdil", "Hamster Rusia", "Hamster Cina", "Chinchilla", "Degu", "Kapibara", "Marmot", "Woodchuck", "Prairie Dog", "Gerbil", "Jerboa", "Pika", "Hyrax", "Tenrec", "Aardvark", "Pangolin Raksasa", "Trenggiling Melayu", "Trenggiling India", "Trenggiling Afrika", "Armadillo Raksasa", "Armadillo Pita", "Armadillo Bola", "Opossum", "Wombat", "Quoll", "Dasyure", "Numbat", "Bandicoot", "Bilby", "Potoroo", "Bettong", "Quokka", "Pademelon", "Wallaby Lincah", "Wallaby Merah", "Wallaroo", "Musk Deer", "Pronghorn", "Nilgai", "Saiga", "Whale", "Bat", "Dolphin", "Kangaroo", "Elephant", "Wolf", "Bear", "Tiger", "Human", "Lion", "Cougar", "Lynx", "Bobcat", "Cat", "Dog", "Fox", "Hyena", "Jackal", "PolarBear", "GrizzlyBear", "BrownBear", "BlackBear", "RedPanda", "Koala", "Wallaby", "TasmanianDevil", "Platypus", "Echidna", "Horse", "Donkey", "Rhino", "Tapir", "Pig", "Boar", "Hippo", "Giraffe", "Okapi", "Camel", "Llama", "Alpaca", "Deer", "Moose", "Elk", "Reindeer", "Caribou", "Antelope", "Gazelle", "Bison", "Buffalo", "Cow", "Sheep", "Goat", "Monkey", "Chimpanzee", "Gorilla", "Baboon", "Gibbon", "Lemur", "Sloth", "Anteater", "Armadillo", "Rabbit", "Hare", "Mouse", "Rat", "Squirrel", "Chipmunk", "Beaver", "Porcupine", "Hamster", "GuineaPig", "Capybara", "Hedgehog", "Mole", "Shrew", "Seal", "SeaLion", "Manatee", "Dugong", "Orca", "BlueWhale", "HumpbackWhale", "Porpoise", "Ferret", "Badger", "Raccoon"},
    ["Merek"] = {"Nike", "Adidas", "Apple", "Samsung", "Sony", "Toyota", "Honda", "Coca-Cola", "McDonalds", "Google", "Microsoft", "Amazon", "Tesla", "Louis Vuitton", "Gucci", "Rolex", "Puma", "Reebok", "New Balance", "Vans", "Converse", "H&M", "Zara", "Uniqlo", "Starbucks", "KFC", "Pepsi", "Canon", "Nikon", "LG", "Asus", "Lenovo", "Dell", "HP", "Xiaomi", "Oppo", "Vivo", "Realme", "OnePlus", "Huawei", "PlayStation", "Nintendo", "IKEA", "Nestle", "Unilever", "P&G", "BMW", "Mercedes-Benz", "Audi", "Volkswagen", "Dyson", "Miele", "Bosch", "Siemens", "Philips", "Panasonic", "Sharp", "Toshiba", "Hitachi", "Fujitsu", "Daikin", "Mitsubishi Electric", "Carrier", "Gree", "Haier", "Midea", "Hisense", "TCL", "Changhong", "Konka", "Skyworth", "Leeco", "Meizu", "Nubia", "ZTE", "Lenovo Motorola", "Blackberry", "Palm", "HTC", "Ericsson", "Nokia", "Motorola", "Kyocera", "Casio", "Citizen", "Seiko", "Orient", "Tissot", "Longines", "Rado", "Hamilton", "Certina", "Mido", "Frederique Constant", "Alpina", "Bulova", "Accutron", "Wittnauer", "Caravelle", "Bulova Marine Star", "Lego", "Meta", "Netflix", "Spotify", "Ford", "Mercedes", "Hyundai", "Nissan", "Porsche", "Ferrari", "Lamborghini", "Omega", "HM", "Gap", "Levis", "UnderArmour", "NewBalance", "Asics", "Fila", "Jordan", "LouisVuitton", "Chanel", "Prada", "Dior", "Hermes", "Versace", "Armani", "Burberry", "Balenciaga", "Coach", "MichaelKors", "RalphLauren", "TommyHilfiger", "CalvinKlein", "Lacoste", "NorthFace", "Patagonia", "Columbia", "Walmart", "Target", "Costco", "Subway", "CocaCola", "RedBull", "Kelloggs", "Heinz", "Kraft", "Oreo", "Doritos", "Lays", "Pringles", "Nutella", "Hersheys", "Mars", "Snickers", "KitKat", "Cadbury", "Acer", "Intel", "AMD", "Nvidia", "GoPro"},
    ["Merek Mobil"] = {"Toyota", "Honda", "BMW", "Mercedes-Benz", "Audi", "Ford", "Hyundai", "Kia", "Nissan", "Porsche", "Ferrari", "Tesla", "Mazda", "Suzuki", "Lexus", "Subaru", "Jeep", "Jaguar", "Lamborghini", "Rolls-Royce", "Aston Martin", "Bugatti", "Bentley", "Maserati", "Alfa Romeo", "Volvo", "Land Rover", "Mitsubishi", "Daihatsu", "Chevrolet", "Dodge", "Chrysler", "Cadillac", "Lincoln", "Infiniti", "Acura", "Genesis", "Peugeot", "Renault", "Citroen", "Fiat", "Seat", "Skoda", "Wuling", "Chery", "Geely", "BYD", "NIO", "Great Wall", "MG", "Rimac", "Koenigsegg", "SSC", "Hennessey", "Czinger", "Mazzanti", "Lykan", "W Motors", "Icona", "Touring", "Zagato", "Italdesign", "Pininfarina", "Bertone", "Giugiaro", "Michalak", "Sbarro", "De Tomaso", "Iso", "Bizzarrini", "Lancia", "Autobianchi", "Talbot", "Panhard", "Citroën DS", "Renault Alpine", "Renault Sport", "Peugeot Sport", "DS Automobiles", "Bugatti Chiron", "Bugatti EB110", "Bugatti Veyron", "Bugatti Divo", "Rimac Nevera", "Rimac C_Two", "Koenigsegg Agera", "Koenigsegg Regera", "Koenigsegg Gemera", "Koenigsegg Jesko", "SSC Tuatara", "Hennessey Venom F5", "McLaren Senna", "McLaren Speedtail", "McLaren Elva", "McLaren Sabre", "Mercedes", "Volkswagen", "Buick", "GMC", "Ram", "Rivian", "Lucid", "Polestar", "Saab", "AlfaRomeo", "Pagani", "McLaren", "AstonMartin", "RollsRoyce", "LandRover", "Mini", "Lotus", "Vauxhall", "Opel", "Cupra", "Dacia", "Lada", "Tata", "Mahindra", "MarutiSuzuki", "Force", "Hindustan", "Isuzu", "Hino", "SsangYong", "XPeng", "LiAuto", "GreatWall", "Haval", "Changan", "GAC", "BAIC", "FAW", "Dongfeng", "SAIC", "Proton", "Perodua", "Holden", "Spyker", "Donkervoort", "DeLorean", "Pontiac", "Oldsmobile", "Saturn", "Mercury", "Hummer", "Scion"},
    ["Minuman"] = {"Air Putih", "Teh", "Kopi", "Susu", "Jus Jeruk", "Jus Mangga", "Soda", "Es Teh Manis", "Kopi Susu", "Teh Hijau", "Cappuccino", "Latte", "Americano", "Espresso", "Matcha Latte", "Lemon Tea", "Teh Tarik", "Air Kelapa", "Smoothie", "Jus Apel", "Jus Alpukat", "Susu Cokelat", "Susu Stroberi", "Es Jeruk", "Air Mineral", "Milkshake", "Kopi Hitam", "Jus Semangka", "Es Kopi", "Cokelat Hangat", "Milo", "Ovaltine", "Yakult", "Pocari Sweat", "Mizone", "Sprite", "Fanta", "Cola", "Root Beer", "Ginger Ale", "Teh Botol", "Kopi Instan", "Boba", "Bubble Tea", "Teh Susu", "Es Campur", "Es Buah", "Jus Jambu", "Jus Tomat", "Jus Wortel", "Es Dawet Ayu", "Wedang Uwuh", "Wedang Jahe Susu", "Bandrek", "Bajigur", "Sekoteng", "Ronde", "Kolak Pisang", "Kolak Ubi", "Es Kuwut", "Es Daluman", "Es Oyen", "Es Podeng", "Es Pleret", "Es Palubutung", "Es Pisang Ijo", "Es Pallu Butung", "Es Doger", "Es Duren", "Es Durian Busa", "Jus Lidah Buaya", "Jus Bit", "Jus Seledri", "Jus Nanas Jahe", "Jus Kunyit Asam", "Jamu Beras Kencur", "Jamu Kudu Laos", "Jamu Cabe Puyang", "Susu Kedelai", "Susu Almond", "Susu Oat", "Susu Rami", "Susu Cashew", "Susu Kelapa", "Susu Beras", "Susu Kambing", "Susu Kerbau", "Kefir Susu", "Kombucha", "Jun Tea", "Water Kefir", "Kvass", "Ayran", "Lassi", "Chaas", "Doogh", "Buttermilk", "Horchata", "Agua Fresca", "Tepache", "Pulque", "Water", "Coffee", "Tea", "Juice", "Milk", "Lemonade", "Cocoa", "Matcha", "Mocha", "Macchiato", "ColdBrew", "IcedTea", "GreenTea", "BlackTea", "Chai", "HerbalTea", "Chamomile", "PeppermintTea", "AppleJuice", "OrangeJuice", "GrapeJuice", "MangoJuice", "PineappleJuice", "CranberryJuice", "TomatoJuice", "CarrotJuice", "CoconutWater", "AlmondMilk", "SoyMilk", "OatMilk", "ChocolateMilk", "StrawberryMilk", "Frappe", "Slushie", "RootBeer", "GingerAle", "TonicWater", "ClubSoda", "SparklingWater", "MineralWater", "EnergyDrink", "SportsDrink", "Electrolyte", "Kefir", "AguaFresca", "Punch", "FruitPunch", "Cider", "AppleCider", "HotChocolate", "Eggnog", "Syrup", "Nectar", "TamarindJuice", "GuavaJuice", "LycheeJuice", "WatermelonJuice", "PomegranateJuice", "BerrySmoothie", "GreenSmoothie", "ProteinShake", "BobaTea", "BubbleTea", "ThaiTea", "OolongTea", "EarlGrey", "JasmineTea", "YerbaMate", "Guarana", "Malt", "Sarsaparilla", "BirchBeer", "CreamSoda", "Limeade", "CherryLimeade", "ArnoldPalmer", "ShirleyTemple", "Mocktail", "Mojito", "PinaColada", "Sangria", "PunchBowl", "IceWater", "TapWater", "SpringWater", "DistilledWater"},
    ["Nama Anak Laki-laki"] = {"Muhammad", "Ahmad", "Rizky", "Farhan", "Daffa", "Rafi", "Bagas", "Ilham", "Hafiz", "Naufal", "Satria", "Taufik", "Ardian", "Gilang", "Hakim", "Iqbal", "Arief", "Dimas", "Fajar", "Danu", "Bima", "Reza", "Kevin", "Adrian", "Zaki", "Aldi", "Raka", "Bayu", "Yoga", "Fikri", "Hendra", "Rian", "Dani", "Eko", "Fauzi", "Hadi", "Ivan", "Joko", "Lukman", "Muhamad", "Nanda", "Omar", "Putra", "Qodir", "Raihan", "Sandi", "Teguh", "Umar", "Vino", "Wahyu", "Yusuf", "Zainal", "Alif", "Bilal", "Chalid", "Zayyan", "Rayyan", "Rayhan", "Reyhan", "Rafif", "Razif", "Rizal", "Rasyid", "Raden", "Raden Mas", "Bagaskara", "Bagas Satria", "Damar", "Galih", "Gala", "Panji", "Aryo", "Arya", "Agung", "Agus", "Andra", "Andre", "Andreas", "Andrew", "Angelo", "Angga", "Anggara", "Anggoro", "Anggita", "Anggi", "Doni", "Dony", "Donny", "Doni Eka", "Doni Prima", "Faris", "Farish", "Farish Al", "Faruq", "Faruk", "Fathur", "Fathurrahman", "Fathurrozak", "Fauzan", "Fauzi Ahmad", "Febrian", "Februari", "Fernando", "Ferdiansyah", "Ferdi", "Ghifari", "Ghifar", "Gibran", "Gibrant", "Gilberto", "Gilman", "Girindra", "Giras", "Liam", "Noah", "Oliver", "Ethan", "Lucas", "Aarav", "Rohan", "Leo", "Mason", "Daniel", "James", "William", "Benjamin", "Henry", "Alexander", "Michael", "Elijah", "Sebastian", "Jack", "Aiden", "Owen", "Samuel", "Matthew", "Joseph", "Levi", "Mateo", "David", "John", "Wyatt", "Carter", "Julian", "Luke", "Grayson", "Isaac", "Jayden", "Theodore", "Gabriel", "Anthony", "Dylan", "Lincoln", "Joshua", "Christopher", "Theodore2", "Caleb", "Ryan", "Asher", "Nathan", "Thomas", "Leo2", "Isaiah", "Charles", "Josiah", "Hudson", "Christian", "Hunter", "Connor", "Eli", "Ezra", "Aaron", "Landon", "Jonathan", "Nolan", "Jeremiah", "Easton", "Elias", "Colton", "Cameron", "Carson", "Robert", "Angel", "Maverick", "Nicholas", "Dominic", "Jaxson", "Greyson", "Adam", "Ian", "Austin", "Santiago", "Jordan", "Cooper", "Brayden", "Roman", "Evan", "Ezekiel", "Xavier", "Jose", "Jace", "Jameson", "Leonardo", "Bryson", "Axel", "Everett", "Parker", "Kayden", "Miles", "Sawyer", "Jason"},
    ["Nama Anak Perempuan"] = {"Siti", "Aisyah", "Fatimah", "Zahra", "Nabila", "Aulia", "Kirana", "Jasmine", "Clarissa", "Laras", "Tasya", "Ayu", "Putri", "Nadia", "Dina", "Rina", "Salsa", "Maya", "Citra", "Nisa", "Bella", "Dewi", "Fitri", "Hana", "Intan", "Laila", "Salma", "Anisa", "Dian", "Elsa", "Ratna", "Aliya", "Bunga", "Cantika", "Dinda", "Elina", "Fara", "Ghina", "Hesty", "Indah", "Julia", "Kayla", "Lina", "Mira", "Naila", "Olivia", "Priska", "Queen", "Riana", "Sarah", "Tiara", "Ulfa", "Vina", "Wulan", "Yasmin", "Zafira", "Zafirah", "Zahra Aulia", "Zahra Nabila", "Zalika", "Zara", "Zaskia", "Zulfah", "Zuhra", "Zulfa", "Adinda", "Adelia", "Adelina", "Adelya", "Adistia", "Adriana", "Adriani", "Afifah", "Afiqa", "Afra", "Afsanah", "Aida", "Aisha", "Aishwarya", "Aisya", "Alana", "Alara", "Alicia", "Alika", "Alina", "Alinda", "Alisa", "Alisha", "Alissa", "Aliyah", "Allisa", "Almira", "Alva", "Alya", "Alyssa", "Amalia", "Amara", "Amelia", "Amelya", "Amina", "Aminah", "Amira", "Amirah", "Amna", "Amora", "Amyra", "Ana", "Ananda", "Anandita", "Anastasia", "Anaya", "Andini", "Andira", "Anggita", "Anggi", "Emma", "Sophia", "Mia", "Ananya", "Aria", "Chloe", "Zoe", "Hannah", "Charlotte", "Ava", "Isabella", "Evelyn", "Harper", "Luna", "Camila", "Gianna", "Elizabeth", "Eleanor", "Ella", "Abigail", "Sofia", "Avery", "Scarlett", "Emily", "Penelope", "Layla", "Mila", "Nora", "Hazel", "Madison", "Ellie", "Lily", "Nova", "Isla", "Grace", "Violet", "Aurora", "Riley", "Zoey", "Willow", "Emilia", "Stella", "Victoria", "Hannah2", "Addison", "Leah", "Lucy", "Eliana", "Ivy", "Everly", "Lillian", "Paisley", "Elena", "Naomi", "Ruby", "Serenity", "Autumn", "Adeline", "Hailey", "Gianna2", "Valentina", "Cora", "Madelyn", "Alice", "Eva", "Sadie", "Quinn", "Nevaeh", "Piper", "Claire", "Audrey", "Lydia", "Josephine", "Samantha", "Maria", "Brooklyn", "Aubrey", "Kinsley", "Savannah", "Genesis", "Kennedy", "Delilah", "Skylar", "Allison", "Gabriella", "Anna", "Caroline", "Aaliyah", "Serena", "Priya", "Diya", "Aadhya", "Kavya", "Meera", "Neha"},
    ["Negara"] = {"Indonesia", "Malaysia", "Jepang", "Korea Selatan", "China", "India", "Thailand", "Singapura", "Filipina", "Vietnam", "Amerika Serikat", "Inggris", "Prancis", "Jerman", "Italia", "Spanyol", "Brasil", "Australia", "Kanada", "Rusia", "Turki", "Mesir", "Arab Saudi", "Uni Emirat Arab", "Pakistan", "Bangladesh", "Myanmar", "Kamboja", "Laos", "Brunei", "Timor Leste", "Papua Nugini", "Selandia Baru", "Meksiko", "Argentina", "Kolombia", "Peru", "Chile", "Swiss", "Swedia", "Norwegia", "Denmark", "Finlandia", "Belanda", "Belgia", "Austria", "Polandia", "Yunani", "Portugal", "Ukraina", "Iran", "Irak", "Afghanistan", "Israel", "Yordania", "Lebanon", "Suriah", "Kenya", "Nigeria", "Afrika Selatan", "Ethiopia", "Ghana", "Zimbabwe", "Zambia", "Uganda", "Tanzania", "Sudan", "Somalia", "Rwanda", "Niger", "Mozambique", "Mali", "Madagascar", "Liberia", "Lesotho", "Ivory Coast", "Guinea", "Guinea-Bissau", "Eritrea", "Equatorial Guinea", "Egypt", "Djibouti", "Congo", "Comoros", "Chad", "Cape Verde", "Cameroon", "Burundi", "Burkina Faso", "Botswana", "Benin", "Angola", "Algeria", "Iceland", "Luxembourg", "Monaco", "Liechtenstein", "San Marino", "Andorra", "Vatican City", "Montenegro", "Serbia", "North Macedonia", "Kosovo", "Moldova", "Belarus", "Kyrgyzstan", "Tajikistan", "Turkmenistan", "Azerbaijan", "Georgia", "Armenia", "Kazakhstan", "Mongolia", "North Korea", "Taiwan", "Hong Kong", "Macao", "Maldives", "Bhutan", "Sri Lanka", "Japan", "Brazil", "Canada", "France", "Germany", "Italy", "Mexico", "UnitedStates", "UnitedKingdom", "Russia", "SouthKorea", "Spain", "Colombia", "Venezuela", "Ecuador", "Bolivia", "Paraguay", "Uruguay", "Guyana", "Suriname", "Cuba", "Jamaica", "Haiti", "DominicanRepublic", "Panama", "CostaRica", "Nicaragua", "Honduras", "ElSalvador", "Guatemala", "Belize", "SouthAfrica", "Morocco", "Tunisia", "Libya", "Namibia", "Senegal", "Netherlands", "Belgium", "Switzerland", "Poland", "Ukraine", "Sweden", "Norway", "Finland", "Ireland", "Greece", "Turkey", "Iraq", "SaudiArabia", "UAE", "Qatar", "Kuwait", "Oman", "Yemen", "Jordan", "Syria", "SriLanka", "Nepal"},
    ["Olahraga"] = {"Sepak Bola", "Basket", "Voli", "Bulu Tangkis", "Tenis", "Renang", "Lari", "Tinju", "Catur", "Golf", "Panahan", "Senam", "Bersepeda", "Ski", "Hoki", "Rugby", "Karate", "Taekwondo", "Judo", "Futsal", "Dayung", "Tenis Meja", "Lompat Jauh", "Lari Estafet", "Angkat Besi", "Polo Air", "Biliar", "Selancar", "Kano", "Bola Tangan", "Triathlon", "Maraton", "Sprint", "Loncat Tinggi", "Lempar Lembing", "Lempar Cakram", "Tolak Peluru", "Panjat Tebing", "BMX", "Skateboard", "Surfing", "Diving", "Equestrian", "Fencing", "Gulat", "Anggar", "Silat", "Kickboxing", "MMA", "Squash", "Bola Sodok", "Sepak Takraw", "Polo", "Panahan Berkuda", "Berkuda Dressage", "Berkuda Show Jumping", "Berkuda Cross Country", "Vaulting Berkuda", "Carriage Driving", "Ski Jumping", "Biathlon", "Nordic Combined", "Cross-Country Skiing", "Ski Freestyle", "Ski Alpine", "Speed Skating", "Short Track", "Curling", "Bobsled", "Luge", "Skeleton", "Ice Hockey", "Figure Skating", "Synchronized Swimming", "Water Polo", "Open Water Swimming", "Marathon Swimming", "Artistic Swimming", "Freediving", "Wingsuit Flying", "Skydiving", "BASE Jumping", "Wingfoil", "Kiteboarding", "Windfoil", "Foilboarding", "Powerboat Racing", "Formula 1", "IndyCar", "NASCAR", "MotoGP", "Superbike", "Rally", "Rallycross", "Karting", "Drifting", "Drag Racing", "Supercross", "Motocross", "Football", "Cricket", "Basketball", "Tennis", "Baseball", "Soccer", "Boxing", "Hockey", "Badminton", "Volleyball", "TableTennis", "PingPong", "Swimming", "Athletics", "Running", "Sprinting", "Marathon", "Hurdles", "Relay", "LongJump", "HighJump", "PoleVault", "ShotPut", "Discus", "Javelin", "HammerThrow", "Gymnastics", "Wrestling", "KungFu", "Archery", "Shooting", "Cycling", "MountainBiking", "Rowing", "Canoeing", "Kayaking", "Sailing", "Windsurfing", "Kitesurfing", "Skateboarding", "Snowboarding", "Skiing", "IceHockey", "FigureSkating", "SpeedSkating", "Decathlon", "Pentathlon", "Weightlifting", "Powerlifting", "Bodybuilding", "CrossFit", "Climbing", "Bouldering", "HorseRacing", "AutoRacing", "Formula1", "Bowling", "Billiards", "Snooker", "Pool", "Darts", "Chess", "Esports", "Lacrosse", "Handball", "WaterPolo", "Racquetball", "Pickleball", "Softball", "Rounders", "Kabaddi", "KhoKho", "SepakTakraw", "Sumo", "SurfLifesaving", "Parkour"},
    ["Pahlawan Super dan Penjahat"] = {"Spider-Man", "Batman", "Superman", "Iron Man", "Thor", "Captain America", "Wonder Woman", "Hulk", "Black Widow", "Doctor Strange", "Joker", "Thanos", "Loki", "Magneto", "Venom", "Green Goblin", "Scarlet Witch", "Harley Quinn", "Lex Luthor", "Darkseid", "Ultron", "Wolverine", "Ant-Man", "Hawkeye", "Vision", "Penguin", "Riddler", "Flash", "Aquaman", "Catwoman", "Black Panther", "Captain Marvel", "Shazam", "Green Lantern", "Green Arrow", "Nightwing", "Robin", "Deadpool", "Daredevil", "Punisher", "Ghost Rider", "Silver Surfer", "Galactus", "Doom", "Carnage", "Electro", "Vulture", "Mysterio", "Sandman", "Doctor Octopus", "X-Men", "Professor X", "Storm", "Cyclops", "Jean Grey", "Beast", "Iceman", "Colossus", "Gambit", "Rogue", "Mystique", "Sabretooth", "Juggernaut", "Mister Sinister", "Apocalypse", "Cable", "Psylocke", "Bishop", "Archangel", "Forge", "Warpath", "Sunspot", "Cannonball", "Boom-Boom", "Domino", "Multiple Man", "Siryn", "Strong Guy", "Polaris", "Havok", "Banshee", "Moira MacTaggert", "Lilandra", "Deathbird", "Corsair", "Brood Queen", "Shi'ar", "Fang", "Gladiator", "Raza", "Ch'od", "Sikorsky", "Binary", "Captain Britain", "Meggan", "Excalibur", "Rachel Summers", "Megan Gwynn", "Mercury", "Rockslide", "Surge", "SpiderMan", "LexLuthor", "WonderWoman", "IronMan", "CaptainAmerica", "BlackWidow", "BlackPanther", "DoctorStrange", "ScarletWitch", "AntMan", "Wasp", "StarLord", "Gamora", "Drax", "RocketRaccoon", "Groot", "CaptainMarvel", "ProfessorX", "JeanGrey", "Nightcrawler", "GreenLantern", "Cyborg", "GreenArrow", "Supergirl", "Batgirl", "RedHood", "HarleyQuinn", "TwoFace", "Scarecrow", "Bane", "PoisonIvy", "MrFreeze", "RasAlGhul", "Deathstroke", "Brainiac", "GeneralZod", "Doomsday", "ReverseFlash", "Sinestro", "BlackAdam", "GreenGoblin", "DoctorOctopus", "Lizard", "Kingpin", "Bullseye", "RedSkull", "Hela", "Gorr", "Kang", "DoctorDoom", "SilverSurfer", "LukeCage", "IronFist", "JessicaJones", "MoonKnight", "Blade", "GhostRider", "Spawn", "Hellboy"},
    ["Pekerjaan"] = {"Dokter", "Perawat", "Guru", "Pilot", "Koki", "Polisi", "Petani", "Nelayan", "Hakim", "Desainer", "Pemadam Kebakaran", "Fotografer", "Apoteker", "Dokter Gigi", "Akuntan", "Pengacara", "Wartawan", "Arsitek", "Insinyur", "Programmer", "Masinis", "Nahkoda", "Penjahit", "Tukang Kayu", "Kasir", "Satpam", "Sopir", "Pramugari", "Tentara", "Dosen", "Psikolog", "Bidan", "Veteriner", "Ahli Gizi", "Fisioterapis", "Radiologis", "Analis Lab", "Ahli Bedah", "Kardiolog", "Neurolog", "Peneliti", "Ilmuwan", "Astronot", "Atlet", "Pelatih", "Musisi", "Aktor", "Sutradara", "Penulis", "Jurnalis", "Sommelier", "Barista", "Mixologist", "Pastry Chef", "Sous Chef", "Head Chef", "Executive Chef", "Food Stylist", "Food Critic", "Restaurant Reviewer", "Nutritionist", "Dietitian", "Personal Trainer", "Yoga Instructor", "Pilates Instructor", "CrossFit Coach", "Swimming Coach", "Tennis Coach", "Golf Caddy", "Sports Agent", "Sports Analyst", "Sports Broadcaster", "Esports Player", "Gaming Coach", "Content Creator", "Streamer", "Podcaster", "Vlogger", "Influencer", "Social Media Manager", "Community Manager", "Digital Marketer", "SEO Specialist", "Copywriter", "Ghostwriter", "Technical Writer", "Screenwriter", "Lyricist", "Composer", "Sound Engineer", "Music Producer", "DJ", "VJ", "Lighting Director", "Stage Manager", "Costume Designer", "Set Designer", "Prop Master", "Stuntman", "Voice Actor", "Narrator", "Doctor", "Teacher", "Engineer", "Chef", "Nurse", "Mechanic", "Architect", "Farmer", "Firefighter", "PoliceOfficer", "Soldier", "Lawyer", "Judge", "Accountant", "Banker", "Cashier", "Clerk", "Manager", "Director", "CEO", "Secretary", "Receptionist", "Journalist", "Reporter", "Editor", "Writer", "Author", "Poet", "Artist", "Painter", "Sculptor", "Designer", "GraphicDesigner", "FashionDesigner", "Photographer", "Videographer", "Actor", "Actress", "Producer", "Musician", "Singer", "Dancer", "Conductor", "Scientist", "Chemist", "Physicist", "Biologist", "Astronomer", "Geologist", "Archaeologist", "Historian", "Economist", "Psychologist", "Therapist", "Dentist", "Pharmacist", "Veterinarian", "Surgeon", "Paramedic", "Midwife", "Optometrist", "Carpenter", "Plumber", "Electrician", "Welder", "Mason", "Bricklayer", "Roofer", "Locksmith", "Janitor", "Cleaner", "Gardener", "Landscaper", "Barber", "Hairdresser", "MakeupArtist", "Tailor", "Cobbler", "Jeweler", "Watchmaker", "Baker", "Butcher", "Waiter", "Bartender", "Driver", "TruckDriver", "BusDriver", "TaxiDriver", "DeliveryDriver", "Sailor", "Captain", "Fisherman", "Miner", "Librarian"},
    ["Peralatan Olahraga"] = {"Bola Sepak", "Bola Basket", "Bola Voli", "Sarung Tinju", "Raket Bulu Tangkis", "Shuttlecock", "Raket Tenis", "Bola Tenis", "Tongkat Golf", "Bola Golf", "Matras Yoga", "Dumbbell", "Barbel", "Treadmill", "Sepatu Lari", "Sepatu Futsal", "Sepatu Basket", "Helm Sepeda", "Sepeda", "Skipping Rope", "Kacamata Renang", "Topi Renang", "Baju Renang", "Pelampung Renang", "Papan Renang", "Fin", "Papan Seluncur", "Skateboard", "Papan Catur", "Bola Pingpong", "Meja Pingpong", "Net Voli", "Gawang", "Bola Rugby", "Sepatu Roda", "Busur Panah", "Anak Panah", "Bola Bowling", "Pelindung Lutut", "Pelindung Siku", "Sarung Tangan Golf", "Resistance Band", "Pull Up Bar", "Chin Up Bar", "Dip Bar", "Kettlebell", "Medicine Ball", "Slam Ball", "Wall Ball", "Battle Rope", "TRX Suspension", "Foam Roller", "Massage Gun", "Ice Bath Tub", "Sauna Belt", "Waist Trainer", "Compression Sleeve", "Ankle Weight", "Wrist Weight", "Weighted Vest", "Parachute Running", "Speed Ladder", "Agility Cone", "Hurdle", "Plyo Box", "Bench Press", "Squat Rack", "Power Cage", "Smith Machine", "Cable Machine", "Leg Press", "Leg Curl", "Leg Extension", "Chest Press", "Shoulder Press", "Lat Pulldown", "Seated Row", "Pec Deck", "Fly Machine", "Abdominal Crunch Machine", "Back Extension", "Hyperextension Bench", "Preacher Curl", "Scott Curl", "Tricep Pushdown", "Tricep Extension", "Hammer Strength", "Plate Loaded Machine", "Selectorized Machine", "Cardio Bike", "Elliptical", "Rowing Machine", "Stair Climber", "Jacob's Ladder", "Bat", "Racket", "Helmet", "Gloves", "Goalpost", "Puck", "Whistle", "Cleats", "Net", "Ball", "SoccerBall", "Football", "Basketball", "Baseball", "TennisBall", "GolfBall", "Volleyball", "RugbyBall", "CricketBall", "BowlingBall", "TableTennisBall", "HockeyStick", "GolfClub", "BaseballBat", "CricketBat", "TennisRacket", "BadmintonRacket", "SquashRacket", "Paddle", "PingPongPaddle", "Oar", "KayakPaddle", "Surfboard", "Snowboard", "Skis", "SkiPoles", "IceSkates", "RollerSkates", "Bicycle", "BoxingGloves", "PunchingBag", "SpeedBag", "Mouthguard", "ShinGuards", "KneePads", "ElbowPads", "ShoulderPads", "ChestProtector", "Jockstrap", "Cup", "Goggles", "SwimCap", "Snorkel", "Fins", "LifeJacket", "Harness", "Carabiner", "ClimbingRope", "ChalkBag", "Mat", "YogaMat", "GymMat", "Barbell", "WeightPlate", "JumpRope", "ResistanceBand", "PullUpBar", "Bench", "RelayBaton", "StartingBlock", "Javelin", "Discus", "ShotPut", "Hammer", "VaultingPole", "Bow", "Arrow", "Quiver", "Target", "ArcheryTarget", "Tee", "GolfTee", "GolfBag", "CaddieCart", "Stumps", "Bails", "Wicket", "Pads", "BattingGloves", "CatcherMitt", "Base", "HomePlate", "Stopwatch", "Scoreboard", "Cone", "AgilityLadder", "Flag", "CornerFlag"},
    ["Perlengkapan Sekolah"] = {"Pensil", "Pulpen", "Penghapus", "Penggaris", "Rautan", "Spidol", "Buku Tulis", "Buku Catatan", "Tas Sekolah", "Kertas HVS", "Stapler", "Stabilo", "Papan Tulis", "Kapur Tulis", "Crayon", "Lem Kertas", "Selotip", "Jangka", "Kalkulator", "Correction Tape", "Tempat Pensil", "Pensil Warna", "Gunting Kertas", "Buku Gambar", "Isi Stapler", "Map Dokumen", "Binder", "Amplop", "Kertas Karton", "Cat Air", "Kuas", "Penggaris Segitiga", "Busur Derajat", "Mistar", "Pita Ukur", "Globe", "Peta", "Atlas", "Kamus", "Ensiklopedia", "Papan Clipboard", "Whiteboard", "Spidol Whiteboard", "Penghapus Whiteboard", "Pensil Mekanik 0.3", "Pensil Mekanik 0.5", "Pensil Mekanik 0.7", "Pensil Mekanik 0.9", "Isi Pensil HB", "Isi Pensil 2B", "Isi Pensil 4B", "Penghapus Tombow", "Penghapus Faber Castell", "Penghapus Staedtler", "Stabilo Boss", "Stabilo Point", "Stabilo Swing Cool", "Spidol Snowman", "Spidol Artline", "Spidol Pilot", "Pilot V7", "Pilot V5", "Pilot Hi-Tecpoint", "Uni Jetstream", "Uni Ball Signo", "Muji Gel Pen", "Zebra Sarasa", "Pentel Energel", "Rotring Rapidograph", "Staedtler Triplus", "Faber Castell Grip", "Lamy Safari", "Pilot Metropolitan", "Kaweco Sport", "TWSBI Eco", "Platinum Preppy", "Sailor Compass", "Pentel Graphgear", "Rotring 500", "Staedtler Mars", "Faber Castell 9000", "General's Sketch", "Derwent Graphic", "Staedtler Lumograph", "Pencil", "Notebook", "Eraser", "Ruler", "Backpack", "Scissors", "Marker", "Glue", "Compass", "Highlighter", "Pen", "BallpointPen", "GelPen", "FountainPen", "MechanicalPencil", "ColoredPencils", "Crayons", "Pastels", "Paintbrush", "Watercolors", "AcrylicPaint", "Sketchbook", "Folder", "Portfolio", "Paper", "LooseLeaf", "GraphPaper", "IndexCards", "StickyNotes", "Planner", "Agenda", "Calendar", "Textbook", "Workbook", "Dictionary", "Thesaurus", "Calculator", "GraphingCalculator", "Protractor", "SetSquare", "Stencil", "Sharpener", "PencilCase", "PencilPouch", "Lunchbox", "Thermos", "WaterBottle", "Tape", "ScotchTape", "MaskingTape", "GlueStick", "Staples", "PaperClips", "BinderClips", "Pushpins", "Thumbtacks", "RubberBands", "HolePunch", "DryEraseMarker", "Chalk", "Chalkboard", "Clipboard", "BookCover", "Bookmark", "Flashcards", "USBDrive", "Laptop", "Tablet", "Headphones", "Earbuds", "Charger", "LabCoat", "SafetyGoggles", "Apron", "ArtSmock", "ToteBag", "GymBag", "Lock", "CombinationLock", "IDCard", "Lanyard", "HandSanitizer", "Tissues", "Wipes", "CorrectionTape", "WhiteOut", "EraserCap", "Divider", "Label", "Sticker", "Stamp", "InkPad", "MagnifyingGlass", "Microscope"},
    ["Permata, Batu, dan Logam"] = {"Berlian", "Emas", "Perak", "Tembaga", "Besi", "Platina", "Safir", "Ruby", "Zamrud", "Giok", "Mutiara", "Batu Akik", "Batu Opal", "Kuningan", "Perunggu", "Aluminium", "Batu Kecubung", "Batu Pirus", "Marmer", "Granit", "Timah", "Seng", "Nikel", "Titanium", "Baja", "Batu Kapur", "Batu Apung", "Batu Pasir", "Batu Obsidian", "Batu Basalt", "Batu Granit", "Batu Marmer", "Batu Onyx", "Batu Jasper", "Batu Topaz", "Batu Zircon", "Batu Moonstone", "Batu Labradorite", "Batu Malachite", "Batu Lapis Lazuli", "Merkuri", "Lithium", "Kobalt", "Mangan", "Kromium", "Wolfram", "Molibdenum", "Vanadium", "Germanium", "Diamond", "Gold", "Silver", "Emerald", "Granite", "Quartz", "Copper", "Platinum", "Sapphire", "Amethyst", "Topaz", "Opal", "Pearl", "Garnet", "Peridot", "Aquamarine", "Turquoise", "Jade", "Onyx", "Obsidian", "Agate", "Jasper", "Malachite", "LapisLazuli", "Tourmaline", "Zircon", "Spinel", "Tanzanite", "Alexandrite", "Citrine", "Morganite", "Moonstone", "Sunstone", "Labradorite", "Amber", "Coral", "Beryl", "Chrysoberyl", "Feldspar", "Mica", "Calcite", "Gypsum", "Talc", "Fluorite", "Pyrite", "FoolsGold", "Galena", "Hematite", "Magnetite", "Bauxite", "Limestone", "Sandstone", "Marble", "Slate", "Basalt", "Shale", "Pumice", "Flint", "Chalk", "Coal", "Peat", "Gneiss", "Schist", "Quartzite", "Diorite", "Gabbro", "Andesite", "Rhyolite", "Travertine", "Dolomite", "Soapstone", "Alabaster", "Iron", "Steel", "StainlessSteel", "Aluminum", "Bronze", "Brass", "Tin", "Lead", "Zinc", "Nickel", "Cobalt", "Chromium", "Manganese", "Magnesium", "Tungsten", "Mercury", "Uranium", "Plutonium", "Sodium", "Potassium", "Calcium", "Silicon", "Gallium", "Bismuth", "Palladium", "Rhodium", "Iridium", "Osmium"},
    ["Restoran Cepat Saji"] = {"McDonalds", "KFC", "Burger King", "Pizza Hut", "Dominos Pizza", "Subway", "A&W", "Wendys", "Popeyes", "Jollibee", "Taco Bell", "Wingstop", "Dairy Queen", "Texas Chicken", "Hoka Hoka Bento", "Richeese Factory", "Marugame Udon", "Pepper Lunch", "Carls Jr", "Shake Shack", "Five Guys", "Hardees", "Churchs Chicken", "Panda Express", "Yoshinoya", "Solaria", "Es Teler 77", "Bakmi GM", "CFC", "DCost", "Mie Gacoan", "Geprek Bensu", "Kopi Kenangan", "Fore Coffee", "Janji Jiwa", "Kopi Janji Jiwa", "Starbucks", "J.Co", "Chatime", "Gong Cha", "Tiger Sugar", "Xing Fu Tang", "Mie Ayam", "Warteg", "Ramen Ichiran", "Ramen Ippudo", "Ramen Fuunji", "Ramen Nagi", "Ramen Jiro", "Yoshinoya Beef Bowl", "Sukiya Beef Bowl", "Matsuya Beef Bowl", "Nakau", "Tenya Tempura", "Ootoya", "Denny's Japan", "Gusto", "Royal Host", "Jonathan", "Bamiyan", "Cocos", "Saizeriya", "Volks", "Bikkuri Donkey", "Lucky Pierrot", "Lotteria", "Lotteria Japan", "Moss Burger", "First Kitchen", "Freshness Burger", "Dom Dom Burger", "Makudonarudo", "KFC Japan", "Mister Donut", "Krispy Kreme Japan", "31 Ice Cream", "Baskin Robbins Japan", "Cold Stone Japan", "Swensen's", "Dairy Queen Asia", "A&W Malaysia", "OldTown White Coffee", "Marrybrown", "Ayamas", "Secret Recipe", "Nando's", "Chicken Rice Shop", "Kenny Rogers", "Popeyes Malaysia", "BurgerKing", "Dominos", "PizzaHut", "TacoBell", "Chipotle", "ChickFilA", "FiveGuys", "InNOut", "ShakeShack", "Sonic", "Arbys", "DairyQueen", "JackInTheBox", "CarlsJr", "WhiteCastle", "JimmyJohns", "JerseyMikes", "FirehouseSubs", "Quiznos", "PaneraBread", "PandaExpress", "LittleCaesars", "PapaJohns", "MarcoPizza", "BuffaloWildWings", "RaisingCanes", "Zaxbys", "Bojangles", "ChurchsChicken", "ElPolloLoco", "DelTaco", "Qdoba", "MoesSouthwestGrill", "Culvers", "Whataburger", "Checkers", "Rallys", "SteakNShake", "Freddys", "Smashburger", "Fatburger", "AandW", "LongJohnSilvers", "CaptainDs", "KrispyKreme", "Dunkin", "TimHortons", "BaskinRobbins", "ColdStone", "JambaJuice", "SmoothieKing", "AuntieAnnes", "Cinnabon", "WetzelPretzels", "Nandos", "Greggs", "PretAManger", "Leon", "Wimpy", "Supermacs", "MosBurger", "Sukiya", "Matsuya", "CocoIchibanya", "MaxBurgers", "Quick", "Telepizza", "Nordsee", "Hesburger", "BurgerFuel", "Oporto", "HungryJacks", "RedRooster", "GuzmanYGomez", "Zambrero", "Grilld", "HalalGuys", "Charleys", "Sbarro", "VillaItalianKitchen", "NathanFamous", "Wienerschnitzel", "HotDogOnAStick", "BostonMarket", "Krystal", "Braum", "CookOut", "TacoCabana", "TacoJohn", "Pancheros"},
    ["Rutinitas Pagi"] = {"Bangun Tidur", "Cuci Muka", "Sikat Gigi", "Mandi", "Sarapan", "Minum Kopi", "Minum Teh", "Minum Air Putih", "Merapikan Tempat Tidur", "Berpakaian", "Memakai Sepatu", "Berdoa", "Pemanasan", "Olahraga Pagi", "Jogging", "Cek HP", "Cek Berita", "Cek Cuaca", "Menyiapkan Tas", "Berangkat Kerja", "Berangkat Sekolah", "Menyiapkan Sarapan", "Memakai Seragam", "Merapikan Rambut", "Buka Jendela", "Berpamitan", "Menyalakan Lampu", "Regangkan Badan", "Memasak", "Mencuci Piring", "Menyapu", "Mengepel", "Menyiram Tanaman", "Memberi Makan Hewan", "Mengambil Koran", "Memanaskan Motor", "Isi BBM", "Naik Angkot", "Naik Bus", "Stretching", "Foam Rolling", "Cold Shower", "Contrast Shower", "Wim Hof Breathing", "Box Breathing", "Pranayama", "Sun Salutation", "Morning Flow Yoga", "HIIT Morning", "Tabata", "Jump Rope", "Shadow Boxing", "Push Up Challenge", "Sit Up Challenge", "Plank Challenge", "Wall Sit", "Squat Morning", "Lunge Walking", "Hip Flexor Stretch", "Hamstring Stretch", "Thoracic Spine Stretch", "Neck Roll", "Shoulder Roll", "Wrist Circle", "Ankle Circle", "Gratitude Journal", "Affirmation", "Vision Board Review", "Goal Setting", "To-Do List", "Priority Planning", "Time Blocking", "Meal Prep", "Prep Lunch Box", "Infuse Water", "Make Smoothie", "Bullet Journal", "Morning Pages", "Read 10 Pages", "Listen Podcast", "Mindfulness Walk", "Nature Walk", "Barefoot Walk", "Sun Gazing", "Cold Plunge", "Sauna Morning", "WakeUp", "BrushTeeth", "Shower", "GetDressed", "EatBreakfast", "PackBag", "CheckSchedule", "Stretch", "DrinkWater", "LeaveHouse", "TurnOffAlarm", "HitSnooze", "OpenCurtains", "MakeBed", "WashFace", "Skincare", "Moisturize", "ApplySunscreen", "CombHair", "BrushHair", "StyleHair", "Shave", "PutOnDeodorant", "ApplyMakeup", "PutOnShoes", "TieShoelaces", "PutOnWatch", "GrabKeys", "GrabWallet", "GrabPhone", "UnplugPhone", "CheckMessages", "CheckEmail", "ReadNews", "CheckWeather", "Meditate", "Pray", "Journal", "Exercise", "Workout", "GoForARun", "DoYoga", "Pushups", "TakeVitamins", "TakeMedicine", "BrewCoffee", "MakeTea", "PourCereal", "MakeToast", "FryEggs", "EatFruit", "WashDishes", "WipeCounter", "FeedPets", "WalkDog", "WaterPlants", "TakeOutTrash", "LockDoor", "SetAlarm", "StartCar", "PutOnSeatbelt", "Commute", "CatchBus", "WalkToSchool", "WalkToWork", "CheckMirror", "Floss", "UseMouthwash", "PutOnGlasses", "PutInContacts", "IronClothes", "ChooseOutfit", "PackLunch", "FillWaterBottle", "CheckBackpack", "TieTie", "ButtonShirt", "ZipJacket", "PutOnCoat", "GrabUmbrella", "TurnOffLights", "CloseWindows", "SayGoodbye", "KissFamily", "CheckTraffic", "PutOnHeadphones", "PlayMusic", "ListenToPodcast", "ReviewToDoList", "SetGoals", "BreatheDeeply", "Smile", "StepOutside", "CheckMailbox", "WalkDownstairs", "UseRestroom", "WashHands", "DryHands", "PutOnSocks", "GrabLaptop"},
    ["Senjata"] = {"Pedang", "Tombak", "Busur Panah", "Belati", "Pistol", "Senapan", "Kapak", "Panah", "Keris", "Golok", "Parang", "Katana", "Tameng", "Ranjau", "Granat", "Bumerang", "Nunchaku", "Kapak Perang", "Cambuk", "Pedang Kayu", "Anak Panah", "Senapan Mesin", "Senjata Nuklir", "Bom", "Rudal", "Torpedo", "Meriam", "Artileri", "Bazoka", "Sniper", "Shotgun", "Pistol Air", "Panah Busur", "Tombak Pendek", "Pedang Panjang", "Belati Kecil", "Rencong", "Celurit", "Badik", "Klewang", "Mandau", "Sumpit", "Trisula", "Gada", "Flail", "Mace", "Halberd", "Pike", "Crossbow", "Slingshot", "Poleaxe", "Bill Hook", "Voulge", "Spontoon", "Partisan", "Ranseur", "Berdiche", "Fauchard", "Glaive", "Glaive-Guisarme", "Naginata", "Yari", "Nagamaki", "Ji Weapon", "Qiang Spear", "Dagger-Axe", "Bladed Staff", "War Scythe", "Scythe", "Sickle", "Hook Sword", "Nine-Ring Sword", "Jian Sword", "Dao Sword", "Tiger Hook Sword", "Urumi Sword", "Khanda Sword", "Talwar", "Khopesh", "Falcata", "Kopis", "Makhaira", "Xiphos", "Gladius", "Spatha", "Falchion", "Saber", "Cutlass", "Espada Ropera", "Rapier", "Estoc", "Zweihander", "Flamberge", "Claymore", "Broadsword", "Longsword", "Bastard Sword", "Hand-and-a-half", "Great Sword", "Kriegsmesser", "Messer", "Sword", "Bow", "Shield", "Dagger", "Spear", "Axe", "Sabre", "Scimitar", "Greatsword", "Shortsword", "Knife", "Switchblade", "ButterflyKnife", "Machete", "Tomahawk", "Hatchet", "BattleAxe", "Lance", "Javelin", "Trident", "Harpoon", "Morningstar", "Warhammer", "Club", "Cudgel", "Baton", "Staff", "Quarterstaff", "BoStaff", "Sai", "Kunai", "Shuriken", "ThrowingStar", "Blowgun", "Dart", "Boomerang", "Whip", "Bullwhip", "Chain", "Garrote", "BrassKnuckles", "Gauntlet", "Revolver", "Rifle", "SniperRifle", "MachineGun", "SubmachineGun", "AssaultRifle", "Carbine", "Musket", "Flintlock", "Blunderbuss", "Cannon", "Mortar", "Howitzer", "Bazooka", "RocketLauncher", "GrenadeLauncher", "Grenade", "Flashbang", "SmokeGrenade", "Landmine", "ClaymoreMine", "Dynamite", "C4", "Missile", "ICBM", "LaserGun", "PlasmaRifle", "Phaser", "Blaster", "Lightsaber", "RayGun", "Taser", "StunGun", "PepperSpray", "Trebuchet", "Catapult", "Ballista", "BatteringRam", "SiegeTower", "Net", "Bola", "Caltrops"},
    ["Serangga"] = {"Kupu-Kupu", "Lebah", "Semut", "Nyamuk", "Lalat", "Kecoa", "Belalang", "Capung", "Kumbang", "Ulat", "Rayap", "Tawon", "Kutu", "Ngengat", "Kepik", "Laron", "Belalang Sembah", "Capung Jarum", "Kumbang Badak", "Semut Rangrang", "Semut Merah", "Semut Hitam", "Lebah Madu", "Lebah Bumble", "Kutu Busuk", "Ulat Bulu", "Jangkrik", "Kutu Daun", "Kumbang Kotoran", "Walang Sangit", "Tonggeret", "Kutu Rambut", "Pinjal", "Tungau", "Wereng", "Penggerek", "Kumbang Kelapa", "Lalat Buah", "Nyamuk Aedes", "Nyamuk Malaria", "Kupu-Kupu Monark", "Kupu-Kupu Raja", "Firefly", "Kunang-Kunang", "Stick Insect", "Kecoa Madagaskar", "Kecoa Jerman", "Kecoa Amerika", "Kecoa Oriental", "Kecoa Cokelat", "Belalang Daun", "Belalang Ranting", "Belalang Stik", "Tongkat Serangga", "Daun Walkingstick", "Phasmatodea", "Praying Mantis Orchid", "Praying Mantis Spiny", "Giant Mantis", "Bidadari Mantis", "Eriocheir Sinensis", "Kumbang Rusa", "Kumbang Tanduk", "Kumbang Jerapah", "Kumbang Gergaji", "Kumbang Pelangi", "Kumbang Biru", "Kumbang Metalik", "Kumbang Emas", "Kumbang Kulit", "Kumbang Bubuk", "Kumbang Tepung", "Kumbang Biji", "Kumbang Daun", "Kumbang Teripang", "Kumbang Air", "Kumbang Dung", "Scarab Beetle", "Tiger Beetle", "Bombardier Beetle", "Blister Beetle", "Firefly Beetle", "Click Beetle", "Longhorn Beetle", "Weevil", "Bark Beetle", "Borer Beetle", "Jewel Beetle", "Tortoise Beetle", "Leaf Beetle", "Flea Beetle", "Froghopper", "Leafhopper", "Planthopper", "Ant", "Bee", "Beetle", "Moth", "Dragonfly", "Grasshopper", "Ladybug", "Wasp", "Spider", "Cricket", "Butterfly", "Mosquito", "Fly", "Housefly", "FruitFly", "Horsefly", "Cockroach", "Termite", "Flea", "Louse", "Tick", "Mite", "Scorpion", "Centipede", "Millipede", "Caterpillar", "Grub", "Maggot", "Larva", "Pupa", "Cocoon", "Chrysalis", "Hornet", "Yellowjacket", "Bumblebee", "Honeybee", "CarpenterAnt", "FireAnt", "LeafcutterAnt", "BulletAnt", "PrayingMantis", "StickBug", "LeafInsect", "Cicada", "Aphid", "Bedbug", "StinkBug", "AssassinBug", "WaterStrider", "Backswimmer", "GiantWaterBug", "JuneBug", "DungBeetle", "RhinocerosBeetle", "StagBeetle", "LightningBug", "Earwig", "Silverfish", "Mayfly", "Damselfly", "Caddisfly", "Stonefly", "Dobsonfly", "Lacewing", "Antlion", "Thrips", "ScaleInsect", "Mealybug", "Whitefly", "Gnat", "Midge", "Sandfly", "TsetseFly", "Botfly", "Blowfly", "CraneFly", "Hoverfly", "RobberFly", "Tarantula", "BlackWidow", "BrownRecluse", "WolfSpider", "JumpingSpider", "DaddyLonglegs", "OrbWeaver", "HuntsmanSpider", "TrapdoorSpider", "PillBug", "RolyPoly", "Woodlouse", "Slug", "Snail", "Earthworm", "Leech", "Katydid", "Locust", "BollWeevil"},
    ["Tempat di Alam"] = {"Hutan", "Gunung", "Pantai", "Sungai", "Danau", "Gurun", "Lembah", "Gua", "Pulau", "Rawa", "Bukit", "Laut", "Samudra", "Tebing", "Ngarai", "Muara", "Teluk", "Selat", "Padang Savana", "Padang Rumput", "Hutan Hujan", "Hutan Bakau", "Air Terjun", "Kawah Gunung", "Gurun Pasir", "Padang Salju", "Kutub", "Tundra", "Taiga", "Stepa", "Fjord", "Delta", "Laguna", "Atol", "Terumbu Karang", "Palung Laut", "Kepulauan", "Semenanjung", "Dataran Tinggi", "Dataran Rendah", "Perbukitan", "Pegunungan", "Lembah Rift", "Oasis", "Hutan Mangrove", "Rawa Gambut", "Lubang Biru", "Gua Bawah Laut", "Cenote", "Dolina", "Polye", "Karst Tower", "Cockpit Karst", "Fenglin Karst", "Shilin Stone Forest", "Pinnacle Karst", "Fluted Karst", "Bowtie Karst", "Phreatic Cave", "Vadose Cave", "Lava Tube", "Ice Cave", "Wind Cave", "Show Cave", "Wild Cave", "Dark Zone Cave", "Twilight Zone Cave", "Anchialine Cave", "Blue Hole", "Sea Cave", "Arch Cave", "Talus Cave", "Boulder Cave", "Sandstone Cave", "Conglomerate Cave", "Gypsum Cave", "Salt Cave", "Nitrate Cave", "Mine Tunnel", "Adit", "Drift", "Stope", "Sump", "Resurgence", "Swallet", "Swallow Hole", "Ponor", "Estavelle", "Karst Spring", "Vauclusian Spring", "Artesian Spring", "Thermal Spring", "Sulfur Spring", "Geyser Basin", "Fumarole", "Solfatara", "Mud Pot", "Forest", "Canyon", "Waterfall", "Glacier", "Desert", "Meadow", "Volcano", "Valley", "Reef", "Cave", "Mountain", "Hill", "Peak", "Summit", "Ridge", "Cliff", "Escarpment", "Plateau", "Mesa", "Butte", "Plain", "Prairie", "Savanna", "Steppe", "Jungle", "Rainforest", "Woods", "Grove", "Thicket", "Swamp", "Marsh", "Bog", "Wetland", "Bayou", "Dune", "SandDune", "Beach", "Coast", "Shore", "Shoreline", "Coastline", "Peninsula", "Island", "Archipelago", "Atoll", "Islet", "Cape", "Headland", "Bay", "Gulf", "Cove", "Inlet", "Strait", "Channel", "Ocean", "Sea", "Lake", "Pond", "Lagoon", "River", "Stream", "Creek", "Brook", "Tributary", "Estuary", "Rapids", "Gorge", "Ravine", "Chasm", "Abyss", "Cavern", "Grotto", "Sinkhole", "HotSpring", "Geyser", "Crater", "Caldera", "LavaField", "Iceberg", "IceSheet", "Snowfield", "Badlands", "SaltFlat", "Mudflat", "TidePool", "CoralReef", "KelpForest", "Mangrove", "BambooForest", "RedwoodForest", "PineForest", "AlpineMeadow", "Horizon", "Wilderness"},
    ["Benda di Alam"] = {"Batu", "Tanah", "Pasir", "Air", "Lumpur", "Kerikil", "Batu Karang", "Lumut", "Daun Kering", "Ranting", "Kayu", "Akar", "Biji", "Benih", "Bunga Liar", "Rumput", "Ilalang", "Pakis", "Jamur", "Lumut Basah", "Duri", "Kulit Kayu", "Sarang Burung", "Sarang Semut", "Sarang Lebah", "Telur Burung", "Bulu Burung", "Cangkang Siput", "Kerang", "Batu Sungai", "Kerikil Sungai", "Pasir Pantai", "Batu Laut", "Rumput Laut", "Karang", "Kayu Apung", "Daun Teratai", "Lumpur Rawa", "Tanah Liat", "Batu Obsidian", "Kristal Batu", "Fosil", "Batu Meteor", "Es Pegunungan", "Salju", "Embun", "Embun Beku", "Kabut", "Debu Tanah", "Batu Besar", "Pasir Halus", "Batu Granit", "Batu Marmer", "Batu Kapur", "Mineral", "Kristal Kuarsa", "Tanah Humus", "Daun Hijau", "Buah Hutan", "Getah Pohon", "Serbuk Sari", "Benalu", "Lumut Kerak", "Ganggang", "Alga", "Tanah Vulkanik", "Abu Vulkanik", "Belerang", "Batu Api", "Batu Pasir", "Pita Karst", "Stalaktit Batu Kapur", "Stalagmit Batu Kapur", "Kolom Gua", "Draperi Gua", "Tirai Gua", "Heliktit", "Moonmilk", "Cave Pearl", "Boxwork", "Popcorn Gua", "Lunar Milk", "Rimstone", "Gour", "Speleothem", "Cave Coral", "Cave Flower", "Cave Bacon", "Cave Ribbon", "Cave Shield", "Cave Balloon", "Aragonit Jarum", "Calcite Rafts", "Calcite Crystals", "Selenite Crystal", "Gypsum Flower", "Anthodite", "Excentrique", "Erratic Boulder", "Glacial Erratic", "Roche Moutonnee", "Drumlin", "Kame", "Esker", "Moraine", "Lateral Moraine", "Medial Moraine", "Ground Moraine", "Terminal Moraine", "Recessional Moraine", "Push Moraine", "Ablation Till", "Lodgement Till", "Meltwater", "Proglacial Lake", "Kettle Lake", "Pingo", "Palsa", "Polygon Ground", "Sorted Circle", "Stone Stripe"},
    ["Permainan Video"] = {"Minecraft", "Roblox", "Fortnite", "PUBG", "Free Fire", "Mobile Legends", "Valorant", "Among Us", "Genshin Impact", "Honkai Star Rail", "Grand Theft Auto V", "Red Dead Redemption 2", "God of War", "The Last of Us", "Elden Ring", "Cyberpunk 2077", "The Witcher 3", "Apex Legends", "Overwatch 2", "Counter-Strike 2", "Clash Royale", "Clash of Clans", "Call of Duty", "EA Sports FC", "Super Mario Bros", "The Legend of Zelda", "Pokemon", "Stardew Valley", "Terraria", "Hollow Knight", "Celeste", "Undertale", "Cuphead", "Hades", "Dead Cells", "Sekiro", "Dark Souls", "Resident Evil", "Devil May Cry", "Street Fighter", "Mortal Kombat", "Tekken", "FIFA", "NBA 2K", "WWE", "Subway Surfers", "Temple Run", "Candy Crush", "Angry Birds", "Dota 2", "League of Legends", "Rocket League", "Fall Guys", "It Takes Two", "A Way Out", "Sims 4", "Animal Crossing", "Kirby", "Donkey Kong", "Metroid", "Halo", "Doom", "Wolfenstein", "Bioshock", "Half-Life", "Portal", "Left 4 Dead", "Team Fortress 2", "Borderlands", "Fallout", "Skyrim", "Oblivion", "Mass Effect", "Dragon Age", "Persona 5", "Final Fantasy", "Kingdom Hearts", "Chrono Trigger", "Earthbound", "Fire Emblem", "Xenoblade Chronicles", "Baldur's Gate 3", "Starfield", "Hogwarts Legacy", "Atomic Heart", "High on Life", "The Calisto Protocol", "A Plague Tale Requiem", "Return to Monkey Island", "Neon White", "Sifu", "Ghostwire Tokyo", "Stranger of Paradise", "Babylon's Fall", "Triangle Strategy", "Chocobo GP", "Kirby and the Forgotten Land", "Mario Strikers Battle League", "Switch Sports", "Pokemon Legends Arceus", "Pokemon Scarlet and Violet", "Splatoon 3", "Xenoblade Chronicles 3", "Fire Emblem Engage", "Metroid Dread", "Bayonetta 3", "Advance Wars Reboot Camp", "Front Mission 1st", "Live A Live", "Star Ocean The Divine Force", "Tales of Arise", "Scarlet Nexus", "Astria Ascending", "Encased", "Humankind", "Old World", "Norland", "Songs of Conquest", "Hero's Hour", "Wartales", "Dune Spice Wars", "Age of Wonders 4", "Victoria 3", "Knights of Honor 2", "Manor Lords", "Songs of Syx", "Terra Nil", "Tetris", "Zelda", "GrandTheftAuto", "RedDeadRedemption", "TheWitcher", "Cyberpunk", "EldenRing", "DarkSouls", "Bloodborne", "GodOfWar", "TheLastOfUs", "Uncharted", "SpiderMan", "HorizonZeroDawn", "GhostOfTsushima", "Overwatch", "ApexLegends", "CallOfDuty", "CounterStrike", "Battlefield", "RainbowSixSiege", "Destiny", "Warframe", "Quake", "HalfLife", "MassEffect", "DragonAge", "BaldursGate", "Diablo", "WorldOfWarcraft", "LeagueOfLegends", "Dota", "Starcraft", "Civilization", "AgeOfEmpires", "SimCity", "TheSims", "AnimalCrossing", "StardewValley", "HarvestMoon", "MarioKart", "SuperMarioOdyssey", "SuperSmashBros", "DonkeyKong", "Splatoon", "Sonic", "StreetFighter", "MortalKombat", "GuiltyGear", "RocketLeague", "NBA2K", "Madden", "GranTurismo", "Forza", "NeedForSpeed", "AssassinsCreed", "FarCry", "WatchDogs", "ResidentEvil", "SilentHill", "DeadSpace", "Outlast", "Phasmophobia", "AmongUs", "FallGuys", "HollowKnight", "DeadCells", "SlayTheSpire", "Subnautica", "NoMansSky", "Rust", "ARK", "DayZ", "Valheim", "Palworld", "GenshinImpact", "HonkaiStarRail", "FinalFantasy"},
    ["Warna"] = {"Merah", "Biru", "Kuning", "Hijau", "Hitam", "Putih", "Oranye", "Ungu", "Cokelat", "Abu-Abu", "Emas", "Perak", "Merah Muda", "Biru Muda", "Biru Tua", "Hijau Muda", "Hijau Tua", "Merah Tua", "Kuning Cerah", "Abu-Abu Tua", "Putih Tulang", "Hijau Toska", "Biru Langit", "Toska", "Magenta", "Cyan", "Violet", "Indigo", "Marun", "Krem", "Lavender", "Salmon", "Coral", "Turquoise", "Aqua", "Lime", "Olive", "Teal", "Navy", "Burgundy", "Maroon", "Beige", "Khaki", "Ivory", "Charcoal", "Slate", "Mustard", "Amber", "Scarlet", "Crimson", "Zaffre", "Malachite", "Viridian", "Hooker's Green", "Phthalo Green", "Cadmium Green", "Sap Green", "Terre Verte", "Cobalt Green", "Chrome Green", "Emerald Green", "Paris Green", "Prussian Blue", "Cerulean", "Cobalt Blue", "Ultramarine", "Phthalo Blue", "Manganese Blue", "Cyan Blue", "Dodger Blue", "Cornflower Blue", "Steel Blue", "Cadet Blue", "Powder Blue", "Baby Blue", "Alice Blue", "Columbia Blue", "Cambridge Blue", "Denim Blue", "Sapphire", "Lapis Lazuli", "Cobalt Violet", "Dioxazine Purple", "Quinacridone Violet", "Mars Violet", "Cadmium Red", "Vermilion", "Venetian Red", "English Red", "Indian Red", "Mars Red", "Cadmium Orange", "Chrome Orange", "Mars Orange", "Yellow Ochre", "Raw Sienna", "Burnt Sienna", "Raw Umber", "Burnt Umber", "Van Dyke Brown", "Bistre", "Sepia", "Red", "Blue", "Green", "Yellow", "Purple", "Orange", "Pink", "Black", "White", "Brown", "Gray", "Grey", "Aquamarine", "Cobalt", "SkyBlue", "BabyBlue", "RoyalBlue", "Periwinkle", "Ruby", "Cherry", "Rose", "Peach", "Apricot", "Tangerine", "Gold", "Golden", "Lemon", "Canary", "Chartreuse", "Emerald", "Jade", "Mint", "Sage", "ForestGreen", "HunterGreen", "SeaGreen", "KellyGreen", "Lilac", "Plum", "Orchid", "Mauve", "Fuchsia", "HotPink", "Blush", "RoseGold", "Tan", "Taupe", "Cream", "OffWhite", "Eggshell", "Pearl", "Silver", "Ebony", "JetBlack", "Onyx", "Obsidian", "Mahogany", "Chestnut", "Chocolate", "Coffee", "Caramel", "Bronze", "Copper", "Rust", "Terracotta", "Ochre", "Sienna", "Umber", "Sand", "Vanilla", "Snow", "Ash"},
    ["Bangunan dan Tempat"] = {"Rumah", "Apartemen", "Gedung", "Sekolah", "Rumah Sakit", "Mall", "Pasar", "Stasiun", "Bandara", "Pelabuhan", "Gereja", "Masjid", "Kuil", "Museum", "Perpustakaan", "Hotel", "Restoran", "Kantor", "Pabrik", "Gudang", "Penjara", "Istana", "Benteng", "Menara", "Jembatan", "Terowongan", "Stadion", "Bioskop", "Taman", "Kebun Binatang", "Rumah Sakit Jiwa", "Universitas", "Laboratorium", "Apotek", "Bank", "Kantor Polisi", "Pemadam Kebakaran", "Balai Kota", "Kedutaan", "Markas Militer", "Pelabuhan Udara", "Terminal Bus", "Pasar Tradisional", "Supermarket", "Minimarket", "Rumah Makan", "Warung", "Kafe", "Salon", "Spa", "Gym", "Kolam Renang", "Lapangan Olahraga", "Taman Bermain", "Kebun Raya", "Hutan Kota", "Pemakaman", "Pantai Wisata", "Pegunungan", "Danau Wisata", "Air Terjun", "Colosseum Roma", "Big Ben", "Menara Eiffel", "Menara Pisa", "Tembok China", "Taj Mahal", "Piramida Giza", "Sphinx", "Angkor Wat", "Borobudur", "Prambanan", "Tanah Lot", "Pura Besakih", "Keraton Yogyakarta", "Keraton Solo", "Istana Merdeka", "Istana Negara", "Gedung Sate", "Gedung MPR", "Gedung DPR", "Monas", "Museum Nasional", "Museum Fatahillah", "Museum Tekstil", "Museum Wayang", "Museum Sejarah Jakarta", "Museum MH Thamrin", "Tugu Proklamasi", "Tugu Pahlawan", "Taman Mini Indonesia Indah", "Ancol", "Dunia Fantasi", "Sea World", "Waterbom", "Trans Studio", "Kidzania", "Timezone Pusat", "Markas Besar TNI", "Polda Metro Jaya", "Mahkamah Agung", "Mahkamah Konstitusi", "Komisi Yudisial", "KPK", "BPK"},
    ["Barang di Dalam Koper"] = {"Baju", "Celana", "Pakaian Dalam", "Kaos Kaki", "Sepatu", "Sandal", "Handuk", "Sabun", "Sampo", "Sikat Gigi", "Pasta Gigi", "Parfum", "Deodoran", "Kosmetik", "Kaca Mata", "Buku", "Laptop", "Charger", "Kabel USB", "Adaptor", "Payung", "Jaket", "Topi", "Syal", "Dompet", "Paspor", "Tiket", "Obat-obatan", "Plester", "Gunting Kuku", "Sisir", "Cermin Kecil", "Pembalut", "Kondom", "Sunscreen", "Lotion", "Krim Wajah", "Masker Wajah", "Earphone", "Power Bank", "Kamera", "Memory Card", "Baju Tidur", "Sandal Hotel", "Tisu", "Kantong Plastik", "Kunci Gembok", "Label Koper", "Bantal Leher", "Penutup Mata", "Baju Formal", "Baju Kasual", "Baju Pantai", "Baju Olahraga", "Baju Tidur Travel", "Celana Panjang Formal", "Celana Kasual", "Celana Pantai", "Celana Olahraga", "Rok Travel", "Gaun", "Cardigan Travel", "Jaket Kulit", "Windbreaker", "Raincoat Lipat", "Poncho", "Buff Neck", "Sarung Tangan Travel", "Kaus Kaki Compression", "Flip Flop", "Sepatu Kasual", "Sepatu Formal Travel", "Sepatu Pantai", "Sepatu Olahraga Travel", "Sandal Gunung", "Dompet Travel", "Money Belt", "Neck Pouch", "RFID Wallet", "Travel Pillow", "Eye Mask Travel", "Ear Plug Travel", "Travel Blanket", "Packing Cube", "Compression Bag", "Laundry Bag", "Shoe Bag", "Toiletry Bag", "Makeup Pouch", "Electronic Pouch", "Adaptor Universal", "Multi Plug", "Surge Protector Travel", "Portable WiFi", "SIM Card Travel", "Travel Insurance Card", "Emergency Contact Card", "Photocopy KTP", "Photocopy Paspor"},
    ["Benda berwarna hitam"] = {"Arang", "Tinta", "Ban", "Aspal", "Batu Bara", "Kopi", "Coklat Hitam", "Panther", "Gagak", "Kelelawar", "Piano", "Spidol Hitam", "Papan Tulis", "Jas Malam", "Dasi Hitam", "Sepatu Hitam", "Tas Kulit Hitam", "Payung Hitam", "Handphone", "Remote TV", "Mouse Komputer", "Keyboard Hitam", "Kabel Listrik", "Pipa", "Besi Tua", "Karbon", "Grafit", "Obsidian", "Batu Hitam", "Tanah Vulkanik", "Kucing Hitam", "Anjing Hitam", "Kuda Hitam", "Beruang Hitam", "Gorila", "Harimau Hitam", "Biji Kopi", "Lada Hitam", "Wijen Hitam", "Semangka Berbiji Hitam", "Blackberry", "Anggur Hitam", "Plum", "Zaitun Hitam", "Kacang Hitam", "Piano Grand", "Piano Upright", "Piano Digital Hitam", "Papan Skateboard", "Gitam Hitam", "Amplifier Hitam", "Speaker Hitam", "Headphone Hitam", "Earphone Hitam", "Watch Hitam", "Jam Tangan Hitam", "Dompet Hitam", "Ikat Pinggang Hitam", "Kacamata Hitam Aviator", "Sunglasses Hitam", "Sunglass Wayfarers", "Topi Baseball Hitam", "Snapback Hitam", "Beanie Hitam", "Hoodie Hitam", "Jaket Kulit Hitam", "Blazer Hitam", "Sepatu Oxford Hitam", "Sepatu Pantofel Hitam", "Sepatu Boot Hitam", "Chelsea Boot Hitam", "Sepatu Platform Hitam", "Wedges Hitam", "High Heels Hitam", "Ankle Boot Hitam", "Sarung Tangan Tinju Hitam", "Dumbbell Hitam", "Kettlebell Hitam", "Resistance Band Hitam", "Yoga Mat Hitam", "Trampolin Hitam", "Tire Truck", "Aspal Baru", "Tar", "Minyak Bumi", "Batubara Antrasit", "Grafit Hitam", "Karbon Aktif", "Bijih Besi", "Bijih Mangan"},
    ["Benda berwarna kuning"] = {"Matahari", "Pisang", "Lemon", "Jeruk Nipis", "Jagung", "Mentega", "Telur Dadar", "Keju", "Nanas", "Mangga", "Papaya", "Bunga Matahari", "Marigold", "Dandelion", "Lampu Lalu Lintas", "Taksi", "Bus Sekolah", "Pensil", "Post-It", "Spidol Kuning", "Stabilo", "Helm Kuning", "Rompi Keselamatan", "Tanda Peringatan", "Emas", "Topaz", "Citrine", "Belerang", "Kunyit", "Jahe", "Saffron", "Honey Melon", "Star Fruit", "Loquat", "Pir Kuning", "Walabi", "Cheetah", "Singa", "Harimau", "Kucing Kuning", "Canary", "Finch", "Kupu-Kupu Kuning", "Bee", "Wasp", "Matahari Terbit", "Matahari Siang", "Matahari Terbenam", "Bulan Purnama", "Bintang Bercahaya", "Petir", "Aurora Borealis Kuning", "Lava Sulfur", "Gas Sulfur Dioksida", "Kabut Kuning", "Asap Kuning", "Debu Pasir Sahara", "Pasir Kuning", "Pasir Pantai Terang", "Batu Pasir Kuning", "Batu Flint", "Batu Oker", "Tanah Oker", "Tanah Kuning", "Lumpur Kuning", "Kunyit Bubuk", "Kari Bubuk", "Mustard", "Honey", "Sirup Maple", "Minyak Zaitun", "Mentega Cair", "Minyak Kelapa Sawit", "Kuning Telur", "Tepung Kuning Telur", "Pasta Kuning", "Mie Kuning", "Nanas Matang", "Belimbing Matang", "Durian", "Pepaya Matang", "Labu Kuning", "Jagung Manis", "Pisang Raja", "Pisang Mas", "Pisang Kepok", "Pisang Susu", "Banana Split", "Banana Bread", "Banana Cake"},
    ["Benda dari kayu"] = {"Meja", "Kursi", "Lemari", "Pintu", "Jendela", "Lantai Kayu", "Tangga", "Ranjang", "Rak Buku", "Papan Tulis", "Pensil", "Sumpit", "Sendok Kayu", "Spatula", "Mangkok Kayu", "Nampan", "Palet Kayu", "Bingkai Foto", "Pigura", "Patung Kayu", "Topeng Kayu", "Wayang", "Papan Catur", "Mainan Kayu", "Blok Bangunan", "Tongkat", "Tongkat Pramuka", "Stik Baseball", "Raket Badminton", "Busur Panah", "Panah", "Tombak Kayu", "Pegangan Kapak", "Gagang Pisau", "Gagang Palu", "Kandang Kayu", "Gubuk", "Rumah Kayu", "Jembatan Kayu", "Pagar Kayu", "Papan Selancar", "Dek Kapal", "Tong Kayu", "Peti Kayu", "Palka", "Kotak Musik", "Gitar", "Biola", "Cello", "Drum", "Marimba", "Xylophone", "Sarung Pedang Kayu", "Gagang Tombak", "Pegangan Kapak Kayu", "Staf Kayu", "Tongkat Dewa", "Wand Harry Potter", "Kayak Kayu", "Kano Kayu", "Perahu Canoe", "Sampan Kayu", "Dhow", "Proa", "Outrigger", "Canoe Polinesia", "Kapal Viking", "Longship", "Cog Medieval", "Carrack", "Galleon Kayu", "Frigate Kayu", "Ship of the Line", "Log Cabin", "Rumah Kayu Jati", "Rumah Kayu Merbau", "Rumah Kayu Ulin", "Rumah Kayu Kamper", "Rumah Panggung Kayu", "Rumah Gadang", "Rumah Joglo", "Rumah Limasan", "Rumah Bubungan Lima", "Rumah Limas", "Rumah Bali", "Rumah Batak", "Rumah Toraja", "Rumah Karo", "Rumah Minang", "Rumah Melayu", "Meja Kayu Jati", "Kursi Kayu Jepara", "Lemari Kayu Antik", "Lemari Kayu Jati"},
    ["Benda dari Logam"] = {"Paku", "Baut", "Mur", "Sekrup", "Palu", "Obeng", "Tang", "Kunci Pas", "Gunting", "Pisau", "Garpu", "Sendok", "Wajan", "Panci", "Tutup Panci", "Kulkas", "Mesin Cuci", "AC", "Kipas Angin", "Kompor Gas", "Tabung Gas", "Kunci", "Gembok", "Rantai", "Kawat", "Tembaga", "Aluminium", "Besi", "Baja", "Nikel", "Seng", "Timah", "Perak", "Emas", "Platinum", "Titanium", "Koin", "Medali", "Trofi", "Rel Kereta", "Badan Pesawat", "Kapal Besi", "Tangki", "Pipa Besi", "Tiang Besi", "Pintu Besi", "Brankas", "Helm Besi", "Zirah", "Pedang Besi", "Pistol", "Meriam", "Jembatan Besi", "Paku Rivet", "Paku Mur Baut", "Turnbuckle", "Clevis Pin", "Cotter Pin", "Split Pin", "Dowel Pin", "Roll Pin", "Spring Pin", "Tapered Pin", "Grooved Pin", "Threaded Rod", "All Thread", "Stud Bolt", "Eye Bolt", "J-Bolt", "U-Bolt", "Carriage Bolt", "Lag Bolt", "Machine Screw", "Sheet Metal Screw", "Self-Drilling Screw", "Wood Screw", "Concrete Anchor", "Wedge Anchor", "Sleeve Anchor", "Drop-In Anchor", "Hammer Drive Anchor", "Nail Anchor", "Toggle Bolt", "Molly Bolt", "Drywall Anchor", "Expansion Bolt", "Chemical Anchor", "Heli-Coil", "Thread Insert", "Keyway", "Key Stock", "Spline", "Woodruff Key", "Feather Key", "Gib Key", "Sunk Key", "Half Moon Key", "Sliding Key", "Kennedy Key", "Nordlund Key", "Clamping Key", "Saddle Key"},
    ["Benda di Kamar Tidur"] = {"Kasur", "Bantal", "Guling", "Selimut", "Seprai", "Lemari Pakaian", "Meja Rias", "Cermin", "Lampu Tidur", "Jam Alarm", "Kipas Angin", "AC", "TV Kamar", "Remote", "Buku", "Rak Buku", "Meja Belajar", "Kursi Belajar", "Komputer", "Laptop", "Charger", "Ponsel", "Earphone", "Boneka", "Mainan", "Poster", "Pigura Foto", "Karpet", "Tirai", "Gorden", "Lemari Sepatu", "Laci", "Kotak Perhiasan", "Dompet", "Tas", "Kaca Mata", "Baju Tidur", "Sandal Rumah", "Minyak Kayu Putih", "Obat Nyamuk", "Kipas Meja", "Humidifier", "Diffuser", "Duvet", "Duvet Cover", "Pillowcase", "Fitted Sheet", "Flat Sheet", "Mattress Pad", "Mattress Protector", "Pillow Protector", "Memory Foam Topper", "Latex Topper", "Down Topper", "Wool Topper", "Heated Blanket", "Weighted Blanket", "Gravity Blanket", "Cooling Blanket", "Comforter", "Quilt", "Coverlet", "Bedspread", "Dust Ruffle", "Bed Skirt", "Headboard Upholstered", "Footboard", "Side Rail", "Center Support", "Box Spring", "Platform Bed Frame", "Metal Bed Frame", "Wooden Bed Frame", "Storage Bed", "Murphy Bed", "Loft Bed", "Bunk Bed", "Trundle Bed", "Daybed", "Futon", "Ottoman Bed", "Captain's Bed", "Sleigh Bed", "Canopy Bed", "Four Poster Bed", "Panel Bed", "Storage Ottoman", "Blanket Chest", "Cedar Chest"},
    ["Benda di Kebun"] = {"Tanah", "Pot Bunga", "Pupuk", "Cangkul", "Sekop", "Garpu Tanah", "Gunting Tanaman", "Selang Air", "Sprinkler", "Ember", "Gerobak", "Sarung Tangan Kebun", "Topi Kebun", "Sepatu Bot", "Benih", "Bibit", "Pupuk Kompos", "Pestisida", "Herbisida", "Mulsa", "Penyiram Tanaman", "Kerekan Air", "Sumur", "Pagar Tanaman", "Teralis", "Tiang Penyangga", "Jaring Tanaman", "Rumah Kaca", "Lampu Taman", "Batu Hias", "Kerikil Hias", "Kolam Mini", "Patung Taman", "Bangku Taman", "Meja Taman", "Ayunan", "Hammock", "Komposter", "Tong Sampah", "Sapu Lidi", "Mesin Pemotong Rumput", "Blower Daun", "Incinerator Kebun", "Chipper Shredder", "Wood Chipper", "Stump Grinder", "Hedge Trimmer", "String Trimmer", "Pole Saw", "Chainsaw", "Pruning Saw", "Folding Saw", "Bow Saw", "Hack Saw", "Keyhole Saw", "Japanese Pull Saw", "Pocket Chainsaw", "Wire Saw", "Reciprocating Saw", "Jab Saw", "Coping Saw", "Fret Saw", "Scroll Saw", "Band Saw Kebun", "Circular Saw Kebun", "Table Saw Kebun", "Planer Kayu", "Jointer Kayu", "Shaper Kayu", "Router Table", "Drill Press", "Mortiser", "Lathe Kayu", "Scroll Saw Kayu", "Spindle Sander", "Belt Disc Sander", "Random Orbit Sander", "Finish Sander", "Detail Sander", "Multi Tool Oscillating", "Dremel Rotary", "Die Grinder", "Angle Grinder Kebun", "Bench Grinder", "Bench Buffer", "Bench Vise", "Pipe Vise", "Drill Vise"},
    ["Benda di kota"] = {"Gedung Tinggi", "Jalan Raya", "Trotoar", "Zebra Cross", "Lampu Lalu Lintas", "Rambu Jalan", "Jembatan", "Terowongan", "Halte Bus", "Stasiun Kereta", "Terminal", "Taman Kota", "Taman Bermain", "Lapangan", "Monumen", "Patung", "Air Mancur", "Tempat Sampah", "Bangku Taman", "Lampu Jalan", "CCTV", "Billboard", "Spanduk", "Tiang Listrik", "Kabel Listrik", "Saluran Air", "Gorong-gorong", "Truk Sampah", "Bus Kota", "Taksi", "Ojek Motor", "Sepeda Listrik", "Parkir Motor", "Parkir Mobil", "ATM", "Warung", "Kios", "Pasar", "Mall", "Supermarket", "Apotek", "Klinik", "Kantor Pos", "Bank", "Kantor Polisi", "Underpass Pejalan Kaki", "Jembatan Penyeberangan", "Fly Over", "Interchange", "Cloverleaf", "Diamond Interchange", "Stack Interchange", "Roundabout", "Traffic Circle", "Mini Roundabout", "Rotary", "Spiral Roundabout", "Turbine Roundabout", "Magic Roundabout", "Roundabout Traffic", "Traffic Signal", "Pedestrian Signal", "Countdown Timer", "Dynamic Message Sign", "Variable Speed Sign", "Wrong Way Driver Alert", "License Plate Reader", "Weigh-in-Motion", "Automatic Vehicle Counter", "Inductive Loop Detector", "Video Traffic Sensor", "Radar Speed Sign", "Speed Camera", "Red Light Camera", "Traffic Operations Center", "Transportation Management Center", "Incident Management Center", "Emergency Vehicle Preemption", "Transit Signal Priority", "Connected Vehicle", "Autonomous Vehicle", "Shared Mobility", "Bike Share Station", "E-Scooter Dock", "Park and Ride", "Bus Rapid Transit", "Light Rail Transit", "Street Car", "Monorail Transit", "Automated People Mover", "Personal Rapid Transit", "Cable Propelled Transit"},
    ["Benda di Ruang Kelas"] = {"Meja Belajar", "Kursi", "Papan Tulis", "Spidol", "Penghapus Papan", "Buku Pelajaran", "Buku Tulis", "Pensil", "Pulpen", "Penggaris", "Penghapus", "Rautan Pensil", "Jangka", "Busur Derajat", "Kalkulator", "Globe", "Peta Dunia", "Proyektor", "Layar Proyektor", "Komputer", "Laptop", "Printer", "Lemari Buku", "Rak Buku", "Tas Sekolah", "Kotak Pensil", "Tempat Sampah", "Jam Dinding", "Kalender", "Foto Presiden", "Bendera", "Papan Pengumuman", "Poster Pelajaran", "Absensi", "Rapor", "Lembar Ujian", "Stapler", "Gunting", "Selotip", "Lem", "Kertas", "Amplop", "Kipas Angin", "AC", "Papan Tulis Interaktif", "Papan Tulis Digital", "Papan Tulis Magnetik", "Papan Tulis Kaca", "Papan Flip Chart", "Easel", "Papan Flannel", "Papan Buletin", "Mading Sekolah", "Layar Proyeksi", "Layar Lipat", "Screen Proyektor", "Short Throw Proyektor", "Ultra Short Throw", "Document Camera", "Visualizer", "Document Scanner", "3D Printer Sekolah", "Laser Cutter Sekolah", "CNC Router Sekolah", "Arduino Kit", "Raspberry Pi Kit", "Electronics Kit", "Robotics Kit", "Coding Board", "Micro Bit", "Circuit Block", "Snap Circuit", "Makey Makey", "VR Headset Sekolah", "AR App", "Tablet Sekolah", "Chromebook", "Student Response System", "Clicker System", "Polling System", "Learning Management System", "Digital Textbook", "E-Book Reader", "Audio System Kelas", "Wireless Microphone Kelas", "Conference Camera", "Webcam Kelas"},
    ["Benda yang berat"] = {
        -- Logam & Material berat
        "Besi", "Baja", "Beton", "Timbal", "Emas Batangan", "Perak Batangan", "Platina", "Osmium", "Tungsten", "Merkuri", "Uranium", "Batu Granit", "Batu Marmer", "Batu Besar", "Batu Kali", "Batu Gunung", "Beton Bertulang", "Plat Besi", "Pipa Besi", "Rel Kereta",
        -- Kendaraan berat
        "Truk", "Truk Gandeng", "Truk Pemadam", "Dump Truck", "Truk Mixer Semen", "Tank Militer", "Kapal Laut", "Kapal Tanker", "Kapal Kargo", "Kapal Perang", "Kapal Selam", "Pesawat Berbadan Lebar", "Pesawat Kargo", "Lokomotif", "Kereta Barang", "Traktor", "Buldozer", "Crane", "Excavator", "Forklift", "Ambulans", "Bus Tingkat", "Mesin Pemanen",
        -- Mesin & Peralatan industri
        "Mesin Industri", "Generator Diesel", "Boiler Industri", "Transformator Listrik", "Mesin Press", "Mesin Bubut Besar", "Mesin CNC", "Mesin Las Industri", "Kompresor Industri", "Pompa Industri", "Turbin Uap", "Turbin Air", "Motor Listrik Besar",
        -- Peralatan rumah/bangunan berat
        "Piano Grand", "Lemari Besi", "Brankas", "Kulkas Dua Pintu", "Mesin Cuci Kapasitas Besar", "Meja Biliar", "Tangki Air Beton", "Jangkar Kapal", "Tiang Listrik", "Tiang Beton", "Balok Beton", "Lantai Marmer", "Kubah Masjid", "Lonceng Gereja", "Patung Besar", "Monumen",
        -- Barang sehari-hari yang berat
        "Tabung Gas LPG 50kg", "Karung Semen", "Karung Beras 50kg", "Tabung Oksigen", "Aki Mobil", "Ban Truk", "Roda Cadangan", "Mesin Mobil", "Velg Besi", "Rantai Besi", "Gembok Besar", "Kaleng Cat 25L", "Bak Mandi Besi Cor",
        -- Barang khusus berat terkenal
        "Meteor", "Batu Meteor", "Dumbbell 50kg", "Barbel 100kg", "Peti Besi", "Pagar Besi", "Kandang Besi", "Mesin MRI", "Mesin CT Scan", "Mesin Diesel Kapal", "Propeler Kapal", "Jangkar Raksasa",
    },
    ["Benda yang Bercahaya"] = {"Matahari", "Bulan", "Bintang", "Lampu", "Lilin", "Senter", "Api", "Kilat", "Aurora", "Lava", "Fosfor", "Kunang-Kunang", "Ubur-ubur Bercahaya", "Ikan Laut Dalam", "Jamur Bercahaya", "Kristal", "Berlian", "Prisma", "Kaca Pembesar", "Cermin", "Layar TV", "Layar Ponsel", "Layar Laptop", "LED", "Neon", "Lampu Jalan", "Lampu Merah", "Lampu Lalu Lintas", "Fireworks", "Flare", "Laser", "Hologram", "Radioaktif", "Sinar X", "Neon Sign", "Lampu Disko", "Strobo", "Blacklight", "Bioluminesensi", "Tritium", "Fosforesensi", "Tritium Keychain", "Tritium Watch", "Self-Luminous Device", "Luminox Watch", "Traser Watch", "Phosphorescent Paint", "Zinc Sulfide", "Strontium Aluminate", "Copper Activated", "Silver Activated", "Manganese Activated", "Thallium Activated", "Europium Activated", "Terbium Activated", "Dysprosium Activated", "Praseodymium Activated", "Gadolinium Activated", "Cerium Activated", "Lutetium Activated", "Yttrium Activated", "Nitrogen Vacancy Center", "Quantum Dot", "LED Quantum Dot", "QLED Display", "OLED Display", "Micro LED", "Mini LED", "Plasma Display", "Electroluminescent Wire", "EL Panel", "Neon Flex", "LED Neon", "RGB LED Strip", "Addressable LED", "Smart Bulb", "Tunable White", "Color Temperature", "Color Rendering", "Correlated Color Temperature", "Luminous Flux", "Luminous Intensity", "Luminance", "Illuminance", "Exitance", "NeonSign", "Firefly", "Lantern", "Glowstick", "Star", "Torch", "Bioluminescence", "Ember", "Lightbulb", "Sun", "Moon", "Fire", "Flame", "Candle", "Sparkler", "Lightning", "NorthernLights", "Meteor", "Comet", "Supernova", "Nebula", "Quasar", "Flashlight", "Headlight", "Taillight", "Streetlight", "Spotlight", "Floodlight", "LaserPointer", "Monitor", "TVScreen", "PhoneScreen", "TabletScreen", "Smartwatch", "KeyboardBacklight", "NeonTube", "FluorescentLight", "GlowInTheDarkSticker", "GlowPaint", "Radium", "Phosphorus", "Uranium", "Plutonium", "CherenkovRadiation", "Anglerfish", "Jellyfish", "DeepSeaSquid", "Krill", "Plankton", "Mushroom", "Fungi", "Glowworm", "RailroadWorm", "ClickBeetle", "ExitSign", "TrafficLight", "Dashboard", "RadioactiveWaste", "XRay", "PlasmaBall", "TeslaCoil", "ArcWelder", "Spark", "StoveBurner", "ToasterCoil", "HeaterCoil", "IncandescentBulb", "HalogenBulb", "FiberOptic", "HighlighterInk", "TonicWater", "ScorpionUnderUV", "WhiteShirtUnderBlacklight", "DiscoBall", "StageLight", "Beacon", "Lighthouse", "BuoyLight", "RunwayLights", "FairyLights", "ChristmasLights", "StringLights", "Nightlight", "SaltLamp", "LavaLamp", "Magma", "HotMetal", "MoltenGlass", "WeldingTorch", "Blowtorch", "BunsenBurner", "PilotLight", "IgnitedGas"},
    ["Benda yang Berisik"] = {"Bom", "Petasan", "Kembang Api", "Guntur", "Mesin Jet", "Mesin Pabrik", "Bor", "Gergaji Mesin", "Kompressor", "Generator", "Klakson", "Sirene", "Alarm", "Bel Sekolah", "Drum", "Gong", "Terompet", "Toa", "Speaker", "Subwoofer", "Helikopter", "Truk Besar", "Kereta Api", "Motor Knalpot Blong", "Mesin Pemotong Rumput", "Blender", "Mixer", "Vacuum Cleaner", "Hair Dryer", "AC Industrial", "Kipas Industri", "Palu Besar", "Mesin Bor Tambang", "Ledakan", "Meriam", "Pistol", "Senapan", "Bazooka", "Mortir", "Artileri", "Motor Kuda Liar", "Mesin Diesel 2 Tak", "Mesin Diesel 4 Tak", "Suara Rel Kereta Usang", "Suara Jembatan Jalan", "Kompressor Udara Industri", "Mesin Riveting", "Palu Pneumatik", "Jack Hammer", "Mesin Las Listrik", "Mesin Plasma Cutter", "Mesin Sandblasting", "Mesin Shotblasting", "Mesin Ultrasonic Cleaning", "Mesin Vibrating Screen", "Mesin Crusher Batu", "Mesin Jaw Crusher", "Mesin Cone Crusher", "Mesin Ball Mill", "Mesin Rod Mill", "Mesin SAG Mill", "Mesin AG Mill", "Mesin Hammer Mill", "Mesin Impact Crusher", "Mesin VSI Crusher", "Mesin Roller Crusher", "Mesin Double Roll", "Mesin Triple Roll", "Mesin Flaking Roll", "Mesin Corrugating Roll", "Mesin Grinding Mill", "Mesin Raymond Mill", "Mesin Vertical Roller Mill", "Mesin Attritor", "Mesin Stirred Mill", "Mesin Vibration Mill", "Mesin Planetary Mill", "Mesin High Energy Mill", "Mesin Cryogenic Mill", "Mesin Jet Mill"},
    ["Benda yang Berpasangan"] = {"Sepatu", "Sandal", "Kaos Kaki", "Sarung Tangan", "Anting", "Manset", "Tali Sepatu", "Sumpit", "Kacamata", "Ski", "Tongkat Ski", "Tongkat Jalan", "Kruk", "Ski Air", "Papan Ski", "Dumbbell", "Barbel", "Ski Nordik", "Sepatu Roda", "Skate", "Galah", "Dayung", "Raket", "Tangan Kanan Kiri", "Kaki Kanan Kiri", "Mata Kanan Kiri", "Telinga Kanan Kiri", "Sayap", "Roda Depan Belakang", "Rel Kereta", "Tombol Stereo", "Headphone", "Earphone", "Kaca Pembesar Binokuler", "Teropong Binokuler", "Sepatu Sepak Bola", "Sepatu Tenis", "Sepatu Basket", "Sepatu Running", "Sepatu Trail", "Sepatu Hiking", "Sepatu Climbing", "Sepatu Cycling", "Sepatu Golf", "Sepatu Baseball", "Sepatu Football Cleats", "Sepatu Wrestling", "Sepatu Bowling", "Sepatu Billiard", "Sepatu Kasual", "Sepatu Formal", "Oxfords", "Derby", "Loafers", "Moccasins", "Monk Strap", "Brogue", "Blucher", "Gibson", "Chukka", "Chelsea Boot", "Ankle Boot", "Knee High Boot", "Over Knee Boot", "Thigh High Boot", "Cowboy Boot", "Western Boot", "Riding Boot", "Hunter Boot", "Rain Boot", "Snow Boot", "Moon Boot", "Ski Boot", "Ice Skate", "Roller Blade", "Roller Skate", "Quad Skate"},
    ["Benda yang Berputar"] = {"Kipas Angin", "Baling-baling", "Roda", "Ban", "Gasing", "Yoyo", "Bola", "Turbin", "Generator", "Motor Listrik", "Mesin Cuci", "Blender", "Mixer", "Bor", "Jam", "Jarum Jam", "Kompas", "Roda Kemudi", "Setir", "Tuas Gas", "Mesin Jet", "Propeler Kapal", "Helikopter", "Drone", "Windmill", "Kincir Angin", "Kincir Air", "Merry-Go-Round", "Carousel", "Roda Hamster", "Piring Putar", "Turntable", "Vinyl Record", "CD", "DVD", "Hard Disk", "Centrifuge", "Rotary", "Roulette", "Fidget Spinner"},
    ["Benda yang Berwarna Putih"] = {"Salju", "Es", "Susu", "Nasi", "Tepung Terigu", "Gula Pasir", "Garam", "Kapas", "Kapuk", "Awan", "Kertas", "Buku Tulis", "Tembok Putih", "Cat Putih", "Kapur", "Marmer Putih", "Mutiara", "Gigi", "Tulang", "Telur", "Putih Telur", "Tofu", "Yogurt", "Keju Putih", "Mayones", "Krim", "Susu Kental Manis", "Bubur", "Ketupat", "Lontong", "Rambutan Putih", "Kelengkeng", "Nangka", "Rebung", "Bawang Putih", "Jahe", "Lobak", "Kol", "Kembang Kol", "Kapas Medis", "Perban", "Kain Putih", "Baju Putih", "Jas Dokter", "Gaun Pengantin", "Magnolia Putih", "Gardenia Putih", "Jasmine Putih", "Lily Putih", "Tulip Putih", "Mawar Putih", "Anggrek Putih", "Krisan Putih", "Dahlia Putih", "Peoni Putih", "Freesia Putih", "Hyacinth Putih", "Daffodil Putih", "Iris Putih", "Lisianthus Putih", "Stephanotis", "Bouvardia Putih", "Baby's Breath", "Gypsophila", "Statice Putih", "Queen Anne's Lace", "Feverfew", "Candytuft", "Alyssum", "Sweet Alyssum", "Lobularia Putih", "Iberis Putih", "Tanaman Putih", "Sansevieria Silver", "Dracaena White", "Aglaonema Silver Queen", "Philodendron Silver", "Pothos Marble Queen", "Calathea White Fusion", "Calathea White Star", "Monstera Thai Constellation", "Hoya Carnosa Tricolor", "Hoya Multiflora", "Hoya Kerrii White", "Pilea Peperomioides"},
    ["Benda yang Bisa Dilempar"] = {"Bola", "Batu", "Tombak", "Panah", "Bumerang", "Granat", "Bom", "Pisau Lempar", "Shuriken", "Frisbee", "Cakram", "Lembing", "Martil Lempar", "Peluru Tolak Peluru", "Bola Basket", "Bola Sepak", "Bola Tenis", "Bola Golf", "Bola Bisbol", "Bola Bowling", "Kertas Remas", "Spons", "Bantal", "Boneka", "Dadu", "Koin", "Tutup Botol", "Kelereng", "Kerikil", "Batu Bata", "Kaleng", "Botol Plastik", "Sandal", "Sepatu", "Topi", "Helm", "Kunci", "Telur", "Tomat", "Tepung", "Javelin Carbon", "Hammer Throw Steel", "Shot Put Iron", "Discus Alloy", "Weight Throw", "Highland Stone", "Braemar Stone", "Open Stone", "Weight for Distance", "Weight for Height", "Sheaf Toss", "Caber Toss", "Pole Toss", "Log Toss", "Tire Flip", "Keg Toss", "Sandbag Toss", "Crucifix", "Frame Carry", "Farmer's Walk", "Yoke Carry", "Duck Walk", "Sack Race Carry", "Boulder Lift", "Atlas Stone", "Circus Dumbbell", "Super Yoke", "Front Squat Yoke", "Tire Deadlift", "Deadlift Car", "Log Press", "Axle Press", "Log Clean", "Stones to Shoulder", "Hussafel Stone", "Inch Dumbbell", "Apollon's Axle", "Dinnie Stones", "Thomas Inch Dumbbell", "Milo Barbell", "Hafthor Hafnarfjordur", "Braemar Putting Stone"},
    ["Benda yang Bulat"] = {"Bola", "Balon", "Telur", "Kelereng", "Koin", "Piring", "Mangkok", "Gelas", "Tutup Botol", "Roda", "Ban", "Tombol", "Lensa", "Kaca Pembesar", "Jam Dinding Bulat", "Pizza", "Donat", "Roti Bulat", "Semangka", "Melon", "Jeruk", "Apel", "Anggur", "Tomat Ceri", "Blueberry", "Leci", "Rambutan", "Duku", "Kelengkeng", "Mata", "Telinga", "Kepala", "Bumi", "Bulan", "Matahari", "Planet", "Bintang Laut", "Landak Laut", "Bola Dunia", "Kubah", "Dome", "Balon Udara", "Bola Lampu", "Lampu Bohlam"},
    ["Benda yang Lebih Besar dari Mobil"] = {"Truk", "Bus", "Kereta Api", "Pesawat", "Kapal", "Kapal Selam", "Helikopter", "Crane", "Excavator", "Buldozer", "Traktor", "Tank Militer", "Roket", "Shuttle Antariksa", "Stasiun Luar Angkasa", "Kapal Induk", "Kapal Tanker", "Kapal Feri", "Kapal Pesiar", "Zeppelin", "Balon Udara", "Gedung", "Rumah", "Gudang", "Pabrik", "Stadion", "Paus", "Gajah", "Jerapah", "Badak", "Hippo", "Dinosaurus", "Ikan Paus Biru", "Hiu Paus", "Anaconda Raksasa", "Pohon Besar", "Tebing", "Gunung", "Kawah"},
    ["Benda yang lebih kecil dari sepatu"] = {"Kelereng", "Koin", "Cincin", "Anting", "Peniti", "Klip Kertas", "Staples", "Baterai AA", "Kancing", "Jarum", "Penggaris Kecil", "Penghapus", "Rautan", "Kapas", "Tisu", "Permen", "Cokelat Kecil", "Kacang", "Biji", "Benih", "Semut", "Kumbang Kecil", "Kutu", "Nyamuk", "Ulat Kecil", "Kepik", "Jangkrik Kecil", "Siput Kecil", "Keong Kecil", "Stiker", "Perangko", "Kartu Nama", "SIM Card", "Memory Card", "Chip Komputer", "LED Kecil", "Sekrup Kecil", "Mur Kecil", "Paku Kecil", "Klip Rambut", "Jepit Rambut", "Pensil Pendek"},
    ["Benda yang Lembut"] = {"Kapas", "Bulu", "Spons", "Bantal", "Guling", "Selimut", "Boneka Beruang", "Boneka Kelinci", "Marshmallow", "Jelly", "Tofu", "Roti Tawar", "Kue Chiffon", "Permen Kapas", "Es Krim", "Puding", "Agar-agar", "Bubur", "Nasi Lembek", "Pisang Matang", "Alpukat", "Mangga Matang", "Karet Busa", "Memory Foam", "Kain Satin", "Kain Sutra", "Kain Velvet", "Kain Fleece", "Tanah Liat", "Lilin Malam", "Plastisin", "Bubur Kertas", "Wet Wipes", "Tisu Basah", "Lumpur", "Pasir Halus", "Busa Sabun", "Whipped Cream", "Mayones", "Fleece Blanket", "Sherpa Fleece", "Polar Fleece", "Microfleece", "Minky Fabric", "Plush Fabric", "Faux Fur", "Real Fur", "Mink Fur", "Fox Fur", "Rabbit Fur", "Angora Wool", "Cashmere Wool", "Merino Wool", "Alpaca Wool", "Vicuna Wool", "Qiviut Wool", "Yak Wool", "Suri Alpaca", "Huacaya Alpaca", "Mohair Wool", "Llama Wool", "Camel Hair", "Pashmina", "Shahtoosh", "Silk Charmeuse", "Silk Crepe", "Silk Chiffon", "Silk Georgette", "Silk Dupioni", "Silk Organza", "Silk Velvet", "Silk Taffeta", "Bamboo Silk", "Modal Silk", "Lyocell Tencel", "Micromodal", "Supima Cotton", "Pima Cotton", "Egyptian Cotton", "Sea Island Cotton", "American Upland Cotton", "Organic Cotton", "Recycled Cotton", "Linen Ramie", "Linen Belgian", "Linen Irish"},
    ["Benda yang Manis"] = {"Gula", "Madu", "Cokelat", "Permen", "Marshmallow", "Es Krim", "Kue", "Bolu", "Donat", "Wafer", "Biskuit", "Cookies", "Brownies", "Cheesecake", "Tiramisu", "Macaron", "Lollipop", "Karamel", "Nougat", "Fudge", "Jelly", "Agar-agar", "Puding", "Bubur Kacang Hijau", "Kolak", "Cendol", "Es Dawet", "Es Campur", "Es Buah", "Pisang Goreng", "Martabak Manis", "Terang Bulan", "Kue Lumpur", "Onde-onde", "Klepon", "Dadar Gulung", "Serabi", "Wajik", "Jadah", "Lemper", "Tape", "Sirup", "Minuman Bersoda", "Jus Buah", "Susu Kental Manis", "Mochi Ice Cream", "Daifuku Mochi", "Sakura Mochi", "Kusa Mochi", "Warabi Mochi", "Kuzu Mochi", "Shiratama Mochi", "Dango Mitarashi", "Dango Hanami", "Dango Tsukimi", "Dango Kashiwa", "Dango Yomogi", "Dango Ichigo", "Ohagi", "Botamochi", "Kusa Dango", "Yomogi Dango", "Sakura Dango", "Tricolor Dango", "Yokan", "Yokan Mizu", "Yokan Neri", "Nerikiri", "Wagashi", "Manju", "Monaka", "Dorayaki", "Imagawayaki", "Taiyaki", "Koi Nobori Taiyaki", "Obanyaki", "Ningyo Yaki", "Kashiwa Mochi", "Kusa Mochi Green", "Chimaki", "Kuzu Yokan", "An Mitsu", "Mitsumame", "Zenzai", "Oshiruko", "Kakigori Matcha", "Kakigori Ichigo", "Kakigori Uji", "Kakigori Melon", "Kakigori Condensed Milk"},
    ["Benda yang Menggunakan Listrik"] = {"Lampu", "TV", "Kulkas", "Mesin Cuci", "AC", "Kipas Angin", "Komputer", "Laptop", "Ponsel", "Charger", "Printer", "Scanner", "Blender", "Mixer", "Rice Cooker", "Microwave", "Oven Listrik", "Toaster", "Setrika", "Hair Dryer", "Vacuum Cleaner", "Mesin Jahit Listrik", "Mesin Cuci Piring", "Kulkas Mini", "Dispenser", "Water Heater", "Pompa Air", "Bor Listrik", "Gerinda", "Las Listrik", "Elevator", "Eskalator", "Treadmill", "Sepeda Statis", "CCTV", "Interkom", "Doorbell", "Alarm", "Radio", "Speaker", "Home Theater", "Proyektor", "Kamera", "Drone", "Mesin Espresso", "Mesin Cappuccino", "Mesin Kopi Pod", "Nespresso", "Dolce Gusto", "Mesin Juicer Cold Press", "Mesin Blender Vakum", "Food Dehydrator", "Pasta Maker Listrik", "Bread Maker", "Yogurt Maker", "Ice Cream Maker", "Candy Thermometer", "Deep Fryer Listrik", "Electric Grill", "Electric Griddle", "Electric Skillet", "Electric Wok", "Induction Cooker", "Halogen Cooker", "Convection Oven", "Steam Oven", "Combi Oven", "Speed Oven", "Microwave Convection", "Air Fryer Oven", "Multi Cooker", "Instant Pot", "Electric Pressure Cooker", "Rice Warmer", "Thermal Cooker", "Sous Vide Machine", "Vacuum Sealer", "Commercial Mixer", "Stand Mixer Heavy", "Spiral Mixer", "Planetary Mixer", "Dough Sheeter", "Pasta Extruder", "Automatic Bread Slicer", "Commercial Refrigerator", "Commercial Freezer", "Blast Chiller", "Salamander Broiler", "Cheese Melter"},
    ["Benda yang punya ekor"] = {"Anjing", "Kucing", "Sapi", "Kuda", "Babi", "Kambing", "Domba", "Kelinci", "Tikus", "Tupai", "Rubah", "Serigala", "Singa", "Harimau", "Cheetah", "Jaguar", "Macan Tutul", "Gajah", "Jerapah", "Zebra", "Rusa", "Kijang", "Monyet", "Kera", "Simpanse", "Gorila", "Beruang", "Panda", "Koala", "Kanguru", "Buaya", "Biawak", "Iguana", "Kadal", "Cicak", "Bunglon", "Naga Komodo", "Ular", "Scorpion", "Kalajengking", "Udang", "Kepiting", "Lobster", "Ikan", "Lumba-lumba", "Paus", "Hiu", "Kucing Laut", "Anjing Laut", "Berang-berang", "Scorpion Laut", "Horseshoe Crab", "Kepiting Remis", "Siput Berkeong", "Siput Tanpa Cangkang", "Slug", "Setaria", "Setaria Kuning", "Setaria Hijau", "Setaria Merah", "Foxtail Millet", "Pearl Millet", "Sorghum", "Bristle Grass", "Spear Grass", "Oat Grass", "Barley Grass", "Wheat Grass", "Rye Grass", "Fescue", "Bluegrass", "Orchard Grass", "Timothy Grass", "Bermuda Grass", "Zoysia Grass", "Centipede Grass", "St Augustine Grass", "Buffalo Grass", "Paspalum", "Bahia Grass", "Kikuyu Grass", "Rhodes Grass", "Guinea Grass", "Signal Grass", "Brachiaria", "Napier Grass", "Giant Miscanthus", "Switchgrass", "Big Bluestem", "Little Bluestem", "Indian Grass"},
    ["Benda yang Punya Kaki"] = {"Meja", "Kursi", "Lemari", "Tempat Tidur", "Bangku", "Sofa", "Piano", "Gitar Stand", "Tripod", "Kompas Lipat", "Kuda-kuda Lukisan", "Panggung", "Tangga", "Stool", "Anjing", "Kucing", "Sapi", "Kuda", "Ayam", "Bebek", "Angsa", "Kalkun", "Pinguin", "Burung Unta", "Semut", "Laba-laba", "Kecoa", "Kelabang", "Lipan", "Kepiting", "Udang", "Lobster", "Kuda Laut", "Bintang Laut", "Gurita", "Cumi-cumi", "Siput", "Keong", "Kepik", "Jangkrik", "Belalang", "Kumbang", "Laba-laba Raksasa", "Scorpion", "Kuda-Kuda Painter", "Easel A Frame", "Easel H Frame", "Easel Box", "Plein Air Easel", "Folding Table", "Folding Chair", "Folding Stand", "Music Stand", "Book Stand", "Bible Stand", "Lectern", "Podium", "Pulpit", "Ambo", "Reading Stand", "Display Stand", "Easel Display", "Literature Stand", "Brochure Stand", "Rack Magazine", "Spinner Rack", "Wire Rack", "Grid Wall", "Slatwall", "Pegboard", "Gridwall Panel", "Modular Display", "Pop Up Display", "Tabletop Display", "Counter Display", "Freestanding Display", "Floor Display", "End Cap Display", "Gondola Display", "Dump Bin", "Pallet Display", "Shipper Display", "PDQ Display", "Power Wing", "Side Kick Display", "Header Card", "Shelf Talker", "Wobblers", "Danglers", "Flags", "Banners"},
    ["Benda yang terbuat dari plastik"] = {"Botol Minum", "Kantong Plastik", "Sedotan", "Piring Plastik", "Gelas Plastik", "Sendok Plastik", "Garpu Plastik", "Toples", "Ember", "Baskom", "Gayung", "Sisir", "Sikat Gigi", "Penggaris Plastik", "Pulpen", "Spidol", "Kotak Pensil", "Tas Plastik", "Payung", "Sandal Jepit", "Sepatu Plastik", "Helm Plastik", "Mainan Anak", "Lego", "Boneka Plastik", "Action Figure", "Remote TV", "Casing Ponsel", "Keyboard", "Mouse", "Joystick", "Kartu ATM", "ID Card", "Kartu Remi", "Pipa Plastik", "Selang", "Kabel", "Isolasi", "Bubble Wrap", "Styrofoam", "Tupperware", "Lock and Lock", "Rubbermaid", "OXO Container", "Snapware", "Pyrex Plastic", "Sterilite", "Iris USA", "Ziploc Container", "Glad Container", "Farberware Plastic", "Nalgene Bottle", "CamelBak Bottle", "HydroFlask Plastic", "Contigo Bottle", "Klean Kanteen", "S'well Bottle", "Yeti Bottle", "Simple Modern", "Takeya", "Hydracy", "Infuser Bottle", "Citrus Zinger", "Prodyne Pitcher", "Oggi Pitcher", "Wilton Pitcher", "Update Pitcher", "Tablecraft Pitcher", "Cal-Mil Pitcher", "Cambro Pitcher", "Vollrath Pitcher", "Rubbermaid Pitcher", "Update International", "Winco Pitcher", "Royal Industries", "Medline Pitcher", "Pyle Pitcher", "Avantco Pitcher", "Polar Ware", "Libbey Plastic", "Durable Plastic", "Steelite Plastic", "Arcoroc Plastic", "Anchor Hocking", "Libbey Plastic", "American Metalcraft"},
    ["Benda yang Wangi"] = {"Parfum", "Deodoran", "Sabun", "Sampo", "Kondisioner", "Lotion", "Krim Wajah", "Lip Balm", "Body Scrub", "Essential Oil", "Diffuser", "Lilin Aromaterapi", "Dupa", "Bunga Mawar", "Bunga Melati", "Bunga Lavender", "Bunga Kenanga", "Bunga Ylang-ylang", "Kayu Cendana", "Kayu Gaharu", "Kayu Manis", "Vanila", "Cokelat", "Kopi", "Roti Panggang", "Kue Baru Matang", "Jeruk", "Lemon", "Mint", "Peppermint", "Spearmint", "Basil", "Rosemary", "Thyme", "Lavender Kering", "Potpourri", "Silica Gel Wangi", "Kamper", "Obat Nyamuk Bakar", "Minyak Kayu Putih", "Minyak Zaitun", "Minyak Kelapa", "Oud Perfume", "Bakhoor", "Incense Stick", "Incense Cone", "Incense Resin", "Copal Resin", "Frankincense Resin", "Myrrh Resin", "Dragon's Blood", "Benzoin Resin", "Labdanum", "Cistus", "Ambergris", "Musk Deer", "Civet", "Castoreum", "Hyraceum", "Costus Root", "Orris Root", "Angelica Root", "Calamus Root", "Vetiver Root", "Patchouli Leaf", "Oakmoss", "Treemoss", "Labdanum Cistus", "Amyris", "Cedarwood Atlas", "Cedarwood Virginia", "Cedarwood Texas", "Cedarwood Himalayan", "Sandalwood Mysore", "Sandalwood Australian", "Sandalwood Hawaiian", "Rosewood", "Guaiacwood", "Agarwood Oud", "Kyara", "Jinkoh", "Eaglewood", "Chen Xiang", "Tram Huong", "Gaharu", "Karas", "Calambac", "Lignum Aloes"},
    ["Film"] = {"Avengers Endgame", "Avatar", "Titanic", "Star Wars", "The Dark Knight", "Inception", "Interstellar", "The Matrix", "Lord of the Rings", "Harry Potter", "Jurassic Park", "The Lion King", "Toy Story", "Finding Nemo", "Up", "WALL-E", "Frozen", "Moana", "Coco", "Soul", "Spider-Man", "Iron Man", "Thor", "Captain America", "Black Panther", "Wonder Woman", "Aquaman", "Doctor Strange", "Guardians of the Galaxy", "Deadpool", "Joker", "The Godfather", "Pulp Fiction", "Forrest Gump", "Schindlers List", "Gladiator", "Braveheart", "The Shawshank Redemption", "Fight Club", "Goodfellas", "Parasite", "Spirited Away", "Princess Mononoke", "My Neighbor Totoro", "Howls Moving Castle", "Grave of the Fireflies", "Naruto the Movie", "Dragon Ball Super Broly", "One Piece Film Red", "Demon Slayer Mugen Train", "Top Gun Maverick", "Elvis", "The Batman", "Doctor Strange in the Multiverse of Madness", "Thor Love and Thunder", "Black Adam", "Wakanda Forever", "Ant Man Quantumania", "Guardians of the Galaxy 3", "Indiana Jones 5", "Mission Impossible Dead Reckoning", "Transformers Rise of the Beasts", "Fast X", "Oppenheimer", "Barbie", "Wonka", "The Marvels", "Aquaman Lost Kingdom", "Wish", "Trolls Band Together", "Teenage Mutant Ninja Turtles", "Blue Beetle", "Shazam Fury of the Gods", "The Flash", "Avatar Way of Water", "Puss in Boots Last Wish", "Turning Red", "Lightyear", "Encanto", "Raya and the Last Dragon", "Luca", "Soul Pixar", "Onward", "Frozen II", "Toy Story 4", "The Incredibles 2", "Coco Pixar", "Zootopia", "Moana Disney", "Big Hero 6", "Tangled", "Brave", "Wreck-It Ralph", "Frozen Disney", "Maleficent", "Cinderella Live", "Beauty and the Beast Live", "The Little Mermaid Live", "Aladdin Live", "The Lion King Live"},
    ["Furnitur"] = {"Sofa", "Kursi", "Meja Makan", "Meja Kerja", "Meja Belajar", "Lemari Pakaian", "Lemari Buku", "Rak Buku", "Ranjang", "Kasur", "Headboard", "Nakas", "Meja Rias", "Cermin Berdiri", "Lemari TV", "Meja TV", "Kabinet", "Buffet", "Sideboard", "Credenza", "Footstool", "Ottoman", "Bangku Panjang", "Chaise Lounge", "Recliner", "Meja Kopi", "Meja Sudut", "Meja Konsol", "Meja Foyer", "Meja Bar", "Kursi Bar", "Stool", "Bean Bag", "Hammock", "Ayunan Dalam Ruangan", "Lemari Sepatu", "Rak Sepatu", "Meja Dapur", "Kabinet Dapur", "Kitchen Island", "Meja Setrika", "Rak Handuk", "Shower Bench", "Chesterfield Sofa", "Camelback Sofa", "Bridgewater Sofa", "English Roll Arm", "Lawson Sofa", "Tuxedo Sofa", "Mid Century Modern Sofa", "Sectional Sofa", "L-Shaped Sofa", "U-Shaped Sofa", "Modular Sofa", "Curved Sofa", "Conversation Sofa", "Loveseat", "Settee", "Fainting Couch", "Meridienne", "Recamier", "Chaise Longue", "Cleopatra Chair", "Wingback Chair", "Club Chair", "Barrel Chair", "Slipper Chair", "Accent Chair", "Papasan Chair", "Egg Chair", "Tulip Chair", "Eames Chair", "Barcelona Chair", "Wassily Chair", "LC4 Chaise", "Panton Chair", "Bertoia Wire Chair", "Nelson Marshmallow Sofa", "Womb Chair", "Swan Chair", "Ant Chair", "Series 7 Chair", "Wishbone Chair", "Y Chair", "Shell Chair", "Wegner Shell", "Peacock Chair", "Heart Chair", "Throne Chair"},
    ["Hal yang Tumbuh"] = {"Pohon", "Bunga", "Rumput", "Lumut", "Jamur", "Padi", "Jagung", "Singkong", "Ubi", "Kentang", "Wortel", "Lobak", "Bawang", "Kol", "Bayam", "Kangkung", "Tomat", "Cabai", "Terong", "Timun", "Semangka", "Melon", "Pisang", "Mangga", "Papaya", "Nanas", "Rambutan", "Durian", "Alpukat", "Jeruk", "Anggur", "Strawberry", "Kristal", "Stalaktit", "Stalagmit", "Coral", "Polip", "Embrio", "Anak Bayi", "Rambut", "Kuku", "Kista", "Tumor", "Batu Ginjal", "Mutiara", "Stalagmit Gua", "Kristal Garam", "Es", "Salju", "Jamur Tiram", "Kristal Bismut", "Kristal Boraks", "Kristal Tawas", "Kristal Gula", "Kristal Garam Dapur", "Kristal Epsom Salt", "Kristal Copper Sulfate", "Kristal Potassium Nitrate", "Kristal Potassium Alum", "Kristal Chrome Alum", "Kristal Ferrous Sulfate", "Kristal Nickel Sulfate", "Kristal Cobalt Chloride", "Kristal Manganese Sulfate", "Kristal Zinc Sulfate", "Kristal Magnesium Sulfate", "Kristal Calcium Carbonate", "Kristal Calcium Sulfate", "Kristal Sodium Thiosulfate", "Kristal Sodium Acetate", "Kristal Sodium Silicate", "Kristal Silica Gel", "Kristal Zeolite", "Kristal Feldspar", "Kristal Pyrite", "Kristal Galena", "Kristal Chalcopyrite", "Kristal Sphalerite", "Kristal Baryte", "Kristal Celestite", "Kristal Strontianite", "Kristal Aragonite", "Kristal Witherite", "Kristal Calcite", "Kristal Dolomite", "Kristal Magnesite", "Kristal Siderite", "Kristal Rhodochrosite", "Kristal Smithsonite", "Kristal Malachite", "Kristal Azurite"},
    ["Hal-hal Musim Panas"] = {"Pantai", "Matahari", "Panas", "Es Krim", "Kolam Renang", "Baju Renang", "Kacamata Hitam", "Topi Pantai", "Payung Pantai", "Sandal Jepit", "Sunscreen", "Lotion Tanning", "Surfing", "Snorkeling", "Diving", "Jet Ski", "Banana Boat", "Parasailing", "Voli Pantai", "Frisbee", "Balon Air", "Pistol Air", "Barbeque", "Piknik", "Jus Segar", "Kelapa Muda", "Es Kelapa", "Lemonade", "Semangka", "Mangga", "Nanas", "Jangkrik Malam", "Bunga Matahari", "Kupu-kupu", "Capung", "Nyamuk", "Kipas Angin", "AC", "Kulkas", "Liburan", "Camping", "Festival Musik", "Karnaval", "Sunrise Beach", "Sunset Beach", "Golden Hour", "Blue Hour", "Magic Hour", "Beach Bonfire", "Bonfire Pantai", "Lampu Pantai", "Lampu Lentera Pantai", "Dekorasi Pantai", "Pasir Putih", "Pasir Hitam", "Pasir Merah", "Pasir Pink", "Pasir Hijau", "Pantai Biru", "Air Biru Jernih", "Terumbu Karang Warna", "Ikan Tropis", "Mantel Laut", "Pasang Surut", "Kolam Pasang", "Tidepooling", "Mencari Kerang", "Sandcastle Building", "Sandcastle Competition", "Kite Surfing", "Kiteboarding", "Windsurfing", "Stand Up Paddleboard", "Outrigger Canoe", "Dragon Boat", "Rowing Team", "Kayak Laut", "Kayak Sungai", "Rafting Arung Jeram", "Canyoning", "Coasteering", "Sea Cliff Jumping", "Tombak Ikan", "Speafishing", "Lobster Diving", "Freediving", "Scuba Diving", "Snorkeling Night", "Manta Ray Diving", "Shark Diving", "Whale Watching", "Dolphin Watching", "Turtle Watching"},
    ["Hobi"] = {"Membaca", "Menulis", "Melukis", "Menggambar", "Fotografi", "Videografi", "Musik", "Menyanyi", "Menari", "Memasak", "Berkebun", "Memancing", "Mendaki", "Berkemah", "Traveling", "Bersepeda", "Berenang", "Berlari", "Yoga", "Meditasi", "Main Catur", "Main Game", "Koleksi Perangko", "Koleksi Koin", "Koleksi Action Figure", "Koleksi Buku", "Koleksi Vinyl", "Origami", "Kerajinan Tangan", "Menjahit", "Merajut", "Sulam", "Membuat Perhiasan", "Woodworking", "Metalworking", "Modelisme", "Aquascape", "Memelihara Ikan", "Memelihara Kucing", "Memelihara Anjing", "Birdwatching", "Stargazing", "Astronomi Amatir", "Coding", "Hacking Etis", "Robotika", "3D Printing", "Desain Grafis", "Fermentation", "Cheese Making", "Charcuterie", "Butchery", "Smoking Meat", "Curing Meat", "Brewing Beer", "Brewing Wine", "Making Spirits", "Distilling", "Meade Making", "Cider Making", "Kombucha Brewing", "Kefir Making", "Sourdough Baking", "Bread Baking", "Pastry Making", "Cake Decorating", "Sugar Art", "Chocolate Tempering", "Confectionery", "Candy Making", "Jam Preserving", "Canning", "Pickling", "Fermenting Vegetables", "Dehydrating Food", "Sous Vide Cooking", "Molecular Gastronomy", "Food Styling", "Food Photography", "Restaurant Reviewing", "Food Blogging", "Recipe Development", "Menu Design", "Plating Art", "Garnish Art", "Ice Carving", "Butter Sculpting", "Sugar Sculpting", "Chocolate Sculpting", "Marzipan Sculpting", "Gingerbread Architecture", "Cake Sculpting", "Cookie Decorating", "Macaron Making", "Croissant Making", "Laminated Dough", "Choux Pastry", "Puff Pastry"},
    ["Pekerjaan Rumah"] = {"Mencuci Baju", "Menyetrika", "Menyapu", "Mengepel", "Mencuci Piring", "Memasak", "Belanja Bahan Makanan", "Membersihkan Kamar Mandi", "Membersihkan Dapur", "Membuang Sampah", "Menyiram Tanaman", "Memotong Rumput", "Mencabut Rumput Liar", "Membersihkan Jendela", "Membersihkan Kaca", "Merapikan Tempat Tidur", "Melipat Pakaian", "Menyimpan Pakaian", "Mengatur Lemari", "Membersihkan Kulkas", "Mencuci Kulkas", "Membersihkan AC", "Membersihkan Kipas Angin", "Membersihkan Sofa", "Membersihkan Karpet", "Vacuum Karpet", "Mengelap Debu", "Menguras Bak Mandi", "Membersihkan Toilet", "Memperbaiki Lampu", "Mengganti Bola Lampu", "Membayar Tagihan", "Mengurus Hewan Peliharaan", "Memasang Rak", "Mengecat Dinding", "Membersihkan Atap", "Membersihkan Talang Air", "Membersihkan Kolam", "Merawat Kolam", "Membersihkan Kolam Renang", "Menguras Kolam", "Membersihkan Septic Tank", "Merawat Pompa Air", "Memperbaiki Saluran Air", "Membersihkan Pipa", "Unclog Saluran", "Membersihkan Garbage Disposal", "Merawat HVAC", "Membersihkan Filter Udara", "Membersihkan Coil AC", "Membersihkan Evaporator", "Merawat Kulkas", "Membersihkan Coil Kulkas", "Defrost Kulkas", "Membersihkan Freezer", "Merawat Mesin Cuci", "Membersihkan Drum Mesin Cuci", "Membersihkan Filter Mesin Cuci", "Merawat Dryer", "Membersihkan Lint Filter", "Merawat Dishwasher", "Membersihkan Dishwasher", "Membersihkan Oven", "Self Clean Oven", "Membersihkan Microwave", "Membersihkan Kompor Gas", "Merawat Kompor Induksi", "Membersihkan Range Hood", "Membersihkan Filter Range Hood", "Merawat Water Heater", "Membersihkan Tankless Heater", "Membersihkan Solar Water Heater"},
    ["Rasa Es Krim"] = {"Cokelat", "Vanilla", "Stroberi", "Mint Cokelat", "Cookies and Cream", "Butterscotch", "Karamel", "Kacang", "Almond", "Pistachio", "Hazelnut", "Tiramisu", "Matcha", "Taro", "Ubi Ungu", "Durian", "Mangga", "Nanas", "Kelapa", "Pandan", "Melon", "Semangka", "Leci", "Rambutan", "Alpukat", "Cokelat Mint", "Rocky Road", "Neapolitan", "Rainbow Sherbet", "Lemon Sorbet", "Blueberry", "Raspberry", "Blackberry", "Cherry", "Peach", "Apricot", "Bubblegum", "Cotton Candy", "Red Velvet", "Cheesecake", "Brownie", "Kit Kat", "Oreo", "Nutella", "Salted Caramel", "Lavender", "Rose", "Jasmine", "Affogato", "Espresso Chip", "Coffee Crunch", "Mocha Almond Fudge", "Java Chip", "Vietnamese Coffee", "Butter Pecan", "Pecan Praline", "Pralines and Cream", "Turtle", "Pecan Turtle", "Southern Pecan", "Honey Lavender", "Earl Grey", "Chai Tea", "Masala Chai", "Cardamom Rose", "Saffron Cardamom", "Paan", "Kulfi Pistachio", "Kulfi Rose", "Kulfi Mango", "Mango Lassi", "Tropical Mango", "Mango Coconut", "Coconut Pandan", "Pandan Gula Melaka", "Gula Melaka Coconut", "Durian Coconut", "Jackfruit Coconut", "Lychee Rose", "Lychee Raspberry", "Passionfruit Mango", "Guava Lime", "Tamarind Chile", "Mango Chili", "Spicy Chocolate", "Mexican Chocolate", "Cinnamon Chocolate", "Aztec Chocolate", "Dark Chocolate Sea Salt", "White Chocolate Raspberry", "White Chocolate Strawberry", "Cookies and Cream Extra", "Birthday Cake", "Funfetti", "Rainbow Sherbet Twist"},
    ["Hal yang Dingin"] = {"Es", "Salju", "Es Batu", "Es Krim", "Kulkas", "Freezer", "AC", "Kipas Angin", "Air Dingin", "Minuman Dingin", "Es Teh", "Es Jeruk", "Es Kelapa", "Air Pegunungan", "Angin Malam", "Embun Pagi", "Embun Beku", "Kabut Dingin", "Kutub Utara", "Antartika", "Puncak Gunung", "Gua Es", "Danau Beku", "Sungai Beku", "Jembatan Beku", "Nitrogen Cair", "Dry Ice", "Helium Cair", "Ruang Angkasa", "Angin Pegunungan", "Hujan Dingin", "Badai Salju", "Hail", "Tornado Dingin", "Kolam Renang", "Laut Dalam", "Gletser", "Iceberg"},
    ["Hal yang Panas"] = {"Api", "Lava", "Magma", "Matahari", "Gurun Pasir", "Kompor", "Oven", "Microwave", "Setrika", "Hair Dryer", "Air Panas", "Uap", "Sauna", "Bak Jacuzzi", "Sup Panas", "Kopi Panas", "Teh Panas", "Wedang Jahe", "Cokelat Panas", "Roti Bakar", "Barbeque", "Lava Panas", "Baja Meleleh", "Las Listrik", "Solder", "Lilin Menyala", "Kembang Api", "Petasan", "Roket", "Mesin Jet", "Knalpot Motor", "Aspal Panas", "Pasir Pantai Siang", "Atap Seng Terik", "Kamar Tanpa Ventilasi", "Kebakaran", "Hutan Terbakar"},
    ["Hal Yang Menjijikan"] = {
        "Kotoran", "Tinja", "Feses", "Tahi", "Kotoran Manusia", "Kotoran Hewan", "Kotoran Kucing", "Kotoran Anjing", "Kotoran Burung", "Kotoran Cicak",
        "Kotoran Tikus", "Kotoran Kecoa", "Kotoran Lalat", "Kotoran Ayam", "Kotoran Sapi", "Kotoran Kambing", "Kotoran Kuda", "Kotoran Babi", "Kotoran Kelelawar", "Guano",
        "Urine", "Air Kencing", "Air Seni", "Pesing", "Muntah", "Muntahan", "Dahak", "Lendir", "Ingus", "Upil",
        "Kotoran Hidung", "Kotoran Telinga", "Congek", "Belek", "Kotoran Mata", "Air Liur", "Ludah", "Liur Basi", "Keringat", "Daki",
        "Kotoran Kuku", "Kotoran Gigi", "Karang Gigi", "Plak Gigi", "Bau Mulut", "Bau Badan", "Bau Kaki", "Bau Ketiak", "Nanah", "Bisul",
        "Jerawat Pecah", "Komedo", "Darah Kental", "Darah Beku", "Darah Haid", "Kulit Terkelupas", "Ketombe", "Kutu Rambut", "Telur Kutu", "Kutu Busuk",
        "Tungau", "Caplak", "Cacing", "Cacing Tanah", "Cacing Pita", "Cacing Kremi", "Cacing Gelang", "Cacing Tambang", "Cacing Hati", "Lintah",
        "Pacet", "Belatung", "Ulat Bangkai", "Larva Lalat", "Kecoa", "Kecoa Terbang", "Lalat Hijau", "Lalat Bangkai", "Tikus Got", "Tikus Comberan",
        "Kelabang", "Lipan", "Kaki Seribu", "Siput Tanpa Cangkang", "Bekicot Berlendir", "Lendir Siput", "Lendir Belut", "Lendir Ikan", "Bangkai", "Bangkai Tikus",
        "Bangkai Kucing", "Bangkai Ayam", "Bangkai Ikan", "Bangkai Burung", "Daging Busuk", "Ikan Busuk", "Telur Busuk", "Susu Basi", "Nasi Basi", "Sayur Busuk",
        "Buah Busuk", "Roti Berjamur", "Makanan Berjamur", "Makanan Basi", "Makanan Kadaluarsa", "Sampah", "Sampah Basah", "Sampah Organik", "Tempat Sampah", "Tong Sampah",
        "Tumpukan Sampah", "Tempat Pembuangan Akhir", "Air Limbah", "Air Got", "Air Comberan", "Air Selokan", "Lumpur Hitam", "Lumpur Got", "Saluran Mampet", "WC Mampet",
        "Toilet Kotor", "Toilet Umum Kotor", "Jamban Kotor", "Septic Tank", "Limbah Pabrik", "Limbah Medis", "Popok Bekas", "Pembalut Bekas", "Tisu Bekas Ingus", "Tisu Bekas WC",
        "Kapas Berdarah", "Perban Bekas", "Kaus Kaki Kotor", "Kaus Kaki Bau", "Sepatu Bau", "Baju Keringat", "Celana Dalam Kotor", "Pakaian Dalam Kotor", "Handuk Lembap Bau", "Spons Cuci Piring Kotor",
        "Lap Dapur Kotor", "Keset Kotor", "Rambut Rontok di Saluran Air", "Gumpalan Rambut", "Sisa Makanan di Wastafel", "Minyak Jelantah Hitam", "Kerak Kompor", "Jamur Dinding", "Lumut Licin", "Sarang Laba-Laba Berdebu",
        "Kentut", "Sendawa Bau", "Meludah Sembarangan", "Mengupil", "Menggaruk Pantat", "Tidak Mandi", "Tidak Sikat Gigi", "Gigi Kuning", "Gigi Berlubang Busuk", "Kuku Hitam Panjang",
        "Kuku Jamuran", "Kaki Kapalan Pecah", "Kutil", "Panu", "Kurap", "Kudis", "Eksim Basah", "Luka Bernanah", "Luka Membusuk", "Gangren",
        "Amandel Bernanah", "Batu Amandel", "Tonsil Stone", "Sariawan Bernanah", "Keringat Buntet", "Biang Keringat", "Bau Amis", "Bau Busuk", "Bau Menyengat", "Bau Bangkai",
        "Bau Sampah", "Bau Got", "Bau Pesing", "Bau Tinja", "Bau Kentut", "Bau Telur Busuk", "Bau Ikan Asin Busuk", "Terasi Busuk", "Jengkol", "Petai",
        "Durian Busuk", "Limbah Dapur", "Sisa Tulang", "Bulu Hidung Panjang", "Jenggot Kotor", "Kumis Kena Makanan", "Mulut Belepotan", "Makan Mengecap", "Muntah di Jalan", "Kencing Sembarangan",
        "Feces", "Poop", "Vomit", "Puke", "Mucus", "Phlegm", "Booger", "Earwax", "Pus", "Maggot",
        "Cockroach", "Sewer Rat", "Rotten Meat", "Rotten Egg", "Moldy Bread", "Spoiled Milk", "Sewage", "Sludge", "Garbage", "Trash Juice",
        "Leachate", "Air Lindi", "Dandruff", "Head Lice", "Tapeworm", "Leech", "Slug", "Slime", "Body Odor", "Bad Breath",
        "Dirty Toilet", "Clogged Drain", "Used Diaper", "Blood Clot", "Scab", "Boil", "Cyst", "Plaque", "Tartar", "Smegma",
        "Sweat Stain", "Armpit Sweat", "Foot Fungus", "Athlete Foot", "Ringworm", "Scabies", "Bedbug", "Dust Mite", "Flea", "Tick",
        "Pinworm", "Roundworm", "Hookworm", "Blowfly", "Housefly", "Fruit Fly", "Drain Fly", "Rotting Corpse", "Carcass", "Roadkill",
        "Spoiled Food", "Sour Milk", "Curdled Milk", "Rancid Oil", "Mold", "Mildew", "Fungi", "Spit", "Saliva", "Drool",
        "Snot", "Nasal Discharge", "Eye Crust", "Gunk", "Grime", "Filth", "Scum", "Pond Scum", "Algae Slime", "Grease Trap",
        "Hairball", "Clogged Sink", "Dirty Sponge", "Dirty Rag", "Stinky Socks", "Dirty Underwear", "Litter Box", "Cat Litter", "Dog Poop", "Bird Poop",
        "Bat Guano", "Cow Dung", "Manure", "Compost Worms", "Dead Skin", "Callus", "Blister Fluid", "Infected Wound", "Halitosis", "Flatulence"
    },
}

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
vip_cat_caption.Text = "KATEGORI TERKUNCI (👑WATVIP)"
vip_cat_caption.TextColor3 = Theme.Gold
vip_cat_caption.Font = Enum.Font.GothamBold
vip_cat_caption.TextSize = 8
vip_cat_caption.TextXAlignment = Enum.TextXAlignment.Left
vip_cat_caption.Parent = vip_cat_card

local vip_cat_value = Instance.new("TextLabel")
vip_cat_value.Size = UDim2.new(1, -12, 0, 22)
vip_cat_value.Position = UDim2.fromOffset(6, 20)
vip_cat_value.BackgroundTransparency = 1
vip_cat_value.Text = "Menunggu..."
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
vip_ans_btn.Text = "Auto Isi & Kirim: ON"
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
vip_status_bar.Text = "Status: Terkunci (Butuh Key WatVIP)"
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
unlock_key_btn.Text = "Aktifkan Key WatVIP"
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
-- PAGE 2: TAB 🎖️WatFREE (Next Kata 0/10 • Tulis dan Kirim Manual)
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
free_cat_caption.Text = "KATEGORI TERKUNCI (🎖️WATFREE • MAKS 20 KATA)"
free_cat_caption.TextColor3 = Theme.Orange
free_cat_caption.Font = Enum.Font.GothamBold
free_cat_caption.TextSize = 8
free_cat_caption.TextXAlignment = Enum.TextXAlignment.Left
free_cat_caption.Parent = free_cat_card

local free_cat_value = Instance.new("TextLabel")
free_cat_value.Size = UDim2.new(1, -12, 0, 22)
free_cat_value.Position = UDim2.fromOffset(6, 20)
free_cat_value.BackgroundTransparency = 1
free_cat_value.Text = "Menunggu..."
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
free_preview_label.Text = "Kata Berikutnya: -"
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
free_next_btn.Text = "Next Kata (0/10) • Tulis dan Kirim Manual"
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
free_status_bar.Text = "Status: Klik Next Kata lalu tulis & kirim manual"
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
WatFREE: Auto cek kategori, batas 10 kata, tulis & kirim manual.
Ingin akses WatVIP tanpa batas? Ambil Key gratis melalui link Get Key atau beli!
Manfaat WatVIP: Auto isi & kirim otomatis tanpa batas 10 kata, respon cepat & semua kategori.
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
dc_text.Text = "Butuh bantuan, lapor bug, atau saran kategori? Join Discord:"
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
        set_vip_status(vip_current_cat and ("Kategori terkunci: " .. vip_current_cat) or "Menunggu kategori...", Theme.Green)
    else
        status_header_lbl.Text = 'STATUS : 🎖️<font color="#2EC470">W</font><font color="#FFFFFF">at</font><font color="#FF8C24">FREE</font>'
        set_vip_status("Terkunci (Butuh Key WatVIP)", Theme.Muted)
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
                unlock_key_btn.Text = "Aktifkan Key WatVIP"
                unlock_key_btn.BackgroundColor3 = Theme.Green
            end
        end)
    end
end)

get_key_btn.Activated:Connect(function()
    local copied = copy_to_clipboard(GET_KEY_LINK)
    if copied then
        get_key_btn.Text = "Link Get Key Berhasil Disalin!"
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
                        for cat, _ in pairs(WordBank) do
                            local low_cat = string.lower(cat)
                            if txt == low_cat or string.find(txt, low_cat, 1, true) then
                                local s = score_roll_or_banner(v, cat)
                                if s > best_score then
                                    best_score = s
                                    best_cat = cat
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
        set_vip_status("Menunggu fasa isi jawaban...", Theme.Muted)
        return false
    end

    vip_submitting = true

    -- FireServer (primary — works on mobile & PC, bypass UI terus ke server)
    if _submit_remote then
        pcall(function() _submit_remote:FireServer(word) end)
        set_vip_status("Kirim: " .. word, Theme.Green)
        task.delay(0.15, function() vip_submitting = false end)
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
    task.delay(0.2, function() vip_submitting = false end)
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
        set_vip_status("Kategori terkunci: " .. vip_current_cat, Theme.Green)
    end
end

vip_ans_btn.Activated:Connect(function()
    if not is_vip_unlocked then return end
    vip_auto_answer = not vip_auto_answer
    if vip_auto_answer then
        vip_ans_btn.BackgroundColor3 = Theme.Green
        vip_ans_btn.Text = "Auto Isi & Kirim: ON"
        if vip_current_cat and vip_finished_cats[vip_current_cat] then
            set_vip_status("Selesai: Kata kategori habis", Theme.Muted)
        else
            set_vip_status("Auto isi & kirim aktif", Theme.Green)
        end
    else
        vip_ans_btn.BackgroundColor3 = Theme.Red
        vip_ans_btn.Text = "Auto Isi & Kirim: OFF"
        set_vip_status("Auto isi & kirim OFF", Theme.Muted)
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
        free_cat_value.Text = "Menunggu..."
        free_cat_value.TextColor3 = Theme.Gold
        free_preview_label.Text = "Kata Berikutnya: -"
        free_next_btn.Text = "Next Kata (0/" .. WATFREE_MAX_WORDS .. ") • Tulis dan Kirim Manual"
        return
    end

    free_cat_value.Text = free_current_cat
    free_cat_value.TextColor3 = Theme.Orange

    local count = free_copied_count[free_current_cat] or 0
    free_next_btn.Text = "Next Kata (" .. count .. "/" .. WATFREE_MAX_WORDS .. ") • Tulis dan Kirim Manual"

    if count >= WATFREE_MAX_WORDS then
        free_preview_label.Text = "Limit 10 kata tercapai (Ambil Key di Tab Info)"
        free_preview_label.TextColor3 = Theme.Gold
        set_free_status("Batas 10 kata WatFREE tercapai", Theme.Gold)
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
        free_preview_label.Text = "Kata Berikutnya: " .. preview_word
        free_preview_label.TextColor3 = Theme.Text
    else
        free_preview_label.Text = "Kata kategori habis"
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
    set_free_status("Kategori terkunci: " .. free_current_cat, Theme.Green)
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
        set_free_status("Menunggu kategori terdeteksi...", Theme.Gold)
        return
    end

    local count = free_copied_count[free_current_cat] or 0
    if count >= WATFREE_MAX_WORDS then
        set_free_status("Maksimal 20 kata/kategori untuk WatFREE", Theme.Gold)
        return
    end

    local pool = WordBank[free_current_cat]
    if not pool or #pool == 0 then
        set_free_status("Kata kategori tidak tersedia", Theme.Muted)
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
        set_free_status("Semua kata kategori sudah dipakai", Theme.Muted)
        return
    end

    free_word_index[free_current_cat] = picked_idx
    free_copied_words[free_current_cat][clean_text(picked_word)] = true
    free_copied_count[free_current_cat] = count + 1
    free_preview_label.Text = "Kata Dipilih: " .. picked_word
    set_free_status("Kata: " .. picked_word .. " (Tulis & kirim manual)", Theme.Green)
    free_next_btn.Text = "Next Kata (" .. free_copied_count[free_current_cat] .. "/" .. WATFREE_MAX_WORDS .. ") • Tulis dan Kirim Manual"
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
                        set_vip_status("Mengacak: " .. vip_candidate_cat, Theme.Gold)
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
                        set_free_status("Mengacak: " .. free_candidate_cat, Theme.Gold)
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
        task.wait(0.25)
        if is_vip_unlocked and vip_auto_answer and not vip_submitting then
            if vip_auto_check then
                local immediate_cat = scan_raw_category()
                if immediate_cat and immediate_cat ~= vip_current_cat then
                    on_vip_category_settled(immediate_cat)
                end
            end

            if vip_current_cat then
                if vip_finished_cats[vip_current_cat] then
                    set_vip_status("Selesai: Kata kategori habis", Theme.Muted)
                else
                    local word = vip_pick_next_word(vip_current_cat)
                    if word then
                        vip_submit_answer(word)
                    else
                        set_vip_status("Selesai: Kata kategori habis", Theme.Muted)
                    end
                end
            end
        end
    end
end)

refresh_vip_lock_state()