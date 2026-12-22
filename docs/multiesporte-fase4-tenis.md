# Multiesporte — Fase 4: tênis

## Objetivo

Liberar o **tênis** no SportLeague (app Flutter, `sportleague-web` e banco),
do mesmo jeito que o vôlei (`docs/multiesporte-fase2-volei.md`) e o basquete
(`docs/multiesporte-fase3-basquete.md`), e depois os dois formatos que só o
tênis pede: o **interclubes** (confronto com várias partidas) e o **ranking
interno** (os atletas do time jogando entre si).

**Critério de pronto:** um administrador cria um time de tênis, marca
partidas de simples e duplas e campeonatos, escolhe o formato da partida,
lança o placar set a set (com tie-break, W.O. e desistência) e a súmula, e vê
a classificação e os rankings. Depois, monta confrontos entre equipes e o
ranking interno do time. Futebol, vôlei e basquete continuam iguais.

## Como o tênis funciona (pesquisa)

### Pontuação

| Parte | Regra | Fonte |
|---|---|---|
| Game | 15, 30, 40 e game. Em 40x40 (iguais), dois pontos seguidos (vantagem). | ITF, regra 5a |
| No-ad | Em 40x40, um ponto só decide; quem recebe escolhe o lado. | ITF, apêndice VI |
| Set | 6 games com 2 de diferença; em 6x6, tie-break. | ITF, regra 6b |
| Tie-break | 7 pontos com 2 de diferença. O set termina 7x6. | ITF, regra 5b |
| Partida | Melhor de 3 ou melhor de 5 sets. | ITF, regra 7 |
| Super tie-break | *Match tie-break* de 10 pontos (2 de diferença) **no lugar** do set decisivo. Existe também o de 7. | ITF, apêndice VI |
| Set curto | 4 games com 2 de diferença; tie-break em 4x4 (ou, se o organizador quiser, em 3x3). | ITF, apêndice VI |

Placares possíveis de um set normal: 6x0 a 6x4, 7x5 e 7x6. De um set curto:
4x0 a 4x2, 5x3 e 5x4.

### Formatos de campeonato

| Formato | Como é | Fonte |
|---|---|---|
| Torneio aberto | 3 ou 4 tenistas: todos contra todos. 5 ou mais: eliminatória simples. | FPT, Torneios Abertos 2024, art. 9 |
| Partida do torneio | Melhor de 3, com o 3º set em super tie-break de 10, inclusive na final. | FPT 2024, art. 10.2 |
| Interclubes de simples | Confronto de **2 simples** e, empatado, **1 dupla**. Na categoria Especial, **4 simples** e 1 dupla. | FPT, Interclubes 2026, arts. 16.1 e 16.12 |
| Interclubes de duplas | Confronto de **2 duplas** e, empatado, uma 3ª, com formação diferente das iniciais. | FPT, Interclubes 2026 (duplas), arts. 16.1 e 16.6.2 |
| Fase do interclubes | 3 equipes: todos contra todos. 4 ou mais: eliminatória simples. | FPT 2026, art. 11 |
| Barragem | O ranking do clube é dividido em faixas; o tenista desafia adversários da própria faixa. | Ranking da USP (resumo da busca) |

A Federação Paulista (FPT) é a referência das regras de classificação. Outras
federações e clubes têm regulamentos próprios.

### Classificação e desempate (FPT)

1. Número de vitórias.
2. Saldo de sets (no interclubes, antes dele, o saldo de partidas).
3. Saldo de games.
4. Confronto direto, **só se forem dois empatados**.
5. Sorteio.

O super tie-break conta como **um set** no saldo de sets e **um game** no
saldo de games.

### W.O. e desistência (FPT)

- **W.O.**: vale 2x0, com 6/3 e 6/3. No grupo, quem perde por W.O. é
  eliminado.
- **Desistência**: o vencedor leva os games que faltavam. Ganhando por 6/3 e
  2/1, o resultado para o desempate é 6/3 e 6/1.

## Decisões

| Tema | Decisão |
|---|---|
| Modalidades | **Simples** (1x1) e **Duplas** (2x2), novas e só do tênis. |
| Formatos da partida | **Super tie-break** no 3º set (padrão), **3 sets completos**, **sets curtos** (com super tie-break), **set único** e **melhor de 5**. |
| No-ad | Opção à parte, em qualquer formato. É informação da partida: não muda os placares possíveis. |
| Placar | Set a set, em **games**. O placar do jogo é o de **sets vencidos**, como no vôlei. No 7x6, os pontos do tie-break são opcionais. |
| Empate | Não existe. O mata-mata não precisa de pênaltis nem de prorrogação. |
| Súmula | **Aces**, **winners** e **duplas faltas**, mais quem jogou e o craque. Rankings: aces e winners. |
| Classificação | Critérios da FPT, acima. Vitória vale **1 ponto** e derrota **0**, para a ordem ser a do número de vitórias. O sorteio fica como o nome, igual aos outros esportes. |
| Relógio | Não tem. |
| Escalação | Titulares: 1 em Simples, 2 em Duplas. Sem desenho em campo. |
| Posições | Simples: Fundo de quadra, Saque e voleio, Completo. Duplas: Lado direito e Lado esquerdo. |
| Duplas mistas | O time hoje é masculino ou feminino. A mista precisa de uma opção nova de gênero, e fica para uma fase própria. |

