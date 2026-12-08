-- Restaura dados dos times, tecnicos e o orcamento.
local B = require 'imports/ptbr/backup'

-- O backup usado (mais recente ou original) e escolhido no Painel PT-BR

B.executar("Restaurar times e tecnicos", function()
    return B.restaurar { qual = B.opcoes().qual, partes = { times = true, tecnicos = true, orcamento = true } }
end)
