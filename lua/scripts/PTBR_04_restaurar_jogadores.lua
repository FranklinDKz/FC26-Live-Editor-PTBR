-- Restaura atributos, potencial, PlayStyles, posicoes, aparencia e nomes. Nao mexe em clube nem contrato.
local B = require 'imports/ptbr/backup'

-- O backup usado (mais recente ou original) e escolhido no Painel PT-BR

B.executar("Restaurar jogadores", function()
    return B.restaurar { qual = B.opcoes().qual, partes = { jogadores = true, nomes = true } }
end)
