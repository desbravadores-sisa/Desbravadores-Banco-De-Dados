# Desbravadores Banco De Dados

Modelagem e scripts MySQL do sistema de gestão do Clube de Desbravadores **Tigre da Montanha** (Projeto Integrador SPTech).

Este é o **único** repositório que guarda artefatos de banco: scripts SQL, modelagem e migrações. O backend usa `ddl-auto=none`, ou seja, depende exatamente deste schema.

🎨 Protótipo de referência: [Figma Make — prototipo_versãofinal](https://www.figma.com/make/zdjDwsWCbkBmPXUXtR9QxT/prototipo_vers%C3%A3ofinal?t=SkffTCtZwgP5uuL2-1)

## Novidades de 12/10/2026 — migração 003

- `Desbravador_Caderno`: vínculo explícito desbravador ↔ caderno, com `data_conclusao` (histórico de cadernos concluídos). A migração preenche o vínculo inicial pela idade atual de cada desbravador ativo.
- `Penalidade`: descontos de pontos lançados pela Diretoria (unidade, ciclo, pontos, motivo, quem lançou).
- `Usuario.foto_url`: caminho da foto de perfil (o arquivo fica num volume da API, não no banco).
- Views: `vw_resumo_unidades` desconta as penalidades do ciclo; `vw_resumo_cadernos` conta os vinculados pelo vínculo explícito.
- O backend agora usa os nomes de tabela **exatamente** como no script, então o MySQL em Linux **não** precisa mais de `lower_case_table_names=1` (validado num MySQL 8.4 sem a opção).

## Em que pé estamos (11/10/2026)

A branch **`consolidacao/sprint-final`** traz o schema usado pela versão integrada do sistema. Ela foi validada criando o banco do zero em MySQL 8.4 e rodando a API e o frontend sobre ele.

Novidades desta branch em relação à `main`:

- `Caderno.id_ciclo`, a view `vw_resumo_unidades` e `vw_resumo_cadernos` com datas e status do ciclo (commit `a1e35e4`).
- `Usuario.telefone`, usado na tela de Perfil.
- `Unidade_Tarefa.pontuacao_concedida`: pontos ajustados pela Diretoria ao aprovar uma evidência. A view `vw_resumo_unidades` passa a usar `COALESCE(pontuacao_concedida, Tarefa.pontuacao)`.
- `SET NAMES utf8mb4;` no topo dos scripts. Sem isso, clientes configurados em latin1 gravavam "JoÃ£o" em vez de "João".
- As migrações 001 e 002, para bancos que já existem.

## Conteúdo

| Arquivo | Para que serve |
|---|---|
| `SQL- Criação Banco Desbravadores.sql` | Cria **do zero** o banco `clube_desbravadores` (⚠️ começa com `DROP DATABASE IF EXISTS`) e o usuário MySQL da aplicação |
| `SQL - Views.sql` | `vw_resumo_cadernos` e `vw_resumo_unidades` |
| `SQL - Inserts para mock.sql` | Carga de demonstração para banco isolado e vazio |
| `SQL - Validacao do mock.sql` | Consultas de conferência da carga de demonstração |
| `SQL - Migracao 001 telefone usuario.sql` | Acrescenta `Usuario.telefone` |
| `SQL - Migracao 002 pontuacao concedida.sql` | Acrescenta `Unidade_Tarefa.pontuacao_concedida` |
| `Modelagem v3.mwb` | Modelagem no MySQL Workbench (**não** reflete ainda as colunas das migrações 001 e 002) |

Tabelas: `Clube`, `Ciclo`, `Perfil`, `Unidade`, `Usuario`, `Convite`, `Desbravador`, `Caderno`, `Tarefa`, `Unidade_Tarefa`, `Evidencia`, `Execucao_Caderno`, `Checklist_Caderno`, `Notificacao`.

Conceitos importantes:
- Os **perfis** são `Diretoria` e `Conselheiro`. O backend gera as permissões `ROLE_DIRETORIA` e `ROLE_CONSELHEIRO` a partir desses nomes; se renomear, alinhe o backend.
- Os **requisitos de um caderno** são as tarefas com `tipo_tarefa = 'CADERNO'` e `id_caderno` preenchido.
- Os **vinculados** de um caderno são registrados em `Desbravador_Caderno`; a idade é usada apenas para sugerir os vínculos iniciais do mock.
- A **pontuação da unidade** é a soma dos pontos das tarefas `CONCLUIDA` no ciclo ativo, considerando ajustes concedidos e descontando penalidades.

## Como executar

### Banco novo

Execute, nesta ordem (MySQL Workbench ou CLI):

```bash
mysql -u root -p --default-character-set=utf8mb4 < "SQL- Criação Banco Desbravadores.sql"
mysql -u root -p --default-character-set=utf8mb4 < "SQL - Views.sql"
mysql -u root -p --default-character-set=utf8mb4 < "SQL - Inserts para mock.sql"   # opcional
mysql -u root -p --default-character-set=utf8mb4 < "SQL - Validacao do mock.sql"   # opcional, após a carga
```

**Atenção:** o primeiro comando apaga o banco e altera usuários MySQL; use-o somente em uma instância descartável, com as permissões necessárias e após conferir o destino. O usuário da API com permissões CRUD não pode criar o schema nem as views.

### Carga de demonstração

- Execute o mock somente em um banco **isolado e vazio**, já criado com o schema e as views atuais. O script não faz `DROP` nem limpa dados; uma nova execução é recusada. Confira a mensagem de verificação: a recusa pode não produzir código de erro SQL, mas não insere dados mock. Use uma sessão exclusiva e mantenha as chaves estrangeiras habilitadas.
- Execute todos os comandos do mock na mesma sessão e interrompa no primeiro erro. Não use `mysql --force`; no Workbench, não continue a execução após uma falha e execute `ROLLBACK` na mesma sessão. Um `COMMIT` já concluído não pode ser desfeito por `ROLLBACK`.
- A carga usa apenas inserções para os dados de exemplo e não precisa desativar o Safe Update. Após um erro numa tentativa anterior, faça `ROLLBACK` antes de reiniciar; se a transação já tiver sido confirmada, prepare novamente um banco isolado e vazio.
- São 50 desbravadores fictícios, dos quais 47 estão vinculados, seis cadernos com oito requisitos cada, um diretor e quatro conselheiros, além de tarefas, check-ins, penalidade, convites e notificações. Os requisitos são exemplos, não um currículo oficial.
- Os seis cadernos pertencem ao ciclo ativo, e o prazo de cada requisito corresponde à data de término desse ciclo. No mock, requisitos são atribuídos apenas a unidades com membros vinculados ao caderno; tarefas de clube vão para todas as unidades. Isso é intencionalmente diferente da criação de novas tarefas pela API, que pode distribuí-las a todas as unidades.
- Na carga inicial, 81 das 108 tarefas atribuídas às unidades estão concluídas (75%): 72 de caderno e 9 de clube. Os check-ins das tarefas de caderno concluídas são preenchidos para os membros elegíveis.
- As conclusões são distribuídas entre as seis semanas do gráfico para cada unidade. Próximo ao início do ano, o ciclo ativo começa antes de 1º de janeiro quando necessário para incluir toda a janela de seis semanas; o ciclo anterior termina no dia anterior. Ao passar das semanas, os dados antigos saem naturalmente da janela do gráfico.
- Contas de teste: Arthur (Diretoria), `arthur.tdm@gmail.com`; Gabrielly (Tigresas), `gabrielly.tdm@gmail.com`; Gabriel (Leões), `gabriel.tdm@gmail.com`; Matheus (Panteras), `matheus.tdm@gmail.com`; Marcela (Onças), `marcela.tdm@gmail.com`. A senha de todas é `123456`; o banco recebe apenas um hash BCrypt. Essa senha é pública e fraca: **não use as contas em produção**.
- Os endereços Gmail são fictícios e podem pertencer a terceiros. Desative o envio real de e-mails ou use Mailpit local durante os testes; não envie mensagens a esses endereços.
- Os convites usam tokens fictícios e expiram relativamente à execução. Os check-ins usam `checkin:caderno`; não são arquivos. As tarefas de clube concluídas ilustram pontos, mas não têm arquivo associado: para testar upload, revisão, aprovação e correção de evidências de clube, envie arquivos fictícios pela aplicação em tarefas abertas. Isso evita cadastrar caminhos de arquivo inexistentes.
- Após a carga, execute as consultas de validação e confirme 50 membros, 47 vinculados, oito requisitos por caderno, um conselheiro em cada unidade, 81 de 108 tarefas concluídas, ganhos em cada uma das seis semanas e os totais de ranking descritos no script. Confira as semanas logo após a carga, com relógios do banco e da API alinhados. Depois valide login e fluxos pela API e frontend.

### Banco que já existe (sem apagar os dados)

```bash
mysql -u root -p clube_desbravadores < "SQL - Migracao 001 telefone usuario.sql"
mysql -u root -p clube_desbravadores < "SQL - Migracao 002 pontuacao concedida.sql"
mysql -u root -p --default-character-set=utf8mb4 clube_desbravadores < "SQL - Migracao 003 vinculo caderno, penalidade e foto.sql"
mysql -u root -p clube_desbravadores < "SQL - Views.sql"
```

### Opção com Docker (ambiente isolado)

```bash
docker run -d --name desbrav-mysql -e MYSQL_ROOT_PASSWORD=<senha-local> -p 3307:3306 \
  -v "<pasta com 01_schema.sql, 02_views.sql, 03_inserts.sql>:/docker-entrypoint-initdb.d:ro" \
  mysql:8.4
```

Desde 12/10 o backend consulta as tabelas com a mesma capitalização do script (`Usuario`, `Convite`…), então `--lower-case-table-names=1` deixou de ser necessário.

## Integração com o backend

Configure a API (`Desbravadores-BackEnd-Java/APIDesbravadores/.env`) apontando para `jdbc:mysql://localhost:3306/clube_desbravadores`. Veja o README do backend.

## Fluxo recomendado de alteração

1. Altere o SQL aqui. Num banco existente, **crie uma migração numerada** (`SQL - Migracao 00N ...sql`), além de atualizar o script de criação.
2. Atualize a `Modelagem v3.mwb`.
3. Alinhe as entidades JPA no backend; com `ddl-auto=none`, uma coluna mapeada que não existe no banco quebra a API.
4. Rode os testes do backend e suba a API contra um banco criado por estes scripts.

## Próximos passos (banco)

1. PR `consolidacao/sprint-final` → `main` (ele deve ser o **primeiro** a ser mergeado, antes do backend e do front).
2. Atualizar a `Modelagem v3.mwb` com `telefone` e `pontuacao_concedida`.
3. ~~Capitalização dos nomes de tabela; vínculo explícito; descontos; histórico de cadernos concluídos~~ ✅ 12/10 (migração 003). Falta levar `Desbravador_Caderno`, `Penalidade` e `foto_url` para a `Modelagem v3.mwb`.
5. Remover do script de criação a senha fixa do usuário MySQL da aplicação; configurá-la por ambiente.
