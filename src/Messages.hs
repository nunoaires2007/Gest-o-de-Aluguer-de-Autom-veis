-- | Texto mostrado ao utilizador: uma frase para cada erro e uma linha para cada registo.
module Messages
  ( Mensagem (..)
  , mostrarCliente
  , mostrarAutomovel
  , mostrarAluguer
  , coluna
  , euros
  ) where

import Data.List (intercalate)
import Domain (procurarAutomovel, procurarCliente)
import Fleet (ErroFrota (..))
import Model
import Numeric (showFFloat)
import Parsing (Causa (..), ErroDados (..), ErroParsing (..), escreverData)
import Pricing (custoDoAluguer)
import Validation (ErroAluguer (..))

-- | Erros que se podem explicar ao utilizador.
class Mensagem e where
  mensagem :: e -> String

instance Mensagem ErroFrota where
  mensagem (IdInvalido n)             = "O id " ++ show n ++ " não é válido: tem de ser maior do que zero."
  mensagem (ClienteDuplicado n)       = "Já existe um cliente com o id " ++ show n ++ "."
  mensagem (NifInvalido s)            = "O NIF " ++ aspas s ++ " não é válido: tem de ter 9 algarismos."
  mensagem (NifDuplicado s)           = "Já existe um cliente com o NIF " ++ s ++ "."
  mensagem (AutomovelDuplicado n)     = "Já existe um automóvel com o id " ++ show n ++ "."
  mensagem (MatriculaDuplicada s)     = "Já existe um automóvel com a matrícula " ++ s ++ "."
  mensagem (TarifaInvalida _)         = "A tarifa tem de ser um valor maior do que zero."
  mensagem (AutomovelNaoEncontrado n) = "Não existe nenhum automóvel com o id " ++ show n ++ "."
  mensagem (ClienteNaoEncontrado n)   = "Não existe nenhum cliente com o id " ++ show n ++ "."
  mensagem (ClienteComAlugueres n)    = "O cliente " ++ show n ++ " tem alugueres registados e não pode ser removido."
  mensagem (AutomovelComAlugueres n)  = "O automóvel " ++ show n ++ " tem alugueres registados e não pode ser removido."
  mensagem (CampoInvalido campo)      = "O campo " ++ aspas campo ++ " não pode ficar vazio nem ter \";\"."

instance Mensagem ErroAluguer where
  mensagem (ClienteInexistente n)    = "Não existe nenhum cliente com o id " ++ show n ++ "."
  mensagem (AutomovelInexistente n)  = "Não existe nenhum automóvel com o id " ++ show n ++ "."
  mensagem (AutomovelIndisponivel n) = "O automóvel " ++ show n ++ " já está ocupado nesse período."
  mensagem PeriodoInvalido           = "O período não é válido: a data de fim não pode ser anterior à de início."
  mensagem (AluguerInexistente n)    = "Não existe nenhum aluguer com o id " ++ show n ++ "."
  mensagem (TransicaoInvalida de para) =
    "Um aluguer no estado " ++ show de ++ " não pode passar a " ++ show para ++ "."
  mensagem (AluguerDuplicado n)      = "Já existe um aluguer com o id " ++ show n ++ "."

instance Mensagem ErroParsing where
  mensagem (DataMalFormada s)        = "A data " ++ aspas s ++ " não está no formato AAAA-MM-DD."
  mensagem (DataInexistente s)       = "A data " ++ s ++ " não é aceite: o mês vai de 1 a 12 e o dia de 1 a 30."
  mensagem (NumeroDeCampos esperados encontrados) =
    "A linha devia ter " ++ show esperados ++ " campos, mas tem " ++ show encontrados ++ "."
  mensagem (NumeroInvalido s)        = aspas s ++ " não é um número válido."
  mensagem (CategoriaDesconhecida s) = "A categoria " ++ aspas s ++ " não existe."
  mensagem (EstadoDesconhecido s)    = "O estado " ++ aspas s ++ " não existe."

instance Mensagem Causa where
  mensagem (NaLeitura e) = mensagem e
  mensagem (NaFrota e)   = mensagem e
  mensagem (NoAluguer e) = mensagem e

instance Mensagem ErroDados where
  mensagem (FicheiroEmFalta f)       = "Não foi encontrado o ficheiro " ++ f ++ "."
  mensagem (FicheiroIlegivel f)      =
    "Não foi possível ler o ficheiro " ++ f ++ ": está aberto noutro programa ou não está em UTF-8."
  mensagem (LinhaInvalida f n causa) = "Ficheiro " ++ f ++ ", linha " ++ show n ++ ": " ++ mensagem causa

aspas :: String -> String
aspas s = "\"" ++ s ++ "\""

mostrarCliente :: Cliente -> String
mostrarCliente c = colunas
  [coluna 3 (show (clienteId c)), coluna 20 (nome c), "NIF " ++ nif c, "carta " ++ cartaConducao c]

mostrarAutomovel :: Automovel -> String
mostrarAutomovel a = colunas
  [ coluna 3 (show (autoId a)), coluna 8 (matricula a), coluna 20 (marca a ++ " " ++ modelo a)
  , coluna 9 (show (categoria a)), euros (tarifaDia a) ++ " por dia" ]

-- Precisa dos Dados para mostrar o nome do cliente, o automóvel e o custo em vez dos ids.
mostrarAluguer :: Dados -> Aluguer -> String
mostrarAluguer dados a = colunas
  [ coluna 3 (show (aluguerId a))
  , coluna 20 (maybe "?" nome (procurarCliente (idcliente a) (dadosClientes dados)))
  , coluna 20 (maybe "?" matriculaEModelo (procurarAutomovel (aluguerAuto a) (dadosAutomoveis dados)))
  , escreverData (inicio a) ++ " a " ++ escreverData (fim a)
  , coluna 9 (show (estado a))
  , custo ]
  where
    matriculaEModelo auto = matricula auto ++ " " ++ modelo auto
    custo
      | estado a == Cancelado = "sem custo"
      | otherwise             = maybe "?" euros (custoDoAluguer (dadosAutomoveis dados) a)

colunas :: [String] -> String
colunas = intercalate " | "

-- Completa com espaços até à largura n; um texto maior fica inteiro.
coluna :: Int -> String -> String
coluna n s = s ++ replicate (n - length s) ' '

-- "EUR" e não "€", que não existe na codificação habitual do terminal do Windows.
euros :: Double -> String
euros x = showFFloat (Just 2) x " EUR"
