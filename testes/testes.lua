local B = require 'imports/ptbr/backup'
local function rodar(nome) assert(loadfile(ARG_REPO .. "/lua/scripts/" .. nome .. ".lua"))() return ultima()[1], ultima()[2] end
local function ok(nome) local t, m = rodar(nome) assert(t:find("^%[OK%]"), t .. ": " .. m) return m end
local function erro(nome, trecho) local t, m = rodar(nome) assert(t:find("^%[ERRO%]") and m:find(trecho, 1, true), t .. ": " .. m) end
local function eq(a, b, d) if a ~= b then error((d or "") .. " esperado " .. tostring(b) .. ", veio " .. tostring(a), 2) end end
local function opcoes(id, qual) local f = assert(io.open(ARG_TMP .. "\\opcoes.txt", "w")) f:write("id=" .. id .. "\nqual=" .. qual .. "\n") f:close() end
local function P(id, c) return get("players", "playerid", id, c) end
local function clube(id) return get("teamplayerlinks", "chave", id, "teamid") end

erro("PTBR_03_restaurar_tudo", "Nenhum backup encontrado")
local m = ok("PTBR_01_criar_backup") assert(m:find("ORIGINAL") and m:find("Jogadores: 90"), m)
m = ok("PTBR_02_ver_alteracoes") assert(m:find("Jogadores: 0 alterados") and m:find("Transferencias: 0"), m)

local function baguncar()
    set("players", "playerid", 1, "finishing", 99) set("players", "playerid", 1, "trait1", 0xFFFFFFFF)
    set("players", "playerid", 1, "modifier", 5) set("players", "playerid", 1, "contractvaliduntil", 2031)
    set("players", "playerid", 2, "potential", 99)
    set("teams", "teamid", 10, "teamname", "Outro") set("teams", "teamid", 10, "captainid", 4)
    set("manager", "managerid", 7, "firstname", "X") set("manager", "managerid", 7, "teamid", 20)
    set("editedplayernames", "playerid", 1, "surname", "Mudou")
    inserir("editedplayernames", { playerid = 3, surname = "Novo" })
    DeleteDBTableRow("editedplayernames", GetDBTableRows("editedplayernames")[2])
    set("teamplayerlinks", "chave", 1, "teamid", 20)
    set("teamplayerlinks", "chave", 4, "teamid", 30) EMPRESTADO[4] = 20
    ORC = 1
end
PLANO[1] = {}
baguncar()
m = ok("PTBR_02_ver_alteracoes") assert(m:find("Transferencias: 2") and m:find("Jogadores: 2"), m)
eq(P(1, "finishing"), 99, "simulacao nao altera") eq(clube(1), 20) eq(ORC, 1)
ok("PTBR_05_restaurar_playstyles") eq(P(1, "trait1"), 0x80000002) eq(P(1, "finishing"), 99)
m = ok("PTBR_03_restaurar_tudo") assert(not m:find("FALHAS"), m)
eq(P(1, "finishing"), 31) eq(P(1, "modifier"), -2) eq(P(2, "potential"), 90) eq(P(1, "contractvaliduntil"), 2031, "contrato fica")
eq(PLANO[1].finishing, 31, "plano") eq(PLANO[1].modifier, nil)
eq(clube(1), 10) eq(clube(4), 10, "emprestimo encerrado e devolvido") eq(get("teamplayerlinks", "chave", 5000, "teamid"), 900, "selecao intacta")
eq(TRANSF[1].sal, 45000) eq(TRANSF[1].meses, 48) eq(ORC, 5000000)
eq(get("teams", "teamid", 10, "teamname"), "S\195\163o|Paulo 100%") eq(get("teams", "teamid", 10, "captainid"), 4)
eq(get("manager", "managerid", 7, "firstname"), "Tel\195\170") eq(get("manager", "managerid", 7, "teamid"), 20)
eq(get("editedplayernames", "playerid", 1, "surname"), "Um") eq(get("editedplayernames", "playerid", 2, "surname"), "Dois") eq(get("editedplayernames", "playerid", 3, "surname"), nil)

ok("PTBR_10_desfazer_restauracao")
eq(P(1, "finishing"), 99, "desfazer") eq(clube(1), 20) eq(ORC, 1) eq(get("editedplayernames", "playerid", 3, "surname"), "Novo")

-- original sobrevive a um novo backup
ok("PTBR_01_criar_backup") ok("PTBR_04_restaurar_jogadores") eq(P(1, "finishing"), 99)
erro("PTBR_08_restaurar_um_jogador", "Nenhum jogador escolhido")
opcoes(1, "original") ok("PTBR_08_restaurar_um_jogador") eq(P(1, "finishing"), 31) eq(P(2, "potential"), 99, "outros intactos")
ok("PTBR_07_restaurar_times_e_tecnicos") eq(clube(1), 20) ok("PTBR_06_restaurar_transferencias") eq(clube(1), 10)

-- ID reaproveitado por outra pessoa nao e tocado
for _, c in ipairs { "birthdate", "nationality", "firstnameid", "lastnameid", "headassetid" } do set("players", "playerid", 9, c, 777) end
set("players", "playerid", 9, "finishing", 88) m = ok("PTBR_04_restaurar_jogadores") eq(P(9, "finishing"), 88) assert(m:find("1 ignorados"), m)

-- limites
set("teamplayerlinks", "chave", 7, "teamid", 20) PRESIGNED[7] = true m = ok("PTBR_06_restaurar_transferencias") assert(m:find("0 de 1"), m) eq(clube(7), 20) PRESIGNED[7] = nil
B.LIMITE_TRANSFERENCIAS = 0 set("players", "playerid", 2, "potential", 77) erro("PTBR_03_restaurar_tudo", "limite de seguranca") eq(P(2, "potential"), 77, "nada pela metade") B.LIMITE_TRANSFERENCIAS = 100

-- arquivo truncado e recusado
local c = B.caminho("original") local f = io.open(c, "rb") local s = f:read("a") f:close()
f = io.open(c, "wb") f:write(s:sub(1, #s // 2)) f:close() erro("PTBR_03_restaurar_tudo", "incompleto") f = io.open(c, "wb") f:write(s) f:close()

-- fabrica
f = io.open(ARG_TMP .. "\\base_players.csv", "wb") f:write("playerid,finishing,overallrating,trait1,headassetid,birthdate\r\n11,5,5,5,5,5\r\n1,66,71,4,1,1\r\n") f:close()
ok("PTBR_09_restaurar_jogador_de_fabrica") eq(P(1, "finishing"), 66) eq(P(1, "trait1"), 4) eq(P(1, "birthdate"), 150001)
opcoes(50, "ultimo") erro("PTBR_09_restaurar_jogador_de_fabrica", "nao existe nos dados de fabrica")

m = ok("PTBR_11_time_em_forma") eq(FORMA[1].Fitness, 95) eq(FORMA[2], nil)
ok("PTBR_12_relatorio_do_elenco") f = io.open(ARG_TMP .. "\\elenco.csv") s = f:read("a") f:close() assert(s:find("1;Jogador 1;LIB;"), s)
CARREIRA = false erro("PTBR_11_time_em_forma", "Modo Carreira") ok("PTBR_01_criar_backup") ok("PTBR_03_restaurar_tudo")
return "todos os testes passaram"
