# Multiesporte — Fase 3: basquete

## Objetivo

Liberar o **basquete** no SportLeague (app Flutter, `sportleague-web` e
banco), do mesmo jeito que o vôlei (`docs/multiesporte-fase2-volei.md`):
regras do esporte num lugar só, súmula genérica (`stats`), esporte ligado à
modalidade e placar por período.

**Critério de pronto:** um administrador cria um time de basquete, marca
amistosos e campeonatos contra outros times de basquete, lança o placar
quarto a quarto e a súmula, e vê a classificação e os rankings do basquete.
O futebol e o vôlei continuam iguais.

## Decisões

| Tema | Decisão |
|---|---|
| Modalidades | **Quadra** (5x5) e **3x3**, novas e só do basquete. |
| Partida (Quadra) | **4 quartos de 10 minutos**. Empatado no fim do 4º, **prorrogação de 5 minutos**, quantas forem precisas. Sem empate. |
| Partida (3x3) | **Um período de 10 minutos**; vence quem chegar a **21 pontos** antes ou liderar no fim. Empatado, **prorrogação** (vence quem fizer 2 pontos primeiro). Sem empate. |
| Placar ao vivo | **Por quarto**: lança o placar de cada quarto (18x15, 22x20…), como o vôlei faz set a set. O placar do jogo é a soma. No 3x3, o placar do período (e da prorrogação, se houver). |
| Súmula | **Pontos, rebotes e assistências** de cada atleta, mais quem jogou e o craque. Rankings: **cestinha**, **reboteiro** e **garçom**. |
| Classificação | **Padrão FIBA**: vitória **2** pontos, derrota **1**. Desempate: **confronto direto** entre os empatados, **saldo de cestas** e **cestas pró**. |
| Relógio | Sem relógio ao vivo nesta fase: o placar é por quarto. |
| Escalação | Titulares: 5 na Quadra, 3 no 3x3. Sem a escalação desenhada no campo. |
| Posições | Armador, Ala-armador, Ala, Ala-pivô e Pivô (as mesmas no 3x3: a posição é do atleta, não da modalidade). |

## O que já existe

- `Sport.basketball` existe no app, no site e no banco (`sport_type`), mas
  ainda sem regras: `rulesFor(Sport.basketball)` gera um erro, e o
  basquete não está em `supportedSports`.
- A **Etapa 0 do vôlei** já preparou os apps para esportes e modalidades
  desconhecidos (`tryFromName`, filtros `isSupportedSportRow` /
  `isSupportedModalityRow`) e criou a **versão mínima** (`app_versions`).
  Por isso esta fase não tem Etapa 0: um app +8 que receba um time de
  basquete o esconde, sem quebrar.
- A súmula genérica (`game_player_stats.stats`), as definições de
  estatística (`sport_stat_defs`), os totais pela súmula (`jsonb_sum`) e o
  placar por período do vôlei (`set_scores`, `LiveSetsScore`, gatilhos
  `*_apply_sets`) servem de base.

## Riscos

1. **Valores novos de enum no banco.** As modalidades novas
   (`basketball_court`, `basketball_3x3`) entram em `team_modality` numa
   migration própria, antes da que as usa.
2. **Placar por período com soma, não com contagem.** No vôlei,
   `set_scores` vira **sets vencidos**; no basquete, o placar do jogo é a
   **soma dos pontos** dos quartos. Os gatilhos `games_apply_sets` e
   `championship_matches_apply_sets` passam a olhar o esporte da
   modalidade. As funções que somam o placar (cestas pró/contra, saldo)
   ficam certas, porque o placar gravado já é o de pontos.
3. **Confronto direto é novo.** Nenhum esporte usa hoje. Entra como um
   critério de desempate (`StandingsTiebreaker.headToHead`) que compara só
   os jogos entre os times empatados, no app e no site, com testes próprios.
4. **W.O.** O padrão FIBA dá 0 ponto ao time que não comparece, mas o
   SportLeague ainda não registra W.O. em nenhum esporte. Nesta fase, toda
   derrota vale 1; o W.O. fica para uma fase própria (para todos os
   esportes).
5. **Site no ar antes do app.** Como no vôlei: o site só libera o basquete
   depois que o app com ele estiver na loja e a versão mínima subir.

## Etapas

Cada etapa é um PR (no app, no site ou nos dois). Até a Etapa 6, nada do
basquete aparece para o usuário.

### Etapa 1 — Regras do basquete (app e site, sem liberar)

