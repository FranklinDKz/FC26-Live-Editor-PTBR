-- Restaura um unico jogador a partir do backup. Escolha o jogador no Painel PT-BR.
local B = require 'imports/ptbr/backup'

B.executar("Restaurar um jogador", function()
    return B.restaurar { qual = B.opcoes().qual, id = B.jogador_escolhido(), partes = { jogadores = true, nomes = true } }
end)
