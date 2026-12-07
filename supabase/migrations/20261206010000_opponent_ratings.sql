-- Reputação do time: depois de um jogo, o dono de cada time avalia o
-- adversário (organização, pontualidade e fair play, de 1 a 5, e um
-- comentário opcional). Uma avaliação por time em cada jogo; dá para mudar
-- depois. Tudo é público: o perfil do time mostra a nota de 0 a 10 (a média
-- das estrelas × 2) e as avaliações com o nome do time que avaliou.

create table public.game_ratings (
  game_id uuid not null references public.games (id) on delete cascade,
  rater_team_id uuid not null references public.teams (id) on delete cascade,
  rated_team_id uuid not null references public.teams (id) on delete cascade,
  organization smallint not null check (organization between 1 and 5),
  punctuality smallint not null check (punctuality between 1 and 5),
  fair_play smallint not null check (fair_play between 1 and 5),
  comment text check (comment is null or char_length(comment) between 1 and 500),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (game_id, rater_team_id),
  check (rater_team_id <> rated_team_id)
);

create index game_ratings_rated_team_id_idx on public.game_ratings (rated_team_id);
create index game_ratings_rater_team_id_idx on public.game_ratings (rater_team_id);

create trigger game_ratings_set_updated_at
before update on public.game_ratings
for each row execute function public.set_updated_at();

alter table public.game_ratings enable row level security;

-- O dono de [p_rater] avalia [p_rated] no jogo: os dois times se enfrentaram
-- nele (adversário cadastrado), e o jogo foi marcado e já começou.
create or replace function private.can_rate_game(p_game uuid, p_rater uuid, p_rated uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.is_team_owner(p_rater, (select auth.uid()))
    and exists (
      select 1 from public.games g
      where g.id = p_game
        and g.status = 'scheduled'
        and g.scheduled_at <= now()
        and g.opponent_team_id is not null
        and (
          (g.team_id = p_rater and g.opponent_team_id = p_rated)
          or (g.team_id = p_rated and g.opponent_team_id = p_rater)
        )
    );
$$;

revoke execute on function private.can_rate_game(uuid, uuid, uuid) from public, anon;
grant execute on function private.can_rate_game(uuid, uuid, uuid) to authenticated;

create policy "Avaliações dos jogos são públicas"
on public.game_ratings for select
to authenticated
using (true);

create policy "Dono do time avalia o adversário"
on public.game_ratings for insert
to authenticated
with check (private.can_rate_game(game_id, rater_team_id, rated_team_id));

create policy "Dono do time muda a avaliação do adversário"
on public.game_ratings for update
to authenticated
using (private.is_team_owner(rater_team_id, (select auth.uid())))
with check (private.can_rate_game(game_id, rater_team_id, rated_team_id));

create policy "Dono do time apaga a avaliação do adversário"
on public.game_ratings for delete
to authenticated
using (private.is_team_owner(rater_team_id, (select auth.uid())));

-- Avaliações que o time recebeu, das mais recentes para as mais antigas,
-- com o time que avaliou e a data do jogo. Com as permissões de quem pede:
-- time que a pessoa não vê (de teste, inativo) fica de fora.
create or replace function public.team_reputation(p_team uuid)
returns table (
  game_id uuid,
  rater_team_id uuid,
  rater_name text,
  rater_logo_url text,
  played_at timestamptz,
  organization smallint,
  punctuality smallint,
  fair_play smallint,
  comment text,
  updated_at timestamptz
)
language sql
stable
security invoker
set search_path = ''
as $$
  select
    r.game_id,
    r.rater_team_id,
    t.name,
    t.logo_url,
    g.scheduled_at,
    r.organization,
    r.punctuality,
    r.fair_play,
    r.comment,
    r.updated_at
  from public.game_ratings r
  join public.teams t on t.id = r.rater_team_id
  join public.games g on g.id = r.game_id
  where r.rated_team_id = p_team
  order by r.updated_at desc;
$$;

revoke execute on function public.team_reputation(uuid) from public, anon;
grant execute on function public.team_reputation(uuid) to authenticated;

-- Avisa o dono do time avaliado (só na primeira vez, não a cada mudança).
create or replace function private.notify_game_rating()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.notify(
    private.team_owner(new.rated_team_id), 'rating', 'Seu time foi avaliado',
    private.team_name(new.rater_team_id) || ' avaliou o '
      || private.team_name(new.rated_team_id) || ' depois do jogo.',
    new.rated_team_id, new.game_id
  );
  return new;
end;
$$;

create trigger game_ratings_notify
after insert on public.game_ratings
for each row execute function private.notify_game_rating();
