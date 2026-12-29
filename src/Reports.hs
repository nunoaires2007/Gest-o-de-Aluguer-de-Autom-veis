-- | PROVISÓRIO: só para o menu compilar. Substituir pelo Reports.hs do Elemento 3 (Nuno Aires).
module Reports
  ( relatorioFinanceiro
  , relatorioReceitas
  , relatorioRankings
  , historicoCliente
  ) where

import Domain (procurarCliente)
import Model

porFazer :: String
porFazer = "Relatório por fazer.\n"

relatorioFinanceiro, relatorioReceitas, relatorioRankings :: Dados -> String
relatorioFinanceiro _ = porFazer
relatorioReceitas _   = porFazer
relatorioRankings _   = porFazer

-- Nothing se o cliente não existir.
historicoCliente :: ClienteId -> Dados -> Maybe String
historicoCliente cid dados = fmap (const porFazer) (procurarCliente cid (dadosClientes dados))
