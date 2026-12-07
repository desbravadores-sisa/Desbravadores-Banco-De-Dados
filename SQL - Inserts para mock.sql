-- APENAS para banco de teste isolado e vazio, com schema e views já criados.
-- Não execute junto ao script antigo, nem em produção.
-- Execute em uma sessão exclusiva, com chaves estrangeiras habilitadas.
-- Pare imediatamente em qualquer erro e execute ROLLBACK na mesma sessão.
-- Não use opções que continuem após erro (ex.: mysql --force).
-- Em clientes gráficos, não execute os comandos seguintes após um erro.
-- Uma segunda execução é recusada; o script não apaga dados.
SET NAMES utf8mb4;
USE clube_desbravadores;
START TRANSACTION;

-- Toda tabela do schema depende de Clube ou Perfil por chaves estrangeiras.
SET @carga_permitida = (
  SELECT @@FOREIGN_KEY_CHECKS = 1
     AND NOT EXISTS (SELECT 1 FROM Clube)
     AND NOT EXISTS (SELECT 1 FROM Perfil)
);
SELECT IF(@carga_permitida, 'Banco vazio: iniciando carga',
          'ERRO: banco não está vazio ou FOREIGN_KEY_CHECKS está desabilitado') AS verificacao;
-- Todos os comandos de escrita são condicionados a essa verificação.
-- Em caso de recusa, consulte a mensagem: não há código de erro SQL garantido.

SET @hoje = CURDATE();
SET @agora = NOW();
SET @inicio_janela = DATE_SUB(@hoje, INTERVAL (WEEKDAY(@hoje) + 35) DAY);
SET @inicio_ciclo = LEAST(MAKEDATE(YEAR(@hoje), 1), @inicio_janela);
SET @inicio_ciclo_anterior = MAKEDATE(YEAR(@inicio_ciclo - INTERVAL 1 DAY), 1);
-- Hash BCrypt compatível com Spring Security, exclusivo para a senha de teste 123456.
SET @senha_mock = '$2a$10$kZzb.POEH3936Iz2psqMHuG3bwJbIj8.IxiSFS0mGInrymtckb/K.';

INSERT INTO Perfil (nome, descricao)
SELECT 'Diretoria', 'Perfil administrador do sistema' WHERE @carga_permitida = 1
UNION ALL
SELECT 'Conselheiro', 'Perfil para gestão de tarefas' WHERE @carga_permitida = 1;

INSERT INTO Clube (nome, regiao, cidade, data_criacao)
SELECT 'TDM - Tigre da Montanha', 'Leste', 'São Paulo', @inicio_ciclo_anterior WHERE @carga_permitida = 1;
SET @clube = (SELECT id_clube FROM Clube WHERE nome = 'TDM - Tigre da Montanha');
SET @diretoria = (SELECT id_perfil FROM Perfil WHERE nome = 'Diretoria');
SET @conselheiro = (SELECT id_perfil FROM Perfil WHERE nome = 'Conselheiro');

INSERT INTO Ciclo (id_clube, nome, data_inicio, data_fim, ativo)
SELECT @clube, CONCAT('Ciclo ', YEAR(@hoje) - 1),
       CAST(@inicio_ciclo_anterior AS DATE), CAST(@inicio_ciclo AS DATE) - INTERVAL 1 DAY, FALSE
WHERE @carga_permitida = 1
UNION ALL
SELECT @clube, CONCAT('Ciclo ', YEAR(@hoje)),
       CAST(@inicio_ciclo AS DATE), MAKEDATE(YEAR(@hoje) + 1, 1) - INTERVAL 1 DAY, TRUE
WHERE @carga_permitida = 1;
SET @ciclo = (SELECT id_ciclo FROM Ciclo WHERE id_clube = @clube AND ativo = TRUE);

INSERT INTO Unidade (id_clube, nome, genero, idade_minima, idade_maxima)
SELECT @clube, dados.nome, dados.genero, dados.idade_minima, dados.idade_maxima
FROM (
  SELECT 'Tigresas' AS nome, 'Feminino' AS genero, 10 AS idade_minima, 12 AS idade_maxima
  UNION ALL SELECT 'Leões', 'Masculino', 10, 12
  UNION ALL SELECT 'Panteras', 'Masculino', 13, 15
  UNION ALL SELECT 'Onças', 'Feminino', 13, 15
) dados
WHERE @carga_permitida = 1;

