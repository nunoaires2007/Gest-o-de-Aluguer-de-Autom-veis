# Relatório final — Gestão de Aluguer de Automóveis

## 4. Arquitetura

O código divide-se em três camadas: um núcleo puro com as regras do negócio, uma camada também pura que converte entre texto e tipos, e uma camada fina de IO. Só dois módulos têm `IO` nos tipos: `Storage` e `Main`.

| Camada | Módulos | Responsabilidade |
| --- | --- | --- |
| Núcleo (puro) | `Model`, `Pricing`, `Domain`, `Fleet`, `Validation`, `Rentals`, `Statistics` | Tipos, custos, pesquisas, regras e estatísticas |
| Texto ↔ tipos (puro) | `Parsing`, `Input`, `Messages`, `Reports` | Ler as linhas dos ficheiros e as respostas do menu; escrever mensagens, registos e relatórios |
| IO | `Storage`, `app/Main.hs` | Ler e gravar ficheiros; perguntar e mostrar no terminal |

O `SampleData` fica fora das camadas: só tem os dados usados nos testes.

```mermaid
graph TD
  Pricing --> Domain
  Domain --> Fleet
  Domain --> Validation
  Domain --> Statistics
  Validation --> Rentals
  Fleet --> Parsing
  Validation --> Parsing
  Parsing --> Messages
  Parsing --> Input
  Parsing --> Storage
  Statistics --> Reports
  Rentals --> Main
  Messages --> Main
  Input --> Main
  Storage --> Main
  Reports --> Main
  classDef io fill:#fdebd3,stroke:#c77700,stroke-width:2px,color:#222
  classDef texto fill:#e3eefc,stroke:#2f6fd6,stroke-width:2px,color:#222
  class Storage,Main io
  class Parsing,Input,Messages,Reports texto
```

*A seta vai do módulo usado para o que o usa. A azul, a camada de texto; a laranja, a de IO. Quase todos usam o `Model`, que ficou de fora do diagrama, e só estão as ligações principais.*

### Percurso dos dados

1. Ao arrancar, o `Storage` lê o texto dos três ficheiros e entrega-o a `construirDados`, uma função pura do `Parsing`. O resultado é o tipo `Dados`, com as três listas, ou o primeiro erro, com o ficheiro e a linha.
2. O menu recebe os `Dados` e pede uma opção. As respostas são convertidas por funções puras (`lerInteiro`, `lerData`, `lerTarifa`).
3. A operação é feita pelo núcleo, por exemplo `criarAluguer`, que devolve a lista nova ou um erro.
4. O `Main` mostra a mensagem do erro ou, depois de confirmação, grava os `Dados` novos e continua com eles.

### Decisões

- **O estado passa por argumento.** Não há variáveis mutáveis: cada opção do menu tem o tipo `Dados -> IO Dados` e devolve o estado seguinte.
- **As regras estão num só sítio.** Um registo lido de um ficheiro passa pelas mesmas validações de um registo criado no menu (`adicionarCliente`, `adicionarAutomovel`, `validarNovoAluguer`).
- **Todas as alterações passam por `alterar`**, que mostra o erro ou pede confirmação e grava. Se a gravação falhar, a aplicação fica com o estado anterior.
- **Ficheiros com erros não são substituídos.** A aplicação mostra o erro e não abre, para não gravar por cima dos dados.

## 5. Programação funcional

O núcleo só tem funções puras: recebem as listas atuais e devolvem listas novas ou um erro. Na Fase 3 entraram as type classes próprias, a separação entre IO e código puro e o cuidado com a lazy evaluation na leitura dos ficheiros.

| Conceito | Onde | Exemplo |
| --- | --- | --- |
| Recursão | `Domain`, `Parsing`, `Main` | `alugueresDoCliente`, `separar`, `correrMenu` |
| Funções de ordem superior | `Domain`, `Main` | `filtrarPor` recebe uma lista de critérios; `pedir` recebe a função que continua |
| Aplicação parcial | `Domain`, `Rentals` | `procurarCliente = procurarPorCampo clienteId`; `proximoId = proximoIdPor aluguerId` |
| `map`, `filter`, `any`, `all` | `Domain`, `Fleet`, `Rentals`, `Statistics` | `automovelDisponivel` usa `not (any ...)` |
| Folds | `Domain`, `Statistics`, `Parsing` | `custoTotalCliente` (`foldr`), `contar` (`foldl`), `lerRegistos` (`foldM`) |
| Composição | `Domain`, `Fleet`, `Rentals`, `Parsing` | `linhasNumeradas` junta quatro transformações numa só função |
| Type classes | `Parsing`, `Messages` | `Registo` e `Mensagem`; `Enum` e `Bounded` para percorrer categorias e estados |
| Lazy evaluation | `Domain`, `Storage` | `procurarPor` pára no primeiro resultado; `lerTudo` obriga a ler tudo antes de fechar o ficheiro |

### Exemplos

**Função de ordem superior e genérica.** Os filtros de automóveis e de alugueres tinham o mesmo corpo. Agora são a mesma função, que serve para qualquer lista:

```haskell
filtrarPor :: [a -> Bool] -> [a] -> [a]
filtrarPor criterios = filter (\x -> all (\cumpre -> cumpre x) criterios)
```

**Type class.** Cada tipo de erro sabe explicar-se ao utilizador, e o menu mostra qualquer um com a mesma função, `recusar`:

```haskell
class Mensagem e where
  mensagem :: e -> String

recusar :: Mensagem e => e -> Acao
recusar erro dados = putStrLn ("Erro: " ++ mensagem erro) >> return dados
```

**Recursão com estado.** Um menu é uma lista de pares (texto, ação). A mesma função corre o menu principal e os quatro submenus: executa a ação escolhida e chama-se com o estado que ela devolve.

```haskell
type Acao = Dados -> IO Dados

correrMenu :: String -> String -> [(String, Acao)] -> Acao
correrMenu titulo saida opcoes dados = do
  ...
  case (resposta, lookup resposta (numerar opcoes)) of
    ("0", _)            -> return dados
    (_, Just (_, acao)) -> acao dados >>= correrMenu titulo saida opcoes
    (_, Nothing)        -> do
      putStrLn "Essa opção não existe."
      correrMenu titulo saida opcoes dados
```

**Uma função como continuação.** `pedir` faz a pergunta e converte a resposta. Se for válida, entrega o valor à função recebida; se não for, mostra o erro e devolve o estado sem alterações. Assim nenhuma opção do menu repete o tratamento de respostas erradas.

```haskell
pedir :: Dados -> String -> (String -> Either ErroParsing a) -> (a -> IO Dados) -> IO Dados
pedir dados texto ler continuar = do
  resposta <- perguntar texto
  case ler resposta of
    Left erro   -> recusar erro dados
    Right valor -> continuar valor
```
