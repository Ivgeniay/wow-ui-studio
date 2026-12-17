function WoWUIStudio.InitStorage()
    local db = WoWUIStudioDB
    if type(db) ~= "table" or db.schemaVersion ~= 1 then
        db = { schemaVersion = 1 }
    end
    if type(db.x) ~= "number" then db.x = 0 end
    if type(db.y) ~= "number" then db.y = 200 end
    if type(db.size) ~= "number" or db.size <= 0 then db.size = 64 end
    WoWUIStudioDB = db
end
