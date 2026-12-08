-- Volta ao estado de imediatamente antes da ultima restauracao.
local B = require 'imports/ptbr/backup'

B.executar("Desfazer restauracao", function()
    return B.restaurar { qual = "desfazer", partes = { jogadores = true, nomes = true, times = true, tecnicos = true, transferencias = true, orcamento = true } }
end)