INSERT INTO Usuario (id_clube, id_perfil, id_unidade, nome, email, senha, ativo)
SELECT @clube, @diretoria, NULL, 'Arthur', 'arthur.tdm@gmail.com', @senha_mock, TRUE
WHERE @carga_permitida = 1
UNION ALL
SELECT @clube, @conselheiro, u.id_unidade,
       CASE u.nome
         WHEN 'Tigresas' THEN 'Gabrielly'
         WHEN 'Leões' THEN 'Gabriel'
         WHEN 'Panteras' THEN 'Matheus'
         WHEN 'Onças' THEN 'Marcela'
       END,
       CASE u.nome
         WHEN 'Tigresas' THEN 'gabrielly.tdm@gmail.com'
         WHEN 'Leões' THEN 'gabriel.tdm@gmail.com'
         WHEN 'Panteras' THEN 'matheus.tdm@gmail.com'
         WHEN 'Onças' THEN 'marcela.tdm@gmail.com'
       END, @senha_mock, TRUE
FROM Unidade u
WHERE @carga_permitida = 1 AND u.id_clube = @clube;

-- Datas relativas à execução mantêm as faixas etárias de 10 a 15 anos.
INSERT INTO Desbravador (id_clube, id_unidade, nome, data_nascimento, genero, data_admissao, ativo)
WITH RECURSIVE numeros AS (
  SELECT 1 AS n
  UNION ALL SELECT n + 1 FROM numeros WHERE n < 50
)
SELECT @clube, u.id_unidade, CONCAT('Desbravador Mock ', LPAD(n.n, 2, '0')),
       DATE_SUB(@hoje, INTERVAL (u.idade_minima + MOD(n.n - 1, 3)) YEAR),
       u.genero, @inicio_janela, TRUE
FROM numeros n
JOIN Unidade u ON u.id_clube = @clube AND u.nome = CASE
  WHEN n.n <= 12 THEN 'Tigresas'
  WHEN n.n <= 25 THEN 'Leões'
  WHEN n.n <= 38 THEN 'Panteras'
  ELSE 'Onças' END
WHERE @carga_permitida = 1;

INSERT INTO Caderno (id_clube, id_ciclo, nome, idade_alvo)
SELECT @clube, @ciclo, dados.nome, dados.idade_alvo
FROM (
  SELECT 'Amigo' AS nome, 10 AS idade_alvo
  UNION ALL SELECT 'Companheiro', 11
  UNION ALL SELECT 'Pesquisador', 12
  UNION ALL SELECT 'Pioneiro', 13
  UNION ALL SELECT 'Excursionista', 14
  UNION ALL SELECT 'Guia', 15
) dados
WHERE @carga_permitida = 1;

-- 47 pessoas distintas vinculadas por idade; 48, 49 e 50 permanecem sem vínculo.
INSERT INTO Desbravador_Caderno (id_desbravador, id_caderno, data_vinculo, data_conclusao)
SELECT d.id_desbravador, c.id_caderno, @inicio_janela,
       CASE WHEN d.nome = 'Desbravador Mock 01' AND c.nome = 'Amigo' THEN @agora ELSE NULL END
FROM Desbravador d
JOIN Caderno c ON c.id_clube = d.id_clube
  AND c.idade_alvo = TIMESTAMPDIFF(YEAR, d.data_nascimento, @hoje)
WHERE @carga_permitida = 1 AND d.id_clube = @clube
  AND d.nome <= 'Desbravador Mock 47';

