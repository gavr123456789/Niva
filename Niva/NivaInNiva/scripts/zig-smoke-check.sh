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
    return
  fi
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

if [ "$failures" -ne 0 ]; then
  printf '%s\n' "$failures smoke cases failed"
  exit 1
fi

printf '%s\n' "all zig smoke cases passed"
