# pixelbender

Runs Pixel Bender programs, the `.pbj` files of Flash, as shaders in OpenFL.

```haxe
var shader = new Shader(Assets.getBytes("twirl.pbj"));
shader.data.radius.value = [143.5];
shader.data.oImage.input = picture;
new ShaderJob(shader, result).start(true);
```

It is not on haxelib yet:

```
haxelib git pixelbender https://github.com/openfl/pixelbender
```

A project only names it, `<haxelib name="pixelbender" />`, and `Shader.byteCode` works: in `ShaderJob`, `ShaderFilter`, `beginShaderFill()`, `lineShaderStyle()` and `blendShader`. Nothing has to be called. A project that does not name it has none of it, and OpenFL leaves byte code alone, as before.

It needs OpenFL 9.7, which is not released yet, with [openfl/openfl#3067](https://github.com/openfl/openfl/pull/3067) and [openfl/openfl#3071](https://github.com/openfl/openfl/pull/3071), and OpenGL or WebGL 1, as every `Shader` in OpenFL. It has nothing for the Flash target, which reads byte code itself.

## How it works

`ProgramReader` reads the bytes into a `Program`, and throws a `ProgramError` where Adobe's player refuses them. `GLSLSource` writes that as GLSL for OpenFL's `Shader`. `display/ShaderLoader` registers with OpenFL and fills in `shader.data`. Only that one knows OpenFL: the rest also works without it.

A real program takes about 2 ms to turn into GLSL on Neko, the slowest target; the largest of Ruffle's examples (7 KB) takes 25 ms.

**Byte code of strangers** was thought of: nothing is allocated by a size that the bytes only claim, reading ends with the bytes, and there are no loops in Pixel Bender. 99,292 programs, most of them damaged or odd on purpose, load or fail as in AIR. A program with more than 500 `if`s within each other loads and draws nothing.

## How exact it is

The measure is Adobe's AIR 32 on Windows. It was given 4,221 programs to run and 99,292 to load; `answers/` holds what it did. OpenFL was given the same, on Neko and as C++ with Mesa's driver, and in Chrome with WebGL 1 and 2.

| What | Off by at most |
| --- | --- |
| Moves, `if`, `select`, comparisons, logic, whole numbers, conversions, matrices, `floor`, `ceil`, `sign`, `abs`, `fract`, `+ - * /`, `min`, `max`, `step`, `mod`, square roots, nearest sampling | nothing on Mesa, 0.000001 in Chrome |
| Linear sampling of numbers, `dot`, `distance`, `length`, `normalize`, `cross` | 0.000001 |
| `asin`, `acos`, `atan`, `atan2` | 0.000001 |
| `exp`, `exp2`, `log`, `log2`, `pow` | 0.00001 |
| `sin`, `cos` | 0.000001 on Mesa, 0.00003 in Chrome |
| `tan` | 0.000001 on Mesa, 0.0001 in Chrome |
| Pixels | 1 of 255 (2 for a filter in Chrome) |

Each is a part of the number, or as it is if that is less. `tests/player/compare.py` holds these.

What OpenGL leaves to the driver can be anything, so no program can count on it: numbers below 1.2e-38 (they become 0), what `min`, `max`, `step` and `pow` make of NaN and infinity, `sin`, `cos` and `tan` of more than 10,000, and `mod` where the divisor goes more than 16,777,216 times. In Chrome `mod` can also give 0 for the divisor itself or the other way around, as for `mod(1, 0.1)`, and more than about 250 `if`s within each other draw nothing.

**A version that runs on the CPU is not worth it.** On Mesa 96 of 100 numbers are AIR's to the last bit, and those of the arithmetic, the matrices and the nearest sampling all are. What is left is the last digit of linear sampling and of functions such as `sin`, where a CPU version would need Adobe's own way to work them out to do better.

## What stays different

By how OpenFL 9.7 is:

- A job that cannot run does nothing, where AIR throws an error from `start()` (2004, 2162, 2164 to 2167). A value of the wrong type counts as 0.
- `value` of a `bool` parameter holds `true` and `false` at first, where AIR has 1 and 0. Any number can be set, as in AIR.
- `index` of a parameter or an input is OpenGL's place for it.
- A matrix of `beginShaderFill()` that has no inverse is left out, so `_OutCoord` is the place in the shape. In AIR it is the place in the whole target.
- In a fill whose matrix turns or skews a picture, AIR's `sampleNearest` reads 1/8 of a pixel further left. `_OutCoord` is the same.
- `BitmapData.applyFilter()` with a `ShaderFilter` keeps a bitmap without alpha opaque, where AIR leaves the alpha of the result in it. The colors are the same.
- `_OutCoord` in a blend mode is the pixel's place, where AIR always gives 0.5, 0.5.
- A filter on an object that is between two pixels is not moved to the next one.

By the targets:

- Metadata of a parameter, such as `data.radius.minValue`, is there on JavaScript and Neko only. On C++ and HashLink an object can have no other fields than those of its class.
- A `bool` parameter whose value is a number other than 0 and 1 is 1 on C++.
- A name that GLSL cannot have is another one in `name` of the parameter. In `data` it has its own.

## The tests

They are made for Windows and need Python 3. Build output goes to `build/`. The cases are written first, with haxelib's `format`:

```
haxe -cp tools/air -lib format --run Cases build/running.json
python tools/air/sweep.py build/sweep.json
```

Does each program load, or fail, as in AIR?

```
haxe -cp src -cp tests/reader -main Loads -neko build/loads.n
neko build/loads.n build/sweep.json answers/loading.json build/running.json answers/running.json
```

Does each give AIR's numbers and pixels? `windows` is for C++, `web1` and `web2` are for WebGL in Chrome, after `lime build html5`.

```
cd tests/player
haxelib run lime build neko
python play.py neko ../../build/running.json ../../build/neko.jsonl
python compare.py ../../build/running.json ../../build/neko.jsonl
```

And Ruffle's tests, from a copy of its repository:

```
cd tests/ruffle
haxelib run lime build html5
python ruffle.py <ruffle>/tests/tests/swfs/avm2
```

`tools/air/ask.py` puts those to AIR that have no answer yet, and `tools/air/show.py` shows answers in words. `tests/player/compare.py -v <name>` shows both sides of a case.

**Ruffle's tests of Pixel Bender** (33 folders, `pixelbender_*`) are played from their scripts and compared with what they expect. 25 of the 33 pass, with WebGL 1 and with WebGL 2. The other 8 differ in nothing but what is named above:

| Test | Why |
| --- | --- |
| `input`, `malformed_data`, `outputs`, `parameters` | a job that cannot run does nothing |
| `parameters_bool`, and 4 lines of `parameters` | `true` instead of 1 |
| `ordered_dither` | 6 of 8,192 pixels on the stage |
| `eof` | OpenFL's `EOFError` keeps its own name |
| `shaderdata` | `index` |

The 6 pixels of `ordered_dither` are half transparent grays that the browser stores one of 255 lower, just at a threshold. `dithering` is only a movie, so its script here was written from what the movie holds.

## Why it does not use format.pbj

haxelib's `format` 3.8.0 reads and writes these files too. It was looked at first, and is right about most of the format, but not entirely, so this library has a reader of its own that learned from it. `LICENSE.md` has its notice.

1. `0x33` is `select`. The reader takes it for a loop and throws "Loops are not supported"; the writer has no `select`.
2. The types `bool` to `bool4` (`0x0D` to `0x10`) are missing, so a program with a `bool` parameter cannot be read.
3. A whole number in code (`LoadInt`) is read and written as 32 bits. AIR takes the last 16 of them, without a sign.
4. `Nop` is written as eight zeros, which AIR refuses (2004).
5. It insists on bytes that AIR ignores: padding, the size bits beside a matrix, the low half of a sample's mask, and qualifiers.
6. A swizzle of `.rgba` with fewer than four channels loses its size when it is read.
7. The length of a name is written in characters, not in bytes, so a name with other letters than English ones breaks the file.
8. `Tools.dump()` calls a `float3x3` a `float4x4`.
9. It reads no program that is encoded otherwise than Adobe's compiler does it, though AIR takes many, and it has no limits for damaged files.
10. The writer lets metadata have types that AIR refuses.

## Credits

MIT licence. The reader learned the format from `format.pbj`, of Haxe's `format` library. Its notice is in `LICENSE.md`. The tests of [Ruffle](https://github.com/ruffle-rs/ruffle) are not in here.

Flash, AIR and Pixel Bender are Adobe's, and this library has nothing to do with Adobe.
