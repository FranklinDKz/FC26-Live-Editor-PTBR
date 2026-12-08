-- Banco de dados simulado: usa table.lua e field.lua REAIS do Live Editor sobre uma memoria falsa.
local LIVE, REPO, TMP = ARG_LIVE, ARG_REPO, ARG_TMP
package.path = REPO .. "/lua/libs/v2/?.lua;" .. LIVE .. "/lua/libs/v2/?.lua"

local mem = {}
function ReadBytes(a, n) local r = {} for i = 1, n do r[i] = mem[a + i - 1] or 0 end return r end
function WriteBytes(a, b) for i, v in ipairs(b) do mem[a + i - 1] = v end end
function ReadQword(a) local v = 0 for i = 7, 0, -1 do v = (v << 8) | (mem[a + i] or 0) end return v end
function WriteQword(a, v) for i = 0, 7 do mem[a + i] = (v >> (8 * i)) & 255 end end
function ReadString(a) local r = {} while (mem[a] or 0) ~= 0 do r[#r + 1] = string.char(mem[a]) a = a + 1 end return table.concat(r) end
function WriteString(a, s) for i = 1, #s do mem[a + i - 1] = s:byte(i) end end
function Log() end
MENSAGENS = {}
function MessageBox(t, m) MENSAGENS[#MENSAGENS + 1] = { t, m } end
function ultima() return MENSAGENS[#MENSAGENS] end

local TABLE, FIELD = require 'imports/t3db/table', require 'imports/t3db/field'
LE_VERSION = "teste"
local tabelas, base = {}, 4096
function criar(nome, campos, linhas, cap)
    local t, bit = TABLE:new(), 0
    t.name, t.fields, t.ordem = nome, {}, campos
    for _, c in ipairs(campos) do
        local f = FIELD:new()
        f.name, f.type = c[1], c[2]
        if f.type == 0 then bit = (bit + 7) // 8 * 8 end
        f.offset, f.startbit = bit // 8, bit % 8
        f.fld_desc = { depth = c[3], min = c[4] or 0 }
        bit = bit + c[3]
        t.fields[c[1]] = f
    end
    t.record_size = (bit + 7) // 8 + 1
    t.first_record, base = base, base + t.record_size * (cap or 200) + 64
    t.written_records, t.last_record_idx = 0, -1
    tabelas[nome] = t
    for _, l in ipairs(linhas) do inserir(nome, l) end
end
function inserir(nome, l)
    local t = tabelas[nome]
    local a = t.first_record + t.record_size * t.written_records
    t.written_records = t.written_records + 1
    t.last_record_idx = t.written_records - 1
    for k, v in pairs(l) do t.fields[k]:SetValue(a, v) end
    return a
end
local function achar(nome, chave, id)
    local t = tabelas[nome]
    if t.written_records == 0 then return t end
    local r = t:GetFirstRecord()
    while r > 0 do if t:GetRecordFieldValue(r, chave) == id then return t, r end r = t:GetNextValidRecord() end
    return t
end
function get(n, k, id, c) local t, r = achar(n, k, id) return r and t:GetRecordFieldValue(r, c) end
function set(n, k, id, c, v) local t, r = achar(n, k, id) assert(r) t:SetRecordFieldValue(r, c, v) end
function apagar(addr, n) local a = addr + tabelas[n].record_size - 1 mem[a] = (mem[a] or 0) | 128 end
LE = { db = { GetTable = function(_, n) return tabelas[n] end } }

function GetDBTableRows(n)
    local t, r = tabelas[n], {}
    if t.written_records == 0 then return r end
    local a = t:GetFirstRecord()
    while a > 0 do
        local row = {}
        for c in pairs(t.fields) do row[c] = { value = tostring(t:GetRecordFieldValue(a, c)), addr = a } end
        r[#r + 1] = row
        a = t:GetNextValidRecord()
    end
    return r
end
function DeleteDBTableRow(n, row) apagar(row.playerid.addr, n) return true end
function InsertDBTableRow(n, d) d.playerid = tonumber(d.playerid) return { addr = tostring(inserir(n, d)) } end
CARREIRA, UID, PLANO, EMPRESTADO, PRESIGNED, ORC = true, "abc123", {}, {}, {}, 5000000
function IsInCM() return CARREIRA end
function GetSaveUID() return UID end
function PlayerExists(id) return get("players", "playerid", id, "playerid") ~= nil end
function PlayerHasDevelopementPlan(id) return PLANO[id] ~= nil end
function PlayerSetValueInDevelopementPlan(id, c, v) PLANO[id][c] = v end
function IsPlayerLoanedOut(id) return EMPRESTADO[id] ~= nil end
function IsPlayerPresigned(id) return PRESIGNED[id] == true end
function TerminateLoan(id) set("teamplayerlinks", "chave", id, "teamid", EMPRESTADO[id]) EMPRESTADO[id] = nil end
function GetPlayerName(id) return "Jogador " .. id end
function GetTeamName(id) return "Time " .. id end
TRANSF = {}
function TransferPlayer(id, para, valor, sal, meses, de)
    assert(get("teamplayerlinks", "chave", id, "teamid") == de)
    set("teamplayerlinks", "chave", id, "teamid", para)
    TRANSF[#TRANSF + 1] = { id = id, sal = sal, meses = meses }
end
function GetUserTransferBudget() return ORC end
function SetUserTransferBudget(v) ORC = v end
FORMA = {}
for _, n in ipairs { "Form", "Sharpness", "Morale", "Fitness" } do
    _G["SetPlayer" .. n] = function(id, v) FORMA[id] = FORMA[id] or {} FORMA[id][n] = v end
end

local B = require 'imports/ptbr/backup'
B.PASTA = TMP .. "\\"
GetCurrentDate = function() local d = DATE:new() d.day, d.month, d.year = 8, 12, 2026 return d end

-- Mundo: times 10, 20 e 30 sao clubes; 900 e selecao
criar("players", { { "playerid", 3, 20 }, { "overallrating", 3, 7 }, { "finishing", 3, 7, 1 }, { "potential", 3, 7 },
    { "trait1", 3, 32 }, { "icontrait1", 3, 32 }, { "skillmoves", 3, 3 }, { "modifier", 3, 5, -10 }, { "birthdate", 3, 20 },
    { "nationality", 3, 10 }, { "firstnameid", 3, 16 }, { "lastnameid", 3, 16 }, { "headassetid", 3, 20 },
    { "contractvaliduntil", 3, 12 }, { "preferredposition1", 3, 6, -1 }, { "curva", 4, 32 } }, {})
criar("teamplayerlinks", { { "chave", 3, 20 }, { "playerid", 3, 20 }, { "teamid", 3, 20 } }, {}, 400)
for i = 1, 90 do
    inserir("players", { playerid = i, overallrating = 50 + i % 40, finishing = 30 + i % 50, potential = 90, trait1 = 0x80000001 + i,
        skillmoves = 3, modifier = -2, birthdate = 150000 + i, nationality = 54, firstnameid = i, lastnameid = i, headassetid = i,
        contractvaliduntil = 2028, preferredposition1 = i % 28, icontrait1 = 0 })
    inserir("teamplayerlinks", { chave = i, playerid = i, teamid = ({ 10, 20, 30 })[(i - 1) % 3 + 1] })
end
tabelas.players.fields.curva:SetInt(tabelas.players:GetFirstRecord(), 0xBF800000) -- -1.0
inserir("teamplayerlinks", { chave = 5000, playerid = 1, teamid = 900 })
criar("leagueteamlinks", { { "teamid", 3, 20 }, { "leagueid", 3, 12 } }, { { teamid = 10, leagueid = 13 }, { teamid = 20, leagueid = 13 }, { teamid = 30, leagueid = 7 }, { teamid = 900, leagueid = 78 } })
criar("teams", { { "teamid", 3, 20 }, { "teamname", 0, 240 }, { "domesticprestige", 3, 5 }, { "captainid", 3, 20 } },
    { { teamid = 10, teamname = "S\195\163o|Paulo 100%", domesticprestige = 10, captainid = 1 }, { teamid = 20, teamname = "Gr\195\170mio", domesticprestige = 8, captainid = 2 } })
criar("manager", { { "managerid", 3, 20 }, { "teamid", 3, 20 }, { "firstname", 0, 160 } }, { { managerid = 7, teamid = 10, firstname = "Tel\195\170" } })
criar("editedplayernames", { { "playerid", 3, 20 }, { "surname", 0, 160 } }, { { playerid = 1, surname = "Um" }, { playerid = 2, surname = "Dois" } })
criar("playerloans", { { "playerid", 3, 20 } }, {})
criar("career_playercontract", { { "playerid", 3, 20 }, { "teamid", 3, 20 }, { "wage", 3, 24 }, { "duration_months", 3, 8 } }, { { playerid = 1, teamid = 10, wage = 45000, duration_months = 48 }, { playerid = 4, teamid = 10, wage = 9000, duration_months = 24 } })
criar("career_users", { { "clubteamid", 3, 20 } }, { { clubteamid = 10 } })
