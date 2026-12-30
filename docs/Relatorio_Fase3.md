# Relatório final — Gestão de Aluguer de Automóveis

Programação Funcional · Fase 3 · dezembro de 2026

Afonso Salgado, Afonso Martins, Nuno Aires

## 1. Projeto

O RentHS é uma aplicação de terminal, escrita em Haskell, para gerir uma pequena empresa de aluguer de automóveis. Está completa: lê os dados de ficheiros, valida-os, permite alterá-los num menu, grava cada alteração e gera relatórios.

**Problema.** Uma empresa destas tem de saber que carros estão livres num período, evitar reservas sobrepostas, calcular o custo de cada aluguer e consultar o histórico dos clientes. Feito à mão ou numa folha de cálculo, é fácil alugar o mesmo carro duas vezes ou enganar-se num preço.

**Motivação.** O tema tem dados relacionados entre si, regras que podem falhar e contas sobre listas. Isso dá uso natural aos conceitos da unidade curricular: tipos algébricos, funções puras, funções de ordem superior e tratamento explícito de erros.

**Objetivos:**

- representar clientes, automóveis e alugueres com tipos próprios;
- impedir alugueres sobrepostos para o mesmo automóvel;
- calcular custos, com descontos por duração;
- dar ao gestor receitas, rankings e taxas de ocupação;
- guardar os dados entre utilizações, sem que um ficheiro com erros os estrague.

Os utilizadores são os funcionários do balcão, que usam o menu, e o gestor, que consulta os relatórios.

## 2. Requisitos

| Área | Funcionalidades | Módulos |
| --- | --- | --- |
| Clientes | Registar, pesquisar por nome, remover | `Fleet` |
| Automóveis | Registar, filtrar por categoria e preço, ordenar por preço, mudar a tarifa, remover | `Fleet` |
| Alugueres | Criar com o custo calculado, iniciar, concluir, cancelar; listar por cliente, automóvel ou estado; ver automóveis disponíveis num período | `Rentals`, `Validation`, `Domain` |
| Finanças e estatísticas | Receita total, por automóvel e por categoria; duração média; rankings; taxa de ocupação | `Statistics`, `Pricing` |
| Relatórios | Resumo financeiro, receitas, rankings, ocupação num período e histórico de um cliente, no ecrã ou em ficheiro | `Reports` |
| Dados | Ler e gravar três ficheiros de texto, com validação linha a linha | `Parsing`, `Storage` |

Da proposta inicial ficaram de fora duas funcionalidades: a taxa por atraso na devolução e a faturação por período. A secção 9 explica porquê.

## 3. Modelo

O estado da aplicação são três listas, juntas no tipo `Dados`. Um aluguer liga um cliente a um automóvel através dos ids.

```haskell
data Aluguer = Aluguer
  { aluguerId :: AluguerId, idcliente :: ClienteId, aluguerAuto :: AutoId
  , inicio :: Data, fim :: Data, estado :: Estado }

data Dados = Dados
  { dadosClientes   :: LCliente
  , dadosAutomoveis :: LAutomovel
  , dadosAlugueres  :: LAluguer }
```

| Tipo | Descrição |
| --- | --- |
| `Categoria` | `Economico`, `Familiar`, `SUV`, `Luxo` |
| `Estado` | `Reservado`, `Ativo`, `Concluido`, `Cancelado` |
| `Data` | Record com `ano`, `mes` e `dia`; o `Ord` derivado compara datas por esta ordem |
| `Cliente` | id, nome, NIF, carta de condução |
| `Automovel` | id, matrícula, marca, modelo, categoria, tarifa por dia |
| `Resumo` | Receitas, contagens e valor médio do resumo financeiro |
| `ErroFrota`, `ErroAluguer`, `ErroParsing`, `ErroDados` | Um construtor para cada erro possível (secção 6) |

### Decisões de modelação

- **Ids em vez de registos aninhados.** O aluguer guarda o id do automóvel, não o automóvel. Assim cada automóvel existe num só sítio e mudar a tarifa não obriga a mexer nos alugueres.
- **Datas 30/360.** Todos os meses têm 30 dias e o ano 360, o que torna simples a diferença entre datas. Em troca, o dia 31 é recusado.
- **Períodos `[início, fim)`.** O dia da devolução não conta, por isso o carro pode ser alugado de novo nesse dia. Um aluguer que começa e acaba no mesmo dia é cobrado como 1 dia e ocupa o carro nesse dia.
- **Estados com transições fixas.** Só são válidas `Reservado → Ativo`, `Ativo → Concluido` e `Reservado → Cancelado`. Só um aluguer reservado ou ativo ocupa o automóvel.
- **Receitas.** Os cancelados não contam. A receita realizada vem dos concluídos e a prevista dos reservados e ativos.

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
  Messages --> Reports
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
| Lazy evaluation | `Domain`, `Statistics`, `Storage` | `procurarPor` pára no primeiro resultado; `taxaOcupacao` percorre uma lista infinita de dias; `lerTudo` obriga a ler tudo antes de fechar o ficheiro |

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
pedir :: Dados -> String -> (String -> Either ErroParsing a)
      -> (a -> IO Dados) -> IO Dados
