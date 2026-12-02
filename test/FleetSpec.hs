module FleetSpec
  ( testesFleet
  , correrTestesFleet
  ) where

import Domain
import Fleet
import Model
import SampleData

novoCliente, outroCliente :: Cliente
novoCliente  = Cliente 5 "Eva Lopes"    "567891234" "L-100005"
outroCliente = Cliente 6 "Filipe Rocha" "678912345" "L-100006"

novoAuto :: Automovel
novoAuto = Automovel 5 "ab-12-cd" "Fiat" "500" Economico 25

testesFleet :: [(String, Bool)]
testesFleet =
  [ ("procurarCliente existente",
      fmap nome (procurarCliente 2 clientes) == Just "Bruno Costa")
  , ("procurarCliente inexistente",
      procurarCliente 99 clientes == Nothing)
  , ("procurarAutomovel existente",
      fmap modelo (procurarAutomovel 3 automoveis) == Just "RAV4")
  , ("procurarPor em lista vazia",
      procurarPor (const True) ([] :: [Int]) == Nothing)
  , ("procurarPor devolve o primeiro",
      procurarPor even [1, 3, 4, 6 :: Int] == Just 4)
  , ("procurarClientePorNif",
      fmap clienteId (procurarClientePorNif "345678912" clientes) == Just 3)
  , ("procurarAutomovelPorMatricula em minusculas",
      fmap autoId (procurarAutomovelPorMatricula "ee-33-ff" automoveis) == Just 3)

  , ("adicionar cliente valido",
      fmap (map clienteId) (adicionarCliente clientes novoCliente) == Right [1, 2, 3, 4, 5])
  , ("cliente com id 0",
      adicionarCliente clientes (novoCliente { clienteId = 0 }) == Left (IdInvalido 0))
  , ("cliente com nome so com espacos",
      adicionarCliente clientes (novoCliente { nome = "   " }) == Left (CampoVazio "nome"))
  , ("NIF com 8 algarismos",
      adicionarCliente clientes (novoCliente { nif = "12345678" }) == Left (NifInvalido "12345678"))
  , ("NIF com letras",
      adicionarCliente clientes (novoCliente { nif = "12345678A" }) == Left (NifInvalido "12345678A"))
  , ("id de cliente duplicado",
      adicionarCliente clientes (novoCliente { clienteId = 1 }) == Left (ClienteDuplicado 1))
  , ("NIF duplicado",
      adicionarCliente clientes (novoCliente { nif = "123456789" }) == Left (NifDuplicado "123456789"))
  , ("adicionar varios clientes validos",
      fmap (map clienteId) (adicionarClientes clientes [novoCliente, outroCliente]) == Right [1, 2, 3, 4, 5, 6])
  , ("NIF duplicado dentro do mesmo lote",
      adicionarClientes clientes [novoCliente, novoCliente { clienteId = 6 }] == Left (NifDuplicado "567891234"))

  , ("adicionar automovel valido",
      fmap (map autoId) (adicionarAutomovel automoveis novoAuto) == Right [1, 2, 3, 4, 5])
  , ("matricula guardada em maiusculas",
      fmap (fmap matricula . procurarAutomovel 5) (adicionarAutomovel automoveis novoAuto) == Right (Just "AB-12-CD"))
  , ("id de automovel duplicado",
      adicionarAutomovel automoveis (novoAuto { autoId = 2 }) == Left (AutomovelDuplicado 2))
  , ("matricula duplicada (minusculas)",
      adicionarAutomovel automoveis (novoAuto { matricula = "aa-11-bb" }) == Left (MatriculaDuplicada "aa-11-bb"))
  , ("matricula sem algarismos",
      adicionarAutomovel automoveis (novoAuto { matricula = "AA-BB-CC" }) == Left (MatriculaInvalida "AA-BB-CC"))
  , ("matricula sem hifens",
      adicionarAutomovel automoveis (novoAuto { matricula = "AB12CD" }) == Left (MatriculaInvalida "AB12CD"))
  , ("tarifa zero",
      adicionarAutomovel automoveis (novoAuto { tarifaDia = 0 }) == Left (TarifaInvalida 0))
  , ("marca vazia",
      adicionarAutomovel automoveis (novoAuto { marca = "" }) == Left (CampoVazio "marca"))
  , ("formatos de matricula aceites",
      all matriculaValida ["AA-00-AA", "00-AA-00", "00-00-AA", "aa-00-00"])

  , ("nome parcial sem distinguir maiusculas",
      map clienteId (pesquisarClientesPorNome "SILVA" clientes) == [1])
  , ("nome que nao existe",
      null (pesquisarClientesPorNome "Zeferino" clientes))
  , ("texto vazio devolve todos",
      length (pesquisarClientesPorNome "" clientes) == length clientes)

  , ("por categoria",
      map autoId (automoveisPorCategoria SUV automoveis) == [3])
  , ("ate um preco",
      map autoId (automoveisAtePreco 45 automoveis) == [1, 2])
  , ("intervalo de precos",
      map autoId (filtrarAutomoveis [precoEntre 40 100] automoveis) == [2, 3])
  , ("criterios combinados sem resultado",
      null (filtrarAutomoveis [daCategoria Luxo, precoAte 100] automoveis))
  , ("lista de criterios vazia aceita todos",
      filtrarAutomoveis [] automoveis == automoveis)

  , ("ordenar por preco crescente",
      map autoId (ordenarPorPreco (reverse automoveis)) == [1, 2, 3, 4])
  , ("ordenar por preco decrescente",
      map autoId (ordenarPorPrecoDesc automoveis) == [4, 3, 2, 1])
  , ("ordenar lista vazia",
      null (ordenarPorPreco []))

  , ("atualizar tarifa",
      fmap (map tarifaDia) (atualizarTarifa 1 35 automoveis) == Right [35, 45, 70, 120])
  , ("atualizar tarifa de automovel inexistente",
      atualizarTarifa 9 35 automoveis == Left (AutomovelNaoEncontrado 9))
  , ("atualizar para tarifa negativa",
      atualizarTarifa 1 (-5) automoveis == Left (TarifaInvalida (-5)))
  , ("aumentar 10% so nos SUV",
      fmap (map tarifaDia) (ajustarTarifas (daCategoria SUV) (ajustarPercentagem 10) automoveis)
        == Right [30, 45, 77, 120])
  , ("reduzir 100% deixa tarifa a zero",
      ajustarTarifas (const True) (ajustarPercentagem (-100)) automoveis == Left (TarifaInvalida 0))
  ]

correrTestesFleet :: IO Bool
correrTestesFleet = do
  let falhados = [descricao | (descricao, ok) <- testesFleet, not ok]
      total    = length testesFleet
  mapM_ (putStrLn . ("FALHOU: " ++)) falhados
  putStrLn (show (total - length falhados) ++ "/" ++ show total ++ " testes de Fleet passaram")
  return (null falhados)
