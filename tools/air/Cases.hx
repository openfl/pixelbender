import format.pbj.Data;
import haxe.io.Bytes;
import haxe.io.BytesOutput;
import haxe.io.FPHelper;

/**
	Writes the cases that run: what each instruction gives. Programs are made with format.pbj's writer, and with bytes of
	our own where it has no word for something. Usage: haxe -cp tools/air -lib format --run Cases <cases.json>
**/
class Cases
{
	static var all:Array<Dynamic> = [];

	static inline var COORD = "a1010200000c5f4f7574436f6f726400";

	// Floats as edges and as ordinary values
	static var ONE = [
		0, -0.0, 1, -1, 0.5, -0.5, 0.1, -0.1, 0.25, 0.75, 1.5, -1.5, 2, -2, 2.5, -2.5, 3, -3, 0.99999994, -0.99999994, 1.0000001, -1.0000001, 7, 10, -10, 100.25,
		-100.75, 1000, 1000000, -1000000, 8388607.5, -8388607.5, 16777217, 2147483648, -2147483648, 4294967296, 10000000000, -10000000000, 1e20, -1e20, 1e-10,
		-1e-10, 1e-20, 3.4028235e38, -3.4028235e38, 1.17549435e-38, -1.17549435e-38, 1e-40, -1e-40, Math.POSITIVE_INFINITY, Math.NEGATIVE_INFINITY, Math.NaN,
		3.1415927, -3.1415927, 1.5707964, -1.5707964, 0.7853982, 6.2831855, 2.7182817, 88, 89, -87, -88, -104, 127.5, 128, -126, -127, -149, -150, 0.33333334,
		0.6931472, 12345.678, -0.3, 0.7, -0.7, 0.001, -0.001, 0.9, -0.9
	];
	static var TWO = [
		0, -0.0, 1, -1, 0.5, -0.5, 0.1, 2, -2, 2.5, -2.5, 3, -3, 10, 10000000000, -10000000000, 1e-10, 3e38, 1e-40, Math.POSITIVE_INFINITY,
		Math.NEGATIVE_INFINITY, Math.NaN, 3.1415927, 7.25
	];
	static var INTS = [0, 1, -1, 2, -2, 3, 7, -7, 100, 65535, 65536, 16777217, 2147483647, -2147483647, -2147483648, 1000000];

	static function main()
	{
		plain();
		shapes();
		matrices();
		ints();
		logic();
		flow();
		sampling();
		outputs();
		parameters();
		more();
		equal();
		drawn();
		names();
		setting();
		ends();
		sys.io.File.saveContent(Sys.args()[0], "[\n" + all.map(c -> haxe.Json.stringify(c)).join(",\n") + "\n]\n");
		Sys.println(all.length + " cases");
	}

	// ---- one value or two, in all four channels

	static function plain()
	{
		var width = Std.int(ONE.length / 4);
		var one = image(ONE, width, 1);
		var names = [
			"Rcp", "Sin", "Cos", "Tan", "ASin", "ACos", "ATan", "Exp", "Exp2", "Log", "Log2", "Sqrt", "RSqrt", "Abs", "Sign", "Floor", "Ceil", "Fract", "Mov"
		];
		for (name in names)
		{
			for (precision in ["full", "fast"])
			{
				add("one." + name + "." + precision, program([COORD, tex(0, 4, "a"), out4()], [sample("f1", 0), op(name, "f0.rgba", "f1.rgba")]),
					{width: width, height: 1, inputs: {a: one}, precision: precision});
			}
		}

		var a = [], b = [];
		for (x in TWO)
		{
			for (y in TWO)
			{
				a.push(x);
				b.push(y);
			}
		}
		width = Std.int(a.length / 4);
		for (name in ["Add", "Sub", "Mul", "Div", "Atan2", "Pow", "Mod", "Min", "Max", "Step"])
		{
			for (precision in ["full", "fast"])
			{
				add("two." + name + "." + precision, program([COORD, tex(0, 4, "a"), tex(1, 4, "b"), out4()], [
					sample("f1", 0),
					sample("f2", 1),
					op(name, "f1.rgba", "f2.rgba"),
					op("Mov", "f0.rgba", "f1.rgba")
				]), {width: width, height: 1, inputs: {a: image(a, width, 1), b: image(b, width, 1)}, precision: precision});
			}
		}
		for (name in ["Equal", "NotEqual", "LessThan", "LessThanEqual"])
		{
			// All of i0 is filled first, to see which of its channels an answer changes
			add("two." + name, program([COORD, tex(0, 4, "a"), tex(1, 4, "b"), out4()], fill("i0", 9).concat([
				sample("f1", 0),
				sample("f2", 1),
				op(name, "f1.rgba", "f2.rgba"),
				op("IntToFloat", "f0.rgba", "i0.rgba")
			])), {width: width, height: 1, inputs: {a: image(a, width, 1), b: image(b, width, 1)}});
		}
		for (name in ["VectorEqual", "VectorNotEqual"])
		{
			var some:Array<Float> = [1, 2, 3, 4, 1, 2, 3, 4, 5, 6, 7, 8, 1, 2, 3, 4, 0, -0.0, 0, 0, Math.NaN, 1, 1, 1];
			var other:Array<Float> = [1, 2, 3, 4, 1, 2, 3, 5, 6, 7, 8, 9, 0, 2, 3, 4, -0.0, 0, 0, 0, Math.NaN, 1, 1, 1];
			for (channels in ["rgba", "rgb", "gb", "r"])
			{
				add("two." + name + "." + channels, program([COORD, tex(0, 4, "a"), tex(1, 4, "b"), out4()], fill("i0", 9).concat([
					sample("f1", 0),
					sample("f2", 1),
					op(name, "f1." + channels, "f2." + channels),
					op("IntToFloat", "f0.rgba", "i0.rgba")
				])), {width: 6, height: 1, inputs: {a: image(some, 6, 1), b: image(other, 6, 1)}});
			}
		}
	}

	// ---- masks, swizzles, sizes, and a register that is both sides

	static function shapes()
	{
		var a:Array<Float> = [1.5, -2.25, 3, 0.125, 9, 16, 25, 36];
		var b:Array<Float> = [2, 0.5, -4, 8, 3, 5, 7, 11];
		function shape(id:String, code:Array<Dynamic>)
		{
			add("shape." + id, program([COORD, tex(0, 4, "a"), tex(1, 4, "b"), out4()], [sample("f1", 0), sample("f2", 1)].concat(code)), {
				width: 2,
				height: 1,
				inputs: {a: image(a, 2, 1), b: image(b, 2, 1)}
			});
		}
		function done(from:String):Dynamic return op("Mov", "f0.rgba", from);
		var pairs = [
			["r", "r"], ["a", "g"], ["g", "a"], ["rg", "rg"], ["rb", "ar"], ["ga", "gg"], ["ba", "ab"], ["rgb", "rgb"], ["rga", "bgr"], ["gba", "abg"],
			["rgba", "rgba"], ["rgba", "abgr"], ["rgba", "rrrr"], ["rgba", "gbar"]
		];
		for (name in ["Mov", "Add", "Sub", "Mul", "Div", "Min", "Max", "Step", "Mod", "Pow", "Atan2", "Rcp", "Abs", "Floor"])
		{
			for (pair in pairs) shape('$name.${pair[0]}.${pair[1]}', [op(name, "f1." + pair[0], "f2." + pair[1]), done("f1.rgba")]);
		}
		for (name in ["Mov", "Add", "Mul", "Sub"])
		{
			for (pair in [["rgba", "abgr"], ["rgba", "gbar"], ["rgba", "rrrr"], ["rg", "gr"], ["gba", "rgb"], ["a", "r"]])
			{
				shape('self.$name.${pair[0]}.${pair[1]}', [op(name, "f1." + pair[0], "f1." + pair[1]), done("f1.rgba")]);
			}
		}
		for (name in ["Equal", "NotEqual", "LessThan", "LessThanEqual"])
		{
			for (pair in [["r", "r"], ["a", "g"], ["rb", "ar"], ["ba", "ab"], ["rga", "bgr"], ["gba", "abg"], ["rgba", "abgr"]])
			{
				shape('$name.${pair[0]}.${pair[1]}',
					fill("i0", 9).concat([op(name, "f1." + pair[0], "f2." + pair[1]), op("IntToFloat", "f0.rgba", "i0.rgba")]));
			}
		}
		for (pair in [["rg", "rg"], ["rb", "ar"], ["ba", "ab"], ["rgb", "rgb"], ["rga", "bgr"], ["gba", "abg"], ["rgba", "rgba"], ["rgba", "abgr"]])
		{
			shape('Normalize.${pair[0]}.${pair[1]}', [op("Normalize", "f1." + pair[0], "f2." + pair[1]), done("f1.rgba")]);
			shape('Distance.${pair[0]}.${pair[1]}', [op("Distance", "f1." + pair[0], "f2." + pair[1]), done("f1.rgba")]);
			shape('Distance0.${pair[0]}.${pair[1]}', [op("Distance", "f1." + pair[0], "f2." + pair[1]), done("f0.rgba")]);
			shape('DotProduct.${pair[0]}.${pair[1]}', [op("DotProduct", "f1." + pair[0], "f2." + pair[1]), done("f1.rgba")]);
			shape('DotProduct0.${pair[0]}.${pair[1]}', [op("DotProduct", "f1." + pair[0], "f2." + pair[1]), done("f0.rgba")]);
			shape('Length.r.${pair[1]}', [op("Length", "f1.r", "f2." + pair[1]), done("f1.rgba")]);
			shape('Length.b.${pair[1]}', [op("Length", "f1.b", "f2." + pair[1]), done("f1.rgba")]);
			if (pair[0].length == 3) shape('CrossProduct.${pair[0]}.${pair[1]}', [op("CrossProduct", "f1." + pair[0], "f2." + pair[1]), done("f1.rgba")]);
		}
		shape("DotProduct.a.g", [op("DotProduct", "f1.a", "f2.g"), done("f1.rgba")]);
		shape("CrossProduct.self", [op("CrossProduct", "f1.rgb", "f1.gbr"), done("f1.rgba")]);
		shape("Normalize.self", [op("Normalize", "f1.rgba", "f1.rgba"), done("f1.rgba")]);
		// Registers that nothing has written, and whether one pixel's stay for the next
		shape("unwritten", [op("Mov", "f0.rgba", "f7.rgba"), op("Mov", "f7.rgba", "f1.rgba")]);
		shape("unwritten.int", [op("IntToFloat", "f0.rgba", "i7.rgba"), op("Mov", "i7.rgba", "i6.rgba"), op("LoadInt", "i7.g", 5)]);
		// More of a mask than of a number: one load fills several channels
		shape("LoadFloat.rgba", [op("LoadFloat", "f0.rgba", 2.5)]);
		shape("LoadFloat.gb", [done("f1.rgba"), op("LoadFloat", "f0.gb", -7)]);
		for (special in [
			{id: "zero", values: [0., 0, 0, 0]},
			{id: "nan", values: [Math.NaN, 1, 1, 1]},
			{id: "infinite", values: [Math.POSITIVE_INFINITY, 1, 1, 1]},
			{id: "large", values: [1e30, 1e30, 1e30, 1e30]},
			{id: "small", values: [1e-30, 1e-30, 1e-30, 1e-30]}
		])
		{
			for (name in ["Normalize", "Length", "Distance", "DotProduct"])
			{
				for (channels in ["rgba", "rgb", "rg"])
				{
					var first = name == "Length" ? "r" : channels;
					add('shape.$name.${special.id}.$channels',
						program([COORD, tex(0, 4, "a"), out4()], [sample("f1", 0), op(name, "f2." + first, "f1." + channels), op("Mov", "f0.rgba", "f2.rgba")]),
						{width: 1, height: 1, inputs: {a: image(special.values, 1, 1)}});
				}
			}
		}
	}

