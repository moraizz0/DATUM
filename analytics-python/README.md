# Datum · Ciência de dados

Serviço em Python responsável pelo ETL do Datum. Recebe do back-end as linhas já validadas, valida de novo, limpa e padroniza os dados, calcula os indicadores estatísticos, gera as frases de análise e grava tudo no PostgreSQL. O dashboard do front-end mostra o resultado gravado por este serviço.

| | Endereço |
|---|---|
| Serviço em produção | https://datum-l0mu.onrender.com |
| Health check local | http://localhost:8000/saude |
| Swagger UI (local) | http://localhost:8000/docs |
| ReDoc (local) | http://localhost:8000/redoc |

## Tecnologias

| Pacote | Uso |
|---|---|
| FastAPI + Uvicorn | API HTTP e servidor |
| Pydantic | Validação do corpo da requisição `/etl` |
| pandas + NumPy | Tratamento dos dados em tabelas |
| SciPy | Correlação de Pearson e Spearman |
| SQLAlchemy + psycopg 3 | Conexão e gravação no PostgreSQL |
| python-dotenv | Leitura do `.env` |
| pytest | Testes da validação e do preparo dos dados |

## Fluxo dos dados

```mermaid
flowchart TD
    J["Back-end Spring<br/>POST /etl + X-ETL-Key"] --> A["api.py<br/>confere a chave e o corpo"]
    A --> M["main.py<br/>processar_lote()"]
    M --> V["validacao.py<br/>valida cada linha"]
    V --> T["limpeza.py<br/>padroniza e converte"]
    T --> C["analise.py<br/>calcula os indicadores"]
    C --> I["insights.py<br/>gera as frases"]
    I --> L1["banco.py<br/>cria o lote: PROCESSANDO"]
    L1 --> G["banco.py<br/>grava clientes, contratos e estatísticas<br/>em uma transação"]
    G --> P["Lote: PROCESSADO"]
    G -. "falha" .-> E["Lote: ERRO<br/>com o motivo"]
    V -. "nenhuma linha válida" .-> R["422 com os motivos"]
    G --> DB[("PostgreSQL")]
    P --> OK["200 com loteId e resumo"]
```

1. O back-end envia as linhas válidas para `POST /etl`, com a chave no cabeçalho `X-ETL-Key`.
2. O serviço valida, limpa e calcula tudo em memória. Se nenhuma linha sobrar, responde 422 e não grava nada.
3. Só então cria o lote com status PROCESSANDO e grava clientes, contratos e o JSON de estatísticas em uma única transação.
4. Em caso de sucesso, o lote passa para PROCESSADO. Se a gravação falhar, o lote fica como ERRO, com o motivo na coluna `mensagem`, e a API responde 500.

O serviço não devolve as estatísticas ao back-end. Ele grava no banco, e o back-end lê de lá. A resposta traz apenas o resumo: id do lote, contagens, linhas rejeitadas e avisos.

### Processamento de um lote

```mermaid
sequenceDiagram
    participant S as Back-end
    participant A as api.py
    participant M as main.py
    participant B as banco.py
    participant DB as PostgreSQL
    S->>A: POST /etl
    A->>M: processar_lote(engine, arquivo, contagens, linhas)
    M->>M: preparar(): validar, limpar, calcular
    M->>B: criar_lote()
    B->>DB: INSERT upload_lote (PROCESSANDO)
    M->>B: gravar_resultado()
    B->>DB: BEGIN
    B->>DB: INSERT consultor e servico (se não existirem)
    B->>DB: INSERT cliente e contrato
    B->>DB: INSERT estatistica_lote (JSON)
    B->>DB: UPDATE upload_lote (PROCESSADO)
    B->>DB: COMMIT
    M-->>A: id do lote e relatório
    A-->>S: 200
```

## Etapas do processamento

### Validação · `validacao.py`

Terceira camada de validação, depois do front-end e do back-end. Cada linha recebe uma lista de erros (a linha é recusada) e de avisos (a linha segue, com o ajuste feito). Usa as funções de `limpeza.py`, então segmento, serviço, número e data seguem uma única regra.

