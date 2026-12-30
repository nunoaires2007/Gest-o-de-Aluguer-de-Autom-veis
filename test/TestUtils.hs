-- | O que os vários ficheiros de testes têm em comum.
module TestUtils
  ( Teste
  , correrTestes
  , nov
  , sampleDados
  ) where

import Model
import SampleData

-- Descrição e resultado: True se passou.
type Teste = (String, Bool)

-- Mostra os testes que falharam e quantos passaram. Devolve True se passaram todos.
correrTestes :: String -> [Teste] -> IO Bool
correrTestes modulo testes = do
  let falhados = [descricao | (descricao, ok) <- testes, not ok]
      total    = length testes
  mapM_ (putStrLn . ("FALHOU: " ++)) falhados
  putStrLn (show (total - length falhados) ++ "/" ++ show total ++ " testes de " ++ modulo ++ " passaram")
  return (null falhados)

nov :: Int -> Data
nov = Data 2026 11

sampleDados :: Dados
sampleDados = Dados clientes automoveis alugueres
