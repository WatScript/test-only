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
    -- KATEGORI SEDIA ADA (DIPERBAIKI & DIBERSIHKAN)
    ["Makhluk Fiksi"] = {
        "Naga", "Phoenix", "Unicorn", "Griffin", "Pegasus", "Minotaur", "Kraken", "Leviathan", "Hydra", "Cerberus",
        "Basilisk", "Vampir", "Werewolf", "Medusa", "Centaur", "Banshee", "Golem", "Elf", "Kurcaci", "Putri Duyung",
        "Peri", "Jin", "Yeti", "Bigfoot", "Drakula", "Zombie", "Hantu", "Siluman", "Troll", "Goblin",
        "Ogre", "Manticore", "Chimera", "Sphinx", "Cyclops", "Titan", "Nymph", "Satyr", "Fenrir", "Ifrit",
        "Ghoul", "Lich", "Siren", "Harpy", "Kelpie", "Wyvern", "Kappa", "Tengu", "Tanuki", "Kirin",
        "Toyol", "Orang Bunian", "Tuyul", "Wewe Gombel", "Kuntilanak", "Sundel Bolong", "Pocong", "Genderuwo", "Raksasa", "Leprechaun",
        "Pixie", "Garuda", "Wendigo", "Slenderman", "Doppelganger", "Mumi", "Kerangka", "Gargoyle", "Orc", "Hobbit",
        "Imp", "Gremlin", "Malaikat", "Iblis", "Valkyrie", "Kitsune", "Oni", "Yokai", "Sasquatch", "Hippogriff",
        "Dementor", "Slime", "Monster", "Manusia Serigala", "Kuda Terbang", "Bidadari", "Dewa", "Dewi", "Raja Iblis", "Pahlawan"
    },
    ["Hal-hal di Laut"] = {
        "Terumbu Karang", "Palung Laut", "Kapal Selam", "Kapal Pesiar", "Kapal Kargo", "Kapal Nelayan", "Mercusuar", "Bintang Laut", "Kuda Laut", "Ubur-Ubur",
        "Gurita", "Ikan Paus", "Ikan Hiu", "Ikan Pari", "Lumba-Lumba", "Penyu", "Rumput Laut", "Kerang", "Kepiting", "Lobster",
        "Ombak", "Arus Laut", "Pelampung", "Jangkar", "Pasir Laut", "Karang", "Plankton", "Alga", "Batu Karang", "Perahu Layar",
        "Kapal Tanker", "Dermaga", "Pelabuhan", "Ikan Tuna", "Ikan Salmon", "Cumi-Cumi", "Sotong", "Udang", "Tiram", "Keong",
        "Anemon Laut", "Teripang", "Belut Laut", "Paus Biru", "Hiu Putih", "Ikan Badut", "Dugong", "Singa Laut", "Anjing Laut", "Lumut Laut",
        "Ganggang Laut", "Ikan Marlin", "Ikan Pedang", "Ikan Barakuda", "Ikan Kod", "Ikan Makarel", "Ikan Sardin", "Narwhal", "Walrus", "Manatee",
        "Bulu Babi", "Mutiara", "Harta Karun", "Bangkai Kapal", "Air Asin", "Garam Laut", "Gunung Es", "Tsunami", "Pusaran Air", "Jaring Ikan",
        "Pancing", "Penyelam", "Perahu", "Sampan", "Kapal Feri", "Kapal Perang", "Pelabuhan Laut", "Teluk", "Selat", "Samudra"
    },
    ["Hal-hal di Mal"] = {
        "Eskalator", "Lift", "Food Court", "Bioskop", "Toko Baju", "Toko Sepatu", "Area Parkir", "ATM", "Kasir", "Lampu Gantung",
        "Papan Petunjuk", "Toilet Umum", "Tangga Darurat", "Diskon", "Kartu Member", "Tas Belanja", "Manekin", "Kios", "Kursi Tunggu", "Satpam",
        "Toko Elektronik", "Toko Buku", "Apotek", "Minimarket", "Toko Mainan", "Playground", "Mushola", "Ruang Laktasi", "Pusat Informasi", "Parkir Motor",
        "Toko Jam", "Toko Perhiasan", "Salon", "Barbershop", "Toko Optik", "Pet Shop", "Supermarket", "Toko Olahraga", "Peta Mal", "Toko Kosmetik",
        "Money Changer", "Timezone", "Restoran", "Kafe", "Toko Roti", "Kedai Kopi", "Toko Kue", "Toko Tas", "Toko Kacamata", "Toko HP",
        "Kereta Dorong", "Keranjang Belanja", "Meja Kasir", "Mesin Kasir", "Struk Belanja", "Kamera CCTV", "Pintu Masuk", "Pintu Keluar", "Pintu Otomatis", "Tempat Sampah",
        "Air Mancur", "Tanaman Hias", "Balkon", "Lantai", "Kaca", "Cermin", "Ruang Ganti", "Gantungan Baju", "Rak Baju", "Label Harga",
        "Promo", "Voucher", "Kartu Kredit", "Mesin Capit", "Kursi Pijat", "Photobooth", "Karaoke", "Arena Bermain", "Toilet", "Wastafel"
    },
    ["Hal-hal di Peternakan"] = {
        "Kandang Sapi", "Kandang Ayam", "Padang Rumput", "Jerami", "Traktor", "Ember Susu", "Pagar Kayu", "Lumbung", "Sapi Perah", "Kuda",
        "Kambing", "Domba", "Ayam", "Bebek", "Babi", "Petani", "Sekop", "Gerobak", "Palung Air", "Pakan Ternak",
        "Ladang", "Kolam Ikan", "Kandang Babi", "Kandang Kuda", "Pagar Kawat", "Mesin Pemerah Susu", "Telur Ayam", "Pupuk Kandang", "Sumur", "Pompa Air",
        "Anjing Penjaga", "Sapi Jantan", "Kambing Jantan", "Ayam Jago", "Itik", "Angsa", "Kalkun", "Kelinci", "Merpati", "Ladang Jagung",
        "Ladang Gandum", "Kandang Kelinci", "Kandang Itik", "Tangki Susu", "Obat Hewan", "Pakan Ayam", "Rumput Gajah", "Dedak", "Susu Segar", "Bulu Domba",
        "Kandang", "Peternak", "Sapi", "Anak Sapi", "Anak Ayam", "Anak Kambing", "Anak Domba", "Orang-orangan Sawah", "Kincir Angin", "Ember",
        "Cangkul", "Garpu Rumput", "Kereta Kuda", "Silo", "Tumpukan Jerami", "Benih", "Pupuk", "Tanah", "Lumpur", "Kompos",
        "Selang Air", "Keranjang Telur", "Pelana", "Tapal Kuda", "Karung Pakan", "Biji-bijian", "Sepatu Bot", "Topi Jerami", "Gudang", "Pagar"
    },
    ["Hal-hal di Rumah"] = {
        "Ruang Tamu", "Kamar Tidur", "Dapur", "Kamar Mandi", "Sofa", "Kasur", "Lemari", "Meja Makan", "Kursi", "Televisi",
        "Kulkas", "Lampu", "Jendela", "Pintu", "Atap", "Halaman Rumah", "Garasi", "Keset", "Gorden", "Jam Dinding",
        "Sapu", "Pel Lantai", "Taman", "Pagar Rumah", "Tangga", "Ruang Keluarga", "Ruang Makan", "Gudang", "Teras", "Balkon",
        "Sumur", "Bak Mandi", "Wastafel", "Kompor", "Meja Belajar", "Rak Buku", "Cermin", "Karpet", "Lukisan", "Bantal",
        "Selimut", "Kipas Angin", "AC", "Mesin Cuci", "Setrika", "Vacuum Cleaner", "Dispenser", "Microwave", "Oven", "Bak Cuci",
        "Meja Dapur", "Ruang Cuci", "Jemuran", "Pompa Air", "Tandon Air", "Bel Pintu", "CCTV", "Pintu Pagar", "Akuarium", "Rak Sepatu",
        "Kotak P3K", "Meja", "Guling", "Seprai", "Tirai", "Kunci", "Gembok", "Saklar Lampu", "Stop Kontak", "Kabel",
        "Remote TV", "Speaker", "Router", "WiFi", "Telepon", "Komputer", "Toilet", "Shower", "Ember", "Gayung",
        "Tempat Sampah", "Gantungan Baju", "Keranjang Baju", "Tanaman Hias", "Kalender", "Lilin", "Vas Bunga", "Bingkai Foto", "Plafon", "Lantai"
    },
    ["Hal-hal di Rumah Sakit"] = {
        "Ambulans", "Ruang IGD", "Ruang Rawat Inap", "Ruang Operasi", "Apotek", "Stetoskop", "Jarum Suntik", "Infus", "Kursi Roda", "Brankar",
        "Masker Medis", "Sarung Tangan Medis", "Termometer", "Dokter", "Perawat", "Pasien", "Resep Obat", "Meja Periksa", "Lampu Operasi", "Papan Antrean",
        "Tensimeter", "Timbangan", "Rontgen", "Laboratorium", "USG", "MRI", "CT Scan", "Defibrillator", "Tabung Oksigen", "Masker Oksigen",
        "Plester", "Perban", "Obat", "Vitamin", "Kapsul", "Tablet", "Sirup Obat", "Salep", "Tetes Mata", "Ruang Tunggu",
        "Resepsionis", "Kartu Pasien", "Rekam Medis", "Ruang Radiologi", "ICU", "NICU", "Ruang Bersalin", "Inkubator", "Tandu", "Koridor",
        "Ruang Isolasi", "Dapur Rumah Sakit", "Gudang Obat", "Helipad", "Nebulizer", "Ventilator", "Pisau Bedah", "Gunting Bedah", "Pinset", "Kapas",
        "Alkohol", "Antiseptik", "Kasa", "Gips", "Kruk", "Tongkat Jalan", "Kateter", "Kantong Darah", "Darah", "Mikroskop",
        "Tabung Reaksi", "Hand Sanitizer", "Sabun", "Wastafel", "Tirai", "Tombol Panggil", "Gelang Pasien", "Sirene", "Selimut", "Bantal"
    },
    ["Makanan"] = {
        "Nasi Goreng", "Mie Goreng", "Sate Ayam", "Bakso", "Soto Ayam", "Rendang", "Gado-Gado", "Nasi Padang", "Ayam Goreng", "Ayam Bakar",
        "Pecel Lele", "Capcay", "Nasi Uduk", "Bubur Ayam", "Lontong Sayur", "Tahu Goreng", "Tempe Goreng", "Rawon", "Gudeg", "Pempek",
        "Martabak", "Nasi Kuning", "Ikan Bakar", "Sup Ayam", "Semur", "Opor Ayam", "Sop Buntut", "Mie Ayam", "Ketoprak", "Lotek",
        "Pecel", "Nasi Lemak", "Mie Rebus", "Nasi Tim", "Bubur Kacang Hijau", "Batagor", "Siomay", "Cilok", "Cireng", "Pizza",
        "Burger", "Sandwich", "Pasta", "Lasagna", "Steak", "Sushi", "Ramen", "Dim Sum", "Tom Yam", "Nasi Bakar",
        "Nasi Liwet", "Ketupat", "Lontong", "Mie Kuah", "Soto Betawi", "Sop Iga", "Ayam Geprek", "Ayam Penyet", "Bebek Goreng", "Bebek Bakar",
        "Ikan Goreng", "Coto Makassar", "Papeda", "Ayam Betutu", "Nasi Campur", "Nasi Putih", "Sup", "Mie", "Salad", "Taco",
        "Roti", "Keju", "Telur Dadar", "Telur Ceplok", "Sosis", "Kari", "Nasi Biryani", "Samosa", "Roti Canai", "Kebab",
        "Spaghetti", "Makaroni", "Kentang Goreng", "Nugget", "Hot Dog", "Pancake", "Wafel", "Omelet", "Sereal", "Oatmeal",
        "Yogurt", "Bubur", "Lumpia", "Kwetiau", "Bihun Goreng", "Kimchi", "Bibimbap", "Tempura", "Teriyaki", "Udon"
    },
    ["Hal-hal di Luar Angkasa"] = {
        "Lubang Hitam", "Stasiun Luar Angkasa", "Pesawat Ulang-Alik", "Sabuk Asteroid", "Teleskop", "Wahana Antariksa", "Cincin Saturnus", "Bima Sakti", "Supernova", "Nebula",
        "Asteroid", "Komet", "Meteor", "Meteoroid", "Astronot", "Satelit", "Tata Surya", "Planet", "Galaksi", "Bintang",
        "Bulan", "Matahari", "Roket", "Mars", "Jupiter", "Saturnus", "Venus", "Merkurius", "Uranus", "Neptunus",
        "Bumi", "Pluto", "Gerhana", "Aurora", "Kawah Bulan", "Debu Kosmik", "Gravitasi", "Orbit", "Atmosfer", "Bintang Neutron",
        "Pulsar", "Quasar", "Materi Gelap", "Energi Gelap", "Big Bang", "ISS", "NASA", "SpaceX", "Andromeda", "Alam Semesta",
        "Ruang Hampa", "Tahun Cahaya", "Gerhana Matahari", "Gerhana Bulan", "Badai Matahari", "Bintang Jatuh", "Pesawat Luar Angkasa", "UFO", "Alien", "Baju Astronot",
        "Helm Astronot", "Kapsul", "Panel Surya", "Radar", "Rasi Bintang", "Orion", "Kosmos", "Bulan Purnama", "Bulan Sabit", "Sinar Kosmik"
    },
    ["Kekuatan Super"] = {
        "Telekinesis", "Telepati", "Terbang", "Invisibilitas", "Regenerasi", "Kecepatan Super", "Kekuatan Super", "Perjalanan Waktu", "Penglihatan Laser", "Penglihatan X-Ray",
        "Pendengaran Super", "Portal Dimensi", "Mengendalikan Api", "Mengendalikan Air", "Mengendalikan Tanah", "Mengendalikan Angin", "Mengendalikan Petir", "Mengendalikan Es", "Mengendalikan Gravitasi", "Berubah Wujud",
        "Kloning", "Kebal", "Membaca Pikiran", "Menghentikan Waktu", "Memanipulasi Realita", "Lompatan Super", "Ilusi", "Menyerap Kekuatan", "Manipulasi Cahaya", "Manipulasi Bayangan",
        "Penyembuhan", "Melihat Masa Depan", "Teleportasi", "Mengecilkan Tubuh", "Memperbesar Tubuh", "Berbicara dengan Hewan", "Napas Api", "Kulit Baja", "Abadi", "Magnetisme",
        "Levitasi", "Hipnotis", "Pengendalian Pikiran", "Menembus Benda", "Elastisitas", "Penglihatan Malam", "Napas Es", "Mengendalikan Cuaca", "Menghilang", "Kamuflase",
        "Perisai Energi", "Tembakan Energi", "Mengendalikan Tumbuhan", "Mengendalikan Suara", "Teriakan Supersonik", "Bernapas di Air", "Sentuhan Racun", "Kecerdasan Super", "Refleks Super", "Menghidupkan Orang Mati"
    },
    ["Reptil"] = {
        "Komodo", "Buaya", "Aligator", "Iguana", "Biawak", "Tokek", "Cicak", "Bunglon", "Kura-kura", "Penyu",
        "Ular Kobra", "Ular Piton", "Ular Sanca", "Ular Welang", "Anakonda", "Ular Laut", "Ular Pohon", "Kadal", "Ular", "Gecko",
        "Tuatara", "Gharial", "Buaya Muara", "Buaya Nil", "Kura-kura Darat", "Kura-kura Air", "Penyu Hijau", "Penyu Lekang", "Ular Hijau", "Ular Hitam",
        "Boa", "King Cobra", "Mamba Hitam", "Ular Derik", "Viper", "Kadal Gurun", "Kadal Air", "Penyu Belimbing", "Penyu Sisik", "Kaiman",
        "Ular Sawah", "Ular Sendok", "Ular Kadut", "Ular Tanah", "Ular Welang", "Ular Weling", "Ular Pucuk", "Ular Tambang", "Ular Jagung", "Ular Susu",
        "Soa Layar", "Kadal Kebun", "Kadal Terbang", "Biawak Air", "Biawak Pohon", "Kura-kura Brazil", "Kura-kura Aldabra", "Kura-kura Galapagos", "Labi-labi", "Tuntong"
    },
    ["Hal-hal di Pesta"] = {
        "Balon", "Kue Ulang Tahun", "Lilin", "Konfeti", "Topi Pesta", "Terompet Pesta", "Kembang Api", "Dekorasi", "Photo Booth", "Lampu Kelap-Kelip",
        "Musik", "DJ", "Undangan", "Hadiah", "Kado", "Pita", "Banner", "Panggung", "MC", "Makanan",
        "Minuman", "Soda", "Kue Tart", "Pinata", "Piring Kertas", "Gelas Plastik", "Sedotan", "Balon Foil", "Balon Helium", "Tiup Lilin",
        "Lagu Ulang Tahun", "Kartu Ucapan", "Bingkisan", "Angpao", "Taplak Meja", "Balon Angka", "Lampu Disko", "Backdrop", "Es Krim", "Popcorn",
        "Permen", "Cokelat", "Sound System", "Band", "Sulap", "Badut", "Bunga", "Kue", "Cupcake", "Lantai Dansa",
        "Bola Disko", "Speaker", "Mikrofon", "Topeng", "Kostum", "Kamera", "Jus", "Es Batu", "Gelas", "Piring",
        "Serbet", "Garpu", "Sendok", "Keripik", "Pizza", "Kue Kering", "Brownies", "Tamu", "Tuan Rumah", "Karaoke",
        "Meja", "Kursi", "Kertas Kado", "Amplop", "Mahkota", "Selempang", "Menu", "Kue Mangkok", "Minuman Dingin", "Lampu"
    },
    ["Alat Musik"] = {
        "Gitar", "Piano", "Biola", "Drum", "Suling", "Terompet", "Harmonika", "Saksofon", "Kolintang", "Sasando",
        "Akordeon", "Kontrabas", "Mandolin", "Xylophone", "Klarinet", "Ukulele", "Rebana", "Kecapi", "Gendang", "Harpa",
        "Keyboard", "Gitar Bass", "Cello", "Flute", "Gong", "Tifa", "Marakas", "Tamborin", "Banjo", "Sitar",
        "Gambus", "Angklung", "Gamelan", "Kendang", "Serunai", "Trombon", "Obo", "Bassoon", "Piccolo", "Timpani",
        "Simbal", "Triangle", "Kastanyet", "Kalimba", "Didgeridoo", "Bagpipe", "Tabla", "Erhu", "Koto", "Rebab",
        "Saluang", "Talempong", "Ketipung", "Bonang", "Saron", "Demung", "Slenthem", "Gender", "Gambang", "Suling Bambu",
        "Karinding", "Siter", "Bende", "Kompang", "Hadrah", "Djembe", "Conga", "Bongo", "Cajon", "Handpan",
        "Synthesizer", "Gitar Listrik", "Gitar Akustik", "Organ", "Viola", "Rekorder", "Tuba", "Kastanyet", "Lonceng", "Ocarina"
    },
    ["Aplikasi"] = {
        "WhatsApp", "Instagram", "TikTok", "Facebook", "YouTube", "Shopee", "Tokopedia", "Gojek", "Grab", "Google",
        "Chrome", "Gmail", "Google Maps", "Spotify", "Netflix", "Discord", "Telegram", "Zoom", "Pinterest", "LinkedIn",
        "Snapchat", "Duolingo", "Messenger", "CapCut", "Canva", "Roblox", "Twitch", "Reddit", "Twitter", "X",
        "Waze", "Lazada", "Traveloka", "OVO", "GoPay", "Dana", "LinkAja", "BCA Mobile", "Flip", "Google Meet",
        "Microsoft Teams", "Notion", "Trello", "Slack", "Figma", "Photoshop", "Lightroom", "Shazam", "SoundCloud", "Threads",
        "Signal", "Viber", "Line", "KakaoTalk", "WeChat", "Skype", "FaceTime", "Vimeo", "Bilibili", "Crunchyroll",
        "Disney+", "Apple TV", "Prime Video", "Vidio", "WeTV", "iQIYI", "Viu", "Tumblr", "Apple Music", "Audible",
        "Kindle", "Kahoot", "Google Classroom", "Google Docs", "Google Sheets", "Google Drive", "Uber", "Amazon", "PayPal", "Safari",
        "Firefox", "Microsoft Edge", "Opera", "Microsoft Word", "Microsoft Excel", "PowerPoint", "Blogger", "Wattpad", "Webtoon", "JOOX"
    },
    ["Bagian Tubuh"] = {
        "Kepala", "Rambut", "Dahi", "Alis", "Mata", "Hidung", "Telinga", "Pipi", "Bibir", "Mulut",
        "Gigi", "Lidah", "Dagu", "Leher", "Bahu", "Dada", "Perut", "Pinggang", "Pinggul", "Punggung",
        "Lengan", "Siku", "Pergelangan Tangan", "Tangan", "Telapak Tangan", "Jari Tangan", "Kuku", "Paha", "Lutut", "Betis",
        "Pergelangan Kaki", "Kaki", "Telapak Kaki", "Jari Kaki", "Tumit", "Bulu Mata", "Bulu Hidung", "Jakun", "Tulang Rusuk", "Tulang Belakang",
        "Pantat", "Ketiak", "Nadi", "Pembuluh Darah", "Kulit", "Otot", "Tulang", "Sendi", "Tengkorak", "Otak",
        "Sumsum Tulang", "Saraf", "Jantung", "Paru-Paru", "Hati", "Empedu", "Pankreas", "Limpa", "Ginjal", "Kandung Kemih",
        "Usus Besar", "Usus Kecil", "Usus Buntu", "Kerongkongan", "Lambung", "Tiroid", "Amandel", "Tenggorokan", "Tendon", "Ligamen",
        "Kelopak Mata", "Bola Mata", "Rahang", "Gusi", "Langit-Langit Mulut", "Tulang Selangka", "Tulang Kering", "Ibu Jari", "Jari Telunjuk", "Jari Tengah",
        "Jari Manis", "Jari Kelingking", "Buku Jari", "Lengan Atas", "Lengan Bawah", "Bisep", "Trisep", "Tulang Paha", "Tempurung Lutut", "Darah"
    },
    ["Bahasa"] = {
        "Indonesia", "Melayu", "Inggris", "Jepang", "Korea", "Mandarin", "Arab", "Spanyol", "Prancis", "Jerman",
        "Rusia", "Hindi", "Thailand", "Vietnam", "Italia", "Portugis", "Belanda", "Turki", "Yunani", "Swedia",
        "Norwegia", "Polandia", "Tagalog", "Bugis", "Madura", "Tamil", "Sunda", "Jawa", "Bali", "Aceh",
        "Batak", "Minangkabau", "Betawi", "Dayak", "Toraja", "Ambon", "Papua", "Ukraina", "Rumania", "Ceko",
        "Hungaria", "Finlandia", "Denmark", "Ibrani", "Persia", "Swahili", "Zulu", "Hausa", "Bengali", "Urdu",
        "Kanton", "Hokkien", "Hakka", "Mongolia", "Kazakh", "Uzbek", "Azerbaijan", "Georgia", "Armenia", "Albania",
        "Serbia", "Kroasia", "Bosnia", "Slovenia", "Slovakia", "Bulgaria", "Latvia", "Lituania", "Estonia", "Irlandia",
        "Wales", "Katalan", "Islandia", "Punjabi", "Marathi", "Gujarati", "Kannada", "Telugu", "Malayalam", "Burma",
        "Khmer", "Lao", "Nepal", "Latin", "Afrikaans", "Maori", "Hawaii", "Banjar", "Sasak", "Makassar"
    },
    ["Barang di Dapur"] = {
        "Kompor", "Panci", "Wajan", "Spatula", "Sendok", "Garpu", "Pisau Dapur", "Talenan", "Mangkuk", "Piring",
        "Gelas", "Kulkas", "Blender", "Mixer", "Oven", "Microwave", "Rice Cooker", "Pembuka Kaleng", "Gelas Ukur", "Sendok Sayur",
        "Sutil", "Ayakan", "Saringan", "Parutan", "Loyang", "Kukusan", "Ketel", "Teko", "Cangkir", "Sumpit",
        "Nampan", "Botol Minyak", "Toples", "Cobek", "Ulekan", "Panci Presto", "Air Fryer", "Juicer", "Pemanggang Roti", "Cetakan Kue",
        "Pengocok Telur", "Dandang", "Baskom", "Mug", "Timbangan Dapur", "Cetakan Es", "Aluminium Foil", "Botol Saus", "Tempat Bumbu", "Wastafel",
        "Keran Air", "Pisau", "Penjepit Makanan", "Pengupas Buah", "Pemeras Jeruk", "Dispenser", "Termos", "Tempat Garam", "Tempat Gula", "Tempat Roti",
        "Tupperware", "Tisu Dapur", "Serbet", "Celemek", "Sarung Tangan Oven", "Sabun Cuci Piring", "Spons Cuci Piring", "Rak Piring", "Lemari Dapur", "Meja Dapur",
        "Tempat Sampah", "Tabung Gas", "Selang Gas", "Korek Api", "Sendok Teh", "Sendok Makan", "Piring Saji", "Mangkuk Sup", "Gelas Kaca", "Corong"
    },
    ["Barang di Kamar Mandi"] = {
        "Sabun", "Shampo", "Kondisioner", "Sikat Gigi", "Pasta Gigi", "Handuk", "Gayung", "Ember", "Cermin", "Shower",
        "Sikat WC", "Keset", "Deodoran", "Lulur", "Wastafel", "Keran Air", "Sandal Jepit", "Pembersih Lantai", "Baskom", "Sikat Lantai",
        "Bathtub", "Tisu Toilet", "Sabun Cuci Muka", "Gelas Kumur", "Pewangi Ruangan", "Sabun Cair", "Tempat Sabun", "Rak Handuk", "Spons Mandi", "Obat Kumur",
        "Kapas", "Cotton Bud", "Pisau Cukur", "Krim Cukur", "Pomade", "Hair Dryer", "Sisir", "Sikat Rambut", "Jepit Rambut", "Timbangan Badan",
        "Lampu Kamar Mandi", "Tirai Shower", "Sabun Bayi", "Bedak", "Lotion", "Toner", "Gantungan Handuk", "Keranjang Baju Kotor", "Batu Apung", "Sabun Batang",
        "Toilet", "Kloset", "Saluran Air", "Tempat Sikat Gigi", "Benang Gigi", "Pinset", "Gunting Kuku", "Kikir Kuku", "Catokan Rambut", "Minyak Rambut",
        "Parfum", "Pembersih Wajah", "Masker Wajah", "Pelembab", "Tabir Surya", "Kotak P3K", "Plester", "Jubah Mandi", "Lilin Aromaterapi", "Keramik",
        "Tempat Sampah", "Pemutih", "Disinfektan", "Tisu Basah", "Handuk Muka", "Topi Mandi", "Bidet", "Bangku Kecil", "Sabun Cuci Tangan", "Pipa"
    },
    ["Barang Elektronik"] = {
        "Televisi", "Laptop", "Smartphone", "Tablet", "Kulkas", "Mesin Cuci", "AC", "Kipas Angin", "Setrika", "Microwave",
        "Speaker", "Kamera", "Printer", "Proyektor", "Smartwatch", "Vacuum Cleaner", "Hair Dryer", "Router", "Powerbank", "Dispenser",
        "Harddisk", "Flashdisk", "Headset", "Earphone", "Lampu LED", "Monitor", "Keyboard", "Mouse", "Charger", "Radio",
        "DVD Player", "CCTV", "Drone", "Action Camera", "Smart TV", "PlayStation", "Xbox", "Nintendo Switch", "Earbuds", "Webcam",
        "Scanner", "Modem", "Air Purifier", "Humidifier", "Rice Cooker", "Blender", "Headphone", "Joystick", "VR Headset", "Dashcam",
        "Kamera Digital", "Kamera DSLR", "Tripod", "Ring Light", "Mikrofon", "Amplifier", "Subwoofer", "Soundbar", "Home Theater", "HP",
        "Komputer", "Kabel HDMI", "Kabel USB", "Stop Kontak", "Smart Speaker", "Lampu Pintar", "Kunci Pintar", "Termostat", "Baby Monitor", "Kindle",
        "Kalkulator", "Jam Digital", "Jam Alarm", "Oven Listrik", "Toaster", "Air Fryer", "Ketel Listrik", "Mesin Jahit", "Solder", "Stopkontak"
    },
    ["Barang Mahal"] = {
        "Berlian", "Emas Batangan", "Jam Tangan Mewah", "Mobil Sport", "Yacht", "Jet Pribadi", "Helikopter", "Pulau Pribadi", "Penthouse", "Villa Mewah",
        "Lukisan Langka", "Mutiara", "Safir", "Ruby", "Zamrud", "Jam Rolex", "Tas Hermes", "Tas Louis Vuitton", "Sepatu Mewah", "Perhiasan Emas",
        "Kalung Berlian", "Cincin Berlian", "Gelang Berlian", "Mobil Lamborghini", "Mobil Ferrari", "Mobil Bugatti", "Rolls-Royce", "Kapal Pesiar", "Istana", "Rumah Mewah",
        "Koleksi Seni", "Anggur Langka", "Kaviar", "Truffle", "Karpet Persia", "Piano Grand", "Kristal", "Porselen Langka", "Batu Meteorit", "Parfum Mewah",
        "Tas Chanel", "Tas Dior", "Tas Prada", "Tas Gucci", "Jam Patek Philippe", "Jam Richard Mille", "Supercar", "Hypercar", "Emas", "Platinum",
        "Mahkota", "Tiara", "Kastil", "Limusin", "Porsche", "Bentley", "Aston Martin", "McLaren", "Patung Antik", "Barang Antik",
        "Koin Langka", "Perangko Langka", "Sampanye", "Daging Wagyu", "Saffron", "Lobster", "Kopi Luwak", "PC Gaming", "Tiket Luar Angkasa", "Hotel Bintang Lima",
        "Resor", "Gedung Pencakar Langit", "Kuda Pacu", "Akuarium Raksasa", "Home Theater", "Kolam Renang", "Sauna", "Koki Pribadi", "Pengawal", "Sopir Pribadi"
    },
    ["Benda Tajam"] = {
        "Pisau", "Gunting", "Silet", "Jarum", "Paku", "Pedang", "Golok", "Parang", "Kapak", "Tombak",
        "Gergaji", "Keris", "Sabit", "Belati", "Cutter", "Celurit", "Rencong", "Badik", "Kail Pancing", "Jarum Suntik",
        "Kawat Berduri", "Pisau Lipat", "Pisau Dapur", "Pisau Roti", "Gergaji Besi", "Pahat", "Obeng Minus", "Mata Bor", "Pecahan Kaca", "Duri Ikan",
        "Duri Tanaman", "Paku Payung", "Staples", "Mata Panah", "Ujung Pensil", "Tusuk Gigi", "Tusuk Sate", "Garpu", "Pecahan Keramik", "Skalpel",
        "Pisau Bedah", "Katana", "Kapak Kecil", "Peniti", "Jarum Jahit", "Sekrup", "Harpun", "Anak Panah", "Bayonet", "Pisau Mentega",
        "Pisau Steak", "Pemotong Pizza", "Pengupas", "Parutan", "Gergaji Mesin", "Gergaji Tangan", "Gunting Rumput", "Duri Landak", "Duri Kaktus", "Duri Mawar",
        "Sengat Lebah", "Sengat Kalajengking", "Taring Ular", "Gigi Hiu", "Cakar Kucing", "Cakar Elang", "Capit Kepiting", "Es Batu Runcing", "Serpihan Kayu", "Ujung Kertas"
    },
    ["Benda yang Berputar"] = {
        "Roda", "Kipas Angin", "Baling-Baling", "Gasing", "Bor Listrik", "Blender", "Bianglala", "Setir Mobil", "Mesin Cuci", "CD",
        "DVD", "Roda Sepeda", "Roda Mobil", "Mixer", "Kincir Angin", "Komidi Putar", "Turbin", "Gear", "Katrol", "Piringan Hitam",
        "Baling Helikopter", "Rol Kabel", "Jarum Kompas", "Kaset", "Propeler Kapal", "Roda Hamster", "Yoyo", "Kincir Air", "Generator", "Motor Listrik",
        "Mesin Jahit", "Reel Pancing", "Gulungan Benang", "Roda Pemintal", "Jam", "Jarum Jam", "Ban", "Giroskop", "Roda Gigi", "Kipas Plafon",
        "Beyblade", "Fidget Spinner", "Hula Hoop", "Cakram", "Frisbee", "Bumerang", "Koin", "Harddisk", "Baut", "Mur",
        "Batu Gerinda", "Mata Gergaji", "Pintu Putar", "Kursi Putar", "Planet", "Bumi", "Bulan", "Matahari", "Tornado", "Angin Puyuh",
        "Pusaran Air", "Roda Rolet", "Bola", "Ban Mobil", "Ban Motor", "Roda Kereta", "Poros", "Roller", "Dinamo", "Baling Pesawat"
    },
    ["Benda yang Bulat"] = {
        "Bola", "Kelereng", "Koin", "Piring", "Globe", "Semangka", "Jeruk", "Apel", "Tomat", "Bakso",
        "Donat", "Telur", "Bola Basket", "Bola Sepak", "Bola Tenis", "Bola Pingpong", "Bola Golf", "Ban Mobil", "Roda", "Cincin",
        "Gelang", "Jam Dinding", "Lampu Bohlam", "Tutup Botol", "Kancing Baju", "Kelengkeng", "Anggur", "Kue Tart", "Rambutan", "Duku",
        "Leci", "Blueberry", "Ceri", "Markisa", "Buah Naga", "Melon", "Bola Biliar", "Bola Bowling", "Planet", "Bola Futsal",
        "Bola Voli", "Bola Kasti", "Medali", "Mangkuk", "Nampan", "Tutup Panci", "Kompas", "Bola Mata", "Pizza", "Balon",
        "Gelembung", "Mutiara", "Manik-Manik", "Tutup Kaleng", "Penutup Lubang", "Frisbee", "CD", "DVD", "Pai", "Biskuit",
        "Bagel", "Pancake", "Wafel", "Persik", "Plum", "Bawang", "Kentang", "Kacang Polong", "Lemon", "Jeruk Nipis",
        "Kelapa", "Kuning Telur", "Matahari", "Bulan", "Bumi", "Lensa", "Kaca Pembesar", "Cermin Bulat", "Hula Hoop", "Setir Mobil",
        "Bianglala", "Stopwatch", "Kubah", "Balon Udara", "Bola Dunia", "Onde-Onde", "Klepon", "Bola Salju", "Bola Karet", "Tombol"
    },
    ["Buah dan Sayuran"] = {
        "Apel", "Pisang", "Jeruk", "Mangga", "Semangka", "Anggur", "Stroberi", "Wortel", "Bayam", "Tomat",
        "Brokoli", "Terong", "Mentimun", "Alpukat", "Melon", "Rambutan", "Kacang Panjang", "Bawang Merah", "Bawang Putih", "Kelengkeng",
        "Seledri", "Kubis", "Labu", "Nanas", "Pepaya", "Salak", "Durian", "Kelapa", "Kangkung", "Sawi",
        "Buncis", "Jagung", "Kentang", "Cabai", "Pir", "Nangka", "Leci", "Sirsak", "Belimbing", "Jambu Biji",
        "Jambu Air", "Kiwi", "Lemon", "Jeruk Nipis", "Markisa", "Buah Naga", "Manggis", "Duku", "Kesemek", "Ceri",
        "Blueberry", "Raspberry", "Blackberry", "Persik", "Plum", "Aprikot", "Zaitun", "Kurma", "Bengkuang", "Ubi Jalar",
        "Talas", "Oyong", "Labu Siam", "Labu Kuning", "Pare", "Paprika", "Asparagus", "Lobak", "Rebung", "Daun Bawang",
        "Jamur", "Jamur Tiram", "Jamur Kuping", "Kembang Kol", "Selada", "Timun", "Zucchini", "Jahe", "Kunyit", "Lengkuas",
        "Kacang Polong", "Okra", "Edamame", "Delima", "Kedondong", "Sawo", "Sukun", "Cempedak", "Singkong", "Bit"
    },
    ["Bunga dan Tanaman"] = {
        "Mawar", "Melati", "Anggrek", "Bunga Matahari", "Tulip", "Kaktus", "Raflesia", "Edelweis", "Lavender", "Sakura",
        "Kamboja", "Kenanga", "Teratai", "Dahlia", "Krisan", "Aster", "Pakis", "Lidah Buaya", "Bonsai", "Bugenvil",
        "Adenium", "Pohon Beringin", "Pohon Bambu", "Rumput", "Pohon Kelapa", "Pohon Mangga", "Pohon Pisang", "Pohon Cemara", "Pohon Pinus", "Pohon Oak",
        "Bambu", "Bunga Lili", "Bunga Iris", "Bunga Peoni", "Bunga Poppy", "Anyelir", "Sirih", "Pandan", "Jahe", "Kunyit",
        "Serai", "Pohon Jambu", "Pohon Rambutan", "Pohon Durian", "Pohon Nangka", "Pohon Pepaya", "Bunga Kertas", "Bunga Pukul Empat", "Flamboyan", "Monstera",
        "Janda Bolong", "Lidah Mertua", "Kuping Gajah", "Gelombang Cinta", "Keladi", "Aglonema", "Bunga Sepatu", "Bunga Bakung", "Dandelion", "Marigold",
        "Eceng Gondok", "Violet", "Begonia", "Azalea", "Magnolia", "Hydrangea", "Wisteria", "Gladiol", "Enceng Gondok", "Lumut",
        "Semanggi", "Gandum", "Jagung", "Tebu", "Alang-Alang", "Pohon Jati", "Pohon Mahoni", "Pohon Karet", "Pohon Sawit", "Pohon Apel"
    },
    ["Burung"] = {
        "Elang", "Merpati", "Merak", "Flamingo", "Penguin", "Kakatua", "Cendrawasih", "Kasuari", "Bangau", "Gagak",
        "Burung Hantu", "Kenari", "Lovebird", "Nuri", "Beo", "Jalak", "Perkutut", "Kutilang", "Pipit", "Puyuh",
        "Ayam", "Bebek", "Angsa", "Kalkun", "Camar", "Albatros", "Raja Udang", "Pelikan", "Kolibri", "Pelatuk",
        "Murai", "Cucak Rawa", "Kacer", "Pleci", "Prenjak", "Ciblek", "Anis Merah", "Trucukan", "Garuda", "Rajawali",
        "Kondor", "Elang Laut", "Elang Jawa", "Toucan", "Macaw", "Kookaburra", "Jalak Bali", "Murai Batu", "Cucak Hijau", "Branjangan",
        "Tekukur", "Puter", "Merpati Pos", "Dara", "Burung Gereja", "Burung Layang-Layang", "Burung Unta", "Emu", "Kiwi", "Rangkong",
        "Enggang", "Kuntul", "Ibis", "Belibis", "Itik", "Ayam Jago", "Ayam Betina", "Parkit", "Kakatua Jambul Kuning", "Cendrawasih Merah",
        "Burung Madu", "Burung Manyar", "Burung Kepodang", "Burung Gelatik", "Burung Walet", "Burung Sriti", "Burung Pelatuk", "Burung Camar", "Burung Gagak", "Alap-Alap"
    },
    ["Camilan"] = {
        "Keripik Kentang", "Keripik Singkong", "Popcorn", "Cokelat", "Permen", "Biskuit", "Wafer", "Kacang Goreng", "Gorengan", "Pisang Goreng",
        "Tahu Isi", "Bakwan", "Martabak Manis", "Kue Cubit", "Nastar", "Kastengel", "Makaroni Goreng", "Churros", "Basreng", "Cilok",
        "Cireng", "Kerupuk", "Kue Bolu", "Kue Lapis", "Risol", "Pastel", "Donat", "Es Krim", "Puding", "Jelly",
        "Agar-Agar", "Chiki", "Oreo", "Pringles", "Snickers", "KitKat", "Marshmallow", "Pretzel", "Nachos", "Kacang Almond",
        "Kacang Mete", "Granola Bar", "Mochi", "Takoyaki", "Keripik Sukun", "Keripik Talas", "Keripik Bayam", "Keripik Pisang", "Keripik Tempe", "Keripik Tahu",
        "Emping", "Pocky", "Cokelat Batang", "Kue Kering", "Brownies", "Cupcake", "Muffin", "Croissant", "Wafel", "Pancake",
        "Roti Bakar", "Stik Keju", "Yogurt", "Kismis", "Kacang Tanah", "Kacang Atom", "Kacang Sukro", "Kacang Polong", "Kuaci", "Edamame",
        "Acar", "Dendeng", "Sosis Bakar", "Bakso Bakar", "Sempol", "Telur Gulung", "Tahu Bulat", "Cimol", "Seblak Kering", "Batagor Kering",
        "Lumpia", "Otak-Otak", "Pempek Kecil", "Siomay Kering", "Kue Sus", "Kue Putri Salju", "Kue Lidah Kucing", "Rempeyek", "Opak", "Rengginang"
    },
    ["Cuaca dan Bencana"] = {
        "Hujan", "Badai", "Petir", "Kilat", "Mendung", "Cerah", "Kabut", "Angin Kencang", "Gerimis", "Panas Terik",
        "Berawan", "Puting Beliung", "Tornado", "Badai Salju", "Hujan Es", "Angin Topan", "Topan", "Siklon", "Badai Pasir", "Gelombang Panas",
        "Kebakaran Hutan", "Banjir", "Banjir Bandang", "Tanah Longsor", "Tsunami", "Gempa Bumi", "Gunung Meletus", "Kekeringan", "Angin Ribut", "El Nino",
        "La Nina", "Pelangi", "Embun", "Salju", "Es", "Hujan Meteor", "Gerhana Matahari", "Gerhana Bulan", "Aurora", "Kabut Tebal",
        "Polusi Udara", "Asap", "Hujan Lebat", "Hujan Asam", "Kabut Asap", "Abu Vulkanik", "Lahar Dingin", "Lahar Panas", "Awan Panas", "Erosi",
        "Abrasi", "Banjir Rob", "Gelombang Tinggi", "Angin Laut", "Angin Darat", "Musim Hujan", "Musim Kemarau", "Musim Dingin", "Musim Panas", "Musim Semi",
        "Musim Gugur", "Longsor", "Lumpur Lapindo", "Gempa Susulan", "Guntur", "Langit Cerah", "Kelembapan", "Embun Beku", "Wabah", "Pandemi"
    },
    ["Emosi"] = {
        "Senang", "Sedih", "Marah", "Takut", "Cemas", "Malu", "Cinta", "Benci", "Bosan", "Kesal",
        "Iri", "Santai", "Gembira", "Bahagia", "Rindu", "Panik", "Lega", "Puas", "Bangga", "Terkejut",
        "Semangat", "Kecewa", "Jengkel", "Khawatir", "Tersinggung", "Antusias", "Nostalgia", "Kesepian", "Frustrasi", "Gugup",
        "Percaya Diri", "Optimis", "Pesimis", "Bersyukur", "Heran", "Kagum", "Jijik", "Kasihan", "Empati", "Simpati",
        "Penasaran", "Bingung", "Canggung", "Kaget", "Terharu", "Haru", "Galau", "Depresi", "Stres", "Tenang",
        "Damai", "Harapan", "Duka", "Putus Asa", "Ngeri", "Murka", "Dendam", "Cemburu", "Serakah", "Bersalah",
        "Menyesal", "Takjub", "Ragu", "Curiga", "Percaya", "Berani", "Tekad", "Motivasi", "Inspirasi", "Tidak Sabar",
        "Acuh", "Kasih Sayang", "Lembut", "Ramah", "Geli", "Ceria", "Pemalu", "Gelisah", "Tegang", "Hampa"
    },
    ["Game Roblox"] = {
        "Blox Fruits", "Brookhaven", "Adopt Me", "Tower of Hell", "Jailbreak", "Doors", "Arsenal", "Piggy", "Royale High", "MeepCity",
        "Murder Mystery 2", "Bee Swarm Simulator", "Natural Disaster Survival", "Build A Boat For Treasure", "Pet Simulator 99", "Anime Defenders", "Dress to Impress", "Work at a Pizza Place", "Survive the Killer", "BedWars",
        "Evade", "Fisch", "Rivals", "Blade Ball", "King Legacy", "Mic Up", "Obby Creator", "Escape Room", "Tycoon", "Simulator",
        "Deepwoken", "Arcane Odyssey", "Fruit Battlegrounds", "Sols RNG", "Funky Friday", "Islands", "Lumber Tycoon 2", "Mining Simulator", "Ninja Legends", "Ghost Simulator",
        "Shindo Life", "Demonfall", "Ro-Ghoul", "All Star Tower Defense", "Tower Defense Simulator", "The Mimic", "Apeirophobia", "3008", "Breaking Point", "Da Hood",
        "Criminality", "Phantom Forces", "Zombie Attack", "Tower Battles", "Entry Point", "The Strongest Battlegrounds", "Flood Escape 2", "Catalog Avatar Creator", "Welcome to Bloxburg", "Pet Simulator X",
        "Toilet Tower Defense", "Dandy's World", "Jujutsu Shenanigans", "Counter Blox", "Theme Park Tycoon 2", "Restaurant Tycoon 2", "Vehicle Simulator", "Driving Empire", "Greenville", "Car Dealership Tycoon",
        "Mad City", "Prison Life", "Flee the Facility", "Rainbow Friends", "Anime Adventures", "Anime Vanguards", "Grand Piece Online", "Your Bizarre Adventure", "Slap Battles", "Combat Warriors",
        "Livetopia", "Berry Avenue", "Epic Minigames", "Speed Run 4", "Loomian Legacy", "Creatures of Sonaria", "Dragon Adventures", "Hide and Seek Extreme", "KAT", "Malam Sama Ayam"
    },
    ["Gaya Rambut"] = {
        "Pendek", "Panjang", "Botak", "Bob", "Keriting", "Lurus", "Ikal", "Kepang", "Sanggul", "Ponytail",
        "Kuncir Kuda", "Dreadlocks", "Mohawk", "Undercut", "Fade", "Buzz Cut", "Crew Cut", "Pixie", "Afro", "Layer",
        "Wolfcut", "Comma Hair", "Belah Tengah", "Belah Pinggir", "Poni Depan", "Poni Samping", "Mullet", "Cepol", "Bun", "Space Buns",
        "French Braid", "Dutch Braid", "Fishtail Braid", "Cornrows", "Messy Bun", "Slicked Back", "Quiff", "Pompadour", "Side Part", "Caesar Cut",
        "French Crop", "Ivy League", "Faux Hawk", "Skin Fade", "High Fade", "Mid Fade", "Low Fade", "Taper Fade", "Drop Fade", "Edgar Cut",
        "Burst Fade", "Shag", "Curtain Bangs", "Ombre", "Balayage", "Box Braids", "Kuncir Dua", "Konde", "Bergelombang", "Poni",
        "Bob Panjang", "Potongan Mangkok", "Man Bun", "Spiky", "Gimbal", "Sasak", "Kribo", "Cepak", "Klimis", "Semi Botak"
    },
    ["Hal yang Bisa Menyala"] = {
        "Lampu", "Lilin", "Api", "Senter", "Korek Api", "Obor", "Lentera", "Lampu LED", "Lampu Jalan", "Lampu Tidur",
        "Kembang Api", "Lampu Neon", "Lampu Disko", "Mercusuar", "Api Unggun", "Layar HP", "Lampu Lalu Lintas", "Lampu Darurat", "Lampu Sorot", "Bintang Jatuh",
        "Korek Gas", "Bara Api", "Lampu Kilat", "Lampu Natal", "Kunang-Kunang", "Lava", "Meteor", "Bintang", "Matahari", "Petir",
        "Fosfor", "Lampu Pijar", "Laser", "Suar", "Lampu Belajar", "Lampu Mobil", "Lampu Motor", "Layar TV", "Layar Laptop", "Layar Monitor",
        "Lampu Belajar", "Lampu Gantung", "Lampu Taman", "Lampu Senter", "Lampu Kepala", "Lampu Tambang", "Obor Bambu", "Pelita", "Cempor", "Petromaks",
        "Kompor Gas", "Lilin Ulang Tahun", "Lilin Aromaterapi", "Bunga Api", "Petasan", "Kilat Petir", "Magma", "Arang Menyala", "Kayu Bakar", "Kertas Terbakar"
    },
    ["Hal yang Bisa Terbang"] = {
        "Pesawat", "Helikopter", "Drone", "Layang-Layang", "Balon Udara", "Roket", "Burung", "Kupu-Kupu", "Lebah", "Capung",
        "Nyamuk", "Lalat", "Kumbang", "Elang", "Merpati", "Camar", "Bangau", "Kelelawar", "Tupai Terbang", "Paralayang",
        "Gantole", "Pesawat Tempur", "Balon Gas", "Pesawat Kertas", "Pesawat Jet", "Burung Hantu", "Belalang", "Tawon", "Ngengat", "Laron",
        "Semut Bersayap", "Biji Dandelion", "Parasut", "Jetpack", "Pesawat Ulang-Alik", "Satelit", "Ikan Terbang", "Ular Terbang", "Katak Terbang", "Kadal Terbang",
        "Naga", "Pegasus", "Griffin", "Phoenix", "Peri", "Superhero", "Sapu Penyihir", "Karpet Terbang", "Frisbee", "Bumerang",
        "Shuttlecock", "Kok", "Anak Panah", "Peluru", "Rudal", "UFO", "Burung Gereja", "Burung Gagak", "Pelikan", "Albatros",
        "Flamingo", "Angsa", "Bebek", "Kolibri", "Pelatuk", "Burung Beo", "Merak", "Kunang-Kunang", "Kepik", "Jangkrik",
        "Bulu", "Daun Kering", "Salju", "Gelembung", "Asap", "Debu", "Awan", "Balon", "Kapal Udara", "Zeppelin"
    },
    ["Hal yang Dingin"] = {
        "Es Batu", "Salju", "Es Krim", "Kulkas", "Freezer", "Air Dingin", "Antartika", "Kutub Utara", "Kutub Selatan", "Air Es",
        "Es Teh", "Es Jeruk", "Es Campur", "Es Serut", "Es Loli", "Es Kelapa", "Es Buah", "Air Mineral Dingin", "Angin Malam", "Angin Gunung",
        "Ruang Ber-AC", "Daun Mint", "Permen Mint", "Mentol", "Gunung Es", "Iceberg", "Gletser", "Tundra", "Badai Salju", "Embun Beku",
        "Nitrogen Cair", "Dry Ice", "Es Kering", "Danau Beku", "Sungai Beku", "Es", "Hujan Es", "Butiran Salju", "Bola Salju", "Boneka Salju",
        "Siberia", "Alaska", "Musim Dingin", "AC", "Kotak Es", "Kamar Mayat", "Gua Es", "Gelato", "Sorbet", "Yogurt Beku",
        "Milkshake", "Es Kopi", "Soda Dingin", "Jus Dingin", "Pizza Beku", "Kompres Dingin", "Mandi Air Dingin", "Kolam Renang", "Sungai Pegunungan", "Laut Dalam",
        "Angin Musim Dingin", "Lantai Keramik", "Lantai Marmer", "Igloo", "Benteng Salju", "Puncak Gunung", "Embun Pagi", "Kabut Dingin", "Hujan Dingin", "Ruang Pendingin"
    },
    ["Hal yang Panas"] = {
        "Api", "Matahari", "Lava", "Magma", "Kompor", "Setrika", "Oven", "Bara Api", "Air Panas", "Air Mendidih",
        "Sinar Matahari", "Gurun Pasir", "Kawah", "Knalpot Motor", "Mesin Mobil", "Uap Panas", "Wajan Panas", "Kopi Panas", "Teh Panas", "Sup Panas",
        "Susu Panas", "Api Unggun", "Besi Panas", "Solder", "Las Listrik", "Lilin Menyala", "Pemanas Ruangan", "Sauna", "Sumber Air Panas", "Geyser",
        "Aspal Panas", "Pasir Pantai Siang", "Atap Seng", "Mesin Jet", "Reaktor Nuklir", "Bintang", "Kilat", "Plasma", "Tungku", "Perapian",
        "Gunung Berapi", "Percikan Api", "Kebakaran Hutan", "Obor", "Korek Api", "Pemanggang", "Barbeku", "Toaster", "Ketel", "Cokelat Panas",
        "Kaldu", "Cabai", "Saus Pedas", "Wasabi", "Jahe", "Gurun Sahara", "Musim Panas", "Gelombang Panas", "Hair Dryer", "Catokan Rambut",
        "Radiator", "Cerobong Asap", "Knalpot", "Rem Cakram", "Meteor", "Demam", "Jacuzzi", "Bantal Pemanas", "Arang", "Batu Bara",
        "Dupa", "Kembang Api", "Petasan", "Kari", "Makanan Pedas", "Microwave", "Roti Bakar", "Baja Meleleh", "Roket", "Kamar Pengap"
    },
    ["Hal-hal Berwarna Biru"] = {
        "Langit", "Laut", "Safir", "Celana Jeans", "Bola Biru", "Lampu Biru", "Lavender", "Bunga Iris", "Blueberry", "Plum",
        "Anggur Biru", "Kupu-Kupu Biru", "Kolam Renang", "Air Laut", "Batu Safir", "Topaz Biru", "Tinta Biru", "Cat Biru", "Pulpen Biru", "Buku Biru",
        "Tas Biru", "Sepatu Biru", "Kaos Biru", "Kemeja Biru", "Payung Biru", "Topi Biru", "Pita Biru", "Botol Biru", "Cangkir Biru", "Kertas Biru",
        "Pintu Biru", "Dinding Biru", "Bendera Biru", "Mobil Biru", "Motor Biru", "Sepeda Biru", "Seragam Polisi", "Lapis Lazuli", "Pirus", "Turquoise",
        "Biru Dongker", "Biru Muda", "Biru Tua", "Biru Langit", "Burung Merak", "Paus Biru", "Ikan Dori", "Marlin", "Hiu", "Lumba-Lumba",
        "Katak Biru", "Hydrangea", "Es", "Gletser", "Air", "Sungai", "Danau", "Air Terjun", "Air Mata", "Bumi",
        "Neptunus", "Uranus", "Api Gas", "Denim", "Krayon Biru", "Spidol Biru", "Smurf", "Sonic", "Doraemon", "Stitch",
        "Jin Aladin", "Tameng Captain America", "Logo Facebook", "Logo Twitter", "Logo Telegram", "Logo PayPal", "Logo Discord", "Ikon Bluetooth", "Ikon WiFi", "Kaleng Pepsi"
    },
    ["Hal-hal Berwarna Hijau"] = {
        "Daun", "Rumput", "Pohon", "Kaktus", "Bayam", "Brokoli", "Timun", "Alpukat", "Kiwi", "Apel Hijau",
        "Anggur Hijau", "Semak", "Lumut", "Hutan", "Padi", "Zamrud", "Matcha", "Daun Teh", "Sawi Hijau", "Jeruk Nipis",
        "Batu Zamrud", "Cat Hijau", "Tinta Hijau", "Kaos Hijau", "Tas Hijau", "Sepatu Hijau", "Topi Hijau", "Bola Hijau", "Kertas Hijau", "Lampu Hijau",
        "Papan Tulis", "Lapangan Bola", "Lapangan Golf", "Hutan Pinus", "Kebun Teh", "Sawah", "Daun Pisang", "Daun Pandan", "Selada", "Batu Giok",
        "Giok", "Katak", "Semanggi", "Pistachio", "Hutan Hujan", "Pakis", "Bambu", "Lidah Buaya", "Rumput Laut", "Ganggang",
        "Kubis", "Zucchini", "Seledri", "Asparagus", "Kacang Polong", "Buncis", "Paprika Hijau", "Jalapeno", "Okra", "Edamame",
        "Pir", "Melon", "Kulit Semangka", "Teh Hijau", "Daun Mint", "Kemangi", "Peterseli", "Daun Ketumbar", "Wasabi", "Guacamole",
        "Acar", "Zaitun", "Kura-Kura", "Penyu", "Buaya", "Aligator", "Iguana", "Bunglon", "Tokek", "Ular Hijau",
        "Ulat", "Belalang", "Belalang Sembah", "Jangkrik", "Burung Kolibri", "Burung Beo", "Parkit", "Uang Dolar", "Bola Tenis", "Hulk"
    },
    ["Hal-hal Berwarna Merah"] = {
        "Apel Merah", "Tomat", "Stroberi", "Cabai", "Mawar Merah", "Darah", "Lipstik Merah", "Bata Merah", "Lampu Merah", "Bendera Merah",
        "Ceri", "Delima", "Ruby", "Batu Ruby", "Cabai Rawit", "Semangka", "Kaos Merah", "Baju Merah", "Topi Merah", "Tas Merah",
        "Sepatu Merah", "Cat Merah", "Bola Merah", "Lampu Rem", "Mobil Merah", "Ferrari", "Bunga Poppy", "Tulip Merah", "Cranberry", "Raspberry",
        "Tomat Ceri", "Lobster", "Kepiting", "Udang Matang", "Sambal", "Saus Tomat", "Mobil Pemadam", "Rambu Stop", "Apel", "Paprika Merah",
        "Lobak Merah", "Buah Bit", "Kepik", "Bintang Laut", "Ikan Badut", "Panda Merah", "Rubah", "Flamingo", "Phoenix", "Lava",
        "Magma", "Api", "Bara Api", "Planet Mars", "Batu Bata", "Baju Sinterklas", "Hati", "Karpet Merah", "Sarung Tinju", "Tabung Pemadam",
        "Palang Merah", "Logo YouTube", "Logo Netflix", "Kaleng Coca-Cola", "Saus Sambal", "Anggur Merah", "Bunga Sepatu", "Anyelir", "Daun Maple", "Krayon Merah",
        "Spidol Merah", "Balon Merah", "Pita Merah", "Kartu Merah", "Bola Poke", "Topi Mario", "Kostum Spider-Man", "Armor Iron Man", "Kostum Flash", "Deadpool",
        "Laser", "Kuteks Merah", "Kue Red Velvet", "Bawang Merah", "Kacang Merah", "Jambu Air", "Buah Naga", "Kurma Merah", "Kertas Angpao", "Lampion"
    },
    ["Hal-hal di Bandara"] = {
        "Pesawat", "Terminal", "Koper", "Paspor", "Tiket", "Boarding Pass", "Gate", "Bagasi", "Mesin X-Ray", "Imigrasi",
        "Bea Cukai", "Landasan Pacu", "Menara Kontrol", "Pilot", "Pramugari", "Ruang Tunggu", "Lounge", "Petugas Keamanan", "Troli Barang", "Papan Jadwal",
        "Garbarata", "Label Bagasi", "Peta Bandara", "Konter Check-In", "Duty Free", "Restoran Bandara", "Kafe", "ATM", "Money Changer", "Toilet",
        "Mushola", "Ruang VIP", "Baggage Claim", "Conveyor Belt", "Bus Bandara", "Taksi", "Area Parkir", "Hangar", "Radar", "Pesawat Jet",
        "Kopilot", "Awak Kabin", "Penumpang", "Tas Ransel", "Timbangan Bagasi", "Detektor Logam", "Kartu Identitas", "Visa", "Stempel Paspor", "Tangga Pesawat",
        "Truk Bahan Bakar", "Pusat Informasi", "Stasiun Pengisian Daya", "WiFi", "Layar Keberangkatan", "Layar Kedatangan", "Anjing Pelacak", "Polisi Bandara", "Kursi Roda", "Kereta Dorong Bayi",
        "Toko Buku", "Toko Suvenir", "Mesin Penjual Otomatis", "Sabuk Pengaman", "Pelampung", "Masker Oksigen", "Kabin Pesawat", "Kokpit", "Sayap Pesawat", "Mesin Pesawat"
    },
    ["Hal-hal di Pantai"] = {
        "Pasir", "Ombak", "Laut", "Matahari", "Payung Pantai", "Kursi Pantai", "Handuk Pantai", "Kacamata Hitam", "Tabir Surya", "Bola Pantai",
        "Kerang", "Batu Karang", "Pohon Kelapa", "Kepiting", "Bintang Laut", "Ubur-Ubur", "Ikan", "Terumbu Karang", "Kapal Nelayan", "Perahu",
        "Pelampung", "Tikar Pantai", "Sandal Jepit", "Topi Pantai", "Baju Renang", "Snorkel", "Kaki Katak", "Papan Selancar", "Jet Ski", "Banana Boat",
        "Mercusuar", "Dermaga", "Warung Pantai", "Es Kelapa", "Air Kelapa", "Ikan Bakar", "Kapal Pesiar", "Burung Camar", "Penyu", "Lumba-Lumba",
        "Istana Pasir", "Ember", "Sekop", "Kayu Apung", "Rumput Laut", "Kelomang", "Burung Pelikan", "Koral", "Kerikil", "Menara Penjaga Pantai",
        "Penjaga Pantai", "Peluit", "Teropong", "Tempat Tidur Gantung", "Tenda", "Selimut", "Frisbee", "Bola Voli", "Jaring Voli", "Layang-Layang",
        "Kacamata Renang", "Bikini", "Celana Renang", "Topi Matahari", "Sunblock", "Lidah Buaya", "Botol Air", "Es Batu", "Keranjang Piknik", "Sandwich",
        "Semangka", "Es Krim", "Speaker Bluetooth", "Kamera", "Angin Laut", "Matahari Terbit", "Matahari Terbenam", "Api Unggun", "Cakrawala", "Pesisir"
    },
    ["Hal-hal di Restoran"] = {
        "Menu", "Pelayan", "Meja Makan", "Kursi", "Piring", "Sendok", "Garpu", "Gelas", "Serbet", "Kasir",
        "Dapur", "Koki", "Makanan", "Minuman", "Nampan", "Struk", "Botol Saus", "Lada", "Garam", "Tusuk Gigi",
        "Buku Menu", "Ruang Makan", "Antrean", "Pesanan", "Cangkir", "Peralatan Makan", "Meja Kasir", "Lampu", "Dekorasi", "Musik",
        "Manajer", "Reservasi", "Tagihan", "Uang Tip", "Bungkus", "Makanan Pembuka", "Makanan Utama", "Makanan Penutup", "Pisau", "Sumpit",
        "Bartender", "Bar", "Kursi Tinggi", "Kursi Bayi", "Taplak Meja", "Tatakan Gelas", "Tempat Garam", "Tempat Lada", "Gula", "Saus Tomat",
        "Mustard", "Saus Sambal", "Kecap", "Minyak Zaitun", "Cuka", "Keranjang Roti", "Mentega", "Teko Air", "Gelas Anggur", "Mug",
        "Sedotan", "Daftar Minuman", "Uang Tunai", "Kartu Kredit", "Permen Mint", "Tisu Basah", "Kotak Makan", "Kantong Kertas", "Lilin", "Vas Bunga",
        "Toilet", "Wastafel", "Cermin", "Mesin Kasir", "Pulpen", "Celemek", "Seragam", "Lampu Gantung", "Papan Nama", "AC"
    },
    ["Hari Raya dan Perayaan"] = {
        "Idulfitri", "Iduladha", "Natal", "Tahun Baru", "Imlek", "Waisak", "Nyepi", "Ramadan", "Paskah", "Halloween",
        "Hari Valentine", "Ulang Tahun", "Pernikahan", "Wisuda", "Hari Ibu", "Hari Ayah", "Hari Guru", "Hari Anak", "Hari Kemerdekaan", "Tahun Baru Islam",
        "Cap Go Meh", "Festival Lentera", "Diwali", "Hanukkah", "Thanksgiving", "Hari Kartini", "Hari Sumpah Pemuda", "Hari Pahlawan", "Hari Pendidikan", "Hari Buruh",
        "Hari Bumi", "Syukuran", "Akikah", "Khitanan", "Maulid Nabi", "Isra Miraj", "Nuzulul Quran", "Lailatul Qadr", "Hari Arafah", "Muharram",
        "Asyura", "Lebaran", "Lebaran Ketupat", "Malam Takbiran", "Pawai Obor", "Karnaval", "Festival Kuliner", "Festival Musik", "Festival Film", "Pasar Malam",
        "Olimpiade", "Asian Games", "SEA Games", "Piala Dunia", "Jumat Agung", "Minggu Palma", "Hari Raya Galungan", "Hari Raya Kuningan", "Pesta", "Anniversary",
        "Pesta Pertunangan", "Pesta Kelulusan", "Reuni", "Perayaan Panen", "Pesta Rakyat", "Hari Olahraga Nasional", "Hari Batik Nasional", "Hari Kesaktian Pancasila", "Hari Santri", "Hari Pramuka"
    },
    ["Hewan"] = {
        "Kucing", "Anjing", "Sapi", "Kerbau", "Kambing", "Domba", "Kuda", "Gajah", "Singa", "Harimau",
        "Macan", "Beruang", "Panda", "Serigala", "Rubah", "Zebra", "Jerapah", "Badak", "Rusa", "Kanguru",
        "Koala", "Monyet", "Gorila", "Orangutan", "Kelinci", "Buaya", "Katak", "Ular", "Unta", "Cendrawasih",
        "Kasuari", "Landak", "Tupai", "Komodo", "Cheetah", "Kuda Nil", "Babi", "Ayam", "Bebek", "Angsa",
        "Kura-Kura", "Penyu", "Lumba-Lumba", "Paus", "Hiu", "Pari", "Gurita", "Ubur-Ubur", "Kelelawar", "Musang",
        "Binturong", "Trenggiling", "Tapir", "Luwak", "Macan Tutul", "Jaguar", "Macan Dahan", "Beruang Madu", "Beruang Kutub", "Panda Merah",
        "Hyena", "Serigala", "Bison", "Banteng", "Kijang", "Antelop", "Llama", "Alpaka", "Keledai", "Bagal",
        "Babi Hutan", "Berang-Berang", "Rakun", "Armadillo", "Kukang", "Trenggiling", "Platipus", "Simpanse", "Babun", "Lemur",
        "Meerkat", "Anjing Laut", "Singa Laut", "Walrus", "Tikus", "Hamster", "Marmut", "Kapibara", "Bunglon", "Iguana",
        "Tokek", "Cicak", "Elang", "Merpati", "Burung Hantu", "Penguin", "Flamingo", "Merak", "Lebah", "Kupu-Kupu"
    },
    ["Ibu Kota Negara"] = {
        "Jakarta", "Tokyo", "Seoul", "Beijing", "Bangkok", "Singapura", "Kuala Lumpur", "Manila", "Hanoi", "Phnom Penh",
        "Vientiane", "Naypyidaw", "Dhaka", "New Delhi", "Islamabad", "Kabul", "Kathmandu", "Colombo", "Thimphu", "Male",
        "London", "Paris", "Berlin", "Roma", "Madrid", "Lisbon", "Amsterdam", "Brussels", "Wina", "Bern",
        "Stockholm", "Oslo", "Kopenhagen", "Helsinki", "Athena", "Ankara", "Moskow", "Kyiv", "Warsawa", "Praha",
        "Budapest", "Bukares", "Washington DC", "Ottawa", "Mexico City", "Brasilia", "Buenos Aires", "Lima", "Bogota", "Santiago",
        "Canberra", "Wellington", "Kairo", "Pretoria", "Nairobi", "Abuja", "Addis Ababa", "Riyadh", "Doha", "Abu Dhabi",
        "Teheran", "Baghdad", "Amman", "Kigali", "Kampala", "Dodoma", "Maputo", "Lusaka", "Harare", "Luanda",
        "Kinshasa", "Accra", "Dakar", "Khartoum", "Aljir", "Rabat", "Tunis", "Tripoli", "Dublin", "Sofia",
        "Beograd", "Zagreb", "Minsk", "Reykjavik", "Muscat", "Manama", "Beirut", "Damaskus", "Yerusalem", "Bandar Seri Begawan",
        "Dili", "Port Moresby", "Taipei", "Pyongyang", "Ulaanbaatar", "Tashkent", "Astana", "Baku", "Tbilisi", "Yerevan"
    },
    ["Isi Tas Ransel"] = {
        "Buku Tulis", "Pensil", "Pulpen", "Penghapus", "Penggaris", "Laptop", "Charger", "Botol Minum", "Dompet", "Kunci",
        "Earphone", "Powerbank", "Spidol", "Tisu", "Kacamata", "Kalkulator", "Rautan", "Headset", "Binder", "Buku Catatan",
        "Correction Tape", "Hand Sanitizer", "Buku Pelajaran", "Payung Lipat", "Kotak Makan", "Jaket", "Baju Ganti", "Map Dokumen", "Isi Stapler", "Buku Gambar",
        "Gunting", "Stabilo", "Flashdisk", "Mouse", "Obat", "Plester", "Pembalut", "Permen", "Camilan", "Dompet Koin",
        "Kartu Pelajar", "KTP", "SIM", "Kartu ATM", "Buku Agenda", "Sticky Notes", "Pembatas Buku", "Pensil Mekanik", "Jangka", "Busur Derajat",
        "Kamus", "Novel", "Komik", "Tablet", "Stylus", "Lip Balm", "Sunscreen", "Deodoran", "Parfum", "Tisu Basah",
        "Masker", "Bantal Leher", "Kabel Data", "Termos", "Apel", "Pisang", "Roti", "Tempat Kacamata", "Topi", "Sarung Tangan",
        "Sisir", "Cermin Kecil", "Ikat Rambut", "Uang Tunai", "Koin", "Tiket", "Kertas", "Pensil Warna", "Krayon", "Lem Kertas",
        "Selotip", "Stapler", "Klip Kertas", "Senter Kecil", "Jam Tangan", "HP", "Permen Karet", "Kantong Plastik", "Tas Belanja Lipat", "Kaus Kaki"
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
        "Milk Bucket", "Flint and Steel", "Shears", "Fishing Rod", "Brush", "Book and Quill", "Map", "Apple", "Bread", "Cooked Beef"
    },
    ["Jenis Ikan"] = {
        "Lele", "Nila", "Mas", "Gurame", "Tuna", "Salmon", "Hiu", "Pari", "Cupang", "Koi",
        "Sarden", "Kakap", "Bawal", "Patin", "Tongkol", "Guppy", "Belut", "Oscar", "Cakalang", "Baronang",
        "Tenggiri", "Arwana", "Bandeng", "Kembung", "Mujair", "Louhan", "Kerapu", "Ikan Badut", "Ikan Mas Koki", "Discus",
        "Piranha", "Arapaima", "Ikan Pedang", "Ikan Layaran", "Ikan Terbang", "Ikan Buntal", "Ikan Sidat", "Ikan Gabus", "Ikan Sepat", "Ikan Trout",
        "Ikan Cod", "Ikan Makarel", "Ikan Belida", "Ikan Tapah", "Ikan Betok", "Ikan Toman", "Ikan Baung", "Ikan Sembilang", "Hiu Martil", "Hiu Putih",
        "Hiu Paus", "Pari Manta", "Belut Listrik", "Belut Moray", "Ikan Molly", "Ikan Platy", "Ikan Tetra", "Ikan Neon Tetra", "Ikan Zebra", "Ikan Teri",
        "Ikan Hering", "Kakap Merah", "Ikan Marlin", "Ikan Barakuda", "Ikan Lentera", "Ikan Sapu-Sapu", "Ikan Kakatua", "Ikan Dori", "Kuda Laut", "Ikan Bilis"
    },
    ["Jenis Pakaian"] = {
        "Kaos", "Kemeja", "Rok", "Jaket", "Hoodie", "Sweater", "Gaun", "Jas", "Rompi", "Blus",
        "Dasi", "Sabuk", "Seragam", "Gamis", "Celana Jeans", "Sarung", "Blazer", "Mantel", "Celana Panjang", "Celana Pendek",
        "Celana Training", "Baju Tidur", "Kaos Polo", "Kaus Kaki", "Cardigan", "Baju Koko", "Tank Top", "Kaos Dalam", "Rok Mini", "Rok Panjang",
        "Dress", "Jumpsuit", "Overall", "Tunik", "Kaftan", "Abaya", "Kimono", "Hanbok", "Cheongsam", "Sari",
        "Toga", "Jas Hujan", "Baju Renang", "Baju Olahraga", "Seragam Sekolah", "Seragam Kerja", "Pakaian Adat", "Kebaya", "Baju Hamil", "Baju Bayi",
        "Seragam Pramuka", "Seragam Polisi", "Seragam Tentara", "Jas Dokter", "Celemek", "Jas Lab", "Jersey", "Baju Selam", "Tuxedo", "Jaket Kulit",
        "Jaket Denim", "Setelan Jas", "Legging", "Celana Kargo", "Gaun Pengantin", "Ponco", "Syal", "Jubah", "Pakaian Dalam", "Celana Boxer",
        "Piyama", "Jubah Mandi", "Bikini", "Korset", "Dasi Kupu-Kupu", "Sarung Tangan", "Topi", "Peci", "Sorban", "Hijab",
        "Kerudung", "Mukena", "Batik", "Songket", "Ulos", "Selendang", "Rompi Rajut", "Jaket Parka", "Jaket Bomber", "Kemeja Flanel"
    },
    ["Karakter Anime"] = {
        "Naruto Uzumaki", "Monkey D. Luffy", "Son Goku", "Sasuke Uchiha", "Eren Yeager", "Light Yagami", "Gojo Satoru", "Tanjiro Kamado", "Levi Ackerman", "Itadori Yuji",
        "Killua Zoldyck", "Gon Freecss", "Edward Elric", "Megumi Fushiguro", "Natsuki Subaru", "Rudeus Greyrat", "Kakashi Hatake", "Roronoa Zoro", "Vegeta", "Mikasa Ackerman",
        "Nezuko Kamado", "L Lawliet", "Rem", "Emilia", "Saitama", "Sukuna", "Guts", "Elaina", "Ichigo Kurosaki", "Rukia Kuchiki",
        "Natsu Dragneel", "Erza Scarlet", "Gray Fullbuster", "Lucy Heartfilia", "Kirito", "Asuna", "Lelouch", "Spike Spiegel", "Roy Mustang", "Izuku Midoriya",
        "Katsuki Bakugo", "Shoto Todoroki", "All Might", "Rimuru Tempest", "Ainz Ooal Gown", "Naruto", "Luffy", "Goku", "Sasuke", "Gojo",
        "Tanjiro", "Levi", "Killua", "Ichigo", "Gohan", "Piccolo", "Trunks", "Frieza", "Cell", "Majin Buu",
        "Broly", "Beerus", "Sakura Haruno", "Itachi Uchiha", "Madara Uchiha", "Obito Uchiha", "Minato Namikaze", "Jiraiya", "Tsunade", "Gaara",
        "Hinata Hyuga", "Pain", "Nami", "Usopp", "Sanji", "Chopper", "Robin", "Franky", "Brook", "Jinbe",
        "Ace", "Shanks", "Trafalgar Law", "Nobara Kugisaki", "Yuta Okkotsu", "Zenitsu Agatsuma", "Inosuke Hashibira", "Rengoku", "Giyu Tomioka", "Shinobu Kocho",
        "Muzan", "Kurapika", "Hisoka", "Armin Arlert", "Ryuk", "Alphonse Elric", "Shinji Ikari", "Asta", "Sung Jin-Woo", "Ken Kaneki"
    },
    ["Karakter Kartun"] = {
        "SpongeBob SquarePants", "Patrick Star", "Squidward Tentacles", "Sandy Cheeks", "Mr. Krabs", "Plankton", "Doraemon", "Nobita", "Shizuka", "Giant",
        "Suneo", "Tom", "Jerry", "Upin", "Ipin", "BoBoiBoy", "Mickey Mouse", "Minnie Mouse", "Donald Duck", "Daisy Duck",
        "Goofy", "Pluto", "Bugs Bunny", "Daffy Duck", "Tweety", "Sylvester", "Scooby-Doo", "Shaggy", "Shin-chan", "Popeye",
        "Garfield", "Dexter", "Gopal", "Yaya", "Ying", "Fang", "Adu Du", "Probe", "Phineas", "Ferb",
        "Perry", "Finn", "Jake", "Ice King", "Mordecai", "Rigby", "Benson", "Pops", "Ash Ketchum", "Misty",
        "Brock", "Pikachu", "Meowth", "SpongeBob", "Patrick", "Squidward", "Scooby", "Mickey", "Homer Simpson", "Bart Simpson",
        "Lisa Simpson", "Peter Griffin", "Stewie Griffin", "Gumball", "Darwin", "Ben 10", "Gwen", "Kevin", "Velma", "Daphne",
        "Fred", "Porky Pig", "Road Runner", "Wile E. Coyote", "Timmy Turner", "Cosmo", "Wanda", "Jimmy Neutron", "Danny Phantom", "Kim Possible",
        "Doofenshmirtz", "Dipper", "Mabel", "Aang", "Katara", "Sokka", "Toph", "Zuko", "Appa", "Korra",
        "Rick Sanchez", "Morty", "Charlie Brown", "Snoopy", "Pink Panther", "Fred Flintstone", "Barney Rubble", "Ejen Ali", "Adit", "Sopo"
    },
    ["Karakter Permainan Video"] = {
        "Mario", "Luigi", "Princess Peach", "Bowser", "Link", "Zelda", "Ganondorf", "Sonic", "Tails", "Knuckles",
        "Pikachu", "Kratos", "Master Chief", "CJ", "Trevor Philips", "Michael De Santa", "Franklin Clinton", "Arthur Morgan", "John Marston", "Cloud Strife",
        "Sephiroth", "Tifa Lockhart", "Aerith", "Solid Snake", "Lara Croft", "Jill Valentine", "Leon Kennedy", "Chris Redfield", "Sub-Zero", "Scorpion",
        "Ryu", "Ken", "Chun-Li", "Mega Man", "Pac-Man", "Kirby", "Yoshi", "Samus", "Steve", "Creeper",
        "Herobrine", "Geralt", "Ezio", "Altair", "Nathan Drake", "Joel", "Ellie", "Aloy", "Jin Sakai", "Niko Bellic",
        "Tommy Vercetti", "Carl Johnson", "Big Smoke", "Ryder", "Toad", "Wario", "Waluigi", "Donkey Kong", "Diddy Kong", "Fox McCloud",
        "Captain Falcon", "Ness", "Marth", "Sora", "Riku", "Dante", "Vergil", "Albert Wesker", "Nemesis", "Ciri",
        "Yennefer", "Crash Bandicoot", "Spyro", "Rayman", "Guile", "Akuma", "Liu Kang", "Raiden", "Johnny Cage", "Doom Slayer",
        "Gordon Freeman", "Chell", "GLaDOS", "Tracer", "Mercy", "Genji", "Reaper", "Sans", "Papyrus", "Cuphead"
    },
    ["Kartun dan Acara TV"] = {
        "SpongeBob SquarePants", "Doraemon", "Tom and Jerry", "Upin dan Ipin", "BoBoiBoy", "Naruto", "Dragon Ball Z", "One Piece", "Avatar The Last Airbender", "Adventure Time",
        "Regular Show", "Gravity Falls", "Steven Universe", "The Amazing World of Gumball", "Teen Titans", "Ben 10", "Powerpuff Girls", "Dexter's Laboratory", "Phineas and Ferb", "Kim Possible",
        "We Bare Bears", "Clarence", "Uncle Grandpa", "Rick and Morty", "Shaun the Sheep", "Peppa Pig", "Dora the Explorer", "Bluey", "Paw Patrol", "Larva",
        "Pororo", "Pingu", "Kiko", "Oggy and the Cockroaches", "Scooby-Doo", "Crayon Shin-chan", "Ninja Hattori", "Masha and the Bear", "Cocomelon", "Thomas and Friends",
        "Bob the Builder", "Fireman Sam", "Fairly OddParents", "Danny Phantom", "Invader Zim", "Hey Arnold", "Rugrats", "CatDog", "iCarly", "Stranger Things",
        "The Simpsons", "Sherlock", "Breaking Bad", "Looney Tunes", "The Flintstones", "The Jetsons", "Jimmy Neutron", "Young Justice", "Justice League", "Batman",
        "Pokemon", "Attack on Titan", "Death Note", "Demon Slayer", "Jujutsu Kaisen", "My Hero Academia", "Friends", "The Office", "Brooklyn Nine-Nine", "How I Met Your Mother",
        "The Big Bang Theory", "Modern Family", "Game of Thrones", "The Walking Dead", "Lost", "Black Mirror", "The Mandalorian", "The Boys", "Invincible", "Arcane",
        "South Park", "Family Guy", "Futurama", "Peaky Blinders", "Better Call Saul", "Doctor Who", "Top Gear", "Mr. Bean", "Ejen Ali", "Adit Sopo Jarwo"
    },
    ["Kegiatan di Dalam Ruangan"] = {
        "Membaca Buku", "Menonton Film", "Bermain Game", "Memasak", "Belajar", "Menulis", "Melukis", "Tidur", "Menonton TV", "Menggambar",
        "Menjahit", "Menyanyi", "Meditasi", "Menata Buku", "Beres-Beres Kamar", "Mendengarkan Musik", "Mengerjakan PR", "Merapikan Meja", "Menyapu Lantai", "Mengepel Lantai",
        "Mencuci Piring", "Bermain Catur", "Bermain Piano", "Bermain Gitar", "Menonton Anime", "Berbincang", "Olahraga", "Yoga", "Push Up", "Sit Up",
        "Main Kartu", "Main Monopoli", "Bermain Puzzle", "Origami", "Merajut", "Menyulam", "Makeup", "Skincare", "Mandi", "Membuat Kue",
        "Dekorasi Rumah", "Merakit Lego", "Membuat Kerajinan", "Kaligrafi", "Membuat Tembikar", "Memahat", "Main Poker", "Main Uno", "Main Scrabble", "Main Karambol",
        "Main Domino", "Main Mahjong", "Teka-Teki Silang", "Sudoku", "Karaoke", "Menari", "Mendengarkan Podcast", "Peregangan", "Pilates", "Angkat Beban",
        "Treadmill", "Lompat Tali", "Boling", "Biliar", "Tenis Meja", "Pingpong", "Main Dart", "Coding", "Menulis Blog", "Menulis Jurnal",
        "Mengedit Foto", "Mengedit Video", "Belajar Bahasa", "Membersihkan Rumah", "Merawat Tanaman", "Menyeduh Kopi", "Mencuci Baju", "Menyetrika", "Istirahat", "Makan"
    },
    ["Kegiatan di Luar Ruangan"] = {
        "Bersepeda", "Berlari", "Piknik", "Berkemah", "Memancing", "Bermain Bola", "Berenang", "Berkebun", "Jalan Santai", "Jogging",
        "Bermain Basket", "Bermain Voli", "Berfoto", "Bermain Sepak Bola", "Berjemur", "Lari Pagi", "Bermain Layang-Layang", "Bermain Bulu Tangkis", "Menjelajah Alam", "Berenang di Pantai",
        "Bermain Skateboard", "Berkeliling Kota", "Mendaki Gunung", "Mendaki Bukit", "Menyiram Tanaman", "Barbeku", "Arung Jeram", "Panjat Tebing", "Paralayang", "Bungee Jumping",
        "Ski", "Snowboard", "Selancar", "Menyelam", "Snorkeling", "Berkayak", "Hiking", "Trekking", "Berkuda", "Memanah",
        "Parkour", "Sepatu Roda", "Bersepeda Gunung", "BMX", "Maraton", "Lari Lintas Alam", "Mendayung", "Berlayar", "Voli Pantai", "Bermain Frisbee",
        "Bermain Golf", "Bermain Tenis", "Bermain Bisbol", "Bermain Kriket", "Bermain Rugbi", "Mengamati Burung", "Melihat Bintang", "Fotografi Alam", "Memetik Buah", "Berburu",
        "Paintball", "Airsoft", "Seluncur Es", "Main Kereta Luncur", "Mancing Es", "Jet Ski", "Parasailing", "Gantole", "Terjun Payung", "Zip Line",
        "Api Unggun", "Memanggang", "Jalan-Jalan", "Bermain di Taman", "Memanjat Pohon", "Membuat Istana Pasir", "Senam Pagi", "Lari Estafet", "Balap Sepeda", "Menonton Konser"
    },
    ["Kendaraan"] = {
        "Mobil", "Motor", "Sepeda", "Bus", "Truk", "Kereta Api", "Pesawat", "Helikopter", "Kapal Laut", "Perahu",
        "Taksi", "MRT", "LRT", "Kapal Feri", "Skuter", "Becak", "Ambulans", "Traktor", "Sampan", "Kapal Selam",
        "Kereta Cepat", "Truk Gandeng", "Mobil Pick-Up", "Mobil Pemadam", "Mobil Sedan", "Mobil SUV", "Sepeda Motor", "Pesawat Jet", "Monorel", "Trem",
        "Kereta Gantung", "Gondola", "Hovercraft", "Jet Ski", "Speedboat", "Kapal Tanker", "Kapal Kargo", "Kapal Perang", "Kapal Induk", "Roket",
        "Pesawat Ulang-Alik", "Drone", "ATV", "Forklift", "Crane", "Ekskavator", "Buldoser", "Bajaj", "Angkot", "Ojek",
        "Truk Tangki", "Truk Derek", "Truk Box", "Truk Molen", "Truk Sampah", "Mobil Listrik", "Bus Tingkat", "Bus Pariwisata", "Minibus", "Delman",
        "Andong", "Dokar", "Gerobak", "Sepeda Roda Tiga", "Sepeda Lipat", "Sepeda Gunung", "Sepeda Balap", "Sepeda Listrik", "Skuter Listrik", "Hoverboard",
        "Skateboard", "Van", "Limusin", "Mobil Balap", "Mobil Polisi", "Mobil Box", "Karavan", "Vespa", "Segway", "Sepatu Roda",
        "Go-Kart", "Mobil Formula 1", "Truk Monster", "Kereta Luncur", "Kapal Pesiar", "Kano", "Kayak", "Rakit", "Perahu Layar", "Balon Udara"
    },
    ["Makanan Penutup"] = {
        "Es Krim", "Puding", "Kue Cokelat", "Donat", "Wafel", "Pancake", "Kue Bolu", "Es Serut", "Kue Sus", "Kue Tart",
        "Mochi", "Kue Cubit", "Kue Putu", "Puding Cokelat", "Puding Mangga", "Es Krim Vanila", "Es Krim Stroberi", "Dadar Gulung", "Tiramisu", "Brownies",
        "Macaron", "Kue Keju", "Es Campur", "Klepon", "Pai Apel", "Crepe", "Churros", "Profiterole", "Creme Brulee", "Panna Cotta",
        "Cheesecake", "Red Velvet", "Lava Cake", "Souffle", "Mousse Cokelat", "Gelato", "Sorbet", "Frozen Yogurt", "Bubble Tea", "Boba",
        "Kue Lapis", "Bika Ambon", "Serabi", "Onde-Onde", "Lupis", "Cenil", "Getuk", "Eclair", "Kue", "Kue Kering",
        "Cupcake", "Tart", "Kue Wortel", "Kue Spons", "Meringue", "Pavlova", "Custard", "Flan", "Sundae", "Banana Split",
        "Milkshake", "Es Loli", "Pai Labu", "Pai Ceri", "Strudel", "Baklava", "Cannoli", "Roti Bakar Prancis", "Gulungan Kayu Manis", "Croissant",
        "Muffin", "Scone", "Kue Jahe", "Fudge", "Truffle", "Karamel", "Nougat", "Marshmallow", "Arum Manis", "Agar-Agar",
        "Jelly", "Bubur Sumsum", "Kolak", "Es Cendol", "Es Doger", "Es Teler", "Dorayaki", "Taiyaki", "Kue Bulan", "Bingsu"
    },
    ["Makhluk Laut"] = {
        "Ikan Paus", "Lumba-Lumba", "Hiu", "Pari", "Gurita", "Ubur-Ubur", "Kepiting", "Lobster", "Udang", "Penyu",
        "Cumi-Cumi", "Kerang", "Sotong", "Bintang Laut", "Kuda Laut", "Anemon Laut", "Ikan Badut", "Ikan Kerapu", "Ikan Tuna", "Ikan Salmon",
        "Belut Laut", "Siput Laut", "Teripang", "Landak Laut", "Dugong", "Singa Laut", "Anjing Laut", "Orca", "Paus Biru", "Hiu Putih",
        "Hiu Paus", "Pari Manta", "Ikan Buntal", "Lionfish", "Barakuda", "Ikan Pedang", "Ikan Marlin", "Tiram", "Remis", "Keong",
        "Plankton", "Krill", "Paus Bungkuk", "Paus Sperma", "Paus Beluga", "Narwhal", "Cumi Raksasa", "Gurita Cincin Biru", "Coelacanth", "Walrus",
        "Manatee", "Berang-Berang Laut", "Penyu Belimbing", "Penyu Hijau", "Penyu Sisik", "Bulu Babi", "Bintang Mengular", "Koral", "Spons Laut", "Kepiting Raja",
        "Kelomang", "Kepiting Tapal Kuda", "Teritip", "Abalon", "Nautilus", "Ikan Makarel", "Ikan Hering", "Ikan Sarden", "Ikan Teri", "Ikan Kod",
        "Ikan Sebelah", "Belut Moray", "Ular Laut", "Ikan Todak", "Ikan Tongkol", "Ikan Cakalang", "Ikan Kakap", "Ikan Bandeng", "Ikan Kembung", "Hiu Martil"
    },
    ["Mamalia"] = {
        "Kucing", "Anjing", "Sapi", "Kuda", "Gajah", "Singa", "Harimau", "Paus", "Monyet", "Beruang",
        "Rusa", "Badak", "Gorila", "Kelinci", "Unta", "Kambing", "Domba", "Kerbau", "Serigala", "Rubah",
        "Orangutan", "Kuda Nil", "Kanguru", "Alpaka", "Landak", "Tupai", "Kelelawar", "Lumba-Lumba", "Jerapah", "Zebra",
        "Panda", "Cheetah", "Macan Tutul", "Jaguar", "Beruang Kutub", "Beruang Grizzly", "Coyote", "Rakun", "Musang", "Berang-Berang",
        "Walrus", "Anjing Laut", "Singa Laut", "Narwhal", "Beluga", "Tikus Tanah", "Tikus", "Lemming", "Hamster", "Chinchilla",
        "Kapibara", "Marmut", "Armadillo", "Trenggiling", "Opossum", "Wombat", "Quokka", "Wallaby", "Manusia", "Puma",
        "Lynx", "Hyena", "Serigala", "Beruang Hitam", "Beruang Madu", "Panda Merah", "Koala", "Platipus", "Keledai", "Tapir",
        "Okapi", "Babi", "Babi Hutan", "Rusa Kutub", "Antelop", "Gazelle", "Bison", "Banteng", "Simpanse", "Babun",
        "Gibbon", "Lemur", "Kukang", "Trenggiling", "Terwelu", "Bajing", "Berang-Berang", "Landak", "Dugong", "Manatee",
        "Orca", "Paus Biru", "Paus Bungkuk", "Pesut", "Musang", "Luwak", "Binturong", "Kijang", "Kancil", "Anoa"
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
        "Acer", "Intel", "AMD", "Nvidia", "GoPro", "Indomie", "Eiger", "Poligon", "Wardah", "Erigo"
    },
    ["Merek Mobil"] = {
        "Toyota", "Honda", "BMW", "Mercedes-Benz", "Audi", "Ford", "Hyundai", "Kia", "Nissan", "Porsche",
        "Ferrari", "Tesla", "Mazda", "Suzuki", "Lexus", "Subaru", "Jeep", "Jaguar", "Lamborghini", "Rolls-Royce",
        "Aston Martin", "Bugatti", "Bentley", "Maserati", "Alfa Romeo", "Volvo", "Land Rover", "Mitsubishi", "Daihatsu", "Chevrolet",
        "Dodge", "Chrysler", "Cadillac", "Lincoln", "Infiniti", "Acura", "Genesis", "Peugeot", "Renault", "Citroen",
        "Fiat", "Seat", "Skoda", "Wuling", "Chery", "Geely", "BYD", "NIO", "Great Wall", "MG",
        "Rimac", "Koenigsegg", "Pagani", "McLaren", "Mini", "Lotus", "Opel", "Dacia", "Lada", "Tata",
        "Mahindra", "Isuzu", "Hino", "SsangYong", "XPeng", "Haval", "Changan", "Proton", "Perodua", "Holden",
        "DeLorean", "Pontiac", "Hummer", "Volkswagen", "Buick", "GMC", "Ram", "Rivian", "Lucid", "Polestar"
    },
    ["Minuman"] = {
        "Air Putih", "Teh", "Kopi", "Susu", "Jus Jeruk", "Jus Mangga", "Soda", "Es Teh Manis", "Kopi Susu", "Teh Hijau",
        "Cappuccino", "Latte", "Americano", "Espresso", "Matcha Latte", "Lemon Tea", "Teh Tarik", "Air Kelapa", "Smoothie", "Jus Apel",
        "Jus Alpukat", "Susu Cokelat", "Susu Stroberi", "Es Jeruk", "Air Mineral", "Milkshake", "Kopi Hitam", "Jus Semangka", "Es Kopi", "Cokelat Hangat",
        "Milo", "Ovaltine", "Yakult", "Pocari Sweat", "Mizone", "Sprite", "Fanta", "Coca-Cola", "Root Beer", "Ginger Ale",
        "Teh Botol", "Kopi Instan", "Boba", "Bubble Tea", "Teh Susu", "Es Campur", "Es Buah", "Jus Jambu", "Jus Tomat", "Jus Wortel",
        "Es Dawet", "Wedang Jahe", "Bandrek", "Bajigur", "Sekoteng", "Ronde", "Es Pisang Ijo", "Es Doger", "Jus Sirsak", "Jus Nanas",
        "Jamu", "Beras Kencur", "Kunyit Asam", "Susu Kedelai", "Susu Almond", "Susu Oat", "Susu Kambing", "Kefir", "Kombucha", "Lassi",
        "Air Lemon", "Teh Hitam", "Teh Melati", "Teh Chamomile", "Teh Tarik", "Jus Anggur", "Jus Melon", "Jus Delima", "Air Soda", "Sirup",
        "Es Cendol", "Es Kopyor", "Es Kelapa Muda", "Thai Tea", "Teh Oolong", "Moka", "Macchiato", "Air Kelapa Hijau", "Es Teh Tawar", "Kopi Tubruk"
    },
    ["Nama Anak Laki-laki"] = {
        "Muhammad", "Ahmad", "Rizky", "Farhan", "Daffa", "Rafi", "Bagas", "Ilham", "Hafiz", "Naufal",
        "Satria", "Taufik", "Ardian", "Gilang", "Hakim", "Iqbal", "Arief", "Dimas", "Fajar", "Danu",
        "Bima", "Reza", "Kevin", "Adrian", "Zaki", "Aldi", "Raka", "Bayu", "Yoga", "Fikri",
        "Hendra", "Rian", "Dani", "Eko", "Fauzi", "Hadi", "Ivan", "Joko", "Lukman", "Nanda",
        "Omar", "Putra", "Qodir", "Raihan", "Sandi", "Teguh", "Umar", "Vino", "Wahyu", "Yusuf",
        "Zainal", "Alif", "Bilal", "Khalid", "Zayyan", "Rayyan", "Rizal", "Rasyid", "Raden", "Damar",
        "Galih", "Panji", "Arya", "Agung", "Agus", "Andre", "Andreas", "Andrew", "Angelo", "Angga",
        "Doni", "Faris", "Faruq", "Fathur", "Fauzan", "Febrian", "Fernando", "Ferdi", "Ghifari", "Gibran",
        "Liam", "Noah", "Oliver", "Ethan", "Lucas", "Leo", "Mason", "Daniel", "James", "William",
        "Benjamin", "Henry", "Alexander", "Michael", "Sebastian", "Jack", "Owen", "Samuel", "Matthew", "Joseph",
        "David", "John", "Julian", "Luke", "Isaac", "Gabriel", "Anthony", "Dylan", "Joshua", "Christopher",
        "Caleb", "Ryan", "Nathan", "Thomas", "Charles", "Christian", "Hunter", "Connor", "Aaron", "Jonathan",
        "Adam", "Ian", "Austin", "Jordan", "Xavier", "Leonardo", "Axel", "Evan", "Jason", "Budi"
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
        "Elena", "Naomi", "Ruby", "Alice", "Eva", "Claire", "Audrey", "Samantha", "Maria", "Serena"
    },
    ["Negara"] = {
        "Indonesia", "Malaysia", "Jepang", "Korea Selatan", "China", "India", "Thailand", "Singapura", "Filipina", "Vietnam",
        "Amerika Serikat", "Inggris", "Prancis", "Jerman", "Italia", "Spanyol", "Brasil", "Australia", "Kanada", "Rusia",
        "Turki", "Mesir", "Arab Saudi", "Uni Emirat Arab", "Pakistan", "Bangladesh", "Myanmar", "Kamboja", "Laos", "Brunei",
        "Timor Leste", "Papua Nugini", "Selandia Baru", "Meksiko", "Argentina", "Kolombia", "Peru", "Chile", "Swiss", "Swedia",
        "Norwegia", "Denmark", "Finlandia", "Belanda", "Belgia", "Austria", "Polandia", "Yunani", "Portugal", "Ukraina",
        "Iran", "Irak", "Afghanistan", "Israel", "Yordania", "Lebanon", "Suriah", "Kenya", "Nigeria", "Afrika Selatan",
        "Ethiopia", "Ghana", "Zimbabwe", "Zambia", "Uganda", "Tanzania", "Sudan", "Somalia", "Rwanda", "Niger",
        "Mozambik", "Mali", "Madagaskar", "Liberia", "Pantai Gading", "Kongo", "Kamerun", "Botswana", "Angola", "Aljazair",
        "Islandia", "Luksemburg", "Monako", "Vatikan", "Montenegro", "Serbia", "Moldova", "Belarus", "Kirgizstan", "Tajikistan",
        "Turkmenistan", "Azerbaijan", "Georgia", "Armenia", "Kazakhstan", "Mongolia", "Korea Utara", "Taiwan", "Maladewa", "Bhutan",
        "Sri Lanka", "Nepal", "Venezuela", "Ekuador", "Bolivia", "Paraguay", "Uruguay", "Kuba", "Jamaika", "Panama",
        "Kosta Rika", "Guatemala", "Maroko", "Tunisia", "Libya", "Namibia", "Senegal", "Irlandia", "Qatar", "Kuwait",
        "Oman", "Yaman", "Kroasia", "Hungaria", "Rumania", "Ceko", "Slovakia", "Bulgaria", "Slovenia", "Estonia"
    },
    ["Olahraga"] = {
        "Sepak Bola", "Basket", "Voli", "Bulu Tangkis", "Tenis", "Renang", "Lari", "Tinju", "Catur", "Golf",
        "Panahan", "Senam", "Bersepeda", "Ski", "Hoki", "Rugbi", "Karate", "Taekwondo", "Judo", "Futsal",
        "Dayung", "Tenis Meja", "Lompat Jauh", "Lari Estafet", "Angkat Besi", "Polo Air", "Biliar", "Selancar", "Kano", "Bola Tangan",
        "Triathlon", "Maraton", "Sprint", "Lompat Tinggi", "Lempar Lembing", "Lempar Cakram", "Tolak Peluru", "Panjat Tebing", "BMX", "Skateboard",
        "Surfing", "Menyelam", "Berkuda", "Anggar", "Gulat", "Pencak Silat", "Kickboxing", "MMA", "Squash", "Sepak Takraw",
        "Polo", "Ski Es", "Seluncur Es", "Hoki Es", "Selancar Angin", "Balap Mobil", "Formula 1", "MotoGP", "Reli", "Motocross",
        "Kriket", "Bisbol", "Sofbol", "Pingpong", "Atletik", "Lari Gawang", "Lompat Galah", "Lontar Martil", "Kung Fu", "Menembak",
        "Bersepeda Gunung", "Berlayar", "Snowboard", "Dekatlon", "Angkat Berat", "Binaraga", "CrossFit", "Pacuan Kuda", "Boling", "Snooker",
        "Panahan", "Esports", "Sumo", "Parkour", "Senam Lantai", "Senam Irama", "Aerobik", "Yoga", "Pilates", "Badminton"
    },
    ["Pahlawan Super dan Penjahat"] = {
        "Spider-Man", "Batman", "Superman", "Iron Man", "Thor", "Captain America", "Wonder Woman", "Hulk", "Black Widow", "Doctor Strange",
        "Joker", "Thanos", "Loki", "Magneto", "Venom", "Green Goblin", "Scarlet Witch", "Harley Quinn", "Lex Luthor", "Darkseid",
        "Ultron", "Wolverine", "Ant-Man", "Hawkeye", "Vision", "Penguin", "Riddler", "Flash", "Aquaman", "Catwoman",
        "Black Panther", "Captain Marvel", "Shazam", "Green Lantern", "Green Arrow", "Nightwing", "Robin", "Deadpool", "Daredevil", "Punisher",
        "Ghost Rider", "Silver Surfer", "Galactus", "Doctor Doom", "Carnage", "Electro", "Vulture", "Mysterio", "Sandman", "Doctor Octopus",
        "Professor X", "Storm", "Cyclops", "Jean Grey", "Beast", "Iceman", "Colossus", "Gambit", "Rogue", "Mystique",
        "Sabretooth", "Juggernaut", "Apocalypse", "Cable", "Psylocke", "Wasp", "Star-Lord", "Gamora", "Drax", "Rocket Raccoon",
        "Groot", "Nightcrawler", "Cyborg", "Supergirl", "Batgirl", "Red Hood", "Two-Face", "Scarecrow", "Bane", "Poison Ivy",
        "Mr. Freeze", "Deathstroke", "Brainiac", "General Zod", "Doomsday", "Reverse-Flash", "Sinestro", "Black Adam", "Lizard", "Kingpin",
        "Bullseye", "Red Skull", "Hela", "Gorr", "Kang", "Luke Cage", "Iron Fist", "Jessica Jones", "Moon Knight", "Blade"
    },
    ["Pekerjaan"] = {
        "Dokter", "Perawat", "Guru", "Pilot", "Koki", "Polisi", "Petani", "Nelayan", "Hakim", "Desainer",
        "Pemadam Kebakaran", "Fotografer", "Apoteker", "Dokter Gigi", "Akuntan", "Pengacara", "Wartawan", "Arsitek", "Insinyur", "Programmer",
        "Masinis", "Nahkoda", "Penjahit", "Tukang Kayu", "Kasir", "Satpam", "Sopir", "Pramugari", "Tentara", "Dosen",
        "Psikolog", "Bidan", "Dokter Hewan", "Ahli Gizi", "Fisioterapis", "Ahli Bedah", "Peneliti", "Ilmuwan", "Astronot", "Atlet",
        "Pelatih", "Musisi", "Aktor", "Sutradara", "Penulis", "Jurnalis", "Barista", "Kritikus Makanan", "Pelatih Kebugaran", "Content Creator",
        "Streamer", "Youtuber", "Pemasar Digital", "Komposer", "Produser Musik", "DJ", "Aktris", "Mekanik", "Montir", "Bankir",
        "Manajer", "Direktur", "CEO", "Sekretaris", "Resepsionis", "Editor", "Penyair", "Seniman", "Pelukis", "Pemahat",
        "Desainer Grafis", "Perancang Busana", "Penyanyi", "Penari", "Kimiawan", "Fisikawan", "Biolog", "Astronom", "Geolog", "Arkeolog",
        "Sejarawan", "Ekonom", "Terapis", "Tukang Ledeng", "Tukang Listrik", "Tukang Las", "Tukang Batu", "Petugas Kebersihan", "Tukang Kebun", "Tukang Cukur",
        "Penata Rias", "Pembuat Roti", "Tukang Daging", "Pelayan", "Bartender", "Kurir", "Pelaut", "Kapten", "Penambang", "Pustakawan"
    },
    ["Peralatan Olahraga"] = {
        "Bola Sepak", "Bola Basket", "Bola Voli", "Sarung Tinju", "Raket Bulu Tangkis", "Shuttlecock", "Raket Tenis", "Bola Tenis", "Tongkat Golf", "Bola Golf",
        "Matras Yoga", "Dumbbell", "Barbel", "Treadmill", "Sepatu Lari", "Sepatu Futsal", "Sepatu Basket", "Helm Sepeda", "Sepeda", "Tali Lompat",
        "Kacamata Renang", "Topi Renang", "Baju Renang", "Pelampung", "Papan Selancar", "Skateboard", "Papan Catur", "Bola Pingpong", "Meja Pingpong", "Net Voli",
        "Gawang", "Bola Rugbi", "Sepatu Roda", "Busur Panah", "Anak Panah", "Bola Bowling", "Pelindung Lutut", "Pelindung Siku", "Sarung Tangan Golf", "Kettlebell",
        "Pemukul Bisbol", "Tongkat Hoki", "Peluit", "Sepatu Bola", "Jaring", "Bola Bisbol", "Bola Kriket", "Raket Squash", "Dayung", "Bet Pingpong",
        "Snowboard", "Papan Ski", "Tongkat Ski", "Sepatu Es", "Samsak Tinju", "Pelindung Gigi", "Pelindung Tulang Kering", "Snorkel", "Kaki Katak", "Jaket Pelampung",
        "Tali Panjat", "Matras Senam", "Cakram", "Lembing", "Peluru Tolak", "Target Panahan", "Tas Golf", "Stopwatch", "Papan Skor", "Bendera Sudut"
    },
    ["Perlengkapan Sekolah"] = {
        "Pensil", "Pulpen", "Penghapus", "Penggaris", "Rautan", "Spidol", "Buku Tulis", "Buku Catatan", "Tas Sekolah", "Kertas HVS",
        "Stapler", "Stabilo", "Papan Tulis", "Kapur Tulis", "Crayon", "Lem Kertas", "Selotip", "Jangka", "Kalkulator", "Correction Tape",
        "Tempat Pensil", "Pensil Warna", "Gunting", "Buku Gambar", "Isi Stapler", "Map", "Binder", "Amplop", "Kertas Karton", "Cat Air",
        "Kuas", "Penggaris Segitiga", "Busur Derajat", "Mistar", "Globe", "Peta", "Atlas", "Kamus", "Ensiklopedia", "Papan Jalan",
        "Penghapus Papan", "Pensil Mekanik", "Isi Pensil", "Buku Pelajaran", "Buku Paket", "Jadwal Pelajaran", "Rapor", "Seragam Sekolah", "Dasi Sekolah", "Topi Sekolah",
        "Sepatu Sekolah", "Kaus Kaki", "Kotak Bekal", "Botol Minum", "Termos", "Klip Kertas", "Karet Gelang", "Pelubang Kertas", "Pembatas Buku", "Kartu Pelajar",
        "Label Nama", "Stiker", "Stempel", "Tinta", "Kaca Pembesar", "Mikroskop", "Jas Lab", "Kacamata Pelindung", "Kertas Lipat", "Origami"
    },
    ["Permata, Batu, dan Logam"] = {
        "Berlian", "Emas", "Perak", "Tembaga", "Besi", "Platina", "Safir", "Ruby", "Zamrud", "Giok",
        "Mutiara", "Batu Akik", "Batu Opal", "Kuningan", "Perunggu", "Aluminium", "Batu Kecubung", "Batu Pirus", "Marmer", "Granit",
        "Timah", "Seng", "Nikel", "Titanium", "Baja", "Batu Kapur", "Batu Apung", "Batu Pasir", "Batu Obsidian", "Batu Basalt",
        "Batu Onyx", "Batu Jasper", "Batu Topaz", "Batu Zircon", "Batu Bulan", "Batu Malachite", "Lapis Lazuli", "Merkuri", "Litium", "Kobalt",
        "Mangan", "Kromium", "Tungsten", "Kuarsa", "Intan", "Kalimaya", "Batu Bara", "Batu Kali", "Batu Karang", "Kerikil",
        "Batu Giok", "Batu Merah Delima", "Batu Mata Kucing", "Batu Bacan", "Batu Kalimaya", "Batu Cempaka", "Batu Sulaiman", "Timbal", "Uranium", "Plutonium",
        "Natrium", "Kalium", "Kalsium", "Silikon", "Magnesium", "Baja Tahan Karat", "Besi Tuang", "Emas Putih", "Emas Murni", "Bijih Besi"
    },
    ["Restoran Cepat Saji"] = {
        "McDonald's", "KFC", "Burger King", "Pizza Hut", "Domino's Pizza", "Subway", "A&W", "Wendy's", "Popeyes", "Jollibee",
        "Taco Bell", "Wingstop", "Dairy Queen", "Texas Chicken", "HokBen", "Richeese Factory", "Marugame Udon", "Pepper Lunch", "Carl's Jr", "Shake Shack",
        "Five Guys", "Hardee's", "Panda Express", "Yoshinoya", "Solaria", "Es Teler 77", "Bakmi GM", "CFC", "D'Cost", "Mie Gacoan",
        "Geprek Bensu", "Kopi Kenangan", "Fore Coffee", "Janji Jiwa", "Starbucks", "J.Co", "Chatime", "Gong Cha", "Tiger Sugar", "Xing Fu Tang",
        "Ichiran Ramen", "Sukiya", "Matsuya", "Lotteria", "MOS Burger", "Mister Donut", "Krispy Kreme", "Baskin Robbins", "Cold Stone", "OldTown White Coffee",
        "Marrybrown", "Ayamas", "Secret Recipe", "Nando's", "Kenny Rogers", "Chipotle", "Chick-fil-A", "In-N-Out", "Sonic", "Arby's",
        "Jack in the Box", "White Castle", "Jimmy John's", "Panera Bread", "Little Caesars", "Papa John's", "Raising Cane's", "Dunkin' Donuts", "Tim Hortons", "Cinnabon",
        "Auntie Anne's", "Greggs", "Sbarro", "Sabana", "Hisana", "Rocket Chicken", "Olive Fried Chicken", "Bebek Kaleyo", "Warunk Upnormal", "Sate Khas Senayan"
    },
    ["Rutinitas Pagi"] = {
        "Bangun Tidur", "Cuci Muka", "Sikat Gigi", "Mandi", "Sarapan", "Minum Kopi", "Minum Teh", "Minum Air Putih", "Merapikan Tempat Tidur", "Berpakaian",
        "Memakai Sepatu", "Berdoa", "Pemanasan", "Olahraga Pagi", "Jogging", "Cek HP", "Baca Berita", "Cek Cuaca", "Menyiapkan Tas", "Berangkat Kerja",
        "Berangkat Sekolah", "Menyiapkan Sarapan", "Memakai Seragam", "Menyisir Rambut", "Buka Jendela", "Berpamitan", "Menyalakan Lampu", "Peregangan", "Memasak", "Mencuci Piring",
        "Menyapu", "Mengepel", "Menyiram Tanaman", "Memberi Makan Hewan", "Membaca Koran", "Memanaskan Motor", "Isi Bensin", "Naik Bus", "Naik Kereta", "Lompat Tali",
        "Push Up", "Sit Up", "Yoga", "Meditasi", "Mematikan Alarm", "Buka Tirai", "Skincare", "Pakai Deodoran", "Pakai Parfum", "Mengikat Tali Sepatu",
        "Memakai Jam Tangan", "Mengambil Kunci", "Mengambil Dompet", "Cek Pesan", "Cek Email", "Minum Vitamin", "Minum Obat", "Menyeduh Kopi", "Membuat Teh", "Makan Roti",
        "Menggoreng Telur", "Makan Buah", "Membuang Sampah", "Mengunci Pintu", "Memasang Sabuk Pengaman", "Jalan Kaki ke Sekolah", "Mengisi Botol Minum", "Memakai Jaket", "Mengambil Payung", "Tersenyum"
    },
    ["Senjata"] = {
        "Pedang", "Tombak", "Busur Panah", "Belati", "Pistol", "Senapan", "Kapak", "Panah", "Keris", "Golok",
        "Parang", "Katana", "Tameng", "Ranjau", "Granat", "Bumerang", "Nunchaku", "Kapak Perang", "Cambuk", "Pedang Kayu",
        "Anak Panah", "Senapan Mesin", "Senjata Nuklir", "Bom", "Rudal", "Torpedo", "Meriam", "Artileri", "Bazoka", "Senapan Runduk",
        "Shotgun", "Pistol Air", "Rencong", "Celurit", "Badik", "Klewang", "Mandau", "Sumpit", "Trisula", "Gada",
        "Panah Silang", "Ketapel", "Sabit", "Perisai", "Pisau", "Pisau Lipat", "Tombak Lempar", "Harpun", "Pentungan", "Tongkat",
        "Sai", "Kunai", "Shuriken", "Rantai", "Revolver", "Senapan Serbu", "Senapan Angin", "Mortir", "Peluncur Roket", "Granat Asap",
        "Ranjau Darat", "Dinamit", "C4", "Pistol Laser", "Lightsaber", "Taser", "Semprotan Merica", "Ketapel Raksasa", "Jaring", "Bola Berduri"
    },
    ["Serangga"] = {
        "Kupu-Kupu", "Lebah", "Semut", "Nyamuk", "Lalat", "Kecoa", "Belalang", "Capung", "Kumbang", "Ulat",
        "Rayap", "Tawon", "Kutu", "Ngengat", "Kepik", "Laron", "Belalang Sembah", "Capung Jarum", "Kumbang Badak", "Semut Rangrang",
        "Semut Merah", "Semut Hitam", "Lebah Madu", "Kutu Busuk", "Ulat Bulu", "Jangkrik", "Kutu Daun", "Kumbang Kotoran", "Walang Sangit", "Tonggeret",
        "Kutu Rambut", "Pinjal", "Tungau", "Wereng", "Penggerek", "Kumbang Kelapa", "Lalat Buah", "Kunang-Kunang", "Belalang Daun", "Belalang Ranting",
        "Kumbang Rusa", "Kumbang Tanduk", "Kumbang Emas", "Kumbang Air", "Laba-Laba", "Lalat Rumah", "Kalajengking", "Kelabang", "Kaki Seribu", "Belatung",
        "Kepompong", "Lebah Madu", "Semut Api", "Undur-Undur", "Gegat", "Lalat Kuda", "Tarantula", "Cacing", "Lintah", "Siput",
        "Keong", "Kutu Anjing", "Kumbang Kelapa", "Tawon Ndas", "Kupu-Kupu Raja", "Belalang Kayu", "Lalat Hijau", "Nyamuk Demam Berdarah", "Rayap Kayu", "Ulat Sutra"
    },
    ["Tempat di Alam"] = {
        "Hutan", "Gunung", "Pantai", "Sungai", "Danau", "Gurun", "Lembah", "Gua", "Pulau", "Rawa",
        "Bukit", "Laut", "Samudra", "Tebing", "Ngarai", "Muara", "Teluk", "Selat", "Padang Savana", "Padang Rumput",
        "Hutan Hujan", "Hutan Bakau", "Air Terjun", "Kawah Gunung", "Gurun Pasir", "Padang Salju", "Kutub", "Tundra", "Taiga", "Stepa",
        "Fjord", "Delta", "Laguna", "Atol", "Terumbu Karang", "Palung Laut", "Kepulauan", "Semenanjung", "Dataran Tinggi", "Dataran Rendah",
        "Perbukitan", "Pegunungan", "Oasis", "Hutan Mangrove", "Rawa Gambut", "Gua Bawah Laut", "Gletser", "Gunung Berapi", "Puncak", "Punggung Bukit",
        "Dataran", "Rimba", "Hutan Pinus", "Hutan Bambu", "Bukit Pasir", "Pesisir", "Tanjung", "Kolam", "Anak Sungai", "Jeram",
        "Jurang", "Sumber Air Panas", "Geyser", "Kawah", "Gunung Es", "Dataran Garam", "Kolam Pasang", "Alam Liar", "Cakrawala", "Sawah"
    },
    ["Benda di Alam"] = {
        "Batu", "Tanah", "Pasir", "Air", "Lumpur", "Kerikil", "Batu Karang", "Lumut", "Daun Kering", "Ranting",
        "Kayu", "Akar", "Biji", "Benih", "Bunga Liar", "Rumput", "Ilalang", "Pakis", "Jamur", "Duri",
        "Kulit Kayu", "Sarang Burung", "Sarang Semut", "Sarang Lebah", "Telur Burung", "Bulu Burung", "Cangkang Siput", "Kerang", "Batu Sungai", "Pasir Pantai",
        "Batu Laut", "Rumput Laut", "Karang", "Kayu Apung", "Daun Teratai", "Tanah Liat", "Batu Obsidian", "Kristal", "Fosil", "Batu Meteor",
        "Es", "Salju", "Embun", "Embun Beku", "Kabut", "Debu", "Batu Besar", "Batu Granit", "Batu Marmer", "Batu Kapur",
        "Mineral", "Kristal Kuarsa", "Daun", "Buah Hutan", "Getah Pohon", "Serbuk Sari", "Benalu", "Ganggang", "Alga", "Abu Vulkanik",
        "Belerang", "Batu Api", "Batu Pasir", "Stalaktit", "Stalagmit", "Mutiara", "Batu Bara", "Air Terjun", "Awan", "Batu Apung"
    },
    ["Permainan Video"] = {
        "Minecraft", "Roblox", "Fortnite", "PUBG", "Free Fire", "Mobile Legends", "Valorant", "Among Us", "Genshin Impact", "Honkai Star Rail",
        "Grand Theft Auto V", "Red Dead Redemption 2", "God of War", "The Last of Us", "Elden Ring", "Cyberpunk 2077", "The Witcher 3", "Apex Legends", "Overwatch 2", "Counter-Strike 2",
        "Clash Royale", "Clash of Clans", "Call of Duty", "EA Sports FC", "Super Mario Bros", "The Legend of Zelda", "Pokemon", "Stardew Valley", "Terraria", "Hollow Knight",
        "Celeste", "Undertale", "Cuphead", "Hades", "Dead Cells", "Sekiro", "Dark Souls", "Resident Evil", "Devil May Cry", "Street Fighter",
        "Mortal Kombat", "Tekken", "FIFA", "NBA 2K", "Subway Surfers", "Temple Run", "Candy Crush", "Angry Birds", "Dota 2", "League of Legends",
        "Rocket League", "Fall Guys", "It Takes Two", "The Sims 4", "Animal Crossing", "Kirby", "Donkey Kong", "Metroid", "Halo", "Doom",
        "Half-Life", "Portal", "Left 4 Dead", "Team Fortress 2", "Borderlands", "Fallout", "Skyrim", "Mass Effect", "Dragon Age", "Persona 5",
        "Final Fantasy", "Kingdom Hearts", "Baldur's Gate 3", "Starfield", "Hogwarts Legacy", "Tetris", "Bloodborne", "Uncharted", "Ghost of Tsushima", "Battlefield",
        "Rainbow Six Siege", "Destiny", "Warframe", "Diablo", "World of Warcraft", "StarCraft", "Age of Empires", "Mario Kart", "Super Smash Bros", "Splatoon",
        "Sonic", "Gran Turismo", "Forza", "Need for Speed", "Assassin's Creed", "Far Cry", "Watch Dogs", "Silent Hill", "Subnautica", "Palworld"
    },
    ["Warna"] = {
        "Merah", "Biru", "Kuning", "Hijau", "Hitam", "Putih", "Oranye", "Ungu", "Cokelat", "Abu-Abu",
        "Emas", "Perak", "Merah Muda", "Biru Muda", "Biru Tua", "Hijau Muda", "Hijau Tua", "Merah Tua", "Kuning Cerah", "Abu-Abu Tua",
        "Putih Tulang", "Hijau Toska", "Biru Langit", "Toska", "Magenta", "Cyan", "Violet", "Indigo", "Marun", "Krem",
        "Lavender", "Salmon", "Coral", "Turquoise", "Aqua", "Lime", "Olive", "Teal", "Navy", "Burgundy",
        "Beige", "Khaki", "Gading", "Mustard", "Amber", "Pink", "Biru Dongker", "Hijau Lumut", "Hijau Daun", "Hijau Botol",
        "Merah Bata", "Merah Jambu", "Cokelat Tua", "Cokelat Muda", "Kuning Emas", "Kuning Kunyit", "Ungu Muda", "Ungu Tua", "Nila", "Jingga",
        "Perunggu", "Tembaga", "Karat", "Pasir", "Vanila", "Salju", "Bening", "Transparan", "Hitam Pekat", "Putih Bersih"
    },
    ["Bangunan dan Tempat"] = {
        "Rumah", "Apartemen", "Gedung", "Sekolah", "Rumah Sakit", "Mal", "Pasar", "Stasiun", "Bandara", "Pelabuhan",
        "Gereja", "Masjid", "Kuil", "Museum", "Perpustakaan", "Hotel", "Restoran", "Kantor", "Pabrik", "Gudang",
        "Penjara", "Istana", "Benteng", "Menara", "Jembatan", "Terowongan", "Stadion", "Bioskop", "Taman", "Kebun Binatang",
        "Universitas", "Laboratorium", "Apotek", "Bank", "Kantor Polisi", "Pemadam Kebakaran", "Balai Kota", "Kedutaan", "Markas Militer", "Terminal Bus",
        "Pasar Tradisional", "Supermarket", "Minimarket", "Rumah Makan", "Warung", "Kafe", "Salon", "Spa", "Gym", "Kolam Renang",
        "Lapangan Olahraga", "Taman Bermain", "Kebun Raya", "Hutan Kota", "Pemakaman", "Menara Eiffel", "Menara Pisa", "Tembok Besar China", "Taj Mahal", "Piramida",
        "Borobudur", "Prambanan", "Monas", "Vihara", "Pura", "Klenteng", "Mushola", "Klinik", "Puskesmas", "Kantor Pos",
        "Toko Buku", "Toko Roti", "Bengkel", "SPBU", "Pom Bensin", "Halte", "Dermaga", "Mercusuar", "Kastil", "Gubuk"
    },
    ["Barang di Dalam Koper"] = {
        "Baju", "Celana", "Pakaian Dalam", "Kaus Kaki", "Sepatu", "Sandal", "Handuk", "Sabun", "Sampo", "Sikat Gigi",
        "Pasta Gigi", "Parfum", "Deodoran", "Kosmetik", "Kacamata", "Buku", "Laptop", "Charger", "Kabel USB", "Adaptor",
        "Payung", "Jaket", "Topi", "Syal", "Dompet", "Paspor", "Tiket", "Obat-Obatan", "Plester", "Gunting Kuku",
        "Sisir", "Cermin Kecil", "Pembalut", "Sunscreen", "Lotion", "Krim Wajah", "Masker Wajah", "Earphone", "Powerbank", "Kamera",
        "Kartu Memori", "Baju Tidur", "Sandal Hotel", "Tisu", "Kantong Plastik", "Gembok", "Label Koper", "Bantal Leher", "Penutup Mata", "Kemeja",
        "Kaos", "Celana Panjang", "Celana Pendek", "Rok", "Gaun", "Jas Hujan", "Sarung Tangan", "Sepatu Olahraga", "Sandal Jepit", "Selimut",
        "Pouch Makeup", "KTP", "Uang Tunai", "Kartu ATM", "Kacamata Hitam", "Baju Renang", "Piyama", "Ikat Pinggang", "Dasi", "Tisu Basah"
    },
    ["Benda berwarna hitam"] = {
        "Arang", "Tinta", "Ban", "Aspal", "Batu Bara", "Kopi", "Cokelat Hitam", "Panther", "Gagak", "Kelelawar",
        "Piano", "Spidol Hitam", "Papan Tulis", "Jas", "Dasi Hitam", "Sepatu Hitam", "Tas Kulit", "Payung Hitam", "Handphone", "Remote TV",
        "Mouse Komputer", "Keyboard", "Kabel Listrik", "Pipa", "Besi Tua", "Karbon", "Grafit", "Obsidian", "Batu Hitam", "Tanah Vulkanik",
        "Kucing Hitam", "Anjing Hitam", "Kuda Hitam", "Beruang Hitam", "Gorila", "Biji Kopi", "Lada Hitam", "Wijen Hitam", "Blackberry", "Anggur Hitam",
        "Zaitun Hitam", "Kacang Hitam", "Speaker", "Headphone", "Earphone", "Jam Tangan", "Dompet Hitam", "Ikat Pinggang", "Kacamata Hitam", "Topi Hitam",
        "Hoodie Hitam", "Jaket Kulit", "Sepatu Bot", "Sarung Tinju", "Dumbbell", "Matras Yoga", "Minyak Bumi", "Ter", "Malam", "Bayangan",
        "Lubang Hitam", "Rambut Hitam", "Bola Biliar Angka 8", "Panci", "Wajan", "Kuali", "Pulpen Hitam", "Pensil", "Tinta Cumi", "Batu Kali"
    },
    ["Benda berwarna kuning"] = {
        "Matahari", "Pisang", "Lemon", "Jeruk Nipis", "Jagung", "Mentega", "Telur Dadar", "Keju", "Nanas", "Mangga",
        "Pepaya", "Bunga Matahari", "Marigold", "Dandelion", "Lampu Lalu Lintas", "Taksi", "Bus Sekolah", "Pensil", "Sticky Notes", "Spidol Kuning",
        "Stabilo", "Helm Proyek", "Rompi Keselamatan", "Tanda Peringatan", "Emas", "Topaz", "Citrine", "Belerang", "Kunyit", "Jahe",
        "Saffron", "Melon", "Belimbing", "Pir", "Cheetah", "Singa", "Harimau", "Burung Kenari", "Kupu-Kupu Kuning", "Lebah",
        "Tawon", "Bulan Purnama", "Bintang", "Petir", "Pasir", "Mustard", "Madu", "Sirup Maple", "Minyak Goreng", "Kuning Telur",
        "Pasta", "Mie Kuning", "Durian", "Labu Kuning", "SpongeBob", "Pikachu", "Minion", "Bebek Karet", "Kartu Kuning", "Bola Tenis",
        "Jerapah", "Jeruk", "Kue Bolu", "Puding Mangga", "Es Krim Mangga", "Jus Mangga", "Jus Nanas", "Krayon Kuning", "Cat Kuning", "Kertas Kuning"
    },
    ["Benda dari kayu"] = {
        "Meja", "Kursi", "Lemari", "Pintu", "Jendela", "Lantai Kayu", "Tangga", "Ranjang", "Rak Buku", "Papan Tulis",
        "Pensil", "Sumpit", "Sendok Kayu", "Spatula Kayu", "Mangkuk Kayu", "Nampan Kayu", "Palet Kayu", "Bingkai Foto", "Pigura", "Patung Kayu",
        "Topeng Kayu", "Wayang", "Papan Catur", "Mainan Kayu", "Balok Kayu", "Tongkat", "Tongkat Pramuka", "Pemukul Bisbol", "Busur Panah", "Anak Panah",
        "Tombak Kayu", "Gagang Kapak", "Gagang Pisau", "Gagang Palu", "Kandang Kayu", "Gubuk", "Rumah Kayu", "Jembatan Kayu", "Pagar Kayu", "Papan Selancar",
        "Dek Kapal", "Tong Kayu", "Peti Kayu", "Kotak Musik", "Gitar", "Biola", "Cello", "Drum", "Marimba", "Xylophone",
        "Kano", "Perahu", "Sampan", "Kapal Layar", "Meja Makan", "Meja Belajar", "Lemari Pakaian", "Kursi Goyang", "Bangku", "Talenan",
        "Cobek Kayu", "Tusuk Gigi", "Tusuk Sate", "Korek Api", "Kertas", "Papan", "Tripleks", "Gardu", "Angklung", "Kolintang"
    },
    ["Benda dari Logam"] = {
        "Paku", "Baut", "Mur", "Sekrup", "Palu", "Obeng", "Tang", "Kunci Pas", "Gunting", "Pisau",
        "Garpu", "Sendok", "Wajan", "Panci", "Tutup Panci", "Kulkas", "Mesin Cuci", "AC", "Kipas Angin", "Kompor Gas",
        "Tabung Gas", "Kunci", "Gembok", "Rantai", "Kawat", "Tembaga", "Aluminium", "Besi", "Baja", "Nikel",
        "Seng", "Timah", "Perak", "Emas", "Platinum", "Titanium", "Koin", "Medali", "Trofi", "Rel Kereta",
        "Pesawat", "Kapal", "Tangki", "Pipa Besi", "Tiang Listrik", "Pintu Besi", "Brankas", "Helm", "Baju Zirah", "Pedang",
        "Pistol", "Meriam", "Jembatan Besi", "Paku Keling", "Jangkar", "Jarum", "Peniti", "Klip Kertas", "Staples", "Kaleng",
        "Gergaji", "Kapak", "Linggis", "Cangkul", "Sekop", "Pagar Besi", "Teralis", "Roda Gigi", "Per", "Pegas"
    },
    ["Benda di Kamar Tidur"] = {
        "Kasur", "Bantal", "Guling", "Selimut", "Seprai", "Lemari Pakaian", "Meja Rias", "Cermin", "Lampu Tidur", "Jam Alarm",
        "Kipas Angin", "AC", "TV", "Remote", "Buku", "Rak Buku", "Meja Belajar", "Kursi", "Komputer", "Laptop",
        "Charger", "HP", "Earphone", "Boneka", "Mainan", "Poster", "Bingkai Foto", "Karpet", "Tirai", "Gorden",
        "Rak Sepatu", "Laci", "Kotak Perhiasan", "Dompet", "Tas", "Kacamata", "Baju Tidur", "Sandal Rumah", "Minyak Kayu Putih", "Obat Nyamuk",
        "Humidifier", "Diffuser", "Sarung Bantal", "Bedcover", "Ranjang", "Tempat Tidur", "Meja Nakas", "Stop Kontak", "Kabel", "Jam Dinding",
        "Tempat Sampah", "Keranjang Baju", "Gantungan Baju", "Sisir", "Parfum", "Lotion", "Tisu", "Botol Minum", "Jendela", "Pintu"
    },
    ["Benda di Kebun"] = {
        "Tanah", "Pot Bunga", "Pupuk", "Cangkul", "Sekop", "Garpu Tanah", "Gunting Tanaman", "Selang Air", "Sprinkler", "Ember",
        "Gerobak", "Sarung Tangan Kebun", "Topi Kebun", "Sepatu Bot", "Benih", "Bibit", "Pupuk Kompos", "Pestisida", "Herbisida", "Penyiram Tanaman",
        "Sumur", "Pagar Tanaman", "Teralis", "Rumah Kaca", "Lampu Taman", "Batu Hias", "Kerikil", "Kolam Ikan", "Patung Taman", "Bangku Taman",
        "Meja Taman", "Ayunan", "Hammock", "Tong Sampah", "Sapu Lidi", "Mesin Pemotong Rumput", "Gergaji", "Parang", "Sabit", "Bunga",
        "Pohon", "Rumput", "Tanaman", "Daun", "Ranting", "Akar", "Keran Air", "Pipa", "Kandang", "Pupuk Kandang"
    },
    ["Benda di kota"] = {
        "Gedung Tinggi", "Jalan Raya", "Trotoar", "Zebra Cross", "Lampu Lalu Lintas", "Rambu Jalan", "Jembatan", "Terowongan", "Halte Bus", "Stasiun Kereta",
        "Terminal", "Taman Kota", "Taman Bermain", "Lapangan", "Monumen", "Patung", "Air Mancur", "Tempat Sampah", "Bangku Taman", "Lampu Jalan",
        "CCTV", "Billboard", "Spanduk", "Tiang Listrik", "Kabel Listrik", "Saluran Air", "Gorong-Gorong", "Truk Sampah", "Bus Kota", "Taksi",
        "Ojek", "Sepeda", "Parkiran", "ATM", "Warung", "Kios", "Pasar", "Mal", "Supermarket", "Apotek",
        "Klinik", "Kantor Pos", "Bank", "Kantor Polisi", "Jembatan Penyeberangan", "Jalan Tol", "Bundaran", "Kamera Tilang", "Mobil", "Motor",
        "Pejalan Kaki", "Papan Nama Jalan", "Hidran", "Penutup Got", "Pohon", "Apartemen", "Hotel", "Kantor", "Sekolah", "Rumah Sakit"
    },
    ["Benda di Ruang Kelas"] = {
        "Meja Belajar", "Kursi", "Papan Tulis", "Spidol", "Penghapus Papan", "Buku Pelajaran", "Buku Tulis", "Pensil", "Pulpen", "Penggaris",
        "Penghapus", "Rautan", "Jangka", "Busur Derajat", "Kalkulator", "Globe", "Peta Dunia", "Proyektor", "Layar Proyektor", "Komputer",
        "Laptop", "Printer", "Lemari Buku", "Rak Buku", "Tas Sekolah", "Kotak Pensil", "Tempat Sampah", "Jam Dinding", "Kalender", "Foto Presiden",
        "Bendera", "Papan Pengumuman", "Poster", "Absensi", "Rapor", "Lembar Ujian", "Stapler", "Gunting", "Selotip", "Lem",
        "Kertas", "Amplop", "Kipas Angin", "AC", "Papan Buletin", "Mading", "Kapur Tulis", "Sapu", "Kemoceng", "Jendela",
        "Pintu", "Lampu", "Meja Guru", "Kursi Guru", "Taplak Meja", "Vas Bunga", "Botol Minum", "Tempat Pensil", "Penggaris Panjang", "Loker"
    },
    ["Benda yang berat"] = {
        "Batu Besar", "Beton", "Besi", "Baja", "Truk", "Tank", "Kapal", "Pesawat", "Lokomotif", "Kontainer",
        "Brankas", "Lemari Besi", "Piano", "Organ", "Mesin", "Generator", "Traktor", "Buldoser", "Crane", "Ekskavator",
        "Forklift", "Jangkar", "Baling-Baling Kapal", "Roda Besar", "Blok Mesin", "Turbin", "Transformator", "Reaktor Nuklir", "Tiang Beton", "Marmer",
        "Granit", "Timbal", "Uranium", "Platina", "Truk Pemadam", "Ambulans", "Dump Truck", "Gajah", "Paus", "Badak",
        "Kuda Nil", "Jerapah", "Kereta Api", "Bus", "Mobil", "Kulkas", "Mesin Cuci", "Barbel", "Batu", "Tembok",
        "Gunung", "Planet", "Bumi", "Matahari", "Patung Batu", "Meriam", "Batu Bata", "Semen", "Tangki Air", "Genset"
    },
    ["Benda yang Bercahaya"] = {
        "Matahari", "Bulan", "Bintang", "Lampu", "Lilin", "Senter", "Api", "Kilat", "Aurora", "Lava",
        "Fosfor", "Kunang-Kunang", "Ubur-Ubur", "Jamur Bercahaya", "Kristal", "Berlian", "Prisma", "Layar TV", "Layar HP", "Layar Laptop",
        "Lampu LED", "Lampu Neon", "Lampu Jalan", "Lampu Merah", "Lampu Lalu Lintas", "Kembang Api", "Suar", "Laser", "Hologram", "Lampu Disko",
        "Lentera", "Glowstick", "Obor", "Bara Api", "Bola Lampu", "Lampu Mobil", "Lampu Sorot", "Monitor", "Layar Tablet", "Smartwatch",
        "Meteor", "Komet", "Supernova", "Nebula", "Petir", "Mercusuar", "Lampu Natal", "Lampu Tidur", "Lampu Garam", "Lampu Lava",
        "Magma", "Percikan Api", "Korek Api", "Cermin", "Kaca", "Emas", "Permata", "Lampu Belajar", "Lampu Taman", "Api Unggun"
    },
    ["Benda yang Berisik"] = {
        "Bom", "Petasan", "Kembang Api", "Guntur", "Mesin Jet", "Mesin Pabrik", "Bor", "Gergaji Mesin", "Kompresor", "Generator",
        "Klakson", "Sirene", "Alarm", "Bel Sekolah", "Drum", "Gong", "Terompet", "Toa", "Speaker", "Subwoofer",
        "Helikopter", "Truk", "Kereta Api", "Motor", "Mesin Pemotong Rumput", "Blender", "Mixer", "Vacuum Cleaner", "Hair Dryer", "Palu",
        "Ledakan", "Meriam", "Pistol", "Senapan", "Bazoka", "Mortir", "Artileri", "Mesin Diesel", "Bor Listrik", "Mesin Las",
        "Pesawat", "Mobil Balap", "Peluit", "Simbal", "Gitar Listrik", "Petir", "Ombak Besar", "Air Terjun", "Angin Topan", "Gempa Bumi",
        "Bayi Menangis", "Anjing Menggonggong", "Ayam Berkokok", "Singa Mengaum", "Gajah", "TV", "Radio", "Mikrofon", "Jam Weker", "Bel Pintu"
    },
    ["Benda yang Berpasangan"] = {
        "Sepatu", "Sandal", "Kaus Kaki", "Sarung Tangan", "Anting", "Manset", "Tali Sepatu", "Sumpit", "Kacamata", "Papan Ski",
        "Tongkat Ski", "Kruk", "Dumbbell", "Sepatu Roda", "Dayung", "Raket", "Tangan", "Kaki", "Mata", "Telinga",
        "Sayap", "Roda", "Rel Kereta", "Headphone", "Earphone", "Teropong", "Sepatu Bola", "Sepatu Tenis", "Sepatu Basket", "Sepatu Lari",
        "Sepatu Bot", "Sepatu Hak Tinggi", "Sandal Jepit", "Sepatu Es", "Lensa Kontak", "Bulu Mata", "Alis", "Paru-Paru", "Ginjal", "Tanduk",
        "Gading", "Capit", "Pedal Sepeda", "Spion", "Lampu Depan", "Wiper", "Gorden", "Bantal", "Sarung Tinju", "Pelindung Lutut"
    },
    ["Benda yang Berwarna Putih"] = {
        "Salju", "Es", "Susu", "Nasi", "Tepung Terigu", "Gula Pasir", "Garam", "Kapas", "Kapuk", "Awan",
        "Kertas", "Buku Tulis", "Tembok", "Cat Putih", "Kapur", "Marmer", "Mutiara", "Gigi", "Tulang", "Telur",
        "Putih Telur", "Tahu", "Yogurt", "Keju", "Mayones", "Krim", "Susu Kental Manis", "Bubur", "Ketupat", "Lontong",
        "Kelengkeng", "Bawang Putih", "Lobak", "Kol", "Kembang Kol", "Perban", "Kain Putih", "Baju Putih", "Jas Dokter", "Gaun Pengantin",
        "Bunga Melati", "Bunga Lili", "Mawar Putih", "Anggrek Putih", "Tisu", "Piring", "Mangkuk", "Gelas", "Bantal", "Seprai",
        "Handuk", "Sabun", "Pasta Gigi", "Busa", "Asap", "Kabut", "Kelinci Putih", "Merpati Putih", "Angsa", "Beruang Kutub",
        "Domba", "Kucing Putih", "Santannya Kelapa", "Santan", "Bihun", "Kwetiau", "Bakpao", "Marshmallow", "Es Krim Vanila", "Batu Kapur"
    },
    ["Benda yang Bisa Dilempar"] = {
        "Bola", "Batu", "Tombak", "Panah", "Bumerang", "Granat", "Bom", "Pisau Lempar", "Shuriken", "Frisbee",
        "Cakram", "Lembing", "Martil", "Peluru", "Bola Basket", "Bola Sepak", "Bola Tenis", "Bola Golf", "Bola Bisbol", "Bola Bowling",
        "Kertas", "Spons", "Bantal", "Boneka", "Dadu", "Koin", "Tutup Botol", "Kelereng", "Kerikil", "Batu Bata",
        "Kaleng", "Botol Plastik", "Sandal", "Sepatu", "Topi", "Helm", "Kunci", "Telur", "Tomat", "Bola Salju",
        "Balon Air", "Bola Kertas", "Pesawat Kertas", "Anak Panah", "Dart", "Bola Voli", "Bola Kasti", "Bola Pingpong", "Bola Rugbi", "Jaring",
        "Tali", "Laso", "Tongkat", "Ranting", "Buah", "Apel", "Jeruk", "Kacang", "Permen", "Handuk"
    },
    ["Benda yang Lebih Besar dari Mobil"] = {
        "Truk", "Bus", "Kereta Api", "Pesawat", "Kapal", "Kapal Selam", "Helikopter", "Crane", "Ekskavator", "Buldoser",
        "Traktor", "Tank", "Roket", "Pesawat Ulang-Alik", "Stasiun Luar Angkasa", "Kapal Induk", "Kapal Tanker", "Kapal Feri", "Kapal Pesiar", "Zeppelin",
        "Balon Udara", "Gedung", "Rumah", "Gudang", "Pabrik", "Stadion", "Paus", "Gajah", "Jerapah", "Dinosaurus",
        "Paus Biru", "Hiu Paus", "Pohon Besar", "Tebing", "Gunung", "Kawah", "Jembatan", "Terowongan", "Sekolah", "Rumah Sakit",
        "Mal", "Masjid", "Gereja", "Istana", "Kastil", "Menara", "Piramida", "Candi", "Apartemen", "Hotel",
        "Bandara", "Pelabuhan", "Stasiun", "Kantor", "Truk Gandeng", "Truk Kontainer", "Bianglala", "Kincir Angin", "Bendungan", "Pulau"
    },
    ["Benda yang lebih kecil dari sepatu"] = {
        "Kelereng", "Koin", "Cincin", "Anting", "Peniti", "Klip Kertas", "Staples", "Baterai", "Kancing", "Jarum",
        "Penghapus", "Rautan", "Kapas", "Tisu", "Permen", "Cokelat", "Kacang", "Biji", "Benih", "Semut",
        "Kumbang", "Kutu", "Nyamuk", "Ulat", "Kepik", "Jangkrik", "Siput", "Keong", "Stiker", "Perangko",
        "Kartu Nama", "Kartu SIM", "Kartu Memori", "Chip", "Sekrup", "Mur", "Paku", "Jepit Rambut", "Kunci", "Dadu",
        "Pulpen", "Pensil", "Sendok", "Garpu", "Korek Api", "Tutup Botol", "Jam Tangan", "Gelang", "Kalung", "Bros",
        "Gunting Kuku", "Pinset", "Tusuk Gigi", "Cotton Bud", "Flashdisk", "Earphone", "Mouse", "Dompet", "HP", "Kacamata",
        "Telur", "Anggur", "Stroberi", "Ceri", "Tomat", "Bawang", "Cabai", "Bola Pingpong", "Bola Golf", "Shuttlecock"
    },
    ["Benda yang Lembut"] = {
        "Kapas", "Bulu", "Spons", "Bantal", "Guling", "Selimut", "Boneka", "Boneka Beruang", "Marshmallow", "Jelly",
        "Tahu", "Roti Tawar", "Kue Bolu", "Arum Manis", "Es Krim", "Puding", "Agar-Agar", "Bubur", "Nasi", "Pisang",
        "Alpukat", "Mangga", "Busa", "Kain Sutra", "Kain Beludru", "Kain Wol", "Tanah Liat", "Plastisin", "Tisu", "Tisu Basah",
        "Lumpur", "Pasir Halus", "Busa Sabun", "Krim", "Mayones", "Kapuk", "Wol", "Kasmir", "Kain Katun", "Handuk",
        "Kasur", "Sofa", "Karpet", "Kaus Kaki", "Syal", "Sweater", "Jaket Bulu", "Salju", "Awan", "Bulu Kucing",
        "Bulu Kelinci", "Bulu Domba", "Bulu Ayam", "Kue", "Donat", "Mentega", "Keju Lembut", "Yogurt", "Cokelat Leleh", "Madu"
    },
    ["Benda yang Manis"] = {
        "Gula", "Madu", "Cokelat", "Permen", "Marshmallow", "Es Krim", "Kue", "Bolu", "Donat", "Wafer",
        "Biskuit", "Cookies", "Brownies", "Cheesecake", "Tiramisu", "Macaron", "Lolipop", "Karamel", "Nougat", "Fudge",
        "Jelly", "Agar-Agar", "Puding", "Bubur Kacang Hijau", "Kolak", "Cendol", "Es Dawet", "Es Campur", "Es Buah", "Pisang Goreng",
        "Martabak Manis", "Terang Bulan", "Kue Lumpur", "Onde-Onde", "Klepon", "Dadar Gulung", "Serabi", "Wajik", "Lemper", "Tape",
        "Sirup", "Soda", "Jus Buah", "Susu Kental Manis", "Mochi", "Dorayaki", "Taiyaki", "Gula Merah", "Gula Batu", "Gula Halus",
        "Selai", "Nutella", "Kurma", "Kismis", "Mangga", "Semangka", "Melon", "Anggur", "Pisang", "Stroberi",
        "Apel", "Nanas", "Kelengkeng", "Leci", "Rambutan", "Durian", "Arum Manis", "Permen Karet", "Kue Tart", "Cupcake"
    },
    ["Benda yang Menggunakan Listrik"] = {
        "Lampu", "TV", "Kulkas", "Mesin Cuci", "AC", "Kipas Angin", "Komputer", "Laptop", "HP", "Charger",
        "Printer", "Scanner", "Blender", "Mixer", "Rice Cooker", "Microwave", "Oven Listrik", "Toaster", "Setrika", "Hair Dryer",
        "Vacuum Cleaner", "Mesin Jahit", "Mesin Cuci Piring", "Dispenser", "Water Heater", "Pompa Air", "Bor Listrik", "Gerinda", "Las Listrik", "Lift",
        "Eskalator", "Treadmill", "CCTV", "Interkom", "Bel Pintu", "Alarm", "Radio", "Speaker", "Home Theater", "Proyektor",
        "Kamera", "Drone", "Mesin Kopi", "Juicer", "Kompor Listrik", "Air Fryer", "Pemanas Ruangan", "Televisi", "Monitor", "Router",
        "Modem", "PlayStation", "Xbox", "Nintendo Switch", "Smartwatch", "Tablet", "Kereta Listrik", "Mobil Listrik", "Motor Listrik", "Sepeda Listrik",
        "Lampu Lalu Lintas", "Lampu Jalan", "Kulkas", "Freezer", "Lampu Belajar", "Senter", "Timbangan Digital", "Jam Digital", "Kalkulator", "Stop Kontak"
    },
    ["Benda yang punya ekor"] = {
        "Anjing", "Kucing", "Sapi", "Kuda", "Babi", "Kambing", "Domba", "Kelinci", "Tikus", "Tupai",
        "Rubah", "Serigala", "Singa", "Harimau", "Cheetah", "Jaguar", "Macan Tutul", "Gajah", "Jerapah", "Zebra",
        "Rusa", "Kijang", "Monyet", "Simpanse", "Beruang", "Panda", "Kanguru", "Buaya", "Biawak", "Iguana",
        "Kadal", "Cicak", "Bunglon", "Komodo", "Ular", "Kalajengking", "Udang", "Lobster", "Ikan", "Lumba-Lumba",
        "Paus", "Hiu", "Anjing Laut", "Berang-Berang", "Burung", "Merak", "Ayam", "Bebek", "Angsa", "Elang",
        "Merpati", "Layang-Layang", "Komet", "Pesawat", "Helikopter", "Rakun", "Musang", "Lemur", "Trenggiling", "Armadillo",
        "Bunglon", "Tokek", "Ikan Pari", "Kuda Laut", "Belut", "Keledai", "Kerbau", "Banteng", "Unta", "Llama"
    },
    ["Benda yang Punya Kaki"] = {
        "Meja", "Kursi", "Lemari", "Tempat Tidur", "Bangku", "Sofa", "Tripod", "Tangga", "Anjing", "Kucing",
        "Sapi", "Kuda", "Ayam", "Bebek", "Angsa", "Kalkun", "Penguin", "Burung Unta", "Semut", "Laba-Laba",
        "Kecoa", "Kelabang", "Lipan", "Kepiting", "Udang", "Lobster", "Bintang Laut", "Gurita", "Cumi-Cumi", "Kepik",
        "Jangkrik", "Belalang", "Kumbang", "Kalajengking", "Manusia", "Gajah", "Jerapah", "Singa", "Harimau", "Beruang",
        "Monyet", "Gorila", "Kanguru", "Kelinci", "Tikus", "Kambing", "Domba", "Babi", "Rusa", "Zebra",
        "Badak", "Kuda Nil", "Buaya", "Kura-Kura", "Penyu", "Kadal", "Komodo", "Katak", "Burung", "Elang",
        "Merpati", "Flamingo", "Bangau", "Nyamuk", "Lalat", "Lebah", "Kupu-Kupu", "Capung", "Meja Makan", "Meja Belajar"
    },
    ["Benda yang terbuat dari plastik"] = {
        "Botol Minum", "Kantong Plastik", "Sedotan", "Piring Plastik", "Gelas Plastik", "Sendok Plastik", "Garpu Plastik", "Toples", "Ember", "Baskom",
        "Gayung", "Sisir", "Sikat Gigi", "Penggaris", "Pulpen", "Spidol", "Kotak Pensil", "Tas Plastik", "Sandal Jepit", "Helm",
        "Mainan", "Lego", "Boneka", "Action Figure", "Remote TV", "Casing HP", "Keyboard", "Mouse", "Joystick", "Kartu ATM",
        "KTP", "Kartu Remi", "Pipa", "Selang", "Isolasi", "Bubble Wrap", "Styrofoam", "Tupperware", "Kotak Makan", "Keranjang",
        "Gantungan Baju", "Tempat Sampah", "Pot Bunga", "Kursi Plastik", "Meja Plastik", "Jas Hujan", "Terpal", "Kacamata", "Jam Tangan", "Galon Air",
        "Tutup Botol", "Galon", "Sapu", "Pel", "Serokan Sampah", "Sikat WC", "Tempat Sabun", "Botol Shampo", "Botol Sabun", "Map Plastik",
        "Binder", "Penghapus", "Rautan", "Kalkulator", "Flashdisk", "Charger", "Kabel", "Stop Kontak", "Saklar", "Lampu"
    },
    ["Benda yang Wangi"] = {
        "Parfum", "Deodoran", "Sabun", "Sampo", "Kondisioner", "Lotion", "Krim Wajah", "Lip Balm", "Lulur", "Minyak Esensial",
        "Diffuser", "Lilin Aromaterapi", "Dupa", "Bunga Mawar", "Bunga Melati", "Bunga Lavender", "Bunga Kenanga", "Kayu Cendana", "Kayu Gaharu", "Kayu Manis",
        "Vanila", "Cokelat", "Kopi", "Roti Panggang", "Kue", "Jeruk", "Lemon", "Daun Mint", "Kemangi", "Rosemary",
        "Kamper", "Minyak Kayu Putih", "Minyak Telon", "Pewangi Pakaian", "Pewangi Ruangan", "Pengharum Mobil", "Bedak", "Minyak Rambut", "Pomade", "Pembersih Lantai",
        "Sabun Cuci Piring", "Deterjen", "Bunga Sakura", "Bunga Kamboja", "Bunga Sedap Malam", "Daun Pandan", "Serai", "Jahe", "Cengkeh", "Kapulaga",
        "Teh Melati", "Kopi Susu", "Stroberi", "Mangga", "Nanas", "Melon", "Apel", "Minyak Zaitun", "Minyak Kelapa", "Sabun Mandi"
    },
    ["Film"] = {
        "Avengers Endgame", "Avatar", "Titanic", "Star Wars", "The Dark Knight", "Inception", "Interstellar", "The Matrix", "The Lord of the Rings", "Harry Potter",
        "Jurassic Park", "The Lion King", "Toy Story", "Finding Nemo", "Up", "WALL-E", "Frozen", "Moana", "Coco", "Soul",
        "Spider-Man", "Iron Man", "Thor", "Captain America", "Black Panther", "Wonder Woman", "Aquaman", "Doctor Strange", "Guardians of the Galaxy", "Deadpool",
        "Joker", "The Godfather", "Pulp Fiction", "Forrest Gump", "Schindler's List", "Gladiator", "Braveheart", "The Shawshank Redemption", "Fight Club", "Goodfellas",
        "Parasite", "Spirited Away", "Princess Mononoke", "My Neighbor Totoro", "Howl's Moving Castle", "Grave of the Fireflies", "One Piece Film Red", "Demon Slayer Mugen Train", "Top Gun Maverick", "The Batman",
        "Oppenheimer", "Barbie", "Wonka", "Fast X", "Transformers", "Indiana Jones", "Mission Impossible", "Zootopia", "Big Hero 6", "Tangled",
        "Brave", "Wreck-It Ralph", "Maleficent", "Cinderella", "Beauty and the Beast", "The Little Mermaid", "Aladdin", "Despicable Me", "Minions", "Kung Fu Panda",
        "Shrek", "Madagascar", "Ice Age", "Cars", "Monsters Inc", "The Incredibles", "Ratatouille", "Inside Out", "Turning Red", "Encanto",
        "Laskar Pelangi", "Pengabdi Setan", "KKN di Desa Penari", "Dilan 1990", "Habibie dan Ainun", "Ada Apa Dengan Cinta", "Warkop DKI", "Gundala", "Mencuri Raden Saleh", "Agak Laen"
    },
    ["Furnitur"] = {
        "Sofa", "Kursi", "Meja Makan", "Meja Kerja", "Meja Belajar", "Lemari Pakaian", "Lemari Buku", "Rak Buku", "Ranjang", "Kasur",
        "Meja Nakas", "Meja Rias", "Cermin Berdiri", "Lemari TV", "Meja TV", "Kabinet", "Bufet", "Bangku", "Kursi Malas", "Meja Kopi",
        "Meja Sudut", "Meja Bar", "Kursi Bar", "Bean Bag", "Tempat Tidur Gantung", "Rak Sepatu", "Meja Dapur", "Kabinet Dapur", "Meja Setrika", "Rak Handuk",
        "Kursi Goyang", "Kursi Kantor", "Kursi Gaming", "Meja Komputer", "Tempat Tidur", "Tempat Tidur Tingkat", "Dipan", "Bufet TV", "Lemari Hias", "Lemari Dapur",
        "Rak Piring", "Meja Tamu", "Kursi Tamu", "Bangku Taman", "Meja Lipat", "Kursi Lipat", "Gantungan Baju", "Laci", "Lemari Arsip", "Podium"
    },
    ["Hal yang Tumbuh"] = {
        "Pohon", "Bunga", "Rumput", "Lumut", "Jamur", "Padi", "Jagung", "Singkong", "Ubi", "Kentang",
        "Wortel", "Lobak", "Bawang", "Kol", "Bayam", "Kangkung", "Tomat", "Cabai", "Terong", "Timun",
        "Semangka", "Melon", "Pisang", "Mangga", "Pepaya", "Nanas", "Rambutan", "Durian", "Alpukat", "Jeruk",
        "Anggur", "Stroberi", "Kristal", "Stalaktit", "Stalagmit", "Terumbu Karang", "Bayi", "Anak", "Rambut", "Kuku",
        "Gigi", "Tulang", "Otot", "Tanaman", "Semak", "Bambu", "Kaktus", "Pakis", "Biji", "Tunas",
        "Akar", "Daun", "Batang", "Ranting", "Buah", "Sayuran", "Gandum", "Tebu", "Kelapa", "Beringin",
        "Mawar", "Melati", "Anggrek", "Jenggot", "Kumis", "Bulu", "Hewan", "Kucing", "Anjing", "Ikan"
    },
    ["Hal-hal Musim Panas"] = {
        "Pantai", "Matahari", "Panas", "Es Krim", "Kolam Renang", "Baju Renang", "Kacamata Hitam", "Topi Pantai", "Payung Pantai", "Sandal Jepit",
        "Sunscreen", "Selancar", "Snorkeling", "Menyelam", "Jet Ski", "Banana Boat", "Parasailing", "Voli Pantai", "Frisbee", "Balon Air",
        "Pistol Air", "Barbeku", "Piknik", "Jus Segar", "Kelapa Muda", "Es Kelapa", "Limun", "Semangka", "Mangga", "Nanas",
        "Bunga Matahari", "Kupu-Kupu", "Capung", "Nyamuk", "Kipas Angin", "AC", "Kulkas", "Liburan", "Berkemah", "Festival Musik",
        "Karnaval", "Pasir Pantai", "Ombak", "Laut", "Es Batu", "Es Teh", "Es Jeruk", "Es Campur", "Kaos Oblong", "Celana Pendek",
        "Bikini", "Tabir Surya", "Istana Pasir", "Kerang", "Kepiting", "Bintang Laut", "Perahu", "Kapal Pesiar", "Taman Air", "Waterpark"
    },
    ["Hobi"] = {
        "Membaca", "Menulis", "Melukis", "Menggambar", "Fotografi", "Videografi", "Musik", "Menyanyi", "Menari", "Memasak",
        "Berkebun", "Memancing", "Mendaki", "Berkemah", "Traveling", "Bersepeda", "Berenang", "Berlari", "Yoga", "Meditasi",
        "Bermain Catur", "Bermain Game", "Koleksi Perangko", "Koleksi Koin", "Koleksi Action Figure", "Koleksi Buku", "Origami", "Kerajinan Tangan", "Menjahit", "Merajut",
        "Menyulam", "Membuat Kue", "Memelihara Ikan", "Memelihara Kucing", "Memelihara Anjing", "Mengamati Burung", "Astronomi", "Coding", "Robotika", "Desain Grafis",
        "Olahraga", "Sepak Bola", "Basket", "Bulu Tangkis", "Tenis", "Golf", "Panahan", "Berkuda", "Menyelam", "Selancar",
        "Skateboard", "Bermain Gitar", "Bermain Piano", "Bermain Drum", "Menonton Film", "Menonton Anime", "Koleksi Kartu", "Merakit Lego", "Kaligrafi", "Memahat",
        "Membuat Tembikar", "Belajar Bahasa", "Menulis Puisi", "Blogging", "Mengedit Video", "Cosplay", "Karaoke", "Biliar", "Boling", "Jogging"
    },
    ["Pekerjaan Rumah"] = {
        "Mencuci Baju", "Menyetrika", "Menyapu", "Mengepel", "Mencuci Piring", "Memasak", "Belanja", "Membersihkan Kamar Mandi", "Membersihkan Dapur", "Membuang Sampah",
        "Menyiram Tanaman", "Memotong Rumput", "Mencabut Rumput", "Membersihkan Jendela", "Membersihkan Kaca", "Merapikan Tempat Tidur", "Melipat Pakaian", "Menyimpan Pakaian", "Merapikan Lemari", "Membersihkan Kulkas",
        "Membersihkan AC", "Membersihkan Kipas Angin", "Membersihkan Sofa", "Membersihkan Karpet", "Menyedot Debu", "Mengelap Debu", "Menguras Bak Mandi", "Membersihkan Toilet", "Mengganti Lampu", "Membayar Tagihan",
        "Memberi Makan Hewan", "Mengecat Dinding", "Membersihkan Atap", "Membersihkan Selokan", "Membersihkan Kolam", "Menjemur Pakaian", "Mengangkat Jemuran", "Merapikan Mainan", "Merapikan Buku", "Mencuci Sepatu",
        "Mencuci Motor", "Mencuci Mobil", "Membersihkan Sarang Laba-Laba", "Mengelap Meja", "Mengisi Galon", "Memasak Nasi", "Menyiapkan Sarapan", "Membersihkan Kompor", "Membersihkan Wastafel", "Mengunci Pintu"
    },
    ["Rasa Es Krim"] = {
        "Cokelat", "Vanila", "Stroberi", "Mint Cokelat", "Cookies and Cream", "Butterscotch", "Karamel", "Kacang", "Almond", "Pistachio",
        "Hazelnut", "Tiramisu", "Matcha", "Taro", "Ubi Ungu", "Durian", "Mangga", "Nanas", "Kelapa", "Pandan",
        "Melon", "Semangka", "Leci", "Rambutan", "Alpukat", "Rocky Road", "Neapolitan", "Lemon", "Blueberry", "Raspberry",
        "Blackberry", "Ceri", "Persik", "Aprikot", "Bubblegum", "Permen Kapas", "Red Velvet", "Cheesecake", "Brownie", "KitKat",
        "Oreo", "Nutella", "Salted Caramel", "Lavender", "Mawar", "Melati", "Kopi", "Moka", "Teh Hijau", "Jeruk",
        "Pisang", "Anggur", "Markisa", "Jambu", "Sirsak", "Kacang Hijau", "Kacang Merah", "Gula Melaka", "Cokelat Putih", "Cokelat Hitam"
    },
    ["Hal Yang Menjijikan"] = {
        "Kotoran", "Tinja", "Feses", "Kotoran Manusia", "Kotoran Hewan", "Kotoran Kucing", "Kotoran Anjing", "Kotoran Burung", "Kotoran Cicak", "Kotoran Tikus",
        "Kotoran Kecoa", "Kotoran Lalat", "Kotoran Ayam", "Kotoran Sapi", "Urine", "Air Kencing", "Muntah", "Muntahan", "Dahak", "Lendir",
        "Ingus", "Upil", "Kotoran Hidung", "Kotoran Telinga", "Belek", "Kotoran Mata", "Air Liur", "Ludah", "Keringat", "Daki",
        "Kotoran Kuku", "Karang Gigi", "Plak Gigi", "Bau Mulut", "Bau Badan", "Bau Kaki", "Bau Ketiak", "Nanah", "Bisul", "Jerawat",
        "Komedo", "Darah", "Ketombe", "Kutu Rambut", "Kutu Busuk", "Tungau", "Cacing", "Cacing Tanah", "Cacing Pita", "Lintah",
        "Belatung", "Kecoa", "Lalat", "Lalat Hijau", "Tikus Got", "Kelabang", "Lipan", "Siput", "Bekicot", "Bangkai",
        "Daging Busuk", "Ikan Busuk", "Telur Busuk", "Susu Basi", "Nasi Basi", "Sayur Busuk", "Buah Busuk", "Roti Berjamur", "Makanan Basi", "Sampah",
        "Tempat Sampah", "Air Limbah", "Air Got", "Air Selokan", "Lumpur", "WC Mampet", "Toilet Kotor", "Popok Bekas", "Tisu Bekas", "Kaus Kaki Bau",
        "Sepatu Bau", "Kentut", "Sendawa", "Panu", "Kurap", "Kudis", "Luka Bernanah", "Bau Amis", "Bau Busuk", "Bau Bangkai"
    },
    ["Barang di Supermarket"] = {
        "Beras", "Minyak Goreng", "Gula Pasir", "Garam", "Tepung Terigu", "Mie Instan", "Telur", "Susu", "Roti Tawar", "Mentega",
        "Keju", "Saus Tomat", "Saus Sambal", "Kecap Manis", "Kecap Asin", "Kopi", "Teh", "Sirup", "Biskuit", "Keripik",
        "Cokelat", "Permen", "Es Krim", "Yogurt", "Sosis", "Nugget", "Daging Ayam", "Daging Sapi", "Ikan Segar", "Udang",
        "Sayuran", "Buah-Buahan", "Apel", "Pisang", "Jeruk", "Wortel", "Kentang", "Bawang Merah", "Bawang Putih", "Sabun Mandi",
        "Sampo", "Pasta Gigi", "Sikat Gigi", "Deterjen", "Pewangi Pakaian", "Sabun Cuci Piring", "Pembersih Lantai", "Tisu", "Popok Bayi", "Pembalut",
        "Deodoran", "Parfum", "Lotion", "Obat Nyamuk", "Baterai", "Lampu", "Sapu", "Pel", "Ember", "Keranjang Belanja",
        "Troli", "Meja Kasir", "Mesin Kasir", "Barcode", "Rak Barang", "Freezer", "Kulkas Minuman", "Air Mineral", "Minuman Soda", "Jus Kotak",
        "Sereal", "Oatmeal", "Selai", "Madu", "Kacang", "Bumbu Masak", "Kaldu Bubuk", "Merica", "Sarden Kaleng", "Kornet"
    },
    ["Benda di Kulkas"] = {
        "Air Dingin", "Es Batu", "Susu", "Telur", "Sayuran", "Buah-Buahan", "Daging", "Ikan", "Ayam", "Es Krim",
        "Mentega", "Keju", "Yogurt", "Saus Tomat", "Saus Sambal", "Mayones", "Selai", "Cokelat", "Puding", "Agar-Agar",
        "Kue", "Minuman Soda", "Jus Buah", "Sirup", "Air Mineral", "Tahu", "Tempe", "Sosis", "Nugget", "Bakso",
        "Apel", "Jeruk", "Anggur", "Stroberi", "Semangka", "Melon", "Mangga", "Pisang", "Wortel", "Tomat",
        "Mentimun", "Bayam", "Brokoli", "Kubis", "Selada", "Cabai", "Bawang", "Jahe", "Kunyit", "Lemon",
        "Jeruk Nipis", "Sisa Makanan", "Nasi", "Sup", "Sambal", "Acar", "Kimchi", "Madu", "Susu Kental Manis", "Krim",
        "Daging Giling", "Udang", "Cumi-Cumi", "Fillet Ikan", "Wadah Makanan", "Tupperware", "Botol Minum", "Cetakan Es", "Rak Telur", "Laci Sayur",
        "Lampu Kulkas", "Freezer", "Daging Beku", "Kentang Beku", "Kacang Polong Beku", "Yakult", "Teh Botol", "Kopi Dingin", "Obat Sirup", "Masker Wajah"
    },
    ["Benda di Mobil"] = {
        "Setir", "Jok Mobil", "Sabuk Pengaman", "Spion", "Kaca Spion", "Dashboard", "Speedometer", "Pedal Gas", "Pedal Rem", "Pedal Kopling",
        "Tuas Persneling", "Rem Tangan", "Klakson", "Wiper", "AC Mobil", "Radio", "Audio Mobil", "Layar GPS", "Kamera Mundur", "Dashcam",
        "Airbag", "Kaca Depan", "Jendela Mobil", "Pintu Mobil", "Pegangan Pintu", "Lampu Depan", "Lampu Rem", "Lampu Sein", "Ban", "Velg",
        "Ban Serep", "Dongkrak", "Kunci Roda", "Segitiga Pengaman", "Kotak P3K", "Tabung Pemadam", "Pengharum Mobil", "Tisu", "Tempat Sampah Mini", "Charger Mobil",
        "Kabel USB", "Holder HP", "Karpet Mobil", "Bagasi", "Kunci Mobil", "STNK", "SIM", "Kartu E-Toll", "Uang Koin", "Kacamata Hitam",
        "Payung", "Botol Minum", "Bantal Leher", "Selimut", "Sun Visor", "Laci Dashboard", "Cup Holder", "Sandaran Kepala", "Sandaran Tangan", "Mesin",
        "Aki", "Radiator", "Oli", "Tangki Bensin", "Knalpot", "Bumper", "Kap Mesin", "Antena", "Stiker", "Nomor Polisi"
    },
    ["Pujian"] = {
        "Cantik", "Ganteng", "Tampan", "Pintar", "Cerdas", "Hebat", "Keren", "Luar Biasa", "Baik Hati", "Ramah",
        "Sopan", "Rajin", "Kreatif", "Berbakat", "Jago", "Menawan", "Elegan", "Anggun", "Manis", "Imut",
        "Lucu", "Menyenangkan", "Asik", "Seru", "Bijaksana", "Dewasa", "Sabar", "Tulus", "Setia", "Jujur",
        "Pemberani", "Tangguh", "Kuat", "Mandiri", "Disiplin", "Rapi", "Bersih", "Wangi", "Modis", "Stylish",
        "Berprestasi", "Sukses", "Jenius", "Teliti", "Cekatan", "Gesit", "Ramah Tamah", "Murah Hati", "Dermawan", "Penyayang",
        "Perhatian", "Pengertian", "Inspiratif", "Memukau", "Menakjubkan", "Istimewa", "Sempurna", "Terbaik", "Juara", "Bintang",
        "Idola", "Panutan", "Berwibawa", "Karismatik", "Rendah Hati", "Pekerja Keras", "Bertanggung Jawab", "Dapat Diandalkan", "Suara Merdu", "Masakan Enak"
    },
    ["Rutinitas Sebelum Tidur"] = {
        "Sikat Gigi", "Cuci Muka", "Cuci Kaki", "Cuci Tangan", "Mandi", "Ganti Baju", "Pakai Piyama", "Skincare", "Pakai Pelembab", "Pakai Lip Balm",
        "Minum Air Putih", "Minum Susu Hangat", "Berdoa", "Membaca Buku", "Mendengarkan Musik", "Mendengarkan Podcast", "Menyetel Alarm", "Mengisi Daya HP", "Mematikan Lampu", "Menyalakan Lampu Tidur",
        "Menutup Gorden", "Mengunci Pintu", "Menyalakan AC", "Menyalakan Kipas Angin", "Merapikan Bantal", "Menarik Selimut", "Peregangan", "Meditasi", "Menulis Jurnal", "Mengecek HP",
        "Nonton YouTube", "Nonton Film", "Scroll TikTok", "Chatting", "Matikan TV", "Menyisir Rambut", "Mengikat Rambut", "Pakai Obat Nyamuk", "Menyalakan Diffuser", "Ke Toilet",
        "Buang Air Kecil", "Menguap", "Berbaring", "Memeluk Guling", "Memeluk Boneka", "Menutup Mata", "Berzikir", "Membaca Doa Tidur", "Mengatur Jadwal Besok", "Menyiapkan Baju Besok"
    },
    ["Makanan yang Dimakan Pakai Tangan"] = {
        "Burger", "Pizza", "Ayam Goreng", "Sate", "Kentang Goreng", "Sandwich", "Roti", "Donat", "Martabak", "Pisang Goreng",
        "Bakwan", "Tahu Isi", "Tempe Goreng", "Risol", "Pastel", "Lemper", "Onde-Onde", "Klepon", "Kue Cubit", "Nugget",
        "Hot Dog", "Taco", "Kebab", "Burrito", "Sushi", "Onigiri", "Kerupuk", "Keripik", "Popcorn", "Kacang",
        "Biskuit", "Wafer", "Cokelat", "Permen", "Apel", "Pisang", "Anggur", "Stroberi", "Jeruk", "Semangka",
        "Nasi Padang", "Nasi Uduk", "Pecel Lele", "Ayam Geprek", "Ayam Bakar", "Ikan Bakar", "Kepiting", "Udang Goreng", "Cumi Goreng", "Singkong Goreng",
        "Ubi Goreng", "Cireng", "Cilok", "Batagor", "Siomay", "Lumpia", "Kue Bolu", "Croissant", "Wafel", "Churros",
        "Paha Ayam", "Sayap Ayam", "Jagung Bakar", "Jagung Rebus", "Telur Rebus", "Bakpao", "Roti Bakar", "Kue Lapis", "Dadar Gulung", "Mochi"
    },
    ["Makanan asin"] = {
        "Ikan Asin", "Telur Asin", "Keripik Kentang", "Kacang Asin", "Kerupuk", "Keju", "Popcorn Asin", "Pretzel", "Kentang Goreng", "Bakso",
        "Mie Instan", "Sosis", "Nugget", "Abon", "Dendeng", "Teri Kacang", "Sambal Terasi", "Keripik Singkong", "Makaroni Asin", "Kuaci",
        "Biskuit Asin", "Crackers", "Mentega Asin", "Cumi Asin", "Udang Rebon", "Ebi", "Kornet", "Sarden", "Ham", "Bacon",
        "Pepperoni", "Salami", "Acar", "Zaitun", "Edamame", "Kacang Polong", "Keripik Jagung", "Nachos", "Kacang Atom", "Kacang Sukro",
        "Rempeyek", "Emping", "Rengginang", "Telur Dadar", "Tahu Goreng", "Tempe Goreng", "Ayam Goreng", "Ikan Goreng", "Sup", "Kaldu",
        "Kecap Asin", "Garam", "Rumput Laut Kering", "Nori", "Takoyaki", "Okonomiyaki", "Pizza", "Burger", "Hot Dog", "Keripik Bayam",
        "Keripik Tempe", "Basreng", "Cimol", "Tahu Bulat", "Otak-Otak", "Pempek", "Siomay", "Batagor", "Mie Ayam", "Nasi Goreng"
    },
    ["Olahraga dan Latihan"] = {
        "Sepak Bola", "Basket", "Voli", "Bulu Tangkis", "Tenis", "Renang", "Lari", "Jogging", "Bersepeda", "Push Up",
        "Sit Up", "Plank", "Squat", "Pull Up", "Angkat Beban", "Yoga", "Pilates", "Senam", "Zumba", "Aerobik",
        "Lompat Tali", "Tinju", "Muay Thai", "Karate", "Taekwondo", "Judo", "Pencak Silat", "Gulat", "Anggar", "Panahan",
        "Golf", "Tenis Meja", "Futsal", "Maraton", "Sprint", "Lari Estafet", "Lompat Jauh", "Lompat Tinggi", "Panjat Tebing", "Mendaki Gunung",
        "Skateboard", "Selancar", "Ski", "Dayung", "Kano", "Berkuda", "Gym", "Fitness", "Cardio", "HIIT",
        "CrossFit", "Calisthenics", "Peregangan", "Pemanasan", "Pendinginan", "Jalan Cepat", "Lari Treadmill", "Sepeda Statis", "Lunges", "Burpees",
        "Jumping Jacks", "Mountain Climbers", "Bench Press", "Deadlift", "Binaraga", "Hoki", "Rugbi", "Bisbol", "Kriket", "Boling"
    },
    ["Kebiasaan Buruk"] = {
        "Begadang", "Merokok", "Menggigit Kuku", "Terlambat", "Menunda Pekerjaan", "Malas", "Berbohong", "Mengupil", "Meludah Sembarangan", "Membuang Sampah Sembarangan",
        "Main HP Terus", "Lupa Waktu", "Makan Berlebihan", "Jarang Mandi", "Jarang Sikat Gigi", "Tidak Sarapan", "Jarang Minum Air", "Kurang Tidur", "Makan Junk Food", "Minum Soda Terus",
        "Membungkuk", "Menggoyangkan Kaki", "Menyela Pembicaraan", "Berbicara Kasar", "Berkata Kasar", "Marah-Marah", "Mengeluh", "Bergosip", "Iri Hati", "Sombong",
        "Boros", "Menyontek", "Mencuri", "Tidur Larut Malam", "Bangun Siang", "Makan Tengah Malam", "Tidak Olahraga", "Mager", "Lupa Cuci Tangan", "Menggaruk Kepala",
        "Membunyikan Jari", "Menonton TV Terlalu Dekat", "Main Game Sampai Pagi", "Lupa Matikan Lampu", "Lupa Kunci Pintu", "Menaruh Barang Sembarangan", "Berantakan", "Tidak Rapih", "Pesimis", "Overthinking",
        "Cemas Berlebihan", "Panikan", "Plin-Plan", "Egois", "Keras Kepala", "Tidak Sabaran", "Ngebut di Jalan", "Tidak Pakai Helm", "Tidak Pakai Sabuk Pengaman", "Main HP Saat Berkendara"
    },
    ["Makanan Cepat Saji dan Jajanan"] = {
        "Burger", "Pizza", "Kentang Goreng", "Ayam Goreng", "Hot Dog", "Nugget", "Kebab", "Taco", "Burrito", "Sandwich",
        "Onion Rings", "Sosis Bakar", "Bakso", "Cilok", "Cireng", "Cimol", "Seblak", "Batagor", "Siomay", "Martabak",
        "Terang Bulan", "Gorengan", "Pisang Goreng", "Tahu Bulat", "Tahu Gejrot", "Pempek", "Mie Ayam", "Kue Cubit", "Telur Gulung", "Sempol",
        "Takoyaki", "Okonomiyaki", "Corndog", "Topokki", "Churros", "Donat", "Es Krim", "Boba", "Popcorn", "Keripik",
        "Basreng", "Makaroni", "Lumpia", "Risol", "Pastel", "Roti Bakar", "Kue Pukis", "Kue Pancong", "Serabi", "Es Doger",
        "Es Cendol", "Es Kepal", "Ayam Geprek", "Mie Gacoan", "Nasi Goreng", "Kwetiau", "Sate", "Otak-Otak", "Cakwe", "Odading",
        "Kue Leker", "Crepes", "Wafel", "Milkshake", "Soda", "Sayap Ayam", "Fish and Chips", "Nachos", "Quesadilla", "Dim Sum"
    },
    ["Makanan Renyah"] = {
        "Kerupuk", "Keripik Kentang", "Keripik Singkong", "Keripik Pisang", "Keripik Tempe", "Ayam Goreng", "Kentang Goreng", "Gorengan", "Bakwan", "Rempeyek",
        "Emping", "Rengginang", "Biskuit", "Wafer", "Kue Kering", "Nugget", "Onion Rings", "Popcorn", "Kacang Goreng", "Kacang Atom",
        "Kacang Almond", "Kacang Mete", "Nachos", "Tortilla Chips", "Pretzel", "Croissant", "Churros", "Wafel", "Roti Panggang", "Sereal",
        "Granola", "Apel", "Wortel", "Mentimun", "Selada", "Paprika", "Tahu Crispy", "Jamur Crispy", "Kulit Ayam Crispy", "Cumi Goreng Tepung",
        "Udang Tempura", "Tempura", "Lumpia", "Pastel", "Risol", "Pangsit Goreng", "Makaroni Goreng", "Basreng", "Cireng", "Tahu Walik",
        "Kastengel", "Lidah Kucing", "Pie", "Tart", "Cracker", "Oreo", "Pringles", "Chiki", "Teri Goreng", "Ikan Goreng Kering"
    },
    ["Makanan yang Dimakan Pakai Sendok"] = {
        "Sup", "Bubur", "Bubur Ayam", "Soto", "Soto Ayam", "Rawon", "Bakso", "Nasi Goreng", "Nasi Putih", "Nasi Kuning",
        "Nasi Uduk", "Capcay", "Opor Ayam", "Semur", "Kari", "Gulai", "Rendang", "Gudeg", "Lontong Sayur", "Es Krim",
        "Puding", "Yogurt", "Sereal", "Oatmeal", "Es Campur", "Es Buah", "Es Teler", "Es Doger", "Kolak", "Bubur Kacang Hijau",
        "Bubur Sumsum", "Cendol", "Sup Ayam", "Sup Jagung", "Sup Krim", "Tom Yam", "Sayur Asem", "Sayur Lodeh", "Sayur Bening", "Sop Buntut",
        "Sop Iga", "Coto Makassar", "Papeda", "Mousse", "Tiramisu", "Custard", "Gelato", "Sorbet", "Agar-Agar", "Jelly",
        "Nasi Campur", "Nasi Padang", "Nasi Lemak", "Nasi Biryani", "Risotto", "Paella", "Salad", "Makaroni", "Lasagna", "Kentang Tumbuk"
    },
    ["Hewan Berbulu"] = {
        "Kucing", "Anjing", "Kelinci", "Beruang", "Singa", "Harimau", "Serigala", "Rubah", "Domba", "Alpaka",
        "Llama", "Panda", "Koala", "Hamster", "Marmut", "Tupai", "Bajing", "Rakun", "Musang", "Berang-Berang",
        "Monyet", "Gorila", "Orangutan", "Simpanse", "Kuda", "Sapi", "Kambing", "Rusa", "Jerapah", "Zebra",
        "Cheetah", "Macan Tutul", "Jaguar", "Beruang Kutub", "Beruang Madu", "Panda Merah", "Chinchilla", "Kapibara", "Tikus", "Landak",
        "Kelelawar", "Anjing Laut", "Singa Laut", "Burung", "Ayam", "Bebek", "Angsa", "Merpati", "Elang", "Burung Hantu",
        "Penguin", "Merak", "Flamingo", "Kakatua", "Beo", "Kenari", "Ulat Bulu", "Lebah", "Laba-Laba", "Tarantula",
        "Kukang", "Lemur", "Babun", "Hyena", "Coyote", "Bison", "Kerbau", "Unta", "Keledai", "Babi"
    },
    ["Hewan Pemakan Daging"] = {
        "Singa", "Harimau", "Serigala", "Buaya", "Hiu", "Elang", "Ular", "Cheetah", "Macan Tutul", "Jaguar",
        "Beruang Kutub", "Hyena", "Rubah", "Komodo", "Piranha", "Paus Pembunuh", "Orca", "Burung Hantu", "Aligator", "Biawak",
        "Kucing", "Anjing", "Lumba-Lumba", "Paus", "Gurita", "Cumi-Cumi", "Kepiting", "Lobster", "Katak", "Kodok",
        "Cicak", "Tokek", "Bunglon", "Laba-Laba", "Kalajengking", "Belalang Sembah", "Capung", "Nyamuk", "Lintah", "Vampir",
        "Hiu Putih", "Hiu Martil", "Ikan Barakuda", "Ikan Tuna", "Ikan Salmon", "Ikan Lele", "Ikan Gabus", "Ikan Toman", "Belut", "Belut Moray",
        "Singa Laut", "Anjing Laut", "Walrus", "Penguin", "Pelikan", "Bangau", "Camar", "Rajawali", "Alap-Alap", "Burung Hering",
        "Serigala Abu-Abu", "Coyote", "Jackal", "Puma", "Lynx", "Musang", "Berang-Berang", "Ferret", "Trenggiling", "Trex"
    },
    ["Hewan Pemakan Tumbuhan"] = {
        "Sapi", "Kambing", "Domba", "Kuda", "Kelinci", "Gajah", "Jerapah", "Zebra", "Rusa", "Kerbau",
        "Kuda Nil", "Badak", "Unta", "Kanguru", "Koala", "Panda", "Alpaka", "Llama", "Keledai", "Bison",
        "Banteng", "Antelop", "Gazelle", "Kijang", "Kancil", "Marmut", "Hamster", "Kapibara", "Berang-Berang", "Tupai",
        "Iguana", "Kura-Kura", "Penyu Hijau", "Siput", "Keong", "Ulat", "Belalang", "Jangkrik", "Kupu-Kupu", "Lebah",
        "Gorila", "Orangutan", "Dugong", "Manatee", "Ikan Gurame", "Ikan Nila", "Ikan Mas", "Ikan Bandeng", "Ikan Baronang", "Tapir",
        "Okapi", "Rusa Kutub", "Moose", "Elk", "Wombat", "Wallaby", "Quokka", "Chinchilla", "Landak", "Kukang",
        "Burung Beo", "Burung Nuri", "Burung Kenari", "Burung Pipit", "Burung Merpati", "Angsa", "Bebek", "Ayam", "Kalkun", "Burung Unta"
    },
    ["Hewan yang Hidup di Tempat Dingin"] = {
        "Penguin", "Beruang Kutub", "Anjing Laut", "Singa Laut", "Walrus", "Rubah Arktik", "Kelinci Arktik", "Serigala Arktik", "Rusa Kutub", "Karibu",
        "Paus Beluga", "Narwhal", "Paus Pembunuh", "Orca", "Paus Kepala Busur", "Burung Hantu Salju", "Albatros", "Puffin", "Anjing Husky", "Anjing Malamute",
        "Macan Tutul Salju", "Kambing Gunung", "Yak", "Lemming", "Musk Ox", "Elang Botak", "Moose", "Beruang Grizzly", "Lynx", "Wolverine",
        "Ikan Salmon", "Ikan Kod", "Kepiting Raja", "Udang Krill", "Gajah Laut", "Anjing Laut Macan Tutul", "Burung Camar", "Angsa Salju", "Tupai Arktik", "Bison"
    },
    ["Cara Bergerak"] = {
        "Berjalan", "Berlari", "Melompat", "Merangkak", "Berenang", "Terbang", "Meluncur", "Berguling", "Menari", "Melangkah",
        "Berjingkat", "Berlari Cepat", "Jogging", "Mendaki", "Memanjat", "Menyelam", "Mengapung", "Melesat", "Menyelinap", "Merayap",
        "Melata", "Menggeliat", "Berputar", "Berayun", "Mendorong", "Menarik", "Menggeser", "Beringsut", "Terjun", "Jatuh",
        "Meloncat", "Berjingkrak", "Berbaris", "Mundur", "Maju", "Belok", "Menghindar", "Menunduk", "Merunduk", "Tiarap",
        "Berdiri", "Duduk", "Berbaring", "Salto", "Jungkir Balik", "Bersepeda", "Berkendara", "Berlayar", "Mendayung", "Berselancar",
        "Berseluncur", "Berdansa", "Menggelinding", "Terbang Melayang", "Berjalan Santai", "Berjalan Cepat", "Melompat-Lompat", "Pincang", "Tersandung", "Terpeleset"
    },
    ["Permainan Roblox"] = {
        "Blox Fruits", "Brookhaven", "Adopt Me", "Tower of Hell", "Jailbreak", "Doors", "Arsenal", "Piggy", "Royale High", "MeepCity",
        "Murder Mystery 2", "Bee Swarm Simulator", "Natural Disaster Survival", "Build A Boat For Treasure", "Pet Simulator 99", "Anime Defenders", "Dress to Impress", "Work at a Pizza Place", "Survive the Killer", "BedWars",
        "Evade", "Fisch", "Rivals", "Blade Ball", "King Legacy", "Mic Up", "Obby Creator", "Escape Room", "Deepwoken", "Arcane Odyssey",
        "Fruit Battlegrounds", "Sols RNG", "Funky Friday", "Islands", "Lumber Tycoon 2", "Mining Simulator", "Ninja Legends", "Ghost Simulator", "Shindo Life", "Demonfall",
        "Ro-Ghoul", "All Star Tower Defense", "Tower Defense Simulator", "The Mimic", "Apeirophobia", "3008", "Breaking Point", "Da Hood", "Criminality", "Phantom Forces",
        "Zombie Attack", "Tower Battles", "Entry Point", "The Strongest Battlegrounds", "Flood Escape 2", "Catalog Avatar Creator", "Welcome to Bloxburg", "Pet Simulator X", "Toilet Tower Defense", "Dandy's World",
        "Jujutsu Shenanigans", "Counter Blox", "Theme Park Tycoon 2", "Restaurant Tycoon 2", "Vehicle Simulator", "Driving Empire", "Greenville", "Car Dealership Tycoon", "Mad City", "Prison Life",
        "Flee the Facility", "Rainbow Friends", "Anime Adventures", "Anime Vanguards", "Grand Piece Online", "Your Bizarre Adventure", "Slap Battles", "Combat Warriors", "Livetopia", "Berry Avenue",
        "Epic Minigames", "Speed Run 4", "Loomian Legacy", "Creatures of Sonaria", "Dragon Adventures", "Hide and Seek Extreme", "KAT", "Malam Sama Ayam", "Malam Sama Nenek", "Sebutkan Semua Nama"
    },
    ["Hal yang Bikin Nangis"] = {
        "Mengiris Bawang", "Putus Cinta", "Kehilangan Orang Tercinta", "Film Sedih", "Lagu Sedih", "Ditinggal Pergi", "Kecewa", "Sakit Hati", "Gagal Ujian", "Nilai Jelek",
        "Dimarahi Orang Tua", "Dimarahi Guru", "Jatuh", "Terluka", "Sakit Gigi", "Sakit Perut", "Kena Cabai", "Kelilipan", "Asap", "Gas Air Mata",
        "Kangen Rumah", "Kesepian", "Dibully", "Dikhianati", "Dibohongi", "Kehilangan Uang", "HP Rusak", "HP Hilang", "Hewan Peliharaan Mati", "Perpisahan",
        "Wisuda", "Pernikahan", "Terharu", "Bahagia", "Tertawa Terbahak-Bahak", "Menguap", "Kalah Pertandingan", "Gagal", "Stres", "Depresi",
        "Takut", "Mimpi Buruk", "Kejepit Pintu", "Kelingking Terantuk Meja", "Digigit Semut", "Disengat Lebah", "Suntikan", "Potong Bawang Merah", "Kena Sambal", "Ingat Masa Lalu"
    },
    ["Hal yang Bisa Dilakukan di HP"] = {
        "Telepon", "Chatting", "Main Game", "Nonton YouTube", "Scroll TikTok", "Main Instagram", "Buka WhatsApp", "Foto", "Rekam Video", "Dengar Musik",
        "Browsing", "Belanja Online", "Pesan Makanan", "Pesan Ojek", "Transfer Uang", "Baca Berita", "Baca Komik", "Baca Novel", "Nonton Film", "Nonton Anime",
        "Edit Foto", "Edit Video", "Setel Alarm", "Hitung Kalkulator", "Cek Peta", "Navigasi GPS", "Cek Cuaca", "Kirim Email", "Belajar Online", "Meeting Online",
        "Zoom", "Main Roblox", "Main Mobile Legends", "Main Free Fire", "Main PUBG", "Main Minecraft", "Buka Google", "Main Facebook", "Main Twitter", "Dengar Podcast",
        "Catat Catatan", "Lihat Kalender", "Scan QR Code", "Bayar Tagihan", "Top Up Game", "Video Call", "Selfie", "Main Discord", "Buka Telegram", "Cek Jam"
    },
    ["Hal yang Lucu"] = {
        "Badut", "Lawakan", "Meme", "Video Lucu", "Stand Up Comedy", "Kartun", "Kucing Lucu", "Anjing Lucu", "Bayi Tertawa", "Kejadian Konyol",
        "Plesetan", "Teka-Teki Lucu", "Cerita Lucu", "Wajah Lucu", "Geli", "Tikus", "Monyet", "Lelucon", "Prank", "Komedi",
        "Film Komedi", "Acara Komedi", "Teman Konyol", "Salah Tingkah", "Kepleset", "Jatuh Konyol", "Suara Lucu", "Tawa", "Ketawa", "Komik Lucu",
        "Stiker Lucu", "Emoji", "Parodi", "Sulap Gagal", "Tingkah Hewan", "Anak Kecil", "Panda", "Penguin", "SpongeBob", "Tom and Jerry",
        "Mr. Bean", "Upin dan Ipin", "Shin-chan", "Minions", "Doraemon", "Warkop DKI", "Pantun Jenaka", "Candaan", "Humor", "Banyolan"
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