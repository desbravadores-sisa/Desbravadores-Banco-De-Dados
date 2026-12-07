-- Consultas de conferência para o mock em um banco isolado.
-- Não alteram dados. Execute depois que a carga terminar sem erros.
SET NAMES utf8mb4;
USE clube_desbravadores;
SET @clube_mock = (SELECT id_clube FROM Clube WHERE nome = 'TDM - Tigre da Montanha');

-- Esperado: 50 membros ativos, 47 pessoas distintas vinculadas, 94.00%.
SELECT COUNT(*) AS total_membros,
       SUM(EXISTS (SELECT 1 FROM Desbravador_Caderno dc
                   WHERE dc.id_desbravador = d.id_desbravador)) AS membros_vinculados,
       ROUND(100.0 * SUM(EXISTS (SELECT 1 FROM Desbravador_Caderno dc
                                WHERE dc.id_desbravador = d.id_desbravador))
             / NULLIF(COUNT(*), 0), 2) AS percentual_vinculado
FROM Desbravador d WHERE d.id_clube = @clube_mock AND d.ativo = TRUE;

-- Esperado: seis linhas com 8 requisitos cada; total de 48.
SELECT c.nome, COUNT(t.id_tarefa) AS requisitos
FROM Caderno c
LEFT JOIN Tarefa t ON t.id_caderno = c.id_caderno AND t.tipo_tarefa = 'CADERNO'
WHERE c.id_clube = @clube_mock
GROUP BY c.id_caderno, c.nome ORDER BY c.idade_alvo;

-- Esperado: quatro linhas, cada uma com um conselheiro ativo.
SELECT u.nome, COUNT(us.id_usuario) AS conselheiros_ativos
FROM Unidade u
LEFT JOIN (Usuario us JOIN Perfil p ON p.id_perfil = us.id_perfil
           AND UPPER(p.nome) = 'CONSELHEIRO' AND us.ativo = TRUE)
       ON us.id_unidade = u.id_unidade AND us.id_clube = u.id_clube
WHERE u.id_clube = @clube_mock
GROUP BY u.id_unidade, u.nome ORDER BY u.nome;

-- Esperado: um diretor ativo e um ciclo ativo.
SELECT (SELECT COUNT(*) FROM Usuario us JOIN Perfil p ON p.id_perfil = us.id_perfil
        WHERE us.id_clube = @clube_mock AND us.ativo = TRUE
          AND UPPER(p.nome) = 'DIRETORIA' AND us.id_unidade IS NULL) AS diretores,
       (SELECT COUNT(*) FROM Ciclo ci WHERE ci.id_clube = @clube_mock AND ci.ativo = TRUE) AS ciclos_ativos;

-- Esperado: 108 tarefas atribuídas, 81 concluídas e 75.00%.
SELECT COUNT(*) AS total_tarefas,
       SUM(ut.status_kanban = 'CONCLUIDA') AS tarefas_concluidas,
       ROUND(100.0 * SUM(ut.status_kanban = 'CONCLUIDA') / NULLIF(COUNT(*), 0), 2) AS percentual_concluido
FROM Unidade_Tarefa ut
JOIN Unidade u ON u.id_unidade = ut.id_unidade
JOIN Ciclo ci ON ci.id_ciclo = ut.id_ciclo AND ci.ativo = TRUE
WHERE u.id_clube = @clube_mock;

-- Esperado: Tigresas 220, Onças 210, Leões 215 e Panteras 215.
SELECT nome_unidade, nome_conselheiro, pontuacao, total_tarefas, tarefas_concluidas
FROM vw_resumo_unidades WHERE id_clube = @clube_mock ORDER BY nome_unidade;

