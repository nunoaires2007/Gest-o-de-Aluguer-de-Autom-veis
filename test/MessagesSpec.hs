module MessagesSpec
  ( testesMessages
  , correrTestesMessages
  ) where

import Data.List (isInfixOf)
import Fleet
import Input
import Messages
import Model
import Parsing
import SampleData
import Validation

nov :: Int -> Data
nov = Data 2026 11

sampleDados :: Dados
sampleDados = Dados clientes automoveis alugueres

lerCategoria :: String -> Either ErroParsing Categoria
lerCategoria = lerOpcao CategoriaDesconhecida

-- Um erro de cada construtor, já em texto.
todasAsMensagens :: [String]
todasAsMensagens =
  map mensagem
    [ IdInvalido 0, ClienteDuplicado 1, NifInvalido "12", NifDuplicado "123456789", AutomovelDuplicado 1
    , MatriculaDuplicada "AA-11-BB", TarifaInvalida 0, AutomovelNaoEncontrado 9, ClienteNaoEncontrado 9
    , ClienteComAlugueres 1, AutomovelComAlugueres 1, CampoInvalido "nome" ]
  ++ map mensagem
    [ ClienteInexistente 9, AutomovelInexistente 9, AutomovelIndisponivel 3, PeriodoInvalido
    , AluguerInexistente 9, TransicaoInvalida Ativo Cancelado, AluguerDuplicado 1 ]
  ++ map mensagem
    [ DataMalFormada "ontem", DataInexistente "2026-12-31", NumeroDeCampos 4 3, NumeroInvalido "x"
    , CategoriaDesconhecida "9", EstadoDesconhecido "9" ]
  ++ map mensagem
    [ FicheiroEmFalta "data/clientes.csv", FicheiroIlegivel "data/clientes.csv"
    , LinhaInvalida "clientes.csv" 2 (NaLeitura (NumeroDeCampos 4 3)) ]

testesMessages :: [(String, Bool)]
testesMessages =
  [ ("mensagem de ErroFrota", mensagem (NifDuplicado "123456789") == "Já existe um cliente com o NIF 123456789.")
  , ("mensagem de campo invalido",
      mensagem (CampoInvalido "nome") == "O campo \"nome\" não pode ficar vazio nem ter \";\".")
  , ("mensagem de ErroAluguer",
      mensagem (AutomovelIndisponivel 3) == "O automóvel 3 já está ocupado nesse período.")
  , ("mensagem de transicao invalida",
      mensagem (TransicaoInvalida Concluido Cancelado) == "Um aluguer no estado Concluido não pode passar a Cancelado.")
  , ("mensagem de ErroParsing",
      mensagem (NumeroDeCampos 4 3) == "A linha devia ter 4 campos, mas tem 3.")
  , ("mensagem de ErroDados indica ficheiro, linha e causa",
      mensagem (LinhaInvalida "clientes.csv" 3 (NaFrota (NifInvalido "12")))
        == "Ficheiro clientes.csv, linha 3: O NIF \"12\" não é válido: tem de ter 9 algarismos.")
  , ("mensagem de um aluguer lido do ficheiro",
      mensagem (LinhaInvalida "alugueres.csv" 1 (NoAluguer (ClienteInexistente 9)))
        == "Ficheiro alugueres.csv, linha 1: Não existe nenhum cliente com o id 9.")
  , ("todas as mensagens acabam com ponto final", all ((== ".") . take 1 . reverse) todasAsMensagens)

  , ("mostrar cliente", mostrarCliente (Cliente 1 "Ana Silva" "123456789" "L-1")
      == "1   | Ana Silva            | NIF 123456789 | carta L-1")
  , ("mostrar automovel", mostrarAutomovel rav4
      == "3   | EE-33-FF | Toyota RAV4          | SUV       | 70.00 EUR por dia")
  , ("mostrar aluguer com nome, automovel e custo",
      mostrarAluguer sampleDados (Aluguer 2 1 3 (nov 10) (nov 20) Reservado)
        == "2   | Ana Silva            | EE-33-FF RAV4        | 2026-11-10 a 2026-11-20 | Reservado | 630.00 EUR")
  , ("aluguer cancelado sem custo",
      "sem custo" `isInfixOf` mostrarAluguer sampleDados (Aluguer 4 3 1 (nov 8) (nov 9) Cancelado))
  , ("coluna nao corta textos maiores", coluna 3 "abcd" == "abcd")
  , ("euros com duas casas decimais", map euros [85.5, 0, 1234.567] == ["85.50 EUR", "0.00 EUR", "1234.57 EUR"])

  , ("aparar", aparar "  Ana Silva \r" == "Ana Silva")
  , ("aparar so espacos", aparar "   " == "")
  , ("tarifa com virgula", lerTarifa "35,5" == Right 35.5)
  , ("tarifa com ponto", lerTarifa "35.5" == Right 35.5)
  , ("tarifa com letras", lerTarifa "caro" == Left (NumeroInvalido "caro"))
  , ("opcional em branco", opcional lerTarifa "" == Right Nothing)
  , ("opcional com valor", opcional lerTarifa "80" == Right (Just 80))
  , ("opcional invalido", opcional lerTarifa "x" == Left (NumeroInvalido "x"))
  , ("opcao pelo numero", map lerCategoria ["1", "4"] == [Right Economico, Right Luxo])
  , ("opcao que nao existe", map lerCategoria ["0", "5", ""] == map (Left . CategoriaDesconhecida) ["0", "5", ""])
  , ("texto das opcoes",
      textoOpcoes [minBound .. maxBound :: Categoria] == "1 Economico, 2 Familiar, 3 SUV, 4 Luxo")
  ]

correrTestesMessages :: IO Bool
correrTestesMessages = do
  let falhados = [nomeTeste | (nomeTeste, ok) <- testesMessages, not ok]
      total    = length testesMessages
  mapM_ (putStrLn . ("FALHOU: " ++)) falhados
  putStrLn (show (total - length falhados) ++ "/" ++ show total ++ " testes de Messages passaram")
  return (null falhados)
