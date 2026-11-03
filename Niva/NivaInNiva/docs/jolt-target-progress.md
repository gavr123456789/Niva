# прогресс поддержки jolt

## что сделано

- добавлен target и runtime `jolt`
- `--target=jolt` и `--runtime=jolt` выбирают clojure backend
- clj backend получил `CljTarget.Jolt`
- для jolt не генерируется `(:gen-class)`
- deps для jolt включают `io.github.jolt-lang/jolt-crypto`
- `niva.core` больше не использует `Boolean/toString` и `Collections/shuffle`
- обычный запуск использует `jolt -M -m main`
- сборка использует `jolt build -m main -o niva_jolt`

## проверено

- `niva build`
- `java -jar main.jar build --backend=go`
- тесты `cliArgsTest`
- тесты `compilerTests`
- тесты `cljBackTests`
- smoke проект:
  - `java -jar main.jar build main.niva --target=jolt`
  - `.niva_clj/niva_jolt`
  - `java -jar main.jar run main.niva --target=jolt`

## что не сделано

- watch для jolt не поддержан
- repl для jolt не поддержан
- debug всё ещё рассчитан на jvm и sci
- bind шаблоны не проверяются на совместимость с jolt
- произвольные java jar библиотеки не доступны как на jvm
- нет отдельной схемы для jolt host deps и `:jolt/native`

## следующий шаг

1. сделать отдельный jolt runtime core или дополнить общий core
2. заменить debug ветку для jolt на portable stacktrace
3. добавить проверку bind шаблонов и host типов перед jolt сборкой
4. добавить поддержку `:jolt/native` и `:jolt/provides` в host deps
5. сделать jolt repl на `clojure.main/repl` или через встроенный jolt nrepl
6. сделать watch через простой reload без `clj-reload` или через jolt совместимый loader