| Tipo | Regra |
|---|---|
| Erro | Campo obrigatório vazio (código, nome, consultor, segmento, nível, faturamento, serviços, data) |
| Erro | Código com caracteres fora de letras, números, `-` e `_`; código repetido no mesmo envio |
| Erro | Segmento não reconhecido; nível diferente de A, B ou C |
| Erro | Faturamento não numérico, negativo ou acima de 1 trilhão |
| Erro | Nenhum serviço informado; data inválida; UF que não tenha 2 letras |
| Aviso | Espaços extras removidos; texto cortado no tamanho máximo da coluna |
| Aviso | Segmento padronizado; nome do consultor ajustado; nível ou UF convertidos para maiúscula |
| Aviso | Faturamento zero; data no futuro; possível duplicidade (mesmo nome, faturamento e data com outro código) |

### Limpeza e padronização · `limpeza.py`

| Dado | Tratamento | Antes | Depois |
|---|---|---|---|
| Textos | Remove espaços no início, no fim e repetidos | `"  Ana   Souza "` | `"Ana Souza"` |
| Consultor | Nome próprio, com `de`, `da`, `do`, `das`, `dos` e `e` em minúsculo | `ANA SOUZA` | `Ana Souza` |
| Consultor | Idem | `maria da silva` | `Maria da Silva` |
| Segmento | Converte variações para o nome oficial, ignorando acento, caixa e pontuação | `IND.` | `Indústria` |
| Segmento | Idem | `TI` | `Tecnologia` |
| Nível | Maiúscula; só A, B ou C | `nivel b` | `B` |
| UF | Maiúscula | `sp` | `SP` |
| Serviços | Separa por `;`, remove repetições, ignora caixa e usa o nome oficial | `internet dedicada; BACKUP; backup` | `["Internet Dedicada", "Backup"]` |
| Faturamento | Aceita `R$`, ponto de milhar e vírgula decimal | `R$ 1.850.000,50` | `1850000.5` |
| Data | Aceita `aaaa-mm-dd`, `dd/mm/aaaa` e número de série do Excel | `05/03/2024` | `2024-03-05` |
| Data | Idem | `45356` (Excel) | `2024-03-05` |

Segmentos oficiais: Indústria, Comércio, Serviços, Saúde, Educação e Tecnologia. Serviços oficiais: Internet Dedicada, Link Empresarial, Firewall, Backup, MPLS e Cloud.

Regras de descarte (a linha não entra nos cálculos nem no banco):

- campo obrigatório vazio ou inválido;
- segmento não reconhecido;
- nível fora de A, B ou C;
- faturamento negativo ou não numérico;
- data inválida;
- código de cliente duplicado.

### Indicadores · `analise.py`

| Grupo | Indicadores |
|---|---|
| Resumo geral | Clientes, faturamento total, média, mediana, desvio padrão, mínimo, máximo, Q1, Q3 e coeficiente de variação |
| Mais frequentes | Segmento, nível e serviço mais frequentes (moda); média de serviços por cliente; número de consultores |
| Por segmento, nível e consultor | Clientes, percentual de clientes, faturamento total e percentual do faturamento, média, mediana, desvio padrão, mínimo e máximo |
| Por serviço | Clientes que contrataram, percentual e faturamento médio |
| Por mês | Contratações, faturamento e total acumulado |
| Correlação | Pearson e Spearman entre a quantidade de serviços e o faturamento, com interpretação da força |
| Maiores clientes | Os cinco clientes de maior faturamento |
| Qualidade | Linhas recebidas, válidas, inválidas e com aviso |

#### Medidas estatísticas

| Medida | Como é calculada | Para que serve |
|---|---|---|
| Média | Soma dos faturamentos dividida pela quantidade de clientes | Valor típico, sensível a clientes muito grandes |
| Mediana | Valor do meio, com os dados em ordem | Valor típico que resiste a extremos |
| Desvio padrão | Amostral (`ddof=1`); precisa de pelo menos 2 clientes | Quanto os valores se afastam da média |
| Amplitude | Máximo menos mínimo, calculada a partir dos campos `maximo` e `minimo` do JSON | Tamanho da faixa de valores |
| Coeficiente de variação | Desvio padrão dividido pela média (campo `coeficienteVariacao`) | Dispersão relativa, para comparar grupos de portes diferentes |
| Quartis | Q1 (25%) e Q3 (75%) com `quantile` do pandas | Onde ficam os 25% menores e os 25% maiores |

