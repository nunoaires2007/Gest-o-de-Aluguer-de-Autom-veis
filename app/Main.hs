-- | Menu de texto. Só pede, mostra e chama as funções puras de src/.
module Main (main) where

import Data.Char (toUpper)
import Domain
import Fleet
import Input
import Messages
import Model
import Parsing
import Rentals
import Reports
import Storage
import System.IO
import System.IO.Error (catchIOError, isEOFError, tryIOError)
import Validation

-- Uma opção do menu recebe o estado atual e devolve o seguinte (o mesmo, se nada mudou).
type Acao = Dados -> IO Dados

pasta :: FilePath
pasta = "data"

main :: IO ()
main = do
  prepararTerminal
  resultado <- carregarDados pasta
  case resultado of
    Right dados -> menu dados `catchIOError` terminar
    Left erro   -> do
      putStrLn ("Erro: " ++ mensagem erro)
      putStrLn "O programa não abre com os ficheiros assim, para não gravar por cima deles."
      putStrLn "Corra-o na pasta raiz do projeto e corrija o ficheiro indicado."

-- Usa a codificação do terminal. Com //TRANSLIT, um caráter que ela não tenha aparece como "?";
-- sem isso, um acento ou um "€" podia terminar o programa no Windows.
prepararTerminal :: IO ()
prepararTerminal = do
  codificacao <- mkTextEncoding (show localeEncoding ++ "//TRANSLIT")
  hSetEncoding stdin codificacao
  hSetEncoding stdout codificacao
  hSetBuffering stdout NoBuffering

-- Ctrl+Z (Windows) ou Ctrl+D fecham a entrada: sai sem erro, porque cada alteração já foi gravada.
terminar :: IOError -> IO ()
terminar erro
  | isEOFError erro = putStrLn "\nAté à próxima."
  | otherwise       = ioError erro

-- MENUS

menu :: Dados -> IO ()
menu dados = do
  _ <- correrMenu "Gestão de Aluguer de Automóveis" "Sair"
    [ ("Clientes",   menuClientes)
    , ("Automóveis", menuAutomoveis)
    , ("Alugueres",  menuAlugueres)
    , ("Relatórios", menuRelatorios)
    ] dados
  putStrLn "Até à próxima."

menuClientes :: Acao
menuClientes = correrMenu "Clientes" "Voltar"
  [ ("Registar",           registarCliente)
  , ("Pesquisar por nome", pesquisarCliente)
  , ("Remover",            apagarCliente)
  ]

menuAutomoveis :: Acao
menuAutomoveis = correrMenu "Automóveis" "Voltar"
  [ ("Registar",                      registarAutomovel)
  , ("Filtrar por categoria e preço", filtrarPorCategoriaEPreco)
  , ("Listar por ordem de preço",     listarPorPreco)
  , ("Mudar a tarifa",                mudarTarifa)
  , ("Remover",                       apagarAutomovel)
  ]

menuAlugueres :: Acao
menuAlugueres = correrMenu "Alugueres" "Voltar"
  [ ("Criar",                               novoAluguer)
  , ("Iniciar",                             mudarAluguer iniciarAluguer)
  , ("Concluir",                            mudarAluguer concluirAluguer)
  , ("Cancelar",                            mudarAluguer cancelarAluguer)
  , ("Listar todos",                        listarAlugueres id)
  , ("Listar por cliente",                  alugueresPorId "Id do cliente: " alugueresDoCliente)
  , ("Listar por automóvel",                alugueresPorId "Id do automóvel: " alugueresDoAutomovel)
  , ("Listar por estado",                   listarPorEstado)
  , ("Automóveis disponíveis num período",  verDisponiveis)
  ]

