-- Contas de teste: quem se cadastrou com e-mail @sportleague.com.br é conta
-- de teste e não aparece para o público em geral (buscas, perfis, listas),
-- nem os times que essas contas criaram. Continuam visíveis para:
--   - a própria conta;
--   - outras contas de teste (para dar para testar entre elas);
--   - quem está no mesmo time (dono, técnico ou atleta).

create or replace function private.is_test_user(uid uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from auth.users u
    where u.id = uid
      and lower(u.email) like '%@sportleague.com.br'
  );
$$;

revoke execute on function private.is_test_user(uuid) from public, anon;
grant execute on function private.is_test_user(uuid) to authenticated;

-- Se as duas contas estão num mesmo time (como dono, técnico ou atleta).
create or replace function private.shares_team(a uuid, b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  with teams_of_a as (
    select t.id as team_id from public.teams t where t.owner_id = a
    union
    select c.team_id from public.team_coaches c where c.profile_id = a
    union
    select p.team_id from public.team_players p where p.profile_id = a
  )
  select exists (
    select 1 from teams_of_a x where private.is_team_member(x.team_id, b)
  );
$$;

revoke execute on function private.shares_team(uuid, uuid) from public, anon;
grant execute on function private.shares_team(uuid, uuid) to authenticated;

-- Times: os de contas de teste só para contas de teste e para quem é do time.
drop policy "Times visíveis para usuários autenticados" on public.teams;
create policy "Times visíveis para usuários autenticados"
on public.teams for select
to authenticated
using (
  owner_id = (select auth.uid())
  or (
    not private.is_inactive(owner_id)
    and (
      not private.is_test_user(owner_id)
      or private.is_test_user((select auth.uid()))
      or private.is_team_member(id, (select auth.uid()))
    )
  )
);

-- Perfis: os de teste só para contas de teste e para quem divide um time.
drop policy "Perfis visíveis para usuários autenticados" on public.profiles;
create policy "Perfis visíveis para usuários autenticados"
on public.profiles for select
to authenticated
using (
  id = (select auth.uid())
  or (
    deleted_at is null
    and (
      not private.is_test_user(id)
      or private.is_test_user((select auth.uid()))
      or private.shares_team(id, (select auth.uid()))
    )
  )
);

-- Perfil público (link compartilhável): conta de teste não tem.
do $$
declare
  def text := pg_get_functiondef('public.public_profile(text, timestamptz, timestamptz)'::regprocedure);
  fixed text;
begin
  fixed := replace(
    def,
    'and p.deleted_at is null',
    'and p.deleted_at is null
      and not private.is_test_user(p.id)'
  );
  if fixed = def then
    raise exception 'public_profile: trecho não encontrado';
  end if;
  execute fixed;
end;
$$;
