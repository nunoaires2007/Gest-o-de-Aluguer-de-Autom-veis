module Validation
  ( ErroAluguer (..)
  , dataValida
  , periodoValido
  , transicaoValida
  , validarNovoAluguer
  , validarAluguerLido
  ) where

import Domain (automovelDisponivel, ocupaAutomovel, procurarAutomovel, procurarCliente)
import Model

data ErroAluguer
  = ClienteInexistente ClienteId
  | AutomovelInexistente AutoId
  | AutomovelIndisponivel AutoId
  | PeriodoInvalido
  | AluguerInexistente AluguerId
  | TransicaoInvalida Estado Estado
  | AluguerDuplicado AluguerId
  deriving (Show, Eq)

-- Convenção 30/360, a mesma de Pricing: todos os meses têm 30 dias.
dataValida :: Data -> Bool
dataValida (Data _ m d) = m >= 1 && m <= 12 && d >= 1 && d <= 30

periodoValido :: Data -> Data -> Bool
periodoValido i f = dataValida i && dataValida f && i <= f

transicaoValida :: Estado -> Estado -> Bool
transicaoValida Reservado Ativo     = True
transicaoValida Reservado Cancelado = True
transicaoValida Ativo     Concluido = True
transicaoValida _         _         = False

validarNovoAluguer :: LCliente -> LAutomovel -> LAluguer -> Aluguer -> Either ErroAluguer Aluguer
validarNovoAluguer cs autos alus a =
  case (procurarCliente (idcliente a) cs, procurarAutomovel (aluguerAuto a) autos) of
    (Nothing, _) -> Left (ClienteInexistente (idcliente a))
    (_, Nothing) -> Left (AutomovelInexistente (aluguerAuto a))
    (Just _, Just auto)
      | not (periodoValido (inicio a) (fim a))                 -> Left PeriodoInvalido
      | not (automovelDisponivel alus (inicio a) (fim a) auto) -> Left (AutomovelIndisponivel (autoId auto))
      | otherwise                                              -> Right a

-- Aluguer lido de um ficheiro: ao contrário de um novo, pode já estar concluído ou cancelado.
-- Nesse caso não ocupa o automóvel, por isso não se comparam as datas com as dos outros.
validarAluguerLido :: LCliente -> LAutomovel -> LAluguer -> Aluguer -> Either ErroAluguer Aluguer
validarAluguerLido cs autos lidos a
  | any ((== aluguerId a) . aluguerId) lidos = Left (AluguerDuplicado (aluguerId a))
  | ocupaAutomovel (aluguerAuto a) a         = validarNovoAluguer cs autos lidos a
  | otherwise                                = validarNovoAluguer cs autos [] a
