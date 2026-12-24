#!/bin/sh
: <<'usage'
run from the repository directory
./scripts/zig-smoke-check.sh

each case builds a small project with the zig backend
and compares the program output with the expected text
usage

set -eu

project_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
main_jar="$project_root/main.jar"

if [ ! -s "$main_jar" ]; then
  printf '%s\n' "main.jar is missing run niva build first"
  exit 1
fi

tmp_dir=$(mktemp -d)
trap 'rm -rf "$tmp_dir"' EXIT

failures=0

cleanup_case() {
  rm -rf "$1/.niva_zig"
}

check_case() {
  name=$1
  expected_file=$2
  shift 2
  dir="$tmp_dir/$name"
  mkdir -p "$dir"
  cat > "$dir/main.niva"
  printf '%s\n' "case $name"
  if ! (cd "$dir" && java -jar "$main_jar" run main.niva --backend=zig "$@" > out.txt 2> err.txt); then
    printf '%s\n' "build or run failed for $name"
    cat "$dir/err.txt"
    failures=$((failures + 1))
    return
  fi
  if ! diff -u "$expected_file" "$dir/out.txt"; then
    failures=$((failures + 1))
    cleanup_case "$dir"
    return
  fi
  cleanup_case "$dir"
  printf '%s\n' "ok"
}

check_error_case() {
  name=$1
  dir="$tmp_dir/$name"
  mkdir -p "$dir"
  cat > "$dir/main.niva"
  printf '%s\n' "case $name"
  if (cd "$dir" && java -jar "$main_jar" run main.niva --backend=zig > out.txt 2> err.txt); then
    printf '%s\n' "expected exit failure for $name"
    failures=$((failures + 1))
    cleanup_case "$dir"
    return
  fi
  if [ -s "$dir/out.txt" ]; then
    printf '%s\n' "unexpected stdout for $name"
    cat "$dir/out.txt"
    failures=$((failures + 1))
    cleanup_case "$dir"
    return
  fi
  cleanup_case "$dir"
  printf '%s\n' "ok"
}

