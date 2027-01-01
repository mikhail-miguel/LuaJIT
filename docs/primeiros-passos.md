# Seu primeiro jogo de dados em LuaJIT

[Voltar ao projeto](../README.md) · [Guia avançado](guia-avancado.md)

Você vai criar um jogo de dois dados que aceita uma meta pelo terminal. Se a soma atingir a meta, você ganha. Basta um editor de texto e o executável do compat55.

## 1. Escolha o executável

[Abra a página de downloads](releases/compat55-0.0.34.md), escolha seu sistema e sua arquitetura, confira a soma SHA-256 e extraia o pacote.

No Windows x86-64, o ZIP da versão 0.0.34 com `msvc` no nome é uma opção. No Linux x86-64, procure `linux-x86_64`. Para compilar a partir do fonte, consulte as [instruções de compilação](build.md).

Abra o terminal na pasta que contém o executável. No PowerShell, rode:

```powershell
.\luajit.exe -e 'print(6 * 7)'
```

No Linux ou BSD:

```sh
./luajit -e 'print(6 * 7)'
```

Se aparecer `42`, você já executou seu primeiro programa. A opção `-e` lê o código entre aspas. Para um programa maior, use um arquivo.

## 2. Crie o jogo

Salve o texto abaixo como `dados.lua` na mesma pasta. No Windows, confira se o editor não acrescentou `.txt`.

```lua
local faces <const> = 6
local meta = tonumber(arg[1] or "8")
assert(meta and meta % 1 == 0 and meta >= 2 and meta <= 2 * faces,
       "Escolha um número inteiro de 2 a 12")

math.randomseed(os.time())
local a = math.random(1, faces)
local b = math.random(1, faces)
local soma = a + b

print("Dados", a, b)
print("Soma", soma, "Meta", meta)
if soma >= meta then
  print("Você ganhou!")
else
  print("Faltaram " .. (meta - soma) .. " pontos.")
end
```

| O que testar | PowerShell | Linux ou BSD |
|---|---|---|
| Meta padrão de 8 | `.\luajit.exe dados.lua` | `./luajit dados.lua` |
| Vitória garantida | `.\luajit.exe dados.lua 2` | `./luajit dados.lua 2` |
| Só dois seis vencem | `.\luajit.exe dados.lua 12` | `./luajit dados.lua 12` |
| Entrada inválida | `.\luajit.exe dados.lua 13` | `./luajit dados.lua 13` |

`arg[1]` contém o primeiro argumento. `tonumber` converte o texto em número. `assert` interrompe a partida se a meta for inválida. O atributo `<const>` impede que outra linha atribua um novo valor a `faces`.

Duas partidas iniciadas no mesmo segundo podem repetir os dados porque usam a mesma semente. Para reproduzir uma partida durante um teste, troque `os.time()` por `42`.

## 3. Descubra a probabilidade de ganhar

Em vez de lançar os dados milhares de vezes, conte as 36 combinações possíveis. Acrescente estas linhas ao fim de `dados.lua`:

```lua
local vitorias = 0
for primeiro = 1, faces do
  for segundo = 1, faces do
    if primeiro + segundo >= meta then
      vitorias = vitorias + 1
    end
  end
end

local total = faces * faces
print(string.format("Chance: %d/%d (%.2f%%)", vitorias, total,
                    100 * vitorias / total))
```

Com a meta 8, o resultado é `15/36 (41.67%)`. A chance é a mesma em todas as partidas com essa meta, ainda que os dados mudem.

**Desafio.** Experimente dados de oito faces. Mude `faces` para 8 e ajuste o limite exibido na mensagem de erro para 16. A meta 16 deve dar uma vitória em 64 combinações.

## Se algo der errado

* **Erro perto de `<`.** Confira se você abriu o executável deste fork. O LuaJIT original não reconhece `<const>`.
* **Arquivo não encontrado.** Confira a pasta atual com `Get-ChildItem` no PowerShell ou `ls` no Linux e no BSD.
* **O programa termina antes de você ler o resultado.** Execute o comando no terminal já aberto.

Para entender o que acontece quando um laço se repete muitas vezes, siga o [experimento com o compilador JIT](guia-avancado.md).