-- Os requisitos são fictícios e não constituem currículo oficial.
INSERT INTO Tarefa (id_clube, id_caderno, titulo, descricao, tipo_tarefa, pontuacao, prazo_padrao)
SELECT @clube, c.id_caderno, r.titulo, r.descricao, 'CADERNO', 10, ci.data_fim
FROM (
  SELECT 'Amigo' AS caderno, 'Conhecendo minha unidade' AS titulo, 'Apresentar os integrantes e combinar atitudes de respeito e cooperação.' AS descricao
  UNION ALL SELECT 'Amigo', 'Identidade do clube', 'Reconhecer os símbolos do clube e explicar o significado de um deles.'
  UNION ALL SELECT 'Amigo', 'Cuidado com a natureza', 'Separar resíduos em uma atividade acompanhada pela unidade.'
  UNION ALL SELECT 'Amigo', 'Nós essenciais', 'Demonstrar dois nós simples e explicar uma utilização de cada um.'
  UNION ALL SELECT 'Amigo', 'Caminhada consciente', 'Participar de uma caminhada curta e observar cuidados com o ambiente.'
  UNION ALL SELECT 'Amigo', 'Rotina saudável', 'Elaborar com a unidade uma lista de hábitos de alimentação e hidratação.'
  UNION ALL SELECT 'Amigo', 'Criatividade em equipe', 'Produzir um cartaz coletivo sobre amizade e inclusão.'
  UNION ALL SELECT 'Amigo', 'Serviço ao próximo', 'Colaborar em uma arrecadação organizada pela diretoria.'
  UNION ALL SELECT 'Companheiro', 'Trabalho em formação', 'Participar de uma atividade de ordem unida respeitando o ritmo do grupo.'
  UNION ALL SELECT 'Companheiro', 'Mapa dos arredores', 'Desenhar um mapa simples do local de reunião com pontos de referência.'
  UNION ALL SELECT 'Companheiro', 'Cuidados em passeios', 'Identificar itens de proteção e hidratação para uma saída acompanhada.'
  UNION ALL SELECT 'Companheiro', 'Oficina de amarras', 'Praticar uma amarra simples com orientação de um adulto.'
  UNION ALL SELECT 'Companheiro', 'Observando plantas', 'Registrar características de plantas sem danificá-las.'
  UNION ALL SELECT 'Companheiro', 'Arte com reaproveitamento', 'Criar um objeto utilizando materiais reutilizáveis.'
  UNION ALL SELECT 'Companheiro', 'Gentileza em ação', 'Planejar e realizar com a unidade uma ação de apoio à comunidade.'
  UNION ALL SELECT 'Companheiro', 'Valores na convivência', 'Compartilhar uma situação em que escuta e respeito ajudam a resolver conflitos.'
  UNION ALL SELECT 'Pesquisador', 'Pontos de orientação', 'Identificar os pontos cardeais e utilizá-los em uma atividade supervisionada.'
  UNION ALL SELECT 'Pesquisador', 'Diário da natureza', 'Observar e registrar diferentes seres vivos em uma visita acompanhada.'
  UNION ALL SELECT 'Pesquisador', 'Abrigo organizado', 'Colaborar na montagem e no cuidado de uma barraca com supervisão.'
  UNION ALL SELECT 'Pesquisador', 'Noções de primeiros cuidados', 'Reconhecer quando pedir ajuda a um adulto em uma emergência.'
  UNION ALL SELECT 'Pesquisador', 'Planejamento de caminhada', 'Organizar com a equipe uma lista de materiais para uma trilha segura.'
  UNION ALL SELECT 'Pesquisador', 'História dos desbravadores', 'Apresentar um breve resumo sobre a origem do movimento.'
  UNION ALL SELECT 'Pesquisador', 'Música em grupo', 'Participar de uma apresentação musical ou rítmica com a unidade.'
  UNION ALL SELECT 'Pesquisador', 'Praça mais limpa', 'Colaborar em uma ação de cuidado de um espaço comunitário.'
  UNION ALL SELECT 'Pioneiro', 'Bússola em percurso', 'Usar uma bússola para seguir um trajeto curto acompanhado.'
  UNION ALL SELECT 'Pioneiro', 'Construção com amarras', 'Montar uma estrutura simples com a unidade e supervisão.'
  UNION ALL SELECT 'Pioneiro', 'Liderança compartilhada', 'Coordenar uma dinâmica breve, ouvindo as sugestões do grupo.'
  UNION ALL SELECT 'Pioneiro', 'Ecologia local', 'Identificar um problema ambiental próximo e propor uma ação de melhoria.'
  UNION ALL SELECT 'Pioneiro', 'Oficina de fotografia', 'Registrar uma atividade do clube respeitando a privacidade dos participantes.'
  UNION ALL SELECT 'Pioneiro', 'Cidadania e comunidade', 'Conversar sobre responsabilidades e formas de participar da comunidade.'
  UNION ALL SELECT 'Pioneiro', 'Preparação para acampamento', 'Conferir com um adulto os materiais e as regras de segurança da equipe.'
  UNION ALL SELECT 'Pioneiro', 'Campanha solidária', 'Ajudar a organizar a coleta e a separação de doações.'
  UNION ALL SELECT 'Excursionista', 'Planejamento de trilha', 'Preparar um roteiro acompanhado, considerando clima, tempo e segurança.'
  UNION ALL SELECT 'Excursionista', 'Leitura de mapa', 'Localizar pontos de referência em um mapa e descrever um percurso.'
  UNION ALL SELECT 'Excursionista', 'Prática de primeiros socorros', 'Participar de uma demonstração orientada por pessoa capacitada.'
  UNION ALL SELECT 'Excursionista', 'Cozinha de acampamento', 'Preparar uma refeição simples em atividade supervisionada.'
  UNION ALL SELECT 'Excursionista', 'Conservação da água', 'Propor medidas para reduzir o desperdício em uma atividade do clube.'
  UNION ALL SELECT 'Excursionista', 'Comunicação em equipe', 'Apresentar instruções claras para uma dinâmica coletiva.'
  UNION ALL SELECT 'Excursionista', 'Horta comunitária', 'Colaborar no plantio ou no cuidado de uma pequena horta.'
  UNION ALL SELECT 'Excursionista', 'Projeto de serviço', 'Planejar com a diretoria uma ação comunitária e avaliar seu resultado.'
  UNION ALL SELECT 'Guia', 'Mentoria na unidade', 'Apoiar um integrante mais novo com acompanhamento do conselheiro.'
  UNION ALL SELECT 'Guia', 'Organização de atividade', 'Planejar uma reunião com divisão de tarefas e supervisão da diretoria.'
  UNION ALL SELECT 'Guia', 'Orientação em equipe', 'Conduzir uma atividade de leitura de mapa e bússola em local seguro.'
  UNION ALL SELECT 'Guia', 'Gestão de riscos', 'Identificar riscos de um passeio e propor medidas preventivas a um adulto.'
  UNION ALL SELECT 'Guia', 'Uso responsável de recursos', 'Elaborar um orçamento simples para uma atividade fictícia.'
  UNION ALL SELECT 'Guia', 'Educação ambiental', 'Preparar uma apresentação sobre preservação de um ambiente local.'
  UNION ALL SELECT 'Guia', 'Expressão e respeito', 'Organizar uma conversa sobre inclusão e convivência entre diferentes crenças.'
  UNION ALL SELECT 'Guia', 'Liderança no serviço', 'Coordenar, com supervisão, uma etapa de uma campanha comunitária.'
) r
JOIN Caderno c ON c.id_clube = @clube AND c.nome = r.caderno
JOIN Ciclo ci ON ci.id_ciclo = c.id_ciclo
WHERE @carga_permitida = 1;

