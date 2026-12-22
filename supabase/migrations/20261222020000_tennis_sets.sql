-- Tênis no banco (Etapa 2 da Fase 4 do multiesporte,
-- docs/multiesporte-fase4-tenis.md): súmula, formato da partida e placar em
-- games.
--
-- Tudo aditivo. Os games de cada set vão em `set_scores` (a mesma coluna do
-- vôlei) e o placar do jogo é o de sets vencidos, calculado aqui. Futebol,
-- vôlei e basquete continuam iguais: neles, `match_format` e `tie_breaks`
-- ficam nulos e `no_ad`, falso.

-- 1. Modalidades e estatísticas do tênis.
insert into public.sport_modalities (modality, sport) values
  ('tennis_singles', 'tennis'),
  ('tennis_doubles', 'tennis');

insert into public.sport_stat_defs (sport, key, kind, max_value, sort) values
  ('tennis', 'aces', 'count', 99, 1),
  ('tennis', 'winners', 'count', 199, 2),
  ('tennis', 'double_faults', 'count', 99, 3);

-- 2. Formatos da partida (os mesmos do app e do site): sets até
-- games_per_set, com tie-break no empate; com super_tie_break, o set decisivo
-- dá lugar a um tie-break até 10.
create table public.match_formats (
  key text primary key,
  best_of smallint not null check (best_of in (1, 3, 5)),
  games_per_set smallint not null check (games_per_set between 1 and 9),
  super_tie_break boolean not null,
  sort smallint not null
);

insert into public.match_formats
  (key, best_of, games_per_set, super_tie_break, sort)
values
  ('super_tiebreak', 3, 6, true, 1),
  ('full_sets', 3, 6, false, 2),
  ('short_sets', 3, 4, true, 3),
  ('single_set', 1, 6, false, 4),
  ('best_of_five', 5, 6, false, 5);

alter table public.match_formats enable row level security;

create policy "Todos veem os formatos de partida"
on public.match_formats for select
to anon, authenticated
using (true);

-- 3. Colunas novas. tie_breaks tem um item por set: os pontos de quem perdeu
-- o tie-break (o 5 de "7-6(5)") ou nulo; é opcional e não muda com o lado de
-- quem olha.
alter table public.games
  add column match_format text references public.match_formats (key),
  add column no_ad boolean not null default false,
  add column tie_breaks jsonb
    check (tie_breaks is null or jsonb_typeof(tie_breaks) = 'array');

alter table public.championships
  add column match_format text references public.match_formats (key),
  add column no_ad boolean not null default false;

alter table public.championship_matches
  add column tie_breaks jsonb
    check (tie_breaks is null or jsonb_typeof(tie_breaks) = 'array');

-- 4. Confere os sets e devolve os sets vencidos de cada lado ([a, b]). Set
-- até 6: 6x0 a 6x4, 7x5 ou 7x6 (até 4: 4x0 a 4x2, 5x3 ou 5x4). Super
-- tie-break: 10 pontos com 2 de diferença. A partida pode estar em andamento.
create or replace function private.tennis_result(
  p_format text,
  p_sets jsonb,
  p_tie_breaks jsonb
)
returns int[]
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  f public.match_formats;
  v_to_win int;
  v_won_a int := 0;
  v_won_b int := 0;
  v_number int := 0;
  v_set jsonb;
  v_tie jsonb;
  v_a int;
  v_b int;
  v_high int;
  v_low int;
