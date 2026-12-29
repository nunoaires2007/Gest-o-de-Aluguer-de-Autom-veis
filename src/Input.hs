-- | Converte o que o utilizador escreve no menu. Usa os mesmos erros da leitura dos ficheiros.
module Input
  ( aparar
  , opcional
  , lerTarifa
  , numerar
  , lerOpcao
  , textoOpcoes
  ) where

import Data.Char (isSpace)
import Data.List (dropWhileEnd, intercalate)
import Parsing (ErroParsing, lerDecimal)

-- | Tira os espaços do início e do fim.
aparar :: String -> String
aparar = dropWhileEnd isSpace . dropWhile isSpace

-- | Resposta que pode ficar em branco: nesse caso não há valor.
opcional :: (String -> Either e a) -> String -> Either e (Maybe a)
opcional _ ""  = Right Nothing
opcional ler s = fmap Just (ler s)

-- | Aceita vírgula ou ponto: "35,5" ou "35.5".
lerTarifa :: String -> Either ErroParsing Double
lerTarifa = lerDecimal . map virgulaParaPonto
  where
    virgulaParaPonto ',' = '.'
    virgulaParaPonto c   = c

-- | Dá um número a cada elemento, a partir de "1".
numerar :: [a] -> [(String, a)]
numerar = zip (map show [1 :: Int ..])

-- | Escolha de um valor do tipo pelo seu número. Recebe o erro a dar se o número não existir.
lerOpcao :: (Enum a, Bounded a) => (String -> ErroParsing) -> String -> Either ErroParsing a
lerOpcao erro s =
  case lookup s (numerar [minBound .. maxBound]) of
    Just v  -> Right v
    Nothing -> Left (erro s)

-- | Ex.: "1 Economico, 2 Familiar, 3 SUV, 4 Luxo".
textoOpcoes :: Show a => [a] -> String
textoOpcoes = intercalate ", " . map (\(n, v) -> n ++ " " ++ show v) . numerar