- `basketballRules` em `sport_rules.dart` e `rules.ts`: modalidades Quadra
  e 3x3, períodos por modalidade (4 quartos de 10 min / 1 período de 10
  min, prorrogação de 5), sem empate, sem pênaltis, sem cartões, sem
  escalação no campo, titulares e posições por modalidade.
- Súmula: `points`, `rebounds` (novo) e `assists` (a mesma chave do
  futebol). Rankings: cestinha, reboteiro e garçom.
- Classificação 2/1/0 com o novo `StandingsTiebreaker.headToHead`, saldo
  de cestas e cestas pró.
- O basquete continua fora de `supportedSports`.
- Testes das regras, como os do vôlei.

> **Como ficou:** `basketballRules` e `basketballStandings` no app
> (`sport_rules.dart`) e no site (`rules.ts`), com as modalidades
> `basketball_court` (Quadra) e `basketball_3x3` (3x3). O placar por quarto
> ficou em `QuarterRules` (app) e nas funções `quarterName`,
> `quartersProgress`, `quartersResult` e `needsOvertime` (site): a soma dos
> períodos, prorrogação só depois de empate e jogo terminado sem empate.
> O confronto direto (`StandingsTiebreaker.headToHead`) refaz a
> classificação só com os jogos entre os empatados (pontos, saldo e placar
> marcado neles) e, se continuarem empatados, segue para os próximos
> critérios. No site, a classificação saiu de `championships.ts` para
> `standingsTable` em `rules.ts`, para o teste alcançar. O futebol e o vôlei
> dão a mesma ordem de antes. `rulesFor(basketball)` deixou de dar erro; o
> basquete segue fora de `supportedSports`.

### Etapa 2 — Banco: modalidades, súmula e placar por quarto (aditiva)

- Migration só com os valores novos de `team_modality`.
- Linhas em `sport_modalities`, `sport_stat_defs` (`rebounds`) e as regras
  de período de cada modalidade (quantos períodos, prorrogação).
- `games` e `championship_matches`: `set_scores` passa a guardar também os
  quartos do basquete. Os gatilhos olham o esporte: no vôlei, sets
  vencidos; no basquete, a soma dos pontos, conferindo que o jogo terminado
  não está empatado e que a prorrogação só existe depois de um empate.
- Testada num bloco desfeito antes de aplicar; aplicada só com confirmação.

> **Como ficou:** duas migrations. `basketball_modalities` só cria os
> valores `basketball_court` e `basketball_3x3` (aplicada antes, porque
> valor novo de enum não pode ser usado na mesma transação).
> `basketball_quarters` liga as modalidades ao basquete, cria a súmula
> (`points` até 199, `rebounds` e `assists` até 99), a tabela
> `modality_quarter_rules` (4 quartos de 10 min na quadra, 1 período no
> 3x3, prorrogação de 5) e `private.quarters_result`, que confere os
> períodos (inteiros de 0 a 199, prorrogação só depois de empate) e devolve
> a soma. Os gatilhos `apply_game_sets` e `apply_match_sets` passam a olhar
> o esporte: no basquete, o placar é a soma dos quartos, sem melhor de e
> sem pênaltis. A partida em andamento (ou empatada à espera da
> prorrogação) vale, como no vôlei. Testada num bloco desfeito: soma,
> prorrogação, 3x3, valores inválidos, time só com modalidades do basquete,
> jogo, campeonato, e o vôlei e o futebol iguais.

### Etapa 3 — Placar por quarto (app e site)

- O placar ao vivo do vôlei (`LiveSetsScore` e o do site) passa a servir
  aos dois esportes: no basquete, lança quarto a quarto, mostra a soma em
  destaque e a lista dos quartos; empatado no fim do 4º, oferece a
  prorrogação.
- O botão Lance continua escondido (o basquete não tem lances ao vivo).

> **Como ficou:** o lançamento em sets do vôlei (`sets_sheet.dart` no app,
> `sets-form.tsx` no site) passou a servir aos dois esportes, pelas regras:
> no basquete, o título é "Placar por quarto", cada linha tem o nome do
> período ("1º quarto", "Tempo normal" no 3x3, "Prorrogação"), o botão
> "Adicionar prorrogação" só aparece com o tempo normal empatado, os campos
> aceitam até 199 e o placar final exige o tempo normal completo e sem
> empate. O placar ao vivo mostra a soma em "pontos", os quartos e o aviso
> "Empatado: vai para a prorrogação". `SportRules.hasPeriodScores` (app) e
> `hasPeriodScores` (site) trocaram os `rules.sets != null` do card do
> Início, do card do jogo e da página do jogo. Mensagens novas para
> `quarters_invalid` e `quarters_not_for_modality`. No app, os botões de
> adicionar e tirar o último quebram a linha quando não cabem (o teste
> pegou "Adicionar prorrogação" estourando a largura). Sem time de basquete
> liberado, a tela só foi vista pelos testes de widget.

