-- Filtro de palavras ofensivas nos textos que as pessoas publicam (política de
-- conteúdo gerado por usuários da App Store, 1.2, e do Google Play).
--
-- Vale para nomes, avisos, comentários e demais textos livres, no app e no
-- site. Textos que já existem não mudam: só se confere o que é novo ou editado.
-- A lista fica em private.blocked_words e pode mudar sem versão nova:
--   insert into private.blocked_words (word) values ('palavra');
--   delete from private.blocked_words where word = 'palavra';

create table private.blocked_words (
  -- Minúscula e sem acento; pode ter mais de uma palavra.
  word text primary key check (word ~ '^[a-z]+( [a-z]+)*$'),
  -- Também dentro de outra palavra (só o que não aparece em palavra comum:
  -- "puta" está em "disputa" e "viado" em "enviado").
  anywhere boolean not null default false
);
alter table private.blocked_words enable row level security;
revoke all on private.blocked_words from public, anon, authenticated;

insert into private.blocked_words (word, anywhere) values
  -- Palavrões e termos sexuais
  ('arrombada', true), ('arrombado', true), ('boquete', true),
  ('buceta', true), ('caralho', true), ('caraio', false), ('cu', false),
  ('cuzao', true), ('cuzoes', true), ('cuzona', true), ('foda', false), ('fodase', true),
  ('fode', false), ('foder', false), ('fodido', false), ('fodida', false),
  ('penis', false), ('piroca', true), ('porra', false), ('punheta', true),
  ('punheteiro', true), ('siririca', true), ('xereca', true),
  ('xoxota', true),
  -- Xingamentos
  ('puta', false), ('putinha', false), ('puto', false), ('putaria', false),
  ('filhodaputa', true), ('otario', false), ('otaria', false),
  ('vadia', false), ('vagabunda', false),
  -- Abreviações
  ('crl', false), ('fdp', false), ('krl', false), ('pqp', false),
  ('tnc', false), ('vsf', false), ('vtnc', false), ('vtmnc', false),
  -- Discriminação e ódio
  ('baitola', false), ('bicha', false), ('boiola', false),
  ('heil hitler', false), ('mongoloide', false), ('nazista', false),
  ('retardada', false), ('retardado', false), ('sieg heil', false),
  ('traveco', false), ('viadinho', false), ('viado', false),
  -- Violência sexual
  ('estuprador', true), ('estuprar', true), ('pedofilo', false),
  -- Inglês
  ('asshole', false), ('bitch', false), ('cunt', false), ('faggot', false),
  ('fuck', true), ('nigga', false), ('nigger', false), ('pussy', false),
  ('slut', false), ('whore', false);

-- O texto em palavras simples, entre espaços: sem acento nem maiúscula, com os
-- disfarces comuns desfeitos ("p0rr4", "puuuta", "p.u.t.a", "puta10").
create function private.plain_words(p_text text)
returns text
language plpgsql
stable
set search_path = ''
as $$
declare
  v_word text;
  v_letters text := '';
  v_out text := ' ';
begin
  for v_word in
    select w from regexp_split_to_table(
      lower(extensions.unaccent(p_text)), '[^a-z0-9@$]+') with ordinality t (w, n)
    where w <> '' order by n
  loop
    -- Número da camisa ou ano, no começo ou no fim.
    v_word := regexp_replace(v_word, '^[0-9]{2,}|([0-9]{2,}|[256789])$', '', 'g');
    if v_word !~ '[a-z]' then
      v_word := '';
    end if;
    v_word := translate(v_word, '013457@$', 'oieastas');
    if char_length(v_word) = 1 then
      v_letters := v_letters || v_word;
      continue;
    end if;
    -- Letras soltas seguidas formam uma palavra só.
    if char_length(v_letters) >= 3 then
      v_out := v_out || v_letters || ' ';
    end if;
    v_letters := '';
    if v_word <> '' then
      v_out := v_out || v_word || ' ';
    end if;
  end loop;
  if char_length(v_letters) >= 3 then
    v_out := v_out || v_letters || ' ';
  end if;
  return v_out;
end;
$$;
revoke all on function private.plain_words(text) from public;

