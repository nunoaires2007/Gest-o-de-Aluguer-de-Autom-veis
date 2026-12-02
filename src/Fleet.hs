-- Gestão de clientes e automóveis (Fase 2)
module Fleet
  ( ErroFrota (..)
  , nifValido
  , matriculaValida
  , normalizarMatricula
  , validarNovoCliente
  , validarNovoAutomovel
  , adicionarCliente
  , adicionarClientes
  , adicionarAutomovel
  , adicionarAutomoveis
  , procurarClientePorNif
  , procurarAutomovelPorMatricula
  , pesquisarClientesPorNome
  , daCategoria
  , precoAte
  , precoEntre
  , satisfazTodos
  , filtrarAutomoveis
  , automoveisPorCategoria
  , automoveisAtePreco
  , ordenarPorPreco
  , ordenarPorPrecoDesc
  , atualizarTarifa
  , ajustarTarifas
  , ajustarPercentagem
  ) where

import Control.Monad (foldM)
import Data.Char (isDigit, isSpace, isUpper, toLower, toUpper)
import Data.List (isInfixOf, sortBy)
import Data.Ord (comparing)
import Domain (procurarPor, procurarPorCampo)
import Model

data ErroFrota
  = IdInvalido Int
  | CampoVazio String
  | NifInvalido String
  | ClienteDuplicado ClienteId
  | NifDuplicado String
  | MatriculaInvalida String
  | AutomovelDuplicado AutoId
  | MatriculaDuplicada String
  | TarifaInvalida Double
  | AutomovelNaoEncontrado AutoId
  deriving (Show, Eq)

exigir :: Bool -> ErroFrota -> Either ErroFrota ()
exigir cond erro = if cond then Right () else Left erro

vazio :: String -> Bool
vazio = all isSpace

nifValido :: String -> Bool
nifValido s = length s == 9 && all isDigit s

normalizarMatricula :: String -> String
normalizarMatricula = map toUpper

-- formato XX-XX-XX, cada bloco só letras ou só números
matriculaValida :: String -> Bool
matriculaValida m =
  case separar (normalizarMatricula m) of
    [a, b, c] ->
      let blocos = [a, b, c]
      in all blocoOk blocos && any (all isDigit) blocos && any (all isUpper) blocos
    _ -> False
  where
    blocoOk b = length b == 2 && (all isDigit b || all isUpper b)

separar :: String -> [String]
separar s =
  case break (== '-') s of
    (bloco, [])       -> [bloco]
    (bloco, _ : resto) -> bloco : separar resto

validarNovoCliente :: LCliente -> Cliente -> Either ErroFrota Cliente
validarNovoCliente cs c = do
  exigir (clienteId c > 0) (IdInvalido (clienteId c))
  exigir (not (vazio (nome c))) (CampoVazio "nome")
  exigir (nifValido (nif c)) (NifInvalido (nif c))
  exigir (not (any ((== clienteId c) . clienteId) cs)) (ClienteDuplicado (clienteId c))
  exigir (not (any ((== nif c) . nif) cs)) (NifDuplicado (nif c))
  return c

validarNovoAutomovel :: LAutomovel -> Automovel -> Either ErroFrota Automovel
validarNovoAutomovel autos a = do
  exigir (autoId a > 0) (IdInvalido (autoId a))
  exigir (matriculaValida (matricula a)) (MatriculaInvalida (matricula a))
  exigir (not (vazio (marca a))) (CampoVazio "marca")
  exigir (not (vazio (modelo a))) (CampoVazio "modelo")
  exigir (tarifaDia a > 0) (TarifaInvalida (tarifaDia a))
  exigir (not (any ((== autoId a) . autoId) autos)) (AutomovelDuplicado (autoId a))
  exigir (not (any ((== mat) . normalizarMatricula . matricula) autos)) (MatriculaDuplicada (matricula a))
  return a { matricula = mat }
  where
    mat = normalizarMatricula (matricula a)

