-- Para quando NAO existe backup: usa os dados de fabrica da EA que acompanham o Live Editor.
-- Restaura atributos, potencial, PlayStyles e fintas. Valores criados por patches (ex.: FC Mania) nao estao la.
-- Escolha o jogador no Painel PT-BR.
local B = require 'imports/ptbr/backup'

B.executar("Restaurar jogador de fabrica", function()
    return B.restaurar_de_fabrica(B.jogador_escolhido(), B.PASTA .. "base_players.csv")
end)
