-- Улучшенный скрипт дублирования для Grow a Garden.
-- Поддерживает несколько серверных событий и методов вызова.
-- Требуется инжектор Arceus X (Xeno) или Delta.
-- Перед запуском экипируйте предмет, который нужно дублировать.

-- ================== КОНФИГУРАЦИЯ ==================

local CONFIG = {
    -- Имя предмета для дублирования (пэт, семя, фрукт).
    itemName = "BunnyPet",

    -- Количество попыток. Сервер может ограничивать частоту.
    attempts = 5000,

    -- Базовая задержка между запросами в секундах.
    baseDelay = 0.015,

    -- Случайная добавка к задержке в миллисекундах (0..jitterMs).
    jitterMs = 8,

    -- Метод: "auto", "seed", "duplicate".
    method = "auto",

    -- Останавливаться при первой ошибке выполнения.
    stopOnFirstError = false,

    -- Печатать прогресс каждые N попыток.
    progressEvery = 100,
}

-- Если нужно выполнить внешний скрипт по ссылке, вставьте ссылку сюда.
-- При непустом значении встроенный дублирующий цикл не запускается.
local EXTERNAL_URL = ""

-- ================== ЗАГРУЗКА ВНЕШНЕГО СКРИПТА ==================

if EXTERNAL_URL ~= "" then
    local ok, source = pcall(function()
        return game:HttpGet(EXTERNAL_URL)
    end)

    if not ok or not source then
        warn("Не удалось загрузить внешний скрипт: " .. tostring(source))
        return
    end

    local loader = loadstring or load
    if not loader then
        warn("loadstring/load недоступен.")
        return
    end

    local chunk, compileErr = loader(source)
    if not chunk then
        warn("Ошибка компиляции внешнего скрипта: " .. tostring(compileErr))
        return
    end

    local runOk, runErr = pcall(chunk)
    if not runOk then
        warn("Ошибка выполнения внешнего скрипта: " .. tostring(runErr))
    end

    return
end

-- ================== ПОИСК УДАЛЁННЫХ СОБЫТИЙ ==================

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function findChildPath(root, names, timeout)
    local current = root
    for _, name in ipairs(names) do
        if not current then
            return nil
        end

        local child = current:FindFirstChild(name)
        if not child and timeout and timeout > 0 then
            child = current:WaitForChild(name, timeout)
        end

        if not child then
            return nil
        end

        current = child
    end
    return current
end

local function getSeedRemote()
    return findChildPath(ReplicatedStorage, { "GameEvents", "SeedPackGiverEvent" }, 3)
end

local function getDuplicateRemote()
    local paths = {
        { "DuplicateItem" },
        { "GameEvents", "DuplicateItem" },
        { "GameEvents", "DupeItem" },
        { "Remotes", "DuplicateItem" },
        { "SharedModules", "Packet", "RemoteEvent" },
    }

    for _, path in ipairs(paths) do
        local remote = findChildPath(ReplicatedStorage, path, 0)
        if remote and (remote:IsA("RemoteEvent") or remote:IsA("RemoteFunction")) then
            return remote
        end
    end

    return nil
end

-- ================== ФУНКЦИИ ВЫЗОВА ==================

local function callRemote(remote, action, itemName)
    if not remote then
        return false, "remote отсутствует"
    end

    local ok, err = pcall(function()
        if remote:IsA("RemoteEvent") then
            if action == "seed" then
                remote:FireServer("SubmitHeldPlant")
            else
                remote:FireServer("DuplicateItem", itemName)
                remote:FireServer("DupeItem", itemName)
            end
        elseif remote:IsA("RemoteFunction") then
            if action == "seed" then
                remote:InvokeServer("SubmitHeldPlant")
            else
                remote:InvokeServer("DuplicateItem", itemName)
                remote:InvokeServer("DupeItem", itemName)
            end
        else
            error("объект не RemoteEvent и не RemoteFunction")
        end
    end)

    return ok, err
end

-- ================== ОСНОВНОЙ ЦИКЛ ==================

local seedRemote = getSeedRemote()
local duplicateRemote = getDuplicateRemote()

local useSeed = false
local useDuplicate = false

if CONFIG.method == "seed" then
    useSeed = seedRemote ~= nil
elseif CONFIG.method == "duplicate" then
    useDuplicate = duplicateRemote ~= nil
else
    useSeed = seedRemote ~= nil
    useDuplicate = duplicateRemote ~= nil
end

if not useSeed and not useDuplicate then
    warn("Не найдено ни SeedPackGiverEvent, ни DuplicateItem. Проверьте структуру ReplicatedStorage.")
    return
end

print(string.format(
    "Старт: предмет=%s, попыток=%d, seed=%s, duplicate=%s",
    CONFIG.itemName,
    CONFIG.attempts,
    tostring(useSeed),
    tostring(useDuplicate)
))

local successCount = 0
local failCount = 0

for i = 1, CONFIG.attempts do
    local action
    local remote

    if useSeed and (not useDuplicate or math.random(1, 2) == 1) then
        action = "seed"
        remote = seedRemote
    else
        action = "duplicate"
        remote = duplicateRemote
    end

    local ok, err = callRemote(remote, action, CONFIG.itemName)

    if ok then
        successCount = successCount + 1
    else
        failCount = failCount + 1
        if CONFIG.stopOnFirstError then
            warn("Остановка по ошибке: " .. tostring(err))
            break
        end
    end

    if i % CONFIG.progressEvery == 0 then
        print(string.format(
            "Прогресс: %d/%d, успех=%d, ошибок=%d",
            i,
            CONFIG.attempts,
            successCount,
            failCount
        ))
    end

    local jitter = 0
    if CONFIG.jitterMs > 0 then
        jitter = math.random(0, CONFIG.jitterMs) / 1000
    end

    task.wait(CONFIG.baseDelay + jitter)
end

print(string.format(
    "Готово: попыток=%d, успех=%d, ошибок=%d, предмет=%s",
    CONFIG.attempts,
    successCount,
    failCount,
    CONFIG.itemName
))