-- FC 26 Live Editor PT-BR - backup e restauracao
-- Projeto da comunidade. O Live Editor e a API Lua sao de xAranaktu (Aranaktu).
-- Os textos exibidos pelo script nao usam acentos para evitar erros de codificacao na MessageBox.

require 'imports/other/helpers'

local B = {}

B.VERSAO = 1
B.PASTA = "C:\\FC 26 Live Editor\\ptbr\\"
B.LIMITE_TRANSFERENCIAS = 100
B.TIME_SEM_CLUBE = 111592
B.MAX_ELENCO = 52
B.MIN_ELENCO = 18

-- Selecoes e "Criar jogador" nao sao clubes
local LIGAS_IGNORADAS = { [78] = true, [2136] = true, [383] = true }

local function conjunto(lista)
    local r = {}
    for _, v in ipairs(lista) do r[v] = true end
    return r
end

-- Campos que o plano de desenvolvimento da carreira guarda com prioridade sobre a tabela players
local CAMPOS_PLANO = conjunto {
    "gkdiving", "gkhandling", "gkkicking", "gkpositioning", "gkreflexes",
    "crossing", "finishing", "headingaccuracy", "shortpassing", "volleys",
    "defensiveawareness", "standingtackle", "slidingtackle",
    "dribbling", "curve", "freekickaccuracy", "longpassing", "ballcontrol",
    "shotpower", "jumping", "stamina", "strength", "longshots",
    "acceleration", "sprintspeed", "agility", "reactions", "balance",
    "aggression", "composure", "interceptions", "positioning", "vision", "penalties",
    "overallrating", "skillmoves", "weakfootabilitytypecode"
}

B.CAMPOS_PLAYSTYLES = conjunto {
    "trait1", "trait2", "icontrait1", "icontrait2",
    "skillmoves", "skillmoveslikelihood", "weakfootabilitytypecode"
}

-- Usado na restauracao "de fabrica": so o que afeta o desempenho, nunca rosto ou contrato
B.CAMPOS_FABRICA = {}
for k in pairs(CAMPOS_PLANO) do B.CAMPOS_FABRICA[k] = true end
for k in pairs(B.CAMPOS_PLAYSTYLES) do B.CAMPOS_FABRICA[k] = true end
for _, k in ipairs { "potential", "modifier", "internationalrep", "pacdiv", "shohan", "paskic", "driref", "defspe", "phypos" } do
    B.CAMPOS_FABRICA[k] = true
end

-- chave: campo que identifica a linha / ignorar: nunca sao regravados
local TABELAS = {
    { nome = "players", chave = "playerid", ignorar = conjunto {
        "playerid", "contractvaliduntil", "playerjointeamdate", "isretiring" } },
    { nome = "teams", chave = "teamid", ignorar = conjunto {
        "teamid", "form", "numtransfersin", "favoriteteamsheetid", "captainid", "rightfreekicktakerid",
        "matchdayoverallrating", "matchdayattackrating", "matchdaydefenserating", "matchdaymidfieldrating" } },
    { nome = "manager", chave = "managerid", ignorar = conjunto { "managerid", "teamid" } },
    { nome = "editedplayernames", chave = "playerid", ignorar = conjunto { "playerid" } },
    -- As tabelas abaixo servem so de consulta para as transferencias
    { nome = "teamplayerlinks", consulta = true, campos = { "playerid", "teamid" } },
    { nome = "playerloans", consulta = true, campos = { "playerid" } },
    { nome = "career_playercontract", consulta = true, campos = { "playerid", "teamid", "wage", "duration_months" } },
}

local function definicao(nome)
    for _, t in ipairs(TABELAS) do if t.nome == nome then return t end end
end