## O que já existe

- Apps preparados para esportes desconhecidos e **versão mínima**
  (`app_versions`): um app antigo esconde o tênis, sem quebrar.
- Placar por período (`set_scores`), súmula genérica (`stats`), saldo dentro
  dos sets (`pointDifference`) e confronto direto (`headToHead`).
- Pontos corridos, mata-mata, grupos + mata-mata e liga + mata-mata: cobrem os
  formatos dos torneios abertos.

## Riscos

1. **`best_of` só aceita 3 e 5** e só no vôlei. O tênis ganha a coluna
   `match_format`; o `best_of` não muda.
2. **O super tie-break infla o saldo de games.** Somado direto, 10x8 daria 10
   games. A classificação o conta como 1x0.
3. **W.O. e desistência não existem em nenhum esporte.** No tênis são comuns
   demais para ficar de fora. O resultado é gravado à parte
   (`result_type`), e não como um 6/3 6/3 que ninguém jogou.
4. **O interclubes quebra "um jogo, um placar".** Cada confronto tem várias
   partidas. Elas ficam numa tabela filha, e o placar do jogo é o de partidas
   vencidas.
5. **O ranking interno não é entre times.** Precisa de tabelas próprias. Os
   campeonatos de hoje continuam só de times.
6. **Site no ar antes do app.** Mesma ordem dos outros: loja, versão mínima e
   só então o site.

## Etapas

Cada etapa é um PR (no app, no site ou nos dois). Até a Etapa 7, nada do tênis
aparece para o usuário.

### Etapa 1 — Regras do tênis (app e site, sem liberar)

- `tennisRules` e `tennisStandings` em `sport_rules.dart` e `rules.ts`, com as
  decisões acima; `MatchFormat` e o placar em games.
- Desempate `headToHeadPair` (confronto direto só com dois empatados) e o
  super tie-break valendo um game.
- O tênis fica fora de `supportedSports`.

> **Como ficou:** no app, `MatchFormat` (os cinco formatos, com a chave do
> banco) e `GameSetRules` (`isFinishedSet`, `isFinishedTieBreak`, `progress`,
> `matchResult`), em `SportRules.games`; no site, `matchFormats`,
> `gameSetsProgress` e `gameSetsResult`. `StandingsRules.setCount` faz o super
> tie-break valer um game: um set em games nunca chega a 10, então 10 ou mais
> só pode ser super tie-break. As telas ainda não oferecem o formato nem
> lançam o placar do tênis (Etapa 3).

### Etapa 2 — Banco: modalidades, súmula e placar (aditiva)

- Migration A: `tennis` em `sport_type` (ainda não existe lá) e
  `tennis_singles` / `tennis_doubles` em `team_modality`.
- Migration B: `sport_modalities`, `sport_stat_defs` (`aces`, `winners`,
  `double_faults`), `match_format` e `no_ad` em `games` e `championships`,
  `tie_breaks` (pontos do tie-break de cada set) e os gatilhos
  `apply_game_sets` / `apply_match_sets` conferindo o placar do tênis.
- Testada antes de aplicar; aplicada só com confirmação.

> **Como ficou:** `tennis_modalities` só cria os valores de enum.
> `tennis_sets` cria a súmula, a tabela `match_formats` (os cinco formatos),
> as colunas `match_format` e `no_ad` (jogos e campeonatos) e `tie_breaks`
> (jogos e jogos de campeonato: um item por set, com os pontos de quem perdeu
> o tie-break, ou nulo) e `private.tennis_result`, que confere os sets e
> devolve os vencidos. Sem formato, vale o super tie-break. A sincronia entre
> o jogo do time e o do campeonato leva o formato, o no-ad e os tie-breaks, e
> a página pública também os devolve. Testadas num Postgres local (PGlite) com
> todas as migrations do repositório: 55 verificações, com o futebol, o vôlei
> e o basquete iguais. As funções alteradas foram comparadas com as da
> produção antes. `team_profile_stats` ainda soma o super tie-break inteiro
> em `points_for`: acertar na Etapa 6.

### Etapa 3 — Placar set a set (app e site)

- Escolha do formato e do no-ad ao marcar o jogo.
- Lançamento em games, com o super tie-break e os pontos do tie-break
  ("7-6(5)").

