module FleetSpec
  ( testesFleet
  , correrTestesFleet
  ) where

import Domain
import Fleet
import Model
import SampleData

novoCliente :: Cliente
novoCliente = Cliente 5 "Eva Lopes" "567891234" "L-100005"

novoAuto :: Automovel
novoAuto = Automovel 5 "AB-12-CD" "Fiat" "500" Economico 25

testesFleet :: [(String, Bool)]
testesFleet =
  [ ("procurarCliente existente", fmap nome (procurarCliente 2 clientes) == Just "Bruno Costa")
  , ("procurarCliente inexistente", procurarCliente 99 clientes == Nothing)
  , ("procurarAutomovel existente", fmap modelo (procurarAutomovel 3 automoveis) == Just "RAV4")
  , ("procurarPor em lista vazia", procurarPor (const True) ([] :: [Int]) == Nothing)
  , ("procurarPor devolve o primeiro", procurarPor even [1, 3, 4, 6 :: Int] == Just 4)

  , ("adicionar cliente valido",
      fmap (map clienteId) (adicionarCliente clientes novoCliente) == Right [1, 2, 3, 4, 5])
  , ("cliente com id 0",
      adicionarCliente clientes (novoCliente { clienteId = 0 }) == Left (IdInvalido 0))
  , ("id de cliente duplicado",
      adicionarCliente clientes (novoCliente { clienteId = 1 }) == Left (ClienteDuplicado 1))
  , ("NIF com 8 algarismos",
      adicionarCliente clientes (novoCliente { nif = "12345678" }) == Left (NifInvalido "12345678"))
  , ("NIF com letras",
      adicionarCliente clientes (novoCliente { nif = "12345678A" }) == Left (NifInvalido "12345678A"))
  , ("NIF duplicado",
      adicionarCliente clientes (novoCliente { nif = "123456789" }) == Left (NifDuplicado "123456789"))

  , ("adicionar automovel valido",
      fmap (map autoId) (adicionarAutomovel automoveis novoAuto) == Right [1, 2, 3, 4, 5])
  , ("id de automovel duplicado",
      adicionarAutomovel automoveis (novoAuto { autoId = 2 }) == Left (AutomovelDuplicado 2))
  , ("matricula duplicada",
      adicionarAutomovel automoveis (novoAuto { matricula = "AA-11-BB" }) == Left (MatriculaDuplicada "AA-11-BB"))
  , ("tarifa zero",
      adicionarAutomovel automoveis (novoAuto { tarifaDia = 0 }) == Left (TarifaInvalida 0))

  , ("nome parcial sem distinguir maiusculas", map clienteId (pesquisarClientesPorNome "SILVA" clientes) == [1])
  , ("nome que nao existe", null (pesquisarClientesPorNome "Zeferino" clientes))

  , ("por categoria", map autoId (filtrarAutomoveis [daCategoria SUV] automoveis) == [3])
  , ("ate um preco", map autoId (filtrarAutomoveis [precoAte 45] automoveis) == [1, 2])
  , ("categoria e preco", map autoId (filtrarAutomoveis [daCategoria SUV, precoAte 80] automoveis) == [3])
  , ("criterios sem resultado", null (filtrarAutomoveis [daCategoria Luxo, precoAte 100] automoveis))
  , ("sem criterios devolve todos", filtrarAutomoveis [] automoveis == automoveis)

  , ("ordenar por preco", map autoId (ordenarPorPreco (reverse automoveis)) == [1, 2, 3, 4])
  , ("ordenar lista vazia", null (ordenarPorPreco []))

  , ("atualizar tarifa",
      fmap (map tarifaDia) (atualizarTarifa 1 35 automoveis) == Right [35, 45, 70, 120])
  , ("atualizar tarifa de automovel inexistente",
      atualizarTarifa 9 35 automoveis == Left (AutomovelNaoEncontrado 9))
  , ("atualizar para tarifa negativa",
      atualizarTarifa 1 (-5) automoveis == Left (TarifaInvalida (-5)))
  , ("atualizar para tarifa infinita",
      atualizarTarifa 1 (1 / 0) automoveis == Left (TarifaInvalida (1 / 0)))

  , ("nome vazio",
      adicionarCliente clientes (novoCliente { nome = "  " }) == Left (CampoInvalido "nome"))
  , ("carta de conducao com ;",
      adicionarCliente clientes (novoCliente { cartaConducao = "L;1" }) == Left (CampoInvalido "carta de condução"))
  , ("matricula vazia",
      adicionarAutomovel automoveis (novoAuto { matricula = "" }) == Left (CampoInvalido "matrícula"))
  , ("modelo com ;",
      adicionarAutomovel automoveis (novoAuto { modelo = "500;C" }) == Left (CampoInvalido "modelo"))

  , ("remover cliente sem alugueres",
      fmap (map clienteId) (removerCliente alugueres 4 clientes) == Right [1, 2, 3])
  , ("remover cliente com alugueres", removerCliente alugueres 1 clientes == Left (ClienteComAlugueres 1))
  , ("remover cliente so com um cancelado", removerCliente alugueres 3 clientes == Left (ClienteComAlugueres 3))
  , ("remover cliente inexistente", removerCliente alugueres 99 clientes == Left (ClienteNaoEncontrado 99))
  , ("remover automovel sem alugueres",
      fmap (map autoId) (removerAutomovel alugueres 4 automoveis) == Right [1, 2, 3])
  , ("remover automovel com alugueres",
      removerAutomovel alugueres 3 automoveis == Left (AutomovelComAlugueres 3))
  , ("remover automovel inexistente",
      removerAutomovel alugueres 99 automoveis == Left (AutomovelNaoEncontrado 99))
  ]

correrTestesFleet :: IO Bool
correrTestesFleet = do
  let falhados = [descricao | (descricao, ok) <- testesFleet, not ok]
      total    = length testesFleet
  mapM_ (putStrLn . ("FALHOU: " ++)) falhados
  putStrLn (show (total - length falhados) ++ "/" ++ show total ++ " testes de Fleet passaram")
  return (null falhados)