	// ---- matrices

	static function matrices()
	{
		for (n in 2...5)
		{
			var kind = '${n}x$n';
			var type = n == 2 ? TFloat2x2 : n == 3 ? TFloat3x3 : TFloat4x4;
			var a = [for (i in 0...n * n) i + 1.5], b = [for (i in 0...n * n) (i % 3 == 0 ? -1 : 0.5) * (i + 2)];
			// Each program shows four numbers of a matrix, one line of registers, as pixels are four numbers
			var params = [COORD, param("m", type, "f4"), param("n", type, "f8"), param("v", TFloat4, "f12.rgba"), out4()];
			function show(id:String, code:Array<Dynamic>, ?rows:Int, first = 4)
			{
				if (rows == null) rows = n == 2 ? 1 : n;
				for (row in 0...rows)
				{
					add('matrix.$kind.$id.$row', program(params, code.concat([op("Mov", "f0.rgba", 'f${first + row}.rgba')])), {
						width: 1,
						height: 1,
						params: {m: hex(a), n: hex(b), v: hex([2, -3, 0.5, 7])}
					});
				}
			}
			show("given", []);
			for (name in ["Mov", "Add", "Sub", "Mul", "Rcp", "MatrixMatrixMult"]) show(name, [op(name, "f4." + kind, "f8." + kind)]);
			show("self", [op("MatrixMatrixMult", "f4." + kind, "f4." + kind)]);
			var channels = "rgba".substr(0, n), mixed = ["ga", "rga", "rgba"][n - 2];
			for (name in ["VectorMatrixMult", "MatrixVectorMult"])
			{
				show(name, [op(name, "f12." + channels, "f4." + kind)], 1, 12);
				show(name + ".mixed", [op(name, "f12." + mixed, "f4." + kind)], 1, 12);
			}
			for (name in ["Equal", "NotEqual"])
			{
				for (same in [true, false])
				{
					var code:Array<Dynamic> = fill("i0", 9);
					if (same) code.push(op("Mov", "f4." + kind, "f8." + kind));
					code.push(op(name, "f4." + kind, "f8." + kind));
					code.push(op("IntToFloat", "f12.rgba", "i0.rgba"));
					show(name + "." + (same ? "same" : "other"), code, 1, 12);
				}
			}
			show("Normalize", [op("Normalize", "f4." + kind, "f8." + kind)]);
		}
		// These load with a vector's encoding too
		add("matrix.vector.MatrixMatrixMult", program([COORD, param("m", TFloat4, "f4.rgba"), param("n", TFloat4, "f5.rgba"), out4()],
			[op("MatrixMatrixMult", "f4.rgba", "f5.rgba"), op("Mov", "f0.rgba", "f4.rgba")]),
			{width: 1, height: 1, params: {m: hex([1, 2, 3, 4]), n: hex([5, 6, 7, 8])}});
		for (code in ["21", "22"])
		{
			add("matrix.scalar." + code, program([COORD, param("m", TFloat4, "f4.rgba"), param("n", TFloat4, "f5.rgba"), out4()],
				['${code}040080050000' + "00", op("Mov", "f0.rgba", "f4.rgba")]),
				{width: 1, height: 1, params: {m: hex([1, 2, 3, 4]), n: hex([5, 6, 7, 8])}});
		}
	}

	// ---- whole numbers and booleans

	static function ints()
	{
		var width = Std.int(ONE.length / 4);
		add("int.FloatToInt", program([COORD, tex(0, 4, "a"), out4()], [
			sample("f1", 0),
			op("FloatToInt", "i1.rgba", "f1.rgba"),
			op("IntToFloat", "f0.rgba", "i1.rgba")
		]), {width: width, height: 1, inputs: {a: image(ONE, width, 1)}});
		for (name in ["FloatToBool", "FloatToInt"])
		{
			for (pair in [["r", "a"], ["rb", "ga"], ["gba", "rgb"], ["rgba", "rgba"]])
			{
				add('int.$name.${pair[0]}.${pair[1]}', program([COORD, tex(0, 4, "a"), out4()], fill("i1", 9).concat([
					sample("f1", 0),
					op(name, "i1." + pair[0], "f1." + pair[1]),
					op("IntToFloat", "f0.rgba", "i1.rgba")
				])), {width: width, height: 1, inputs: {a: image(ONE, width, 1)}});
			}
		}
		// One pixel for each number: its bits come as two halves, as a float holds only 24 of them
		function shown(id:String, code:Array<Dynamic>)
		{
			for (i in 0...INTS.length)
			{
				add('int.$id.${INTS[i]}', program([COORD, out4()], [op("LoadInt", "i1.rgba", INTS[i])].concat(code)), {width: 1, height: 1});
			}
		}
		shown("IntToFloat", [op("IntToFloat", "f0.rgba", "i1.rgba")]);
		shown("BoolToFloat", [op("BoolToFloat", "f0.rgba", "i1.rgba")]);
		shown("BoolToInt", [op("LoadFloat", "f0.rgba", 9), op("BoolToInt", "f0.rgba", "i1.rgba")]);
		shown("IntToBool", [op("IntToBool", "i2.rgba", "i1.rgba"), op("IntToFloat", "f0.rgba", "i2.rgba")]);
		for (name in ["Add", "Sub", "Mul"])
		{
			for (y in INTS)
			{
				for (x in INTS)
				{
					// A float holds only 24 bits of the answer, so its last channel says how far it is from the whole number expected
					var expected = switch (name)
					{
						case "Add": (x + y) | 0;
						case "Sub": (x - y) | 0;
						default: multiply(x, y);
					}
					add('int.$name.$x.$y', program([COORD, out4()], [
						op("LoadInt", "i1.rgba", x),
						op("LoadInt", "i2.rgba", y),
						op("LoadInt", "i3.rgba", expected),
						op(name, "i1.rgba", "i2.rgba"),
						op("IntToFloat", "f0.rgba", "i1.rgba"),
						op("Sub", "i1.rgba", "i3.rgba"),
						op("IntToFloat", "f0.a", "i1.a")
					]), {width: 1, height: 1});
				}
			}
		}
		for (channels in ["r", "rgba"])
		{
			add("int.Div." + channels, program([COORD, out4()], [
				op("LoadInt", "i1.rgba", 7),
				op("LoadInt", "i2.rgba", 2),
				op("Div", "i1." + channels, "i2." + channels),
				op("IntToFloat", "f0.rgba", "i1.rgba")
			]), {width: 1, height: 1});
		}
		for (name in ["Equal", "NotEqual", "LessThan", "LessThanEqual", "VectorEqual", "VectorNotEqual"])
		{
			for (y in [0, 1, -1, -2147483648])
			{
				shown('$name.$y', fill("i0", 9).concat([
					op("LoadInt", "i2.rgba", y),
					op(name, "i1.rgba", "i2.rgba"),
					op("IntToFloat", "f0.rgba", "i0.rgba")
				]));
			}
		}
	}

	static function multiply(x:Int, y:Int):Int return (x : haxe.Int32) * (y : haxe.Int32);

	static function logic()
	{
		for (name in ["LogicalNot", "LogicalAnd", "LogicalOr", "LogicalXor"])
		{
			for (x in [0, 1, 2, -1, 3])
			{
				for (y in [0, 1, 2, -1, 3])
				{
					add('logic.$name.$x.$y', program([COORD, out4()], fill("i0", 9).concat([
						op("LoadInt", "i1.rgba", x),
						op("LoadInt", "i2.rgba", y),
						op(name, "i1.g", "i2.b"),
						op("IntToFloat", "f1.rgba", "i1.rgba"),
						op("IntToFloat", "f2.rgba", "i0.rgba"),
						op("Mov", "f0.rg", "f1.rg"),
						op("Mov", "f0.ba", "f2.rg")
					])), {width: 1, height: 1});
				}
			}
		}
		for (name in ["BoolAny", "BoolAll"])
		{
			for (bits in 0...16)
			{
				for (channels in ["rgba", "gb", "r", "abg"])
				{
					add('logic.$name.$bits.$channels', program([COORD, out4()], fill("i0", 9).concat(fill("i2", 9)).concat([
						op("LoadInt", "i1.r", bits & 1),
						op("LoadInt", "i1.g", (bits >> 1) & 1),
						op("LoadInt", "i1.b", (bits >> 2) & 1),
						op("LoadInt", "i1.a", (bits >> 3) & 1),
						op(name, "i2.r", "i1." + channels),
						op("IntToFloat", "f1.rgba", "i2.rgba"),
						op("IntToFloat", "f2.rgba", "i0.rgba"),
						op("Mov", "f0.rg", "f1.rg"),
						op("Mov", "f0.ba", "f2.rg")
					])), {width: 1, height: 1});
				}
			}
		}
	}

	// ---- if, else and select

