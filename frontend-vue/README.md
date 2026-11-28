# Datum · Front-end

Interface web do Datum, feita em Vue 3. Permite cadastrar e entrar no sistema, enviar a planilha de clientes, conferir os erros antes de qualquer gravação, acompanhar os indicadores em um dashboard e administrar as contas de usuário.

Aplicação em produção: PREENCHER após o deploy (por exemplo, na Vercel). Local: http://localhost:5173.

## Tecnologias

| Pacote | Uso |
|---|---|
| Vue 3 | Interface, com Composition API e `<script setup>` |
| Vite | Servidor de desenvolvimento e build |
| Vue Router 4 | Navegação entre telas e controle de acesso |
| Pinia | Estado global: sessão, tema, planilha e usuários |
| Axios | Comunicação com a API |
| xlsx | Leitura de `.xlsx`, `.xls` e `.csv` no navegador e geração da planilha modelo |
| Chart.js 4 | Gráficos do dashboard |
| Tailwind CSS 4 | Estilização, com modo claro e escuro |

## O que esta camada faz

- Login e cadastro. A conta nova fica pendente até a aprovação de um administrador.
- Troca da própria senha, na aba "Minha senha".
- Leitura da planilha no navegador e validação de cada linha, com relatório de erros e avisos.
- Envio apenas das linhas válidas ao back-end.
- Dashboard com indicadores e gráficos, e tela de Insights.
- Gestão de contas (aprovar, bloquear e reativar), somente para administradores.

O front-end não acessa o banco de dados. Toda informação passa pela API do back-end, que exige o token JWT.

### Por que validar no front-end

A validação no navegador existe para a usabilidade: o usuário vê o erro, a linha e o campo antes de enviar, e corrige sem esperar o servidor. Ela não substitui a validação do servidor, porque o código do navegador pode ser alterado por quem usa. Por isso o back-end e o Python validam tudo de novo.

## Experiência do usuário

```mermaid
flowchart LR
    A["Cadastro"] --> B["Aprovação pelo<br/>administrador"]
    B --> C["Login"]
    C --> D["Upload da planilha"]
    D --> E["Relatório de validação<br/>na mesma tela"]
    E -->|"corrige e envia de novo"| D
    E -->|"envia as válidas"| F["Dashboard e Insights"]
```

| Princípio | Como aparece na interface |
|---|---|
| Feedback antes do compromisso | A planilha é validada no navegador. O relatório mostra o que será enviado antes de qualquer gravação |
| Erros compreensíveis | Cada problema indica a linha, o campo, o tipo e a descrição, em português |
| Prevenção de erros | O botão de envio fica desabilitado quando não há linhas válidas e informa a quantidade a enviar |
| Estado do sistema visível | Textos de progresso (lendo, enviando, carregando), botões desabilitados durante as chamadas e etiquetas de status coloridas. O dashboard atualiza sozinho a cada 5 segundos enquanto o lote está em processamento |
| Estados vazios orientados | Sem planilha processada, o dashboard e a tela de Insights explicam a situação e levam para o Upload |
| Interação direta | Área de arrastar e soltar, com clique para selecionar como alternativa |
| Menu por perfil | A aba Usuários só aparece para administradores |
| Continuidade | A sessão é mantida ao recarregar a página (opção "Lembrar de mim"). Quando o token expira, a sessão é encerrada |
| Responsividade | Layout pensado primeiro para o celular e adaptado a tablet e computador. Celular (até 639 px): menu em linha rolável, botões de largura total e com 44 px de altura mínima, lista de usuários e detalhes do relatório em cartões, gráficos com fonte menor, rótulos curtos e legenda embaixo. Tablet (a partir de 768 px): cartões em 3 colunas, gráficos em 2 colunas e tabelas completas. Computador (a partir de 1024 px): cartões em 5 colunas. Campos com fonte de 16 px no celular, para o iPhone não ampliar a tela |
| Modo escuro | Botão no topo; a escolha fica salva no navegador |

As etiquetas de status seguem o mesmo significado em todo o sistema: verde para sucesso (aprovado, processado), âmbar para espera (pendente, processando) e vermelho para erro (bloqueado, erro).

## Arquitetura

As telas não chamam a API diretamente quando há estado compartilhado: a chamada passa por uma store do Pinia e pela instância do Axios. O Vue Router consulta a store de sessão para liberar ou bloquear cada tela.

```mermaid
flowchart LR
    V["Views<br/>src/views"] --> S["Stores (Pinia)<br/>src/stores"]
    S --> A["Axios<br/>src/services/api.js"]
    A -->|"Authorization: Bearer token"| B["API Spring Boot"]
    V -.->|"Dashboard e Insights<br/>só leitura"| A
    R["Vue Router<br/>src/router"] -.->|"auth.logado e auth.isAdmin"| S
    C["Componentes<br/>src/components"] --> V
```

