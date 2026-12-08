-- Restaura somente PlayStyles, PlayStyles+, fintas e perna fraca.
local B = require 'imports/ptbr/backup'

-- O backup usado (mais recente ou original) e escolhido no Painel PT-BR

B.executar("Restaurar PlayStyles e fintas", function()
    return B.restaurar { qual = B.opcoes().qual, somente = B.CAMPOS_PLAYSTYLES, partes = { jogadores = true } }
end)