---------------------------------------------------------------- log
function B.log(texto, nivel)
    nivel = nivel or "INFO"
    if nivel == "ERRO" then LOGGER:LogError("[PT-BR] " .. texto)
    elseif nivel == "AVISO" then LOGGER:LogWarn("[PT-BR] " .. texto)
    else LOGGER:LogInfo("[PT-BR] " .. texto) end

    local f = io.open(B.PASTA .. "logs\\ptbr.log", "a")
    if f then
        f:write(os.date("%Y-%m-%d %H:%M:%S"), "\t", nivel, "\t", texto, "\n")
        f:close()
    end
end

-- Executa uma acao mostrando sempre o resultado: sucesso ou erro, nunca silencio
function B.executar(titulo, fn)
    B.log(titulo .. ": inicio")
    local ok, r = xpcall(fn, function(e) return debug and debug.traceback(tostring(e), 2) or tostring(e) end)
    if ok then
        B.log(titulo .. ": concluido. " .. tostring(r):gsub("\n", " | "))
        MessageBox("[OK] " .. titulo, tostring(r))
    else
        B.log(titulo .. ": " .. tostring(r), "ERRO")
        local curto = tostring(r):match("^[^\n]*"):gsub("^.-%.lua:%d+: ", "")
        MessageBox("[ERRO] " .. titulo, curto .. "\n\nDetalhes em " .. B.PASTA .. "logs\\ptbr.log")
    end
    return ok
end

---------------------------------------------------------------- leitura e gravacao de campos
-- type 3 = inteiro, 4 = float (tratado pelos bits crus, sem perda), 0 = texto
local function ler(campo, registro)
    if campo.type == 0 then return campo:GetString(registro) or "" end
    return campo:GetInt(registro)
end

local function gravar(campo, registro, valor)
    if campo.type == 0 then
        campo:SetString(registro, valor)
    else
        local n = math.tointeger(tonumber(valor))
        local max = campo.fld_desc.min + (1 << campo.fld_desc.depth) - 1
        if not n or n < campo.fld_desc.min or (campo.fld_desc.depth < 63 and n > max) then return false end
        campo:SetInt(registro, n)
    end
    return tostring(ler(campo, registro)) == tostring(valor)
end

local function suportado(campo)
    return campo.type == 0 or campo.type == 3 or campo.type == 4
end

local function abrir_tabela(nome)
    local t = LE.db:GetTable(nome)
    if t == nil or t.fields == nil or (t.written_records or 0) <= 0 then return nil end
    return t
end

-- Percorre os registros validos
local function registros(t)
    local atual
    return function()
        if atual == nil then atual = t:GetFirstRecord() else atual = t:GetNextValidRecord() end
        if atual and atual > 0 then return atual end
    end
end

---------------------------------------------------------------- formato do arquivo
local function escapar(v)
    return (tostring(v):gsub("[%%|\r\n%z]", function(c) return string.format("%%%02X", c:byte()) end))
