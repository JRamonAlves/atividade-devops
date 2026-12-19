# Diagnóstico

<!-- Preencha cada seção abaixo. Não renomeie nem remova os títulos: a correção é automática
     e procura exatamente estes títulos. Comentários como este são ignorados. -->

## Agente e modelo
<!-- Qual agente de código e qual modelo você usou. -->
Claude Code (rodando dentro do T3 Code), modelo Claude Opus 5.5 (`claude-opus-5-5`).

## Trecho do log entregue ao agente
<!-- Cole o trecho do log do GitHub Actions que você passou para o agente. -->
Job `test` do run 50430129263 (commit `b5dd5db`), obtido com `gh run view 50430129263 --log-failed`:

```
platform linux -- Python 3.12.16, pytest-9.2.0, pluggy-1.7.0
rootdir: /home/runner/work/atividade-devops/atividade-devops
configfile: pyproject.toml
testpaths: tests
collected 7 items
tests/test_descontos.py ....                                             [ 57%]
tests/test_relatorio.py .F.                                              [100%]
=================================== FAILURES ===================================
________________ test_pedido_feito_a_noite_conta_no_dia_da_loja ________________
    def test_pedido_feito_a_noite_conta_no_dia_da_loja():
        # Pedido feito às 22h30 do dia 1º de março no horário da loja.
        pedidos = [{"criado_em": instante(2026, 3, 2, 1, 30), "valor_centavos": 4990}]
>       assert vendas_por_dia(pedidos) == {"2026-03-01": 4990}
E       AssertionError: assert {'2026-03-02': 4990} == {'2026-03-01': 4990}
E         Left contains 1 more item:
E         {'2026-03-02': 4990}
E         Right contains 1 more item:
E         {'2026-03-01': 4990}
tests/test_relatorio.py:22: AssertionError
=========================== short test summary info ============================
FAILED tests/test_relatorio.py::test_pedido_feito_a_noite_conta_no_dia_da_loja - AssertionError: assert {'2026-03-02': 4990} == {'2026-03-01': 4990}
========================= 1 failed, 6 passed in 0.02s ==========================
##[error]Process completed with exit code 1.
```

Os jobs `lint` e `build` passaram nesse run.

## Causa apontada pelo agente
<!-- Com suas palavras: qual foi a causa que o agente apontou para a falha. -->
`loja/relatorio.py` calculava a data do pedido com `datetime.fromtimestamp(criado_em)` sem
informar fuso horário. Nesse caso o Python converte o instante usando o **fuso local da máquina**
que executa o código. O pedido do teste foi feito em 2026-03-02 01:30 UTC, que corresponde a
2026-03-01 22:30 em Campina Grande (UTC-3). Na máquina de desenvolvimento (fuso -03) a data
saía 01/03 e o teste passava. No runner do GitHub Actions (fuso UTC) saía 02/03 e o teste
falhava. Ou seja: o bug estava no código, que dependia de uma configuração do ambiente. O teste
só expôs o problema. O relatório deve usar o calendário da loja (README: "é por esse calendário
que o financeiro fecha o caixa de cada dia"), não o do servidor.

## A causa estava certa?
<!-- Sim ou não, e como você verificou. -->
Sim. Verificação:

1. Reproduzi a falha localmente, sem CI, forçando o fuso do runner: `TZ=UTC pytest` falhou
   com a mesma asserção (`{'2026-03-02': 4990} == {'2026-03-01': 4990}`), enquanto `pytest` no
   fuso local (-03) passava. Isso isolou o fuso como única diferença.
2. Depois da correção, rodei a suíte em vários fusos, incluindo os extremos: `UTC`,
   `America/Fortaleza`, `America/Sao_Paulo`, `Europe/Lisbon`, `Asia/Tokyo`,
   `Pacific/Kiritimati` (UTC+14) e `Etc/GMT+12` (UTC-12). Os 7 testes passaram em todos.
3. `python -m loja` passou a imprimir o mesmo relatório com `TZ=UTC` e com
   `TZ=America/Fortaleza`.
4. O run seguinte na `main` ficou verde nos três jobs.

## Correção aplicada
<!-- O que foi alterado. Se o agente sugeriu alguma correção que você recusou, conte aqui. -->
- `loja/relatorio.py`: a conversão passou a ser explícita no fuso da loja:
  `datetime.fromtimestamp(criado_em, tz=ZoneInfo("America/Fortaleza"))`. `America/Fortaleza`
  é a zona IANA que cobre a Paraíba (UTC-3, sem horário de verão). Usei a zona IANA em vez de
  um offset fixo de -3h para que regras de fuso passadas ou futuras fiquem certas.
- `requirements.txt` e `pyproject.toml` (`dependencies`): adicionado `tzdata`, para o
  `zoneinfo` funcionar mesmo em sistemas sem base de fusos do sistema operacional (ex.: Windows).
- `Dockerfile`: instala `tzdata` via pip, para a imagem não depender do pacote de fusos da
  distribuição base.
- `tests/` não foi tocado.

Correções descartadas: definir `TZ=America/Fortaleza` no workflow (`env:` do job `test`) ou
no Dockerfile faria o CI ficar verde, mas só escondia o bug: o relatório continuaria errado
em qualquer servidor fora do fuso -03. As regras da atividade também proíbem isso
("mudar configuração do ambiente para o teste passar não conta como correção"). Mexer nos
testes também foi descartado, porque eles estavam certos.