cat > "$tmp_dir/expected.basics" <<'EOF'
42
hello
3.5
true
e
42
EOF
check_case basics "$tmp_dir/expected.basics" <<'EOF'
Unit main -> Unit = [
  42 echo
  "hello" echo
  3.5 echo
  true echo
  (101 toChar) echo
  (42 toString) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.lists" <<'EOF'
3
4
EOF
check_case lists "$tmp_dir/expected.lists" <<'EOF'
Unit main -> Unit = [
  items::mut List(Int) = {}!
  items add: 1
  items add: 2
  mut sum = 0
  mut i = 0
  [i < items count] whileTrue: [
    sum <- sum + (items at: i)
    i <- i + 1
  ]
  sum echo
  items add: 4
  (items at: 2) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.union" <<'EOF'
12
0
rex2
4
EOF
check_case union "$tmp_dir/expected.union" <<'EOF'
union Shape =
| Rectangle width: Int height: Int
| Circle radius: Int
| Dot

Shape area -> Int =
| this
| Rectangle => width * height
| Circle => radius * radius * 3
| Dot => 0

union Animal name: String age: mut Int =
| Dog
| Bird wings: Int

Animal label -> String = name

mut Animal rename: String -> Unit = [
  name <- rename
]

mut Animal grow -> Unit = [
  age <- age + 1
]

Unit main -> Unit = [
  s::Shape = Circle radius: 2
  (s area) echo
  d::Shape = Dot
  (d area) echo
  a::mut Animal = Dog name: "rex" age: 3
  a rename: "rex2"
  (a name) echo
  a grow
  (a age) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.errors" <<'EOF'
7
1
17
EOF
check_case errors "$tmp_dir/expected.errors" <<'EOF'
errordomain MyError =
| Bad text: String
| Ugly code: Int

Unit risky -> Int!{Bad Ugly} = [
  (Ugly code: 7) throw
  ^ 1
]

Unit calm -> Int!{Bad Ugly} = [
  ^ () risky try
]

Unit main -> Unit = [
  v = | () risky
       | Bad => [it text echo
                 0]
       | Ugly => [it code echo
                  1]
       |=> [it]
  v echo
  w = | () calm
       | Bad => [0]
       | Ugly => [it code + 10]
       |=> [it]
  w echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.enums" <<'EOF'
2
1
EOF
check_case enums "$tmp_dir/expected.enums" <<'EOF'
enum Color = Red | Green | Blue

Unit main -> Unit = [
  c = Color.Green
  | c
  | Color.Red => [1 echo]
  | Color.Green => [2 echo]
  | Color.Blue => [3 echo]
  r = Color.Red
  | r
  | Color.Red => [1 echo]
  | Color.Green => [2 echo]
  | Color.Blue => [3 echo]
  ()
]

() main
EOF

cat > "$tmp_dir/expected.args" <<'EOF'
hello
2
EOF
check_case args "$tmp_dir/expected.args" '--args=hello world' <<'EOF'
Unit main -> Unit = [
  args = Compiler cliArgs
  (args first) echo
  (args count) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.generr" <<'EOF'
boom
0
boom
1
EOF
check_case generr "$tmp_dir/expected.generr" <<'EOF'
Unit risky -> Int! = [
  Error throwWithMsg: "boom"
  ^ 1
]

Unit safe -> Int! = [
  ^ () risky try
]

Unit main -> Unit = [
  v = | () risky
       | Error => [it toString echo
                   0]
       |=> [999]
  v echo
  w = | () safe
       | Error => [it toString echo
                   1]
       |=> [999]
  w echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.nullable" <<'EOF'
42
42
1
boom
EOF
check_case nullable "$tmp_dir/expected.nullable" <<'EOF'
errordomain MyError =
| Bad

Unit risky -> Unit!{MyError} = [
  (Bad) throw
]

Unit genericRisky -> Unit! = [
  Error throwWithMsg: "boom"
]

Unit main -> Unit = [
  value::Int? = 42
  | value
  | null => [0 echo]
  |=> [value echo]
  (value try) echo
  | () risky
  | Bad => [1 echo]
  |=> [2 echo]
  | () genericRisky
  | Error => [it toString echo]
  |=> ["no" echo]
  ()
]

() main
EOF

cat > "$tmp_dir/expected.nullptr" <<'EOF'
2
EOF
cat > "$tmp_dir/expected.setBasics" <<'EOF'
2
true
false
4
true
1
EOF
check_case setBasics "$tmp_dir/expected.setBasics" <<'EOF'
Unit main -> Unit = [
  s::mut Set(Int) = #()!
  s add: 1
  s add: 2
  s add: 2
  (s count) echo
  (s contains: 2) echo
  (s contains: 5) echo
  s2 = #(3, 4)
  big = s + s2
  (big count) echo
  (s remove: 1) echo
  l = s toList
  (l count) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.mapBasics" <<'EOF'
2
true
false
1
2
2
false
EOF
check_case mapBasics "$tmp_dir/expected.mapBasics" <<'EOF'
Unit main -> Unit = [
  m::mut Map(String, Int) = #{}!
  m at: "a" put: 1
  m at: "b" put: 2
  (m count) echo
  (m containsKey: "a") echo
  (m containsKey: "z") echo
  v = m at: "a"
  r = | v
    | null => [0]
    |=> [v orPANIC]
  r echo
  (m keys count) echo
  (m values count) echo
  (m isEmpty) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.setIterFilter" <<'EOF'
6
2
false
EOF
check_case setIterFilter "$tmp_dir/expected.setIterFilter" <<'EOF'
Unit main -> Unit = [
  s = #(1, 2, 3)
  mut sum = 0
  s forEach: [it -> sum <- sum + it]
  (sum toString) echo
  big = s filter: [it -> it > 1]
  (big count) echo
  (big contains: 1) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.mapIter" <<'EOF'
3
2
EOF
check_case mapIter "$tmp_dir/expected.mapIter" <<'EOF'
Unit main -> Unit = [
  m = #{"a" 1 "b" 2}
  mut total = 0
  m forEach: [key value -> total <- total + value]
  (total toString) echo
  mut keysSeen = 0
  m forEach: [key value -> keysSeen <- keysSeen + 1]
  (keysSeen toString) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.generics" <<'EOF'
42
7
1
2
hi
EOF
check_case generics "$tmp_dir/expected.generics" <<'EOF'
type Box(T)
  value: T

type Pair(A, B)
  first: A
  second: List(B)

Box(T) tGet(other): T = other

T pick(other): T = other

Unit main -> Unit = [
  b::Box(Int) = Box value: 42
  (b value) echo
  r = b tGet: 7
  r echo
  p::Pair(Int, String) = Pair first: 1 second: {"a" "b"}
  (p first) echo
  (p second count) echo
  m::mut Box(String) = Box value: "hi"
  (m value) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.nullableSetMap" <<'EOF'
2
0
EOF
check_case nullableSetMap "$tmp_dir/expected.nullableSetMap" <<'EOF'
Unit main -> Unit = [
  base::mut Set(Int) = #()!
  base add: 7
  s::Set?(Int) = base
  base add: 8
  r = | s
    | null => [0]
    |=> [(s orPANIC) count]
  r echo
  m::Map?(String, Int) = null
  r2 = | m
    | null => [0]
    |=> [(m orPANIC) count]
  r2 echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.nullableList" <<'EOF'
2
2
2
EOF
check_case nullableList "$tmp_dir/expected.nullableList" <<'EOF'
Unit main -> Unit = [
  items::mut List(Int) = {}!
  items add: 1
  l::List?(Int) = items
  items add: 2
  n = l orPANIC
  n count echo
  r = | l
    | null => [0]
    |=> [(l orPANIC) count]
  r echo
  m::mut List?(Int) = null
  m <- items
  q = m orPANIC
  q count echo
  ()
]

() main
EOF

check_case nullptr "$tmp_dir/expected.nullptr" <<'EOF'
type Counter
  value: mut Int

mut Counter bump -> Unit = [
  value <- value + 1
]

Unit bumpCounter: mut Counter -> Unit = [
  bumpCounter bump
]

Unit main -> Unit = [
  a::Counter? = Counter value: 1
  b::Counter? = a
  () bumpCounter: (a orPANIC)
  result = | b
    | null => [0]
    |=> [b value]
  result echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.matchexpr" <<'EOF'
43
44
0
42
EOF
check_case matchexpr "$tmp_dir/expected.matchexpr" <<'EOF'
Unit main -> Unit = [
  value::Int? = 42
  r = | value
       | null => [0]
       | 42 => [(value try) + 1]
       |=> [value + 2]
  r echo
  (r + 1) echo
  empty::Int? = null
  q = | empty
       | null => [0]
       |=> [empty + 5]
  q echo
  (value orPANIC) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.nullerr" <<'EOF'
5
1
2
EOF
check_case nullerr "$tmp_dir/expected.nullerr" <<'EOF'
errordomain MyError =
| Bad

Unit badThrow -> Unit!{Bad} = [
  (Bad) throw
]

Unit badInt -> Int!{Bad} = [
  (Bad) throw
]

Unit unitOk -> Unit?!{Bad} = [
  doThrow::mut Bool = false
  doThrow ifTrue: [() badThrow try]
  ^ ()
]

Unit intOk -> Int?!{Bad} = [
  doThrow::mut Bool = false
  doThrow ifTrue: [() badInt try]
  ^ 5
]

Unit unitProp -> Unit?!{Bad} = [
  () badThrow try
]

Unit intProp -> Int?!{Bad} = [
  () badInt try
]

Unit main -> Unit = [
  () unitOk orPANIC
  value = (() intOk orPANIC)
  value echo
  a = | () unitProp
       | Bad => [1]
       |=> [0]
  a echo
  b = | () intProp
       | Bad => [2]
       |=> [it]
  (b orPANIC) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.valueErrorMatch" <<'EOF'
1
2
EOF
check_case valueErrorMatch "$tmp_dir/expected.valueErrorMatch" <<'EOF'
errordomain MyError =
| Bad

enum Color = Red | Green

Unit ok -> Color!{MyError} = [
  doThrow::Bool = false
  doThrow ifTrue: [(Bad) throw]
  ^ Color.Red
]

Unit bad -> Color!{MyError} = [
  (Bad) throw
]

Unit main -> Unit = [
  r = | () ok
       | Color.Red => [1]
       | Bad => [2]
       |=> [0]
  r echo
  | () bad
  | Color.Red => [9 echo]
  | Bad => [2 echo]
  |=> [8 echo]
  ()
]

() main
EOF

cat > "$tmp_dir/expected.mutErrCell" <<'EOF'
2
EOF
check_case mutErrCell "$tmp_dir/expected.mutErrCell" <<'EOF'
errordomain MyError =
| Bad text: String

Unit make -> List(Int)!{MyError} = [
  doThrow::Bool = false
  doThrow ifTrue: [(Bad text: "oops") throw]
  ^ {1}
]

Unit main -> Unit!{MyError} = [
  x::mut List(Int) = () make
  x add: 2
  (x count) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.generrReturn" <<'EOF'
0
EOF
check_case generrReturn "$tmp_dir/expected.generrReturn" <<'EOF'
Unit risky -> Int! = [
  ^ Error throwWithMsg: "boom"
]

Unit main -> Unit = [
  r = | () risky
       | Error => [0]
       |=> [1]
  r echo
  ()
]

() main
EOF

check_error_case entryDomainError <<'EOF'
errordomain MyError =
| Bad text: String

Unit main -> Unit!{MyError} = [
  (Bad text: "oops") throw
]

() main
EOF

check_error_case entryGenericError <<'EOF'
Unit main -> Unit! = [
  Error throwWithMsg: "boom"
]

() main
EOF

cat > "$tmp_dir/expected.toStringEcho" <<'EOF'
Person { name: "ada", age: 3 }
Person { name: "ada", age: 3 }
{1, 2}
#(1, 2)
#{"a": 1}
Circle { radius: 5 }
Counter { value: 3 }
Red
null
Person { name: "ada", age: 3 }
EOF
check_case toStringEcho "$tmp_dir/expected.toStringEcho" <<'EOF'
type Person name: String age: Int

type Counter value: Int

union Shape =
| Circle radius: Int
| Dot

enum Color = Red | Green

Unit main -> Unit = [
  p = Person name: "ada" age: 3
  p echo
  (p toString) echo
  {1, 2} echo
  #(1, 2) echo
  #{"a" 1} echo
  (Circle radius: 5) echo
  c = Counter value: 3
  c echo
  Color.Red echo
  n::Int? = null
  n echo
  maybe::Person? = p
  maybe echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.stringBuilder" <<'EOF'
3
ab

hello
EOF
check_case stringBuilder "$tmp_dir/expected.stringBuilder" <<'EOF'
Unit main -> Unit = [
  b = StringBuilder new
  b append: "a"
  b appendLine: "b"
  (b count) echo
  (b toString) echo
  c = StringBuilder new
  c appendLine: "hello"
  (c toString trim) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.pureStructs" <<'EOF'
3
4
EOF
check_case pureStructs "$tmp_dir/expected.pureStructs" <<'EOF'
type Pair a: Int b: Int

Unit main -> Unit = [
  items = {(Pair a: 1 b: 2), (Pair a: 3 b: 4)}
  p = items at: 1
  (p a) echo
  (p b) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.genericUnion" <<'EOF'
42
bad
EOF
check_case genericUnion "$tmp_dir/expected.genericUnion" <<'EOF'
union Result(T) =
| Ok value: T
| Baad x: T

Unit showInt -> Unit = [
  r = Ok value: 42
  | r
  | Ok => [r value echo]
  | Baad => [r x echo]
]

Unit showText -> Unit = [
  r = Baad x: "bad"
  | r
  | Ok => [r value echo]
  | Baad => [r x echo]
]

Unit main -> Unit = [
  () showInt
  () showText
  ()
]

() main
EOF

cat > "$tmp_dir/expected.genericUnionCommon" <<'EOF'
1
two
EOF
check_case genericUnionCommon "$tmp_dir/expected.genericUnionCommon" <<'EOF'
union Pair(T) tag: T =
| One
| Two

Unit showInt -> Unit = [
  p = One tag: 1
  | p
  | One => [p tag echo]
  | Two => [0 echo]
]

Unit showText -> Unit = [
  p = Two tag: "two"
  | p
  | One => [p tag echo]
  | Two => [p tag echo]
]

Unit main -> Unit = [
  () showInt
  () showText
  ()
]

() main
EOF

cat > "$tmp_dir/expected.collectionEquality" <<'EOF'
true
false
true
true
false
true
false
true
EOF
check_case collectionEquality "$tmp_dir/expected.collectionEquality" <<'EOF'
type Pair a: Int b: Int

Unit main -> Unit = [
  a = {1, 2}
  b = {1, 2}
  c = {1, 3}
  (a == b) echo
  (a == c) echo
  (a != c) echo
  sa = #("x")
  sb = #("x")
  sc = #("y")
  (sa == sb) echo
  (sa == sc) echo
  ma = #{"k" {1}}
  mb = #{"k" {1}}
  mc = #{"k" {2}}
  (ma == mb) echo
  (ma == mc) echo
  pa = {(Pair a: 1 b: 2)}
  pb = {(Pair a: 1 b: 2)}
  (pa == pb) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.lambdaValue" <<'EOF'
3
5
EOF
check_case lambdaValue "$tmp_dir/expected.lambdaValue" <<'EOF'
Int apply(f): [Int -> Int] = f a: 4

Unit main -> Unit = [
  f = [a::Int -> a + 1]
  (f a: 2) echo
  (1 apply: f) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.lambdaCapture" <<'EOF'
5
EOF
check_case lambdaCapture "$tmp_dir/expected.lambdaCapture" <<'EOF'
Unit main -> Unit = [
  offset = 3
  ([a::Int -> a + offset] a: 2) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.lambdaCapturedValue" <<'EOF'
5
EOF
check_case lambdaCapturedValue "$tmp_dir/expected.lambdaCapturedValue" <<'EOF'
Unit main -> Unit = [
  offset = 3
  f = [a::Int -> a + offset]
  (f a: 2) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.lambdaCapturedScalarWrite" <<'EOF'
5
EOF
check_case lambdaCapturedScalarWrite "$tmp_dir/expected.lambdaCapturedScalarWrite" <<'EOF'
Unit main -> Unit = [
  mut total = 0
  add::[Int -> Unit] = [a::Int -> total <- total + a]
  add a: 2
  add a: 3
  total echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.lambdaCapturedListRebind" <<'EOF'
9
EOF
check_case lambdaCapturedListRebind "$tmp_dir/expected.lambdaCapturedListRebind" <<'EOF'
Unit main -> Unit = [
  items::mut List(Int) = {1}
  other::mut List(Int) = {9}
  swap::[ -> Unit] = [ -> items <- other
                       ()]
  swap do
  (items at: 0) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.lambdaCapturedFieldWrite" <<'EOF'
6
EOF
check_case lambdaCapturedFieldWrite "$tmp_dir/expected.lambdaCapturedFieldWrite" <<'EOF'
type Counter
  value: mut Int

mut Counter bump: Int -> Unit = [
  f = [
    bumped = value + bump
    value <- bumped
    ()
  ]
  f do
  ()
]

Unit main -> Unit = [
  c::mut Counter = Counter value: 1
  c bump: 5
  (c value) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.lambdaNested" <<'EOF'
25
7
EOF
check_case lambdaNested "$tmp_dir/expected.lambdaNested" <<'EOF'
Unit main -> Unit = [
  base = 10
  makeAdder::[Int -> [Int -> Int]] = [n::Int -> [a::Int -> a + n + base]]
  addTen = makeAdder a: 10
  (addTen a: 5) echo
  mut total = 0
  outer::[Int -> [Int -> Unit]] = [n::Int -> [a::Int -> total <- total + n + a]]
  inner = outer a: 3
  inner a: 4
  total echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.lambdaComputedCallee" <<'EOF'
105
4
EOF
check_case lambdaComputedCallee "$tmp_dir/expected.lambdaComputedCallee" <<'EOF'
Unit main -> Unit = [
  inc = [a::Int -> a + 1]
  dbl = [a::Int -> a * 2]
  makeAdder::[Int -> [Int -> Int]] = [n::Int -> [a::Int -> a + n]]
  r = (makeAdder a: 100) a: 5
  r echo
  flag = true
  pick = | flag
          | true => inc
          |=> dbl
  q = (pick a: 3)
  q echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.destructure" <<'EOF'
14
EOF
check_case destructure "$tmp_dir/expected.destructure" <<'EOF'
type Point
  x: Int
  y: Int

Unit main -> Unit = [
  p = Point x: 3 y: 4
  {x y} = p
  {a = x, b = y} = p
  (x + y + a + b) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.topLevelState" <<'EOF'
4
EOF
check_case topLevelState "$tmp_dir/expected.topLevelState" <<'EOF'
mut counter = 0

Unit applyTwice(f): [Int -> Unit] = [
  f a: 1
  f a: 1
  ()
]

Unit main -> Unit = [
  ()
]

bump = [a::Int -> counter <- counter + a]
() applyTwice: bump
() applyTwice: bump
counter echo

() main
EOF

check_bind_case() {
  name=$1
  expected_file=$2
  provider_name=$3
  manifest=$4
  shift 4
  dir="$tmp_dir/$name"
  mkdir -p "$dir"
  cat > "$dir/main.niva"
  cp "$tmp_dir/$provider_name" "$dir/$provider_name"
  printf '%s\n' "$manifest" > "$dir/niva.bindings"
  printf '%s\n' "case $name"
  if ! (cd "$dir" && java -jar "$main_jar" run main.niva --backend=zig "$@" > out.txt 2> err.txt); then
    printf '%s\n' "build or run failed for $name"
    cat "$dir/err.txt"
    failures=$((failures + 1))
    return
  fi
  if ! diff -u "$expected_file" "$dir/out.txt"; then
    failures=$((failures + 1))
    cleanup_case "$dir"
    return
  fi
  cleanup_case "$dir"
  printf '%s\n' "ok"
}

cat > "$tmp_dir/provider-bindEmit.niva" <<'EOF'
type Files

constructor Files write(path): String content: String -> Unit =
  Bind imports: #("std") emit: "std.Io.Dir.cwd().writeFile(core.app_io, .{ .sub_path = $0, .data = $1 }) catch @panic(\"write failed\")"

constructor Files read(path): String -> String =
  Bind imports: #("std") emit: "std.Io.Dir.cwd().readFileAlloc(core.app_io, $0, core.alloc, .limited(1 << 26)) catch @panic(\"read failed\")"
EOF

cat > "$tmp_dir/provider-bindByName.niva" <<'EOF'
type Files
type Clock

constructor Files write(path): String content: String -> Unit =
  Bind pkg: "fs" name: "writeFile"

constructor Files read(path): String -> String =
  Bind pkg: "fs" name: "readFile"

constructor Files exists(path): String -> Bool =
  Bind pkg: "fs" name: "exists"

constructor Clock nanoTime -> Long =
  Bind pkg: "time" name: "nanoTime"
EOF

cat > "$tmp_dir/expected.bindEmit" <<'EOF'
hello emit
EOF
check_bind_case bindEmit "$tmp_dir/expected.bindEmit" provider-bindEmit.niva "zig|binds.bind|provider-bindEmit.niva" <<'EOF'
Unit main -> Unit = [
  Files write: "out.txt" content: "hello emit"
  text = Files read: "out.txt"
  text echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.bindByName" <<'EOF'
data by name
true
false
true
EOF
check_bind_case bindByName "$tmp_dir/expected.bindByName" provider-bindByName.niva "zig|binds.bind|provider-bindByName.niva" <<'EOF'
Unit main -> Unit = [
  Files write: "b.txt" content: "data by name"
  text = Files read: "b.txt"
  text echo
  (Files exists: "b.txt") echo
  (Files exists: "nope.txt") echo
  t1 = Clock nanoTime
  t2 = Clock nanoTime
  (t2 >= t1) echo
  ()
]

() main
EOF

cat > "$tmp_dir/provider-bindError.niva" <<'EOF'
errordomain FsError =
| ReadError message: String

type Files
type Sha256

constructor Files write(path): String content: String -> Unit =
  Bind imports: #("std") emit: "std.Io.Dir.cwd().writeFile(core.app_io, .{ .sub_path = $0, .data = $1 }) catch @panic(\"write failed\")"

constructor Files readSafe(path): String -> String!{ReadError} =
  Bind pkg: "fs" name: "readFileSafe"

constructor Files dropLike(path): String -> Unit!{ReadError} =
  Bind pkg: "fs" name: "readFileSafe"

constructor Files readGeneric(path): String -> String!Error =
  Bind pkg: "fs" name: "readFileSafe"

constructor Files readString(path): String -> String!{ReadError} =
  Bind pkg: "fs" name: "readFileSafe" asString: true

constructor Sha256 digest(text): String -> String =
  Bind pkg: "hash" name: "sha256"
EOF

cat > "$tmp_dir/expected.bindErrorResult" <<'EOF'
payload
FileNotFound
1
0
2
payload
EOF
check_bind_case bindErrorResult "$tmp_dir/expected.bindErrorResult" provider-bindError.niva "zig|binds.bind|provider-bindError.niva" <<'EOF'
Unit main -> Unit = [
  Files write: "in.txt" content: "payload"
  r1 = | (Files readSafe: "in.txt")
       | ReadError => ["err"]
       |=> [it]
  r1 echo
  r2 = | (Files readSafe: "nope.txt")
       | ReadError => [it message]
       |=> ["ok"]
  r2 echo
  u = | (Files dropLike: "missing.txt")
      | ReadError => [1]
      |=> [0]
  u echo
  uHit = | (Files dropLike: "in.txt")
       | ReadError => [1]
       |=> [0]
  uHit echo
  g = | (Files readGeneric: "nope.txt")
       | Error => [2]
       |=> [0]
  g echo
  s = | (Files readString: "in.txt")
       | ReadError => ["err"]
       |=> [it]
  s echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.bindHash" <<'EOF'
2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824
EOF
check_bind_case bindHash "$tmp_dir/expected.bindHash" provider-bindError.niva "zig|binds.bind|provider-bindError.niva" <<'EOF'
Unit main -> Unit = [
  digest = Sha256 digest: "hello"
  digest echo
  ()
]

() main
EOF

cat > "$tmp_dir/provider-bindProcess.niva" <<'EOF'
errordomain ProcessError =
| RunError message: String

type ProcessRunner

constructor ProcessRunner run(command): List(String) -> Int!{ProcessError} =
  Bind imports: #("std") emit: "core.bind_process_run($0.items)" asExitCode: true
EOF

cat > "$tmp_dir/expected.bindProcessExitCode" <<'EOF'
3

0
7
EOF
check_bind_case bindProcessExitCode "$tmp_dir/expected.bindProcessExitCode" provider-bindProcess.niva "zig|process.bind|provider-bindProcess.niva" <<'EOF'
Unit main -> Unit = [
  code = | (ProcessRunner run: {"sh" "-c" "exit 3"})
          | RunError => [-1]
          |=> [it]
  code echo
  okCode = | (ProcessRunner run: {"echo"})
            | RunError => [-2]
            |=> [it]
  okCode echo
  dead = | (ProcessRunner run: {"definitely-missing-binary-xyz"})
          | RunError => [7]
          |=> [0]
  dead echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.stringHelpers" <<'EOF'
HELLO
world
cba
hi
ababab
a|b|c
true
true
true
lo
hel
llo
hel
42
2.5
7
1.5
ab...
a + c
llo
ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad
aGVsbG8=
hello
a
 b
 c  
EOF
check_case stringHelpers "$tmp_dir/expected.stringHelpers" <<'EOF'
Unit main -> Unit = [
  ("hello" uppercase) echo
  ("WORLD" lowercase) echo
  ("abc" reversed) echo
  ("  hi  " trim) echo
  ("ab" repeat: 3) echo
  (("a,b,c" split: ",") joinWith: "|") echo
  ("hello" contains: "ell") echo
  ("hello" startsWith: "he") echo
  ("hello" endsWith: "lo") echo
  ("hello" substringAfter: "l") echo
  ("hello" substringBeforeLast: "l") echo
  ("hello" drop: 2) echo
  ("hello" dropLast: 2) echo
  ("42" toInt) echo
  ("2.5" toDouble) echo
  ("xx" toIntOr: 7) echo
  ("nope" toDoubleOr: 1.5) echo
  ("abc" truncate: 2) echo
  ("a b c" replace: "b" with: "+") echo
  ("hello world" slice: (2 .. 4)) echo
  ("abc" sha256) echo
  ("hello" encodeBase64) echo
  ("aGVsbG8=" decodeBase64) echo
  ("  a\n   b\n   c  " trimIndent) echo
  ()
]

() main
EOF

cat > "$tmp_dir/provider-gc.niva" <<'EOF'
type Gc

constructor Gc collect -> Unit =
  Bind imports: #() emit: "gc.gcollect()"
EOF

cat > "$tmp_dir/expected.splitAfterGc" <<'EOF'
alpha|beta|gamma
beta
EOF
check_bind_case splitAfterGc "$tmp_dir/expected.splitAfterGc" provider-gc.niva "zig|gc.bind|provider-gc.niva" <<'EOF'
Unit makeParts -> List(String) = [
  source = "alpha" + "-beta" + "-gamma"
  ^ source split: "-"
]

Unit main -> Unit = [
  parts = () makeParts
  Gc collect
  (parts joinWith: "|") echo
  Gc collect
  (parts at: 1) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.listHelpers" <<'EOF'
{3, 1}
{2, 2}
{1, 2, 2}
{3, 1, 2}
3-1-2-2
{3, 1, 2, 2}
3
{1, 2, 2, 3}
4
{0, 1, 2, 9, 8}
true
3
EOF
check_case listHelpers "$tmp_dir/expected.listHelpers" <<'EOF'
Unit main -> Unit = [
  l = {3 1 2 2}
  (l take: 2) echo
  (l takeLast: 2) echo
  (l drop: 1) echo
  (l dropLast: 1) echo
  (l joinWith: "-") echo
  (l toList) echo
  ((l toSet) count) echo
  ({1 2} + {2 3}) echo
  (l shuffled count) echo
  m::mut List(Int) = {1 2}!
  m addFirst: 0
  m addAll: {9 8}
  m echo
  m clear
  m isEmpty echo
  (({1 2 3 4 5} chunked: 2) count) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.intCharRanges" <<'EOF'
6
4
6.5
6
true
false
false
true
65
B
true
false
true
a
true
true
true
true
false
false
EOF
check_case intCharRanges "$tmp_dir/expected.intCharRanges" <<'EOF'
Unit main -> Unit = [
  x = 5
  (x inc) echo
  (x dec) echo
  ((x toDouble) + 1.5) echo
  ((x toLong) + 1) echo
  r = 2 .. 4
  (r contains: 3) echo
  r isEmpty echo
  r2 = 0 ..< 3
  r2 isEmpty echo
  (r2 contains: 2) echo
  a = "A" first
  a code echo
  a inc echo
  a isLetter echo
  a isDigit echo
  a isUpperCase echo
  (a lowercaseChar) echo
  ((" " first) isWhitespace) echo
  (("5" first) isDigit) echo
  (("z" first) isLetterOrDigit) echo
  cr = ("a" first) .. ("c" first)
  (cr contains: "b" first) echo
  cr isEmpty echo
  ((1 .. 3) isEmpty) echo
  ()
]

() main
EOF

cat > "$tmp_dir/expected.nestedUnion" <<'EOF'
circle
red
10
rect
blue
solid
grey
is circle
EOF
check_case nestedUnion "$tmp_dir/expected.nestedUnion" <<'PROGEOF'
union Shape color: String =
| Circle radius: Int
| Rect width: Int height: Int

union ColoredShape color: String =
| Solid
| ^Shape

ColoredShape kind -> String =
| this
| Circle => "circle"
| Rect => "rect"
| Solid => "solid"

Shape area -> Int =
| this
| Circle => radius
| Rect => width * height

Unit main -> Unit = [
  a::ColoredShape = Circle color: "red" radius: 3
  (a kind) echo
  (a color) echo
  s::Shape = Rect color: "blue" width: 2 height: 5
  (s area) echo
  c::ColoredShape = s
  (c kind) echo
  (c color) echo
  b::ColoredShape = Solid color: "grey"
  (b kind) echo
  (b color) echo
  k = | a
     | Circle => "is circle"
     | Rect => "is rect"
     | Solid => "is solid"
  k echo
  ()
]

() main
PROGEOF

cat > "$tmp_dir/expected.ctorCall" <<'EOF'
0
6
7
0
EOF
check_case ctorCall "$tmp_dir/expected.ctorCall" <<'PROGEOF'
type Point x: Int y: Int

constructor Point zero -> Point = [
  ^ Point x: 0 y: 0
]

constructor Point shifted(base): Int -> Point = [
  ^ Point x: base + 1 y: 2
]

type Counter base: Int value: mut Int

constructor Counter make(base): Int -> Counter = [
  ^ Counter base: base value: 0
]

Unit main -> Unit = [
  p = Point zero
  (p x) echo
  q = Point shifted: 5
  (q x) echo
  c = Counter make: 7
  (c base) echo
  (c value) echo
  ()
]

() main
PROGEOF

cat > "$tmp_dir/expected.generrThrow" <<'EOF'
core_Error
0
stopped
1
EOF
check_case generrThrow "$tmp_dir/expected.generrThrow" <<'PROGEOF'
Unit risky -> Int! = [
  Error throw
  ^ 1
]

Unit stop -> Unit! = [
  Error throw
]

Unit main -> Unit = [
  v = | () risky
       | Error => [it toString echo
                   0]
       |=> [999]
  v echo
  w = | () stop
       | Error => ["stopped" echo
                   1]
       |=> [2 echo]
  w echo
  ()
]

() main
PROGEOF

# compiler runtime binds against the real repo providers
# one case for files and dirs plus the process exit code

mkdir -p "$tmp_dir/bindIoRuntime/libs/binds"
cp "$project_root/libs/binds/io.niva" "$tmp_dir/bindIoRuntime/libs/binds/io.niva"
cp "$project_root/libs/binds/okio-zig.niva" "$tmp_dir/bindIoRuntime/libs/binds/okio-zig.niva"
printf '%s\n' "zig|libs.binds.okio.bind|libs/binds/okio-zig.niva" > "$tmp_dir/bindIoRuntime/niva.bindings"
cat > "$tmp_dir/expected.bindIoRuntime" <<'EOF'
smoke io
true
1
2
true
false
8
smoke io
smoke io
false
false
f.txt
f.txt
.
1
3
EOF

cat > "$tmp_dir/bindIoRuntime/main.niva" <<'EOF'
Unit main -> Unit = [
  FileSystem write: "f.txt" toPath content: "smoke io"
  (FileSystem read: "f.txt" toPath) echo
  (FileSystem exists: "f.txt" toPath) echo
  FileSystem createDirectories: "d1/d2" toPath
  FileSystem write: "d1/d2/g.txt" toPath content: "g"
  ((FileSystem list: "d1" toPath) count) echo
  ((FileSystem listRecursively: "d1" toPath) count) echo
  m = FileSystem metadata: "f.txt" toPath
  (m isRegularFile) echo
  (m isDirectory) echo
  (m size orPANIC) echo
  FileSystem copyFrom: "f.txt" toPath to: "h.txt" toPath
  (FileSystem read: "h.txt" toPath) echo
  FileSystem moveFrom: "h.txt" toPath to: "i.txt" toPath
  (FileSystem read: "i.txt" toPath) echo
  FileSystem delete: "i.txt" toPath
  (FileSystem exists: "i.txt" toPath) echo
  FileSystem deleteRecursively: "d1" toPath
  (FileSystem exists: "d1" toPath) echo
  p = "f.txt" toPath
  (p name) echo
  ((p normalized) toString) echo
  ((p parent) toString) echo
  (p segments count) echo
  code = ProcessRunner run: {"sh" "-c" "exit 3"} dir: null
  code echo
  ()
]

() main
EOF

printf '%s\n' "case bindIoRuntime"
if ! (cd "$tmp_dir/bindIoRuntime" && java -jar "$main_jar" run main.niva --backend=zig > out.txt 2> err.txt); then
  printf '%s\n' "build or run failed for bindIoRuntime"
  cat "$tmp_dir/bindIoRuntime/err.txt"
  failures=$((failures + 1))
else
  if ! diff -u "$tmp_dir/expected.bindIoRuntime" "$tmp_dir/bindIoRuntime/out.txt"; then
    failures=$((failures + 1))
  fi
  printf '%s\n' "ok"
fi
cleanup_case "$tmp_dir/bindIoRuntime"

# one case for time hash and env through the system module

mkdir -p "$tmp_dir/bindSystemHash/libs/binds"
cp "$project_root/libs/binds/simgleTime-zig.niva" "$tmp_dir/bindSystemHash/libs/binds/simgleTime-zig.niva"
cp "$project_root/libs/binds/hash-zig.niva" "$tmp_dir/bindSystemHash/libs/binds/hash-zig.niva"
printf '%s\n' "zig|libs.binds.simgleTime.bind|libs/binds/simgleTime-zig.niva" > "$tmp_dir/bindSystemHash/niva.bindings"
printf '%s\n' "zig|libs.binds.hash.bind|libs/binds/hash-zig.niva" >> "$tmp_dir/bindSystemHash/niva.bindings"
cat > "$tmp_dir/expected.bindSystemHash" <<'EOF'
true
true
2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824
true
true
EOF

cat > "$tmp_dir/bindSystemHash/main.niva" <<'EOF'
Unit main -> Unit = [
  t = System currentTimeMillis
  (t > 0) echo
  n1 = System nanoTime
  n2 = System nanoTime
  (n2 >= n1) echo
  (Sha256 digest: "hello") echo
  ((System getEnv: "PATH") isEmpty not) echo
  ((System getEnv: "NIVA_SMOKE_MISSING_ENV") == "") echo
  ()
]

() main
EOF

printf '%s\n' "case bindSystemHash"
if ! (cd "$tmp_dir/bindSystemHash" && java -jar "$main_jar" run main.niva --backend=zig > out.txt 2> err.txt); then
  printf '%s\n' "build or run failed for bindSystemHash"
  cat "$tmp_dir/bindSystemHash/err.txt"
  failures=$((failures + 1))
else
  if ! diff -u "$tmp_dir/expected.bindSystemHash" "$tmp_dir/bindSystemHash/out.txt"; then
    failures=$((failures + 1))
  fi
  printf '%s\n' "ok"
fi
cleanup_case "$tmp_dir/bindSystemHash"

cat > "$tmp_dir/expected.lambdaStringCapture" <<'EOF'
hi
true
false
EOF
check_case lambdaStringCapture "$tmp_dir/expected.lambdaStringCapture" <<'PROGEOF'
Unit main -> Unit = [
  sep = "!"
  wrap::[String -> String] = [s::String -> s]
  (wrap s: "hi") echo
  tagged::[String -> Bool] = [s::String -> s == sep]
  (tagged s: "!") echo
  (tagged s: "x") echo
  ()
]

() main
PROGEOF

cat > "$tmp_dir/expected.lambdaNestedSameArg" <<'EOF'
103
10
EOF
check_case lambdaNestedSameArg "$tmp_dir/expected.lambdaNestedSameArg" <<'PROGEOF'
Unit main -> Unit = [
  base = 100
  f::[Int -> [Int -> Int]] = [a::Int -> [a::Int -> a + base]]
  g = f a: 5
  (g a: 3) echo
  h::[Int -> Int] = [a::Int -> [a::Int -> a + 1] a: a]
  (h a: 9) echo
  ()
]

() main
PROGEOF

mkdir -p "$tmp_dir/nullableHelpers/libs"
cp "$project_root/libs/maybe.niva" "$project_root/libs/todo.niva" "$tmp_dir/nullableHelpers/libs/"
cat > "$tmp_dir/expected.nullableHelpers" <<'EOF'
initial
fallback
true
8
5
6
EOF
check_case nullableHelpers "$tmp_dir/expected.nullableHelpers" <<'PROGEOF'
type Box value: Int

Unit main -> Unit = [
  some::String? = "initial"
  none::String? = null
  some ifNotNull: [value::String -> value echo]
  (none orElse: "fallback") echo
  (some ifSome: [value::String -> value == "initial"]) echo
  values = #{"key" (Box value: 8)}
  boxMaybe = values at: "key"
  box = boxMaybe expect: "missing box"
  box value echo
  counter = 5
  f::[Int -> Int] = [delta::Int ->
    mut result = counter
    delta > 0 ifTrue: [result <- result + delta]
    result
  ]
  counter echo
  (f delta: 1) echo
]

() main
PROGEOF

cat > "$tmp_dir/expected.listCallbacks" <<'EOF'
6
2
3
1
3
true
6
6
3,1,2
2
1
3
EOF
check_case listCallbacks "$tmp_dir/expected.listCallbacks" <<'PROGEOF'
Unit main -> Unit = [
  xs = {3 1 2}
  doubled = xs map: [it -> it * 2]
  (doubled at: 0) echo
  big = xs filter: [it -> it > 1]
  (big count) echo
  desc = xs sortedWith: [x, y -> y - x]
  (desc at: 0) echo
  (desc at: 2) echo
  asc = xs sortedBy: [it -> 0 - it]
  (asc at: 0) echo
  (xs any: [it -> it > 2]) echo
  n = xs inject: 0 into: [acc, it -> acc + it]
  n echo
  m = xs reduce: [acc, it -> acc * it]
  m echo
  (xs joinWith: "," transform: [it -> it toString]) echo
  parts = xs partition: [it -> it > 1]
  ((parts at: 0) count) echo
  ((parts at: 1) count) echo
  o = xs find: [it -> it > 2]
  r = | o
    | null => [0]
    |=> [o orPANIC]
  r echo
  ()
]

() main
PROGEOF

cat > "$tmp_dir/expected.stringCallbacks" <<'EOF'
heo
h
e
l
l
o
EOF
check_case stringCallbacks "$tmp_dir/expected.stringCallbacks" <<'PROGEOF'
Unit main -> Unit = [
  s = "hello"
  t = s filter: [c::Char -> (c code) != 108]
  t echo
  s forEach: [c::Char -> c echo]
  ()
]

() main
PROGEOF


if [ "$failures" -ne 0 ]; then
  printf '%s\n' "$failures smoke cases failed"
  exit 1
fi

printf '%s\n' "all zig smoke cases passed"