menuRelatorios :: Acao
menuRelatorios = correrMenu "Relatórios" "Voltar"
  [ ("Resumo financeiro",                   relatorio "relatorio_financeiro.txt" relatorioFinanceiro)
  , ("Receitas por automóvel e categoria",  relatorio "relatorio_receitas.txt" relatorioReceitas)
  , ("Rankings",                            relatorio "relatorio_rankings.txt" relatorioRankings)
  , ("Ocupação dos automóveis num período", ocupacao)
  , ("Histórico de um cliente",             historico)
  ]

-- Um menu é uma lista de pares (texto, ação). Corre a ação escolhida e volta a chamar-se com o estado novo.
correrMenu :: String -> String -> [(String, Acao)] -> Acao
correrMenu titulo saida opcoes dados = do
  putStrLn ("\n== " ++ titulo ++ " ==")
  mapM_ (\(n, (texto, _)) -> putStrLn (n ++ ". " ++ texto)) (numerar opcoes)
  putStrLn ("0. " ++ saida)
  resposta <- perguntar "Opção: "
  case (resposta, lookup resposta (numerar opcoes)) of
    ("0", _)            -> return dados
    (_, Just (_, acao)) -> acao dados >>= correrMenu titulo saida opcoes
    (_, Nothing)        -> do
      putStrLn "Essa opção não existe."
      correrMenu titulo saida opcoes dados

-- CLIENTES

registarCliente :: Acao
registarCliente dados = do
  oNome <- perguntar "Nome: "
  oNif  <- perguntar "NIF: "
  carta <- perguntar "Carta de condução: "
  let cs  = dadosClientes dados
      cid = proximoIdPor clienteId cs
  alterar (verCliente cid) (fmap (comClientes dados) (adicionarCliente cs (Cliente cid oNome oNif carta))) dados

pesquisarCliente :: Acao
pesquisarCliente dados = do
  texto <- perguntar "Nome ou parte do nome (Enter para todos): "
  listar mostrarCliente (pesquisarClientesPorNome texto (dadosClientes dados)) dados

apagarCliente :: Acao
apagarCliente dados =
  pedir dados "Id do cliente: " lerInteiro $ \cid ->
    alterar (const (verCliente cid dados))
      (fmap (comClientes dados) (removerCliente (dadosAlugueres dados) cid (dadosClientes dados))) dados

-- AUTOMÓVEIS

-- A matrícula passa a maiúsculas para "aa-11-bb" e "AA-11-BB" serem a mesma.
registarAutomovel :: Acao
registarAutomovel dados = do
  aMatricula <- perguntar "Matrícula: "
  aMarca     <- perguntar "Marca: "
  oModelo    <- perguntar "Modelo: "
  pedir dados ("Categoria (" ++ categorias ++ "): ") (lerOpcao CategoriaDesconhecida) $ \cat ->
    pedir dados "Tarifa por dia: " lerTarifa $ \tarifa -> do
      let autos = dadosAutomoveis dados
          aid   = proximoIdPor autoId autos
          novo  = Automovel aid (map toUpper aMatricula) aMarca oModelo cat tarifa
      alterar (verAutomovel aid) (fmap (comAutomoveis dados) (adicionarAutomovel autos novo)) dados

filtrarPorCategoriaEPreco :: Acao
filtrarPorCategoriaEPreco dados =
  pedirCategoria dados $ \cat ->
    pedir dados "Preço máximo por dia (Enter para qualquer um): " (opcional lerTarifa) $ \preco ->
      listar mostrarAutomovel
        (filtrarAutomoveis (criterio daCategoria cat ++ criterio precoAte preco) (dadosAutomoveis dados)) dados

listarPorPreco :: Acao
listarPorPreco dados = listar mostrarAutomovel (ordenarPorPreco (dadosAutomoveis dados)) dados

mudarTarifa :: Acao
mudarTarifa dados =
  pedir dados "Id do automóvel: " lerInteiro $ \aid ->
    pedir dados "Nova tarifa por dia: " lerTarifa $ \tarifa ->
      alterar (verAutomovel aid)
        (fmap (comAutomoveis dados) (atualizarTarifa aid tarifa (dadosAutomoveis dados))) dados

