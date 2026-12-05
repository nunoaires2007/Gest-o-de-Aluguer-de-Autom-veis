# Gestão de Aluguer de Automóveis

Projeto semestral de Programação Funcional em Haskell.

## Descrição

Aplicação para gerir uma empresa de aluguer de automóveis com três listas: clientes, automóveis e alugueres. O sistema permite:

- consultar os alugueres de um cliente;
- verificar que automóveis estão disponíveis num período de datas;
- calcular o custo de cada aluguer (e o total de um cliente);
- adicionar clientes e automóveis, com validação de NIF, matrícula e identificadores repetidos;
- pesquisar clientes por nome e filtrar e ordenar automóveis por categoria e preço;
- atualizar as tarifas dos automóveis;
- criar alugueres, validando o cliente, o automóvel, o período e a disponibilidade;
- iniciar, cancelar e concluir alugueres, respeitando as transições entre estados;
- pesquisar e filtrar alugueres por estado e por automóvel;
- calcular receitas (total, por automóvel e por categoria), a duração média dos alugueres e um resumo financeiro;
- contar alugueres por cliente e por estado e ordenar os clientes que mais gastam e os automóveis mais alugados.

O projeto evolui em três fases, de acordo com a framework da unidade curricular:

| Fase | Foco | Estado |
|---|---|---|
| 1 | Modelação e núcleo funcional (tipos, pattern matching, recursão) | concluída |
| 2 | Lógica funcional: HOF, map/filter/folds, composição, Maybe/Either | em curso |
| 3 | Aplicação final: ficheiros, parsing, menu, relatórios | por fazer |

## Modelo de dados (`src/Model.hs`)

| Tipo | Descrição |
|---|---|
| `Categoria` | `Economico`, `Familiar`, `SUV`, `Luxo` |
| `Estado` | `Reservado`, `Ativo`, `Concluido`, `Cancelado` |
| `Data` | `Data { ano, mes, dia }` (todos `Int`) |
| `Cliente` | id, nome, nif, carta de condução |
| `Automovel` | id, matrícula, marca, modelo, categoria, tarifa diária |
| `Aluguer` | id, id do cliente, automóvel, data de início, data de fim, estado |
| `LCliente`, `LAutomovel`, `LAluguer` | sinónimos de tipo para as listas |

**Decisão de modelação — datas simples:** não se consideram anos bissextos nem meses de tamanhos diferentes. Cada mês tem 30 dias e cada ano 360 (convenção comercial 30/360). Uma data é convertida em `ano*360 + mes*30 + dia`. Um período de aluguer é o intervalo `[início, fim)`: a devolução num dia não impede que outro aluguer comece nesse mesmo dia. Um aluguer que começa e acaba no mesmo dia é cobrado como 1 dia e ocupa o automóvel nesse dia.

**Estados de um aluguer:** `Reservado → Ativo → Concluido` ou `Reservado → Cancelado`. Só os alugueres reservados ou ativos ocupam o automóvel.

## Módulos (`src/`)

| Módulo | Conteúdo |
|---|---|
| `Model.hs` | Tipos de dados. |
| `Pricing.hs` | `diferencaDias`, `numDias` (mínimo 1 dia), `desconto` (5% a partir de 3 dias, 10% a partir de 7) `custoAluguer` e `custoDoAluguer` (procura o automóvel na lista e calcula o custo). |
| `Domain.hs` | Pesquisa genérica, consultas e regras de disponibilidade (abaixo). |
| `Fleet.hs` | Gestão de clientes e automóveis: adicionar, validar, pesquisar, filtrar, ordenar e atualizar tarifas. |
| `Validation.hs` | Validação de novos alugueres e das transições entre estados. |
| `Rentals.hs` | Gestão de alugueres: criar, mudar estado, pesquisar e filtrar. |
| `Statistics.hs` | Gestão financeira e estatísticas: receitas, durações, contagens, rankings e resumo financeiro. |
| `SampleData.hs` | Dados de teste: 4 clientes, 4 automóveis, 4 alugueres. |

Dependências: `Model → Pricing → Domain`, e a partir do `Domain`: `→ Fleet`, `→ Validation → Rentals` e `→ Statistics`. `SampleData` depende só de `Model`.

### Funções do `Domain.hs`

