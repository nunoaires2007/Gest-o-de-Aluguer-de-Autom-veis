module Rentals
  ( proximoId
  , criarAluguer
  , mudarEstado
  , iniciarAluguer
  , cancelarAluguer
  , concluirAluguer
  , procurarAluguer
  , alugueresPorEstado
  , alugueresDoAutomovel
  , alugueresPorEstadoEAutomovel
  , filtrarAlugueres
  ) where

import Domain (procurarPorCampo)
import Model
import Validation (ErroAluguer (..), transicaoValida, validarNovoAluguer)

proximoId :: LAluguer -> AluguerId
proximoId alus = 1 + maximum (0 : map aluguerId alus)

criarAluguer :: LCliente -> LAutomovel -> LAluguer -> ClienteId -> AutoId -> Data -> Data -> Either ErroAluguer LAluguer
criarAluguer cs autos alus cid aid i f =
  case validarNovoAluguer cs autos alus novo of
    Left e  -> Left e
    Right a -> Right (alus ++ [a])
  where
    novo = Aluguer (proximoId alus) cid aid i f Reservado

mudarEstado :: Estado -> AluguerId -> LAluguer -> Either ErroAluguer LAluguer
mudarEstado novo aid alus =
  case procurarAluguer aid alus of
    Nothing -> Left (AluguerInexistente aid)
    Just a
      | transicaoValida (estado a) novo -> Right (map atualizar alus)
      | otherwise                       -> Left (TransicaoInvalida (estado a) novo)
  where
    atualizar x
      | aluguerId x == aid = x { estado = novo }
      | otherwise          = x

iniciarAluguer :: AluguerId -> LAluguer -> Either ErroAluguer LAluguer
iniciarAluguer = mudarEstado Ativo

cancelarAluguer :: AluguerId -> LAluguer -> Either ErroAluguer LAluguer
cancelarAluguer = mudarEstado Cancelado

concluirAluguer :: AluguerId -> LAluguer -> Either ErroAluguer LAluguer
concluirAluguer = mudarEstado Concluido

procurarAluguer :: AluguerId -> LAluguer -> Maybe Aluguer
procurarAluguer = procurarPorCampo aluguerId

alugueresPorEstado :: Estado -> LAluguer -> LAluguer
alugueresPorEstado e = filter ((== e) . estado)

alugueresDoAutomovel :: AutoId -> LAluguer -> LAluguer
alugueresDoAutomovel aid = filter ((== aid) . aluguerAuto)

alugueresPorEstadoEAutomovel :: Estado -> AutoId -> LAluguer -> LAluguer
alugueresPorEstadoEAutomovel e aid = alugueresPorEstado e . alugueresDoAutomovel aid

filtrarAlugueres :: [Aluguer -> Bool] -> LAluguer -> LAluguer
filtrarAlugueres criterios = filter (\a -> all (\criterio -> criterio a) criterios)