apagarAutomovel :: Acao
apagarAutomovel dados =
  pedir dados "Id do automóvel: " lerInteiro $ \aid ->
    alterar (const (verAutomovel aid dados))
      (fmap (comAutomoveis dados) (removerAutomovel (dadosAlugueres dados) aid (dadosAutomoveis dados))) dados

-- ALUGUERES

novoAluguer :: Acao
novoAluguer dados = do
  _ <- pesquisarCliente dados
  pedir dados "Id do cliente: " lerInteiro $ \cid ->
    pedirPeriodo dados $ \i f ->
      case disponiveis autos alus i f of
        []     -> putStrLn "Não há automóveis disponíveis nesse período." >> return dados
        livres -> do
          putStrLn "Automóveis disponíveis nesse período:"
          _ <- listar mostrarAutomovel livres dados
          pedir dados "Id do automóvel: " lerInteiro $ \aid ->
            alterar (verAluguer (proximoId alus))
              (fmap (comAlugueres dados) (criarAluguer (dadosClientes dados) autos alus cid aid i f)) dados
  where
    autos = dadosAutomoveis dados
    alus  = dadosAlugueres dados

-- Recebe a função que muda o estado: iniciarAluguer, concluirAluguer ou cancelarAluguer.
mudarAluguer :: (AluguerId -> LAluguer -> Either ErroAluguer LAluguer) -> Acao
mudarAluguer mudar dados =
  pedir dados "Id do aluguer: " lerInteiro $ \aid ->
    alterar (verAluguer aid) (fmap (comAlugueres dados) (mudar aid (dadosAlugueres dados))) dados

listarAlugueres :: (LAluguer -> LAluguer) -> Acao
listarAlugueres filtro dados = listar (mostrarAluguer dados) (filtro (dadosAlugueres dados)) dados

alugueresPorId :: String -> (Int -> LAluguer -> LAluguer) -> Acao
alugueresPorId texto filtro dados =
  pedir dados texto lerInteiro $ \n -> listarAlugueres (filtro n) dados

listarPorEstado :: Acao
listarPorEstado dados =
  pedir dados ("Estado (" ++ textoOpcoes [minBound .. maxBound :: Estado] ++ "): ") (lerOpcao EstadoDesconhecido) $ \e ->
    listarAlugueres (alugueresPorEstado e) dados

verDisponiveis :: Acao
verDisponiveis dados =
  pedirPeriodo dados $ \i f ->
    pedirCategoria dados $ \cat ->
      listar mostrarAutomovel
        (filtrarAutomoveis (criterio daCategoria cat) (disponiveis (dadosAutomoveis dados) (dadosAlugueres dados) i f))
        dados

-- RELATÓRIOS

relatorio :: FilePath -> (Dados -> String) -> Acao
relatorio ficheiro gerar dados = apresentar ficheiro (gerar dados) dados

ocupacao :: Acao
ocupacao dados =
  pedirPeriodo dados $ \i f -> relatorio "relatorio_ocupacao.txt" (relatorioOcupacao i f) dados

historico :: Acao
historico dados =
  pedir dados "Id do cliente: " lerInteiro $ \cid ->
    case historicoCliente cid dados of
      Nothing    -> recusar (ClienteNaoEncontrado cid) dados
      Just texto -> apresentar ("relatorio_cliente_" ++ show cid ++ ".txt") texto dados

-- Mostra o relatório no ecrã e, se o utilizador quiser, grava-o em ficheiro.
apresentar :: FilePath -> String -> Acao
apresentar ficheiro texto dados = do
  putStrLn ("\n" ++ texto)
  sim <- confirmar ("Gravar em " ++ ficheiro ++ "?")
  if sim then gravar else return dados
  where
    gravar = do
      resultado <- tryIOError (escreverFicheiro ficheiro texto)
      case resultado of
        Right () -> putStrLn "Gravado."
        Left _   -> putStrLn ("Não foi possível gravar " ++ ficheiro ++ ".")
      return dados