Princípios usados:

- Separação de responsabilidades: a view mostra e captura eventos, a store guarda o estado e executa os processos, o serviço fala com a API.
- Componentização: gráficos, etiquetas de status, layouts e botão de tema são componentes reutilizados.
- Estado centralizado: sessão, planilha em análise, usuários e tema ficam em stores do Pinia.
- As telas de Dashboard e Insights, que só leem dados e guardam o resultado localmente, chamam a instância do Axios diretamente.

## Estrutura de `src/`

```
src/
  main.js                  cria o app e registra Pinia e Router
  App.vue
  style.css                Tailwind e as cores do tema (tokens)
  router/index.js          rotas e guarda de navegação
  stores/
    auth.js                sessão do usuário
    tema.js                modo claro e escuro
    upload.js              leitura, validação e envio da planilha
    usuarios.js            lista e altera o status das contas
  services/api.js          instância do Axios, interceptadores e mensagens de erro
  utils/
    planilha.js            leitura da planilha e geração do modelo
    insights.js            monta os cards da tela de Insights
  layouts/AppLayout.vue    cabeçalho e menu das telas internas
  components/
    AuthLayout.vue         moldura das telas de login e cadastro
    ThemeToggle.vue        botão do modo escuro
    BaseChart.vue          gráfico de barra, linha ou rosca
    StatusBadge.vue        etiqueta de status
  views/                   uma por tela
```

### Mapa de arquivos por domínio

| Domínio | Arquivos |
|---|---|
| Autenticação | `views/LoginView.vue`, `views/CadastroView.vue`, `views/MinhaSenhaView.vue`, `stores/auth.js`, `components/AuthLayout.vue` |
| Planilha | `views/UploadView.vue`, `stores/upload.js`, `utils/planilha.js` |
| Dashboard e insights | `views/DashboardView.vue`, `views/InsightsView.vue`, `components/BaseChart.vue`, `components/StatusBadge.vue`, `utils/insights.js` |
| Administração | `views/UsuariosView.vue`, `stores/usuarios.js` |
| Navegação e layout | `router/index.js`, `layouts/AppLayout.vue`, `views/HomeView.vue` |
| Tema | `stores/tema.js`, `components/ThemeToggle.vue`, `style.css` |
| Comunicação com a API | `services/api.js` |

## Rotas

| Rota | Tela | Acesso |
|---|---|---|
| `/` | Home | Público |
| `/login` | Login | Público (logado é redirecionado) |
| `/cadastro` | Cadastro | Público (logado é redirecionado) |
| `/app/dashboard` | Dashboard | Autenticado |
| `/app/upload` | Upload e relatório de validação | Autenticado |
| `/app/insights` | Insights | Autenticado |
| `/app/minha-senha` | Troca da própria senha | Autenticado |
| `/app/usuarios` | Administração de usuários | Administrador |

A guarda de navegação (`router.beforeEach`) roda antes de cada troca de tela:

- rota interna sem login: redireciona para `/login`;
- rota de administrador sem perfil de administrador: redireciona para o dashboard;
- login ou cadastro com usuário já logado: redireciona para o dashboard.

A guarda controla só a navegação. A proteção dos dados é do back-end, que exige o token em cada chamada.

## Pinia

Cada store é organizada em state (dados guardados), getters (valores calculados a partir do state) e actions (processos que alteram o state e chamam a API).

### `stores/auth.js`: sessão

| Parte | Itens |
|---|---|
| State | `token` e `usuario` (nome, e-mail e perfil) |
| Getters | `logado` (existe token) e `isAdmin` (perfil `ADMIN`) |
| Actions | `login(email, senha, lembrar)`, `cadastrar(dados)`, `alterarSenha(senhaAtual, novaSenha)`, `logout()` |

Com "Lembrar de mim", token e usuário ficam no `localStorage`. Sem essa opção, ficam no `sessionStorage` e somem ao fechar o navegador.

### `stores/upload.js`: planilha

| Parte | Itens |
|---|---|
| State | `etapa`, `arquivoNome`, `linhas` (como lidas), `erros`, `avisos`, `lendo`, `erroLeitura`, `resultado` |
| Getters | `temRelatorio`, `totalRegistros`, `linhasComErro`, `registrosValidos`, `registrosComAviso`, `percentualValidos`, `errosPorTipo`, `avisosPorTipo`, `errosPorCampo`, `linhasParaEnvio` |
| Actions | `carregarArquivo(arquivo)`, `validar()`, `registrarErro()`, `registrarAviso()`, `enviar()`, `reiniciar()` |

