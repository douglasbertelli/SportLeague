-- Tênis no banco (Etapa 2 da Fase 4 do multiesporte,
-- docs/multiesporte-fase4-tenis.md): o esporte e as modalidades.
--
-- Valores novos de enum ficam numa migration própria: não podem ser usados
-- na mesma transação em que foram criados. A migration seguinte
-- (tennis_sets) os usa.

alter type public.sport_type add value if not exists 'tennis';
alter type public.team_modality add value if not exists 'tennis_singles';
alter type public.team_modality add value if not exists 'tennis_doubles';
