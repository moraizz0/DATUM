# Datum

Aplicação web que lê planilhas comerciais de clientes, valida os dados, calcula indicadores estatísticos e mostra o resultado em um dashboard e em uma tela de insights. O usuário vê os erros da planilha antes do envio, e somente os dados válidos são gravados.

Projeto Integrador do curso de Análise e Desenvolvimento de Sistemas (ADS), SENAI. A documentação de cada camada está no README da sua pasta.

## Endereços

| Serviço | Produção | Local |
|---|---|---|
| Aplicação (front-end) | https://datum-ruddy.vercel.app/ | http://localhost:5173 | 
| API (back-end) | https://datum-api-daniel.onrender.com | http://localhost:8080/api/health |
| Serviço de dados (Python) | https://datum-l0mu.onrender.com | http://localhost:8000/saude |

Enquanto o deploy não for feito, o projeto roda apenas localmente.

## Pastas do repositório

| Pasta | Papel | Documentação |
|---|---|---|
| `frontend-vue/` | Interface em Vue 3: login e cadastro, leitura e validação da planilha, envio das linhas válidas, dashboard, insights e gestão de contas. Não acessa o banco. | [frontend-vue/README.md](frontend-vue/README.md) |
| `backend-java/` | API em Spring Boot: autenticação (JWT), autorização, validação no servidor e chamada ao Python. Só grava a tabela `usuario`. | [backend-java/README.md](backend-java/README.md) |
| `analytics-python/` | Serviço em FastAPI: valida de novo, limpa e padroniza os dados, calcula as estatísticas e grava os dados analíticos no banco. | [analytics-python/README.md](analytics-python/README.md) |

## Arquitetura

```mermaid
flowchart LR
    U(("Usuário")) --> F["Front-end<br/>Vue 3 · porta 5173"]
    F -->|"HTTP + JSON<br/>Authorization: Bearer token"| B["Back-end<br/>Spring Boot · porta 8080"]
    B -->|"POST /etl<br/>X-ETL-Key"| P["Python<br/>FastAPI · porta 8000"]
    B -->|"lê e grava<br/>tabela usuario"| DB[("PostgreSQL")]
    B -->|"lê lotes e estatísticas<br/>para o dashboard"| DB
    P -->|"grava lote, clientes,<br/>contratos e estatísticas"| DB
```

Regras da arquitetura:

- O front-end conversa somente com o back-end. Nunca fala com o Python nem com o banco.
- A planilha é validada em três camadas: navegador, back-end e Python. A validação do navegador melhora a experiência, mas não substitui a do servidor, porque tudo o que roda no navegador pode ser alterado.
- Cada tabela tem um único responsável pela gravação. O back-end grava `usuario`. O Python grava `upload_lote`, `cliente`, `consultor`, `servico`, `contrato` e `estatistica_lote`. O back-end só lê essas últimas, para o dashboard.
- O Python aceita pedidos apenas com a chave combinada com o back-end, no cabeçalho `X-ETL-Key`.

## Fluxo de uma planilha

1. O usuário escolhe o arquivo `.xlsx`, `.xls` ou `.csv` na tela de Upload.
2. O front-end lê o arquivo, valida cada linha e mostra o relatório de validação na própria tela.
3. O usuário envia apenas as linhas válidas (`POST /api/uploads/validadas`).
4. O back-end valida de novo e encaminha as linhas válidas ao Python (`POST /etl`).
5. O Python cria o lote, valida pela terceira vez, limpa, calcula e grava tudo em uma transação.
6. O dashboard e a tela de Insights leem o resultado pelo back-end (`GET /api/dashboard`).

## Banco de dados

PostgreSQL. No projeto foi usado o Azure Database for PostgreSQL com `sslmode=require`; o mesmo código funciona em outro PostgreSQL com SSL, como o Neon. As tabelas são criadas pelo back-end ao iniciar, com o arquivo `backend-java/src/main/resources/schema.sql`.

```mermaid
erDiagram
    UPLOAD_LOTE ||--o{ CLIENTE : "origina"
    UPLOAD_LOTE ||--o| ESTATISTICA_LOTE : "gera"
    CONSULTOR ||--o{ CLIENTE : "atende"
    CLIENTE ||--o{ CONTRATO : "possui"
    SERVICO ||--o{ CONTRATO : "compõe"
    USUARIO {
        bigint id PK
        varchar nome
        varchar email UK
        varchar senha_hash
        varchar perfil
        varchar status
        timestamp criado_em
    }
    UPLOAD_LOTE {
        bigint id PK
        varchar arquivo_nome
        varchar status
        int total_linhas
        int linhas_validas
        int linhas_invalidas
        int linhas_com_aviso
        varchar mensagem
        timestamp criado_em
    }
    CLIENTE {
        bigint id PK
        bigint lote_id FK
        varchar codigo_cti
        varchar nome
        bigint consultor_id FK
        varchar segmento
        char nivel
        numeric faturamento_anual
        varchar cidade
        char uf
    }
    CONSULTOR {
        bigint id PK
        varchar nome UK
    }
    SERVICO {
        bigint id PK
        varchar nome UK
    }
    CONTRATO {
        bigint id PK
        bigint cliente_id FK
        bigint servico_id FK
        date data_contratacao
    }
    ESTATISTICA_LOTE {
        bigint id PK
        bigint lote_id UK
        timestamp gerado_em
        text resultado
    }
```