begin
  select * into f from public.match_formats where key = p_format;
  if not found then
    raise exception 'games_invalid' using errcode = '22023';
  end if;
  if p_sets is null then
    if p_tie_breaks is not null then
      raise exception 'games_invalid' using errcode = '22023';
    end if;
    return null;
  end if;
  if jsonb_array_length(p_tie_breaks) > jsonb_array_length(p_sets) then
    raise exception 'games_invalid' using errcode = '22023';
  end if;
  v_to_win := f.best_of / 2 + 1;

  for v_set in select value from jsonb_array_elements(p_sets) loop
    v_number := v_number + 1;
    if v_won_a = v_to_win or v_won_b = v_to_win
       or jsonb_typeof(v_set) <> 'array' or jsonb_array_length(v_set) <> 2
       or jsonb_typeof(v_set -> 0) <> 'number'
       or jsonb_typeof(v_set -> 1) <> 'number' then
      raise exception 'games_invalid' using errcode = '22023';
    end if;
    if (v_set ->> 0)::numeric <> trunc((v_set ->> 0)::numeric)
       or (v_set ->> 1)::numeric <> trunc((v_set ->> 1)::numeric)
       or (v_set ->> 0)::numeric not between 0 and 99
       or (v_set ->> 1)::numeric not between 0 and 99 then
      raise exception 'games_invalid' using errcode = '22023';
    end if;
    v_a := (v_set ->> 0)::int;
    v_b := (v_set ->> 1)::int;
    v_high := greatest(v_a, v_b);
    v_low := least(v_a, v_b);
    v_tie := p_tie_breaks -> (v_number - 1);

    if f.super_tie_break and v_number = f.best_of then
      if v_high < 10 or v_high - v_low < 2
         or (v_high > 10 and v_high - v_low <> 2) then
        raise exception 'games_invalid' using errcode = '22023';
      end if;
    elsif not (
      (v_high = f.games_per_set and v_high - v_low >= 2)
      or (v_high = f.games_per_set + 1
          and v_low in (f.games_per_set - 1, f.games_per_set))
    ) then
      raise exception 'games_invalid' using errcode = '22023';
    end if;

    -- Pontos do tie-break: só no set decidido nele (7x6, 5x4).
    if v_tie is not null and jsonb_typeof(v_tie) <> 'null' then
      if jsonb_typeof(v_tie) <> 'number'
         or (f.super_tie_break and v_number = f.best_of)
         or v_low <> f.games_per_set then
        raise exception 'games_invalid' using errcode = '22023';
      end if;
      if (v_tie #>> '{}')::numeric <> trunc((v_tie #>> '{}')::numeric)
         or (v_tie #>> '{}')::numeric not between 0 and 99 then
        raise exception 'games_invalid' using errcode = '22023';
      end if;
    end if;

    if v_a > v_b then
      v_won_a := v_won_a + 1;
    else
      v_won_b := v_won_b + 1;
    end if;
  end loop;

  return array[v_won_a, v_won_b];
end;
$$;
revoke execute on function private.tennis_result(text, jsonb, jsonb) from public, anon;
grant execute on function private.tennis_result(text, jsonb, jsonb) to authenticated;

-- 5. Jogos: no tênis, o formato (super tie-break se não vier) e o placar em
-- sets vencidos; nos outros esportes, o mesmo de antes.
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
  if v_sport is distinct from 'tennis'
     and (new.match_format is not null or new.no_ad or new.tie_breaks is not null) then
    raise exception 'games_not_for_sport' using errcode = '22023';
  end if;

  if v_sport = 'basketball' then
    v_result := private.quarters_result(new.modality, new.set_scores);
  elsif v_sport = 'tennis' then
    new.match_format := coalesce(new.match_format, 'super_tiebreak');
    v_result := private.tennis_result(new.match_format, new.set_scores, new.tie_breaks);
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

drop trigger games_apply_sets on public.games;
create trigger games_apply_sets
before insert or update of modality, best_of, set_scores, team_score,
  opponent_score, match_format, no_ad, tie_breaks
on public.games
for each row execute function private.apply_game_sets();

-- 6. Campeonatos: melhor de só no vôlei; formato e no-ad só no tênis.
create or replace function private.apply_championship_best_of()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_sport public.sport_type;
begin
  select sm.sport into v_sport
    from public.sport_modalities sm where sm.modality = new.modality;
  if v_sport is distinct from 'volleyball' then
    if new.best_of is not null then
      raise exception 'sets_not_for_sport' using errcode = '22023';
    end if;
  elsif new.best_of is null then
    select default_best_of into new.best_of
      from public.modality_set_rules where modality = new.modality;
  end if;
  if v_sport = 'tennis' then
    new.match_format := coalesce(new.match_format, 'super_tiebreak');
  elsif new.match_format is not null or new.no_ad then
    raise exception 'games_not_for_sport' using errcode = '22023';
  end if;
  return new;
end;
$$;

drop trigger championships_apply_best_of on public.championships;
create trigger championships_apply_best_of
before insert or update of modality, best_of, match_format, no_ad
on public.championships
for each row execute function private.apply_championship_best_of();

-- 7. Jogos de campeonato: no vôlei, no basquete e no tênis, placar pelos
-- períodos e sem pênaltis.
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

  if v_sport is distinct from 'tennis' and new.tie_breaks is not null then
    raise exception 'games_not_for_sport' using errcode = '22023';
  end if;
  if v_sport is null or v_sport not in ('volleyball', 'basketball', 'tennis') then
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
  elsif v_sport = 'tennis' then
    v_result := private.tennis_result(c.match_format, new.set_scores, new.tie_breaks);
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

drop trigger championship_matches_apply_sets on public.championship_matches;
create trigger championship_matches_apply_sets
before insert or update of set_scores, home_score, away_score, home_penalties,
  away_penalties, tie_breaks
on public.championship_matches
for each row execute function private.apply_match_sets();

-- 8. O time do jogo de campeonato também lança os pontos do tie-break.
create or replace function private.check_championship_game()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  editable constant text[] := array[
    'team_score', 'opponent_score', 'set_scores', 'tie_breaks',
    'match_phase', 'clock_started_at', 'clock_elapsed', 'period_minutes', 'updated_at'
  ];
begin
  if tg_op = 'INSERT' then
    if pg_trigger_depth() < 2 then
      raise exception 'championship games come from the championship';
    end if;
    new.status := 'scheduled';
    new.canceled_by_team_id := null;
    new.cancel_reason := null;
    return new;
  end if;
  if pg_trigger_depth() > 1 then
    return new;
  end if;
  if (to_jsonb(new) - editable) is distinct from (to_jsonb(old) - editable) then
    raise exception 'championship games are managed by the organizer';
  end if;
  if (new.team_score is null) <> (new.opponent_score is null) then
    raise exception 'both scores are required';
  end if;
  if new.team_score < 0 or new.opponent_score < 0 then
    raise exception 'scores cannot be negative';
  end if;
  return new;
end;
$$;

-- 9. Sincronia jogo de campeonato -> jogo do time: leva também o formato, o
-- no-ad e os tie-breaks.
create or replace function private.sync_championship_game()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.championships;
  home public.championship_teams;
  away public.championship_teams;
  host public.championship_teams;
  rival public.championship_teams;
  home_side boolean;
  game_id uuid;
  host_score smallint;
  rival_score smallint;
  host_sets jsonb;
begin
  select id into game_id from public.games where championship_match_id = new.id;

  if new.home_id is not null and new.away_id is not null then
    select * into home from public.championship_teams where id = new.home_id;
    select * into away from public.championship_teams where id = new.away_id;
  end if;

  if new.scheduled_at is null
     or home.id is null or away.id is null
     or (home.team_id is null and away.team_id is null) then
    if game_id is not null then
      delete from public.games where id = game_id;
    end if;
    return new;
  end if;

  select * into c from public.championships where id = new.championship_id;
  home_side := home.team_id is not null;
  host := case when home_side then home else away end;
  rival := case when home_side then away else home end;
  host_score := case when home_side then new.home_score else new.away_score end;
  rival_score := case when home_side then new.away_score else new.home_score end;
  host_sets := case when home_side then new.set_scores
                    else private.flip_sets(new.set_scores) end;

  if game_id is null then
    insert into public.games (
      team_id, opponent, scheduled_at, type, modality, opponent_team_id,
      opponent_guest_id, host_is_home, venue_id, team_score, opponent_score,
      championship_match_id, best_of, set_scores, match_format, no_ad,
      tie_breaks
    ) values (
      host.team_id, rival.name, new.scheduled_at, 'championship', c.modality,
      rival.team_id, rival.guest_team_id, home_side, new.venue_id,
      host_score, rival_score, new.id, c.best_of, host_sets,
      c.match_format, c.no_ad, new.tie_breaks
    );
  else
    update public.games set
      team_id = host.team_id,
      opponent = rival.name,
      scheduled_at = new.scheduled_at,
      modality = c.modality,
      opponent_team_id = rival.team_id,
      opponent_guest_id = rival.guest_team_id,
      host_is_home = home_side,
      venue_id = new.venue_id,
      team_score = host_score,
      opponent_score = rival_score,
      best_of = c.best_of,
      set_scores = host_sets,
      match_format = c.match_format,
      no_ad = c.no_ad,
      tie_breaks = new.tie_breaks
    where id = game_id
      and (team_id, opponent, scheduled_at, opponent_team_id, opponent_guest_id,
           host_is_home, venue_id, team_score, opponent_score, best_of,
           set_scores, match_format, no_ad, tie_breaks)
          is distinct from
          (host.team_id, rival.name, new.scheduled_at, rival.team_id,
           rival.guest_team_id, home_side, new.venue_id, host_score,
           rival_score, c.best_of, host_sets, c.match_format, c.no_ad,
           new.tie_breaks);
  end if;
  return new;
end;
$$;

-- 10. Sincronia jogo do time -> jogo de campeonato, com os tie-breaks.
create or replace function private.sync_game_to_championship()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if pg_trigger_depth() > 1
     or (new.team_score is not distinct from old.team_score
         and new.opponent_score is not distinct from old.opponent_score
         and new.set_scores is not distinct from old.set_scores
         and new.tie_breaks is not distinct from old.tie_breaks) then
    return new;
  end if;
  update public.championship_matches set
    home_score = case when new.host_is_home then new.team_score else new.opponent_score end,
    away_score = case when new.host_is_home then new.opponent_score else new.team_score end,
    set_scores = case when new.host_is_home then new.set_scores
                      else private.flip_sets(new.set_scores) end,
    tie_breaks = new.tie_breaks,
    home_penalties = null,
    away_penalties = null
  where id = new.championship_match_id;
  return new;
end;
$$;

-- 11. Página pública do campeonato: formato, no-ad e tie-breaks.
create or replace function public.public_championship(p_slug text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with c as (
    select * from public.championships where public_slug = p_slug and public_enabled
  ),
  entries as (
    select ct.id, ct.name, ct.status, ct.group_label, coalesce(t.logo_url, ct.logo_url) as logo_url,
           ct.guest_team_id is not null as guest, ct.created_at
    from public.championship_teams ct join c on c.id = ct.championship_id
    left join public.teams t on t.id = ct.team_id
    where ct.status <> 'declined'
  ),
  matches as (
    select m.id, m.stage, m.round, m.slot, m.group_label, m.home_id, m.away_id, m.scheduled_at,
           m.home_score, m.away_score, m.home_penalties, m.away_penalties, m.set_scores, m.tie_breaks,
           v.name as venue_name, v.city as venue_city, v.state as venue_state,
           private.public_match_live(m.id) as live
    from public.championship_matches m join c on c.id = m.championship_id
    left join public.venues v on v.id = m.venue_id
  ),
  players as (
    select coalesce(nullif(pr.nickname, ''), a.name) as name, t.name as team_name, t.logo_url,
           sum(s.goals)::integer as goals, sum(s.assists)::integer as assists, count(*)::integer as games,
           (count(*) filter (where s.best_player))::integer as best_player,
           private.jsonb_sum(s.stats) as stats
    from c
    join public.championship_matches m on m.championship_id = c.id
    join public.games g on g.championship_match_id = m.id
    join public.game_player_stats s on s.game_id = g.id
    join public.team_players a on a.id = s.athlete_id
    left join public.profiles pr on pr.id = a.profile_id
    join public.teams t on t.id = s.team_id
    group by a.id, pr.nickname, a.name, t.name, t.logo_url
  )
  select case when not exists (select 1 from c) then null else jsonb_build_object(
    'championship', (select jsonb_build_object(
        'id', id, 'name', name, 'modality', modality, 'format', format, 'double_round', double_round,
        'group_count', group_count, 'qualifiers_per_group', qualifiers_per_group, 'team_count', team_count,
        'group_size', group_size, 'knockout_fill', knockout_fill, 'knockout_qualifiers', knockout_qualifiers,
        'status', status, 'created_at', created_at, 'best_of', best_of,
        'match_format', match_format, 'no_ad', no_ad,
        'signup_code', case when signup_enabled and status = 'draft' then signup_code end) from c),
    'teams', coalesce((select jsonb_agg(jsonb_build_object(
        'id', e.id, 'name', e.name, 'status', e.status, 'group_label', e.group_label,
        'logo_url', e.logo_url, 'guest', e.guest,
        'players', (select r.players from public.championship_requests r where r.entry_id = e.id and r.status = 'accepted' limit 1)
      ) order by e.created_at) from entries e), '[]'::jsonb),
    'matches', coalesce((select jsonb_agg(to_jsonb(m) order by m.stage, m.round, m.slot) from matches m), '[]'::jsonb),
    'players', coalesce((select jsonb_agg(to_jsonb(p) order by p.goals desc, p.name) from players p), '[]'::jsonb),
    'stats', private.championship_stats_data((select id from c))
  ) end;
$$;
