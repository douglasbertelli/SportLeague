-- Bloqueio de pessoas e denúncia de avisos e comentários do mural (política de
-- conteúdo gerado por usuários da App Store, 1.2, e do Google Play).
--
-- Bloqueia-se a pessoa por trás do conteúdo: quem administra o time, a conta
-- do atleta ou o autor do aviso/comentário. Com o bloqueio, para os dois lados:
--   * ninguém convida, segue, marca amistoso ou inscreve em campeonato o outro;
--   * os convites pendentes e o "seguir" entre os dois saem.
-- E só para quem bloqueou: os avisos e comentários da pessoa somem do mural, e
-- o app tira os times e o perfil dela das buscas.
-- Jogos e campeonatos que já existem continuam, para não mexer no histórico.
-- Quem foi bloqueado não é avisado.

create table public.user_blocks (
  blocker_id uuid not null references auth.users (id) on delete cascade,
  blocked_id uuid not null references auth.users (id) on delete cascade,
  -- Como quem bloqueou conhece a pessoa (nome do time ou dela), para a lista
  -- "Pessoas bloqueadas".
  name text not null,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

create index user_blocks_blocked on public.user_blocks (blocked_id);

alter table public.user_blocks enable row level security;
revoke all on public.user_blocks from public, anon, authenticated;
-- Quem bloqueia vê e desfaz os próprios; bloquear é pela função block_person.
grant select, delete on public.user_blocks to authenticated;

create policy "Cada um vê quem bloqueou" on public.user_blocks
  for select to authenticated
  using (blocker_id = (select auth.uid()));

create policy "Cada um desbloqueia" on public.user_blocks
  for delete to authenticated
  using (blocker_id = (select auth.uid()));

-- Se [p_blocker] bloqueou [p_blocked].
create function private.has_blocked(p_blocker uuid, p_blocked uuid)
returns boolean
language sql
stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.user_blocks b
    where b.blocker_id = p_blocker and b.blocked_id = p_blocked
  );
$$;
revoke all on function private.has_blocked(uuid, uuid) from public;