INSERT INTO Tarefa (id_clube, id_caderno, titulo, descricao, tipo_tarefa, pontuacao, prazo_padrao)
SELECT @clube, NULL, 'Mutirão de limpeza',
       'Organizar a limpeza supervisionada de um espaço comunitário e enviar registro da atividade.',
       'CLUBE', 20, @hoje + INTERVAL 14 DAY WHERE @carga_permitida = 1
UNION ALL
SELECT @clube, NULL, 'Campanha de agasalhos',
       'Arrecadar, separar e encaminhar doações em conjunto com a diretoria.',
       'CLUBE', 15, @hoje + INTERVAL 21 DAY WHERE @carga_permitida = 1
UNION ALL
SELECT @clube, NULL, 'Preparação para encontro do clube',
       'Organizar materiais e ensaiar uma apresentação coletiva para o encontro.',
       'CLUBE', 10, @hoje + INTERVAL 28 DAY WHERE @carga_permitida = 1;

-- Neste mock, tarefas de caderno são atribuídas apenas às unidades com
-- participantes vinculados. A API pode distribuir novas tarefas a todas as unidades.
-- Os estados já são definidos na inserção: 72 requisitos e 9 tarefas de clube
-- concluídos, com datas distribuídas pelas seis semanas de cada unidade.
INSERT INTO Unidade_Tarefa (id_unidade, id_tarefa, id_ciclo, status_kanban, data_conclusao, pontuacao_concedida)
SELECT a.id_unidade, a.id_tarefa, @ciclo, a.status_kanban,
       CASE WHEN a.status_kanban = 'CONCLUIDA' THEN
         DATE_SUB(@agora, INTERVAL (MOD(
           ROW_NUMBER() OVER (PARTITION BY a.id_unidade, a.status_kanban ORDER BY a.id_tarefa) - 1, 6
         ) * 7) DAY)
       ELSE NULL END,
       CASE WHEN a.nome_unidade = 'Onças' AND a.titulo = 'Mutirão de limpeza' THEN 15 ELSE NULL END