adicionarCliente :: LCliente -> Cliente -> Either ErroFrota LCliente
adicionarCliente cs c = fmap (\novo -> cs ++ [novo]) (validarNovoCliente cs c)

adicionarClientes :: LCliente -> [Cliente] -> Either ErroFrota LCliente
adicionarClientes = foldM adicionarCliente

adicionarAutomovel :: LAutomovel -> Automovel -> Either ErroFrota LAutomovel
adicionarAutomovel autos a = fmap (\novo -> autos ++ [novo]) (validarNovoAutomovel autos a)

adicionarAutomoveis :: LAutomovel -> [Automovel] -> Either ErroFrota LAutomovel
adicionarAutomoveis = foldM adicionarAutomovel

procurarClientePorNif :: String -> LCliente -> Maybe Cliente
procurarClientePorNif = procurarPorCampo nif

procurarAutomovelPorMatricula :: String -> LAutomovel -> Maybe Automovel
procurarAutomovelPorMatricula m =
  procurarPor ((== normalizarMatricula m) . normalizarMatricula . matricula)

pesquisarClientesPorNome :: String -> LCliente -> LCliente
pesquisarClientesPorNome termo = filter (isInfixOf (minusculas termo) . minusculas . nome)
  where
    minusculas = map toLower

daCategoria :: Categoria -> Automovel -> Bool
daCategoria c = (== c) . categoria

precoAte :: Double -> Automovel -> Bool
precoAte p = (<= p) . tarifaDia

precoEntre :: Double -> Double -> Automovel -> Bool
precoEntre minimo maximo a = tarifaDia a >= minimo && tarifaDia a <= maximo

satisfazTodos :: [a -> Bool] -> a -> Bool
satisfazTodos ps x = all ($ x) ps

-- ex: filtrarAutomoveis [daCategoria SUV, precoAte 80] automoveis
filtrarAutomoveis :: [Automovel -> Bool] -> LAutomovel -> LAutomovel
filtrarAutomoveis = filter . satisfazTodos

automoveisPorCategoria :: Categoria -> LAutomovel -> LAutomovel
automoveisPorCategoria c = filter (daCategoria c)

automoveisAtePreco :: Double -> LAutomovel -> LAutomovel
automoveisAtePreco p = filter (precoAte p)

ordenarPorPreco :: LAutomovel -> LAutomovel
ordenarPorPreco = sortBy (comparing tarifaDia)

ordenarPorPrecoDesc :: LAutomovel -> LAutomovel
ordenarPorPrecoDesc = sortBy (flip (comparing tarifaDia))

atualizarTarifa :: AutoId -> Double -> LAutomovel -> Either ErroFrota LAutomovel
atualizarTarifa aid t autos
  | t <= 0 = Left (TarifaInvalida t)
  | not (any ((== aid) . autoId) autos) = Left (AutomovelNaoEncontrado aid)
  | otherwise = Right (map mudar autos)
  where
    mudar a
      | autoId a == aid = a { tarifaDia = t }
      | otherwise = a

-- ex: ajustarTarifas (daCategoria SUV) (ajustarPercentagem 10) automoveis
ajustarTarifas :: (Automovel -> Bool) -> (Double -> Double) -> LAutomovel -> Either ErroFrota LAutomovel
ajustarTarifas criterio f autos =
  case filter ((<= 0) . tarifaDia) novos of
    (a : _) -> Left (TarifaInvalida (tarifaDia a))
    [] -> Right novos
  where
    novos = map ajustar autos
    ajustar a
      | criterio a = a { tarifaDia = f (tarifaDia a) }
      | otherwise = a

ajustarPercentagem :: Double -> Double -> Double
ajustarPercentagem pct t = arredondar (t * (1 + pct / 100))

arredondar :: Double -> Double
arredondar x = fromIntegral (round (x * 100) :: Integer) / 100