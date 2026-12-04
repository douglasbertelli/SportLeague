-- Bairro do time (opcional): aparece no endereço e filtra a escolha do
-- adversário, junto com a cidade.
alter table public.teams
  add column neighborhood text
    check (neighborhood is null or char_length(neighborhood) between 1 and 80);