Cada erro e aviso guarda a linha, o campo, o tipo, a descrição e o valor encontrado.

Validações executadas em `validar()`:

| Tipo | Regra | Resultado |
|---|---|---|
| Campos vazios | Código, nome, consultor, segmento, nível, faturamento, serviços e data são obrigatórios | Erro |
| Registros duplicados | Código de cliente repetido na planilha | Erro |
| Dados fora do padrão | Código com caracteres inválidos; segmento fora da lista (Indústria, Comércio, Serviços, Saúde, Educação, Tecnologia); nível diferente de A, B ou C; faturamento não numérico ou negativo; data inválida ou anterior a 1990; UF sem 2 letras | Erro |
| E-mails inválidos | Formato do e-mail, apenas se a planilha tiver a coluna opcional `email` | Erro |
| Espaços desnecessários | Espaços no início, no fim ou repetidos | Aviso (removidos) |
| Textos a padronizar | "IND." vira Indústria; "JOÃO lima" vira João Lima; nível "b" vira B; UF "sp" vira SP | Aviso (corrigidos) |
| Possível duplicidade | Mesmo nome, faturamento e data com outro código | Aviso |

Linhas com erro não são enviadas. Linhas com aviso seguem já corrigidas (`linhasParaEnvio`).

### `stores/usuarios.js`: administração

| Parte | Itens |
|---|---|
| State | `lista`, `carregando`, `erro`, `alterando` |
| Getters | `pendentes` (quantidade de contas aguardando aprovação) |
| Actions | `carregar()` e `alterarStatus(id, status)` |

### `stores/tema.js`: tema

State `escuro`; action `alternar()`, que liga a classe `dark` no `<html>` e salva a escolha.

## Axios

Toda a configuração fica em `services/api.js`.

- Instância com `baseURL` lida de `VITE_API_URL`.
- Interceptador de requisição: adiciona `Authorization: Bearer <token>` em todas as chamadas.
- Interceptador de resposta: se a API responde `401` fora das rotas de login e cadastro, o token expirou, a sessão é apagada e o usuário volta ao login.
- `mensagemErro(erro, padrao)`: converte a falha em texto para a tela. O back-end responde erros no formato `{"erro": "mensagem"}`.

### Chamadas à API

| Onde | Requisição |
|---|---|
| `stores/auth.js` | `POST /api/auth/login`, `POST /api/auth/register`, `POST /api/auth/change-password` |
| `stores/usuarios.js` | `GET /api/admin/usuarios`, `PATCH /api/admin/usuarios/{id}/status` |
| `stores/upload.js` | `POST /api/uploads/validadas` |
| `views/DashboardView.vue` e `views/InsightsView.vue` | `GET /api/dashboard`, `GET /api/dashboard/lotes` |


## Dashboard e Insights

A tela de Dashboard consulta `GET /api/dashboard` e mostra:

- cartões: clientes, faturamento total, média, mediana e desvio padrão;
- gráficos (`BaseChart`): clientes por segmento e por nível, faturamento por consultor, serviços mais contratados e contratações por mês;
- os cinco maiores clientes e as frases de análise geradas pelo Python.

A tela de Insights monta cards de destaque, oportunidade e atenção a partir do mesmo JSON (`utils/insights.js`) e lista as frases do Python. Nas duas telas, uma caixa permite escolher um lote anterior (`GET /api/dashboard/lotes`). Os gráficos se redesenham ao alternar o modo escuro.

## Configuração

Copie `.env.example` para `.env`:

| Variável | Descrição |
|---|---|
| `VITE_API_URL` | Endereço do back-end, sem barra no final. Em desenvolvimento: `http://localhost:8080` |
| `VITE_MOCK_AUTH` | `true` liga um login simulado, sem back-end, útil só para ver as telas. Para usar o sistema de verdade, deixe `false` |

Variáveis `VITE_` são lidas na inicialização: depois de alterar o `.env`, reinicie o `npm run dev` ou gere o build de novo.

Com o login simulado ligado, o token é falso e o back-end responde 401, o que derruba a sessão ao abrir Usuários, Upload ou Dashboard.

## Execução

```
npm install
npm run dev
```

A aplicação abre em http://localhost:5173. O back-end precisa estar no ar para login, envio, dashboard e usuários.

## Build

```
npm run build
npm run preview
```

O build é gerado na pasta `dist/`. Em hospedagem de arquivos estáticos, configure o redirecionamento de todas as rotas para `index.html`, porque o roteador usa URLs sem `#`.