	static function flow()
	{
		for (x in [0, 1, 2, -1, 256, -2147483648])
		{
			add('flow.if.$x', program([COORD, out4()], [
				op("LoadInt", "i1.g", x),
				OpIf(reg("i1.g")),
				op("LoadFloat", "f0.r", 1),
				OpElse,
				op("LoadFloat", "f0.g", 1),
				OpEndIf,
				OpIf(reg("i1.g")),
				op("LoadFloat", "f0.b", 1),
				OpEndIf
			]), {width: 1, height: 1});
			for (kind in ["f", "i"])
			{
				for (shape in [["40", "00", "00", "40"], ["f0", "00", "1b", "e4"], ["f0", "e4", "1b", "e4"], ["a0", "40", "1b", "e4"], ["f3", "00", "1b", "e4"], ["f3", "1b", "1b", "e4"]])
				{
					var high = kind == "f" ? "00" : "80";
					var code:Array<Dynamic> = [
						op("LoadInt", "i1.r", x),
						op("LoadInt", "i1.g", 0),
						op("LoadInt", "i1.b", x),
						op("LoadInt", "i1.a", 0)
					];
					for (i in 0...4)
					{
						var channel = "rgba".charAt(i);
						code.push(op(kind == "f" ? "LoadFloat" : "LoadInt", kind + "2." + channel, 10 + i));
						code.push(op(kind == "f" ? "LoadFloat" : "LoadInt", kind + "3." + channel, 20 + i));
					}
					// dst 4, condition i1, then 2, else 3
					code.push('3304$high${shape[0]}0180${shape[1]}0002$high${shape[2]}0003$high${shape[3]}00');
					code.push(kind == "f" ? op("Mov", "f0.rgba", "f4.rgba") : op("IntToFloat", "f0.rgba", "i4.rgba"));
					add('flow.select.$kind.$x.${shape.join(".")}', program([COORD, out4()], code), {width: 1, height: 1});
				}
			}
		}
		// Which pixels take which way, one within another
		add("flow.nested", program([COORD, out4()], [
			op("LoadFloat", "f1.r", 2),
			op("LoadFloat", "f1.g", 3),
			op("LessThan", "f10.r", "f1.r"),
			op("Mov", "i1.r", "i0.r"),
			op("LessThan", "f10.g", "f1.g"),
			op("Mov", "i1.g", "i0.r"),
			OpIf(reg("i1.r")),
			OpIf(reg("i1.g")),
			op("LoadFloat", "f0.r", 1),
			OpElse,
			op("LoadFloat", "f0.r", 2),
			OpEndIf,
			OpElse,
			OpIf(reg("i1.g")),
			op("LoadFloat", "f0.r", 3),
			OpElse,
			op("LoadFloat", "f0.r", 4),
			OpEndIf,
			OpEndIf,
			op("Mov", "f0.gb", "f10.rg")
		].map(o -> o)), {width: 4, height: 6}, true);
		add("flow.open", program([COORD, out4()], [op("LoadInt", "i1.r", 1), OpIf(reg("i1.r")), op("LoadFloat", "f0.r", 1)]), {width: 1, height: 1});
		add("flow.end.alone", program([COORD, out4()], [OpEndIf, op("LoadFloat", "f0.r", 1)]), {width: 1, height: 1});
		add("flow.else.alone", program([COORD, out4()], [OpElse, op("LoadFloat", "f0.r", 1)]), {width: 1, height: 1});
		add("flow.else.twice", program([COORD, out4()], [
			op("LoadInt", "i1.r", 1),
			OpIf(reg("i1.r")),
			op("LoadFloat", "f0.r", 1),
			OpElse,
			op("LoadFloat", "f0.g", 1),
			OpElse,
			op("LoadFloat", "f0.b", 1),
			OpEndIf
		]), {width: 1, height: 1});
		add("flow.nop", program([COORD, out4()], [OpNop, op("LoadFloat", "f0.r", 1), OpNop]), {width: 1, height: 1});
	}

	// ---- pictures

	static function sampling()
	{
		add("sample.outCoord", program([COORD, out4()], [op("Mov", "f0.rg", "f10.rg")]), {width: 5, height: 3}, true);
		// A picture of 3 by 2 pixels, read at places in and around it
		var places:Array<Float> = [];
		for (y in [-1.5, -0.5, -0.25, 0, 0.25, 0.5, 0.75, 1, 1.5, 1.75, 2, 2.5])
		{
			for (x in [-2.5, -0.75, -0.5, -0.001, 0, 0.3, 0.5, 0.9999, 1, 1.25, 1.5, 2.5, 2.75, 2.999, 3, 3.5]) places = places.concat([x, y, 0, 0]);
		}
		for (x in [Math.NaN, Math.POSITIVE_INFINITY, Math.NEGATIVE_INFINITY, 1e10, -1e10, 2147483648, 32768.5, 65536.5]) places = places.concat([x, 0.5, 0, 0, 0.5, x, 0, 0]);
		var count = Std.int(places.length / 4);
		for (channels in 1...5)
		{
			var picture = [for (i in 0...6 * channels) i * i + 1.25];
			for (name in ["SampleNearest", "SampleLinear"])
			{
				for (kind in ["bytes", "vector"])
				{
					add('sample.$name.$channels.$kind', program([COORD, tex(0, channels, "a"), tex(1, 4, "at"), out4()],
						fill("f0", 9).concat([sample("f1", 1), op(name, "f0.rgba", "f1.rg", 0)])),
						{width: count, height: 1, inputs: {a: image(picture, 3, 2, kind), at: image(places, count, 1)}});
				}
			}
		}
		var wide = [for (i in 0...24) i * i + 1.25];
		for (name in ["SampleNearest", "SampleLinear"])
		{
			for (channels in ["r", "a", "gb", "rga"])
			{
				add('sample.$name.mask.$channels', program([COORD, tex(0, 4, "a"), out4()], fill("f0", 9).concat([op(name, "f0." + channels, "f10.gr", 0)])),
					{width: 2, height: 3, inputs: {a: image(wide, 3, 2)}});
			}
			// With one channel, and a mask of others
			for (channels in ["g", "ga"])
			{
				add('sample.$name.one.$channels', program([COORD, tex(0, 1, "a"), out4()], fill("f0", 9).concat([op(name, "f0." + channels, "f10.rg", 0)])),
					{width: 2, height: 2, inputs: {a: image([1, 2, 3, 4], 2, 2)}});
			}
			// Bitmaps: straight or multiplied alpha, and one without
			var pixels = "80ff8040" + "ff102030" + "00ffffff" + "01ff0000" + "407f7f7f" + "ffffffff";
			for (transparent in [true, false])
			{
				for (channels in [4, 3, 2, 1])
				{
					add('sample.$name.bitmap.$channels.$transparent', program([COORD, tex(0, channels, "a"), out4()],
						fill("f0", 9).concat([op(name, "f0.rgba", "f10.rg", 0)])),
						{width: 3, height: 2, inputs: {a: {kind: "bitmap", width: 3, height: 2, data: pixels, transparent: transparent}}});
				}
			}
			// Whole numbers as the place
			var number = name == "SampleNearest" ? "30" : "31";
			add('sample.$name.int', program([COORD, tex(0, 4, "a"), out4()], [op("LoadInt", "i1.r", 2), op("LoadInt", "i1.g", 1), '${number}0000f1' + "01801b00"]),
				{width: 1, height: 1, inputs: {a: image(wide, 3, 2)}});
			add('sample.$name.missing', program([COORD, tex(0, 4, "a"), out4()], [op(name, "f0.rgba", "f10.rg", 3)]),
				{width: 1, height: 1, inputs: {a: image(wide, 3, 2)}});
			// With the bits of a matrix, which loads
			add('sample.$name.bits', program([COORD, tex(0, 4, "a"), out4()], ['${number}0000f5' + "0a001b00"]),
				{width: 3, height: 2, inputs: {a: image(wide, 3, 2)}});
		}
		// Inputs that lack something
		var one = program([COORD, tex(0, 4, "a"), out4()], [sample("f0", 0)]);
		add("input.none", one, {width: 1, height: 1});
		add("input.short", one, {width: 1, height: 1, inputs: {a: image([1, 2, 3], 1, 1)}});
		add("input.long", one, {width: 1, height: 1, inputs: {a: image([1, 2, 3, 4, 5], 1, 1)}});
		add("input.size", one, {width: 1, height: 1, inputs: {a: image([1, 2, 3, 4], 0, 1)}});
		add("input.negative", one, {width: 1, height: 1, inputs: {a: image([1, 2, 3, 4], -1, -1)}});
		// Two pictures whose places in the program aren't in order, and one that no instruction reads
		add("input.order", program([COORD, tex(1, 4, "second"), tex(0, 4, "first"), out4()], [sample("f0", 0), sample("f1", 1), op("Mov", "f0.rg", "f1.rg")]), {
			width: 1,
			height: 1,
			inputs: {first: image([1, 2, 3, 4], 1, 1), second: image([5, 6, 7, 8], 1, 1)}
		}, true);
		add("input.unread", program([COORD, tex(0, 4, "a"), tex(1, 4, "b"), out4()], [sample("f0", 0)]), {width: 1, height: 1, inputs: {a: image([1, 2, 3, 4], 1, 1)}});
		add("input.same", program([COORD, tex(0, 4, "a"), tex(0, 4, "b"), out4()], [sample("f0", 0)]), {
			width: 1,
			height: 1,
			inputs: {a: image([1, 2, 3, 4], 1, 1), b: image([5, 6, 7, 8], 1, 1)}
		}, true);
	}

	// ---- the results

