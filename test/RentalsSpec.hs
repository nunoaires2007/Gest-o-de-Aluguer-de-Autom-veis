module RentalsSpec
  ( testesRentals
  ) where

import Domain
import Model
import Rentals
import SampleData
import TestUtils
import Validation

criar :: ClienteId -> AutoId -> Data -> Data -> Either ErroAluguer LAluguer
criar = criarAluguer clientes automoveis alugueres

ids :: Either ErroAluguer LAluguer -> Either ErroAluguer [AluguerId]
ids = fmap (map aluguerId)

estadoDe :: AluguerId -> Either ErroAluguer LAluguer -> Either ErroAluguer (Maybe Estado)
estadoDe aid = fmap (fmap estado . procurarAluguer aid)

-- alugueres de SampleData com mais um aluguer do BMW só no dia 15
comDia15 :: LAluguer
comDia15 = alugueres ++ [Aluguer 5 4 4 (nov 15) (nov 15) Reservado]

testesRentals :: [Teste]
testesRentals =
  [ ("criar aluguer valido", ids (criar 4 4 (nov 1) (nov 5)) == Right [1, 2, 3, 4, 5])
  , ("novo aluguer fica Reservado", estadoDe 5 (criar 4 4 (nov 1) (nov 5)) == Right (Just Reservado))
  , ("proximoId com lista vazia", proximoId [] == 1)
  , ("proximoId", proximoId alugueres == 5)
  , ("cliente inexistente", criar 9 4 (nov 1) (nov 5) == Left (ClienteInexistente 9))
  , ("automovel inexistente", criar 1 9 (nov 1) (nov 5) == Left (AutomovelInexistente 9))
  , ("cliente e automovel inexistentes", criar 9 9 (nov 1) (nov 5) == Left (ClienteInexistente 9))
  , ("fim antes do inicio", criar 1 4 (nov 10) (nov 5) == Left PeriodoInvalido)
  , ("mes 13", criar 1 4 (Data 2026 13 1) (Data 2026 13 3) == Left PeriodoInvalido)
  , ("dia 31 recusado", criar 1 4 (Data 2026 12 31) (Data 2027 1 2) == Left PeriodoInvalido)
  , ("dia 30 aceite", ids (criar 1 4 (Data 2026 12 30) (Data 2027 1 2)) == Right [1, 2, 3, 4, 5])
  , ("sobrepoe um reservado", criar 4 3 (nov 15) (nov 18) == Left (AutomovelIndisponivel 3))
  , ("sobrepoe um ativo", criar 4 2 (nov 1) (nov 6) == Left (AutomovelIndisponivel 2))
  , ("comeca quando o outro acaba", ids (criar 4 3 (nov 20) (nov 22)) == Right [1, 2, 3, 4, 5])
  , ("acaba quando o outro comeca", ids (criar 4 3 (nov 5) (nov 10)) == Right [1, 2, 3, 4, 5])
  , ("concluido nao bloqueia", ids (criar 4 1 (nov 2) (nov 3)) == Right [1, 2, 3, 4, 5])
  , ("cancelado nao bloqueia", ids (criar 4 1 (nov 8) (nov 9)) == Right [1, 2, 3, 4, 5])
  , ("aluguer no mesmo dia bloqueia esse dia",
      criarAluguer clientes automoveis comDia15 1 4 (nov 15) (nov 15) == Left (AutomovelIndisponivel 4))
  , ("aluguer no mesmo dia nao bloqueia o dia seguinte",
      ids (criarAluguer clientes automoveis comDia15 1 4 (nov 16) (nov 17)) == Right [1, 2, 3, 4, 5, 6])
  , ("automovelDisponivel com aluguer no mesmo dia",
      not (automovelDisponivel comDia15 (nov 15) (nov 16) serie5))
  , ("disponiveis com fim antes do inicio", null (disponiveis automoveis alugueres (nov 15) (nov 10)))
  , ("disponiveis no proprio dia", map autoId (disponiveis automoveis alugueres (nov 15) (nov 15)) == [1, 2, 4])
  , ("disponiveis de 6 a 8", map autoId (disponiveis automoveis alugueres (nov 6) (nov 8)) == [1, 3, 4])
  , ("dia seguinte no fim do mes", diaSeguinte (Data 2026 11 30) == Data 2026 12 1)
  , ("dia seguinte no fim do ano", diaSeguinte (Data 2026 12 30) == Data 2027 1 1)
  , ("iniciar reservado", estadoDe 2 (iniciarAluguer 2 alugueres) == Right (Just Ativo))
  , ("iniciar ativo", iniciarAluguer 3 alugueres == Left (TransicaoInvalida Ativo Ativo))
  , ("concluir ativo", estadoDe 3 (concluirAluguer 3 alugueres) == Right (Just Concluido))
  , ("concluir reservado", concluirAluguer 2 alugueres == Left (TransicaoInvalida Reservado Concluido))
  , ("cancelar reservado", estadoDe 2 (cancelarAluguer 2 alugueres) == Right (Just Cancelado))
  , ("cancelar concluido", cancelarAluguer 1 alugueres == Left (TransicaoInvalida Concluido Cancelado))
  , ("cancelar cancelado", cancelarAluguer 4 alugueres == Left (TransicaoInvalida Cancelado Cancelado))
  , ("aluguer inexistente", iniciarAluguer 99 alugueres == Left (AluguerInexistente 99))
  , ("mudar estado nao mexe nos outros",
      fmap (filter ((/= 2) . aluguerId)) (iniciarAluguer 2 alugueres) == Right (filter ((/= 2) . aluguerId) alugueres))
  , ("cancelar liberta o carro",
      fmap (\alus -> automovelDisponivel alus (nov 15) (nov 18) rav4) (cancelarAluguer 2 alugueres) == Right True)
  , ("transicoes validas",
      [(de, para) | de <- [minBound ..], para <- [minBound ..], transicaoValida de para]
        == [(Reservado, Ativo), (Reservado, Cancelado), (Ativo, Concluido)])
  , ("procurar aluguer", fmap idcliente (procurarAluguer 3 alugueres) == Just 2)
  , ("procurar aluguer inexistente", procurarAluguer 99 alugueres == Nothing)
  , ("por estado Cancelado", map aluguerId (alugueresPorEstado Cancelado alugueres) == [4])
  , ("por estado Ativo", map aluguerId (alugueresPorEstado Ativo alugueres) == [3])
  , ("do automovel 1", map aluguerId (alugueresDoAutomovel 1 alugueres) == [1, 4])
  , ("do automovel sem alugueres", null (alugueresDoAutomovel 4 alugueres))
  , ("por estado e automovel", map aluguerId (alugueresPorEstadoEAutomovel Concluido 1 alugueres) == [1])
  , ("por estado e automovel sem resultado", null (alugueresPorEstadoEAutomovel Ativo 1 alugueres))
  , ("filtrar sem criterios", filtrarAlugueres [] alugueres == alugueres)
  , ("filtrar por cliente e nao cancelados",
      map aluguerId (filtrarAlugueres [(== 1) . idcliente, (/= Cancelado) . estado] alugueres) == [1, 2])

  , ("alugueres de um cliente", map aluguerId (alugueresDoCliente 1 alugueres) == [1, 2])
  , ("alugueres de um cliente que nao tem nenhum", null (alugueresDoCliente 4 alugueres))
  , ("alugueres de um cliente em lista vazia", null (alugueresDoCliente 1 []))
  , ("periodos que se cruzam", sobrepoe (nov 1, nov 5) (nov 4, nov 8))
  , ("periodo dentro de outro", sobrepoe (nov 1, nov 10) (nov 4, nov 5))
  , ("periodos seguidos nao se cruzam", not (sobrepoe (nov 1, nov 5) (nov 5, nov 8)))

  , ("filtrarPor com varios criterios", filtrarPor [even, (> 2)] [1, 2, 3, 4, 6 :: Int] == [4, 6])
  , ("filtrarPor sem criterios", filtrarPor [] [1, 2, 3 :: Int] == [1, 2, 3])
  , ("criterio com valor", filtrarPor (criterio (<) (Just 2)) [1, 2, 3 :: Int] == [3])
  , ("criterio sem valor", filtrarPor (criterio (<) Nothing) [1, 2, 3 :: Int] == [1, 2, 3])
  , ("proximoIdPor para clientes", proximoIdPor clienteId clientes == 5)
  , ("proximoIdPor com lista vazia", proximoIdPor autoId [] == 1)
  , ("proximoIdPor nao reutiliza um id do meio", proximoIdPor id [1, 7, 3] == 8)
  ]
