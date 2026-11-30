-- ETAPA 4 - Dados para o placar AO VIVO (Etapa 3 do etapas_desenvolvimento_final.txt)
-- Colar inteiro no SQL Editor do Supabase e clicar em Run.
-- Pode rodar várias vezes sem erro. Rodar ANTES de gravar o firmware novo:
-- o firmware antigo continua funcionando (os parâmetros novos têm default).
-- Depois deste, NÃO rodar o etapa3_eventos.sql de novo: ele recria a
-- registrar_evento antiga e as duas juntas confundem o Supabase
-- (se acontecer, é só rodar este arquivo de novo).
--
-- Cada evento passa a levar a "foto" completa do placar, para o HTML
-- mostrar o jogo sem precisar somar eventos: games do tênis/padel, faltas,
-- vantagens/punições do jiu-jitsu, se o relógio está rodando, etc.

-- 1) Colunas novas (linhas antigas ficam com 0 / false / '')
alter table public.eventos
  add column if not exists games_a           int     not null default 0,  -- tênis/padel: games do set atual
  add column if not exists games_b           int     not null default 0,
  add column if not exists faltas_a          int     not null default 0,  -- futebol/basquete
  add column if not exists faltas_b          int     not null default 0,
  add column if not exists vantagens_a       int     not null default 0,  -- jiu-jitsu
  add column if not exists vantagens_b       int     not null default 0,
  add column if not exists punicoes_a        int     not null default 0,
  add column if not exists punicoes_b        int     not null default 0,
  add column if not exists rodando           boolean not null default false, -- relógio andando
  add column if not exists tiebreak          boolean not null default false, -- tênis/padel
  add column if not exists periodo_encerrado boolean not null default false, -- intervalo / set acabou
  add column if not exists sets_jogados      text    not null default '';    -- tênis/padel, ex.: "6-4 3-6"

-- 2) Tipo novo: novo_periodo (2º tempo, próximo quarto, próximo set)
alter table public.eventos drop constraint if exists eventos_tipo_check;
alter table public.eventos add constraint eventos_tipo_check
  check (tipo in ('inicio', 'ponto', 'correcao', 'falta', 'vantagem', 'punicao',
                  'play', 'pausa', 'fim_periodo', 'novo_periodo', 'fim'));

-- 3) Troca a função registrar_evento por uma com os parâmetros novos.
--    A antiga precisa sair: com as duas, o Supabase não saberia qual chamar.
drop function if exists public.registrar_evento(text, bigint, text, text, text, int, int, int, int, int, int);
drop function if exists public.registrar_evento(text, bigint, text, text, text, int, int, int, int, int, int,
                                                int, int, int, int, int, int, int, int, boolean, boolean, boolean, text);

create function public.registrar_evento(
  p_token text, p_partida_id bigint, p_modo text, p_tipo text, p_time text,
  p_placar_a int, p_placar_b int, p_sets_a int, p_sets_b int,
  p_periodo int, p_tempo_jogo_s int,
  p_games_a int default 0, p_games_b int default 0,
  p_faltas_a int default 0, p_faltas_b int default 0,
  p_vantagens_a int default 0, p_vantagens_b int default 0,
  p_punicoes_a int default 0, p_punicoes_b int default 0,
  p_rodando boolean default false, p_tiebreak boolean default false,
  p_periodo_encerrado boolean default false, p_sets_jogados text default ''
)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_placar text;
  novo_id  bigint;
begin
  select placar_id into v_placar from public.segredos where token = p_token;
  if v_placar is null then
    raise exception 'Token incorreto';
  end if;

  -- partida apagada / id que não existe: grava sem ligar a uma partida
  if not exists (select 1 from public.partidas where id = p_partida_id) then
    p_partida_id := null;
  end if;

  insert into public.eventos (placar_id, partida_id, modo, tipo, time,
                              placar_a, placar_b, sets_a, sets_b, periodo, tempo_jogo_s,
                              games_a, games_b, faltas_a, faltas_b,
                              vantagens_a, vantagens_b, punicoes_a, punicoes_b,
                              rodando, tiebreak, periodo_encerrado, sets_jogados)
  values (v_placar, p_partida_id, p_modo, p_tipo, p_time,
          p_placar_a, p_placar_b, p_sets_a, p_sets_b, p_periodo, p_tempo_jogo_s,
          p_games_a, p_games_b, p_faltas_a, p_faltas_b,
          p_vantagens_a, p_vantagens_b, p_punicoes_a, p_punicoes_b,
          p_rodando, p_tiebreak, p_periodo_encerrado, left(coalesce(p_sets_jogados, ''), 40))
  returning id into novo_id;

  return novo_id;
end;
$$;

revoke execute on function public.registrar_evento(text, bigint, text, text, text, int, int, int, int, int, int,
  int, int, int, int, int, int, int, int, boolean, boolean, boolean, text) from public, authenticated;
grant execute on function public.registrar_evento(text, bigint, text, text, text, int, int, int, int, int, int,
  int, int, int, int, int, int, int, int, boolean, boolean, boolean, text) to anon;

-- 4) Avisa a API do Supabase que a tabela e a função mudaram
notify pgrst, 'reload schema';

-- Testes (rodar um bloco por vez; troque TOKEN pelo valor de
--   select placar_id, token from public.segredos;)
-- Chamada do firmware ANTIGO (sem os campos novos) -> deve retornar o id
--   set role anon;
--   select public.registrar_evento('TOKEN', null, 'futebol', 'ponto', 'A', 1, 0, 0, 0, 1, 120);
--   reset role;
-- Chamada nova, tênis -> deve retornar o id
--   set role anon;
--   select public.registrar_evento('TOKEN', null, 'tenis', 'ponto', 'A', 2, 1, 1, 0, 2, 0,
--          p_games_a => 3, p_games_b => 2, p_sets_jogados => '6-4');
--   reset role;
-- Conferir e limpar os testes:
--   select id, modo, tipo, placar_a, placar_b, games_a, games_b, sets_jogados
--   from public.eventos order by id desc limit 2;
--   delete from public.eventos where id in (ID1, ID2);   -- os ids que os testes retornaram