O JSON gravado traz `media`, `mediana`, `desvioPadrao`, `minimo`, `q1`, `q3`, `maximo` e `coeficienteVariacao`. A amplitude não é um campo do JSON: obtenha-a com `maximo - minimo`.

### Análises em texto · `insights.py`

Gera frases em português a partir dos indicadores. O dashboard e a tela de Insights exibem essas frases:

- segmento com a maior carteira;
- comparação entre média e mediana, indicando se poucos clientes grandes elevam a média;
- participação dos clientes nível A no faturamento;
- consultor com maior faturamento sob gestão;
- serviço mais contratado;
- distribuição das contratações ao longo dos meses;
- força e sentido da correlação entre serviços e faturamento.

### Gravação · `banco.py`

Único módulo que acessa o banco. Grava:

| Tabela | Conteúdo |
|---|---|
| `upload_lote` | O lote, com status, contagens e mensagem |
| `consultor` e `servico` | Reaproveitados quando o nome já existe (`ON CONFLICT DO NOTHING`) |
| `cliente` | Um registro por cliente tratado, ligado ao lote e ao consultor |
| `contrato` | Um registro por serviço contratado, com a data |
| `estatistica_lote` | O JSON completo dos indicadores, de onde o dashboard lê |

Toda a gravação de um lote acontece em uma transação: ou o lote inteiro é gravado, ou nada muda.

## API

O FastAPI gera a documentação interativa automaticamente:

| Documentação | Uso | Local |
|---|---|---|
| Swagger UI | Consultar as rotas e testá-las pelo navegador | http://localhost:8000/docs |
| ReDoc | Leitura da especificação, com os modelos de cada rota | http://localhost:8000/redoc |

| Método | Rota | Função |
|---|---|---|
| GET | `/saude` | Verifica se o serviço está no ar |
| POST | `/validar` | Só valida as linhas e devolve válidas, rejeitadas e avisos. Não calcula nem grava |
| POST | `/testar` | Valida e calcula e devolve os indicadores, sem gravar no banco |
| POST | `/etl` | Valida, calcula e grava um lote. Chamado pelo back-end |

As rotas `/validar`, `/testar` e `/etl` exigem o cabeçalho `X-ETL-Key` quando `ETL_API_KEY` está preenchida. Se a variável estiver vazia, a chave não é exigida (use só em estudo local).

### `GET /saude`

Responde `{"status": "ok"}`.

### `POST /etl`

Chamado pelo back-end.

| Campo do corpo | Tipo | Descrição |
|---|---|---|
| `arquivoNome` | texto | Nome da planilha (padrão `planilha.xlsx`) |
| `recebidas` | número | Total de linhas da planilha. Se omitido, usa a quantidade de `linhas` |
| `invalidas` | número | Linhas já recusadas pelo front-end e pelo back-end |
| `comAviso` | número | Linhas válidas que tinham aviso |
| `linhas` | lista | Linhas válidas, em camelCase (`codigoCliente`, `nomeCliente`, `nivelCliente`, `faturamentoAnual`, `servicosContratados`, `dataContratacao`, `cidade`, `uf`, `consultor`, `segmento`) |

Exemplo:

```json
{
  "arquivoNome": "clientes.xlsx",
  "recebidas": 2,
  "invalidas": 0,
  "comAviso": 0,
  "linhas": [
    {
      "codigoCliente": "CTI001",
      "nomeCliente": "Metalúrgica Horizonte",
      "consultor": "Ana Souza",
      "segmento": "Indústria",
      "nivelCliente": "A",
      "faturamentoAnual": 1850000,
      "servicosContratados": "Internet Dedicada;Firewall",
      "dataContratacao": "2025-01-15",
      "cidade": "Campinas",
      "uf": "SP"
    }
  ]
}
```

