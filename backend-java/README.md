# Datum · Back-end

API em Java com Spring Boot. É a única porta de entrada do front-end: autentica o usuário, controla quem pode fazer o quê, valida de novo a planilha e repassa as linhas válidas ao serviço Python, que faz o processamento e a gravação.

API em produção: https://datum-api-daniel.onrender.com. Local: http://localhost:8080 (verificação em http://localhost:8080/api/health).

## Tecnologias

| Tecnologia | Uso |
|---|---|
| Java 21 | Linguagem |
| Spring Boot 3.5 | Aplicação e configuração |
| Spring Web | Controllers REST |
| Spring Security | Filtro de autenticação, regras de acesso e CORS |
| Spring Data JPA (Hibernate) | Acesso à tabela `usuario` |
| Bean Validation | Validação dos corpos de cadastro e login |
| JJWT 0.12 | Geração e leitura do token JWT |
| BCrypt | Hash das senhas |
| Driver JDBC PostgreSQL | Conexão com o banco |
| `JdbcTemplate` | Leitura (somente consulta) dos lotes e das estatísticas do dashboard |
| Maven | Build e execução |

## O que esta camada faz

| Função | Descrição |
|---|---|
| Cadastro e login | Cria contas pendentes, confere a senha e emite o token JWT |
| Autorização | Libera ou bloqueia cada rota pelo token e pelo perfil (usuário ou administrador) |
| Troca de senha | O usuário logado troca a própria senha, informando a senha atual |
| Gestão de contas | O administrador lista, aprova, bloqueia e reativa contas |
| Validação da planilha | Revalida cada linha recebida do front-end |
| Chamada ao Python | Envia as linhas válidas ao `POST /etl` do serviço Python |
| Leitura do dashboard | Devolve ao front-end o resultado que o Python gravou |

### Regra de ouro

O back-end nunca confia no que o front-end envia (never trust the client). Mesmo que o navegador já tenha validado, cada linha é conferida de novo. Quem altera o código do navegador, ou chama a API por fora do site, não consegue gravar dado inválido.

O back-end grava apenas a tabela `usuario`. Os dados da planilha são gravados pelo Python. A leitura do dashboard usa `JdbcTemplate` somente com `SELECT`.

## Arquitetura

```mermaid
flowchart LR
    F["Front-end"] -->|"HTTP + JSON"| C["controller<br/>recebe e responde"]
    C --> S["service<br/>regras de negócio"]
    S --> R["repository<br/>Spring Data JPA"]
    R --> DB[("PostgreSQL")]
    S -->|"POST /etl<br/>X-ETL-Key"| P["Python<br/>FastAPI"]
    S -.->|"JdbcTemplate<br/>só SELECT"| DB
    P --> DB
    SEC["config<br/>filtro JWT e CORS"] -.->|"protege"| C
```

Cada camada fala só com a vizinha: o controller não acessa o banco e o repository não conhece HTTP.

### Pacotes

Base: `src/main/java/br/com/datum`.

| Pacote | Responsabilidade |
|---|---|
| `controller` | Recebe a requisição HTTP e devolve a resposta. Sem regra de negócio |
| `service` | Regras de negócio: autenticação, validação, chamada ao Python, leitura do dashboard |
| `repository` | Interface Spring Data JPA da tabela `usuario` |
| `model` | Entidade `Usuario` e enums `PerfilUsuario` e `StatusUsuario` |
| `dto` | Objetos de entrada e saída da API (`record`), para não expor a entidade |
| `config` | Segurança, JWT, propriedades, usuário administrador inicial e exceção de API |

### Princípios aplicados

- Injeção por construtor: as dependências entram pelo construtor das classes, sem `@Autowired` em campos. Isso deixa as dependências explícitas e facilita testar.
- DTOs com `record`: imutáveis e curtos. A entidade `Usuario` nunca sai pela API, então o hash da senha não vaza.
- Tratamento centralizado de erros: `ErroHandler` (`@RestControllerAdvice`) converte exceções em respostas `{"erro": "mensagem"}`. Erros de validação trazem também o mapa `campos`.
- Configuração por variáveis de ambiente: `application.properties` lê tudo de `.env` ou do ambiente. Não há senha no código.

## Fluxo de envio de uma planilha

