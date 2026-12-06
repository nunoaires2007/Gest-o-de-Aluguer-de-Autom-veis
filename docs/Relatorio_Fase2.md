# Relatório da Fase 2 — Gestão de Aluguer de Automóveis

6 de dezembro de 2026 · Afonso Salgado, Afonso Martins, Nuno Aires

## 1. Projeto

Na Fase 2, o núcleo da Fase 1 passou a ser uma solução claramente funcional. A lógica de domínio usa agora funções de ordem superior, folds, composição e tratamento explícito de erros com `Maybe` e `Either`. Os 105 testes automáticos passam no GHCi 9.10.3: 27 no Fleet, 44 no Rentals e 34 no Statistics.

A aplicação gere uma empresa de aluguer de automóveis a partir de três listas: clientes, automóveis e alugueres. Nesta fase cobre três áreas: a gestão de clientes e automóveis, o ciclo de vida dos alugueres e a análise financeira. A interação com o utilizador, os ficheiros e o menu ficam para a Fase 3.

## 2. Requisitos implementados

Foram implementados todos os requisitos definidos na divisão de tarefas da Fase 2. A tabela agrupa-os por área e indica o módulo onde estão.

| Área | Requisitos | Módulo |
| --- | --- | --- |
| Clientes e automóveis | Adicionar clientes e automóveis; validar identificadores, NIF e matrículas repetidas; pesquisar clientes por nome; filtrar automóveis por categoria e preço; ordenar por preço; atualizar tarifas; pesquisa genérica de ordem superior | `Fleet.hs`, `Domain.hs` |
| Alugueres | Criar alugueres; validar cliente, automóvel, período e disponibilidade; iniciar, cancelar e concluir com validação das transições; pesquisar por id; filtrar por estado e automóvel; corrigir a disponibilidade | `Validation.hs`, `Rentals.hs`, `Domain.hs` |
| Finanças e estatísticas | Receita total, por automóvel e por categoria; duração média; contagens por cliente e por estado; ranking de clientes e de automóveis; resumo financeiro; `custoTotalCliente` com folds | `Statistics.hs`, `Pricing.hs`, `Domain.hs` |

## 3. Modelo de dados

O modelo da Fase 1 manteve-se sem alterações (`Model.hs`). A Fase 2 acrescentou tipos próprios para os erros e para o resumo financeiro.

| Tipo | Descrição |
| --- | --- |
| `Categoria` | `Economico`, `Familiar`, `SUV`, `Luxo` |
| `Estado` | `Reservado`, `Ativo`, `Concluido`, `Cancelado` |
| `Data` | `Data { ano, mes, dia }` |
| `Cliente`, `Automovel`, `Aluguer` | Records; o aluguer guarda os ids do cliente e do automóvel |
| `ErroFrota` (novo) | Erros de clientes e automóveis, ex.: `NifDuplicado`, `MatriculaDuplicada` |
| `ErroAluguer` (novo) | Erros de alugueres, ex.: `AutomovelIndisponivel`, `TransicaoInvalida` |
| `Resumo` (novo) | Record com a receita total, realizada e prevista, contagens e valor médio |

Decisões de modelação:

- **Datas 30/360.** Cada mês tem 30 dias e cada ano 360. A simplificação foi assumida pelo grupo e mantida.
- **Período semiaberto `[início, fim)`.** Um carro devolvido num dia pode ser alugado nesse mesmo dia.
- **Aluguer no próprio dia.** É cobrado como 1 dia e ocupa o automóvel nesse dia (`periodoEfetivo`).
- **Estados.** Só há três transições válidas: `Reservado → Ativo`, `Ativo → Concluido` e `Reservado → Cancelado`. Só os alugueres reservados ou ativos ocupam o automóvel.
- **Receita.** Contam os alugueres não cancelados. A receita realizada vem dos concluídos e a prevista dos reservados e ativos.

## 4. Arquitetura

O código está organizado em oito módulos em `src/`, em camadas. O Fleet só precisa do Model. Os outros três módulos novos usam o `Domain`, que por sua vez usa o `Pricing` e o `Model`. Todo o núcleo é puro: o IO fica para o `Main` da Fase 3.

```mermaid
graph TD
  Model["Model<br/>Tipos do domínio"] --> Pricing["Pricing<br/>Datas 30/360 e custos"]
  Model --> SampleData["SampleData<br/>Dados de teste"]
  Model --> Fleet["Fleet<br/>Clientes e automóveis"]
  Pricing --> Domain["Domain<br/>Pesquisas, disponibilidade"]
  Pricing --> Statistics["Statistics<br/>Receitas e rankings"]
  Domain --> Validation["Validation<br/>Regras dos alugueres"]
  Domain --> Rentals["Rentals<br/>Criar e mudar estado"]
  Domain --> Statistics
  Validation --> Rentals
  classDef novo fill:#e3eefc,stroke:#2f6fd6,stroke-width:2px
  class Fleet,Validation,Rentals,Statistics novo
```

