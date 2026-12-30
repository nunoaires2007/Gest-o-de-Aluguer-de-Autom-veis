-- | Relatórios em texto. Só formata: as contas vêm de Statistics.
module Reports
  ( relatorioFinanceiro
  , relatorioReceitas
  , relatorioRankings
  , relatorioOcupacao
  , historicoCliente
  ) where

import Data.List (intercalate)
import Domain (alugueresDoCliente, procurarAutomovel, procurarCliente)
import Input (numerar)
import Messages (coluna, euros, mostrarAluguer, mostrarCliente)
import Model
import Numeric (showFFloat)
import Parsing (escreverData)
import Statistics

relatorioFinanceiro :: Dados -> String
relatorioFinanceiro dados = relatorio "Resumo financeiro"
  [ seExistir linhasResumo (resumoFinanceiro (dadosAutomoveis dados) alus)
  , [linha "Duração média" (maybe "-" dias (duracaoMedia alus))]
  , seccao "Alugueres por estado" (map porEstado (contarPorEstado alus))
  ]
  where
    alus = dadosAlugueres dados
    dias n = decimais 1 n ++ " dias"
    porEstado (e, n) = linha (show e) (show n)

linhasResumo :: Resumo -> [String]
linhasResumo r =
  [ linha "Receita total" (euros (receita r))
  , linha ("  Realizada, de " ++ quantos (numRealizados r)) (euros (receitaRealizada r))
  , linha ("  Prevista, de " ++ quantos (numPrevistos r)) (euros (receitaPrevista r))
  , linha "Valor médio por aluguer" (euros (valorMedio r))
  ]

relatorioReceitas :: Dados -> String
relatorioReceitas dados = relatorio "Receitas"
  [ seExistir (\total -> [linha "Total" (euros total)]) (receitaTotal autos alus)
  , seccao "Por automóvel" (seExistir (map porAutomovel) (receitaPorAutomovel autos alus))
  , seccao "Por categoria" (seExistir (map porCategoria) (receitaPorCategoria autos alus))
  ]
  where
    autos = dadosAutomoveis dados
    alus  = dadosAlugueres dados
    porAutomovel (aid, valor) = linha (nomeAutomovel autos aid) (euros valor)
    porCategoria (cat, valor) = linha (show cat) (euros valor)

relatorioRankings :: Dados -> String
relatorioRankings dados = relatorio "Rankings"
  [ seccao "Clientes que mais gastam" (seExistir (posicoes cliente) (rankingClientes cs autos alus))
  , seccao "Automóveis mais alugados" (posicoes automovel (rankingAutomoveis autos alus))
  ]
  where
    cs    = dadosClientes dados
    autos = dadosAutomoveis dados
    alus  = dadosAlugueres dados
    posicoes mostrar xs = map (\(n, x) -> coluna 4 (n ++ ".") ++ mostrar x) (numerar xs)
    cliente (cid, valor)   = linha (maybe "?" nome (procurarCliente cid cs)) (euros valor)
    automovel (aid, vezes) = linha (nomeAutomovel autos aid) (quantos vezes)

relatorioOcupacao :: Data -> Data -> Dados -> String
relatorioOcupacao i f dados = relatorio ("Ocupação de " ++ escreverData i ++ " a " ++ escreverData f)
  [ ouVazio (map porAutomovel autos)
  , ["O dia de fim não conta, tal como nos alugueres."]
  ]
  where
    autos = dadosAutomoveis dados
    porAutomovel auto =
      linha (nomeAutomovel autos (autoId auto)) (maybe "-" percentagem (taxaOcupacao i f (dadosAlugueres dados) auto))
    percentagem taxa = decimais 1 (100 * taxa) ++ " %"

-- Nothing se o cliente não existir.
historicoCliente :: ClienteId -> Dados -> Maybe String
historicoCliente cid dados = fmap historico (procurarCliente cid (dadosClientes dados))
  where
    alus = alugueresDoCliente cid (dadosAlugueres dados)
    historico c = relatorio "Histórico do cliente"
      [ [mostrarCliente c]
      , seccao "Alugueres" (map (mostrarAluguer dados) alus)
      , seExistir (\total -> [linha "Total gasto" (euros total)])
          (totalGastoCliente (dadosClientes dados) (dadosAutomoveis dados) alus cid)
      ]

-- FORMATAÇÃO

-- Um relatório é um título e uma lista de blocos de linhas, separados por uma linha em branco.
relatorio :: String -> [[String]] -> String
relatorio titulo blocos = intercalate "\n" (map unlines (sublinhar '=' titulo : blocos))

seccao :: String -> [String] -> [String]
seccao titulo linhas = sublinhar '-' titulo ++ ouVazio linhas

sublinhar :: Char -> String -> [String]
sublinhar c titulo = [titulo, map (const c) titulo]

ouVazio :: [String] -> [String]
ouVazio []     = ["Sem registos."]
ouVazio linhas = linhas

-- Texto à esquerda e valor alinhado à direita.
linha :: String -> String -> String
linha texto valor = coluna 40 texto ++ replicate (14 - length valor) ' ' ++ valor

-- As estatísticas dão Nothing se algum custo não se puder calcular.
seExistir :: (a -> [String]) -> Maybe a -> [String]
seExistir = maybe ["Não foi possível calcular: há um aluguer com um automóvel que não existe ou com datas inválidas."]

nomeAutomovel :: LAutomovel -> AutoId -> String
nomeAutomovel autos aid =
  case procurarAutomovel aid autos of
    Nothing -> "?"
    Just a  -> matricula a ++ " " ++ marca a ++ " " ++ modelo a

quantos :: Int -> String
quantos 1 = "1 aluguer"
quantos n = show n ++ " alugueres"

decimais :: Int -> Double -> String
decimais n x = showFFloat (Just n) x ""