-- PERGUNTAS

perguntar :: String -> IO String
perguntar texto = do
  putStr texto
  fmap aparar getLine

confirmar :: String -> IO Bool
confirmar texto = do
  resposta <- perguntar (texto ++ " (s/n) ")
  return (map toUpper resposta `elem` ["S", "SIM"])

-- Pergunta e converte a resposta. O último argumento é a função que continua com o valor convertido;
-- se a resposta não for válida, mostra o erro e devolve o estado sem alterações.
pedir :: Dados -> String -> (String -> Either ErroParsing a) -> (a -> IO Dados) -> IO Dados
pedir dados texto ler continuar = do
  resposta <- perguntar texto
  case ler resposta of
    Left erro   -> recusar erro dados
    Right valor -> continuar valor

pedirPeriodo :: Dados -> (Data -> Data -> IO Dados) -> IO Dados
pedirPeriodo dados continuar =
  pedir dados "Data de início (AAAA-MM-DD): " lerData $ \i ->
    pedir dados "Data de fim (AAAA-MM-DD): " lerData $ \f ->
      if periodoValido i f then continuar i f else recusar PeriodoInvalido dados

pedirCategoria :: Dados -> (Maybe Categoria -> IO Dados) -> IO Dados
pedirCategoria dados =
  pedir dados ("Categoria (" ++ categorias ++ ", Enter para todas): ") (opcional (lerOpcao CategoriaDesconhecida))

categorias :: String
categorias = textoOpcoes [minBound .. maxBound :: Categoria]

-- RESULTADOS

listar :: (a -> String) -> [a] -> Acao
listar _ [] dados = putStrLn "Sem resultados." >> return dados
listar mostrar xs dados = mapM_ (putStrLn . mostrar) xs >> return dados

recusar :: Mensagem e => e -> Acao
recusar erro dados = putStrLn ("Erro: " ++ mensagem erro) >> return dados

-- Todas as alterações passam por aqui: mostra o erro, ou mostra o resultado, pede confirmação e grava.
alterar :: Mensagem e => (Dados -> String) -> Either e Dados -> Acao
alterar _ (Left erro) dados = recusar erro dados
alterar mostrar (Right novos) dados = do
  putStrLn (mostrar novos)
  sim <- confirmar "Confirmar?"
  if sim then guardar novos dados else putStrLn "Nada foi alterado." >> return dados

-- Se não conseguir gravar, fica com o estado anterior, que é o que está nos ficheiros.
guardar :: Dados -> Acao
guardar novos dados = do
  resultado <- tryIOError (gravarDados pasta novos)
  case resultado of
    Right () -> putStrLn "Gravado." >> return novos
    Left _   -> do
      putStrLn ("Erro: não foi possível gravar na pasta " ++ pasta ++ ", por isso nada foi alterado.")
      putStrLn "Feche os ficheiros noutros programas (ex.: Excel) e repita."
      return dados

-- ESTADO

comClientes :: Dados -> LCliente -> Dados
comClientes dados cs = dados { dadosClientes = cs }

comAutomoveis :: Dados -> LAutomovel -> Dados
comAutomoveis dados autos = dados { dadosAutomoveis = autos }

comAlugueres :: Dados -> LAluguer -> Dados
comAlugueres dados alus = dados { dadosAlugueres = alus }

verCliente :: ClienteId -> Dados -> String
verCliente cid = maybe "" mostrarCliente . procurarCliente cid . dadosClientes

verAutomovel :: AutoId -> Dados -> String
verAutomovel aid = maybe "" mostrarAutomovel . procurarAutomovel aid . dadosAutomoveis

verAluguer :: AluguerId -> Dados -> String
verAluguer aid dados = maybe "" (mostrarAluguer dados) (procurarAluguer aid (dadosAlugueres dados))