*A seta vai do módulo usado para o que o usa. A azul, os módulos novos da Fase 2.*

O `Rentals` usa o `Validation` para as regras e o `Domain` para as pesquisas. O `Statistics` usa o `Pricing` para os custos de cada aluguer. Os testes ficam em `test/`, com um ficheiro por área e o `Spec.hs`, que os corre todos.

### Separação entre lógica funcional e IO

O núcleo não tem IO: os oito módulos de `src/` só contêm funções puras, que recebem listas e devolvem listas novas, `Maybe` ou `Either`. Nenhum deles tem `IO` nos tipos nem usa `putStrLn` ou `readFile`.

O único IO do projeto está nos testes, e também aí está separado da lógica:

- `testesFleet :: [(String, Bool)]` é uma lista pura de casos, calculada sem IO (o mesmo para `testesRentals` e `testesStatistics`);
- `correrTestesFleet :: IO Bool` limita-se a mostrar os resultados dessa lista;
- `main`, em `Spec.hs`, corre os três e termina com erro se algum caso falhar.

O `Main` da Fase 3 vai seguir a mesma divisão: o menu e a leitura de ficheiros ficam numa camada fina de IO, que chama as funções puras e mostra os resultados. Como os erros já chegam como valores (por exemplo `Left (AutomovelIndisponivel 3)`), essa camada só tem de os transformar em mensagens.

## 5. Programação funcional

Todas as funções do núcleo são puras: recebem as listas atuais e devolvem listas novas ou um erro, sem IO. A tabela mostra onde cada conceito da Fase 2 aparece.

| Conceito | Onde | Exemplo |
| --- | --- | --- |
| Funções de ordem superior | `Domain`, `Fleet` | `procurarPor :: (a -> Bool) -> [a] -> Maybe a`; `filtrarAutomoveis` recebe uma lista de critérios do tipo `Automovel -> Bool` |
| Aplicação parcial | `Domain`, `Rentals` | `procurarCliente = procurarPorCampo clienteId`; `iniciarAluguer = mudarEstado Ativo` |
| `map` e `filter` | Todos os módulos novos | `alugueresPorEstado e = filter ((== e) . estado)` |
| `any` e `all` | `Domain`, `Fleet` | `automovelDisponivel` usa `not (any ...)`; `filtrarAutomoveis` usa `all` |
| `foldr` | `Domain`, `Statistics` | `custoTotalCliente` soma valores `Maybe Double`; `todosJust` junta `[Maybe a]` em `Maybe [a]` |
| `foldl` | `Statistics` | `contar` conta os elementos que cumprem um predicado |
| Composição | Todos os módulos novos | `(== cat) . categoria`; `isInfixOf (minusculas texto) . minusculas . nome` |
| Recursão | `Domain` | `alugueresDoCliente` |

Dois exemplos representativos:

```haskell
procurarPor :: (a -> Bool) -> [a] -> Maybe a
procurarPor p = listToMaybe . filter p

custoTotalCliente cid autos alus =
  foldr somar (Just 0) (map (custoDoAluguer autos) naoCancelados)
  where
    naoCancelados = filter ((/= Cancelado) . estado) (alugueresDoCliente cid alus)
    somar (Just c) (Just total) = Just (c + total)
    somar _ _                   = Nothing
```

A pesquisa genérica substituiu duas funções recursivas quase iguais, `procurarCliente` e `procurarAutomovel`. A avaliação preguiçosa faz com que pare no primeiro resultado.

## 6. Tratamento de erros

Usamos `Maybe` quando a ausência de valor basta como resposta e `Either` quando é preciso dizer porque é que uma operação falhou. Nenhuma função do núcleo usa `error` nem funções parciais como `head`.

| Situação | Tipo | Exemplo |
| --- | --- | --- |
| Pesquisa sem resultado | `Maybe` | `procurarCliente 99 clientes` devolve `Nothing` |
| Custo impossível de calcular (automóvel inexistente ou fim antes do início) | `Maybe` | `custoDoAluguer`, `receitaTotal` e `resumoFinanceiro` devolvem `Nothing` |
| Cliente inexistente no total gasto | `Maybe` | `totalGastoCliente` devolve `Nothing`, distinguindo-o de um cliente sem alugueres (`Just 0`) |
| Novo cliente ou automóvel inválido | `Either ErroFrota` | `Left (NifDuplicado "123456789")` |
| Novo aluguer inválido | `Either ErroAluguer` | `Left (AutomovelIndisponivel 3)` |
| Mudança de estado proibida | `Either ErroAluguer` | `Left (TransicaoInvalida Concluido Cancelado)` |

As validações param no primeiro erro, numa ordem fixa. Um aluguer novo é validado pela ordem cliente, automóvel, período e disponibilidade. As validações são escritas com guards e `case`, sem notação `do`, e cada regra corresponde a uma linha.

