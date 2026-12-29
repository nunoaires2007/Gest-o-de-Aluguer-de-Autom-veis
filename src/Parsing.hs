module Parsing
  ( ErroParsing (..)
  , Causa (..)
  , ErroDados (..)
  , Registo (..)
  , separar
  , lerInteiro
  , lerDecimal
  , lerData
  , escreverData
  , ficheiroClientes
  , ficheiroAutomoveis
  , ficheiroAlugueres
  , construirDados
  , escreverRegistos
  ) where

import Control.Monad (foldM)
import Data.Char (isDigit, isSpace)
import Data.List (intercalate)
import Domain (procurarPorCampo)
import Fleet (ErroFrota, adicionarAutomovel, adicionarCliente)
import Model
import Text.Read (readMaybe)
import Validation (ErroAluguer, dataValida, validarAluguerLido)

data ErroParsing
  = DataMalFormada String
  | DataInexistente String
  | NumeroDeCampos Int Int            -- esperados, encontrados
  | NumeroInvalido String
  | CategoriaDesconhecida String
  | EstadoDesconhecido String
  deriving (Show, Eq)

data Causa
  = NaLeitura ErroParsing
  | NaFrota ErroFrota
  | NoAluguer ErroAluguer
  deriving (Show, Eq)

data ErroDados
  = FicheiroEmFalta FilePath
  | FicheiroIlegivel FilePath         -- existe, mas não se consegue ler (ex.: não está em UTF-8)
  | LinhaInvalida FilePath Int Causa
  deriving (Show, Eq)

ficheiroClientes, ficheiroAutomoveis, ficheiroAlugueres :: FilePath
ficheiroClientes   = "clientes.csv"
ficheiroAutomoveis = "automoveis.csv"
ficheiroAlugueres  = "alugueres.csv"

-- ex: separar ';' "1;Ana;" == ["1", "Ana", ""]
separar :: Char -> String -> [String]
separar sep texto =
  case break (== sep) texto of
    (campo, [])        -> [campo]
    (campo, _ : resto) -> campo : separar sep resto

-- Só algarismos, no máximo 9: com mais, o número podia não caber num Int de 32 bits.
lerInteiro :: String -> Either ErroParsing Int
lerInteiro s =
  case readMaybe s of
    Just n | all isDigit s && length s <= 9 -> Right n
    _                                       -> Left (NumeroInvalido s)

lerDecimal :: String -> Either ErroParsing Double
lerDecimal s =
  case readMaybe s of
    Just x  -> Right x
    Nothing -> Left (NumeroInvalido s)

-- Formato AAAA-MM-DD.
lerData :: String -> Either ErroParsing Data
lerData s =
  case separar '-' s of
    [a, m, d] | map length [a, m, d] == [4, 2, 2] ->
      case mapM lerInteiro [a, m, d] of
        Right [a', m', d']
          | dataValida (Data a' m' d') -> Right (Data a' m' d')
          | otherwise                  -> Left (DataInexistente s)
        _                              -> Left (DataMalFormada s)
    _ -> Left (DataMalFormada s)

escreverData :: Data -> String
escreverData (Data a m d) = intercalate "-" [comZeros 4 a, comZeros 2 m, comZeros 2 d]
  where
    comZeros n x = replicate (n - length (show x)) '0' ++ show x

-- Procura, entre todos os valores do tipo, o que se escreve como o texto.
lerValor :: (Show a, Enum a, Bounded a) => (String -> ErroParsing) -> String -> Either ErroParsing a
lerValor erro s =
  case procurarPorCampo show s [minBound .. maxBound] of
    Just v  -> Right v
    Nothing -> Left (erro s)

-- | Tipos que se guardam numa linha de um ficheiro, com os campos separados por ';'.
class Registo a where
  lerLinha      :: String -> Either ErroParsing a
  escreverLinha :: a -> String

instance Registo Cliente where
  lerLinha linha =
    case separar ';' linha of
      [i, n, contribuinte, carta] -> do
        cid <- lerInteiro i
        Right (Cliente cid n contribuinte carta)
      campos -> Left (NumeroDeCampos 4 (length campos))

  escreverLinha c = intercalate ";" [show (clienteId c), nome c, nif c, cartaConducao c]

instance Registo Automovel where
  lerLinha linha =
    case separar ';' linha of
      [i, mat, mar, modl, cat, tar] -> do
        aid    <- lerInteiro i
        categ  <- lerValor CategoriaDesconhecida cat
        tarifa <- lerDecimal tar
        Right (Automovel aid mat mar modl categ tarifa)
      campos -> Left (NumeroDeCampos 6 (length campos))

  escreverLinha a = intercalate ";"
    [show (autoId a), matricula a, marca a, modelo a, show (categoria a), show (tarifaDia a)]

instance Registo Aluguer where
  lerLinha linha =
    case separar ';' linha of
      [i, c, a, dataInicio, dataFim, e] -> do
        lid <- lerInteiro i
        cid <- lerInteiro c
        aid <- lerInteiro a
        ini <- lerData dataInicio
        f   <- lerData dataFim
        est <- lerValor EstadoDesconhecido e
        Right (Aluguer lid cid aid ini f est)
      campos -> Left (NumeroDeCampos 6 (length campos))

  escreverLinha a = intercalate ";"
    [ show (aluguerId a), show (idcliente a), show (aluguerAuto a)
    , escreverData (inicio a), escreverData (fim a), show (estado a) ]

escreverRegistos :: Registo a => [a] -> String
escreverRegistos = unlines . map escreverLinha

-- Aplica uma função ao erro e deixa o resultado como está.
comErro :: (e -> f) -> Either e a -> Either f a
comErro f = either (Left . f) Right

-- Linhas com o seu número, sem as que estão em branco. O '\r' vem dos ficheiros criados no Windows.
linhasNumeradas :: String -> [(Int, String)]
linhasNumeradas = filter (not . all isSpace . snd) . zip [1 ..] . lines . filter (/= '\r')

-- Lê os registos de um ficheiro. A função recebida valida cada um com os já lidos e junta-o à lista.
-- O foldM é um foldl que pára no primeiro Left.
lerRegistos :: Registo a => FilePath -> ([a] -> a -> Either Causa [a]) -> String -> Either ErroDados [a]
lerRegistos ficheiro adicionar = foldM juntar [] . linhasNumeradas
  where
    juntar lidos (n, linha) = comErro (LinhaInvalida ficheiro n) $ do
      registo <- comErro NaLeitura (lerLinha linha)
      adicionar lidos registo

-- | Recebe o texto dos três ficheiros (clientes, automóveis, alugueres) e pára no primeiro erro.
construirDados :: String -> String -> String -> Either ErroDados Dados
construirDados textoClientes textoAutomoveis textoAlugueres = do
  cs    <- lerRegistos ficheiroClientes (\lidos c -> comErro NaFrota (adicionarCliente lidos c)) textoClientes
  autos <- lerRegistos ficheiroAutomoveis (\lidos a -> comErro NaFrota (adicionarAutomovel lidos a)) textoAutomoveis
  alus  <- lerRegistos ficheiroAlugueres (adicionarAluguer cs autos) textoAlugueres
  Right (Dados cs autos alus)
  where
    adicionarAluguer cs autos lidos a = do
      valido <- comErro NoAluguer (validarAluguerLido cs autos lidos a)
      Right (lidos ++ [valido])