pedir dados texto ler continuar = do
  resposta <- perguntar texto
  case ler resposta of
    Left erro   -> recusar erro dados
    Right valor -> continuar valor
```

**Lista infinita.** Para a taxa de ocupação, `iterate diaSeguinte` gera todos os dias a partir do início e `takeWhile` pára no fim do período. Contam-se dias, e não alugueres, para um dia não contar duas vezes: um aluguer concluído não impede outro no mesmo período.

```haskell
taxa (de, ate) = fromIntegral (contar ocupado dias) / fromIntegral (length dias)
  where
    dias = takeWhile (< ate) (iterate diaSeguinte de)
```

## 6. Tratamento de erros

Usamos `Maybe` quando basta saber que não há valor, e `Either` quando é preciso dizer porque é que a operação falhou. Nenhum módulo usa `error` nem funções parciais como `head` ou `read`.

| Situação | Tipo | Exemplo |
| --- | --- | --- |
| Pesquisa sem resultado | `Maybe` | `procurarCliente 99 clientes` dá `Nothing` |
| Custo que não se pode calcular | `Maybe` | `custoDoAluguer`, `receitaTotal`, `resumoFinanceiro` |
| Cliente ou automóvel inválido | `Either ErroFrota` | `Left (NifDuplicado "123456789")` |
| Aluguer inválido ou mudança de estado proibida | `Either ErroAluguer` | `Left (AutomovelIndisponivel 3)` |
| Texto que não se consegue converter | `Either ErroParsing` | `Left (DataInexistente "2026-12-31")` |
| Ficheiro em falta ou linha com erro | `Either ErroDados` | `Left (LinhaInvalida "clientes.csv" 1 ...)` |

Usamos `Maybe` nas estatísticas para que um aluguer com dados errados não desapareça em silêncio da receita: se um custo não se puder calcular, o total também não.

### Do erro à mensagem

Um erro na leitura guarda a sua origem. `LinhaInvalida` leva o ficheiro, o número da linha e a causa, que pode vir da leitura, da frota ou dos alugueres:

```haskell
data Causa = NaLeitura ErroParsing | NaFrota ErroFrota | NoAluguer ErroAluguer

data ErroDados = FicheiroEmFalta FilePath | FicheiroIlegivel FilePath
               | LinhaInvalida FilePath Int Causa
```

A type class `Mensagem` transforma qualquer destes erros numa frase. Para um NIF com dois algarismos na primeira linha, o utilizador vê (numa só linha):

```
Erro: Ficheiro clientes.csv, linha 1:
      O NIF "12" não é válido: tem de ter 9 algarismos.
```

### Erros de IO

Os erros que não dependem do nosso código, como um ficheiro que não existe ou está aberto noutro programa, são apanhados com `tryIOError` na camada de IO. Na leitura passam a valores de `ErroDados`; na gravação, o menu avisa e continua.

## 7. Testes

Há 241 testes automáticos, que correm com `cabal test` e passam todos, em Windows (GHC 9.10.3) e em Linux (GHC 9.4.7 e 9.10.3).

**Estratégia.** Testamos as funções puras, onde está toda a lógica. Cada caso é um par com uma descrição e uma comparação, sobre os dados fixos de `SampleData`, por isso a lista de testes também é pura. Só `correrTestes` tem IO: mostra quantos passaram e o nome dos que falharam. Se algum falhar, o `cabal test` termina com erro.

| Ficheiro | Testes | O que cobre |
| --- | --- | --- |
| `PricingSpec` | 14 | Contagem de dias, limites dos descontos, custos |
| `FleetSpec` | 39 | Adicionar e remover, validações, pesquisas, filtros, tarifas |
| `RentalsSpec` | 59 | Criar alugueres, disponibilidade, sobreposição, transições de estado |
| `StatisticsSpec` | 44 | Receitas, duração média, rankings, resumo, taxa de ocupação |
| `ParsingSpec` | 36 | Linhas e datas com erros; ler o que se gravou devolve o mesmo |
| `MessagesSpec` | 25 | Mensagens de erro e conversão das respostas do menu |
| `ReportsSpec` | 24 | Valores nos relatórios, listas vazias, custos impossíveis de calcular |

Um exemplo de cada tipo:

```haskell
-- caso normal: 3 dias a 30 por dia, com 5% de desconto
("custo com 5%", custoAluguer clio (comDias 3) == Just 85.5)