end
local function desescapar(v)
    return (v:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end
local function separar(linha)
    local r = {}
    for v in (linha .. "|"):gmatch("(.-)|") do r[#r + 1] = desescapar(v) end
    return r
end

local function id_da_carreira()
    if IsInCM() then
        local uid = GetSaveUID()
        assert(type(uid) == "string" and uid ~= "", "Nao foi possivel identificar esta carreira.")
        return (uid:gsub("[^%w_-]", "_"))
    end
    return "fora_da_carreira"
end

function B.caminho(tipo)
    return B.PASTA .. "backups\\" .. id_da_carreira() .. "_" .. tipo .. ".bak"
end

local function existe(caminho)
    local f = io.open(caminho, "r")
    if f then f:close() return true end
    return false
end

local function orcamento_atual()
    if IsInCM() and type(GetUserTransferBudget) == "function" then
        local ok, v = pcall(GetUserTransferBudget)
        if ok and math.type(v) == "integer" then return v end
    end
end

-- Le o arquivo. Um arquivo incompleto ou alterado e recusado.
function B.carregar(caminho)
    local f = io.open(caminho, "rb")
    assert(f, "Nenhum backup encontrado para esta carreira. Execute antes o script PTBR_01_criar_backup.")
    local dados = { meta = {}, tabelas = {} }
    local atual, total, fim = nil, 0, nil
    local primeira = true
    for linha in f:lines() do
        linha = linha:gsub("\r$", "")
        local tipo, resto = linha:match("^(%u+)|(.*)$")
        if primeira then
            if tipo ~= "PTBR" or tonumber(resto) ~= B.VERSAO then
                f:close()
                error("O arquivo de backup nao e reconhecido.", 0)
            end
            primeira = false
        elseif tipo == "M" then
            local p = separar(resto)
            dados.meta[p[1]] = p[2]
        elseif tipo == "T" then
            local p = separar(resto)
            atual = { nome = table.remove(p, 1), campos = p, linhas = {} }
            dados.tabelas[atual.nome] = atual
        elseif tipo == "R" and atual then
            atual.linhas[#atual.linhas + 1] = resto
            total = total + 1
        elseif tipo == "FIM" then
            fim = tonumber(resto)
        end
    end
    f:close()
    if fim == nil or fim ~= total then error("O arquivo de backup esta incompleto e nao sera usado.", 0) end
    dados.total = total
    return dados
end

local function escrever(caminho)
    local temporario = caminho .. ".tmp"
    local f, e = io.open(temporario, "wb")
    assert(f, "Nao foi possivel gravar em " .. B.PASTA .. ". Abra o Painel PT-BR e instale novamente. " .. tostring(e))

    local total, contagem = 0, {}
    local function w(...) assert(f:write(...)) end
    local ok, erro = pcall(function()
        w("PTBR|", B.VERSAO, "\n")
        w("M|criado_em|", os.date("%d/%m/%Y %H:%M:%S"), "\n")
        w("M|editor|", escapar(LE_VERSION or "?"), "\n")
        if IsInCM() then
            w("M|data_no_jogo|", GetCurrentDate():ToString(), "\n")
            local o = orcamento_atual()
            if o then w("M|orcamento|", o, "\n") w("M|time_usuario|", GetUserTeamID(), "\n") end
        end
        for _, def in ipairs(TABELAS) do
            local t = abrir_tabela(def.nome)
            if t then
                local campos = {}
                if def.campos then
                    for _, c in ipairs(def.campos) do if t.fields[c] and suportado(t.fields[c]) then campos[#campos + 1] = c end end
                else
                    for c, campo in pairs(t.fields) do if suportado(campo) then campos[#campos + 1] = c end end
                    table.sort(campos)
                end
                if #campos > 0 and (not def.chave or t.fields[def.chave]) then
                    local objs, n = {}, 0
                    for i, c in ipairs(campos) do objs[i] = t.fields[c] end
                    w("T|", def.nome, "|", table.concat(campos, "|"), "\n")
                    for reg in registros(t) do
                        local v = {}
                        for i = 1, #objs do v[i] = escapar(ler(objs[i], reg)) end
                        w("R|", table.concat(v, "|"), "\n")
                        n = n + 1
                    end
                    total = total + n
                    contagem[def.nome] = n
                end
            end
        end
        assert((contagem.players or 0) > 0, "Nenhum jogador carregado. Entre na carreira antes de criar o backup.")
        w("FIM|", total, "\n")
    end)
    local fechou = f:close()
    if not ok or not fechou then
        os.remove(temporario)
        error(erro or "Falha ao concluir a gravacao (disco cheio?).", 0)
    end

    -- Confirma que o arquivo gravado pode ser lido antes de substituir o anterior
    local lido = B.carregar(temporario)
    assert(lido.total == total, "A verificacao do backup falhou.")
    if existe(caminho) then
        os.remove(caminho .. ".anterior")
        assert(os.rename(caminho, caminho .. ".anterior"))
    end
    assert(os.rename(temporario, caminho))
    return contagem
end

local function copiar(origem, destino)
    local e = assert(io.open(origem, "rb"))
    local s = assert(io.open(destino .. ".tmp", "wb"))
    while true do
        local bloco = e:read(1048576)
        if not bloco then break end
        assert(s:write(bloco))
    end
    e:close()
    assert(s:close())
    B.carregar(destino .. ".tmp")
    assert(os.rename(destino .. ".tmp", destino))
end

-- Escolhas feitas no Painel PT-BR (linhas "chave=valor")
function B.opcoes()
    local r = { id = 0, qual = "ultimo" }
    local f = io.open(B.PASTA .. "opcoes.txt", "r")
    if f then
        for l in f:lines() do
            local k, v = l:match("^(%w+)=([%w_]+)")
            if k == "id" then r.id = math.tointeger(tonumber(v)) or 0 end
            if k == "qual" and (v == "ultimo" or v == "original") then r.qual = v end
        end
        f:close()
    end
    return r
end

function B.jogador_escolhido()
    local id = B.opcoes().id
    assert(id > 0, "Nenhum jogador escolhido. Informe o ID no Painel PT-BR, aba Restaurar, e execute de novo.")
    return id
end

function B.criar()
    local texto = ""
    local c = escrever(B.caminho("ultimo"))
    local original = B.caminho("original")
    if not existe(original) then
        copiar(B.caminho("ultimo"), original)
        texto = "Primeiro backup desta carreira: guardado como ORIGINAL e nunca sera sobrescrito.\n"
    end
    return string.format("%sBackup salvo e verificado.\nJogadores: %d\nTimes: %d\nTecnicos: %d",
        texto, c.players or 0, c.teams or 0, c.manager or 0)
end

---------------------------------------------------------------- comparacao e restauracao
local function indice(lista, nome)
    for i, v in ipairs(lista) do if v == nome then return i end end
end

local function por_chave(tab, chave)
    local r, i = {}, indice(tab.campos, chave)
    if not i then return r end
    for _, linha in ipairs(tab.linhas) do
        local n, pos = 1, 1
        while n < i do pos = linha:find("|", pos, true) + 1 n = n + 1 end
        local fim = linha:find("|", pos, true)
        r[tonumber(linha:sub(pos, fim and fim - 1 or nil))] = linha
    end
    return r
end

-- O jogo reaproveita IDs de jogadores aposentados: se nada na identidade bate, e outra pessoa
local IDENTIDADE = { "birthdate", "nationality", "firstnameid", "lastnameid", "headassetid" }

-- op: simular, somente (conjunto de campos), id (uma unica linha)
function B.restaurar_tabela(dados, nome, op)
    op = op or {}
    local def, salvo, t = definicao(nome), dados.tabelas[nome], abrir_tabela(nome)
    local r = { linhas = 0, campos = 0, falhas = 0, ignoradas = 0, vistos = {} }
    if not salvo or not t or not t.fields[def.chave] then
        r.indisponivel = true
        return r
    end
    local linhas = por_chave(salvo, def.chave)
    local em_carreira = IsInCM()
    for reg in registros(t) do
        local id = ler(t.fields[def.chave], reg)
        r.vistos[id] = true
        local linha = linhas[id]
        if linha and (not op.id or op.id == id) then
            local valores, diferentes = separar(linha), {}
            local identicos, comparados = 0, 0
            for i, c in ipairs(salvo.campos) do
                local campo = t.fields[c]
                if campo and suportado(campo) then
                    local igual = tostring(ler(campo, reg)) == valores[i]
                    if nome == "players" then
                        for _, k in ipairs(IDENTIDADE) do
                            if k == c then comparados = comparados + 1 if igual then identicos = identicos + 1 end end
                        end
                    end
                    local permitido = not def.ignorar[c] and not c:find("takerid$") and (not op.somente or op.somente[c])
                    if not igual and permitido then diferentes[#diferentes + 1] = i end
                end
            end
            if comparados > 0 and identicos == 0 then
                r.ignoradas = r.ignoradas + 1
                B.log(string.format("Jogador %d ignorado: o ID agora pertence a outro jogador", id), "AVISO")
            elseif #diferentes > 0 then
                r.linhas = r.linhas + 1
                local plano = nome == "players" and em_carreira and not op.simular and PlayerHasDevelopementPlan(id)
                for _, i in ipairs(diferentes) do
                    local c = salvo.campos[i]
                    r.campos = r.campos + 1
                    if not op.simular then
                        if gravar(t.fields[c], reg, valores[i]) then
                            if plano and CAMPOS_PLANO[c] then
                                PlayerSetValueInDevelopementPlan(id, c, math.tointeger(tonumber(valores[i])))
                            end
                        else
                            r.falhas = r.falhas + 1
                            B.log(string.format("%s %d: falha ao restaurar %s", nome, id, c), "ERRO")
                        end
                    end
                end
            end
        end
    end
    return r
end

-- Nomes personalizados: alem de editar, e preciso remover os criados depois e recriar os apagados
function B.restaurar_nomes(dados, op)
    local r = B.restaurar_tabela(dados, "editedplayernames", op)
    r.indisponivel = false
    if not dados.tabelas.players then return r end
    local existiam = por_chave(dados.tabelas.players, "playerid")
    local salvo = dados.tabelas.editedplayernames
    local linhas = salvo and por_chave(salvo, "playerid") or {}
    local presentes = {}

    for _, row in ipairs(GetDBTableRows("editedplayernames") or {}) do
        local id = math.tointeger(tonumber(row.playerid.value))
        presentes[id] = true
        if existiam[id] and not linhas[id] and (not op.id or op.id == id) then
            r.linhas, r.campos = r.linhas + 1, r.campos + 1
            if not op.simular and not DeleteDBTableRow("editedplayernames", row) then r.falhas = r.falhas + 1 end
        end
    end
    for id, linha in pairs(linhas) do
        if not presentes[id] and PlayerExists(id) and (not op.id or op.id == id) then
            r.linhas, r.campos = r.linhas + 1, r.campos + 1
            if not op.simular then
                local v, nova = separar(linha), {}
                for i, c in ipairs(salvo.campos) do nova[c] = v[i] end
                local row = InsertDBTableRow("editedplayernames", nova)
                if not row or row.addr == "0" then r.falhas = r.falhas + 1 end
            end
        end
    end
    return r
end

---------------------------------------------------------------- transferencias
local function ligas_dos_times()
    local r, t = {}, abrir_tabela("leagueteamlinks")
    assert(t and t.fields.teamid and t.fields.leagueid, "Nao foi possivel ler as ligas dos times.")
    for reg in registros(t) do
        r[ler(t.fields.teamid, reg)] = ler(t.fields.leagueid, reg)
    end
    return r
end

-- playerid -> clube. false quando ha mais de um clube possivel (nao mexer)
local function clubes(pares, ligas)
    local r, tamanho = {}, {}
    for _, p in ipairs(pares) do
        local jogador, time = p[1], p[2]
        if not LIGAS_IGNORADAS[ligas[time] or 0] then
            if r[jogador] == nil then r[jogador] = time elseif r[jogador] ~= time then r[jogador] = false end
            tamanho[time] = (tamanho[time] or 0) + 1
        end
    end
    return r, tamanho
end

local function clubes_atuais(ligas)
    local t, pares = abrir_tabela("teamplayerlinks"), {}
    assert(t, "Nao foi possivel ler os elencos.")
    for reg in registros(t) do
        pares[#pares + 1] = { ler(t.fields.playerid, reg), ler(t.fields.teamid, reg) }
    end
    return clubes(pares, ligas)
end

local function linhas_de_consulta(dados, nome)
    local r, tab = {}, dados.tabelas[nome]
    if not tab then return r end
    for _, linha in ipairs(tab.linhas) do
        local v, o = separar(linha), {}
        for i, c in ipairs(tab.campos) do o[c] = tonumber(v[i]) end
        r[#r + 1] = o
    end
    return r
end

function B.restaurar_transferencias(dados, op)
    op = op or {}
    assert(IsInCM(), "Transferencias so podem ser restauradas dentro do Modo Carreira.")
    local ligas = ligas_dos_times()
    local pares = {}
    for _, o in ipairs(linhas_de_consulta(dados, "teamplayerlinks")) do pares[#pares + 1] = { o.playerid, o.teamid } end
    local antes = clubes(pares, ligas)
    local emprestado_antes, contrato = {}, {}
    for _, o in ipairs(linhas_de_consulta(dados, "playerloans")) do emprestado_antes[o.playerid] = true end
    for _, o in ipairs(linhas_de_consulta(dados, "career_playercontract")) do contrato[o.playerid] = o end

    local function pendentes()
        local agora, tamanho = clubes_atuais(ligas)
        local lista = {}
        for jogador, time in pairs(antes) do
            local atual = agora[jogador]
            if time and atual and time ~= atual and (not op.id or op.id == jogador) then
                lista[#lista + 1] = { id = jogador, de = atual, para = time }
            end
        end
        table.sort(lista, function(a, b) return a.id < b.id end)
        return lista, tamanho
    end

    local r = { total = 0, feitas = 0, ignoradas = 0 }
    local lista = pendentes()
    r.total = #lista
    for _, p in ipairs(lista) do
        B.log(string.format("%s%s (%d): %s -> %s", op.simular and "[simulacao] " or "", GetPlayerName(p.id), p.id, GetTeamName(p.de), GetTeamName(p.para)))
    end
    if op.simular or #lista == 0 then return r end
    if #lista > B.LIMITE_TRANSFERENCIAS then
        error(string.format("Ha %d transferencias a desfazer e o limite de seguranca e %d. Nenhuma foi feita. Para voltar tanto tempo, restaure o save pelo Painel PT-BR.",
            #lista, B.LIMITE_TRANSFERENCIAS), 0)
    end

    local bloqueado = {}
    local function bloquear(p, motivo)
        if not bloqueado[p.id] then
            bloqueado[p.id] = true
            B.log(string.format("%s (%d) ignorado: %s", GetPlayerName(p.id), p.id, motivo), "AVISO")
        end
    end
    for _, p in ipairs(lista) do
        if emprestado_antes[p.id] then bloquear(p, "estava emprestado quando o backup foi criado")
        elseif IsPlayerPresigned(p.id) then bloquear(p, "tem pre-contrato assinado")
        elseif IsPlayerLoanedOut(p.id) then
            TerminateLoan(p.id)
            if IsPlayerLoanedOut(p.id) then bloquear(p, "o emprestimo nao pode ser encerrado") end
        end
    end

    -- Varias passadas: uma saida pode abrir a vaga de que outra chegada precisa
    local progresso = true
    while progresso do
        progresso = false
        local restantes, tamanho = pendentes()
        for _, p in ipairs(restantes) do
            local cabe = p.para == B.TIME_SEM_CLUBE or (tamanho[p.para] or 0) < B.MAX_ELENCO
            local sobra = p.de == B.TIME_SEM_CLUBE or (tamanho[p.de] or 0) > B.MIN_ELENCO
            if not bloqueado[p.id] and cabe and sobra then
                local c = contrato[p.id]
                local usar = c and c.teamid == p.para
                local salario = usar and c.wage and c.wage > 0 and c.wage or 1000
                local meses = usar and c.duration_months and c.duration_months > 0 and c.duration_months or 36
                TransferPlayer(p.id, p.para, 0, salario, meses, p.de, -1)
                local agora = clubes_atuais(ligas)
                if agora[p.id] == p.para then
                    progresso = true
                    tamanho[p.de] = (tamanho[p.de] or 1) - 1
                    tamanho[p.para] = (tamanho[p.para] or 0) + 1
                else
                    bloquear(p, "o jogo nao concluiu a transferencia")
                end
            end
        end
    end
    local sobraram = pendentes()
    for _, p in ipairs(sobraram) do bloquear(p, "limite de elenco do time de origem ou destino") end
    r.ignoradas = #sobraram
    r.feitas = r.total - r.ignoradas
    return r
end

local function restaurar_orcamento(dados, simular)
    local salvo, atual = math.tointeger(tonumber(dados.meta.orcamento)), orcamento_atual()
    if not salvo or not atual or salvo == atual or type(SetUserTransferBudget) ~= "function" then return false end
    if tonumber(dados.meta.time_usuario) ~= GetUserTeamID() then return false end
    if not simular then
        local ok = pcall(SetUserTransferBudget, salvo)
        if ok and orcamento_atual() == salvo then return true end
        B.log("O orcamento nao pode ser restaurado. Ajuste-o no editor de times: " .. salvo, "AVISO")
        return false
    end
    return true
end

---------------------------------------------------------------- acoes usadas pelos scripts
local function resumo(nome, r)
    if r.indisponivel then return nome .. ": sem dados" end
    local s = string.format("%s: %d alterados (%d campos)", nome, r.linhas, r.campos)
    if r.falhas > 0 then s = s .. string.format(", %d FALHAS", r.falhas) end
    if r.ignoradas > 0 then s = s .. string.format(", %d ignorados", r.ignoradas) end
    return s
end

-- op.qual: "ultimo" ou "original" / op.partes: conjunto com jogadores, nomes, times, tecnicos, transferencias, orcamento
function B.restaurar(op)
    local dados = B.carregar(B.caminho(op.qual or "ultimo"))
    if not op.simular and op.qual ~= "desfazer" then escrever(B.caminho("desfazer")) end
    local p, s = op.partes, {}
    s[1] = "Backup de " .. (dados.meta.criado_em or "?") .. (dados.meta.data_no_jogo and (" (no jogo: " .. dados.meta.data_no_jogo .. ")") or "")
    -- Transferencias primeiro: e a unica etapa que pode ser recusada por inteiro
    if p.transferencias and IsInCM() then
        local r = B.restaurar_transferencias(dados, op)
        s[#s + 1] = op.simular and string.format("Transferencias: %d", r.total)
            or string.format("Transferencias desfeitas: %d de %d", r.feitas, r.total)
    end
    if p.jogadores then s[#s + 1] = resumo("Jogadores", B.restaurar_tabela(dados, "players", op)) end
    if p.nomes then s[#s + 1] = resumo("Nomes", B.restaurar_nomes(dados, op)) end
    if p.times then s[#s + 1] = resumo("Times", B.restaurar_tabela(dados, "teams", op)) end
    if p.tecnicos then s[#s + 1] = resumo("Tecnicos", B.restaurar_tabela(dados, "manager", op)) end
    if p.orcamento and restaurar_orcamento(dados, op.simular) then
        s[#s + 1] = op.simular and "Orcamento: alterado" or "Orcamento: restaurado"
    end
    s[#s + 1] = op.simular and "\nNada foi modificado. A lista completa esta no log."
        or "\nSalve a carreira no jogo para manter o resultado.\nPara voltar atras: PTBR_10_desfazer_restauracao."
    return table.concat(s, "\n")
end

---------------------------------------------------------------- facilidades
local POSICOES = { [0] = "GOL", "LIB", "ADD", "LD", "ZGD", "ZAG", "ZGE", "LE", "ADE", "VLD", "VOL", "VLE", "MD", "MCD", "MC",
    "MCE", "ME", "MAD", "MEI", "MAE", "SAD", "SA", "SAE", "PD", "ATD", "ATA", "ATE", "PE" }

-- Lista o elenco do usuario em CSV. O painel usa o arquivo para voce escolher o jogador pelo nome.
function B.relatorio_do_elenco()
    assert(IsInCM(), "Entre no Modo Carreira antes.")
    local elenco, linhas, hoje = GetUserSeniorTeamPlayerIDs(), {}, GetCurrentDate()
    local t = assert(abrir_tabela("players"), "Jogadores nao carregados.")
    for reg in registros(t) do
        local id = ler(t.fields.playerid, reg)
        if elenco[id] then
            local nasc = DATE:new()
            nasc:FromGregorianDays(ler(t.fields.birthdate, reg))
            linhas[#linhas + 1] = {
                id, (GetPlayerName(id):gsub("[;\r\n\"]", " ")), POSICOES[ler(t.fields.preferredposition1, reg)] or "?",
                CalculatePlayerAge(hoje, nasc), ler(t.fields.overallrating, reg), ler(t.fields.potential, reg),
                ler(t.fields.contractvaliduntil, reg) }
        end
    end
    assert(#linhas > 0, "Nenhum jogador encontrado no seu time.")
    table.sort(linhas, function(a, b) return a[5] == b[5] and a[1] < b[1] or a[5] > b[5] end)
    local f = assert(io.open(B.PASTA .. "elenco.csv", "wb"))
    f:write("\239\187\191ID;Nome;Posicao;Idade;Geral;Potencial;Contrato ate\r\n")
    for _, l in ipairs(linhas) do f:write(table.concat(l, ";"), "\r\n") end
    assert(f:close())
    return #linhas .. " jogadores salvos em\n" .. B.PASTA .. "elenco.csv"
end

function B.time_em_forma()
    assert(IsInCM(), "Entre no Modo Carreira antes.")
    local n = 0
    for id in pairs(GetUserSeniorTeamPlayerIDs()) do
        SetPlayerForm(id, 100)
        SetPlayerSharpness(id, 100)
        SetPlayerMorale(id, 100)
        SetPlayerFitness(id, 95) -- acima de 95 pode causar problemas, segundo a documentacao do editor
        n = n + 1
    end
    assert(n > 0, "Nenhum jogador encontrado no seu time.")
    return n .. " jogadores com fase, ritmo, moral e condicao fisica no maximo seguro."
end

-- Restaura um jogador com os dados de fabrica que acompanham o Live Editor (base_players.csv)
function B.restaurar_de_fabrica(id, csv)
    local f = io.open(csv, "r")
    assert(f, "Arquivo nao encontrado: " .. csv)
    local function colunas(l)
        local r = {}
        for v in (l:gsub("[\r\n]", "") .. ","):gmatch("(.-),") do r[#r + 1] = v end
        return r
    end
    local cab = colunas((f:read("l"):gsub("^\239\187\191", "")))
    local prefixo, achou = tostring(id) .. ",", nil
    for l in f:lines() do
        if l:sub(1, #prefixo) == prefixo then achou = colunas(l) break end
    end
    f:close()
    assert(achou, "Este jogador nao existe nos dados de fabrica (pode ser exclusivo do patch). Use um backup.")
    assert(#achou == #cab, "Linha invalida nos dados de fabrica.")
    for i, v in ipairs(achou) do achou[i] = escapar(v) end
    local dados = { meta = {}, tabelas = { players = { nome = "players", campos = cab, linhas = { table.concat(achou, "|") } } } }
    escrever(B.caminho("desfazer"))
    local r = B.restaurar_tabela(dados, "players", { somente = B.CAMPOS_FABRICA, id = id })
    assert(r.vistos[id], "Este jogador nao esta no jogo carregado.")
    return GetPlayerName(id) .. "\n" .. resumo("Jogador", r) .. "\n\nSalve a carreira no jogo para manter o resultado."
end

return B
