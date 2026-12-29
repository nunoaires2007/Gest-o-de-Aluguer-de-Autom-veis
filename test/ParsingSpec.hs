module ParsingSpec
  ( testesParsing
  , correrTestesParsing
  ) where

import Fleet
import Model
import Parsing
import SampleData
import Validation

nov :: Int -> Data
nov = Data 2026 11

lerCliente :: String -> Either ErroParsing Cliente
lerCliente = lerLinha

lerAutomovel :: String -> Either ErroParsing Automovel
lerAutomovel = lerLinha

lerAluguer :: String -> Either ErroParsing Aluguer
lerAluguer = lerLinha

textoClientes, textoAutomoveis, textoAlugueres :: String
textoClientes   = escreverRegistos clientes
textoAutomoveis = escreverRegistos automoveis
textoAlugueres  = escreverRegistos alugueres

-- alugueres lidos com os clientes e automóveis de SampleData
comAlugueres :: String -> Either ErroDados LAluguer
comAlugueres = fmap dadosAlugueres . construirDados textoClientes textoAutomoveis

testesParsing :: [(String, Bool)]
testesParsing =
  [ ("separar", separar ';' "1;Ana;L-1" == ["1", "Ana", "L-1"])
  , ("separar com campos vazios", separar ';' ";a;" == ["", "a", ""])
  , ("separar texto vazio", separar ';' "" == [""])

  , ("data valida", lerData "2026-11-04" == Right (nov 4))
  , ("data com dia 30", lerData "2026-11-30" == Right (nov 30))
  , ("data com dia 31", lerData "2026-12-31" == Left (DataInexistente "2026-12-31"))
  , ("data com mes 13", lerData "2026-13-01" == Left (DataInexistente "2026-13-01"))
  , ("data noutro formato", lerData "04/11/2026" == Left (DataMalFormada "04/11/2026"))
  , ("data sem zeros", lerData "2026-1-4" == Left (DataMalFormada "2026-1-4"))
  , ("data com letras", lerData "2026-1a-04" == Left (DataMalFormada "2026-1a-04"))
  , ("data vazia", lerData "" == Left (DataMalFormada ""))

  , ("cliente valido",
      lerCliente "1;Ana Silva;123456789;L-100001" == Right (Cliente 1 "Ana Silva" "123456789" "L-100001"))
  , ("campos a menos", lerCliente "1;Ana Silva;123456789" == Left (NumeroDeCampos 4 3))
  , ("campos a mais", lerCliente "1;Ana;Silva;123456789;L-1" == Left (NumeroDeCampos 4 5))
  , ("id com letras", lerCliente "x1;Ana Silva;123456789;L-1" == Left (NumeroInvalido "x1"))
  , ("id que nao cabe num Int",
      lerCliente "99999999999999999999;Ana;123456789;L-1" == Left (NumeroInvalido "99999999999999999999"))
  , ("automovel valido",
      lerAutomovel "5;AB-12-CD;Fiat;500;Economico;25.5" == Right (Automovel 5 "AB-12-CD" "Fiat" "500" Economico 25.5))
  , ("tarifa sem casas decimais", fmap tarifaDia (lerAutomovel "5;AB-12-CD;Fiat;500;Economico;25") == Right 25)
  , ("tarifa com virgula", lerAutomovel "5;AB-12-CD;Fiat;500;Economico;25,5" == Left (NumeroInvalido "25,5"))
  , ("categoria desconhecida",
      lerAutomovel "5;AB-12-CD;Fiat;500;Desportivo;25" == Left (CategoriaDesconhecida "Desportivo"))
  , ("aluguer valido", lerAluguer "1;1;1;2026-11-01;2026-11-04;Concluido" == Right (Aluguer 1 1 1 (nov 1) (nov 4) Concluido))
  , ("aluguer com data errada", lerAluguer "1;1;1;2026-11-01;amanha;Ativo" == Left (DataMalFormada "amanha"))
  , ("estado desconhecido", lerAluguer "1;1;1;2026-11-01;2026-11-04;Perdido" == Left (EstadoDesconhecido "Perdido"))
  , ("escrever aluguer", escreverLinha (Aluguer 1 2 3 (Data 2026 1 5) (nov 4) Ativo) == "1;2;3;2026-01-05;2026-11-04;Ativo")

  , ("ler o que se escreveu devolve o mesmo",
      construirDados textoClientes textoAutomoveis textoAlugueres == Right (Dados clientes automoveis alugueres))
  , ("ficheiros vazios", construirDados "" "" "" == Right (Dados [] [] []))
  , ("fim de linha do Windows", comAlugueres "1;1;1;2026-11-01;2026-11-04;Concluido\r\n" == Right (take 1 alugueres))
  , ("linhas em branco nao mudam a numeracao",
      construirDados "1;Ana;123456789;L-1\n\n2;Rui;12;L-2\n" "" ""
        == Left (LinhaInvalida "clientes.csv" 3 (NaFrota (NifInvalido "12"))))
  , ("erro de leitura indica ficheiro e linha",
      comAlugueres "1;1;1;2026-11-01;2026-11-04;Concluido\n2;1\n"
        == Left (LinhaInvalida "alugueres.csv" 2 (NaLeitura (NumeroDeCampos 6 2))))
  , ("matricula repetida no ficheiro",
      construirDados "" "1;AA-11-BB;Fiat;500;Economico;25\n2;AA-11-BB;Fiat;Panda;Economico;20\n" ""
        == Left (LinhaInvalida "automoveis.csv" 2 (NaFrota (MatriculaDuplicada "AA-11-BB"))))
  , ("tarifa infinita no ficheiro",
      construirDados "" "1;AA-11-BB;Fiat;500;Economico;Infinity\n" ""
        == Left (LinhaInvalida "automoveis.csv" 1 (NaFrota (TarifaInvalida (1 / 0)))))
  , ("aluguer de um cliente inexistente",
      comAlugueres "1;9;1;2026-11-01;2026-11-04;Ativo\n"
        == Left (LinhaInvalida "alugueres.csv" 1 (NoAluguer (ClienteInexistente 9))))
  , ("id de aluguer repetido",
      comAlugueres "1;1;1;2026-11-01;2026-11-04;Ativo\n1;1;2;2026-11-01;2026-11-04;Ativo\n"
        == Left (LinhaInvalida "alugueres.csv" 2 (NoAluguer (AluguerDuplicado 1))))
  , ("reservado sobreposto a um ativo",
      comAlugueres "1;1;1;2026-11-01;2026-11-04;Ativo\n2;2;1;2026-11-03;2026-11-06;Reservado\n"
        == Left (LinhaInvalida "alugueres.csv" 2 (NoAluguer (AutomovelIndisponivel 1))))
  , ("cancelado no periodo de um reservado",
      fmap (map aluguerId) (comAlugueres "1;1;1;2026-11-01;2026-11-04;Reservado\n2;2;1;2026-11-01;2026-11-04;Cancelado\n")
        == Right [1, 2])
  , ("concluido com fim antes do inicio",
      comAlugueres "1;1;1;2026-11-04;2026-11-01;Concluido\n"
        == Left (LinhaInvalida "alugueres.csv" 1 (NoAluguer PeriodoInvalido)))
  ]

correrTestesParsing :: IO Bool
correrTestesParsing = do
  let falhados = [nomeTeste | (nomeTeste, ok) <- testesParsing, not ok]
      total    = length testesParsing
  mapM_ (putStrLn . ("FALHOU: " ++)) falhados
  putStrLn (show (total - length falhados) ++ "/" ++ show total ++ " testes de Parsing passaram")
  return (null falhados)