-- Bloqueia a pessoa por trás do conteúdo.
create function public.block_person(p_target_type text, p_target_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_person uuid;
  v_name text;
begin
  if v_uid is null then
    raise exception 'not_authenticated';
  end if;

  if p_target_type = 'team' then
    select t.owner_id, t.name into v_person, v_name
    from public.teams t where t.id = p_target_id;
  elsif p_target_type = 'athlete' then
    select a.profile_id into v_person
    from public.team_players a where a.id = p_target_id;
    if found and v_person is null then
      raise exception 'Este atleta não tem conta no app.';
    end if;
  elsif p_target_type = 'post' then
    perform private.board_post_team(p_target_id, false); -- confere que é do time
    select p.author_id into v_person
    from public.team_posts p where p.id = p_target_id;
  elsif p_target_type = 'comment' then
    select c.author_id into v_person
    from public.team_post_comments c
    where c.id = p_target_id
      and private.board_post_team(c.post_id, false) is not null;
  end if;

  if v_person is null then
    raise exception 'report_target_not_found';
  end if;
  if v_person = v_uid then
    raise exception 'Você não pode bloquear a si mesmo.';
  end if;

  insert into public.user_blocks (blocker_id, blocked_id, name)
  values (
    v_uid, v_person,
    coalesce(v_name, private.board_person(v_person), 'Alguém')
  )
  on conflict do nothing;

  -- Apagar (e não recusar) não avisa a outra pessoa.
  delete from public.team_invites i
  using public.teams t
  where t.id = i.team_id
    and i.status = 'pending'
    and ((t.owner_id = v_uid and i.profile_id = v_person)
      or (t.owner_id = v_person and i.profile_id = v_uid));

  delete from public.team_follows f
  using public.teams a, public.teams b
  where a.id = f.follower_team_id
    and b.id = f.followed_team_id
    and ((a.owner_id = v_uid and b.owner_id = v_person)
      or (a.owner_id = v_person and b.owner_id = v_uid));
end;
$$;
revoke all on function public.block_person(text, uuid) from public, anon;
grant execute on function public.block_person(text, uuid) to authenticated;

-- Impede contato novo entre quem se bloqueou, em qualquer sentido. A mensagem
-- é a mesma para os dois lados, para não contar quem bloqueou.
create function private.check_user_blocks()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_a uuid;
  v_b uuid;
begin
  case tg_table_name
    when 'team_invites' then
      v_a := private.team_owner(new.team_id);
      v_b := new.profile_id;
    when 'team_follows' then
      v_a := private.team_owner(new.follower_team_id);
      v_b := private.team_owner(new.followed_team_id);
    when 'games' then
      if tg_op = 'UPDATE'
         and new.opponent_team_id is not distinct from old.opponent_team_id then
        return new;
      end if;
      v_a := private.team_owner(new.team_id);
      v_b := private.team_owner(new.opponent_team_id);
    when 'championship_teams' then
      select c.owner_id into v_a
      from public.championships c where c.id = new.championship_id;
      v_b := private.team_owner(new.team_id);
    when 'championship_requests' then
      select c.owner_id into v_a
      from public.championships c where c.id = new.championship_id;
      v_b := new.requested_by;
  end case;

  if v_a is not null and v_b is not null
     and (private.has_blocked(v_a, v_b) or private.has_blocked(v_b, v_a)) then
    raise exception 'Não é possível interagir com essa pessoa.';
  end if;
  return new;
end;
$$;
revoke all on function private.check_user_blocks() from public;

create trigger team_invites_check_blocks
  before insert on public.team_invites
  for each row execute function private.check_user_blocks();

create trigger team_follows_check_blocks
  before insert on public.team_follows
  for each row execute function private.check_user_blocks();

-- Os jogos de campeonato são criados pela tabela do campeonato, não por convite.
create trigger games_check_blocks
  before insert or update of opponent_team_id on public.games
  for each row
  when (new.type <> 'championship' and new.opponent_team_id is not null)
  execute function private.check_user_blocks();

create trigger championship_teams_check_blocks
  before insert on public.championship_teams
  for each row
  when (new.team_id is not null)
  execute function private.check_user_blocks();

create trigger championship_requests_check_blocks
  before insert on public.championship_requests
  for each row
  when (new.requested_by is not null)
  execute function private.check_user_blocks();

-- Mural: some o que é de quem a pessoa bloqueou.
create or replace function public.team_post_comments(p_post uuid)
returns table (
  id uuid, body text, created_at timestamptz, author_name text,
  mine boolean, can_delete boolean
)
language sql
stable security definer
set search_path = ''
as $$
  select c.id, c.body, c.created_at, private.board_person(c.author_id),
         c.author_id = (select auth.uid()),
         c.author_id = (select auth.uid())
           or private.is_team_staff(private.board_post_team(p_post, false), (select auth.uid()))
  from public.team_post_comments c
  where c.post_id = p_post and private.board_post_team(p_post, false) is not null
    and not private.has_blocked((select auth.uid()), c.author_id)
  order by c.created_at;
$$;

create or replace function public.add_team_post_comment(p_post uuid, p_body text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_team uuid := private.board_post_team(p_post, false);
  v_id uuid;
  v_author uuid;
begin
  insert into public.team_post_comments (post_id, author_id, body)
  values (p_post, (select auth.uid()), trim(p_body)) returning id into v_id;
  select author_id into v_author from public.team_posts where id = p_post;
  if not private.has_blocked(v_author, (select auth.uid())) then
    perform private.notify(v_author, 'board', 'Novo comentário',
      private.board_person((select auth.uid())) || ': ' || left(trim(p_body), 140), v_team, null);
  end if;
  return v_id;
end;
$$;

create or replace function public.team_board(p_team uuid, p_limit integer default 50)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  uid uuid := (select auth.uid());
  staff boolean;
begin
  if not private.is_team_member(p_team, uid) then
    raise exception 'Você não é deste time.';
  end if;
  staff := private.is_team_staff(p_team, uid);
  return jsonb_build_object('can_manage', staff, 'posts', coalesce((
    select jsonb_agg(item order by (item->>'pinned')::boolean desc, item->>'created_at' desc)
    from (
      select jsonb_build_object(
        'id', p.id,
        'kind', p.kind,
        'body', p.body,
        'pinned', p.pinned,
        'multiple', p.multiple,
        'anonymous', p.anonymous,
        'closes_at', p.closes_at,
        'closed', p.closes_at is not null and p.closes_at <= now(),
        'created_at', p.created_at,
        'author', jsonb_build_object('id', p.author_id, 'name', private.board_person(p.author_id)),
        'can_manage', staff,
        'read_by_me', exists (select 1 from public.team_post_reads r where r.post_id = p.id and r.profile_id = uid),
        'read_count', (select count(*) from public.team_post_reads r where r.post_id = p.id),
        'comments_count', (select count(*) from public.team_post_comments c where c.post_id = p.id
          and not private.has_blocked(uid, c.author_id)),
        'voters_count', (select count(distinct v.profile_id) from public.team_poll_votes v where v.post_id = p.id),
        'options', coalesce((
          select jsonb_agg(jsonb_build_object(
            'id', o.id,
            'label', o.label,
            'votes', (select count(*) from public.team_poll_votes v where v.option_id = o.id),
            'mine', exists (select 1 from public.team_poll_votes v where v.option_id = o.id and v.profile_id = uid),
            'voters', case when p.anonymous then '[]'::jsonb else coalesce((
              select jsonb_agg(private.board_person(v.profile_id) order by v.created_at)
              from public.team_poll_votes v where v.option_id = o.id
            ), '[]'::jsonb) end
          ) order by o.position)
          from public.team_poll_options o where o.post_id = p.id
        ), '[]'::jsonb),
        'reactions', coalesce((
          select jsonb_agg(jsonb_build_object('emoji', x.emoji, 'count', x.n, 'mine', x.mine) order by x.emoji)
          from (
            select r.emoji, count(*) as n, bool_or(r.profile_id = uid) as mine
            from public.team_post_reactions r where r.post_id = p.id
            group by r.emoji
          ) x
        ), '[]'::jsonb)
      ) as item
      from public.team_posts p
      where p.team_id = p_team
        and not private.has_blocked(uid, p.author_id)
      order by p.pinned desc, p.created_at desc
      limit greatest(1, least(p_limit, 200))
    ) posts
  ), '[]'::jsonb));
end;
$$;

-- Denúncia também de aviso e comentário do mural (só quem é do time vê).
alter table private.content_reports
  drop constraint content_reports_target_type_check,
  add constraint content_reports_target_type_check
    check (target_type in ('team', 'venue', 'athlete', 'post', 'comment'));

create or replace function public.report_content(
  p_target_type text,
  p_target_id uuid,
  p_reason text,
  p_details text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_snapshot jsonb;
  v_details text := nullif(btrim(coalesce(p_details, '')), '');
begin
  if v_uid is null then
    raise exception 'not_authenticated';
  end if;

  -- Limite contra abuso: 20 denúncias por dia por pessoa.
  if (
    select count(*) from private.content_reports
    where reporter_id = v_uid and created_at > now() - interval '1 day'
  ) >= 20 then
    raise exception 'report_limit';
  end if;

  v_snapshot := case p_target_type
    when 'team' then
      (select to_jsonb(t) from public.teams t where t.id = p_target_id)
    when 'venue' then
      (select to_jsonb(v) from public.venues v where v.id = p_target_id)
    when 'athlete' then
      (select to_jsonb(a) from public.team_players a where a.id = p_target_id)
    when 'post' then
      (select to_jsonb(p) from public.team_posts p
       where p.id = p_target_id and private.is_team_member(p.team_id, v_uid))
    when 'comment' then
      (select to_jsonb(c) from public.team_post_comments c
       join public.team_posts p on p.id = c.post_id
       where c.id = p_target_id and private.is_team_member(p.team_id, v_uid))
  end;
  if v_snapshot is null then
    raise exception 'report_target_not_found';
  end if;

  insert into private.content_reports
    (reporter_id, target_type, target_id, reason, details, snapshot)
  values
    (v_uid, p_target_type, p_target_id, p_reason, left(v_details, 1000), v_snapshot)
  on conflict (reporter_id, target_type, target_id) where status = 'open'
  do nothing;
end;
$$;
