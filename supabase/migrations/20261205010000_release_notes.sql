-- Novidades: o que mudou no SportLeague, mostrado num modal ao entrar no
-- painel do site (e, depois, no app).
--
-- Quem escreve é o dono do SportLeague, pelo painel admin (conexão direta,
-- sem RLS). Os usuários só leem as publicadas. Cada perfil guarda até quando
-- já viu as novidades; o que foi publicado depois aparece no modal.

create table public.release_notes (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(title) between 3 and 120),
  -- Tópicos curtos, um por linha no modal.
  items text[] not null default '{}' check (cardinality(items) <= 10),
  -- Botão opcional para a tela nova (caminho do site, como /caixa).
  link_href text check (link_href is null or link_href ~ '^/[A-Za-z0-9/_#?=&-]*$'),
  link_label text check (link_label is null or char_length(link_label) between 2 and 40),
  -- Quem vê: todos, só administradores (donos de time) ou só planos pagos.
  audience text not null default 'all' check (audience in ('all', 'admin', 'paid')),
  -- Onde aparece. O app não pode ter link para pagar no site (lojas).
  platform text not null default 'all' check (platform in ('all', 'web', 'app')),
  -- Nulo: rascunho. Publicada quando a data chega.
  published_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check ((link_href is null) = (link_label is null))
);

create index release_notes_published_at on public.release_notes (published_at desc)
where published_at is not null;

create trigger release_notes_set_updated_at
before update on public.release_notes
for each row execute function public.set_updated_at();

alter table public.release_notes enable row level security;

create policy "Usuários veem as novidades publicadas"
on public.release_notes for select
to authenticated
using (published_at is not null and published_at <= now());

-- Até quando o usuário já viu as novidades. Começa em agora: contas que já
-- existem e as novas não recebem o histórico inteiro, só o que vier depois.
alter table public.profiles
  add column last_seen_release_at timestamptz not null default now();

-- Marca as novidades como vistas (a hora vem do banco, não do navegador).
create or replace function public.mark_release_notes_seen()
returns void
language sql
security definer
set search_path = ''
as $$
  update public.profiles set last_seen_release_at = now()
  where id = auth.uid();
$$;

revoke execute on function public.mark_release_notes_seen() from public, anon;
grant execute on function public.mark_release_notes_seen() to authenticated;
