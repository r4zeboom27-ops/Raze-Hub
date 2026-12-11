-- Расширенный скрипт дублирования для Grow a Garden.
-- Поддерживает дублирование пэтов, семян и фруктов.
-- Требуется инжектор (Delta, Krnl, Xeno и др.).
-- ВНИМАНИЕ: сервер может отклонять запросы при слишком высокой частоте.

local replicatedStorage = game:GetService("ReplicatedStorage")
local players = game:GetService("Players")

-- Целевой предмет для дублирования (замените на нужный).
-- Примеры: "BunnyPet", "CarrotSeed", "TomatoSeed", "DragonFruit".
local itemToDupe = "BunnyPet"

-- Количество попыток дублирования.
local duplicateCount = 50

-- Базовая задержка между запросами (сек).
-- Слишком маленькая задержка приводит к отмене запросов сервером.
local baseDelay = 0.1

-- Функция для получения удалённого события дублирования.
-- В разных версиях игры путь может отличаться.
local function getDupeRemote()
    -- Попытка 1: стандартный путь через ReplicatedStorage.
    local remote = replicatedStorage:FindFirstChild("DuplicateItem")
    if remote then
        return remote
    end

    -- Попытка 2: через папку GameEvents.
    local gameEvents = replicatedStorage:FindFirstChild("GameEvents")
    if gameEvents then
        local remoteInEvents = gameEvents:FindFirstChild("DuplicateItem")
        if remoteInEvents then
            return remoteInEvents
        end
    end

    -- Попытка 3: через SharedModules (для некоторых сборок).
    local sharedModules = replicatedStorage:FindFirstChild("SharedModules")
    if sharedModules then
        local packet = sharedModules:FindFirstChild("Packet")
        if packet then
            local remoteInPacket = packet:FindFirstChild("RemoteEvent")
            if remoteInPacket then
                return remoteInPacket
            end
        end
    end

    return nil
end

-- Основная функция дублирования.
local function dupeItem(name)
    local remote = getDupeRemote()

    if not remote then
        warn("Не удалось найти удалённое событие DuplicateItem. Проверьте структуру ReplicatedStorage.")
        return
    end

    -- Определяем, является ли remote RemoteEvent или RemoteFunction.
    local isRemoteEvent = remote:IsA("RemoteEvent")
    local isRemoteFunction = remote:IsA("RemoteFunction")

    if not isRemoteEvent and not isRemoteFunction then
        warn("Найденный объект не является RemoteEvent или RemoteFunction.")
        return
    end

    print(string.format("Начало дублирования: %s, попыток: %d", name, duplicateCount))

    for i = 1, duplicateCount do
        -- Добавляем случайную вариацию задержки для снижения вероятности обнаружения.
        local jitter = math.random(80, 120) / 1000 -- от 0.08 до 0.12 сек.
        local delay = baseDelay + jitter

        -- Отправка запроса в зависимости от типа remote.
        local success, err = pcall(function()
            if isRemoteEvent then
                remote:FireServer("DuplicateItem", name)
            elseif isRemoteFunction then
                remote:InvokeServer("DuplicateItem", name)
            end
        end)

        if not success then
            warn(string.format("Ошибка при попытке %d: %s", i, tostring(err)))
        end

        -- Ожидание перед следующей попыткой.
        task.wait(delay)
    end

    print(string.format("Дублирование завершено. Предмет: %s", name))
end

-- Запуск.
dupeItem(itemToDupe)