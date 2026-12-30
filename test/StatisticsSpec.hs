module StatisticsSpec
  ( testesStatistics
  ) where

import Domain
import Model
import Pricing
import SampleData
import Statistics
import TestUtils

-- aluguer de um automóvel que não existe
comCarroInexistente :: LAluguer
comCarroInexistente = alugueres ++ [Aluguer 5 1 9 (nov 1) (nov 3) Reservado]

-- mais dois alugueres do BMW (automóvel 4)
comBMW :: LAluguer
comBMW = alugueres ++ [Aluguer 5 4 4 (nov 21) (nov 23) Concluido, Aluguer 6 1 4 (nov 25) (nov 26) Reservado]

cancelados :: LAluguer
cancelados = filter ((== Cancelado) . estado) alugueres

-- taxa de ocupação do Clio (automóvel 1, com um concluído de 1 a 4 e um cancelado de 8 a 9)
ocupacaoClio :: Data -> Data -> LAluguer -> Maybe Double
ocupacaoClio i f alus = taxaOcupacao i f alus clio

perto :: Double -> Double -> Bool
perto x y = abs (x - y) < 1e-9

testesStatistics :: [Teste]
testesStatistics =
  [ ("custoDoAluguer", custoDoAluguer automoveis (Aluguer 1 1 1 (nov 1) (nov 4) Concluido) == Just 85.5)
  , ("custoDoAluguer com carro inexistente", custoDoAluguer automoveis (Aluguer 1 1 9 (nov 1) (nov 4) Concluido) == Nothing)
  , ("custoDoAluguer com fim antes do inicio", custoDoAluguer automoveis (Aluguer 1 1 1 (nov 4) (nov 1) Concluido) == Nothing)

  , ("custoTotalCliente 1", custoTotalCliente 1 automoveis alugueres == Just 715.5)
  , ("custoTotalCliente 2", custoTotalCliente 2 automoveis alugueres == Just 283.5)
  , ("custoTotalCliente so com cancelado", custoTotalCliente 3 automoveis alugueres == Just 0)
  , ("custoTotalCliente sem alugueres", custoTotalCliente 4 automoveis alugueres == Just 0)
  , ("custoTotalCliente com carro inexistente", custoTotalCliente 1 automoveis comCarroInexistente == Nothing)
  , ("totalGastoCliente existente", totalGastoCliente clientes automoveis alugueres 1 == Just 715.5)
  , ("totalGastoCliente sem alugueres", totalGastoCliente clientes automoveis alugueres 4 == Just 0)
  , ("totalGastoCliente inexistente", totalGastoCliente clientes automoveis alugueres 99 == Nothing)

  , ("receita total", receitaTotal automoveis alugueres == Just 999)
  , ("receita total sem alugueres", receitaTotal automoveis [] == Just 0)
  , ("receita total so com cancelados", receitaTotal automoveis cancelados == Just 0)
  , ("receita total com carro inexistente", receitaTotal automoveis comCarroInexistente == Nothing)
  , ("receita por automovel",
      receitaPorAutomovel automoveis alugueres == Just [(1, 85.5), (2, 283.5), (3, 630), (4, 0)])
  , ("receita por categoria",
      receitaPorCategoria automoveis alugueres == Just [(Economico, 85.5), (Familiar, 283.5), (SUV, 630), (Luxo, 0)])
  , ("receita por categoria com carro inexistente", receitaPorCategoria automoveis comCarroInexistente == Nothing)

  , ("duracao media", maybe False (perto (20 / 3)) (duracaoMedia alugueres))
  , ("duracao media sem alugueres", duracaoMedia [] == Nothing)
  , ("duracao media so com cancelados", duracaoMedia cancelados == Nothing)
  , ("duracao media no proprio dia", duracaoMedia [Aluguer 1 1 1 (nov 5) (nov 5) Reservado] == Just 1)
  , ("duracao media com fim antes do inicio", duracaoMedia [Aluguer 1 1 1 (nov 10) (nov 5) Reservado] == Nothing)

  , ("contar por cliente", contarPorCliente clientes alugueres == [(1, 2), (2, 1), (3, 1), (4, 0)])
  , ("contar por estado",
      contarPorEstado alugueres == [(Reservado, 1), (Ativo, 1), (Concluido, 1), (Cancelado, 1)])
  , ("contar por estado sem alugueres",
      contarPorEstado [] == [(Reservado, 0), (Ativo, 0), (Concluido, 0), (Cancelado, 0)])

  , ("ranking de clientes",
      rankingClientes clientes automoveis alugueres == Just [(1, 715.5), (2, 283.5), (3, 0), (4, 0)])
  , ("ranking de clientes com carro inexistente", rankingClientes clientes automoveis comCarroInexistente == Nothing)
  , ("ranking de automoveis ignora cancelados",
      rankingAutomoveis automoveis alugueres == [(1, 1), (2, 1), (3, 1), (4, 0)])
  , ("automovel mais alugado", take 1 (rankingAutomoveis automoveis comBMW) == [(4, 2)])

  , ("resumo financeiro",
      resumoFinanceiro automoveis alugueres == Just (Resumo 999 85.5 913.5 1 2 1 333))
  , ("resumo financeiro sem alugueres",
      resumoFinanceiro automoveis [] == Just (Resumo 0 0 0 0 0 0 0))
  , ("resumo financeiro com carro inexistente", resumoFinanceiro automoveis comCarroInexistente == Nothing)
  , ("realizada mais prevista igual a receita",
      maybe False (\r -> perto (receitaRealizada r + receitaPrevista r) (receita r)) (resumoFinanceiro automoveis comBMW))
  , ("contagens do resumo somam o total de alugueres",
      fmap (\r -> numRealizados r + numPrevistos r + numCancelados r) (resumoFinanceiro automoveis comBMW)
        == Just (length comBMW))

  , ("ocupacao do mes todo", ocupacaoClio (nov 1) (Data 2026 12 1) alugueres == Just 0.1)
  , ("ocupacao so conta os dias dentro do periodo", ocupacaoClio (nov 3) (nov 5) alugueres == Just 0.5)
  , ("ocupacao total", ocupacaoClio (nov 1) (nov 4) alugueres == Just 1)
  , ("ocupacao ignora cancelados", ocupacaoClio (nov 8) (nov 9) alugueres == Just 0)
  , ("ocupacao ignora outros automoveis", ocupacaoClio (nov 10) (nov 20) alugueres == Just 0)
  , ("ocupacao sem alugueres", ocupacaoClio (nov 1) (nov 4) [] == Just 0)
  , ("ocupacao de um so dia", ocupacaoClio (nov 2) (nov 2) alugueres == Just 1)
  , ("ocupacao com fim antes do inicio", ocupacaoClio (nov 4) (nov 1) alugueres == Nothing)
  , ("ocupacao nao conta o mesmo dia duas vezes",
      ocupacaoClio (nov 1) (nov 5) (alugueres ++ [Aluguer 5 2 1 (nov 2) (nov 4) Reservado]) == Just 0.75)
  ]
