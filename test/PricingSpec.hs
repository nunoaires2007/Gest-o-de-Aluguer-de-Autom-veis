module PricingSpec
  ( testesPricing
  ) where

import Model
import Pricing
import SampleData
import TestUtils

-- aluguer do Clio (30 por dia) com início a 1 de novembro e a duração pedida, até 29 dias
comDias :: Int -> Aluguer
comDias n = Aluguer 1 1 1 (nov 1) (nov (1 + n)) Reservado

testesPricing :: [Teste]
testesPricing =
  [ ("dias no mesmo mes", diferencaDias (nov 1) (nov 4) == 3)
  , ("dias entre meses", diferencaDias (nov 30) (Data 2026 12 1) == 1)
  , ("dias entre anos", diferencaDias (Data 2026 12 30) (Data 2027 1 1) == 1)
  , ("um ano tem 360 dias", diferencaDias (Data 2026 1 1) (Data 2027 1 1) == 360)
  , ("dias negativos se o fim for antes do inicio", diferencaDias (nov 4) (nov 1) == -3)

  , ("numDias", numDias (comDias 3) == Just 3)
  , ("numDias no proprio dia cobra 1", numDias (comDias 0) == Just 1)
  , ("numDias com fim antes do inicio", numDias (comDias (-1)) == Nothing)

  , ("limites do desconto", map desconto [1, 2, 3, 6, 7, 30] == [0, 0, 0.05, 0.05, 0.10, 0.10])
  , ("custo sem desconto", custoAluguer clio (comDias 2) == Just 60)
  , ("custo com 5%", custoAluguer clio (comDias 3) == Just 85.5)
  , ("custo com 10%", custoAluguer clio (comDias 10) == Just 270)
  , ("custo no proprio dia", custoAluguer clio (comDias 0) == Just 30)
  , ("custo com fim antes do inicio", custoAluguer clio (comDias (-1)) == Nothing)
  ]
