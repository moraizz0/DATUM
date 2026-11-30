-- =====================================================================
-- consultas.sql: consultas para VER OS DADOS gravados no banco do Datum.
-- Use no DBeaver (Editor SQL) conectado ao PostgreSQL do Azure.
-- Como usar: selecione UMA consulta, cole ou deixe selecionada e execute
-- com Ctrl+Enter. Linhas que começam com "--" são comentários.
-- Só leitura: nenhuma consulta abaixo altera dados.
-- =====================================================================


-- 1) USUÁRIOS DO SISTEMA (a senha aparece só como hash BCrypt, nunca pura).
SELECT id, nome, email, perfil, status, criado_em
  FROM usuario
 ORDER BY id;


-- 2) LOTES: cada planilha enviada vira um lote.
SELECT id, arquivo_nome, criado_em, status,
       total_linhas, linhas_validas, linhas_invalidas, linhas_com_aviso, mensagem
  FROM upload_lote
 ORDER BY id DESC;


-- 3) QUANTOS REGISTROS EXISTEM EM CADA TABELA.
SELECT 'usuario' AS tabela, COUNT(*) AS registros FROM usuario
UNION ALL SELECT 'upload_lote',      COUNT(*) FROM upload_lote
UNION ALL SELECT 'cliente',          COUNT(*) FROM cliente
UNION ALL SELECT 'consultor',        COUNT(*) FROM consultor
UNION ALL SELECT 'servico',          COUNT(*) FROM servico
UNION ALL SELECT 'contrato',         COUNT(*) FROM contrato
UNION ALL SELECT 'estatistica_lote', COUNT(*) FROM estatistica_lote;


-- 4) CLIENTES JÁ LIMPOS PELO PYTHON, do último lote processado.
--    O cliente guarda só o número (id) do consultor; o JOIN busca o nome.
SELECT c.codigo_cti, c.nome, c.segmento, co.nome AS consultor,
       c.nivel, c.faturamento_anual, c.cidade, c.uf
  FROM cliente c
  JOIN consultor co ON co.id = c.consultor_id
 WHERE c.lote_id = (SELECT MAX(id) FROM upload_lote WHERE status = 'PROCESSADO')
 ORDER BY c.nome;


-- 5) SERVIÇOS CONTRATADOS POR CADA CLIENTE (tabela contrato).
SELECT c.nome AS cliente, sv.nome AS servico, ct.data_contratacao
  FROM contrato ct
  JOIN cliente c  ON c.id  = ct.cliente_id
  JOIN servico sv ON sv.id = ct.servico_id
 ORDER BY c.nome, sv.nome;


-- 6) O MESMO NÚMERO DO GRÁFICO "Clientes por segmento", calculado direto no banco.
SELECT segmento, COUNT(*) AS clientes, SUM(faturamento_anual) AS faturamento
  FROM cliente
 WHERE lote_id = (SELECT MAX(id) FROM upload_lote WHERE status = 'PROCESSADO')
 GROUP BY segmento
 ORDER BY clientes DESC;


-- 7) O JSON QUE O DASHBOARD LÊ (tabela estatistica_lote, calculada pelo Python).
SELECT lote_id, gerado_em, resultado
  FROM estatistica_lote
 ORDER BY lote_id DESC;


-- 8) PEGANDO PEDAÇOS DO JSON: total de clientes, média e mediana.
--    "->" entra num campo do JSON; "->>" devolve o valor como texto.
SELECT lote_id,
       resultado::json -> 'resumo' ->> 'totalClientes' AS clientes,
       resultado::json -> 'resumo' ->> 'media'         AS media,
       resultado::json -> 'resumo' ->> 'mediana'       AS mediana
  FROM estatistica_lote
 ORDER BY lote_id DESC;


-- 9) AS FRASES (insights) QUE APARECEM NO FIM DO DASHBOARD.
SELECT json_array_elements_text(resultado::json -> 'insights') AS frase
  FROM estatistica_lote
 WHERE lote_id = (SELECT MAX(lote_id) FROM estatistica_lote);


-- ---------------------------------------------------------------------
-- LIMPAR PARA TESTAR DE NOVO (CUIDADO: apaga os dados enviados!)
-- Apagar os lotes também apaga clientes, contratos e estatísticas
-- (ON DELETE CASCADE). Usuários NÃO são apagados.
-- Para rodar, tire o "--" da linha abaixo. Não faça isso durante a apresentação.
-- DELETE FROM upload_lote;
-- ---------------------------------------------------------------------