-- caso limite: o desconto muda exatamente aos 3 e aos 7 dias
("limites do desconto",
    map desconto [1, 2, 3, 6, 7, 30] == [0, 0, 0.05, 0.05, 0.10, 0.10])

-- situação de erro
("sobrepoe um reservado",
    criar 4 3 (nov 15) (nov 18) == Left (AutomovelIndisponivel 3))
```

Os testes detetam alterações erradas no código. Por exemplo, trocar `n >= 7` por `n > 7` na função `desconto` faz falhar 10 testes.

A camada de IO não tem testes automáticos. Foi verificada a usar a aplicação: registar, sair e voltar a abrir, dar respostas inválidas e abrir com um ficheiro estragado ou em falta.

## 8. Evolução

O projeto cresceu de um núcleo testado à mão para uma aplicação completa, mantendo quase todos os tipos iniciais.

| | Fase 1 | Fase 2 | Fase 3 |
| --- | --- | --- | --- |
| Foco | Tipos e recursão | Lógica funcional | Aplicação final |
| Módulos novos | `Model`, `Pricing`, `Domain`, `SampleData` | `Fleet`, `Validation`, `Rentals`, `Statistics` | `Parsing`, `Storage`, `Input`, `Messages`, `Reports`, `Main` |
| Erros | `Maybe` nas pesquisas | `Either` com tipos próprios | Mensagens para o utilizador |
| Dados | Fixos no código | Fixos no código | Ficheiros |
| Testes | 21, à mão | 105 automáticos | 241 automáticos |

### Correções a partir do feedback

| Fase | Problema | Correção |
| --- | --- | --- |
| 1 | O aluguer guardava uma cópia do automóvel | Passou a guardar o id |
| 1 | Um período com o fim antes do início tinha custo | `numDias` e `custoAluguer` devolvem `Maybe` |
| 2 | O dia 31 era aceite, mas as contas assumem meses de 30 dias: de 31/01 a 01/02 davam 0 dias | `dataValida` só aceita dias de 1 a 30 |
| 2 | O resumo contava como faturados alugueres ainda por concluir | Contagens separadas de realizados e previstos |

### Código reorganizado na Fase 3

- Os filtros de automóveis e de alugueres passaram a uma só função, `filtrarPor`.
- As funções que corriam os testes, repetidas em cada ficheiro, passaram a `correrTestes`.
- As listas de categorias e estados escritas à mão deram lugar a `[minBound .. maxBound]`.
- O projeto passou a usar o cabal, com uma biblioteca, um executável e os testes.

## 9. Conclusões

A aplicação cumpre o objetivo: gere clientes, automóveis e alugueres de ponta a ponta e não deixa reservar um carro que já está reservado ou alugado nesse período. A separação entre funções puras e IO foi a decisão com mais efeito. O menu e os ficheiros foram acrescentados sobre as regras da Fase 2 quase sem as alterar, e a lógica pôde ser testada sem simular o utilizador.

### Limitações

- **A tarifa não fica guardada no aluguer.** O custo usa sempre a tarifa atual, por isso mudá-la altera também o custo dos alugueres já concluídos.
- **O calendário é simplificado.** O dia 31 é recusado, 30 de fevereiro é aceite e de 28 de fevereiro a 1 de março contam-se 3 dias.
- **Não há taxa por atraso.** Exigia guardar a data real da devolução, que o modelo não tem.
- **Não há faturação por período.** As receitas são sempre de todos os alugueres.
- **A gravação não é atómica.** Os três ficheiros são escritos um a seguir ao outro. Se um estiver bloqueado, os anteriores já mudaram.
- **As validações são básicas.** O NIF só é verificado pelo número de algarismos, a matrícula não tem formato obrigatório e é possível reservar em datas passadas.

### Possíveis extensões

- Guardar em cada aluguer a tarifa e a data de devolução, para cobrar atrasos.
- Escolher o período nos relatórios financeiros, como já acontece na ocupação.
- Usar um calendário real, com a biblioteca `time`.
- Gravar em ficheiros temporários e só depois substituir os originais.
