-- | Regras e consultas do domínio.
module Domain
  ( procurarPor
  , procurarPorCampo
  , procurarCliente
  , procurarAutomovel
  , alugueresDoCliente
  , sobrepoe
  , diaSeguinte
  , periodoEfetivo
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

-- Convenção 30/360, a mesma de Pricing.
diaSeguinte :: Data -> Data
diaSeguinte (Data a m d)
  | d < 30    = Data a m (d + 1)
  | m < 12    = Data a (m + 1) 1
  | otherwise = Data (a + 1) 1 1

-- Um aluguer no próprio dia é cobrado como 1 dia, por isso também ocupa esse dia.
periodoEfetivo :: Data -> Data -> Maybe (Data, Data)
periodoEfetivo i f
  | f < i     = Nothing
  | f == i    = Just (i, diaSeguinte i)
  | otherwise = Just (i, f)

-- | Só os alugueres reservados ou ativos ocupam o carro.
ocupaAutomovel :: AutoId -> Aluguer -> Bool
ocupaAutomovel aid a = aluguerAuto a == aid && estado a `elem` [Reservado, Ativo]

automovelDisponivel :: LAluguer -> Data -> Data -> Automovel -> Bool
automovelDisponivel alus i f auto =
  case periodoEfetivo i f of
    Nothing     -> False
    Just pedido -> not (any (bloqueia pedido) alus)
  where
    bloqueia pedido a =
      ocupaAutomovel (autoId auto) a
        && maybe False (sobrepoe pedido) (periodoEfetivo (inicio a) (fim a))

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