FROM (
  SELECT u.id_unidade, u.nome AS nome_unidade, t.id_tarefa, t.titulo,
         CASE
           WHEN t.tipo_tarefa = 'CADERNO' AND NOT (
             (c.nome = 'Amigo' AND t.titulo IN ('Criatividade em equipe', 'Serviço ao próximo'))
             OR (c.nome = 'Companheiro' AND t.titulo IN ('Trabalho em formação', 'Valores na convivência'))
             OR (c.nome = 'Pesquisador' AND t.titulo IN ('Pontos de orientação', 'Praça mais limpa'))
             OR (c.nome = 'Pioneiro' AND t.titulo IN ('Ecologia local', 'Liderança compartilhada'))
             OR (c.nome = 'Excursionista' AND t.titulo IN ('Horta comunitária', 'Projeto de serviço'))
             OR (c.nome = 'Guia' AND t.titulo IN ('Expressão e respeito', 'Liderança no serviço'))
           ) THEN 'CONCLUIDA'
           WHEN t.tipo_tarefa = 'CLUBE'
             AND (t.titulo IN ('Mutirão de limpeza', 'Campanha de agasalhos')
               OR (u.nome = 'Tigresas' AND t.titulo = 'Preparação para encontro do clube'))
             THEN 'CONCLUIDA'
           WHEN u.nome = 'Tigresas'
             AND ((c.nome = 'Amigo' AND t.titulo IN ('Criatividade em equipe', 'Serviço ao próximo'))
               OR (c.nome = 'Companheiro' AND t.titulo = 'Trabalho em formação'))
             THEN 'EM ANDAMENTO'
           WHEN u.nome = 'Leões' AND c.nome = 'Pesquisador' AND t.titulo = 'Pontos de orientação'
             THEN 'EM REVISAO'
           ELSE 'A FAZER'
         END AS status_kanban
  FROM Unidade u
  JOIN Tarefa t ON t.id_clube = u.id_clube
  LEFT JOIN Caderno c ON c.id_caderno = t.id_caderno
  WHERE @carga_permitida = 1 AND u.id_clube = @clube
    AND (t.tipo_tarefa = 'CLUBE' OR EXISTS (
      SELECT 1 FROM Desbravador d
      JOIN Desbravador_Caderno dc ON dc.id_desbravador = d.id_desbravador
      WHERE d.id_unidade = u.id_unidade AND d.ativo = TRUE
        AND dc.id_caderno = t.id_caderno AND dc.data_conclusao IS NULL
    ))
) a;

-- Cada tarefa de caderno concluída tem execução e check-in dos membros elegíveis.
INSERT INTO Execucao_Caderno (id_unidade, id_tarefa, id_ciclo, status_kanban, data_conclusao)
SELECT ut.id_unidade, ut.id_tarefa, ut.id_ciclo, ut.status_kanban, ut.data_conclusao
FROM Unidade_Tarefa ut
JOIN Tarefa t ON t.id_tarefa = ut.id_tarefa
WHERE @carga_permitida = 1 AND ut.id_ciclo = @ciclo
  AND t.tipo_tarefa = 'CADERNO' AND ut.status_kanban = 'CONCLUIDA';

INSERT INTO Checklist_Caderno (id_execucao_caderno, id_desbravador, concluiu_tarefa, data_marcacao)
SELECT e.id_execucao_caderno, d.id_desbravador, TRUE, e.data_conclusao
FROM Execucao_Caderno e
JOIN Tarefa t ON t.id_tarefa = e.id_tarefa
JOIN Desbravador d ON d.id_unidade = e.id_unidade AND d.ativo = TRUE
JOIN Desbravador_Caderno dc ON dc.id_desbravador = d.id_desbravador AND dc.id_caderno = t.id_caderno
WHERE @carga_permitida = 1 AND e.id_ciclo = @ciclo AND e.status_kanban = 'CONCLUIDA';

