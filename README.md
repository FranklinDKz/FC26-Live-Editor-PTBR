# FC 26 Live Editor em português (PT-BR)

Tradução da interface do [FC 26 Live Editor](https://github.com/xAranaktu/FC-26-Live-Editor), com scripts para desfazer edições e um painel para copiar e restaurar saves.

**Este projeto não contém o Live Editor.** Baixe o original com o autor e instale este pacote por cima.

> **Versão inicial:** testada fora do jogo, com banco de dados simulado. Copie seus saves pelo painel antes de usar os scripts de restauração.

## Créditos

- **[xAranaktu (Aranaktu)](https://github.com/xAranaktu)**: criador do Live Editor, da API Lua e dos textos originais em inglês. Baixe e apoie pelo [Patreon](https://www.patreon.com/xAranaktu).
- Tradução, scripts `PTBR_*` e painel: este projeto, não oficial e sem vínculo com o autor, com a EA ou com o FC Mania.

## Instalar

1. Feche o jogo.
2. Baixe este projeto e extraia em qualquer pasta.
3. Abra `Abrir Painel PT-BR.bat` e clique em **Instalar português**.

O painel encontra o editor sozinho, inclusive o que acompanha o FC Mania. Ele troca `loc/eng_us/localize.json` e acrescenta os scripts. A DLL, o Launcher e os arquivos do patch não são alterados. **Voltar ao inglês** desfaz a instalação.

Depois de atualizar o Live Editor, instale de novo. Textos que ainda não foram traduzidos aparecem em inglês.

## Desfazer alterações

### A carreira inteira

Na aba **Saves**, com o jogo fechado, salve uma cópia antes de mexer. Restaurar volta carreiras e elencos para aquele momento. O estado atual é guardado antes, então a restauração também pode ser desfeita.

Se a Steam ou o EA app perguntar sobre conflito na nuvem, escolha os arquivos **locais**.

### Só as edições, mantendo o progresso

No jogo, aperte **F9** e abra **Recursos > Motor Lua**.

| Script | O que faz |
| --- | --- |
| `PTBR_01_criar_backup` | Guarda o estado atual. **Execute antes de editar.** |
| `PTBR_02_ver_alteracoes` | Mostra o que mudou, sem modificar nada |
| `PTBR_03_restaurar_tudo` | Jogadores, nomes, times, técnicos, transferências e orçamento |
| `PTBR_04_restaurar_jogadores` | Atributos, potencial, PlayStyles, posições, aparência e nomes |
| `PTBR_05_restaurar_playstyles` | PlayStyles, fintas e perna fraca |
| `PTBR_06_restaurar_transferencias` | Devolve os jogadores aos clubes do backup |
| `PTBR_07_restaurar_times_e_tecnicos` | Times, técnicos e orçamento |
| `PTBR_08_restaurar_um_jogador` | Só o jogador escolhido no painel |
| `PTBR_09_restaurar_jogador_de_fabrica` | Sem backup: usa os dados da EA para o jogador escolhido |
| `PTBR_10_desfazer_restauracao` | Volta ao estado anterior à última restauração |
| `PTBR_11_time_em_forma` | Fase, ritmo, moral e condição física do seu time |
| `PTBR_12_relatorio_do_elenco` | Lista o elenco e preenche a lista do painel |

Cada script termina com uma mensagem `[OK]` ou `[ERRO]`. Depois, salve a carreira no jogo.

### Limites

- A restauração dos jogadores também desfaz a evolução natural ocorrida depois do backup.
- As transferências feitas pela CPU depois do backup também são desfeitas. Acima de 100, o script para sem alterar nada; nesse caso, restaure o save.
- Jogadores excluídos não são recriados, e os criados não são apagados. Para isso, restaure o save.
- Quem estava emprestado no backup ou tem pré-contrato é ignorado e aparece no log.
- Os dados de fábrica são da EA e não incluem mudanças de patches.

## Arquivos

Backups, cópias dos saves e logs ficam em `C:\FC 26 Live Editor\ptbr`.

## Testes

```
python testes/rodar.py <lua53.dll ou lua54.dll> <pasta do Live Editor>
powershell -ExecutionPolicy Bypass -File testes/testar_painel.ps1 <pasta do Live Editor>
```

## Corrigir a tradução

Edite `traducao/pt_br.json`, mantendo intactos os trechos entre chaves, como `{count}`, e reinstale pelo painel.