-- A palavra proibida que está no texto, ou nulo. Letras repetidas três vezes
-- ou mais valem por uma ou duas; repetidas duas vezes ficam ("Porã" não é
-- "porra"). O plural também conta.
create function private.blocked_word(p_text text)
returns text
language sql
stable security definer
set search_path = ''
as $$
  with plain as materialized (
    select private.plain_words(p_text) as t
  ), forms as materialized (
    select t from plain
    union select regexp_replace(t, '([a-z])\1{2,}', '\1', 'g') from plain
    union select regexp_replace(t, '([a-z])\1{2,}', '\1\1', 'g') from plain
  )
  select b.word
  from private.blocked_words b, forms f
  where strpos(f.t, ' ' || b.word || ' ') > 0
     or strpos(f.t, ' ' || b.word || 's ') > 0
     or (b.anywhere and strpos(f.t, b.word) > 0)
  order by char_length(b.word) desc, b.word
  limit 1;
$$;
revoke all on function private.blocked_word(text) from public;

-- Recusa o texto novo com palavra ofensiva. Os argumentos são as colunas.
create function private.check_words()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_new jsonb := to_jsonb(new);
  v_old jsonb := case when tg_op = 'UPDATE' then to_jsonb(old) end;
  v_column text;
  v_word text;
begin
  foreach v_column in array tg_argv loop
    if v_new ->> v_column is null
       or (tg_op = 'UPDATE' and v_new -> v_column = v_old -> v_column) then
      continue;
    end if;
    v_word := private.blocked_word(v_new ->> v_column);
    if v_word is not null then
      raise exception 'A palavra "%" não é permitida no SportLeague. Mude o texto e tente de novo.', v_word;
    end if;
  end loop;
  return new;
end;
$$;
revoke all on function private.check_words() from public;

-- No cadastro, um erro aqui impediria criar a conta sem explicar o motivo:
-- o nome vira "Usuário", e a pessoa troca no perfil.
create function private.clean_new_profile_name()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if private.blocked_word(new.full_name) is not null then
    new.full_name := 'Usuário';
  end if;
  return new;
end;
$$;
revoke all on function private.clean_new_profile_name() from public;

create trigger profiles_clean_name before insert on public.profiles
  for each row execute function private.clean_new_profile_name();
create trigger profiles_check_words
  before update of full_name, nickname, public_handle on public.profiles
  for each row execute function private.check_words('full_name', 'nickname', 'public_handle');

create trigger teams_check_words
  before insert or update of name, description, neighborhood on public.teams
  for each row execute function private.check_words('name', 'description', 'neighborhood');

-- Com conta ligada, o nome vem do perfil, que já foi conferido.
create trigger team_players_check_words
  before insert or update of name on public.team_players
  for each row when (new.profile_id is null)
  execute function private.check_words('name');

create trigger guest_teams_check_words
  before insert or update of name on public.guest_teams
  for each row execute function private.check_words('name');

create trigger venues_check_words
  before insert or update of name, complement on public.venues
  for each row execute function private.check_words('name', 'complement');

-- Os jogos de campeonato copiam nomes já conferidos.
create trigger games_check_words
  before insert or update of opponent, location, cancel_reason on public.games
  for each row when (new.type <> 'championship')
  execute function private.check_words('opponent', 'location', 'cancel_reason');

create trigger championships_check_words
  before insert or update of name on public.championships
  for each row execute function private.check_words('name');

create trigger championship_teams_check_words
  before insert or update of name on public.championship_teams
  for each row when (new.team_id is null)
  execute function private.check_words('name');

create trigger championship_requests_check_words
  before insert on public.championship_requests
  for each row execute function private.check_words('name', 'contact_name', 'players');

create trigger team_posts_check_words
  before insert or update of body on public.team_posts
  for each row execute function private.check_words('body');

create trigger team_poll_options_check_words
  before insert or update of label on public.team_poll_options
  for each row execute function private.check_words('label');

create trigger team_post_comments_check_words
  before insert or update of body on public.team_post_comments
  for each row execute function private.check_words('body');

create trigger team_ratings_check_words
  before insert or update of comment on public.team_ratings
  for each row execute function private.check_words('comment');

create trigger game_ratings_check_words
  before insert or update of comment on public.game_ratings
  for each row execute function private.check_words('comment');

create trigger fundraisers_check_words
  before insert or update of description on public.fundraisers
  for each row execute function private.check_words('description');

create trigger score_disputes_check_words
  before insert or update of message on public.score_disputes
  for each row execute function private.check_words('message');

create trigger team_cash_entries_check_words
  before insert or update of description on public.team_cash_entries
  for each row execute function private.check_words('description');

create trigger team_payment_receipts_check_words
  before insert or update of note on public.team_payment_receipts
  for each row execute function private.check_words('note');
