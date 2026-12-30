module Domain
  ( procurarPor
  , procurarPorCampo
  , filtrarPor
  , criterio
  , proximoIdPor
  , procurarCliente
  , procurarAutomovel
  , alugueresDoCliente
  , naoCancelado
  , sobrepoe
  , diaSeguinte
  , periodoEfetivo
  , ocupaAutomovel
  , automovelDisponivel
  , disponiveis
  , custoTotalCliente
  ) where

import Model
import Pricing (custoDoAluguer)

procurarPor :: (a -> Bool) -> [a] -> Maybe a
procurarPor p xs =
  case filter p xs of
    []      -> Nothing
    (x : _) -> Just x

procurarPorCampo :: Eq b => (a -> b) -> b -> [a] -> Maybe a
procurarPorCampo campo v = procurarPor ((== v) . campo)

-- Elementos que cumprem todos os critérios. Ex.: filtrarPor [daCategoria SUV, precoAte 80] automoveis
filtrarPor :: [a -> Bool] -> [a] -> [a]
filtrarPor criterios = filter (\x -> all (\cumpre -> cumpre x) criterios)

-- Critério opcional para juntar a filtrarPor: sem valor, não filtra nada.
criterio :: (b -> a -> Bool) -> Maybe b -> [a -> Bool]
criterio _ Nothing  = []
criterio f (Just v) = [f v]

-- O maior id mais 1; 1 se a lista estiver vazia.
proximoIdPor :: (a -> Int) -> [a] -> Int
proximoIdPor campo xs = 1 + maximum (0 : map campo xs)

procurarCliente :: ClienteId -> LCliente -> Maybe Cliente
procurarCliente = procurarPorCampo clienteId

procurarAutomovel :: AutoId -> LAutomovel -> Maybe Automovel
procurarAutomovel = procurarPorCampo autoId

alugueresDoCliente :: ClienteId -> LAluguer -> LAluguer
alugueresDoCliente _ [] = []
alugueresDoCliente cid (a:as)
  | idcliente a == cid = a : alugueresDoCliente cid as
  | otherwise          = alugueresDoCliente cid as

naoCancelado :: Aluguer -> Bool
naoCancelado = (/= Cancelado) . estado

-- Períodos semiabertos [i, f): sobrepõem-se se cada um começa antes de o outro acabar.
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

disponiveis :: LAutomovel -> LAluguer -> Data -> Data -> LAutomovel
disponiveis autos alus i f = filter (automovelDisponivel alus i f) autos

-- Soma os alugueres não cancelados; Nothing se faltar um automóvel ou as datas forem inválidas.
custoTotalCliente :: ClienteId -> LAutomovel -> LAluguer -> Maybe Double
custoTotalCliente cid autos alus =
  foldr somar (Just 0) (map (custoDoAluguer autos) (filter naoCancelado (alugueresDoCliente cid alus)))
  where
    somar (Just c) (Just total) = Just (c + total)
    somar _ _                   = Nothing
