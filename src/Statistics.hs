module Statistics
  ( Resumo (..)
  , receitaTotal
  , receitaPorAutomovel
  , receitaPorCategoria
  , duracaoMedia
  , contarPorCliente
  , contarPorEstado
  , totalGastoCliente
  , rankingClientes
  , rankingAutomoveis
  , resumoFinanceiro
  , taxaOcupacao
  ) where

import Data.List (sortBy)
import Data.Maybe (mapMaybe)
import Data.Ord (comparing)
import Domain (custoTotalCliente, diaSeguinte, naoCancelado, periodoEfetivo, procurarCliente, sobrepoe)
import Model
import Pricing (custoDoAluguer, numDias)

data Resumo = Resumo
  { receita          :: Double
  , receitaRealizada :: Double
  , receitaPrevista  :: Double
  , numRealizados    :: Int
  , numPrevistos     :: Int
  , numCancelados    :: Int
  , valorMedio       :: Double
  } deriving (Show, Eq)

contar :: (a -> Bool) -> [a] -> Int
contar p = foldl (\n x -> if p x then n + 1 else n) 0

-- Nothing se algum elemento for Nothing.
todosJust :: [Maybe a] -> Maybe [a]
todosJust = foldr juntar (Just [])
  where
    juntar (Just x) (Just xs) = Just (x : xs)
    juntar _ _                = Nothing

-- Alugueres não cancelados com o respetivo custo; Nothing se algum custo não se puder calcular.
comCustos :: LAutomovel -> LAluguer -> Maybe [(Aluguer, Double)]
comCustos autos alus = todosJust (map comCusto (filter naoCancelado alus))
  where
    comCusto a =
      case custoDoAluguer autos a of
        Nothing -> Nothing
        Just c  -> Just (a, c)

somar :: [(Aluguer, Double)] -> Double
somar = foldr ((+) . snd) 0

ordenarDesc :: Ord b => [(a, b)] -> [(a, b)]
ordenarDesc = sortBy (flip (comparing snd))

receitaTotal :: LAutomovel -> LAluguer -> Maybe Double
receitaTotal autos alus = fmap somar (comCustos autos alus)

receitaPorAutomovel :: LAutomovel -> LAluguer -> Maybe [(AutoId, Double)]
receitaPorAutomovel autos alus = fmap porAutomovel (comCustos autos alus)
  where
    porAutomovel cs = map (\c -> (autoId c, somar (filter ((== autoId c) . aluguerAuto . fst) cs))) autos

receitaPorCategoria :: LAutomovel -> LAluguer -> Maybe [(Categoria, Double)]
receitaPorCategoria autos alus = fmap porCategoria (comCustos autos alus)
  where
    porCategoria cs = map (\cat -> (cat, somar (filter (daCategoria cat . fst) cs))) [minBound .. maxBound]
    daCategoria cat a = aluguerAuto a `elem` map autoId (filter ((== cat) . categoria) autos)

duracaoMedia :: LAluguer -> Maybe Double
duracaoMedia alus =
  case todosJust (map numDias (filter naoCancelado alus)) of
    Nothing -> Nothing
    Just [] -> Nothing
    Just ds -> Just (fromIntegral (sum ds) / fromIntegral (length ds))

contarPorCliente :: LCliente -> LAluguer -> [(ClienteId, Int)]
contarPorCliente cs alus = map (\c -> (clienteId c, contar ((== clienteId c) . idcliente) alus)) cs

contarPorEstado :: LAluguer -> [(Estado, Int)]
contarPorEstado alus = map (\e -> (e, contar ((== e) . estado) alus)) [minBound .. maxBound]

-- Ao contrário de custoTotalCliente, distingue um cliente sem alugueres (Just 0) de um que não existe (Nothing).
totalGastoCliente :: LCliente -> LAutomovel -> LAluguer -> ClienteId -> Maybe Double
totalGastoCliente cs autos alus cid =
  case procurarCliente cid cs of
    Nothing -> Nothing
    Just _  -> custoTotalCliente cid autos alus

rankingClientes :: LCliente -> LAutomovel -> LAluguer -> Maybe [(ClienteId, Double)]
rankingClientes cs autos alus = fmap ranking (comCustos autos alus)
  where
    ranking custos = ordenarDesc (map (\c -> (clienteId c, gasto c custos)) cs)
    gasto c custos = somar (filter ((== clienteId c) . idcliente . fst) custos)

rankingAutomoveis :: LAutomovel -> LAluguer -> [(AutoId, Int)]
rankingAutomoveis autos alus = ordenarDesc (map (\c -> (autoId c, vezes c)) autos)
  where
    vezes c = contar (\a -> aluguerAuto a == autoId c && naoCancelado a) alus

-- Realizada = alugueres concluídos; prevista = reservados e ativos.
resumoFinanceiro :: LAutomovel -> LAluguer -> Maybe Resumo
resumoFinanceiro autos alus = fmap resumir (comCustos autos alus)
  where
    resumir cs = Resumo
      { receita          = somar cs
      , receitaRealizada = somar realizados
      , receitaPrevista  = somar previstos
      , numRealizados    = length realizados
      , numPrevistos     = length previstos
      , numCancelados    = contar ((== Cancelado) . estado) alus
      , valorMedio       = if null cs then 0 else somar cs / fromIntegral (length cs)
      }
      where
        realizados = filter ((== Concluido) . estado . fst) cs
        previstos  = filter ((/= Concluido) . estado . fst) cs

-- Parte dos dias do período em que o automóvel está alugado, de 0 a 1; Nothing se o fim for antes do início.
-- Conta dias e não alugueres, porque um dia só conta uma vez mesmo que dois alugueres o apanhem
-- (um concluído não impede outro no mesmo período).
taxaOcupacao :: Data -> Data -> LAluguer -> Automovel -> Maybe Double
taxaOcupacao i f alus auto = fmap taxa (periodoEfetivo i f)
  where
    taxa (de, ate) = fromIntegral (contar ocupado dias) / fromIntegral (length dias)
      where
        dias = takeWhile (< ate) (iterate diaSeguinte de)
    ocupado d = any (sobrepoe (d, diaSeguinte d)) ocupacoes
    ocupacoes = mapMaybe periodo (filter doAutomovel alus)
    doAutomovel a = aluguerAuto a == autoId auto && naoCancelado a
    periodo a = periodoEfetivo (inicio a) (fim a)