	static function outputs()
	{
		var numbers:Array<Dynamic> = [for (i in 0...4) op("LoadFloat", "f3." + "rgba".charAt(i), i + 0.25)];
		var types = [TFloat, TFloat2, TFloat3, TFloat4];
		for (target in ["bytes", "vector", "bitmap"])
		{
			for (n in 1...5)
			{
				add('output.float$n.$target', program([COORD, param("dst", types[n - 1], "f3." + "rgba".substr(0, n), true)], numbers),
					{width: 2, height: 2, target: target});
			}
		}
		add("output.float3.gba", program([COORD, param("dst", TFloat3, "f3.gba", true)], numbers), {width: 1, height: 1});
		add("output.float2.ra", program([COORD, param("dst", TFloat2, "f3.ra", true)], numbers), {width: 1, height: 1});
		add("output.float4.r", program([COORD, param("dst", TFloat4, "f3.r", true)], numbers), {width: 1, height: 1});
		add("output.float.rgba", program([COORD, param("dst", TFloat, "f3.rgba", true)], numbers), {width: 1, height: 1});
		add("output.float2.rgba", program([COORD, param("dst", TFloat2, "f3.rgba", true)], numbers), {width: 1, height: 1});
		add("output.int", program([COORD, param("dst", TFloat4, "i3.rgba", true)], numbers.concat([op("LoadInt", "i3.rgba", 3)])), {width: 1, height: 1});
		add("output.two", program([COORD, param("dst", TFloat4, "f3.rgba", true), param("more", TFloat4, "f4.rgba", true)],
			numbers.concat([op("LoadFloat", "f4.rgba", 9)])), {width: 1, height: 1}, true);
		add("output.none", program([COORD], numbers), {width: 1, height: 1}, true);
		add("output.unwritten", program([COORD, out4()], []), {width: 1, height: 1});
		// What a bitmap makes of a color: rounding, limits, and alpha
		var shades:Array<Float> = [];
		for (i in 0...64) shades = shades.concat([i / 255 / 4 + 0.2, i / 40 - 0.3, 1, 1]);
		for (alpha in [0, 0.25, 0.5, 0.7, 1, 1.5, -1, Math.NaN, 0.001, 0.002, 0.003, 0.004]) shades = shades.concat([1, 0.5, alpha / 2, alpha, alpha, alpha / 2, 0, alpha]);
		shades = shades.concat([Math.NaN, Math.POSITIVE_INFINITY, Math.NEGATIVE_INFINITY, 1, 0.5 / 255, 0.49999 / 255, 1.5 / 255, 1, 2.5 / 255, 254.5 / 255, 253.5 / 255, 1]);
		var width = Std.int(shades.length / 4);
		add("output.colors", program([COORD, tex(0, 4, "a"), out4()], [sample("f0", 0)]), {width: width, height: 1, target: "bitmap", inputs: {a: image(shades, width, 1)}});
		add("output.colors3", program([COORD, tex(0, 4, "a"), param("dst", TFloat3, "f0.rgb", true)], [sample("f0", 0)]),
			{width: width, height: 1, target: "bitmap", inputs: {a: image(shades, width, 1)}});
	}

	// ---- parameters and what Shader.data says

	static function parameters()
	{
		var metas = [
			{key: "minValue", value: PFloat2(-1.5, 0)},
			{key: "maxValue", value: PFloat2(100, 1e10)},
			{key: "defaultValue", value: PFloat2(0.5, 25)},
			{key: "description", value: PString("How large it is")}
		];
		var whole = [
			{key: "minValue", value: PInt(0)},
			{key: "maxValue", value: PInt(32767)},
			{key: "defaultValue", value: PInt(65535)}
		];
		var head = [
			{key: "namespace", value: PString("somewhere")},
			{key: "vendor", value: PString("someone")},
			{key: "version", value: PInt(3)},
			{key: "factor", value: PFloat(0.1)},
			{key: "pair", value: PInt2(1, 65534)},
			{key: "name", value: PString("another name")}
		];
		add("data.plain", hexed({
			version: 1,
			name: "kernel",
			metadatas: head,
			parameters: [
				{name: "_OutCoord", metas: [], p: Parameter(TFloat2, false, reg("f10.rg"))},
				{name: "src", metas: [{key: "description", value: PString("A picture")}], p: Texture(4, 0)},
				{name: "size", metas: metas, p: Parameter(TFloat2, false, reg("f1.rg"))},
				{name: "count", metas: whole, p: Parameter(TInt, false, reg("i1.r"))},
				{name: "dst", metas: [{key: "description", value: PString("The result")}], p: Parameter(TFloat4, true, reg("f0.rgba"))}
			],
			code: [cast op("Mov", "f0.rg", "f1.rg")]
		}), {width: 1, height: 1, inputs: {src: image([1, 2, 3, 4], 1, 1)}}, true);
		add("data.version2", "a502000000" + "a4010074" + bytes(out4()) + "", null, true);
		add("data.noversion", "a4010074" + bytes(out4()), null, true);
		add("data.noname", "a501000000" + bytes(out4()), null, true);
		add("data.emptyname", "a501000000a40000" + bytes(out4()), null, true);
		add("data.twonames", "a501000000a4010061a4010062" + bytes(out4()), null, true);
		add("data.nothing.but.output", bytes(out4()), null, true);
		add("data.meta.last", "a501000000a4010074" + bytes(out4()) + "a008636f756e74000500", null, true);
		add("data.meta2.first", "a501000000a4010074" + "a208636f756e74000500" + bytes(out4()), null, true);
		add("data.same.name", "a501000000a4010074" + bytes(param("p", TFloat, "f1.r")) + bytes(param("p", TFloat2, "f2.rg")) + bytes(out4()), null, true);

		// Each type: what it starts with, how its value reaches the registers, and a value that doesn't fit
		var kinds = [
			{type: "01", n: 1, reg: "0100", mask: "08", size: 4}, {type: "02", n: 2, reg: "0100", mask: "0c", size: 4},
			{type: "03", n: 3, reg: "0100", mask: "0e", size: 4}, {type: "04", n: 4, reg: "0100", mask: "0f", size: 4},
			{type: "05", n: 4, reg: "0100", mask: "02", size: 4}, {type: "06", n: 9, reg: "0100", mask: "03", size: 4},
			{type: "07", n: 16, reg: "0100", mask: "04", size: 4}, {type: "08", n: 1, reg: "0180", mask: "08", size: 2},
			{type: "09", n: 2, reg: "0180", mask: "0c", size: 2}, {type: "0a", n: 3, reg: "0180", mask: "0e", size: 2},
			{type: "0b", n: 4, reg: "0180", mask: "0f", size: 2}, {type: "0d", n: 1, reg: "0180", mask: "08", size: 2},
			{type: "0e", n: 2, reg: "0180", mask: "0c", size: 2}, {type: "0f", n: 3, reg: "0180", mask: "0e", size: 2},
			{type: "10", n: 4, reg: "0180", mask: "0f", size: 2}
		];
		for (kind in kinds)
		{
			var whole = kind.size == 2;
			var show:Array<Dynamic> = whole ? [op("IntToFloat", "f0.rgba", "i1.rgba")] : [op("Mov", "f0.rgba", "f1.rgba")];
			var raw = "a101" + kind.type + kind.reg + kind.mask + "7000";
			var standard = "";
			for (i in 0...kind.n) standard += whole ? ["0100", "0000", "ffff", "0200"][i % 4] : hex([[1.5, -2, 0.1, 3e30][i % 4]]);
			var preset = "a2" + kind.type + text("defaultValue") + standard;
			add('param.${kind.type}.unset', program([COORD, raw, out4()], show), {width: 1, height: 1}, true);
			add('param.${kind.type}.default', program([COORD, raw + preset, out4()], show), {width: 1, height: 1}, true);
			var given:Array<Dynamic> = [for (i in 0...kind.n) i + 1.75];
			add('param.${kind.type}.given', program([COORD, raw + preset, out4()], show), {width: 1, height: 1, params: {p: given}}, true);
			add('param.${kind.type}.short', program([COORD, raw, out4()], show), {width: 1, height: 1, params: {p: given.slice(1)}}, true);
			add('param.${kind.type}.long', program([COORD, raw, out4()], show), {width: 1, height: 1, params: {p: given.concat([7])}}, true);
			var other:Array<Dynamic> = [true, "2.5", null, "x"];
			add('param.${kind.type}.other', program([COORD, raw, out4()], show), {width: 1, height: 1, params: {p: [for (i in 0...kind.n) other[i % 4]]}}, true);
			add('param.${kind.type}.other2', program([COORD, raw, out4()], show), {width: 1, height: 1, params: {p: [for (i in 0...kind.n) other[(i + 2) % 4]]}}, true);
			if (kind.type == "06" || kind.type == "07")
			{
				for (row in 1...(kind.n == 9 ? 3 : 4))
				{
					add('param.${kind.type}.given.$row', program([COORD, raw, out4()], [op("Mov", "f0.rgba", 'f${row + 1}.rgba')]),
						{width: 1, height: 1, params: {p: given}});
				}
			}
			// The mask is another than the type asks for
			for (mask in ["0f", "01", "00", "05"])
			{
				add('param.${kind.type}.mask.$mask', program([COORD, "a101" + kind.type + kind.reg + mask + "7000", out4()], show),
					{width: 1, height: 1, params: {p: given}});
			}
			// Kept in a register of the other kind
			var crossed = kind.reg == "0100" ? "0180" : "0100";
			add('param.${kind.type}.crossed', program([COORD, "a101" + kind.type + crossed + kind.mask + "7000", out4()], [
				op("IntToFloat", "f0.rgba", "i1.rgba"),
				op("Add", "f0.rgba", "f1.rgba")
			]), {width: 1, height: 1, params: {p: given}}, true);
		}
		// Whole numbers and booleans from what isn't one
		for (value in ([0.4, 0.5, 0.9, 1.5, 2.5, -0.5, -1.5, -2.5, 3000000000, -3000000000, 5000000000, "NaN", true, false, "3"]:Array<Dynamic>))
		{
			add('param.08.value.$value', program([COORD, "a10108018008" + "7000", out4()], [op("IntToFloat", "f0.rgba", "i1.rgba")]), {width: 1, height: 1, params: {p: [value]}});
			add('param.0d.value.$value', program([COORD, "a1010d018008" + "7000", out4()], [op("IntToFloat", "f0.rgba", "i1.rgba")]), {width: 1, height: 1, params: {p: [value]}});
			add('param.01.value.$value', program([COORD, "a10101010008" + "7000", out4()], [op("Mov", "f0.rgba", "f1.rgba")]), {width: 1, height: 1, params: {p: [value]}});
		}
		// Metadata of a type that isn't the parameter's, and of types that nothing knows
		for (type in ["00", "11", "7f"]) add("meta.type." + type, "a501000000a4010074a0" + type + "6b000100" + bytes(out4()), null, true);
		add("meta.default.other", program([COORD, bytes(param("p", TFloat2, "f1.rg")) + "a201" + text("defaultValue") + hex([5]), out4()], [op("Mov", "f0.rgba", "f1.rgba")]), {width: 1, height: 1}, true);
		add("meta.default.int", program([COORD, bytes(param("p", TFloat, "f1.r")) + "a208" + text("defaultValue") + "0500", out4()], [op("Mov", "f0.rgba", "f1.rgba")]), {width: 1, height: 1}, true);
		add("meta.default.output", program([COORD, bytes(out4()) + "a204" + text("defaultValue") + hex([5, 6, 7, 8])], []), {width: 1, height: 1}, true);
		for (kind in [
			{type: "05", n: 4}, {type: "06", n: 9}, {type: "07", n: 16}, {type: "03", n: 3}
		])
		{
			add("meta.value." + kind.type, "a501000000a4010074a0" + kind.type + "6b00" + hex([for (i in 0...kind.n) i + 1]) + bytes(out4()), null, true);
		}
		for (kind in [{type: "0d", n: 1}, {type: "0e", n: 2}, {type: "0f", n: 3}, {type: "10", n: 4}, {type: "08", n: 1}, {type: "0a", n: 3}, {type: "0b", n: 4}])
		{
			add("meta.value." + kind.type, "a501000000a4010074a0" + kind.type + "6b00" + ["0100", "0000", "ff7f", "00ff"].slice(0, kind.n).join("") + bytes(out4()), null, true);
		}
		// The place in the result, where the program asks for it in another way
		add("coord.other.name", program([bytes(param("OutCoord", TFloat2, "f10.rg")), out4()], [op("Mov", "f0.rg", "f10.rg")]), {width: 2, height: 2}, true);
		add("coord.other.type", program([bytes(param("_OutCoord", TFloat4, "f10.rgba")), out4()], [op("Mov", "f0.rgba", "f10.rgba")]), {width: 2, height: 2}, true);
		add("coord.other.mask", program([bytes(param("_OutCoord", TFloat2, "f10.ba")), out4()], [op("Mov", "f0.rgba", "f10.rgba")]), {width: 2, height: 2}, true);
		add("coord.int", program(["a1010900" + "80" + "0c" + text("_OutCoord"), out4()], [op("IntToFloat", "f0.rgba", "i0.rgba")]), {width: 2, height: 2}, true);
		add("coord.second", program([COORD, bytes(param("q", TFloat2, "f3.rg")), bytes(param("_OutCoord", TFloat2, "f4.rg")), out4()], [op("Mov", "f0.rg", "f10.rg"), op("Mov", "f0.ba", "f4.rg")]), {width: 2, height: 2}, true);
		add("coord.changed", program([COORD, out4()], [op("Mov", "f0.rg", "f10.rg"), op("LoadFloat", "f10.r", 50), op("Mov", "f0.ba", "f10.rg")]), {width: 3, height: 2});
	}