-- O membro 01 concluiu também os dois requisitos restantes de Amigo;
-- as tarefas permanecem em andamento para os demais membros da unidade.
INSERT INTO Execucao_Caderno (id_unidade, id_tarefa, id_ciclo, status_kanban)
SELECT ut.id_unidade, ut.id_tarefa, ut.id_ciclo, 'EM ANDAMENTO'
FROM Unidade_Tarefa ut
JOIN Unidade u ON u.id_unidade = ut.id_unidade
JOIN Tarefa t ON t.id_tarefa = ut.id_tarefa
JOIN Caderno c ON c.id_caderno = t.id_caderno
WHERE @carga_permitida = 1 AND ut.id_ciclo = @ciclo
  AND u.nome = 'Tigresas' AND c.nome = 'Amigo'
  AND t.titulo IN ('Criatividade em equipe', 'Serviço ao próximo');

INSERT INTO Checklist_Caderno (id_execucao_caderno, id_desbravador, concluiu_tarefa, data_marcacao)
SELECT e.id_execucao_caderno, d.id_desbravador, TRUE, @agora
FROM Execucao_Caderno e
JOIN Unidade u ON u.id_unidade = e.id_unidade
JOIN Tarefa t ON t.id_tarefa = e.id_tarefa
JOIN Desbravador d ON d.id_unidade = u.id_unidade AND d.nome = 'Desbravador Mock 01'
WHERE @carga_permitida = 1 AND e.id_ciclo = @ciclo AND u.nome = 'Tigresas'
  AND t.titulo IN ('Criatividade em equipe', 'Serviço ao próximo');

-- Um check-in parcial ainda em andamento e outro, completo, aguardando revisão.
INSERT INTO Execucao_Caderno (id_unidade, id_tarefa, id_ciclo, status_kanban)
SELECT u.id_unidade, t.id_tarefa, @ciclo,
       CASE WHEN c.nome = 'Companheiro' THEN 'EM ANDAMENTO' ELSE 'EM REVISAO' END
FROM Unidade u
JOIN Caderno c ON c.id_clube = u.id_clube
JOIN Tarefa t ON t.id_caderno = c.id_caderno
WHERE @carga_permitida = 1 AND u.id_clube = @clube
  AND ((u.nome = 'Tigresas' AND c.nome = 'Companheiro' AND t.titulo = 'Trabalho em formação')
    OR (u.nome = 'Leões' AND c.nome = 'Pesquisador' AND t.titulo = 'Pontos de orientação'));

INSERT INTO Checklist_Caderno (id_execucao_caderno, id_desbravador, concluiu_tarefa, data_marcacao)
SELECT e.id_execucao_caderno, d.id_desbravador, TRUE, @agora
FROM Execucao_Caderno e
JOIN Unidade u ON u.id_unidade = e.id_unidade
JOIN Tarefa t ON t.id_tarefa = e.id_tarefa
JOIN Desbravador d ON d.id_unidade = u.id_unidade
JOIN Desbravador_Caderno dc ON dc.id_desbravador = d.id_desbravador AND dc.id_caderno = t.id_caderno
WHERE @carga_permitida = 1 AND e.id_ciclo = @ciclo
  AND ((u.nome = 'Tigresas' AND t.titulo = 'Trabalho em formação' AND d.nome = 'Desbravador Mock 02')
    OR (u.nome = 'Leões' AND t.titulo = 'Pontos de orientação'));

-- Marcadores de check-in não são arquivos e são aceitos pelo fluxo de caderno.
INSERT INTO Evidencia (id_unidade_tarefa, url_s3, comentario_feedback, data_envio)
SELECT ut.id_unidade_tarefa, 'checkin:caderno',
       CONCAT('Check-in: ', COUNT(ch.id_checklist), ' de ',
         (SELECT COUNT(*) FROM Desbravador_Caderno dc
          JOIN Desbravador d ON d.id_desbravador = dc.id_desbravador
          WHERE dc.id_caderno = t.id_caderno AND d.id_unidade = ut.id_unidade AND d.ativo = TRUE),
         ' desbravadores cumpriram'), COALESCE(e.data_conclusao, @agora)
