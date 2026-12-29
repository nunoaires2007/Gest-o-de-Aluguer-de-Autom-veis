module Fleet
    ( ErroFrota (..)
  , nifValido
  , validarNovoCliente
  , validarNovoAutomovel
  , adicionarCliente
  , adicionarAutomovel
  , removerCliente
  , removerAutomovel
  , pesquisarClientesPorNome
  , daCategoria
  , precoAte
  , filtrarAutomoveis
  , ordenarPorPreco
  , atualizarTarifa
  ) where

import Data.Char (isDigit, isSpace, toLower)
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
  | ClienteNaoEncontrado ClienteId
  | ClienteComAlugueres ClienteId
  | AutomovelComAlugueres AutoId
  | CampoInvalido String              -- nome do campo
  deriving (Show, Eq)

nifValido :: String -> Bool
nifValido s = length s == 9 && all isDigit s

-- Infinity passava em t > 0; NaN já falha essa comparação.
tarifaValida :: Double -> Bool
tarifaValida t = t > 0 && not (isInfinite t)

-- O ';' e as mudanças de linha estragavam os ficheiros CSV.
textoValido :: String -> Bool
textoValido s = not (all isSpace s) && not (any (`elem` ";\r\n") s)

-- Recebe pares (nome do campo, valor) e devolve os nomes dos que não são válidos.
camposInvalidos :: [(String, String)] -> [String]
camposInvalidos = map fst . filter (not . textoValido . snd)

validarNovoCliente :: LCliente -> Cliente -> Either ErroFrota Cliente
validarNovoCliente cs c
  | clienteId c <= 0                      = Left (IdInvalido (clienteId c))
  | any ((== clienteId c) . clienteId) cs = Left (ClienteDuplicado (clienteId c))
  | not (nifValido (nif c))               = Left (NifInvalido (nif c))
  | any ((== nif c) . nif) cs             = Left (NifDuplicado (nif c))
  | (campo : _) <- invalidos              = Left (CampoInvalido campo)
  | otherwise                             = Right c
  where
    invalidos = camposInvalidos [("nome", nome c), ("carta de condução", cartaConducao c)]

validarNovoAutomovel :: LAutomovel -> Automovel -> Either ErroFrota Automovel
validarNovoAutomovel autos a
  | autoId a <= 0                            = Left (IdInvalido (autoId a))
  | any ((== autoId a) . autoId) autos       = Left (AutomovelDuplicado (autoId a))
  | any ((== matricula a) . matricula) autos = Left (MatriculaDuplicada (matricula a))
  | not (tarifaValida (tarifaDia a))         = Left (TarifaInvalida (tarifaDia a))
  | (campo : _) <- invalidos                 = Left (CampoInvalido campo)
  | otherwise                                = Right a
  where
    invalidos = camposInvalidos [("matrícula", matricula a), ("marca", marca a), ("modelo", modelo a)]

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

-- Só se remove quem não tem alugueres, para nenhum aluguer ficar a apontar para um registo que já não existe.
removerCliente :: LAluguer -> ClienteId -> LCliente -> Either ErroFrota LCliente
removerCliente alus cid cs
  | not (any ((== cid) . clienteId) cs) = Left (ClienteNaoEncontrado cid)
  | any ((== cid) . idcliente) alus     = Left (ClienteComAlugueres cid)
  | otherwise                           = Right (filter ((/= cid) . clienteId) cs)

removerAutomovel :: LAluguer -> AutoId -> LAutomovel -> Either ErroFrota LAutomovel
removerAutomovel alus aid autos
  | not (any ((== aid) . autoId) autos) = Left (AutomovelNaoEncontrado aid)
  | any ((== aid) . aluguerAuto) alus   = Left (AutomovelComAlugueres aid)
  | otherwise                           = Right (filter ((/= aid) . autoId) autos)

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
  | not (tarifaValida t)                = Left (TarifaInvalida t)
  | not (any ((== aid) . autoId) autos) = Left (AutomovelNaoEncontrado aid)
  | otherwise                           = Right (map mudar autos)
  where
    mudar a
      | autoId a == aid = a { tarifaDia = t }
      | otherwise       = a