O segmento é guardado como texto na tabela `cliente`, com os valores padronizados: Indústria, Comércio, Serviços, Saúde, Educação e Tecnologia.

## Tecnologias

| Camada | Tecnologias |
|---|---|
| Front-end | Vue 3, Vite, Pinia, Vue Router, Axios, Tailwind CSS, Chart.js, xlsx |
| Back-end | Java 21, Spring Boot 3.5, Spring Web, Spring Security, Spring Data JPA, Bean Validation, JJWT, driver PostgreSQL |
| Ciência de dados | Python, FastAPI, Uvicorn, Pydantic, pandas, NumPy, SciPy, SQLAlchemy, psycopg |
| Banco de dados | PostgreSQL |

## Como executar localmente

Pré-requisitos: Node.js 20 ou superior, Java 21, Maven, Python 3.11 ou superior e um banco PostgreSQL acessível. Se o banco for o do Azure, o IP público da sua rede precisa estar liberado no firewall do servidor.

### 1. Configurar os arquivos `.env`

Em cada pasta, copie `.env.example` para `.env` e preencha. Os arquivos `.env` não vão para o Git.

| Pasta | Variáveis |
|---|---|
| `analytics-python` | `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `DB_SSLMODE`, `ETL_API_KEY` |
| `backend-java` | `DB_URL`, `DB_USER`, `DB_PASSWORD`, `JWT_SECRET`, `JWT_EXPIRATION_MINUTES`, `CORS_ORIGINS`, `ADMIN_NOME`, `ADMIN_EMAIL`, `ADMIN_PASSWORD`, `UPLOAD_MAX_LINHAS`, `ETL_ENABLED`, `ETL_URL`, `ETL_KEY` |
| `frontend-vue` | `VITE_API_URL`, `VITE_MOCK_AUTH` |

`ETL_API_KEY` (Python) e `ETL_KEY` (back-end) são a mesma senha, inventada por você. Para gerar:

```
python -c "import secrets; print(secrets.token_urlsafe(32))"
```

### 2. Subir os serviços, nesta ordem

```
# 1. Python (porta 8000)
cd analytics-python
python -m venv .venv
.venv\Scripts\Activate.ps1          # Linux/macOS: source .venv/bin/activate
pip install -r requirements.txt
uvicorn api:app --port 8000

# 2. Back-end (porta 8080)
cd backend-java
mvn spring-boot:run

# 3. Front-end (porta 5173)
cd frontend-vue
npm install
npm run dev
```

O Python pode subir antes do back-end, mas as tabelas só existem depois que o back-end roda pela primeira vez. Por isso, suba o back-end antes de enviar qualquer planilha.

Abra http://localhost:5173. Na primeira execução, o back-end cria as tabelas e o usuário administrador (`ADMIN_EMAIL` e `ADMIN_PASSWORD`).

### 3. Conferir

| Verificação | Resultado esperado |
|---|---|
| http://localhost:8000/saude | `{"status":"ok"}` |
| http://localhost:8080/api/health | `{"status":"ok"}` |
| Login no site com o administrador | Abre o Dashboard |
| Envio de uma planilha válida | Mensagem de sucesso e dados no Dashboard |

## Acesso de usuários

Quem se cadastra fica com status pendente. O administrador aprova ou bloqueia a conta na tela Usuários. Só contas aprovadas conseguem entrar.

Esta versão do Datum não tem recuperação de senha. Quem está logado pode trocar a própria senha na aba "Minha senha", informando a senha atual.

## API do back-end

| Método | Rota | Acesso |
|---|---|---|
| GET | `/api/health` | Público |
| POST | `/api/auth/register` | Público |
| POST | `/api/auth/login` | Público |
| POST | `/api/auth/change-password` | Autenticado |
| GET | `/api/auth/me` | Autenticado |
| GET | `/api/admin/usuarios` | Administrador |
| PATCH | `/api/admin/usuarios/{id}/status` | Administrador |
| POST | `/api/uploads/validadas` | Autenticado |
| GET | `/api/dashboard` | Autenticado |
| GET | `/api/dashboard/lotes` | Autenticado |

Rotas autenticadas exigem `Authorization: Bearer <token>`.

## Testes

Python, na pasta `analytics-python` com o ambiente virtual ligado:

```
python -m pytest tests -q
```

Teste manual do fluxo completo: com os três serviços no ar, envie a planilha de modelo (botão "Baixar modelo de planilha" na tela de Upload) e confira no banco:

```sql
SELECT id, status, mensagem FROM upload_lote ORDER BY id DESC;
```

O lote mais recente deve estar com status `PROCESSADO`.

## Documentação das camadas

- [Front-end](frontend-vue/README.md)
- [Back-end](backend-java/README.md)
- [Ciência de dados](analytics-python/README.md)