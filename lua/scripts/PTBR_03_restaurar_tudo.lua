-- Restaura jogadores, nomes, times, tecnicos, transferencias e orcamento.
local B = require 'imports/ptbr/backup'

-- O backup usado (mais recente ou original) e escolhido no Painel PT-BR

B.executar("Restaurar tudo", function()
    return B.restaurar { qual = B.opcoes().qual, partes = { jogadores = true, nomes = true, times = true, tecnicos = true, transferencias = true, orcamento = true } }
end)