	// ---- what the first answers left open

	static function more()
	{
		// How finely a place is read: a picture whose numbers say where between two pixels it was
		var places:Array<Float> = [];
		for (i in 0...1025) places = places.concat([1 + i / 1024, 0.5, 0, 0]);
		for (i in 6...22) places = places.concat([1 - Math.pow(2, -i), 0.5, 0, 0, 1 + Math.pow(2, -i), 0.5, 0, 0, 1.5 - Math.pow(2, -i), 0.5, 0, 0, 1.5 + Math.pow(2, -i), 0.5, 0, 0]);
		// A walk that repeats itself, through both directions at once
		var seed = 1;
		for (i in 0...400)
		{
			seed = (seed * 1103 + 12345) & 0xFFFFF;
			var x = seed / 0x100000 * 5 - 1;
			seed = (seed * 1103 + 12345) & 0xFFFFF;
			places = places.concat([x, seed / 0x100000 * 4 - 1, 0, 0]);
		}
		for (i in 14...33) places = places.concat([Math.pow(2, i), 0.5, 0, 0, Math.pow(2, i) * 0.9999, 0.5, 0, 0, -Math.pow(2, i), 0.5, 0, 0]);
		var count = Std.int(places.length / 4);
		var pixels = "80ff8040" + "ff102030" + "00ffffff" + "01ff0000" + "407f7f7f" + "ffffffff";
		for (name in ["SampleNearest", "SampleLinear"])
		{
			var code = program([COORD, tex(0, 4, "a"), tex(1, 4, "at"), out4()], [sample("f1", 1), op(name, "f0.rgba", "f1.rg", 0)]);
			var at = image(places, count, 1);
			add('sample.$name.fine', code, {width: count, height: 1, inputs: {a: image([for (i in 0...24) i * i * 1024], 3, 2), at: at}});
			add('sample.$name.fine.bitmap', code, {width: count, height: 1, inputs: {a: {kind: "bitmap", width: 3, height: 2, data: pixels}, at: at}});
			// Numbers that a picture can hold and a color can't
			add('sample.$name.special', program([COORD, tex(0, 4, "a"), tex(1, 4, "at"), out4()], [sample("f1", 1), op(name, "f0.rgba", "f1.rg", 0)]), {
				width: 6,
				height: 1,
				inputs: {
					a: image([Math.NaN, Math.POSITIVE_INFINITY, 1e-40, 3e38, 1, 1, 1, 3e38, 0, 0, 0, 0], 3, 1),
					at: image([0.5, 0.5, 0, 0, 1, 0.5, 0, 0, 1.5, 0.5, 0, 0, 1.75, 0.5, 0, 0, 2.5, 0.5, 0, 0, 0.75, 0.5, 0, 0], 6, 1)
				}
			});
		}

		// Masks that don't fit the numbers, for the instructions that take any
		var given:Array<Dynamic> = [op("LoadInt", "i1.r", 0), op("LoadInt", "i1.g", 1), op("LoadInt", "i1.b", 2), op("LoadInt", "i1.a", 0)].concat(fill("i2", 9)).concat(fill("i0", 7));
		given = given.concat([op("LoadFloat", "f1.r", 0), op("LoadFloat", "f1.g", 1), op("LoadFloat", "f1.b", 2.5), op("LoadFloat", "f1.a", 0)]);
		given = given.concat([op("LoadFloat", "f2.r", 0), op("LoadFloat", "f2.g", 5), op("LoadFloat", "f2.b", 2.5), op("LoadFloat", "f2.a", 6), op("LoadFloat", "f3.rgba", 9)]);
		given = given.concat([op("LoadInt", "i3.r", 0), op("LoadInt", "i3.g", 5), op("LoadInt", "i3.b", 2), op("LoadInt", "i3.a", 6)]);
		for (code in ["37", "38", "39", "3a", "3b", "3bi", "3c", "3ci", "3d", "3e"])
		{
			var number = code.substr(0, 2);
			var toFloat = number == "38" || number == "3a";
			var compares = number == "3b" || number == "3c";
			var fromFloat = number == "37" || code == "3b" || code == "3c";
			for (mask in ["f3", "f0", "f1", "83", "40", "43", "13", "60", "61", "53", "a2", "e2", "72", "03", "00", "f7", "87", "4b", "ff", "f4"])
			{
				for (swizzle in ["1b", "e4", "55", "00"])
				{
					// dst is what a comparison compares
					var dst = compares ? (fromFloat ? "0200" : "0380") : (toFloat ? "0300" : "0280");
					var src = fromFloat ? "0100" : "0180";
					var shown = compares ? "i0" : "i2";
					add('mask.$code.$mask.$swizzle', program([COORD, out4()], given.concat([
						'$number$dst$mask$src${swizzle}00',
						toFloat ? op("Mov", "f0.rgba", "f3.rgba") : op("IntToFloat", "f0.rgba", shown + ".rgba")
					])), {width: 1, height: 1});
				}
			}
		}
		// Both at once: what is left in i0 when the answer goes elsewhere
		for (number in ["3d", "3e"])
		{
			for (bits in 0...16)
			{
				for (mask in ["80", "20", "81", "82", "83", "f3", "23"])
				{
					add('mask.$number.bits$bits.$mask', program([COORD, out4()], fill("i2", 9).concat([
						op("LoadInt", "i1.r", bits & 1),
						op("LoadInt", "i1.g", (bits >> 1) & 1),
						op("LoadInt", "i1.b", (bits >> 2) & 1),
						op("LoadInt", "i1.a", (bits >> 3) & 1),
						'${number}0280${mask}01801b00',
						op("IntToFloat", "f0.rgba", "i2.rgba")
					])), {width: 1, height: 1});
				}
			}
		}
		var wide = [for (i in 0...24) i * i + 1.25];
		for (number in ["30", "31"])
		{
			for (mask in ["f1", "f0", "f3", "80", "81", "83", "f5", "35", "31", "f9", "fd", "01", "05", "72", "d1"])
			{
				for (swizzle in ["1b", "b1", "00"])
				{
					add('mask.$number.$mask.$swizzle', program([COORD, tex(0, 4, "a"), out4()], fill("f0", 9).concat(['${number}0000${mask}0a00${swizzle}00'])),
						{width: 3, height: 2, inputs: {a: image(wide, 3, 2)}});
				}
			}
		}
		// The rest of matrix encodings: Normalize, and the masks of a product
		for (mask in ["f6", "f7", "06", "0a", "0e", "e6"])
		{
			add('mask.23.$mask', program([COORD, param("m", TFloat4x4, "f4"), param("n", TFloat4x4, "f8"), out4()], ['230400${mask}08001b00', op("Mov", "f0.rgba", "f4.rgba")]),
				{width: 1, height: 1, params: {m: hex([for (i in 0...16) i + 1]), n: hex([for (i in 0...16) i * 2 - 3])}});
		}

		for (kind in ["f", "i"])
		{
			for (x in [3, 257])
			{
				add('flow.select.$kind.more.$x', program([COORD, out4()], [
					op("LoadInt", "i1.r", x),
					op(kind == "f" ? "LoadFloat" : "LoadInt", kind + "2.rgba", 10),
					op(kind == "f" ? "LoadFloat" : "LoadInt", kind + "3.rgba", 20),
					kind == "f" ? "33040080018000000200000003000000" : "33048080018000000280000003800000",
					kind == "f" ? op("Mov", "f0.rgba", "f4.rgba") : op("IntToFloat", "f0.rgba", "i4.rgba")
				]), {width: 1, height: 1});
			}
		}

		// Registers that are more than one thing in one instruction
		function own(id:String, code:Array<Dynamic>)
		{
			add("own." + id, program([COORD, tex(0, 4, "a"), tex(1, 4, "b"), out4()], [sample("f1", 0), sample("f2", 1)].concat(code)),
				{width: 1, height: 1, inputs: {a: image([1.5, -2.25, 3, 0.125], 1, 1), b: image([2, 0.5, -4, 8], 1, 1)}});
		}
		for (pair in [["rgba", "abgr"], ["rgb", "gbr"], ["rgb", "rrr"], ["rg", "gr"], ["gba", "rgb"]])
		{
			own('Normalize.${pair[0]}.${pair[1]}', [op("Normalize", "f1." + pair[0], "f1." + pair[1]), op("Mov", "f0.rgba", "f1.rgba")]);
			own('Distance.${pair[0]}.${pair[1]}', [op("Distance", "f1." + pair[0], "f1." + pair[1]), op("Mov", "f0.rgba", "f1.rgba")]);
			own('DotProduct.${pair[0]}.${pair[1]}', [op("DotProduct", "f1." + pair[0], "f1." + pair[1]), op("Mov", "f0.rgba", "f1.rgba")]);
			for (name in ["Div", "Atan2", "Pow", "Mod", "Min", "Max", "Step", "Rcp", "Abs", "Sin", "Floor"])
			{
				own('$name.${pair[0]}.${pair[1]}', [op(name, "f1." + pair[0], "f1." + pair[1]), op("Mov", "f0.rgba", "f1.rgba")]);
			}
		}
		own("Length", [op("Length", "f1.g", "f1.rgba"), op("Mov", "f0.rgba", "f1.rgba")]);
		own("CrossProduct.rrg", [op("CrossProduct", "f1.rgb", "f1.rrg"), op("Mov", "f0.rgba", "f1.rgba")]);
		own("CrossProduct.gba", [op("CrossProduct", "f1.gba", "f1.rgb"), op("Mov", "f0.rgba", "f1.rgba")]);
		own("SampleNearest", [op("LoadFloat", "f1.r", 0.5), op("LoadFloat", "f1.g", 0.5), op("SampleNearest", "f1.rgba", "f1.rg", 1), op("Mov", "f0.rgba", "f1.rgba")]);
		// Comparisons whose sides are in i0, where the answer goes
		for (name in ["Equal", "NotEqual", "LessThan", "LessThanEqual", "VectorEqual", "VectorNotEqual"])
		{
			for (side in [0, 1])
			{
				for (channels in ["rgba", "abgr"])
				{
					var code:Array<Dynamic> = [];
					for (i in 0...4)
					{
						code.push(op("LoadInt", "i0." + "rgba".charAt(i), [1, 0, 1, 5][i]));
						code.push(op("LoadInt", "i1." + "rgba".charAt(i), [1, 1, 0, 1][i]));
					}
					code.push(side == 0 ? op(name, "i0.rgba", "i1." + channels) : op(name, "i1.rgba", "i0." + channels));
					code.push(op("IntToFloat", "f0.rgba", "i0.rgba"));
					own('$name.i0.$side.$channels', code);
				}
			}
		}
		// Matrices that lie over one another, and a vector within its matrix
		var two = [COORD, param("m", TFloat4x4, "f4"), param("n", TFloat4x4, "f8"), out4()];
		var set = {m: hex([for (i in 0...16) i + 1.5]), n: hex([for (i in 0...16) (i % 3 == 0 ? -1 : 0.5) * (i + 2)])};
		for (kind in ["2x2", "3x3", "4x4"])
		{
			for (name in ["Mov", "Add", "MatrixMatrixMult"])
			{
				for (pair in [[5, 4], [4, 5]])
				{
					for (row in 0...(kind == "2x2" ? 1 : Std.parseInt(kind)))
					{
						add('own.$name.$kind.${pair[0]}.${pair[1]}.$row', program(two, [op(name, 'f${pair[0]}.$kind', 'f${pair[1]}.$kind'), op("Mov", "f0.rgba", 'f${pair[0] + row}.rgba')]),
							{width: 1, height: 1, params: set});
					}
				}
			}
			for (name in ["MatrixVectorMult", "VectorMatrixMult"])
			{
				for (vector in [4, 5])
				{
					add('own.$name.$kind.$vector', program(two, [op(name, 'f$vector.' + "rgba".substr(0, Std.parseInt(kind)), 'f4.$kind'), op("Mov", "f0.rgba", 'f$vector.rgba')]),
						{width: 1, height: 1, params: set});
				}
			}
		}

		// Whole numbers divided, down from less than nothing as LoadInt has no such number
		for (pair in [[-7, 2], [7, -2], [-7, -2], [1000000, 7], [-1, 1], [1, 3], [-1, 3], [65535, 65535]])
		{
			add('int.Div.${pair[0]}.${pair[1]}', program([COORD, out4()], whole("i1", pair[0]).concat(whole("i2", pair[1])).concat([
				op("Div", "i1.rgba", "i2.rgba"),
				op("IntToFloat", "f0.rgba", "i1.rgba")
			])), {width: 1, height: 1});
		}
		for (name in ["Add", "Sub", "Mul"])
		{
			// In halves, as a float holds only 24 bits of the answer
			for (pair in [[2147483647, 1], [-2147483648, -1], [123456789, 987654321], [-5, 7]])
			{
				add('int.$name.wrap.${pair[0]}.${pair[1]}', program([COORD, out4()], whole("i1", pair[0]).concat(whole("i2", pair[1])).concat([
					op(name, "i1.rgba", "i2.rgba"),
					op("Mov", "i3.rgba", "i1.rgba"),
					op("LoadInt", "i4.a", 65535),
					op("LogicalAnd", "i3.a", "i4.a"),
					op("IntToFloat", "f0.rgba", "i1.rgba"),
					op("IntToFloat", "f0.a", "i3.a")
				])), {width: 1, height: 1});
			}
		}
		for (name in ["LessThan", "LessThanEqual", "Equal", "NotEqual"])
		{
			for (pair in [[-1, 1], [1, -1], [-2147483648, 2147483647], [-3, -3]])
			{
				add('int.$name.signed.${pair[0]}.${pair[1]}', program([COORD, out4()], fill("i0", 9).concat(whole("i1", pair[0])).concat(whole("i2", pair[1])).concat([
					op(name, "i1.rgba", "i2.rgba"),
					op("IntToFloat", "f0.rgba", "i0.rgba")
				])), {width: 1, height: 1});
			}
		}
		for (x in [2147483647, -2147483648, 16777217, 16777219, -16777217, 33554435])
		{
			add('int.IntToFloat.large.$x', program([COORD, out4()], whole("i1", x).concat([op("IntToFloat", "f0.rgba", "i1.rgba")])), {width: 1, height: 1});
		}

		// Values of parameters as only their bits can say them
		for (bits in ["7fc00000", "80000000", "7f800000", "ff800000", "4effffff", "4f000000", "cf000000", "cf000001"])
		{
			add('param.08.bits.$bits', program([COORD, "a10108018008" + "7000", out4()], [op("IntToFloat", "f0.rgba", "i1.rgba")]), {width: 1, height: 1, params: {p: bits}});
			add('param.01.bits.$bits', program([COORD, "a10101010008" + "7000", out4()], [op("Mov", "f0.rgba", "f1.rgba")]), {width: 1, height: 1, params: {p: bits}});
		}
		// Everything there can be about one parameter
		for (kind in ["float2", "int", "input", "whole"])
		{
			var parameters:Array<Dynamic> = switch (kind)
			{
				case "float2": [bytes(param("size", TFloat2, "f1.rg")) + "a202" + text("minValue") + hex([-1.5, 0]) + "a202" + text("maxValue") + hex([100, 1e10]) + "a202" + text("defaultValue") + hex([0.5, 25]) + "a20c" + text("description") + text("How large it is")];
				case "int": ["a10108018008" + text("count") + "a208" + text("minValue") + "0000" + "a208" + text("maxValue") + "ff7f" + "a208" + text("defaultValue") + "ffff"];
				case "input": [bytes(tex(0, 3, "src")) + "a20c" + text("description") + text("A picture") + "a201" + text("weight") + hex([0.25])];
				default: ["a00c" + text("namespace") + text("somewhere") + "a00c" + text("vendor") + text("someone") + "a008" + text("version") + "0300" + "a001" + text("factor") + hex([0.1]) + "a00c" + text("name") + text("another name")];
			}
			add('data.full.$kind', program(parameters.concat([out4()]), []), null, true);
		}
		// Names that are properties already, of the data and of a parameter
		for (name in ["name", "value", "index", "type"])
		{
			add('data.meta.$name', program([bytes(param("p", TFloat, "f1.r")) + "a20c" + text(name) + text("taken"), out4()], []), null, true);
			add('data.param.$name', program([param(name, TFloat, "f1.r"), out4()], []), null, true);
		}
		for (name in ["input", "width", "channels", "index"])
		{
			add('data.input.meta.$name', program([bytes(tex(0, 4, "a")) + "a20c" + text(name) + text("taken"), out4()], []), null, true);
		}

		add("flow.deep", program([COORD, out4()], cast [op("LoadInt", "i1.r", 1)].concat([for (_ in 0...300) OpIf(reg("i1.r"))]).concat([op("LoadFloat", "f0.r", 1)]).concat([for (_ in 0...300) OpEndIf])),
			{width: 1, height: 1});
		for (n in [100, 1000, 0x7FFF])
		{
			add('register.high.$n', program([COORD, out4()], [op("LoadFloat", 'f$n.rgba', 3), op("LoadInt", 'i$n.rgba', 4), op("Mov", "f0.rgba", 'f$n.rgba'), op("IntToFloat", "f0.g", 'i$n.g')]), {width: 1, height: 1});
		}
	}