-- Execute logo após a carga: quatro unidades × seis semanas, todas com ganhos.
-- O backend usa semanas de segunda a domingo, com S6 na semana atual.
WITH RECURSIVE semanas AS (
  SELECT 0 AS indice
  UNION ALL SELECT indice + 1 FROM semanas WHERE indice < 5
)
SELECT u.nome, CONCAT('S', semanas.indice + 1) AS semana,
       COUNT(ut.id_unidade_tarefa) AS tarefas_concluidas,
       COALESCE(SUM(COALESCE(ut.pontuacao_concedida, t.pontuacao)), 0) AS pontos_ganhos
FROM semanas
CROSS JOIN Unidade u
JOIN Ciclo ci ON ci.id_clube = u.id_clube AND ci.ativo = TRUE
LEFT JOIN Unidade_Tarefa ut ON ut.id_unidade = u.id_unidade AND ut.id_ciclo = ci.id_ciclo
  AND ut.status_kanban = 'CONCLUIDA'
  AND ut.data_conclusao >= DATE_ADD(DATE_SUB(CURDATE(), INTERVAL (WEEKDAY(CURDATE()) + 35) DAY),
                                    INTERVAL (semanas.indice * 7) DAY)
  AND ut.data_conclusao < DATE_ADD(DATE_SUB(CURDATE(), INTERVAL (WEEKDAY(CURDATE()) + 35) DAY),
                                   INTERVAL ((semanas.indice + 1) * 7) DAY)
LEFT JOIN Tarefa t ON t.id_tarefa = ut.id_tarefa
WHERE u.id_clube = @clube_mock
GROUP BY u.id_unidade, u.nome, semanas.indice ORDER BY u.nome, semanas.indice;

-- As consultas seguintes devem retornar zero linhas.
-- As conclusões ocorrem dentro do ciclo ao qual pertencem.
SELECT ut.id_unidade_tarefa, ut.data_conclusao, ci.data_inicio, ci.data_fim
FROM Unidade_Tarefa ut
JOIN Unidade u ON u.id_unidade = ut.id_unidade
JOIN Ciclo ci ON ci.id_ciclo = ut.id_ciclo
WHERE u.id_clube = @clube_mock AND ut.status_kanban = 'CONCLUIDA'
  AND (ut.data_conclusao IS NULL OR DATE(ut.data_conclusao) < ci.data_inicio
       OR DATE(ut.data_conclusao) > ci.data_fim);

-- Tarefas de caderno só foram atribuídas a unidades com membros elegíveis.
SELECT ut.id_unidade_tarefa
FROM Unidade_Tarefa ut
JOIN Unidade u ON u.id_unidade = ut.id_unidade
JOIN Tarefa t ON t.id_tarefa = ut.id_tarefa AND t.tipo_tarefa = 'CADERNO'
WHERE u.id_clube = @clube_mock
  AND NOT EXISTS (
    SELECT 1 FROM Desbravador d
    JOIN Desbravador_Caderno dc ON dc.id_desbravador = d.id_desbravador
    WHERE d.id_unidade = ut.id_unidade AND d.ativo = TRUE
      AND dc.id_caderno = t.id_caderno AND dc.data_conclusao IS NULL
  );

-- Todos os cadernos, inclusive Guia, possuem datas no ciclo ativo.
SELECT c.nome
FROM Caderno c LEFT JOIN Ciclo ci ON ci.id_ciclo = c.id_ciclo
WHERE c.id_clube = @clube_mock
  AND (ci.id_ciclo IS NULL OR ci.ativo <> TRUE OR ci.data_inicio IS NULL OR ci.data_fim IS NULL);

-- Cada requisito vence no último dia do ciclo do seu caderno.
SELECT t.id_tarefa, t.titulo, t.prazo_padrao, ci.data_fim
FROM Tarefa t
JOIN Caderno c ON c.id_caderno = t.id_caderno
LEFT JOIN Ciclo ci ON ci.id_ciclo = c.id_ciclo
WHERE t.id_clube = @clube_mock AND t.tipo_tarefa = 'CADERNO'
  AND (ci.data_fim IS NULL OR t.prazo_padrao IS NULL OR t.prazo_padrao <> ci.data_fim);

