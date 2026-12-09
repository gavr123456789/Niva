
<div align="center">

<p>
<img width="96px" height="96px" src="Niva/niva-icon.svg" />
</p>

<h1>niva</h1>

**[Docs](https://gavr123456789.github.io/niva-site) |
[Learn X in Y minutes](https://learnxinyminutes.com/niva/) |
[Installation](./INSTALL.md) |
[Libs](https://github.com/gavr123456789/bazar/tree/main/Bindings)**
</div>

<p>
<p align="center">
  <img src="https://github.com/gavr123456789/Niva/assets/30507409/7dbdf939-cb71-4459-8a74-4d50fce2c9d3" width="30%" height="30%" />
  <img src="https://github.com/user-attachments/assets/4d9ee517-8c4d-426c-a15f-e158b6364fec" width="65%"/>
</p>

"inline repl" feature:  

https://github.com/user-attachments/assets/ba537afa-5040-4017-b113-4067992d8a77



Niva is a simple language that takes a lot of inspiration from Smalltalk.
But leaning towards the functional side and static types. Everything is still an object, but instead of classes, interfaces, inheritance, and abstract classes, we have tagged unions, which is the only way to achieve polymorphism.

In essence, niva is highly minimalistic, since its ancestor is Smalltalk.
It introduces types, unions, and associated methods. Yes there are no functions.

On an imaginary complexity graph I would place the field here:
Go < Niva < Java < Kotlin < Scala

Everything in niva is a message for some receiver
kinda like eveything is an S-Expression in Lisp `(+ 1 2)`
but in niva there are 3 types of expressions:

```Scala
1 + 2 // binary - 2 args
42 factorial // unary - 1 args(receiver)
"foo-bar" split: "-" // keywoard - n args
```

## Code Examples

<details>
<summary><b>Hello World</b></summary>

```Scala
"Hello World" echo
```
</details>

<details>
<summary><b>Methods</b></summary>

```Scala
type Person
  name: String
  age: Int

Person greet = "Hello, my name is " + name

// create person obj
p = Person name: "Alice" age: 24
// call greet and print
p greet echo
```
[Message declaration](https://gavr123456789.github.io/niva-site/message-declaration.html)
</details>


<details>
<summary><b>Some string methods</b></summary>

```Scala
// unary
"foo-bar" count
"drawer" reversed
"BAOBAB" lowercase
// binary
"ee" == "ee"
"foo" + "bar"
// keyword
"foo-bar" split: "-"
"abcdef" forEach: [char -> char echo]
"baobab" filter: [it == 'b'] // it - implicit param
"foo-bar-baz" replace: "-" with: " "
"chocolate" contains: "late"
```
[String STD](https://gavr123456789.github.io/niva-site/stringtype.html)
</details>


<details>
<summary><b>Some collections methods</b></summary>

```Scala
// commas are optional, same as in Clojure
list = {1 2 3 4}
map = #{1 "one", 2 "two"}
set = #(1 1 2 2)

// {"2!" "4!"}
list
  filter: [it % 2 == 0],
  map: [it toString + "!"]

// {{1 2} {3 4}}
list chunked: 2

//Pair({3 4} {1 2})
list partition: [it > 2]
// splits into 2 collections, where condition is true and where its false
```
</details>

<details>
<summary><b>Control flow</b></summary>

```Scala
// if - is a Bool Method that takes 2 lambdas arguments
// can be used as expression
x = 1 > 2 ifTrue: ["what?!"] ifFalse: ["yea"]
// newlines can be anywhere
{1 2 3} isEmpty
  ifTrue: []
  ifFalse: []

// blocks can have multiple statements
x count == 3 ifTrue: [
    "yea" echo
    x echo
]

name = "Alice"
// switch on name
| name
| "Bob"   => "Hi Bob!" echo
| "Alice" => "Hi Alice!" echo
|=> "Hi guest" echo

// you can switch on bool (and all primitive types)
| 1 > 2
| true => "what?!" echo
| false => "yea" echo

// if switch is used on Bool|Nullable|union type then its exhaustive, see Unions
```
[Control flow](https://gavr123456789.github.io/niva-site/control-flow.html)
</details>

<details>
<summary><b>Simple algoritms</b></summary>

[Fibonacci](https://github.com/gavr123456789/Niva/blob/main/Niva/Niva/examples/Algoritms/Factorial/factorial.niva)

```Scala
Int fib -> Int = |this
| 0 => 1
| 1 => 1
|=> (this - 2) fib + (this - 1) fib

6 fib echo
```

Binary To Ascii
```Scala
String binaryToAscii = [
  result = this
    split: " ",
    map: [it toInt: 2, toChar], 
    joinWith: ""
  
  ^ result
]

"01001000 01100101 01101100 01101100 01101111" binaryToAscii echo
```

Zero Suck
```Scala
union Peano = Zero | Succ self: Peano

extend Peano [
  on prettyPrint -> String = | this
    | Zero => ""
    | Succ => "+" + self prettyPrint

  on double -> Peano = | this
    | Zero => Zero new
    | Succ => Succ self: (Succ self: self double)

  on quadruple = this double double
  on succ = Succ self: this
]

three = Zero new succ succ succ
twelve = three quadruple

three echo
three prettyPrint echo
twelve prettyPrint echo
````

</details>


<details>
  <summary><b>Code blocks</b></summary>

```Scala
// A code block is a collection of statements that returns last expr
[
  x = 1
  y = 2
  x + y
]
// to run block send `do` message
x = [1 + 2]
x do echo // 3

[x do * 2] // capture

// to run block with args send their names
add2nums = [a: Int, b: Int -> a + b]
result = add2nums a: 21 b: 21 // 42
```

</details>

<details>
  <summary><b>Unions</b></summary>

```Scala
union Color = Red | Blue | Green

// branches can have fields
union Shape =
| Rectangle width: Int height: Int
| Circle    radius: Double

constructor Double pi = 3.14
Double square = this * this

// match on this(Shape)
Shape getArea -> Double =
| this
| Rectangle => width * height, toDouble
| Circle => Double pi * radius square

// a * b, c is syndax sugar for (a * b) c


// There is exhaustiveness checking, so when you add a new branch
// all the matches will become errors until all cases processed

Shape getArea -> Double = | this
    | Rectangle => width * height, toDouble
// ERROR: Not all possible variants have been checked (Circle)
```

</details>

<details>
  <summary><b>Bind JVM</b></summary>

```Scala
// TODO replace with golang
String upperCase -> String = Bind emit: "(clojure.string/upper-case $0)"
"hello" upperCase // will be replaced with (clojure.string/upper-case "hello")

// simple files 
String readFile -> String =
    Bind emit: "(slurp $0)"

String writeTo(fileName): String -> Unit =
    Bind emit: "(spit $1 $0)"
```

Other bindings: https://github.com/gavr123456789/bazar/tree/main/Bindings
</details>

#### Discussions
join the github [discussions](https://github.com/gavr123456789/Niva/discussions) or niva channels on  
[Programming Language Development](https://discord.com/channels/530598289813536771/985983920849952768) | [The Fixpoint](https://discord.com/channels/1530640725807464570/1562043908228255794) discord servers
  
## Status
Self hosting achieved(niva compiles itself). LSP. 2 Backends - go and Clojure. Plans - Zig with GC, bindings to basic libs(network, ui)

## Features

- Simple expression-based syntax inspired by Smalltalk
  - Arg names ARE function signatures: `"a-b-c" replace: "-" with: "_"` I find it more readable than: `replace("a-b-c", "-", "_")`
  - I assume this is also better for agents? probably
  - Smalltalk syntax is great for creating DSLs without any complicated macros or AST manipulations: `1d/12m/2028y`, in a Java-like language, it would look like this: `(1.d()) / (12.m()) / (2028.y())`
- Conceptual Integrity: everything is a message send for receiver(function call, like lisp, but no () everywhere), 
  - `"radar" isPalindrome ifTrue: [...]`, `[i > 0] whileTrue: [...]`, control flow are msgs too, only ~5 keywords, mostly for type declarations
- Pure by default, mutations are possible but explicit
  - there are something like checked exceptions, but not like in java, but more like Roc or Nim's error effects(they can be fully inffered, only catching on some stack level is required), zero boilerplate - just mark return type with `!` 
  - explicit mutability, you should mark arg's type/ type's field as `mut` to be able to mutate it
  - separate mutability for types and variables(u can reassign mutable variable without changing it's immut value or the opposite)
- Simple semantics—the whole language is essentially types (`type`/`enum`/`union`) and methods for them.
  - A [type](https://gavr123456789.github.io/niva-site/type-declaration.html) is a sum of fields, an [enum](https://gavr123456789.github.io/niva-site/enum.html) is a union of objects, and a [union](https://gavr123456789.github.io/niva-site/unions.html) is a union of types
- No build system, project files, etc.—just use `niva run` to compile and run a project, entry point is `main.niva`
- IDE support—LSP with plugins for [VSC](https://github.com/gavr123456789/niva-vscode-bundle) and [Zed](https://github.com/gavr123456789/zed-niva) (check out some demos [here](https://github.com/gavr123456789/niva-vscode-bundle?tab=readme-ov-file#features-include))
- No NPEs, type level nullability like in Kotlin/Swift/TS/Dart
- Errors work like a middle ground between values and exceptions (think Nim or Roc effects). In any given scope, all possible errors form a union that you can match against exhaustively. [Error docs](https://gavr123456789.github.io/niva-site/error-handling.html)
- ~~JVM/Kotlin compatibility and easy library [bindings](https://github.com/gavr123456789/bazar) ([File example](https://github.com/gavr123456789/bazar/blob/main/Bindings/Files/simpleReadWrite.bind.niva))~~ now its Go and Clojure
- Docgen and unit tests included
- No imports until the full type name and fields clash. Since every modern IDE adds imports for you, I decided to do the same at the compiler level




<details>
    <summary>Backend</summary>

In new niva I designed FIR the way its pretty easy to add new backend langs, right now its Go and Clojure. STD does not contail any IO, this is kinda like Roc lang platforms, a little. In the future there will be FIR serialization, so new backend can be added even by third party program(read serialized Niva-FIR, translate it to ... Wasm for example). Im planning to add Zig backend with GC.
</details>

<details>
    <summary>About syntax</summary>

If you are not familiar with Smalltalk, its like lisp - everything is an expression(even ifs and cycles etc)  
but not lisp's S-expressions, a different one without parentheses.

For example, everything except the declaration is sending messages to objects(receivers).
`1 + 2` is not a `+` operator, but a `+ Int` message for `Int` receiver.

Java-like: `1.inc().echo()`
C-like: `echo(inc(1))`
Lisp: `(echo (inc 1))`
Niva: `1 inc echo`

with args:
Swift\Kotlin:
`person fooBar(foo = 1, bar = 2)`
Niva:
`person foo: 1 bar: 2`
By default keyword parts are arg names; use `key(name): Type` to set a different local name.

```Scala
// declare type with 2 fields
type Person name: String age: Int
person = Person name: "Alice" age: 24 // instantiate

person name echo // get name and print it
personWithNewName = person name: "new name"

// unary method declaration
Person hi = "Hi! my name is $name" echo
person hi // unary call

// method with args
Person foo: Int bar: Int = [
  age + foo + bar, echo // same as
  (age + foo + bar) echo
]
person foo: 1 bar: 2 // 27 printed

union Shape =
| Rectangle width: Int height: Int
| Circle    radius: Int

constructor Float PI = 3.14
Float PI // constructor call

// fields can be placed on new lines
type Point
  x: Int
  y: Int

constructor Point new = Point
  x: 0
  y: 0

p = Point new

```

</details>

## Project examples
- [niva in niva](https://github.com/gavr123456789/Niva/tree/main/Niva/NivaInNiva) (self hosted niva)
- [JSON](https://github.com/gavr123456789/bazar/tree/main/LittleLibs/JSON_parser) - naive parser
- [writing interpreter in go](https://github.com/gavr123456789/writing-an-interpreter-in-niva) (not finished)
- [tons of small stupid things](https://github.com/gavr123456789/bazar) bazar  

Not mine: 
- [Extended Brainfuck implementation](https://github.com/Nadelio/eBF) by Nadelio
- [Rust like type system with W algo](https://codeberg.org/FishingHacks/mira-type-system) by FishingHacks
- [Beautiful diagnostics library](https://codeberg.org/FishingHacks/diagnostics.niva) by FishingHacks
- [Boids with ImGui](https://github.com/dharmatech/boids-niva) by dharmatech

## Learn
- [main site](https://gavr123456789.github.io/niva-site/reference.html)
- [learn x in y minutes](https://learnxinyminutes.com/niva/)

## OLD Install
This is an instruction for bootsrap compiler, with it you can compile NivaInNiva with Go backend and get new self-hosted version. 
  
```bash
git clone https://github.com/gavr123456789/Niva.git &&
cd Niva/Niva/Niva &&
./gradlew buildJvmNiva 

# takes one min for the first time, gradle :(
# read the instructions from output on how to add compiler binary to PATH for each shell
```
LSP
`git clone https://github.com/gavr123456789/vaLSe.git && ./gradlew installDist`

[Zed](https://github.com/gavr123456789/zed-niva)  
[VSC](https://github.com/gavr123456789/niva-vscode-bundle)  
[tree sitter grammar](https://github.com/gavr123456789/tree-sitter-niva)  
More in [Installation](./INSTALL.md)  

## New install

```bash
git clone https://github.com/gavr123456789/Niva.git &&
cd Niva/Niva/Niva &&
./gradlew buildJvmNiva &&
cd ../NivaInNiva &&
$HOME/.niva/niva/bin/niva build &&
java -jar main.jar build main.niva --backend=go
# get the binary from .niva_go/build
```
Zed plugin: TODO  
VSC plugin: TODO

## First program
```Scala
// main.niva
"Hello World" echo
```
`niva run`
Default entry point is always `main.niva` file.

Other commands:
`niva filename.niva` to run file
`niva run` to run all files in the folder recursivelly starting from main.niva
`niva build` to output jar\binary file
`niva info > info.md` to output all types and their methods
`niva infofull > info.md` to output all packages including core types
`niva --help` for more

### Project with 2 files
Try to create new file and put the foo:bar: method in it:
```Scala
//foobar.niva
type FooBar
FooBar foo: Int bar: Int = [
  foo echo
  bar echo
  ^ foo + bar
]
```
in main.niva
```Scala
// to create type without fields send `new`
fb = FooBar new
result = fb foo: 19 bar: 23
result echo
```
now lets rewrite it into single expr, just for fun

```Scala
FooBar new foo: 19 bar: 23, echo
````
What that comma means?
In niva there is only one precedence order: unary > binary > keyword
Here a complicated (scary) example:
```Scala
1 inc inc > 2 dec dec // 3 > 0 -> true
// adding keyword call
1 inc inc > 2 dec dec or: 3 dec < 4 inc

// lets apply () to see the order more clearly
((1 inc inc) > (2 dec dec)) or: ((3 dec) < (4 inc))

// another example
1 inc inc > 2 dec dec ifTrue: ["yay!!!" echo]
((1 inc inc) > (2 dec dec)) ifTrue: ["yay!!!" echo]


// but what if we want to send some unary message to result of a keyword
"foo-bar-baz" replace: "-" with: " " echo
// Here we made a mistake, echo will be sent to " ", not to result of `replace:with:`
// to fix that we can wrap the whole thing:
("foo-bar-baz" replace: "-" with: " ") echo
// or just put a comma
"foo-bar-baz" replace: "-" with: " ", echo

// same situation when we want to chain many keyword messages
"aabbcc"
  replace: "a" with: "d",
  replace: "b" with: "e",
  replace: "d" with: "f"

// list chain
1..10,
  toList
  filter: [it % 2 == 0],
  map: [it toString + "!"],
  forEach: [it echo]
```

### Method with body
```Scala
// square brackets gang
Int add4 = [
  x = this + 1
  add3 = x inc inc inc
  ^ add3 // ^ is return, thats from Smalltalk
]
1 add4 echo
```

### Method with args(keyword)

```Scala
type Person name: String
p = Person name: "Alice"
// the constructor call is a keyword message for the type itself

Person greet
```



### Simple compile time reflection

```Scala
Assert
TODO
```

### Test included
Create a message for Test type anywhere to create test.
Here you can find some lexer tests examples of NIN impl.
https://github.com/gavr123456789/Niva/blob/main/Niva/NivaInNiva/front/lexer/lexTest.niva#L27

```Scala
Test arithmetic = [
  actual = 2 + 2
  expected = 4
  (actual == expected) assert
]
// very simple assert implementation
Boolean assert =
  this == false ifTrue: [Error throwWithMessage: "assert failed", orPANIC]
```
`niva test` outputs: `main > arithmetic ✅`

### Union
https://gavr123456789.github.io/niva-site/unions.html

```Scala
// branches can have fields
union Shape =
| Rectangle width: Int height: Int
| Circle    radius: Double

constructor Double pi = 3.14
Double square = this * this

// match on this(Shape)
Shape getArea -> Double =
| this
| Rectangle => width * height, toDouble
| Circle => Double pi * radius square

// There is exhaustiveness checking, so when you add a new branch
// all the matches will become errors until all cases processed

Shape getArea -> Double = | this
| Rectangle => width * height, toDouble
// ERROR: Not all possible variants have been checked (Circle)
```

### Bind Java std and read the file
Create `io.simple.bind.niva` in the same folder
```Scala
// very simple text read write
Bind package: "java.io" content: [
  type File path: String
  File readText -> String
  File writeText: String -> Unit
  File exists -> Boolean
]
```

`main.niva`
```Scala
// read all text from the file to String
File path: "main.niva", readText
File path: "newFile.txt", writeText: "Hello from niva!"
```

# Name
So far I've chosen niva because my 2 favorite static languages are nim and vala.

# Backend
Current backend is Kotlin, because you get 4 backends for free - JVM, Native, JS, Wasm, also ecosystem is rich. A lot of pet-project languages are translated into js, which is very high-level, so why not be translated into a real language.