	// Any whole number, as LoadInt keeps only 16 bits
	static function whole(register:String, value:Int):Array<Dynamic>
	{
		return [
			op("LoadInt", register + ".rgba", value >>> 16),
			op("LoadInt", "i90.rgba", 32768),
			op("Mul", register + ".rgba", "i90.rgba"),
			op("Add", register + ".rgba", register + ".rgba"),
			op("LoadInt", "i90.rgba", value & 0xFFFF),
			op("Add", register + ".rgba", "i90.rgba")
		];
	}

	// ---- what two vectors compared as one give: each pixel has another pair of them, of all that 0 and 1 make

	static function equal()
	{
		var some:Array<Float> = [], other:Array<Float> = [];

		for (pattern in 0...256)
		{
			for (i in 0...4)
			{
				some.push((pattern >> i) & 1);
				other.push((pattern >> (4 + i)) & 1);
			}
		}

		for (name in ["Equal", "NotEqual"])
		{
			for (kind in ["f", "i"])
			{
				for (channels in ["rgba.rgba", "rgba.abgr", "rgba.rrrr", "rgba.gbar", "rgb.rgb", "rgb.bra", "gba.gba", "rg.rg", "rg.gr", "ga.ga", "ga.ab", "r.r", "b.b", "b.a"])
				{
					var code = fill("i0", 9).concat([sample("f1", 0), sample("f2", 1)]);

					if (kind == "i")
					{
						code.push(op("FloatToInt", "i1.rgba", "f1.rgba"));
						code.push(op("FloatToInt", "i2.rgba", "f2.rgba"));
					}

					code.push(op(name, kind + "1." + channels.split(".")[0], kind + "2." + channels.split(".")[1]));
					code.push(op("IntToFloat", "f0.rgba", "i0.rgba"));
					add('equal.$name.$kind.$channels', program([COORD, tex(0, 4, "a"), tex(1, 4, "b"), out4()], code),
						{width: 16, height: 16, inputs: {a: image(some, 16, 16), b: image(other, 16, 16)}});
				}
			}
		}
	}

