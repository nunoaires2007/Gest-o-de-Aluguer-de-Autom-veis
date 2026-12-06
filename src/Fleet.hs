module Fleet
  ( ErroFrota (..)
  , nifValido
  , validarNovoCliente
  , validarNovoAutomovel
  , adicionarCliente
  , adicionarAutomovel
  , pesquisarClientesPorNome
  , daCategoria
  , precoAte
  , filtrarAutomoveis
  , ordenarPorPreco
  , atualizarTarifa
  ) where

import Data.Char (isDigit, toLower)
import Data.List (isInfixOf, sortBy)
import Data.Ord (comparing)
import Model

data ErroFrota
  = IdInvalido Int
  | ClienteDuplicado ClienteId
  | NifInvalido String
  | NifDuplicado String
  | AutomovelDuplicado AutoId
  | MatriculaDuplicada String
  | TarifaInvalida Double
  | AutomovelNaoEncontrado AutoId
  deriving (Show, Eq)

nifValido :: String -> Bool
nifValido s = length s == 9 && all isDigit s

validarNovoCliente :: LCliente -> Cliente -> Either ErroFrota Cliente
validarNovoCliente cs c
  | clienteId c <= 0                      = Left (IdInvalido (clienteId c))
  | any ((== clienteId c) . clienteId) cs = Left (ClienteDuplicado (clienteId c))
  | not (nifValido (nif c))               = Left (NifInvalido (nif c))
  | any ((== nif c) . nif) cs             = Left (NifDuplicado (nif c))
  | otherwise                             = Right c

validarNovoAutomovel :: LAutomovel -> Automovel -> Either ErroFrota Automovel
validarNovoAutomovel autos a
  | autoId a <= 0                            = Left (IdInvalido (autoId a))
  | any ((== autoId a) . autoId) autos       = Left (AutomovelDuplicado (autoId a))
  | any ((== matricula a) . matricula) autos = Left (MatriculaDuplicada (matricula a))
  | tarifaDia a <= 0                         = Left (TarifaInvalida (tarifaDia a))
  | otherwise                                = Right a

adicionarCliente :: LCliente -> Cliente -> Either ErroFrota LCliente
adicionarCliente cs c =
  case validarNovoCliente cs c of
    Left e     -> Left e
    Right novo -> Right (cs ++ [novo])

adicionarAutomovel :: LAutomovel -> Automovel -> Either ErroFrota LAutomovel
adicionarAutomovel autos a =
  case validarNovoAutomovel autos a of
    Left e     -> Left e
    Right novo -> Right (autos ++ [novo])

pesquisarClientesPorNome :: String -> LCliente -> LCliente
pesquisarClientesPorNome texto = filter (isInfixOf (minusculas texto) . minusculas . nome)
  where
    minusculas = map toLower

daCategoria :: Categoria -> Automovel -> Bool
daCategoria c = (== c) . categoria

precoAte :: Double -> Automovel -> Bool
precoAte p = (<= p) . tarifaDia

-- ex: filtrarAutomoveis [daCategoria SUV, precoAte 80] automoveis
filtrarAutomoveis :: [Automovel -> Bool] -> LAutomovel -> LAutomovel
filtrarAutomoveis criterios = filter (\a -> all (\criterio -> criterio a) criterios)

ordenarPorPreco :: LAutomovel -> LAutomovel
ordenarPorPreco = sortBy (comparing tarifaDia)

atualizarTarifa :: AutoId -> Double -> LAutomovel -> Either ErroFrota LAutomovel
atualizarTarifa aid t autos
  | t <= 0                              = Left (TarifaInvalida t)
  | not (any ((== aid) . autoId) autos) = Left (AutomovelNaoEncontrado aid)
  | otherwise                           = Right (map mudar autos)
  where
    mudar a
      | autoId a == aid = a { tarifaDia = t }
      | otherwise       = a
