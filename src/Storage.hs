-- | Leitura e escrita dos ficheiros. Só IO: a interpretação do texto está em Parsing.
module Storage
  ( carregarDados
  , gravarDados
  , escreverFicheiro
  ) where

import Model
import Parsing
import System.IO
import System.IO.Error (isDoesNotExistError, tryIOError)

-- | Recebe a pasta onde estão os três ficheiros.
carregarDados :: FilePath -> IO (Either ErroDados Dados)
carregarDados pasta = do
  textoClientes   <- lerFicheiro (caminho pasta ficheiroClientes)
  textoAutomoveis <- lerFicheiro (caminho pasta ficheiroAutomoveis)
  textoAlugueres  <- lerFicheiro (caminho pasta ficheiroAlugueres)
  return $ do
    cs    <- textoClientes
    autos <- textoAutomoveis
    alus  <- textoAlugueres
    construirDados cs autos alus

gravarDados :: FilePath -> Dados -> IO ()
gravarDados pasta dados = do
  escreverFicheiro (caminho pasta ficheiroClientes)   (escreverRegistos (dadosClientes dados))
  escreverFicheiro (caminho pasta ficheiroAutomoveis) (escreverRegistos (dadosAutomoveis dados))
  escreverFicheiro (caminho pasta ficheiroAlugueres)  (escreverRegistos (dadosAlugueres dados))

-- A '/' também funciona no Windows.
caminho :: FilePath -> FilePath -> FilePath
caminho pasta ficheiro = pasta ++ "/" ++ ficheiro

lerFicheiro :: FilePath -> IO (Either ErroDados String)
lerFicheiro ficheiro = do
  resultado <- tryIOError (withFile ficheiro ReadMode lerTudo)
  case resultado of
    Right texto -> return (Right texto)
    Left erro
      | isDoesNotExistError erro -> return (Left (FicheiroEmFalta ficheiro))
      | otherwise                -> return (Left (FicheiroIlegivel ficheiro))

-- hGetContents é lazy: o length obriga a ler tudo antes de o ficheiro ser fechado.
-- utf8_bom aceita também os ficheiros guardados com BOM (Excel, Bloco de Notas).
lerTudo :: Handle -> IO String
lerTudo h = do
  hSetEncoding h utf8_bom
  texto <- hGetContents h
  length texto `seq` return texto

escreverFicheiro :: FilePath -> String -> IO ()
escreverFicheiro ficheiro texto =
  withFile ficheiro WriteMode $ \h -> do
    hSetEncoding h utf8
    hPutStr h texto