SELECT id_tarefa, tipo_tarefa, id_caderno
FROM Tarefa WHERE id_clube = @clube_mock
  AND ((tipo_tarefa = 'CLUBE' AND id_caderno IS NOT NULL)
    OR (tipo_tarefa = 'CADERNO' AND id_caderno IS NULL));

SELECT ut.id_unidade, ut.id_tarefa, ut.id_ciclo, COUNT(*) AS repeticoes
FROM Unidade_Tarefa ut JOIN Unidade u ON u.id_unidade = ut.id_unidade
WHERE u.id_clube = @clube_mock
GROUP BY ut.id_unidade, ut.id_tarefa, ut.id_ciclo HAVING COUNT(*) > 1;

SELECT e.id_unidade, e.id_tarefa, e.id_ciclo, COUNT(*) AS repeticoes
FROM Execucao_Caderno e JOIN Unidade u ON u.id_unidade = e.id_unidade
WHERE u.id_clube = @clube_mock
GROUP BY e.id_unidade, e.id_tarefa, e.id_ciclo HAVING COUNT(*) > 1;

SELECT ch.id_execucao_caderno, ch.id_desbravador, COUNT(*) AS repeticoes
FROM Checklist_Caderno ch JOIN Desbravador d ON d.id_desbravador = ch.id_desbravador
WHERE d.id_clube = @clube_mock
GROUP BY ch.id_execucao_caderno, ch.id_desbravador HAVING COUNT(*) > 1;

SELECT ch.id_checklist
FROM Checklist_Caderno ch
JOIN Execucao_Caderno e ON e.id_execucao_caderno = ch.id_execucao_caderno
JOIN Tarefa t ON t.id_tarefa = e.id_tarefa
JOIN Desbravador d ON d.id_desbravador = ch.id_desbravador
LEFT JOIN Desbravador_Caderno dc
  ON dc.id_desbravador = d.id_desbravador AND dc.id_caderno = t.id_caderno
WHERE d.id_clube = @clube_mock
  AND (d.id_unidade <> e.id_unidade OR t.tipo_tarefa <> 'CADERNO' OR dc.id_desbravador IS NULL);

SELECT e.id_execucao_caderno
FROM Execucao_Caderno e
JOIN Unidade u ON u.id_unidade = e.id_unidade
LEFT JOIN Unidade_Tarefa ut
  ON ut.id_unidade = e.id_unidade AND ut.id_tarefa = e.id_tarefa AND ut.id_ciclo = e.id_ciclo
WHERE u.id_clube = @clube_mock
  AND (ut.id_unidade_tarefa IS NULL OR ut.status_kanban <> e.status_kanban);

-- Nenhuma conclusão de caderno sem execução e check-in dos membros vinculados.
SELECT ut.id_unidade_tarefa, d.id_desbravador
FROM Unidade_Tarefa ut
JOIN Unidade u ON u.id_unidade = ut.id_unidade
JOIN Tarefa t ON t.id_tarefa = ut.id_tarefa AND t.tipo_tarefa = 'CADERNO'
JOIN Desbravador d ON d.id_unidade = u.id_unidade AND d.ativo = TRUE
JOIN Desbravador_Caderno dc ON dc.id_desbravador = d.id_desbravador AND dc.id_caderno = t.id_caderno
LEFT JOIN Execucao_Caderno e
  ON e.id_unidade = ut.id_unidade AND e.id_tarefa = ut.id_tarefa AND e.id_ciclo = ut.id_ciclo
LEFT JOIN Checklist_Caderno ch
  ON ch.id_execucao_caderno = e.id_execucao_caderno
  AND ch.id_desbravador = d.id_desbravador AND ch.concluiu_tarefa = TRUE
WHERE u.id_clube = @clube_mock AND ut.status_kanban = 'CONCLUIDA'
  AND (e.id_execucao_caderno IS NULL OR ch.id_checklist IS NULL);