## 7. Testes

Os testes passaram a ser automáticos: 105 casos que correm com um só comando e passam todos. Na Fase 1, cada um dos 21 testes era corrido à mão no ghci e comparado com o resultado esperado. Cada caso é um par (descrição, resultado booleano) sobre os dados de `SampleData`, e os que falham aparecem pelo nome.

| Ficheiro | Casos | O que cobre |
| --- | --- | --- |
| `FleetSpec.hs` | 27 | Pesquisa genérica, adicionar clientes e automóveis, validação do NIF e de ids, NIF e matrículas repetidos, filtros, ordenação e tarifas |
| `RentalsSpec.hs` | 44 | Criar alugueres, erros de validação, disponibilidade, aluguer no próprio dia, transições, pesquisas e filtros |
| `StatisticsSpec.hs` | 34 | Custos, receitas, duração média, contagens, rankings e resumo financeiro |

Os testes incluem casos normais, casos limite e situações de erro:

- **Casos limite:** listas vazias, um aluguer que começa quando outro acaba, um aluguer no próprio dia e o dia seguinte no fim do mês e do ano.
- **Situações de erro:** NIF ou matrícula repetidos, mês 13, fim antes do início, automóvel inexistente e transições proibidas.

Para correr, na pasta raiz do projeto:

```
ghci -isrc -itest test/Spec.hs
ghci> main
27/27 testes de Fleet passaram
44/44 testes de Rentals passaram
34/34 testes de Statistics passaram
```

## 8. Evolução face à Fase 1

Nesta fase entraram três módulos novos e foram resolvidos os pontos abertos na revisão do código da Fase 1. As funções existentes mantiveram as assinaturas, por isso nenhum código anterior deixou de compilar.

| Ponto da revisão da Fase 1 | Resolução na Fase 2 |
| --- | --- |
| Um aluguer no próprio dia era cobrado, mas não bloqueava o carro | `periodoEfetivo` trata-o como `[início, dia seguinte)` |
| `disponiveis` com fim antes do início devolvia todos os carros | Passa a devolver uma lista vazia |
| Um aluguer concluído continuava a bloquear o carro | Só os reservados e os ativos ocupam o carro |
| `custoTotalCliente` de um cliente inexistente dava `Just 0` | Novo `totalGastoCliente`, que devolve `Nothing` |
| Pesquisas recursivas duplicadas | Pesquisa genérica `procurarPor` / `procurarPorCampo` |
| `custoTotalCliente` com recursão explícita | Reescrito com `foldr` e `map` |
| Testes manuais no ghci | 105 testes automáticos |

O README foi atualizado com os módulos novos, exemplos de uso e as instruções para correr os testes. Também foram corrigidos dois exemplos da Fase 1 que não compilavam.

## 9. Limitações e próximos passos

A principal limitação é não haver ainda interação com o utilizador: as funções usam-se no ghci, sobre dados fixos. As outras limitações são simplificações assumidas.

Limitações:

- A convenção 30/360 falha no dia 31 (31 de janeiro a 1 de fevereiro conta 0 dias) e não conhece meses mais curtos.
- A validação de datas só verifica o mês (1 a 12) e o dia (1 a 31), por isso aceita, por exemplo, 30 de fevereiro.
- O NIF só é validado pelo número de algarismos (9), sem o dígito de controlo.
- A matrícula não é validada quanto ao formato: só se impede que se repita.
- As listas são guardadas em memória e perdem-se ao sair do ghci.

Para a Fase 3:

- `app/Main.hs` com um menu, mantendo o IO separado do núcleo puro.
- Leitura e escrita das listas em ficheiro (por exemplo CSV), com parsing e validação dos dados lidos.
- Relatórios a partir do `resumoFinanceiro` e dos rankings.
- Um ficheiro `.cabal`, como recomenda a framework para a entrega final.

## 10. Contribuições

O trabalho foi dividido em três áreas, uma por elemento. Cada elemento escreveu e testou o seu módulo e fez os seus commits. A integração, o README e o relatório foram feitos em conjunto. Equipa: Afonso Salgado, Afonso Martins e Nuno Aires.

| Elemento | Responsabilidade | Ficheiros | Testes |
| --- | --- | --- | --- |
| A (1) | Gestão de clientes e automóveis; pesquisa genérica | `Fleet.hs`, `Domain.hs` (pesquisas) | `FleetSpec.hs` (27) |
| B (2) | Gestão de alugueres e validações; disponibilidade corrigida | `Validation.hs`, `Rentals.hs`, `Domain.hs` (disponibilidade) | `RentalsSpec.hs` (44) |
| C (3) | Gestão financeira e estatísticas; `custoTotalCliente` com folds | `Statistics.hs`, `Pricing.hs`, `Domain.hs` (`custoTotalCliente`) | `StatisticsSpec.hs` (34) |

Falta indicar que elemento corresponde a cada nome.
