-- W.O. e desistência (docs/multiesporte-fase4-tenis.md, Etapa 4). Aditiva: os
-- jogos de hoje ficam com result_type 'normal' e nada muda neles.
--
-- set_scores guarda o que foi jogado (nada no W.O.; até a parada, na
-- desistência). counted_sets é calculado aqui e guarda o que conta na
-- classificação (Federação Paulista): no W.O., 6/3 em cada set; na
-- desistência, o vencedor leva os games que faltavam. Por enquanto, só no
-- tênis; os outros esportes recusam.

-- 1. Colunas. winner_side: em games, 'team' (quem marcou) ou 'opponent'; em
-- championship_matches, 'home' ou 'away'.
alter table public.games
  add column result_type text not null default 'normal'
    check (result_type in ('normal', 'walkover', 'retirement')),
  add column winner_side text check (winner_side in ('team', 'opponent')),
  add column counted_sets jsonb;

alter table public.championship_matches
  add column result_type text not null default 'normal'
    check (result_type in ('normal', 'walkover', 'retirement')),
  add column winner_side text check (winner_side in ('home', 'away')),
  add column counted_sets jsonb;

-- 2. Os sets que contam no W.O. e na desistência, com p_a_won dizendo se
-- venceu o primeiro lado. O último set pode ter parado no meio. Recusa placar
-- que não existe e partida que já tinha terminado.
create or replace function private.tennis_counted_sets(
  p_format text,
  p_type text,
  p_a_won boolean,
  p_sets jsonb,
  p_tie_breaks jsonb
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  f public.match_formats;
  v_sets jsonb := coalesce(p_sets, '[]'::jsonb);
  v_count int;
  v_last jsonb;
  v_a int;
  v_b int;
  v_high int;
  v_low int;
  v_super boolean;
  v_partial boolean := false;
  v_ties jsonb := p_tie_breaks;
  v_won int[];
  v_winner int;
  v_loser int;
  v_to_win int;
begin
  if p_a_won is null then
    raise exception 'result_winner_required' using errcode = '22023';
  end if;
  select * into f from public.match_formats where key = p_format;
  if not found or jsonb_typeof(v_sets) <> 'array' then
    raise exception 'games_invalid' using errcode = '22023';
  end if;
  v_to_win := f.best_of / 2 + 1;

  -- W.O.: ninguém jogou. 6/3 em cada set (no set curto, 4/2).
  if p_type = 'walkover' then
    if p_sets is not null or p_tie_breaks is not null then
      raise exception 'games_invalid' using errcode = '22023';
    end if;
    v_high := f.games_per_set;
    v_low := f.games_per_set / 2;
    for i in 1..v_to_win loop
      v_sets := v_sets || jsonb_build_array(
        case when p_a_won then jsonb_build_array(v_high, v_low)
             else jsonb_build_array(v_low, v_high) end);
    end loop;
    return v_sets;
  end if;

  -- Desistência: separa o último set, se parou no meio.
  v_count := jsonb_array_length(v_sets);
  if v_count > f.best_of then
    raise exception 'games_invalid' using errcode = '22023';
  end if;
  if v_count > 0 then
    v_last := v_sets -> (v_count - 1);
    if jsonb_typeof(v_last) <> 'array' or jsonb_array_length(v_last) <> 2
       or (v_last ->> 0) !~ '^[0-9]{1,2}$' or (v_last ->> 1) !~ '^[0-9]{1,2}$' then
      raise exception 'games_invalid' using errcode = '22023';
    end if;
    v_a := (v_last ->> 0)::int;
    v_b := (v_last ->> 1)::int;
    v_high := greatest(v_a, v_b);
    v_low := least(v_a, v_b);
    v_super := f.super_tie_break and v_count = f.best_of;
    v_partial := case
      when v_super then v_high < 10 or v_high - v_low < 2
      else v_high < f.games_per_set
           or (v_high = f.games_per_set and v_high - v_low < 2)
    end;
  end if;
  if v_partial then
    -- O set que parou não tem pontos de tie-break.
    if jsonb_typeof(p_tie_breaks -> (v_count - 1)) <> 'null' then
      raise exception 'games_invalid' using errcode = '22023';
    end if;
    v_sets := v_sets - (v_count - 1);
    v_ties := case when jsonb_array_length(p_tie_breaks) = v_count
                   then p_tie_breaks - (v_count - 1) else p_tie_breaks end;
  end if;

  -- Os sets terminados precisam valer, sem vencedor ainda.
  v_won := private.tennis_result(p_format, v_sets, v_ties);
  if v_won[1] = v_to_win or v_won[2] = v_to_win then
    raise exception 'games_invalid' using errcode = '22023';
  end if;

  -- O vencedor fecha o set que parou e os que faltavam.
  v_winner := case when p_a_won then v_won[1] else v_won[2] end;
  while v_winner < v_to_win loop
    v_super := f.super_tie_break
      and jsonb_array_length(v_sets) + 1 = f.best_of;
    v_loser := case when not v_partial then 0
                    when p_a_won then v_b else v_a end;
    v_partial := false;
    v_high := case
      when v_super then greatest(10, v_loser + 2)
      when v_loser <= f.games_per_set - 2 then f.games_per_set
      else f.games_per_set + 1
    end;
    v_sets := v_sets || jsonb_build_array(
      case when p_a_won then jsonb_build_array(v_high, v_loser)
           else jsonb_build_array(v_loser, v_high) end);
    v_winner := v_winner + 1;
  end loop;
  return v_sets;
end;
$$;
revoke execute on function private.tennis_counted_sets(text, text, boolean, jsonb, jsonb) from public, anon;
grant execute on function private.tennis_counted_sets(text, text, boolean, jsonb, jsonb) to authenticated;

-- 3. Jogos: o placar sai de counted_sets no W.O. e na desistência.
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

  if v_sport is distinct from 'tennis' then
    if new.result_type <> 'normal' or new.winner_side is not null then
      raise exception 'result_type_not_for_sport' using errcode = '22023';
    end if;
    new.counted_sets := null;
  end if;

  if v_sport = 'basketball' then
    v_result := private.quarters_result(new.modality, new.set_scores);
  elsif v_sport = 'tennis' then
    new.match_format := coalesce(new.match_format, 'super_tiebreak');
    if new.result_type = 'normal' then
      new.winner_side := null;
      new.counted_sets := null;
      v_result := private.tennis_result(new.match_format, new.set_scores, new.tie_breaks);
    else
      new.counted_sets := private.tennis_counted_sets(
        new.match_format, new.result_type, new.winner_side = 'team', new.set_scores, new.tie_breaks
      );
      v_result := private.tennis_result(new.match_format, new.counted_sets, null);
    end if;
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
  opponent_score, match_format, no_ad, tie_breaks, result_type, winner_side,
  counted_sets
on public.games
for each row execute function private.apply_game_sets();

-- 4. Jogos de campeonato: o mesmo, do lado do mandante.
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
  if v_sport is distinct from 'tennis' then
    if new.result_type <> 'normal' or new.winner_side is not null then
      raise exception 'result_type_not_for_sport' using errcode = '22023';
    end if;
    new.counted_sets := null;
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
    if new.result_type = 'normal' then
      new.winner_side := null;
      new.counted_sets := null;
      v_result := private.tennis_result(c.match_format, new.set_scores, new.tie_breaks);
    else
      new.counted_sets := private.tennis_counted_sets(
        c.match_format, new.result_type, new.winner_side = 'home', new.set_scores, new.tie_breaks
      );
      v_result := private.tennis_result(c.match_format, new.counted_sets, null);
    end if;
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
  away_penalties, tie_breaks, result_type, winner_side, counted_sets
on public.championship_matches
for each row execute function private.apply_match_sets();

-- 5. O time do jogo de campeonato também registra W.O. e desistência.
create or replace function private.check_championship_game()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  editable constant text[] := array[
    'team_score', 'opponent_score', 'set_scores', 'tie_breaks',
    'result_type', 'winner_side', 'counted_sets',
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

-- 6. Sincronias nos dois sentidos, com o lado vencedor. counted_sets é
-- calculado de novo do outro lado.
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
  host_winner text;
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
  host_winner := case
    when new.winner_side is null then null
    when (new.winner_side = 'home') = home_side then 'team'
    else 'opponent'
  end;

  if game_id is null then
    insert into public.games (
      team_id, opponent, scheduled_at, type, modality, opponent_team_id,
      opponent_guest_id, host_is_home, venue_id, team_score, opponent_score,
      championship_match_id, best_of, set_scores, match_format, no_ad,
      tie_breaks, result_type, winner_side
    ) values (
      host.team_id, rival.name, new.scheduled_at, 'championship', c.modality,
      rival.team_id, rival.guest_team_id, home_side, new.venue_id,
      host_score, rival_score, new.id, c.best_of, host_sets,
      c.match_format, c.no_ad, new.tie_breaks,
      new.result_type, host_winner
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
      tie_breaks = new.tie_breaks,
      result_type = new.result_type,
      winner_side = host_winner
    where id = game_id
      and (team_id, opponent, scheduled_at, opponent_team_id, opponent_guest_id,
           host_is_home, venue_id, team_score, opponent_score, best_of,
           set_scores, match_format, no_ad, tie_breaks, result_type,
           winner_side)
          is distinct from
          (host.team_id, rival.name, new.scheduled_at, rival.team_id,
           rival.guest_team_id, home_side, new.venue_id, host_score,
           rival_score, c.best_of, host_sets, c.match_format, c.no_ad,
           new.tie_breaks, new.result_type, host_winner);
  end if;
  return new;
end;
$$;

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
         and new.tie_breaks is not distinct from old.tie_breaks
         and new.result_type is not distinct from old.result_type
         and new.winner_side is not distinct from old.winner_side) then
    return new;
  end if;
  update public.championship_matches set
    home_score = case when new.host_is_home then new.team_score else new.opponent_score end,
    away_score = case when new.host_is_home then new.opponent_score else new.team_score end,
    set_scores = case when new.host_is_home then new.set_scores
                      else private.flip_sets(new.set_scores) end,
    tie_breaks = new.tie_breaks,
    result_type = new.result_type,
    winner_side = case
      when new.winner_side is null then null
      when (new.winner_side = 'team') = new.host_is_home then 'home'
      else 'away'
    end,
    home_penalties = null,
    away_penalties = null
  where id = new.championship_match_id;
  return new;
end;
$$;

-- 7. Página pública do campeonato: o tipo de resultado e o que conta.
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
           m.result_type, m.winner_side, m.counted_sets,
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
