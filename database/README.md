# Banco de dados

Banco PostgreSQL do Datum, hospedado no Azure Database for PostgreSQL (`sslmode=require`). Guarda os usuários do sistema e os dados válidos de cada planilha processada, com os indicadores calculados para o dashboard. Linhas inválidas nunca são gravadas.

O diagrama das tabelas está no [README da raiz](../README.md#banco-de-dados).

## Arquivos

| Arquivo | Para que serve |
|---|---|
| `schema.sql` | Cópia do script que cria as tabelas, para consulta ou execução manual no DBeaver |
| `consultas.sql` | Consultas de leitura para ver os registros de cada tabela |

As tabelas são criadas automaticamente pelo back-end a cada inicialização, a partir de `backend-java/src/main/resources/schema.sql`. O script usa `CREATE TABLE IF NOT EXISTS` e pode rodar várias vezes sem perder dados. O `database/schema.sql` é uma cópia dele, e os dois arquivos devem ser mantidos iguais.

## Quem grava em cada tabela

| Tabela | Conteúdo | Gravada por |
|---|---|---|
| `usuario` | Contas, perfil (`USER` ou `ADMIN`) e status (`PENDENTE`, `APROVADO`, `BLOQUEADO`) | Back-end (Java) |
| `upload_lote` | Um registro por planilha enviada, com status e contagem de linhas | Python |
| `cliente` | Clientes válidos do lote, com segmento como texto padronizado | Python |
| `consultor` | Consultores, sem repetição | Python |
| `servico` | Serviços oferecidos, sem repetição | Python |
| `contrato` | Serviços contratados por cada cliente | Python |
| `estatistica_lote` | Indicadores do lote em JSON, lidos pelo dashboard | Python |

## Ver os registros

1. No DBeaver, conecte ao servidor do Azure (host, porta 5432, banco `postgres`, usuário e senha do `.env`, SSL ligado).
2. Abra um Editor SQL (Ctrl+]) e abra o arquivo `consultas.sql`.
3. Selecione uma consulta e execute com Ctrl+Enter.

O IP do computador usado na apresentação precisa estar liberado no firewall do servidor Azure.