```mermaid
sequenceDiagram
    participant F as Front-end
    participant C as UploadController
    participant U as UploadService
    participant V as ClienteValidacaoService
    participant E as PythonEtlService
    participant P as Python (FastAPI)
    participant DB as PostgreSQL
    F->>C: POST /api/uploads/validadas (Bearer token)
    C->>U: processar(corpo)
    U->>V: valida cada linha
    V-->>U: linhas válidas, erros e avisos
    alt nenhuma linha válida
        U-->>F: 422
    else há linhas válidas
        U->>E: enviar(arquivo, contagens, linhas)
        E->>P: POST /etl (X-ETL-Key)
        P->>DB: grava lote, clientes e estatísticas
        P-->>E: 200 { ok, loteId, ... }
        E-->>U: resposta do Python
        U-->>F: 201 com o resumo do envio
    end
```

Se `ETL_ENABLED=false`, o back-end só valida e responde, sem chamar o Python. Nesse modo nada é gravado e o dashboard fica vazio.

## Mapa de classes

| Classe | Função |
|---|---|
| `DatumApplication` | Ponto de entrada |
| `config/AppProperties` | Propriedades `app.*` (JWT, CORS, administrador, limite de upload, Python) |
| `config/SecurityConfig` | Regras de acesso, CORS, sessão sem estado e resposta 401/403 em JSON |
| `config/JwtService` | Gera e valida o token |
| `config/JwtAuthenticationFilter` | Lê o cabeçalho `Authorization` e autentica a requisição |
| `config/UsuarioDetailsService` | Carrega o usuário para o Spring Security |
| `config/AdminInicial` | Cria o administrador na primeira execução, a partir do `.env` |
| `config/ApiException` | Exceção com código HTTP e mensagem para o cliente |
| `controller/AuthController` | `/api/auth/*` e `/api/health` |
| `controller/AdminUsuarioController` | `/api/admin/usuarios` |
| `controller/UploadController` | `/api/uploads/validadas` |
| `controller/DashboardController` | `/api/dashboard` |
| `controller/ErroHandler` | Respostas de erro padronizadas |
| `service/AuthService` | Cadastro, login e troca de senha |
| `service/UsuarioService` | Lista de contas, alteração de status e usuário logado |
| `service/UploadService` | Orquestra a validação e o envio ao Python |
| `service/ClienteValidacaoService` | Regras de validação de cada linha |
| `service/Padronizacao`, `Colunas`, `Datas` | Apoio: limpeza de texto, nomes de colunas e leitura de datas |
| `service/PythonEtlService` | Chamada HTTP ao Python e tradução dos erros dele |
| `service/DashboardService` | Lê o lote e o JSON de estatísticas gravados pelo Python |
| `repository/UsuarioRepository` | Consultas da tabela `usuario` |
| `model/Usuario`, `PerfilUsuario`, `StatusUsuario` | Entidade e enums |
| `dto/AuthDtos`, `UsuarioDto`, `UploadDtos`, `ClienteDTO` | Objetos de entrada e saída |

## Endpoints

| Método | Rota | Acesso | Descrição |
|---|---|---|---|
| GET | `/api/health` | Público | Verifica se a API está no ar |
| POST | `/api/auth/register` | Público | Cria uma conta com status pendente |
| POST | `/api/auth/login` | Público | Devolve o token e os dados do usuário |
| POST | `/api/auth/change-password` | Autenticado | Corpo `{"senhaAtual": "...", "novaSenha": "..."}`. Troca a própria senha |
| GET | `/api/auth/me` | Autenticado | Dados do usuário logado |
| GET | `/api/admin/usuarios?status=` | Administrador | Lista contas; o filtro `status` é opcional |
| PATCH | `/api/admin/usuarios/{id}/status` | Administrador | Corpo `{"status": "APROVADO"}`; também aceita `BLOQUEADO` e `PENDENTE` |
| POST | `/api/uploads/validadas` | Autenticado | Recebe as linhas aprovadas pelo front-end |
| GET | `/api/dashboard?loteId=` | Autenticado | Estatísticas do lote; sem `loteId`, usa o mais recente |
| GET | `/api/dashboard/lotes` | Autenticado | Lista dos lotes já processados |

Rotas autenticadas exigem `Authorization: Bearer <token>`. Exemplos prontos de cada chamada estão em `docs/requests.http`.

Erros seguem o formato `{"erro": "mensagem"}`, com `campos` quando a falha é de validação de campos.

### Códigos HTTP