### Etapa 4 — Campeonato do basquete (app e site)

- Classificação 2/1/0 com confronto direto, saldo de cestas e cestas pró.
- Resultado do campeonato lançado por quarto; mata-mata sem pênaltis (o
  empate vai para a prorrogação).
- Sem suspensão por cartão.

> **Como ficou:** o lançamento do resultado do campeonato (app e site) usa o
> mesmo editor por período: no basquete, os quartos, com a partida
> terminada e a prorrogação só com empate. O placar do jogo sai de
> `SportRules.periodsResult` (app) / `periodsResult` (site): sets vencidos
> no vôlei, a soma no basquete — no site, a ação do campeonato contava
> sets vencidos para avançar o mata-mata e agora usa a soma no basquete.
> A classificação já usava `basketballStandings` (2/1 e confronto direto);
> as siglas saíram das regras: SG (futebol), SS (vôlei) e SC (basquete) no
> app; no site, GP/GC/SG, SP/SC/SS e PP/PC/SC. A descrição do mata-mata vem
> de `knockoutDescription` ("empate vai para a prorrogação" no basquete).
> A suspensão por cartão já não aparecia (o basquete não tem cartão).

### Etapa 5 — Súmula e rankings do basquete (app e site)

- Súmula com pontos, rebotes e assistências; rankings do time e do
  campeonato (cestinha, reboteiro, garçom).
- Totais do jogador pela súmula genérica (já servem ao basquete; conferir
  com testes).

> **Como ficou:** a súmula e os rankings já eram genéricos (saem de
> `rules.stats` e `rules.rankings`). O que faltava: as **assistências** do
> basquete só existem na súmula genérica (`stats`), porque a coluna
> `assists` é sincronizada só no futebol. App (`statsTotal` nos totais do
> atleta e do campeonato) e site (`columnValue`, `totalValue` e a súmula)
> passaram a ler `stats` primeiro e a coluna só como reserva — no futebol
> os dois números são iguais desde a migration `sport_stats`. Os pontos do
> basquete vão até 199 por jogo, como no banco. A aba Jogos mostra a bola
> de basquete. Conferido num bloco desfeito no banco: súmula com pontos,
> rebotes e assistências, recusa de gol e de 200 pontos, `add_player_stat`
> parando em 199 e `team_player_totals` somando tudo em `stats`. Os fundos
> de banner temáticos do basquete ficam para depois (o basquete usa os
> fundos comuns).

### Etapa 6 — Liberar o basquete

- `supportedSports` ganha o basquete (app e site); o card de esporte
  aparece sozinho.
- Nova versão do app (`0.1.0+8`, ainda não publicada, ou a próxima) e
  versão mínima exigindo ela.
- Textos da loja e do site promocional.
- **Ordem da liberação:** publicar o app nas lojas → subir a versão mínima
  → mergear o site.

> **Como ficou:** como o build `0.1.0+8` (com o vôlei) ainda não tinha ido
> para a loja, o basquete entrou nele: uma versão só com vôlei e basquete,
> e a versão mínima sobe para 8 depois de publicar. `supportedSports` ganhou
> o basquete no app e no site; os cards de esporte passam a ter três
> opções (no site, a grade virou de três colunas). Os testes que diziam
> "basquete ainda não liberado" passaram a dizer "liberado". A ficha do
> Google Play cita o basquete (Quadra e 3x3, placar por quarto) e o FAQ do
> site promocional também; o selo do topo já tinha virado "Esporte amador,
> do jeito certo". **Ordem da liberação:** (1) publicar o +8 nas lojas;
> (2) `update public.app_versions set min_build = 8 where platform =
> 'android';` (3) só então mergear o site, que vai ao ar na hora.

## Verificação de cada PR

- `flutter analyze`, `flutter test`, `npm test`, `tsc`, `lint` e
  `npm run build` passando.
- Migrations testadas num bloco desfeito no banco antes de aplicar, e
  aplicadas só com confirmação.
- O futebol e o vôlei continuam iguais: os testes deles não mudam.
- Cada etapa com tela nova é conferida no celular e no navegador.