	// ---- the other ways a program is used: a filter, a fill and a blend mode

	static function drawn()
	{
		// The place as a color: 1 / 64 for each pixel
		var place:Array<Dynamic> = [
			op("Mov", "f1.rg", "f10.rg"),
			op("LoadFloat", "f2.rgba", 1 / 64),
			op("Mul", "f1.rg", "f2.rg"),
			op("LoadFloat", "f1.ba", 1),
			op("Mov", "f0.rgba", "f1.rgba")
		];
		var pixels = "80ff8040" + "ff102030" + "00ffffff" + "01ff0000" + "407f7f7f" + "ffffffff" + "ff00ff00" + "ff0000ff" + "c0804020";
		var picture = {kind: "bitmap", width: 3, height: 3, data: pixels};
		var where = [{id: "place", code: program([COORD, tex(0, 4, "a"), out4()], place)}];
		for (shift in [0, 0.25, 1, -1, 2.5])
		{
			for (name in ["SampleNearest", "SampleLinear"])
			{
				where.push({
					id: '$name.$shift',
					code: program([COORD, tex(0, 4, "a"), out4()], [op("Mov", "f1.rg", "f10.rg"), op("LoadFloat", "f2.rgba", shift), op("Add", "f1.rg", "f2.rg"), op(name, "f0.rgba", "f1.rg", 0)])
				});
			}
		}
		for (one in where)
		{
			add('drawn.filter.${one.id}', one.code, {width: 7, height: 7, way: "filter", picture: picture});
			add('drawn.filter.wide.${one.id}', one.code, {width: 7, height: 7, way: "filter", extension: 1, picture: picture});
			add('drawn.fill.${one.id}', one.code, {width: 7, height: 7, way: "fill", inputs: {a: picture}});
			add('drawn.fill.matrix.${one.id}', one.code, {width: 7, height: 7, way: "fill", matrix: [2, 0, 0, 2, 1, 0], inputs: {a: picture}});
			// On the display list, where most filters are
			add('shown.filter.${one.id}', one.code, {width: 7, height: 7, way: "shown", picture: picture});
			add('shown.filter.wide.${one.id}', one.code, {width: 7, height: 7, way: "shown", extension: 1, picture: picture});
			add('shown.filter.large.${one.id}', one.code, {width: 10, height: 10, way: "shown", scale: 2, picture: picture});
			add('shown.filter.alpha.${one.id}', one.code, {width: 7, height: 7, way: "shown", alpha: 0.5, picture: picture});
			add('drawn.fill.alpha.${one.id}', one.code, {width: 7, height: 7, way: "fill", alpha: 0.5, inputs: {a: picture}});
		}
		add("drawn.blend", program([COORD, tex(0, 4, "back"), tex(1, 4, "front"), out4()], [sample("f1", 0), sample("f2", 1), op("Mov", "f0.rg", "f1.rg"), op("Mov", "f0.ba", "f2.ra")]),
			{width: 5, height: 5, way: "blend", picture: picture});
		add("drawn.blend.place", program([COORD, tex(0, 4, "back"), tex(1, 4, "front"), out4()], place), {width: 5, height: 5, way: "blend", picture: picture});
		// One filter after the other, and an object that is not at a whole pixel
		for (one in [where[0], where[1]])
		{
			add('shown.twice.${one.id}', one.code, {width: 8, height: 8, way: "shown", twice: true, picture: picture});
			add('shown.twice.wide.${one.id}', one.code, {width: 9, height: 9, way: "shown", twice: true, extension: 1, picture: picture});
			add('shown.between.${one.id}', one.code, {width: 8, height: 8, way: "shown", at: 2.4, extension: 1, picture: picture});
			add('shown.between.large.${one.id}', one.code, {width: 9, height: 9, way: "shown", at: 2.4, scale: 1.5, picture: picture});
		}
		add("drawn.fill.none", program([COORD, out4()], place), {width: 7, height: 7, way: "fill"});
		add("drawn.fill.none.matrix", program([COORD, out4()], place), {width: 7, height: 7, way: "fill", matrix: [2, 0, 0, 2, 1, 0]});
		// A matrix that turns, one that turns and scales, and two that have no inverse
		var matrices:Array<Dynamic> = [
			{id: "turned", matrix: [0, 1, -1, 0, 5, 1]},
			{id: "slanted", matrix: [1.5, 0.5, -0.75, 1.25, 2, -1]},
			{id: "leaning", matrix: [1.5, 0.5, -0.75, 1.25, 2.2, -1.1]},
			{id: "zero", matrix: [0, 0, 0, 0, 2, 1]},
			{id: "flat", matrix: [1, 1, 1, 1, 2, 1]}
		];
		for (one in matrices)
		{
			add('drawn.fill.none.matrix.${one.id}', program([COORD, out4()], place), {width: 7, height: 7, way: "fill", matrix: one.matrix});
			add('drawn.fill.matrix.${one.id}.${where[1].id}', where[1].code, {width: 7, height: 7, way: "fill", matrix: one.matrix, inputs: {a: picture}});
		}
		// A part of a picture, to another place, on pixels that are there already
		var large = {kind: "bitmap", width: 5, height: 5, data: [for (i in 0...25) (i == 12 ? "80" : "ff") + pair(i % 5 * 40 + 20) + pair(Std.int(i / 5) * 40 + 20) + "80"].join("")};
		var half = {kind: "bitmap", width: 8, height: 8, data: [for (i in 0...64) "8000ff00"].join("")};
		var full = {kind: "bitmap", width: 8, height: 8, transparent: false, data: [for (i in 0...64) "ff00ff00"].join("")};
		var ways:Array<Dynamic> = [
			{id: "start", rect: [1, 2, 3, 2], point: [0, 0]},
			{id: "moved", rect: [1, 2, 3, 2], point: [2, 1]},
			{id: "before", rect: [1, 1, 4, 4], point: [-1, -2]},
			{id: "after", rect: [0, 0, 5, 5], point: [5, 6]},
			{id: "between", rect: [1.5, 1.25, 2, 2], point: [1.5, 0.75]},
			{id: "over", rect: [3, 3, 4, 4], point: [0, 0]},
			{id: "under", rect: [-1, -2, 4, 4], point: [0, 0]},
			{id: "half", rect: [1, 1, 3, 3], point: [1, 1], behind: half},
			{id: "full", rect: [1, 1, 3, 3], point: [1, 1], behind: full},
			{id: "self", rect: [1, 1, 3, 3], point: [2, 2], self: true},
			{id: "whole", rect: [0, 0, 5, 5], point: [0, 0], self: true}
		];
		for (way in ways)
		{
			for (one in [where[0], where[1], where[4]])
			{
				for (extension in [0, 1])
				{
					var item:Dynamic = {width: 8, height: 8, way: "filter", picture: large, rect: way.rect, point: way.point};
					if (extension > 0) item.extension = extension;
					if (way.behind != null) item.behind = way.behind;
					if (way.self) item.self = true;
					add('drawn.filter.part.${way.id}.${extension > 0 ? "wide." : ""}${one.id}', one.code, item);
				}
			}
		}
		add("drawn.filter.none", program([COORD, out4()], place), {width: 7, height: 7, way: "filter", picture: picture});
	}

	static function pair(value:Int):String
	{
		return StringTools.hex(value, 2).toLowerCase();
	}

	// ---- metadata of every type, and names that meet