| Código | Situação |
|---|---|
| 200 | Processado e gravado: `{"ok": true, "loteId": ..., "linhasValidas": ..., "linhasInvalidas": ..., "rejeitadas": [...], "avisos": [...]}` |
| 401 | `X-ETL-Key` ausente ou incorreta |
| 422 | Nenhuma linha enviada, ou nenhuma linha passou na validação (`detail` traz as rejeitadas) |
| 500 | Falha no processamento ou no banco. O lote fica com status ERRO e o motivo |

### `POST /validar` e `POST /testar`

Recebem uma lista de linhas (o corpo é o próprio array, sem o objeto `Pedido`). `/validar` devolve o relatório de validação. `/testar` devolve `{"validacao": ..., "dashboard": ...}` e não acessa o banco. Servem para conferir mudanças na validação, na limpeza ou nos cálculos com o arquivo `amostras/clientes.json`.

## Estrutura

| Arquivo | Responsabilidade |
|---|---|
| `api.py` | Rotas da API e verificação da chave |
| `main.py` | Coordena o processamento de um lote (`preparar` e `processar_lote`) |
| `validacao.py` | Validação linha a linha, com erros e avisos |
| `limpeza.py` | Limpeza, padronização e conversão de tipos |
| `analise.py` | Cálculo dos indicadores |
| `insights.py` | Frases de análise |
| `banco.py` | Conexão e gravação no PostgreSQL |
| `config.py` | Leitura do `.env` e montagem da URL de conexão |
| `testar_conexao.py` | Testa a conexão com o banco |
| `amostras/clientes.json` | Linhas de exemplo |
| `tests/test_validacao.py` | Testes automatizados |
| `requirements.txt` | Dependências |

## Configuração

Copie `.env.example` para `.env` e preencha:

| Variável | Descrição |
|---|---|
| `DB_HOST` | Servidor do banco (no Azure: `<servidor>.postgres.database.azure.com`) |
| `DB_PORT` | Porta, normalmente `5432` |
| `DB_NAME` | Nome do banco |
| `DB_USER`, `DB_PASSWORD` | Credenciais |
| `DB_SSLMODE` | `require` para Azure e Neon |
| `ETL_API_KEY` | Chave exigida em `X-ETL-Key`; igual a `ETL_KEY` do back-end |

Para gerar a chave:

```
python -c "import secrets; print(secrets.token_urlsafe(32))"
```

No Azure, o IP público da máquina precisa estar liberado no firewall do servidor (somente IPv4). Se a conexão estourar o tempo, confira o IP atual e a regra de firewall.

## Execução

Pré-requisito: Python 3.11 ou superior.

```
cd analytics-python
python -m venv .venv
.venv\Scripts\Activate.ps1          # Linux e macOS: source .venv/bin/activate
pip install -r requirements.txt
uvicorn api:app --port 8000
```

O serviço fica em http://localhost:8000, com a documentação em http://localhost:8000/docs.

Se mover a pasta do projeto, recrie o ambiente virtual (`deactivate`, apague `.venv` e repita os passos acima): o ambiente guarda o caminho antigo e para de funcionar.

As tabelas são criadas pelo back-end. Rode o back-end ao menos uma vez antes do primeiro `POST /etl`.

## Testes

### 1. Testes automatizados (sem banco)

```
python -m pytest tests -q
```

Cobrem a validação de linhas e o preparo dos dados (`preparar`), sem acessar o banco.

### 2. Conexão com o banco

```
python testar_conexao.py
```

Mostra a versão do PostgreSQL e a quantidade de lotes já gravados, ou avisa se as tabelas ainda não existem.

### 3. Processamento sem gravar

Com o serviço no ar, abra http://localhost:8000/docs, escolha `POST /testar` e envie o conteúdo de `amostras/clientes.json` (informe a chave em `X-ETL-Key`, se o `.env` tiver `ETL_API_KEY`). A resposta traz os indicadores, e nada é gravado.

### 4. Gravação de ponta a ponta

Com Python, back-end e front-end no ar, envie uma planilha válida pela tela de Upload e confira no banco:

```sql
SELECT id, status, total_linhas, linhas_validas, linhas_invalidas, mensagem
FROM upload_lote ORDER BY id DESC LIMIT 1;
```

O último lote deve estar com status `PROCESSADO`.
