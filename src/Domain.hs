-- | Regras e consultas do domínio.
module Domain
  ( procurarPor
  , procurarPorCampo
  , procurarCliente
  , procurarAutomovel
  , alugueresDoCliente
  , sobrepoe
  , ocupaAutomovel
  , automovelDisponivel
  , disponiveis
  , custoTotalCliente
  ) where

import Data.Maybe (listToMaybe)
import Model
import Pricing (custoAluguer)

-- | Primeiro elemento que satisfaz o predicado.
procurarPor :: (a -> Bool) -> [a] -> Maybe a
procurarPor p = listToMaybe . filter p

procurarPorCampo :: Eq b => (a -> b) -> b -> [a] -> Maybe a
procurarPorCampo campo v = procurarPor ((== v) . campo)

procurarCliente :: ClienteId -> LCliente -> Maybe Cliente
procurarCliente = procurarPorCampo clienteId

procurarAutomovel :: AutoId -> LAutomovel -> Maybe Automovel
procurarAutomovel = procurarPorCampo autoId

-- | Alugueres de um cliente.
alugueresDoCliente :: ClienteId -> LAluguer -> LAluguer
alugueresDoCliente _ [] = []
alugueresDoCliente cid (a:as)
  | idcliente a == cid = a : alugueresDoCliente cid as
  | otherwise          = alugueresDoCliente cid as

-- | Dois períodos [i1,f1) e [i2,f2) sobrepõem-se se cada um começa antes de o outro acabar.
sobrepoe :: (Data, Data) -> (Data, Data) -> Bool
sobrepoe (i1, f1) (i2, f2) = i1 < f2 && i2 < f1

-- | O aluguer bloqueia o automóvel se for desse carro e não estiver cancelado.
ocupaAutomovel :: AutoId -> Aluguer -> Bool
ocupaAutomovel aid a = aluguerAuto a == aid && estado a /= Cancelado

-- | O automóvel está livre em [ini, f) se nenhum aluguer que o ocupe se sobrepõe a esse período.
automovelDisponivel :: LAluguer -> Data -> Data -> Automovel -> Bool
automovelDisponivel [] _ _ _ = True
automovelDisponivel (a:as) ini f auto
  | ocupaAutomovel (autoId auto) a && sobrepoe (ini, f) (inicio a, fim a) = False
  | otherwise = automovelDisponivel as ini f auto

-- | Automóveis disponíveis num período.
disponiveis :: LAutomovel -> LAluguer -> Data -> Data -> LAutomovel
disponiveis autos alus ini f = filter (automovelDisponivel alus ini f) autos

-- | Custo total dos alugueres não cancelados de um cliente.
custoTotalCliente :: ClienteId -> LAutomovel -> LAluguer -> Maybe Double
custoTotalCliente cid autos alus =
    somaCustos (alugueresDoCliente cid alus)
    where
        somaCustos [] = Just 0

        somaCustos (a:as)
            | estado a == Cancelado = somaCustos as
            | otherwise =
                case procurarAutomovel (aluguerAuto a) autos of
                    Nothing -> Nothing
                    Just auto ->
                        case (custoAluguer auto a, somaCustos as) of
                            (Just custo, Just total) -> Just (custo + total)
                            _ -> Nothing
