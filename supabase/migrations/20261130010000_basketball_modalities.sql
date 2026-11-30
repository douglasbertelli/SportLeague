-- Modalidades do basquete no banco (Etapa 2 da Fase 3 do multiesporte,
-- docs/multiesporte-fase3-basquete.md).
--
-- Valores novos de enum ficam numa migration própria: não podem ser usados
-- na mesma transação em que foram criados. A migration seguinte
-- (basketball_quarters) os usa.

alter type public.team_modality add value if not exists 'basketball_court';
alter type public.team_modality add value if not exists 'basketball_3x3';
