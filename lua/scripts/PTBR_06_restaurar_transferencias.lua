-- Devolve os jogadores aos clubes em que estavam no backup. Somente no Modo Carreira.
local B = require 'imports/ptbr/backup'

-- O backup usado (mais recente ou original) e escolhido no Painel PT-BR

B.executar("Restaurar transferencias", function()
    return B.restaurar { qual = B.opcoes().qual, partes = { transferencias = true } }
end)
