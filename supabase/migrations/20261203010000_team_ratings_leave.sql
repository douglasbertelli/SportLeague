-- Perfil do time, menu do jogador: avaliar o time e sair do time.
--
-- Avaliação: cada atleta do time (com conta no app e ativo) avalia uma vez,
-- por critério (organização, pontualidade, fair play, de 1 a 5) e com um
-- comentário opcional; pode mudar depois. Tudo é público: a média e os
-- comentários com o nome de quem avaliou aparecem no perfil do time. Quem
-- sai do time não avalia mais, mas a avaliação que deixou continua.
--
-- Sair: o atleta deixa de estar ligado à conta e fica inativo no time; as
-- estatísticas, presenças e mensalidades continuam. O dono e os técnicos
-- recebem um aviso.

create table public.team_ratings (
  team_id uuid not null references public.teams (id) on delete cascade,
  profile_id uuid not null references public.profiles (id) on delete cascade,
  organization smallint not null check (organization between 1 and 5),
  punctuality smallint not null check (punctuality between 1 and 5),
  fair_play smallint not null check (fair_play between 1 and 5),
  comment text check (comment is null or char_length(comment) between 1 and 500),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (team_id, profile_id)
);

create index team_ratings_profile_id_idx on public.team_ratings (profile_id);

create trigger team_ratings_set_updated_at
before update on public.team_ratings
for each row execute function public.set_updated_at();

alter table public.team_ratings enable row level security;

-- Atleta ativo do time, ligado à conta.
create or replace function private.is_active_team_player(p_team uuid, p_profile uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.team_players tp
    where tp.team_id = p_team
      and tp.profile_id = p_profile
      and tp.inactive_at is null
  );
$$;

revoke execute on function private.is_active_team_player(uuid, uuid) from public, anon;
grant execute on function private.is_active_team_player(uuid, uuid) to authenticated;

create policy "Avaliações dos times são públicas"
on public.team_ratings for select
to authenticated
using (true);

create policy "Atleta do time avalia"
on public.team_ratings for insert
to authenticated
with check (
  profile_id = (select auth.uid())
  and private.is_active_team_player(team_id, (select auth.uid()))
);

create policy "Atleta do time muda a avaliação"
on public.team_ratings for update
to authenticated
using (
  profile_id = (select auth.uid())
  and private.is_active_team_player(team_id, (select auth.uid()))
)
with check (
  profile_id = (select auth.uid())
  and private.is_active_team_player(team_id, (select auth.uid()))
);

create policy "Quem avaliou apaga a avaliação"
on public.team_ratings for delete
to authenticated
using (profile_id = (select auth.uid()));

-- Avaliações do time para o perfil: as notas, o comentário e o nome de quem
-- avaliou (apelido ou nome), das mais recentes para as mais antigas.
create or replace function public.team_ratings_list(p_team uuid)
returns table (
  profile_id uuid,
  author text,
  avatar_url text,
  organization smallint,
  punctuality smallint,
  fair_play smallint,
  comment text,
  updated_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    r.profile_id,
    coalesce(p.nickname, p.full_name, 'Jogador'),
    p.avatar_url,
    r.organization,
    r.punctuality,
    r.fair_play,
    r.comment,
    r.updated_at
  from public.team_ratings r
  left join public.profiles p on p.id = r.profile_id and p.deleted_at is null
  where r.team_id = p_team
  order by r.updated_at desc;
$$;

revoke execute on function public.team_ratings_list(uuid) from public, anon;
grant execute on function public.team_ratings_list(uuid) to authenticated;

-- Sair do time: desliga o atleta da conta e o deixa inativo; avisa o dono e
-- os técnicos.
create or replace function public.leave_team(p_team uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := (select auth.uid());
  athlete uuid;
  who text;
  coach uuid;
begin
  if uid is null then
    raise exception 'not authenticated';
  end if;
  who := private.person_name(uid);

  update public.team_players
  set profile_id = null,
      inactive_at = coalesce(inactive_at, now())
  where team_id = p_team and profile_id = uid
  returning id into athlete;
  if athlete is null then
    raise exception 'not in the team';
  end if;

  -- Sem a conta, o nome do atleta no time passa a ser o último que ele
  -- usava (o apelido ou o nome do perfil), e o administrador pode editar.
  update public.team_players set name = left(who, 120)
  where id = athlete and char_length(who) >= 2;

  perform private.notify(
    private.team_owner(p_team), 'left', 'Atleta saiu do time',
    who || ' saiu do ' || private.team_name(p_team) || '.', p_team
  );
  for coach in
    select tc.profile_id from public.team_coaches tc where tc.team_id = p_team
  loop
    perform private.notify(
      coach, 'left', 'Atleta saiu do time',
      who || ' saiu do ' || private.team_name(p_team) || '.', p_team
    );
  end loop;
end;
$$;

revoke execute on function public.leave_team(uuid) from public, anon;
grant execute on function public.leave_team(uuid) to authenticated;
