module ReportsSpec
  ( testesReports
  ) where

import Data.List (isInfixOf, isPrefixOf)
import Model
import Reports
import TestUtils

semDados :: Dados
semDados = Dados [] [] []

-- um aluguer de um automóvel que não existe: os custos não se podem calcular
comErro :: Dados
comErro = sampleDados { dadosAlugueres = [Aluguer 1 1 9 (nov 1) (nov 3) Reservado] }

-- A linha que começa pelo texto, partida em palavras para não depender do alinhamento.
palavras :: String -> String -> [String]
palavras comeco texto = concatMap words (take 1 (filter (comeco `isPrefixOf`) (lines texto)))

testesReports :: [Teste]
testesReports =
  [ ("relatorio comeca pelo titulo sublinhado",
      take 3 (lines (relatorioFinanceiro sampleDados)) == ["Resumo financeiro", "=================", ""])
  , ("receita total", palavras "Receita total" financeiro == ["Receita", "total", "999.00", "EUR"])
  , ("receita realizada", palavras "  Realizada" financeiro == ["Realizada,", "de", "1", "aluguer", "85.50", "EUR"])
  , ("receita prevista", palavras "  Prevista" financeiro == ["Prevista,", "de", "2", "alugueres", "913.50", "EUR"])
  , ("duracao media", palavras "Dura" financeiro == ["Duração", "média", "6.7", "dias"])
  , ("alugueres por estado", palavras "Cancelado" financeiro == ["Cancelado", "1"])
  , ("resumo sem dados", palavras "Receita total" (relatorioFinanceiro semDados) == ["Receita", "total", "0.00", "EUR"])
  , ("duracao media sem dados", palavras "Dura" (relatorioFinanceiro semDados) == ["Duração", "média", "-"])
  , ("resumo que nao se pode calcular", naoCalculado (relatorioFinanceiro comErro))

  , ("receita de um automovel", palavras "EE-33-FF" receitas == ["EE-33-FF", "Toyota", "RAV4", "630.00", "EUR"])
  , ("receita de uma categoria", palavras "Familiar" receitas == ["Familiar", "283.50", "EUR"])
  , ("receitas sem automoveis", "Sem registos." `elem` lines (relatorioReceitas semDados))
  , ("receitas que nao se podem calcular", naoCalculado (relatorioReceitas comErro))

  , ("valores alinhados a direita", all ((== 54) . length) (filter (" EUR" `isInfixOf`) (lines receitas)))

  , ("primeiro cliente do ranking", palavras "1. " rankings == ["1.", "Ana", "Silva", "715.50", "EUR"])
  , ("automoveis no ranking", "4.  GG-44-HH BMW Serie 5" `isInfixOf` rankings)
  , ("ranking que nao se pode calcular", naoCalculado (relatorioRankings comErro))

  , ("ocupacao em percentagem", palavras "AA-11-BB" ocupacao == ["AA-11-BB", "Renault", "Clio", "10.0", "%"])
  , ("ocupacao com o periodo no titulo", take 1 (lines ocupacao) == ["Ocupação de 2026-11-01 a 2026-12-01"])
  , ("ocupacao com fim antes do inicio",
      palavras "AA-11-BB" (relatorioOcupacao (nov 4) (nov 1) sampleDados) == ["AA-11-BB", "Renault", "Clio", "-"])

  , ("historico com o total", fmap (palavras "Total") (historicoCliente 1 sampleDados) == Just ["Total", "gasto", "715.50", "EUR"])
  , ("historico so com os alugueres do cliente",
      fmap (length . filter ("2026-" `isInfixOf`) . lines) (historicoCliente 1 sampleDados) == Just 2)
  , ("historico sem alugueres", fmap (("Sem registos." `elem`) . lines) (historicoCliente 4 sampleDados) == Just True)
  , ("historico de um cliente inexistente", historicoCliente 99 sampleDados == Nothing)
  ]
  where
    financeiro = relatorioFinanceiro sampleDados
    receitas   = relatorioReceitas sampleDados
    rankings   = relatorioRankings sampleDados
    ocupacao   = relatorioOcupacao (nov 1) (Data 2026 12 1) sampleDados
    naoCalculado = ("Não foi possível calcular" `isInfixOf`)