> **Como ficou:** o formulário do jogo tem "Formato da partida" (com a
> descrição) e "Sem vantagem (no-ad)"; o cartão e os detalhes mostram os dois.
> O mesmo editor de sets serve ao jogo e ao campeonato: no 7x6 (ou 5x4) pede
> os pontos de quem perdeu o tie-break, opcionais; empatado, oferece o super
> tie-break; com vencedor, não oferece outro set. As mensagens dizem qual set
> está errado (`GameSetRules.problem` / `gameSetsProblem`). O placar vai
> sempre com `tie_breaks` junto, para não sobrar o de um placar antigo. O
> campeonato já lê o formato, mas a escolha no cadastro é da Etapa 5; até lá
> vale o super tie-break.

### Etapa 4 — W.O. e desistência (app, site e banco)

- `result_type` (normal, W.O., desistência) e o lado vencedor, em jogos e
  campeonatos. Contagem da FPT para o tênis.
- Feito para servir aos outros esportes depois (no basquete, o W.O. vale 0).

> **Como ficou:** a migration `walkover_retirement` cria `result_type`
> (`normal`, `walkover`, `retirement`), `winner_side` (`team`/`opponent` em
> `games`, `home`/`away` em `championship_matches`) e `counted_sets`.
> `set_scores` guarda só o que foi jogado; `counted_sets`, calculado pelo
> banco, é o que conta na classificação. No W.O., 6/3 em cada set; no set
> curto, que a FPT não define, 4/2. Na desistência, o vencedor leva os games
> que faltavam. No **grupo**, quem perde por W.O. fica por último e não se
> classifica entre os melhores colocados; nos pontos corridos, não elimina. Os
> outros esportes recusam W.O. no banco, e as telas deles não mandam as colunas
> novas. **Ordem:** aplicar a migration antes do site. Na Etapa 6,
> `team_profile_stats` precisa usar `counted_sets`.

### Etapa 5 — Campeonato do tênis (app e site)

- Formato da partida no cadastro do campeonato, classificação da FPT e
  mata-mata sem empate.
- Sugestão do formato pelo número de inscritos: 3 ou 4, todos contra todos; 5
  ou mais, mata-mata.
- Hoje o mata-mata puro exige 4, 8, 16 ou 32 times. Com outro número, sorteio
  com folgas (*byes*) na primeira fase.

> **Como ficou:** sem migration, porque o banco já aceitava o formato no
> campeonato. `knockoutByes` nas regras do esporte liga as folgas, só no tênis:
> mata-mata a partir de 3 inscritos, com as folgas da primeira fase no sorteio.
> Futebol, vôlei e basquete continuam exigindo 4, 8, 16 ou 32. A sugestão de
> formato aparece no cadastro e, com os confirmados, antes de gerar a tabela;
> ela não bloqueia.

### Etapa 6 — Súmula e rankings (app e site)

- Aces, winners e duplas faltas; rankings do time e do campeonato.
- `team_profile_stats`: o super tie-break vale um game em `points_for`.
- Fundos de banner do tênis (quadra, rede, bola, raquete).

### Etapa 7 — Liberar o tênis

- `supportedSports` ganha o tênis; textos da loja e do site promocional.
- **Ordem:** publicar o app → subir a versão mínima → mergear o site.

### Etapa 8 — Interclubes (confronto entre equipes)

- Tabela com as partidas do confronto: ordem, simples ou dupla, atletas dos
  dois lados, formato e placar.
- Modelos: 2 simples + dupla de desempate (padrão), 4 simples + dupla, 2 duplas
  + dupla de desempate e personalizado.
- O placar do confronto é o de partidas vencidas. Na classificação, entra o
  saldo de partidas antes do saldo de sets.
- Vale em amistosos e campeonatos.

### Etapa 9 — Ranking interno do time

- Ranking dos atletas do time, com partidas de simples e duplas entre eles.
- Dois modos: **todos contra todos** por temporada e **barragem** (o atleta
  desafia quem está perto dele no ranking e, se vence, toma a posição).
- W.O. com limite por temporada, definido pelo administrador.

## Verificação de cada PR

- `flutter analyze`, `flutter test`, `npm test`, `tsc`, `lint` e
  `npm run build` passando.
- Migrations testadas num bloco desfeito e aplicadas só com confirmação.
- Os testes do futebol, do vôlei e do basquete não mudam.
- Cada etapa com tela nova é conferida no celular e no navegador.

## Fontes

- [ITF — Rules of Tennis 2026](https://www.itftennis.com/media/7221/2026-rules-of-tennis-english.pdf)
- [FPT — Regulamento de Torneios Abertos 2024](https://www.tenispaulista.com.br/wp-content/uploads/2024/05/REGULAMENTO-DE-TORNEIOS-ABERTOS-2024.pdf)
- [FPT — Interclubes de Simples e Duplas 2026](https://www.tenispaulista.com.br/wp-content/uploads/2026/03/REGULAMENTO-INTERCLUBES-DE-SIMPLES-E-DUPLAS-2026.pdf)
- [USP — Regulamento do Ranking de Tênis de Campo](https://cepe.usp.br/wp-content/uploads/Regulamento-do-Ranking-de-Tenis-de-Campo-da-USP.pdf)