FROM Unidade_Tarefa ut
JOIN Execucao_Caderno e ON e.id_unidade = ut.id_unidade AND e.id_tarefa = ut.id_tarefa AND e.id_ciclo = ut.id_ciclo
JOIN Tarefa t ON t.id_tarefa = ut.id_tarefa
JOIN Checklist_Caderno ch ON ch.id_execucao_caderno = e.id_execucao_caderno AND ch.concluiu_tarefa = TRUE
WHERE @carga_permitida = 1 AND ut.id_ciclo = @ciclo AND e.status_kanban IN ('EM REVISAO', 'CONCLUIDA')
GROUP BY ut.id_unidade_tarefa, ut.id_unidade, t.id_caderno, e.data_conclusao;

INSERT INTO Penalidade (id_unidade, id_ciclo, id_usuario, pontos, motivo, data_registro)
SELECT u.id_unidade, @ciclo, us.id_usuario, 5, 'Desconto de demonstração', @agora
FROM Unidade u JOIN Usuario us ON us.id_clube = u.id_clube AND us.email = 'arthur.tdm@gmail.com'
WHERE @carga_permitida = 1 AND u.id_clube = @clube AND u.nome = 'Tigresas';

-- Tokens fictícios apenas para ambiente local; não são credenciais de produção.
INSERT INTO Convite (id_clube, id_perfil, id_unidade, email, token, status_convite, data_criacao, data_expiracao)
SELECT @clube, @diretoria, NULL, 'convite.diretoria@mock.example', 'mock-convite-diretoria',
       'PENDENTE', @agora, @agora + INTERVAL 14 DAY WHERE @carga_permitida = 1;

INSERT INTO Convite (id_clube, id_perfil, id_unidade, email, token, status_convite, data_criacao, data_expiracao)
SELECT @clube, @conselheiro, u.id_unidade, 'convite.conselheiro@mock.example', 'mock-convite-conselheiro',
       'PENDENTE', @agora, @agora + INTERVAL 14 DAY
FROM Unidade u WHERE @carga_permitida = 1 AND u.id_clube = @clube AND u.nome = 'Leões';

INSERT INTO Convite (id_clube, id_perfil, id_unidade, email, token, status_convite, data_criacao, data_expiracao)
SELECT @clube, @diretoria, NULL, 'usado@mock.example', 'mock-convite-usado',
       'ACEITO', @agora - INTERVAL 20 DAY, @agora - INTERVAL 6 DAY WHERE @carga_permitida = 1;

INSERT INTO Convite (id_clube, id_perfil, id_unidade, email, token, status_convite, data_criacao, data_expiracao)
SELECT @clube, @diretoria, NULL, 'expirado@mock.example', 'mock-convite-expirado',
       'EXPIRADO', @agora - INTERVAL 20 DAY, @agora - INTERVAL 6 DAY WHERE @carga_permitida = 1;

INSERT INTO Notificacao (id_usuario, id_clube, titulo, mensagem, tipo_referencia, id_referencia, lida, data_criacao)
SELECT us.id_usuario, @clube, 'Check-in aguardando revisão',
       'A unidade Leões enviou um check-in para análise.', 'EVIDENCIA_ENVIADA', ev.id_evidencia, FALSE, @agora
FROM Usuario us
JOIN Evidencia ev ON ev.url_s3 = 'checkin:caderno'
JOIN Unidade_Tarefa ut ON ut.id_unidade_tarefa = ev.id_unidade_tarefa AND ut.status_kanban = 'EM REVISAO'
JOIN Unidade u ON u.id_unidade = ut.id_unidade AND u.nome = 'Leões'
WHERE @carga_permitida = 1 AND us.id_clube = @clube AND us.email = 'arthur.tdm@gmail.com'
UNION ALL
SELECT us.id_usuario, @clube, 'Desconto registrado', 'Há um desconto de demonstração no ciclo.',
       'PENALIDADE', p.id_penalidade, TRUE, @agora
FROM Usuario us
JOIN Penalidade p ON p.id_unidade = us.id_unidade AND p.id_ciclo = @ciclo
WHERE @carga_permitida = 1 AND us.id_clube = @clube AND us.email = 'gabrielly.tdm@gmail.com';

COMMIT;
SELECT IF(@carga_permitida, 'Carga concluída. Execute as consultas de validação.',
          'ERRO: carga recusada; nenhum dado mock foi inserido.') AS resultado;