| Código | Quando |
|---|---|
| 200 | Consulta ou alteração feita |
| 201 | Conta criada ou planilha processada |
| 400 | Campos inválidos, JSON malformado, senha longa demais, senha atual incorreta ou nova senha igual à atual, nenhuma linha enviada, tentativa de alterar o próprio acesso |
| 401 | Sem token, token inválido ou expirado, e-mail ou senha incorretos |
| 403 | Conta pendente ou bloqueada, ou rota de administrador sem perfil de administrador |
| 404 | Rota inexistente, usuário inexistente ou nenhum lote processado |
| 405 | Método não permitido na rota |
| 409 | E-mail já cadastrado |
| 422 | Nenhuma linha passou na validação (no back-end ou no Python) |
| 500 | Erro interno |
| 502 | O Python recusou a chave ou respondeu com erro |
| 503 | O Python não está acessível |

## Segurança

- Senhas guardadas com BCrypt. O hash nunca é devolvido pela API.
- Token JWT assinado com `JWT_SECRET`, validade padrão de 480 minutos. A API não guarda sessão (stateless), então não há cookie e o CSRF está desligado.
- O filtro JWT confere o token em toda rota, exceto cadastro, login e `/api/health`. As rotas `/api/admin/**` exigem o perfil de administrador.
- CORS libera apenas as origens de `CORS_ORIGINS`.
- A chamada ao Python leva o cabeçalho `X-ETL-Key`, um segredo combinado entre os dois serviços.
- O `.env` fica fora do Git. Troque `JWT_SECRET` e a senha do administrador em qualquer ambiente fora do seu computador.

## Banco de dados

O arquivo `src/main/resources/schema.sql` roda a cada inicialização (`spring.sql.init.mode=always`) e cria as sete tabelas com `CREATE TABLE IF NOT EXISTS`: `usuario`, `upload_lote`, `consultor`, `servico`, `cliente`, `contrato` e `estatistica_lote`. Pode rodar várias vezes sem apagar dados. O Hibernate não altera o esquema (`ddl-auto=none`).

O diagrama das tabelas está no [README da raiz](../README.md).

## Configuração

Copie `.env.example` para `.env` nesta pasta. O arquivo é lido por `spring.config.import`.

| Variável | Padrão | Descrição |
|---|---|---|
| `DB_URL` | `jdbc:postgresql://localhost:5432/datum` | URL JDBC. No Azure: `jdbc:postgresql://<servidor>.postgres.database.azure.com:5432/<banco>?sslmode=require` |
| `DB_USER` | vazio | Usuário do banco |
| `DB_PASSWORD` | vazio | Senha do banco |
| `JWT_SECRET` | vazio | Segredo de assinatura do token, com pelo menos 32 caracteres |
| `JWT_EXPIRATION_MINUTES` | `480` | Validade do token |
| `CORS_ORIGINS` | `http://localhost:5173` | Origens permitidas, separadas por vírgula |
| `ADMIN_NOME` | `Administrador` | Nome do administrador inicial |
| `ADMIN_EMAIL` | `admin@datum.local` | E-mail do administrador inicial |
| `ADMIN_PASSWORD` | vazio | Senha do administrador inicial |
| `UPLOAD_MAX_LINHAS` | `5000` | Limite de linhas por envio |
| `ETL_ENABLED` | `true` | `false` desliga a chamada ao Python |
| `ETL_URL` | `http://localhost:8000/etl` | Endereço do Python |
| `ETL_KEY` | vazio | Segredo enviado em `X-ETL-Key`; igual a `ETL_API_KEY` do Python |
| `SERVER_PORT` ou `PORT` | `8080` | Porta da API |

Cuidado com o `.env` desta pasta: o arquivo é lido como propriedades Java. Evite `\` e aspas nos valores.

## Execução

Pré-requisitos: Java 21, Maven e um PostgreSQL acessível.

```
mvn spring-boot:run
```

A API sobe em http://localhost:8080. Na primeira execução, ela cria as tabelas e o administrador. Depois de alterar qualquer arquivo `.java` ou o `.env`, pare e inicie de novo.

Para gerar o pacote:

```
mvn clean package
java -jar target/*.jar
```

## Testes

Não há testes automatizados nesta pasta. A verificação é manual, com o arquivo `docs/requests.http` (extensão REST Client do VS Code, ou IntelliJ):

1. `GET /api/health` responde `{"status":"ok"}`.
2. `POST /api/auth/login` com o administrador devolve o token.
3. `POST /api/uploads/validadas` sem o cabeçalho `Authorization` responde 401.
4. `POST /api/uploads/validadas` com token e sem linhas responde 400.
5. Com Python e banco no ar, o mesmo `POST` com linhas válidas responde 201.
6. `POST /api/auth/change-password` com token: senha atual correta e nova senha válida responde 200; senha atual errada ou nova senha igual à atual responde 400; sem token responde 401.