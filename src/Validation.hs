module Validation
  ( ErroAluguer (..)
  , dataValida
  , periodoValido
  , transicaoValida
  , validarNovoAluguer
  ) where

import Domain (automovelDisponivel, procurarAutomovel, procurarCliente)
import Model

data ErroAluguer
  = ClienteInexistente ClienteId
  | AutomovelInexistente AutoId
  | AutomovelIndisponivel AutoId
  | PeriodoInvalido
  | AluguerInexistente AluguerId
  | TransicaoInvalida Estado Estado
  deriving (Show, Eq)

dataValida :: Data -> Bool
dataValida (Data _ m d) = m >= 1 && m <= 12 && d >= 1 && d <= 31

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
