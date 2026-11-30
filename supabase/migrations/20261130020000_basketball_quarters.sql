-- Basquete no banco (Etapa 2 da Fase 3 do multiesporte,
-- docs/multiesporte-fase3-basquete.md): modalidades, súmula e placar por
-- quarto.
--
-- Tudo aditivo. O placar de cada quarto vai em `set_scores` (a mesma coluna
-- dos sets do vôlei); no basquete, `team_score` / `opponent_score` (jogo) e
-- `home_score` / `away_score` (jogo de campeonato) são a SOMA dos quartos,
-- calculada aqui. Futebol e vôlei continuam iguais.

-- 1. Modalidades e estatísticas do basquete.
insert into public.sport_modalities (modality, sport) values
  ('basketball_court', 'basketball'),
  ('basketball_3x3', 'basketball');

insert into public.sport_stat_defs (sport, key, kind, max_value, sort) values
  ('basketball', 'points', 'count', 199, 1),
  ('basketball', 'rebounds', 'count', 99, 2),
  ('basketball', 'assists', 'count', 99, 3);

-- 2. Períodos do tempo normal por modalidade (as mesmas regras do app e do
-- site): 4 quartos na quadra, 1 período no 3x3; empatado no fim, quantas
-- prorrogações forem precisas.
create table public.modality_quarter_rules (
  modality public.team_modality primary key,
  regular_periods smallint not null check (regular_periods between 1 and 8),
  period_minutes smallint not null check (period_minutes between 1 and 60),
  overtime_minutes smallint not null check (overtime_minutes between 1 and 60)
);

insert into public.modality_quarter_rules
  (modality, regular_periods, period_minutes, overtime_minutes)
values
  ('basketball_court', 4, 10, 5),
  ('basketball_3x3', 1, 10, 5);

alter table public.modality_quarter_rules enable row level security;

create policy "Todos veem as regras de quartos"
on public.modality_quarter_rules for select
to anon, authenticated
using (true);

-- 3. Confere os períodos e devolve a soma de cada lado ([a, b]). Cada
-- período é [a, b], inteiros de 0 a 199; prorrogação (depois do tempo
-- normal) só se estava empatado antes dela. A partida pode estar em
-- andamento (o tempo normal ainda não acabou) ou à espera da prorrogação.
create or replace function private.quarters_result(
  p_modality public.team_modality,
  p_periods jsonb
)
returns int[]
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r public.modality_quarter_rules;
  v_number int := 0;
  v_period jsonb;
  v_sum_a int := 0;
  v_sum_b int := 0;
begin
  select * into r from public.modality_quarter_rules where modality = p_modality;
  if not found then
    raise exception 'quarters_not_for_modality' using errcode = '22023';
  end if;
  if p_periods is null then
    return null;
  end if;

  for v_period in select value from jsonb_array_elements(p_periods) loop
    v_number := v_number + 1;
    if v_number > 20
       or jsonb_typeof(v_period) <> 'array' or jsonb_array_length(v_period) <> 2
       or jsonb_typeof(v_period -> 0) <> 'number'
       or jsonb_typeof(v_period -> 1) <> 'number' then
      raise exception 'quarters_invalid' using errcode = '22023';
    end if;
    if (v_period ->> 0)::numeric <> trunc((v_period ->> 0)::numeric)
       or (v_period ->> 1)::numeric <> trunc((v_period ->> 1)::numeric)
       or (v_period ->> 0)::numeric not between 0 and 199
       or (v_period ->> 1)::numeric not between 0 and 199 then
      raise exception 'quarters_invalid' using errcode = '22023';
    end if;
    -- Prorrogação só depois de um empate.
    if v_number > r.regular_periods and v_sum_a <> v_sum_b then
      raise exception 'quarters_invalid' using errcode = '22023';
    end if;
    v_sum_a := v_sum_a + (v_period ->> 0)::int;
    v_sum_b := v_sum_b + (v_period ->> 1)::int;
  end loop;

  return array[v_sum_a, v_sum_b];
end;
$$;
revoke execute on function private.quarters_result(public.team_modality, jsonb) from public, anon;
grant execute on function private.quarters_result(public.team_modality, jsonb) to authenticated;

-- 4. Jogos: no vôlei, melhor de e placar pelos sets; no basquete, placar
-- pela soma dos quartos (sem melhor de); no futebol, nada disso.
create or replace function private.apply_game_sets()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_sport public.sport_type;
  v_result int[];
begin
  select sm.sport into v_sport
    from public.sport_modalities sm where sm.modality = new.modality;

  if v_sport is distinct from 'volleyball' and new.best_of is not null then
    raise exception 'sets_not_for_sport' using errcode = '22023';
  end if;

  if v_sport = 'basketball' then
    v_result := private.quarters_result(new.modality, new.set_scores);
  elsif v_sport = 'volleyball' then
    if new.best_of is null then
      select default_best_of into new.best_of
        from public.modality_set_rules where modality = new.modality;
    end if;
    v_result := private.sets_result(new.modality, new.best_of, new.set_scores);
  else
    if new.set_scores is not null then
      raise exception 'sets_not_for_sport' using errcode = '22023';
    end if;
    return new;
  end if;

  if v_result is null then
    -- Sem sets (ou quartos) lançados: sem placar.
    if new.team_score is not null or new.opponent_score is not null then
      raise exception 'sets_required' using errcode = '22023';
    end if;
  else
    new.team_score := v_result[1];
    new.opponent_score := v_result[2];
  end if;
  return new;
end;
$$;

-- 5. Jogos de campeonato: no vôlei e no basquete, placar pelos períodos e
-- sem pênaltis (no basquete, o empate vai para a prorrogação).
create or replace function private.apply_match_sets()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.championships;
  v_sport public.sport_type;
  v_result int[];
begin
  select * into c from public.championships where id = new.championship_id;
  select sm.sport into v_sport
    from public.sport_modalities sm where sm.modality = c.modality;

  if v_sport is distinct from 'volleyball' and v_sport is distinct from 'basketball' then
    if new.set_scores is not null then
      raise exception 'sets_not_for_sport' using errcode = '22023';
    end if;
    return new;
  end if;

  if new.home_penalties is not null or new.away_penalties is not null then
    raise exception 'sets_no_penalties' using errcode = '22023';
  end if;
  if v_sport = 'basketball' then
    v_result := private.quarters_result(c.modality, new.set_scores);
  else
    v_result := private.sets_result(c.modality, c.best_of, new.set_scores);
  end if;
  if v_result is null then
    if new.home_score is not null or new.away_score is not null then
      raise exception 'sets_required' using errcode = '22023';
    end if;
  else
    new.home_score := v_result[1];
    new.away_score := v_result[2];
  end if;
  return new;
end;
$$;