| Função | O que faz |
|---|---|
| `procurarPor` | Pesquisa genérica: primeiro elemento que satisfaz um predicado (`Maybe`). |
| `procurarPorCampo` | Pesquisa pelo valor de um campo, ex.: `procurarPorCampo nif "123456789"`. |
| `procurarCliente` | Procura um cliente pelo id (`Maybe`). |
| `procurarAutomovel` | Procura um automóvel pelo id (`Maybe`). |
| `alugueresDoCliente` | Alugueres de um cliente. |
| `sobrepoe` | Dois períodos `[i1,f1)` e `[i2,f2)` sobrepõem-se se `i1 < f2 && i2 < f1`. |
| `diaSeguinte` | Dia seguinte na convenção 30/360. |
| `periodoEfetivo` | Período ocupado por um aluguer (`Nothing` se o fim for antes do início). |
| `ocupaAutomovel` | O aluguer é desse automóvel e está reservado ou ativo. |
| `automovelDisponivel` | O automóvel está livre num período. |
| `disponiveis` | Lista os automóveis livres num período. |
| `custoTotalCliente` | Soma, com `foldr`, os custos dos alugueres não cancelados de um cliente (`Nothing` se faltar um automóvel ou as datas forem inválidas). |

### Funções do `Fleet.hs`

| Função | O que faz |
|---|---|
| `adicionarCliente`, `adicionarClientes` | Acrescenta um ou vários clientes, se forem válidos (`Either ErroFrota`). |
| `adicionarAutomovel`, `adicionarAutomoveis` | Acrescenta um ou vários automóveis, se forem válidos (`Either ErroFrota`). |
| `nifValido`, `matriculaValida` | NIF com 9 algarismos; matrícula no formato `XX-XX-XX`. |
| `procurarClientePorNif`, `procurarAutomovelPorMatricula` | Pesquisas por NIF e por matrícula. |
| `pesquisarClientesPorNome` | Clientes cujo nome contém o texto, sem distinguir maiúsculas. |
| `daCategoria`, `precoAte`, `precoEntre` | Critérios para filtrar automóveis. |
| `filtrarAutomoveis` | Filtra automóveis por uma lista de critérios. |
| `ordenarPorPreco`, `ordenarPorPrecoDesc` | Ordena automóveis pela tarifa diária. |
| `atualizarTarifa` | Muda a tarifa de um automóvel. |
| `ajustarTarifas`, `ajustarPercentagem` | Aplica um ajuste às tarifas dos automóveis que cumprem um critério. |

### Funções do `Validation.hs` e do `Rentals.hs`

| Função | O que faz |
|---|---|
| `validarNovoAluguer` | Verifica cliente, automóvel, período e disponibilidade, e pára no primeiro erro (`Either ErroAluguer`). |
| `transicaoValida` | Indica se a mudança de estado é permitida. |
| `criarAluguer` | Cria um aluguer `Reservado` com o id seguinte. |
| `iniciarAluguer`, `cancelarAluguer`, `concluirAluguer` | Mudam o estado de um aluguer, validando a transição. |
| `procurarAluguer` | Procura um aluguer pelo id (`Maybe`). |
| `alugueresPorEstado`, `alugueresDoAutomovel`, `alugueresPorEstadoEAutomovel` | Filtros de alugueres. |
| `filtrarAlugueres` | Filtra alugueres por uma lista de critérios. |

### Funções do `Statistics.hs`

Só contam para a receita os alugueres não cancelados. A receita realizada vem dos alugueres concluídos e a prevista dos reservados e ativos. As funções de receita devolvem `Nothing` se algum aluguer tiver um automóvel inexistente ou datas inválidas.

| Função | O que faz |
|---|---|
| `receitaTotal` | Receita de todos os alugueres não cancelados. |
| `receitaPorAutomovel`, `receitaPorCategoria` | Receita de cada automóvel e de cada categoria. |
| `duracaoMedia` | Duração média, em dias, dos alugueres não cancelados (`Nothing` se não houver nenhum). |
| `contarPorCliente`, `contarPorEstado` | Número de alugueres de cada cliente e em cada estado. |
| `totalGastoCliente` | Total gasto por um cliente; `Nothing` se o cliente não existir. |
| `rankingClientes` | Clientes ordenados do que mais gasta para o que menos gasta. |
| `rankingAutomoveis` | Automóveis ordenados do mais alugado para o menos alugado. |
| `resumoFinanceiro` | Receita total, realizada e prevista, número de alugueres faturados e cancelados e valor médio por aluguer. |

Os erros são tipos próprios: `ErroFrota` (ex.: `NifDuplicado`, `MatriculaInvalida`, `TarifaInvalida`) e `ErroAluguer` (ex.: `ClienteInexistente`, `AutomovelIndisponivel`, `TransicaoInvalida`).

Na Fase 1 as funções usavam pattern matching, guards e recursão. Na Fase 2 passam a usar também funções de ordem superior, `map`, `filter`, `foldr`, `foldl`, `any`, `all`, composição, `Maybe` e `Either`.

## Como usar (ghci)

Ainda não há `Main`: as funções testam-se no ghci.

No terminal, a partir da pasta raiz do projeto:

```
cd src
ghci Rentals.hs Fleet.hs Statistics.hs SampleData.hs
```

Dentro do ghci, importar os módulos:

```
ghci> :m + SampleData Pricing Model Domain Fleet Validation Rentals Statistics
```

Exemplos da Fase 1:

```haskell
procurarCliente 2 clientes
procurarCliente 99 clientes                                                      -- Nothing
map aluguerId (alugueresDoCliente 1 alugueres)                                   -- [1,2]
map autoId (disponiveis automoveis alugueres (Data 2026 11 6) (Data 2026 11 9))  -- [1,3,4]
[custoAluguer c a | a <- alugueres, c <- automoveis, autoId c == aluguerAuto a]  -- [Just 85.5,Just 630.0,Just 283.5,Just 30.0]
custoTotalCliente 1 automoveis alugueres                                         -- Just 715.5
```

Exemplos da Fase 2:

```haskell
map clienteId (pesquisarClientesPorNome "silva" clientes)                        -- [1]
map autoId (filtrarAutomoveis [daCategoria SUV, precoAte 80] automoveis)         -- [3]
map autoId (ordenarPorPrecoDesc automoveis)                                      -- [4,3,2,1]
adicionarCliente clientes (Cliente 5 "Eva Lopes" "123456789" "L-100005")         -- Left (NifDuplicado "123456789")
atualizarTarifa 9 35 automoveis                                                  -- Left (AutomovelNaoEncontrado 9)
fmap (map aluguerId) (criarAluguer clientes automoveis alugueres 4 4 (Data 2026 11 1) (Data 2026 11 5))  -- Right [1,2,3,4,5]
criarAluguer clientes automoveis alugueres 4 3 (Data 2026 11 15) (Data 2026 11 18)                     -- Left (AutomovelIndisponivel 3)
cancelarAluguer 1 alugueres                                                      -- Left (TransicaoInvalida Concluido Cancelado)
map aluguerId (alugueresPorEstado Ativo alugueres)                               -- [3]
receitaTotal automoveis alugueres                                                -- Just 999.0
receitaPorCategoria automoveis alugueres                                         -- Just [(Economico,85.5),(Familiar,283.5),(SUV,630.0),(Luxo,0.0)]
duracaoMedia alugueres                                                           -- Just 6.666666666666667
contarPorEstado alugueres                                                        -- [(Reservado,1),(Ativo,1),(Concluido,1),(Cancelado,1)]
totalGastoCliente clientes automoveis alugueres 99                               -- Nothing
rankingClientes clientes automoveis alugueres                                    -- Just [(1,715.5),(2,283.5),(3,0.0),(4,0.0)]
resumoFinanceiro automoveis alugueres
```

Comandos úteis: `:r` recarrega · `:t função` mostra o tipo · `:m + Módulo` importa um módulo · `:q` sai.

## Testes

Os testes da Fase 1 são feitos no ghci, comparando o resultado de cada chamada com o esperado. Estão descritos em [docs/testes_fase1.md](docs/testes_fase1.md): 21 testes que cobrem pesquisas (`Maybe`), alugueres de um cliente, sobreposição, disponibilidade e custos, incluindo casos limite.

Na Fase 2 os testes passam a ser automáticos e estão na pasta `test/`:

| Ficheiro | O que testa |
|---|---|
| `FleetSpec.hs` | 41 testes: pesquisa genérica, adicionar clientes e automóveis, validações, filtros, ordenação e tarifas. |
| `RentalsSpec.hs` | 44 testes: criar alugueres, erros de validação, disponibilidade (incluindo o aluguer no próprio dia), transições de estado, pesquisas e filtros. |
| `StatisticsSpec.hs` | 34 testes: custos, receitas, duração média, contagens, rankings e resumo financeiro, incluindo listas vazias e automóveis inexistentes. |
| `Spec.hs` | Corre todos os testes. |

Para correr, no terminal, a partir da pasta raiz do projeto (não dentro de `src`):

```
ghci -isrc -itest test/Spec.hs
```

Dentro do ghci:

```
ghci> main
```

Cada ficheiro mostra quantos testes passaram e o nome dos que falharam.

## Estrutura do projeto

```
aluguer de carros/
├── README.md
├── hie.yaml              indica ao editor onde estão os módulos
├── src/
│   ├── Model.hs
│   ├── Pricing.hs
│   ├── Domain.hs
│   ├── Fleet.hs
│   ├── Validation.hs
│   ├── Rentals.hs
│   ├── Statistics.hs
│   └── SampleData.hs
├── test/
│   ├── Spec.hs
│   ├── FleetSpec.hs
│   ├── RentalsSpec.hs
│   └── StatisticsSpec.hs
├── docs/
│   └── testes_fase1.md   relatório de testes
└── .github/              CODEOWNERS e template de Pull Request
```

O `hie.yaml` só é usado pela extensão de Haskell do VS Code (Haskell Language Server). Diz-lhe que os módulos estão nas pastas `src` e `test`, para o editor não assinalar erros falsos como "Could not find module". O ghci não precisa dele.

## Equipa

Afonso Salgado, Afonso Martins, Nuno Aires.