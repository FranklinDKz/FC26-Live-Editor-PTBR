-- Mostra o que mudou desde o backup. NAO modifica nada.
local B = require 'imports/ptbr/backup'

-- O backup usado (mais recente ou original) e escolhido no Painel PT-BR

B.executar("Ver alteracoes", function()
    return B.restaurar { qual = B.opcoes().qual, simular = true, partes = { jogadores = true, nomes = true, times = true, tecnicos = true, transferencias = true, orcamento = true } }
end)