	static function names()
	{
		var values = [
			"01" => hex([0.25]), "02" => hex([1, 2.5]), "03" => hex([1, 2.5, 3]), "04" => hex([1, 2, 3, 4]), "05" => hex([1, 2, 3, 4]),
			"06" => hex([for (i in 0...9) i]), "07" => hex([for (i in 0...16) i]), "08" => "ffff", "09" => "01000280", "0a" => "010002000300",
			"0b" => "0100020003000400", "0c" => text("words"), "0d" => "0100", "0e" => "01000000", "0f" => "010000000200", "10" => "0100000002000300"
		];
		for (type in "01 02 03 04 05 06 07 08 09 0a 0b 0c 0d 0e 0f 10".split(" "))
		{
			var value = values[type];
			add('names.head.$type', "a501000000a4010074a0" + type + text("k") + value + bytes(out4()), null, true);
			add('names.float.$type', program([bytes(param("p", TFloat, "f1.r")) + "a2" + type + text("k") + value, out4()], []), null, true);
			add('names.float.default.$type', program([bytes(param("p", TFloat, "f1.r")) + "a2" + type + text("defaultValue") + value, out4()], [op("Mov", "f0.rgba", "f1.rgba")]),
				{width: 1, height: 1}, true);
			add('names.float4.$type', program([bytes(param("p", TFloat4, "f1.rgba")) + "a2" + type + text("k") + value, out4()], []), null, true);
			add('names.int.$type', program(["a1010801800870" + "00" + "a2" + type + text("k") + value, out4()], []), null, true);
			add('names.input.$type', program([bytes(tex(0, 4, "a")) + "a2" + type + text("k") + value, out4()], []), null, true);
			add('names.output.$type', program([bytes(out4()) + "a2" + type + text("k") + value], []), null, true);
		}
		var kernel = "a501000000", one = "a40100" + "61", other = "a008" + text("k") + "0500", p = bytes(param("k", TFloat, "f1.r"));
		var named = bytes(param("name", TFloat, "f1.r"));
		for (item in [
			{id: "param.name.alone", code: kernel + named}, {id: "param.name.before", code: kernel + named + one}, {id: "head.name.alone", code: kernel + "a00c" + text("name") + text("b")},
			{id: "head.name.before", code: kernel + "a00c" + text("name") + text("b") + one}, {id: "head.name.after", code: kernel + one + "a00c" + text("name") + text("b")},
			{id: "head.then.param", code: kernel + one + other + p}, {id: "param.then.head", code: kernel + one + p + other}, {id: "head.twice", code: kernel + one + other + "a00c" + text("k") + text("b")},
			{id: "input.then.param", code: kernel + one + bytes(tex(0, 4, "k")) + p}, {id: "param.then.input", code: kernel + one + p + bytes(tex(0, 4, "k"))},
			{id: "input.twice", code: kernel + one + bytes(tex(0, 4, "k")) + bytes(tex(1, 3, "k"))}, {id: "param.then.output", code: kernel + one + bytes(param("dst", TFloat2, "f1.rg"))},
			{id: "param.named.dst", code: kernel + one + bytes(param("dst", TFloat, "f1.r"))}, {id: "input.name", code: kernel + one + bytes(tex(0, 4, "name"))},
			{id: "input.outCoord", code: kernel + one + bytes(tex(0, 4, "_OutCoord"))}, {id: "param.empty", code: kernel + one + bytes(param("", TFloat, "f1.r"))},
			{id: "input.empty", code: kernel + one + bytes(tex(0, 4, ""))}, {id: "param.words", code: kernel + one + bytes(param("two words", TFloat, "f1.r"))},
			{id: "param.letters", code: kernel + one + bytes(param("gr\u00f6\u00dfe", TFloat, "f1.r"))}, {id: "name.letters", code: kernel + "a40300" + "67c3b6"},
			{id: "param.letters.broken", code: kernel + one + "a101010100" + "08" + "67f66500"}, {id: "head.empty.key", code: kernel + one + "a008" + "00" + "0500"},
			{id: "head.empty.string", code: kernel + one + "a00c" + text("k") + "00"}, {id: "param.default.twice", code: kernel + one + p + "a201" + text("defaultValue") + hex([1]) + "a201" + text("defaultValue") + hex([2])},
			{id: "version.twice", code: kernel + kernel + one}, {id: "version.last", code: one + p + kernel}, {id: "param.after.code", code: kernel + one + "1d0100f3" + "02001b00" + p},
			{id: "head.after.code", code: kernel + one + "1d0100f3" + "02001b00" + other}, {id: "input.after.code", code: kernel + one + "1d0100f3" + "02001b00" + bytes(tex(0, 4, "k"))}
		]) add("names." + item.id, item.code + bytes(out4()), null, true);
		add("names.output.first", kernel + one + bytes(out4()) + p, null, true);
		add("names.outputs", kernel + one + bytes(param("a", TFloat, "f1.r", true)) + p + bytes(param("b", TFloat2, "f1.rg", true)), null, true);
		add("names.outputs.last", program([COORD, param("a", TFloat, "f1.r", true), out4(), param("b", TFloat2, "f1.rg", true)], [op("LoadFloat", "f1.rgba", 2)]), {width: 1, height: 1}, true);
	}

	// ---- how Shader.byteCode takes what it is given

	static function setting()
	{
		var good = "a501000000a4010061" + bytes(param("p", TFloat, "f1.r")) + bytes(out4());
		var better = "a501000000a4010062" + bytes(param("p", TFloat, "f1.r")) + bytes(param("q", TFloat, "f2.r")) + bytes(out4());
		for (item in ([
			{id: "null", set: [null]}, {id: "empty", set: [""]}, {id: "good.null", set: [good, null]}, {id: "good.empty", set: [good, ""]}, {id: "good.broken", set: [good, "a5"]},
			{id: "good.better", set: [good, better]}, {id: "good.good", set: [good, good]}, {id: "version", set: ["a501000000"]}, {id: "zeros", set: ["0000000000000000"]}
		]:Array<Dynamic>)) add("setting." + item.id, "", {set: item.set});
		add("setting.position.end", good, {position: Std.int(good.length / 2)}, true);
		add("setting.position.start", "0102030405" + good, {position: 5}, true);
		add("setting.position.inside", good, {position: 5}, true);
		add("setting.endian", good, {endian: "littleEndian"}, true);

		// Cut off after each byte: everything a program can have, then two instructions
		var whole = program([
			"a00c" + text("k") + text("words"), "a008" + text("f") + "0100", COORD, bytes(param("size", TFloat2, "f1.rg")) + "a202" + text("minValue") + hex([1, 2]) + "a208" + text("n") + "0100",
			tex(0, 4, "a"), out4()
		], [op("Mov", "f0.rgba", "f1.rgba"), op("LoadFloat", "f0.r", 1), "33020080" + "01800000" + "00000000" + "01000000", OpIf(reg("i1.r")), OpEndIf]);
		var size = Std.int(whole.length / 2);
		add("setting.cut", whole, {cut: true, sweep: [{at: 0, values: [for (_ in 0...size + 1) 0xA5]}]});
		// Each byte changed to a few others: what a damaged file does
		for (value in [0x00, 0x01, 0x7F, 0x80, 0xA0, 0xA1, 0xA3, 0xA4, 0xFF]) add('setting.damaged.$value', whole, {damaged: value});
		// After the last instruction
		for (n in 1...17) add('setting.more.$n', whole + [for (_ in 0...n) "00"].join(""), null);
		for (n in 1...8) add('setting.more.mov.$n', whole + bytes(op("Mov", "f0.rgba", "f1.rgba")).substr(0, n * 2), null);
		// Which of the bytes of an instruction that does nothing matter
		add("setting.nop", program([out4()], []) + "0000000000000000", {sweep: [{at: Std.int(program([out4()], []).length / 2) + 3, values: [for (i in 0...256) i]},
			{at: Std.int(program([out4()], []).length / 2) + 2, values: [0, 0x80]}, {at: Std.int(program([out4()], []).length / 2) + 5, values: [0, 0x80]}]});
		// Sizes that a few bytes claim
		add("setting.name.long", "a501000000a4ffff61" + bytes(out4()), null, true);
		add("setting.nocode", "a501000000a4010074" + bytes(out4()), {width: 2, height: 1}, true);
	}

	// ---- what may end the player, so it comes last

	static function ends()
	{
		add("ends.Div.0", program([COORD, out4()], [op("LoadInt", "i1.rgba", 7), op("Div", "i1.rgba", "i2.rgba"), op("IntToFloat", "f0.rgba", "i1.rgba")]), {width: 1, height: 1});
		add("ends.Div.smallest", program([COORD, out4()], whole("i1", -2147483648).concat(whole("i2", -1)).concat([op("Div", "i1.rgba", "i2.rgba"), op("IntToFloat", "f0.rgba", "i1.rgba")])),
			{width: 1, height: 1});
	}

	// ---- how the programs are written

	static function add(id:String, code:String, run:Dynamic, data = false)
	{
		var item:Dynamic = run == null ? {} : run;
		item.id = id;
		item.code = code;
		if (data) item.data = true;
		all.push(item);
	}

	static function op(name:String, dst:String, src:Dynamic, ?texture:Int):Dynamic
	{
		var arguments:Array<Dynamic> = [reg(dst), (src is String) ? reg(src) : src];
		if (texture != null) arguments.push(texture);
		return Type.createEnum(PBJOpcode, "Op" + name, arguments);
	}

	static function reg(text:String):PBJReg
	{
		var parts = text.split(".");
		var channels = parts.length == 1 ? null : switch (parts[1])
		{
			case "2x2": [M2x2];
			case "3x3": [M3x3];
			case "4x4": [M4x4];
			case letters: [for (c in letters.split("")) [R, G, B, A]["rgba".indexOf(c)]];
		}
		var n = Std.parseInt(parts[0].substr(1));
		return parts[0].charAt(0) == "i" ? RInt(n, channels) : RFloat(n, channels);
	}

	static function sample(register:String, texture:Int):Dynamic return op("SampleNearest", register + ".rgba", "f10.rg", texture);

	static function fill(register:String, value:Int):Array<Dynamic>
	{
		return [op(register.charAt(0) == "i" ? "LoadInt" : "LoadFloat", register + ".rgba", value)];
	}

	static function param(name:String, type:PBJType, register:String, out = false):Dynamic return {name: name, metas: [], p: Parameter(type, out, reg(register))};

	static function tex(index:Int, channels:Int, name:String):Dynamic return {name: name, metas: [], p: Texture(channels, index)};

	static function out4():Dynamic return param("dst", TFloat4, "f0.rgba", true);

	static function text(s:String):String return Bytes.ofString(s).toHex() + "00";

	static function hexed(what:PBJ):String
	{
		var output = new BytesOutput();
		new format.pbj.Writer(output).write(what);
		return output.getBytes().toHex();
	}

	static final HEAD = {version: 1, name: "t", metadatas: [], parameters: [], code: []};

	static function bytes(what:Dynamic):String
	{
		if ((what is String)) return what;
		var isCode = Type.typeof(what).match(TEnum(_));
		var one = hexed({version: 1, name: "t", metadatas: [], parameters: isCode ? [] : [what], code: isCode ? [what] : []});
		return one.substr(hexed(HEAD).length);
	}

	static function program(parameters:Array<Dynamic>, code:Array<Dynamic>):String
	{
		// The place in the result goes to f10
		var out = hexed(HEAD) + parameters.map(bytes).join("") + code.map(bytes).join("");
		return StringTools.replace(out, COORD, "a101020a000c5f4f7574436f6f726400");
	}

	static function hex(values:Array<Float>):String return [for (v in values) StringTools.hex(FPHelper.floatToI32(v), 8).toLowerCase()].join("");

	static function image(values:Array<Float>, width:Int, height:Int, kind = "bytes"):Dynamic
	{
		return {kind: kind, width: width, height: height, data: hex(values)};
	}
}
